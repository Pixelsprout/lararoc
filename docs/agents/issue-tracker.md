# Issue tracker: dex

Issues and specs for this repo live as dex tasks in `.dex/tasks.jsonl`. Use the `dex` CLI (see `.agents/skills/dex/`). The repo has no git remote, so no task links to GitHub.

## Conventions

- One task per issue. A spec or epic is a parent task; its tickets are subtasks (`--parent <id>`).
- The first lines of a task description hold metadata, one per line:
  - `Type:` `research`, `prototype`, `grilling`, or `task`.
  - `Status:` the triage role string (see `triage-labels.md`).
  - `Label:` free labels such as `wayfinder:map`.
- Record dependencies with `--blocked-by <ids>` (or `dex edit <id> --add-blocker <ids>`). Do not use a text line.
- Lower `--priority` is more urgent.
- Append conversation history to the description under a `## Comments` heading with `dex edit <id> --description`.
- Record the outcome with `dex complete <id> --result "..."`. Link a commit with `--commit <sha>` if one exists.

## When a skill says "publish to the issue tracker"

Run `dex create "<title>" --description "<body>"`, with `--parent` and `--blocked-by` if needed. Report the new task id.

## When a skill says "fetch the relevant ticket"

Run `dex show <id> --full`. Add `--expand` to read the ancestor descriptions. Use `dex list --query "<text>"` to find a task by text.

## Wayfinding operations

Used by `/wayfinder`.

- **Map**: a parent task with `Label: wayfinder:map`. Its description holds the Notes / Decisions-so-far / Fog body.
- **Child ticket**: a subtask of the map with a `Type:` line and the question in the body.
- **Blocking**: dex blockers (`--blocked-by`). A ticket is unblocked when all its blockers are complete.
- **Frontier**: `dex list --ready`, filtered to the map's subtasks that are not in progress. The highest priority wins, then the oldest.
- **Claim**: `dex start <id>` before any work.
- **Resolve**: `dex complete <id> --result "<answer>"`. Then append a gist and the task id to the map's Decisions-so-far.
