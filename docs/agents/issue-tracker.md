# Issue tracker: GitHub Issues

Issues and specs for this repo live in GitHub Issues on `Pixelsprout/laravel-roc`. Use the `gh` CLI.

## Conventions

- One issue per task. A spec or epic is a parent issue; its tickets are sub-issues.
- Put the type in a label: `research`, `prototype`, `grilling`, or `task`.
- Put the triage role in a label (see `triage-labels.md`).
- Record dependencies with GitHub's "blocked by" relationship. Do not use a text line.
- Put conversation history in issue comments, not in the description.
- Close an issue with a comment that states the outcome. Reference the commit or pull request if one exists.

## When a skill says "publish to the issue tracker"

Run `gh issue create --title "<title>" --body "<body>" --label <labels>`. Report the new issue number.

## When a skill says "fetch the relevant ticket"

Run `gh issue view <number> --comments`. Use `gh issue list --search "<text>"` to find an issue by text.

## Wayfinding operations

Used by `/wayfinder`.

- **Map**: a parent issue with the label `wayfinder:map`. Its description holds the Notes / Decisions-so-far / Fog body.
- **Child ticket**: a sub-issue of the map with a type label and the question in the body.
- **Blocking**: "blocked by" relationships. A ticket is unblocked when all its blockers are closed.
- **Frontier**: the open sub-issues of the map that have no open blocker and no assignee. The oldest wins.
- **Claim**: assign the issue to yourself before any work (`gh issue edit <number> --add-assignee @me`).
- **Resolve**: close the issue with a comment that gives the answer. Then append a gist and the issue number to the map's Decisions-so-far.
