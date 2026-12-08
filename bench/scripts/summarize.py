"""Prints summary.md for one results directory of run.sh.

Usage: python3 -I summarize.py RESULTS_DIR
"""

import json
import os
import statistics
import sys

APPS = ["basic-crud-rust", "basic-crud-rust-pin", "basic-crud-go", "lararoc-crud"]
LABELS = {
    "basic-crud-rust": "Laravel Rust 0.1.2 (basic-crud-rust)",
    "basic-crud-rust-pin": "Laravel Rust 0.1.6+f21280a (basic-crud-rust)",
    "basic-crud-go": "Laravel Go (basic-crud-go)",
    "lararoc-crud": "lararoc (lararoc-crud)",
}

CREDIT = """This benchmark follows the method of Punyapal Shah ([@MrPunyapal](https://github.com/MrPunyapal)) in
[Laravel PHP vs Laravel Go vs Laravel Rust](https://mrpunyapal.dev/blog/laravel-php-go-rust-benchmark).
The Laravel Rust and Laravel Go apps are his [basic-crud-rust](https://github.com/MrPunyapal/basic-crud-rust) (MIT)
and [basic-crud-go](https://github.com/MrPunyapal/basic-crud-go). We added one JSON route to each, and we wrote a
10,000-post fixture from the description in his post. Our machine and load tool are different, so do not compare
these numbers with his."""


def cpu_seconds(text):
    # The ps TIME field: [[dd-]hh:]mm:ss.cc
    days, _, text = text.rpartition("-")
    parts = [float(part) for part in text.split(":")]
    seconds = 0.0
    for part in parts:
        seconds = seconds * 60 + part
    return seconds + (int(days) * 86400 if days else 0)


def read_samples(path):
    samples = []
    with open(path) as handle:
        for line in handle:
            fields = line.split()
            if len(fields) == 3:
                samples.append((float(fields[0]), int(fields[1]) / 1024, cpu_seconds(fields[2])))
    return samples


def read_marks(path):
    marks = {}
    with open(path) as handle:
        for line in handle:
            name, value = line.split()
            marks[name] = float(value)
    return marks


def trial(results, number, app):
    name = f"trial{number}-{app}"
    with open(os.path.join(results, "oha", f"{name}.json")) as handle:
        oha = json.load(handle)
    samples = read_samples(os.path.join(results, "samples", f"{name}.txt"))
    marks = read_marks(os.path.join(results, "samples", f"{name}.marks"))
    statuses = oha["statusCodeDistribution"]
    ok = statuses.get("200", 0)
    errors = sum(oha["errorDistribution"].values())
    total = sum(statuses.values()) + errors
    measured = [sample for sample in samples if marks["measure_start"] <= sample[0] <= marks["measure_end"]]
    before = [sample for sample in samples if sample[0] < marks["measure_start"]]
    percentiles = oha["latencyPercentiles"]
    return {
        "p50": percentiles["p50"] * 1000,
        "p95": percentiles["p95"] * 1000,
        "p99": percentiles["p99"] * 1000,
        "rps": oha["summary"]["requestsPerSec"],
        "requests": total,
        "failed": total - ok,
        "error_rate": (total - ok) / total if total else 1.0,
        "seconds": oha["summary"]["total"],
        "idle_rss": max(sample[1] for sample in samples if sample[0] < marks["started"]),
        "peak_rss": max(sample[1] for sample in samples),
        "cpu": measured[-1][2] - (before[-1][2] if before else measured[0][2]),
        "cpu_per_request": cpu_ms_per_request(measured, before, total),
        "samples": len(samples),
    }


def cpu_ms_per_request(measured, before, total):
    cpu = measured[-1][2] - (before[-1][2] if before else measured[0][2])
    return cpu * 1000 / total if total else 0.0


def median(values):
    return statistics.median(values)


def main(results):
    runs = {app: [trial(results, number, app) for number in (1, 2)] for app in APPS}
    with open(os.path.join(results, "parity", "sha256.txt")) as handle:
        parity = handle.read().split()

    print("# Workload B: the 10 newest posts as JSON\n")
    print(CREDIT + "\n")
    print("Each app ran one query against a copy of the same 10,000-post SQLite database (WAL on):\n")
    print("```sql\nSELECT id, title FROM posts WHERE deleted_at IS NULL ORDER BY id DESC LIMIT 10;\n```\n")
    print(f"All {len(parity) // 3} bodies were {parity[1]} bytes with the SHA-256 `{parity[0]}`.")
    with open(os.path.join(results, "run.txt")) as handle:
        settings = dict(field.split("=") for field in handle.read().split())
    print(f"Each trial ran `oha -z {settings['duration']} -c {settings['clients']} -w` over loopback after a {settings['warmup']} warm-up.")
    print("Trial 2 ran the apps in the reverse order. See `env.txt` for the machine and the versions.\n")

    print("## Median of the two trials\n")
    print("Each latency is the median of the two trial percentiles. Requests/sec is the range of the two trials.\n")
    print("| App | p50 | p95 | p99 | Requests/sec | Error rate | Peak RSS | CPU s per trial | CPU ms per request |")
    print("| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |")
    for app in APPS:
        one, two = runs[app]
        rps = sorted([one["rps"], two["rps"]])
        errors = sum(run["error_rate"] * run["requests"] for run in (one, two)) / sum(run["requests"] for run in (one, two))
        print(
            f"| {LABELS[app]} | {median([one['p50'], two['p50']]):.2f} ms | {median([one['p95'], two['p95']]):.2f} ms"
            f" | {median([one['p99'], two['p99']]):.2f} ms | {rps[0]:,.1f}-{rps[1]:,.1f} | {errors:.3%}"
            f" | {max(one['peak_rss'], two['peak_rss']):.1f} MiB | {median([one['cpu'], two['cpu']]):.2f}"
            f" | {median([one['cpu_per_request'], two['cpu_per_request']]):.2f} |"
        )

    print("\n## Each trial\n")
    print("| Trial | App | p50 | p95 | p99 | Requests/sec | Requests | Not 200 | oha s | Idle RSS | Peak RSS | CPU s | CPU ms per request |")
    print("| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |")
    for number, order in ((1, APPS), (2, list(reversed(APPS)))):
        for app in order:
            run = runs[app][number - 1]
            print(
                f"| {number} | {LABELS[app]} | {run['p50']:.2f} ms | {run['p95']:.2f} ms | {run['p99']:.2f} ms"
                f" | {run['rps']:,.1f} | {run['requests']:,} | {run['failed']:,} | {run['seconds']:.1f} | {run['idle_rss']:.1f} MiB"
                f" | {run['peak_rss']:.1f} MiB | {run['cpu']:.2f} | {run['cpu_per_request']:.2f} |"
            )

    print("\nNot 200 counts the responses with another status and the requests that failed. oha s is the time from")
    print("the first request to the last answer. Requests/sec is the requests divided by oha s. `-w` makes oha wait")
    print("for the requests in flight at the deadline, so one slow request makes oha s longer than the run.\n")
    print("Idle RSS is the largest sample in the second before the warm-up. Peak RSS covers the whole run, warm-up")
    print("included. CPU s is the user and system CPU time of the server process during the measured")
    print("run, from `ps` samples every 200 ms. Each server is one process. oha ran on the same machine.")

    notes = os.path.join(results, "notes.md")
    if os.path.exists(notes):
        with open(notes) as handle:
            print("\n" + handle.read().rstrip())


if __name__ == "__main__":
    main(sys.argv[1])
