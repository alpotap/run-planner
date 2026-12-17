# Issue tracking: the hybrid model

GitHub Issues hold the **backlog**: what still needs doing, across runs. The `runs/` folder holds the **execution record**: how and when a run did it. The two never mirror each other.

## Contents

- [Which layer holds what](#which-layer-holds-what)
- [Settings in PROJECT.md](#settings-in-projectmd)
- [Intake: reading issues while planning](#intake-reading-issues-while-planning)
- [Promotion: the closing task](#promotion-the-closing-task)
- [Closing issues](#closing-issues)

## Which layer holds what

| Item | Where | Why |
| ---- | ----- | --- |
| A run's tasks, sizes, models, ledger rows | `runs/` only | many, short-lived, read by headless sessions offline; they would bury human issues |
| An open adversary finding | issue | outlives the run |
| A walkthrough row that is partly or not fixed | issue | outlives the run |
| A task that ended blocked and was not fixed in the gate | issue | outlives the run |
| A problem noticed during planning that the owner postponed ("not this run") | issue | outlives the run |
| Deferred documentation | `runs/DOCS_BACKLOG.md` | already has its own backlog; do not duplicate |

Example: the adversary reports 5 findings, 3 fixed and 2 open. Only the 2 open ones become issues. The 3 fixes are in the commits and `ADVERSARY.md`.

## Settings in PROJECT.md

Section `9. Issue tracking` of `runs/PROJECT.md`:

```markdown
## 9. Issue tracking

- Promote findings to GitHub Issues: yes
- Repository: owner/name   (default: the origin remote)
- Label: ai-finding
- Extra labels by kind: adversary, walkthrough, blocked, postponed
```

- **Ask once, in step 0,** when the section is missing: "Promote what a run leaves open to GitHub Issues? Y/n". Recommend **Y** when `gh auth status` succeeds and the repository has issues enabled. Recommend **n** for a public repository whose owner does not want AI findings visible, or when `gh` is missing.
- Creating issues publishes text. The owner's yes in this section is the permission for every run until they change it.
- With **no**, skip both intake of `ai-finding` issues and the promotion task.

## Intake: reading issues while planning

In step 1 of the planning process, when the setting is yes, read the open backlog:

```powershell
gh issue list --state open --limit 200 --json number,title,labels,body,updatedAt
```

- Human issues and `ai-finding` issues are both candidates. List the `ai-finding` ones the owner did not mention as **Problems nobody mentioned**, with their issue numbers, so the owner picks which ones this run takes.
- Every findings row taken from an issue names it: `#42`. The task that fixes it puts `Fixes #42` in its commit message body (see [Closing issues](#closing-issues)).
- This replaces re-reading old `ADVERSARY.md` files and ledgers for leftovers.

## Promotion: the closing task

The run's very last task, after documentation. Only when the setting is yes.

```markdown
### Task <p>.<n> — Promote open items to issues

**Size: S** · **Model: sonnet**

- **Sources**, all in `runs/<run>/`: `ADVERSARY.md` rows with status **open**; walkthrough rows **partly fixed** or **not fixed**; `PROGRESS.md` rows whose status is blocked; PLAN.md section 4 problems the owner answered "not this run".
- **Deduplicate first.** `gh issue list --state open --label ai-finding --json number,title,body --limit 200`. If an open issue already covers the item, add a comment with this run's evidence instead of a new issue.
- **One issue per item:** `gh issue create --title "<short what is wrong>" --label ai-finding --label <kind> --body-file <tmp file>`. Body: what is wrong, `file:line` plus anchor string, why it matters, the proposed next-run task, and `Source: runs/<run>/<file>`.
- Never paste secrets, credentials, personal data or full logs into an issue.
- **What to skip.** File every open item, with these exceptions, each listed in `ISSUES.md` as `skipped` with its reason:
  - an adversary row marked **by design**, or one that restates an owner decision of this plan (the owner already chose it);
  - a row whose proposed task is only "add a comment" or style;
  - a blocked task that the gate or adversary later fixed (check its commits).

  Example: "mask shows the last 4 characters (by design, D2)" is skipped; "retry endpoints ignore the mask" is filed.
- **Run the Verify command.** The runner re-runs it anyway, and blocks the task if it fails.
- **Run `gh` from PowerShell, or prefix it with `MSYS_NO_PATHCONV=1` in Git Bash.** Git Bash rewrites arguments that start with `/`, so a title like `/api/login has no limit` becomes `C:/Program Files/Git/api/login ...`. After creating issues, list their titles and fix any that are mangled with `gh issue edit <n> --title`.
- If `gh` fails twice (auth, network, rate limit), write the would-be issues to `runs/<run>/ISSUES_PENDING.md` and finish blocked. The next planning session creates them.
- Write `runs/<run>/ISSUES.md`: table of item, kind, issue number, new or commented. Commit it.

**Accept:** every open item has an issue number (new or existing) in `ISSUES.md`, or is in `ISSUES_PENDING.md`.
**Verify:** `gh issue list --label ai-finding --search "runs/<run>"` lists the new issues.
```

- In step 0, if `runs/*/ISSUES_PENDING.md` exists, create those issues while planning (the owner is present), then delete the file.

## Closing issues

- A task that fixes an issue writes `Fixes #N` in the commit body. Tasks never push, so GitHub closes the issue when the owner pushes or merges.
- If a run fixes an issue only partly, the task writes `Refs #N`, and the promotion task comments on the issue with what is left.
