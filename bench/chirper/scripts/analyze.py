#!/usr/bin/env python3
"""Reads each run directory and writes analysis.json in it, and summary.md in the results directory.

    scripts/analyze.py results/<dir>

The rules are those of "Read the results" in the upstream README: 10-second windows from the
start time, phase=load for requests and checks, and dropped_iterations summed over every point.
"""

import datetime
import gzip
import json
import math
import re
import sys
from pathlib import Path

APPS = ["laravel-php", "laravel-rust", "laravel-rust-pin", "laravel-rust-pin-musl", "lararoc"]
WINDOW = 10.0


def epoch(text):
    whole, _, rest = text.partition(".")
    seconds = datetime.datetime.fromisoformat(whole.rstrip("Z") + "+00:00").timestamp()
    digits = rest.rstrip("Z")
    return seconds + (int(digits) / 10 ** len(digits) if digits else 0.0)


def percentile(values, p):
    """Interpolates at zero-based position (n - 1) * p / 100 of the sorted values."""
    if not values:
        return None
    ordered = sorted(values)
    position = (len(ordered) - 1) * p / 100
    low = math.floor(position)
    high = math.ceil(position)
    return ordered[low] + (ordered[high] - ordered[low]) * (position - low)


def new_window():
    return {"ok": 0, "failed": 0, "checks_failed": 0, "dropped": 0, "durations": []}


def read_samples(run):
    start = epoch((run / "start-utc.txt").read_text().strip())
    end = epoch((run / "end-utc.txt").read_text().strip())
    windows = {}
    totals = {"requests": 0, "failed": 0, "status_5xx": 0, "timeouts": 0, "checks": 0,
              "checks_failed": 0, "dropped": 0}
    wanted = ('"metric":"http_req_failed"', '"metric":"http_req_duration"', '"metric":"checks"',
              '"metric":"dropped_iterations"')
    with gzip.open(run / "samples.json.gz", "rt") as lines:
        for line in lines:
            if '"type":"Point"' not in line or not any(key in line for key in wanted):
                continue
            point = json.loads(line)
            data = point["data"]
            tags = data.get("tags") or {}
            index = int((epoch(data["time"]) - start) // WINDOW)
            window = windows.setdefault(index, new_window())
            metric = point["metric"]
            if metric == "dropped_iterations":
                window["dropped"] += data["value"]
                totals["dropped"] += data["value"]
                continue
            if tags.get("phase") != "load":
                continue
            if metric == "http_req_failed":
                totals["requests"] += 1
                if data["value"] == 0:
                    window["ok"] += 1
                else:
                    window["failed"] += 1
                    totals["failed"] += 1
                    if tags.get("status", "").startswith("5"):
                        totals["status_5xx"] += 1
                    if tags.get("error_code") == "1050":
                        totals["timeouts"] += 1
            elif metric == "http_req_duration":
                window["durations"].append(data["value"])
            elif metric == "checks":
                totals["checks"] += 1
                if data["value"] == 0:
                    window["checks_failed"] += 1
                    totals["checks_failed"] += 1
    full = {index: window for index, window in windows.items()
            if index >= 0 and (index + 1) * WINDOW <= end - start}
    return start, end, full, totals


def latency(durations):
    return {f"p{p}": percentile(durations, p) for p in (50, 95, 99)}


def best(windows, require_no_failures):
    candidates = [(index, window) for index, window in sorted(windows.items())
                  if not require_no_failures or window["failed"] == 0]
    if not candidates:
        return None
    top = max(window["ok"] for _, window in candidates)
    index, window = next((index, window) for index, window in candidates if window["ok"] == top)
    return {"window": index, "seconds_into_run": index * WINDOW, "rps": window["ok"] / WINDOW,
            "failed": window["failed"], "checks_failed": window["checks_failed"],
            "dropped": window["dropped"], **latency(window["durations"])}


ANSI = re.compile(r"\x1b\[[0-9;]*[A-Za-z]")
UNITS = {"B": 1 / 1048576, "KiB": 1 / 1024, "kB": 1 / 1048.576, "MiB": 1, "MB": 1 / 1.048576,
         "GiB": 1024, "GB": 1000 / 1.048576}


def mebibytes(text):
    match = re.match(r"([0-9.]+)\s*([A-Za-z]+)", text.strip())
    return float(match.group(1)) * UNITS[match.group(2)] if match else None


def read_stats(run):
    peaks = {}
    raw = run / "stats.raw"
    if not raw.exists():
        return peaks
    for line in ANSI.sub("\n", raw.read_text(errors="replace")).splitlines():
        parts = line.strip().split(",")
        if len(parts) != 3 or not parts[0].startswith("chirper-") or parts[1] in ("--", ""):
            continue
        name = parts[0].removeprefix("chirper-")
        cpu = float(parts[1].rstrip("%"))
        memory = mebibytes(parts[2].split("/")[0])
        peak = peaks.setdefault(name, {"cpu_percent": 0.0, "memory_mib": 0.0})
        peak["cpu_percent"] = max(peak["cpu_percent"], cpu)
        if memory is not None:
            peak["memory_mib"] = max(peak["memory_mib"], memory)
    return peaks


def analyze(run):
    profile = run.name.rsplit("-", 1)[1]
    start, end, windows, totals = read_samples(run)
    result = {
        "run": run.name,
        "profile": profile,
        "k6_exit": (run / "k6-exit.txt").read_text().strip(),
        "seconds": end - start,
        "totals": totals,
        "peaks": read_stats(run),
        "windows": [{"window": index, "ok": window["ok"], "failed": window["failed"],
                     "dropped": window["dropped"]} for index, window in sorted(windows.items())],
    }
    if profile == "ramp":
        result["best"] = best(windows, require_no_failures=True)
    else:
        result["best"] = best(windows, require_no_failures=False)
    (run / "analysis.json").write_text(json.dumps(result, indent=2) + "\n")
    return result


def number(value, digits=1):
    return "–" if value is None else f"{value:,.{digits}f}"


def summary(results, analyses):
    by_name = {analysis["run"]: analysis for analysis in analyses}
    out = ["# Results", ""]
    env = results / "env.txt"
    if env.exists():
        out += ["```text", env.read_text().strip(), "```", ""]
    out += ["## Ramp: 1 to 2,000 requests per second over 20 minutes", "",
            "| App | Peak RPS (best clean 10 s window) | p50 ms | p95 ms | p99 ms | Window drops | "
            "HTTP failures (run) | Dropped (run) | Peak app CPU | Peak app memory |",
            "| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |"]
    for app in APPS:
        analysis = by_name.get(f"{app}-ramp")
        if not analysis:
            continue
        top = analysis["best"] or {}
        peak = analysis["peaks"].get("app", {})
        out.append(f"| {app} | {number(top.get('rps'))} | {number(top.get('p50'), 2)} | "
                   f"{number(top.get('p95'), 2)} | {number(top.get('p99'), 2)} | "
                   f"{number(top.get('dropped'), 0)} | {analysis['totals']['failed']:,} | "
                   f"{number(analysis['totals']['dropped'], 0)} | "
                   f"{number(peak.get('cpu_percent'))}% | {number(peak.get('memory_mib'))} MiB |")
    out += ["", "## Steady: 50 requests per second for 5 minutes", "",
            "| App | RPS (best 10 s window) | p50 ms | p95 ms | p99 ms | HTTP failures (run) | "
            "Peak app CPU | Peak app memory |",
            "| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |"]
    for app in APPS:
        analysis = by_name.get(f"{app}-steady")
        if not analysis:
            continue
        top = analysis["best"] or {}
        peak = analysis["peaks"].get("app", {})
        out.append(f"| {app} | {number(top.get('rps'))} | {number(top.get('p50'), 2)} | "
                   f"{number(top.get('p95'), 2)} | {number(top.get('p99'), 2)} | "
                   f"{analysis['totals']['failed']:,} | {number(peak.get('cpu_percent'))}% | "
                   f"{number(peak.get('memory_mib'))} MiB |")
    out += ["", "## Other containers (peak CPU, peak memory)", "",
            "| Run | MySQL | Edge | k6 |", "| --- | ---: | ---: | ---: |"]
    for analysis in analyses:
        peaks = analysis["peaks"]
        cells = [f"{number(peaks.get(name, {}).get('cpu_percent'))}%, "
                 f"{number(peaks.get(name, {}).get('memory_mib'), 0)} MiB"
                 for name in ("mysql", "edge", "k6")]
        out.append(f"| {analysis['run']} | " + " | ".join(cells) + " |")
    notes = results / "notes.md"
    if notes.exists():
        out += ["", notes.read_text().strip()]
    (results / "summary.md").write_text("\n".join(out) + "\n")


def main():
    results = Path(sys.argv[1])
    runs = sorted(path for path in results.iterdir()
                  if path.is_dir() and (path / "samples.json.gz").exists() and (path / "end-utc.txt").exists())
    analyses = [analyze(run) for run in runs]
    summary(results, analyses)
    print((results / "summary.md").read_text())


if __name__ == "__main__":
    main()
