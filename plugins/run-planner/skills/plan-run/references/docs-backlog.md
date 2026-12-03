# The documentation backlog

`runs/DOCS_BACKLOG.md` holds documentation that earlier runs put aside to save tokens. It is committed, and it spans all runs.

## Contents

- [The file](#the-file)
- [Who writes what](#who-writes-what)
- [Writing the backlog off](#writing-the-backlog-off)

## The file

Create it with exactly this header if it does not exist. The table is the last thing in the file, because the runner appends rows to its end.

```markdown
# Documentation backlog

Documentation put aside by earlier runs. A row's status is open, done (<run>) or dropped.

| Run | Task | Documentation need | Status |
| --- | ---- | ------------------ | ------ |
| 007-fixes | plan | docs/user-guide/downloads.md: the five button labels; the new file-name rule | open |
```

## Who writes what

| Who | When | What |
| --- | ---- | ---- |
| planner | D1 = n and the owner defers | `**Docs: deferred**` under D1 in `PLAN.md`; a row with Task `plan` for each page already known: the path and what changes on it |
| runner | a task of a deferred run closes with a `DOCS:` line other than `none` | a row with that task id and the line, committed with the ledger |
| documentation task of a later run | after writing a page | the status of every row it covered becomes `done (<run>)` |
| planner | the owner says a need is no longer wanted | status `dropped` |

## Writing the backlog off

- **Group the `open` rows by page**, not by run: several runs often touched the same page, and it should be rewritten once.
- **Check each need against the code as it is now.** A later run may have changed the behaviour again. Describe the current state, and set obsolete rows to `dropped`.
- **Copy the needs into the task text**, with the row's run and task id. The task lists `runs/DOCS_BACKLOG.md` among its files, and its last step sets the rows it covered to `done (<run>)`. A row whose page was not written stays `open`.
- The page list, area split, screenshot and strict-build rules are those of [closing-phase.md](closing-phase.md#4-documentation).
- A row names its run and task. When the need is too short to write from, read just that task's commits (`git log --grep="^Task <id>:"`).
