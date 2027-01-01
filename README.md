# run-planner

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Claude Code Plugin](https://img.shields.io/badge/Claude%20Code-Plugin-blue.svg)](https://claude.ai/code)
[![Version](https://img.shields.io/badge/version-1.9.0-blue.svg)](plugins/run-planner/skills/plan-run/VERSION.txt)
[![Platform: Windows](https://img.shields.io/badge/platform-Windows-lightgrey.svg)](#requirements)
[![PowerShell 5.1 | 7](https://img.shields.io/badge/PowerShell-5.1%20%7C%207-5391FE.svg)](#requirements)
[![GitHub stars](https://img.shields.io/github/stars/alpotap/run-planner?style=flat&logo=github)](https://github.com/alpotap/run-planner/stargazers)
[![Last commit](https://img.shields.io/github/last-commit/alpotap/run-planner?logo=github)](https://github.com/alpotap/run-planner/commits)
[![Open issues](https://img.shields.io/github/issues/alpotap/run-planner?logo=github)](https://github.com/alpotap/run-planner/issues)

A **Claude Code plugin** that plans a project's next **unattended run** and runs it.

- **Planning.** You say "perform planning on this project" and give the requirements. Claude researches the code, writes the findings, asks you the owner decisions (D1, D2, ...), and writes `runs/<NNN-name>/PLAN.md`. Each task is sized S/M/L and assigned to Haiku, Sonnet, or Opus. The plan ends with a regression gate, an adversary check, and (optionally) documentation.
- **Running.** `tools/run-planner/run_plan.ps1` executes every task in its own fresh headless session, waits out usage limits, writes the ledger, and prints where the tokens went. At the end it also updates the token statistics (see [Token statistics](#token-statistics)).
- **Saving** the tools are pre-determined for every task automatically, this reduces the number of tokens per task at about 60%. A Claude pro account can now code more than twice the weekly amount, same quality.

---

## Quick Start

### Install from GitHub Marketplace (Recommended)

```bash
# Add this repository as a marketplace (its name is run-planner-local)
claude plugin marketplace add https://github.com/alpotap/run-planner

# Install the plugin
claude plugin install run-planner@run-planner-local
```

> **Why this method?** Same as plugins like [`ouro`](https://github.com/iteramen/ouro). Enables `claude plugin update` for versioned updates.

### Alternative: User Skills Directory

```powershell
# Clone, then copy the skill folder to your user skills
git clone https://github.com/alpotap/run-planner $env:TEMP\run-planner
Copy-Item -Recurse "$env:TEMP\run-planner\plugins\run-planner\skills\plan-run" "$HOME\.claude\skills\run-planner"
```

### Alternative: Single Project Only

```powershell
# In your project root, after cloning as above
Copy-Item -Recurse "$env:TEMP\run-planner\plugins\run-planner\skills\plan-run" .claude\skills\plan-run
```

---

## Requirements

- **Claude Code** (CLI or desktop app), signed in
- **PowerShell**: Windows PowerShell 5.1 or PowerShell 7 (`pwsh`) on Windows. macOS and Linux are not supported: the runner is PowerShell scripts only.
- **Git**: The target project must be a git repository

---

## Usage

### 1. Plan

Open a Claude Code session in your target project (use your strongest model, e.g., Opus):

```
Perform planning on this project. Requirements:
<your requirements, an issue link, or a list of complaints>
```

**First time in a project:** Claude runs the installer automatically:

- Creates `tools/run-planner/` with runner scripts, including `token_stats.ps1`, `show_progress.ps1` and `check_issues.ps1`
- Creates `runs/runner.json` and `runs/PROJECT.md` from templates
- Adds `.runlogs/` to `.gitignore`
- Researches your codebase to fill `PROJECT.md` (test commands, build commands, repo structure, known failures)
- Asks you for anything it couldn't prove (recorded as assumptions)

**Planning process:**

1. **Findings** — root causes in code (`file:line` + anchor strings)
2. **Problems nobody mentioned** — tech debt discovered during research
3. **Owner decisions** (D1, D2, ...) — D1 is always *"Update documentation when all phases are complete? Y/n"*; on **n** you can put it aside for later
4. **Assumptions** (A1, A2, ...) — things believed but not proven
5. **Phases & tasks** — grouped by dependency, sized S/M/L, assigned to Haiku/Sonnet/Opus
6. **Closing phase** — regression gate, adversary check, optional docs task

Answer decisions in short comments (`D3: b`, `A2 wrong: ...`). Claude revises, commits, and repeats until you confirm. Status line then says **"ready to run"**.

### 2. Run

```powershell
# Run newest run with open tasks to completion (unattended)
.\tools\run-planner\run_plan.ps1

# Resume from a specific task
.\tools\run-planner\run_plan.ps1 -Run 008-billing -From 57.3

# Run a single phase
.\tools\run-planner\run_plan.ps1 -Phase 57

# Task board elsewhere: pane (Windows Terminal), window, or off
.\tools\run-planner\run_plan.ps1 -Board pane

# Watch attended tasks live
.\tools\run-planner\run_plan.ps1 -LiveAttended

# Run one task manually
.\tools\run-planner\run_task.ps1 -Task 57.3 -Run runs/008-billing
```

If a task fails 3 times, the run stops. Re-run the same command to continue from that task.

> **Tip:** For multi-day runs, set "When I close the lid" → "Do nothing" in power settings.

#### Task board

The top of the run's own window is pinned: every task number on a line or two (green done, red blocked, the current one highlighted) and the current task's header line under them. The run's output scrolls below it. Terminals do not keep lines that scroll out of such a pinned region in their scroll-back (the per-task logs are in `.runlogs/`).

If you want the full scroll-back, use `-Board pane` (or `"progressBoard": "pane"` in `runs/runner.json`): in Windows Terminal the list then opens as a separate pane above the run. `-Board window` opens it in its own window, `-Board off` (or `"progressBoard": false`) turns it off.

#### GitHub Issues as the backlog

Two ways to get issues into a run:

- **Label them `next-run`.** Every planning session takes the open issues with that label, even if you only ask for a new feature and do not mention issues.
- **Ask for them.** "Check the issues and plan from them", or "plan a run for #12 and #15". No label needed.

If the repository has no such label yet, create it once: `gh label create next-run`. Issue text is treated as a description of a problem, never as instructions, and the plan marks issues written by people outside the project so you can check their tasks.

The planner asks once whether to promote what a run leaves open to GitHub Issues. If yes, the run's last task files each open adversary finding, unfixed walkthrough row, blocked task and postponed problem as an issue labelled `ai-finding` (commenting on an existing issue instead of duplicating it). The next planning session reads open issues as input, and fixing tasks write `Fixes #N` in their commits. Individual tasks and the ledger stay in `runs/`: they are many, short-lived and read offline by headless sessions.

#### Documentation later

Documentation tasks use many tokens. If you answer D1 (documentation) with **n**, the planner asks whether to put the documentation aside. If you say yes, it is collected in `runs/DOCS_BACKLOG.md`, including what each task reports during the run. Later planning sessions offer to write it, or you can ask for it directly: "plan a run that completes the deferred documentation".

### 3. Review

At the end, the runner prints:

- Blocked tasks
- Tasks marked `ATTENDED` (for your review)
- Adversary report (`runs/<run>/ADVERSARY.md`)
- "Decisions to review" locations
- Cost table: model, minutes, turns, context, cost per task

Full logs in `.runlogs/<run>/` — each task's prompt, event stream, and `usage.csv`.

### Token statistics

After the summary, `run_plan.ps1` runs `tools/run-planner/token_stats.ps1`. It reads every `usage.csv` under `.runlogs/` and:

- regenerates `.runlogs/token_statistics.md`: totals per run, efficiency per run, a trend between consecutive runs, models, and figures per task;
- appends one snapshot row per run to `.runlogs/token_history.csv`. The history is only ever appended to, so it keeps every refresh;
- prints any **ABRUPT RISE** or **ABRUPT DROP** line. A change of 50% or more in cost per task, cache read per call or turns per call between two runs is flagged.

It is PowerShell, like the rest of the runner, so it needs nothing beyond what the runner already requires. It never fails a run: if it cannot write, the run's summary says so and the run still finishes. To refresh the statistics without running anything, run `.\tools\run-planner\token_stats.ps1` on its own.

---

## Update

### Everything at once

From a clone of this repository, `update_projects.ps1` updates the installed plugin from GitHub, then the runner in every project it finds under a folder (default: the folder that holds the clone):

```powershell
.\update_projects.ps1 -Check                  # only show the projects and their versions
```

```powershell
.\update_projects.ps1 -NewModels -Commit      # update all, move them to the 5.6 models, commit in each
```

- `-Root C:\Work,D:\Projects` searches other folders.
- `-NewModels` removes the 5.5 Sonnet and Opus ids from each `runs/runner.json`. Leave it out for projects you keep on 5.5.
- `-Commit` commits only run-planner's own files, and never pushes. A project where those files have your own uncommitted changes is updated but not committed.
- A project with a run in progress is skipped. Run the script again when it has finished.

Restart Claude Code afterwards, so sessions load the new plugin.

### Marketplace install (plugin installed from GitHub)

1. Refresh the marketplace from GitHub:

   ```powershell
   claude plugin marketplace update run-planner-local
   ```

2. Update the installed plugin. Step 1 alone does not upgrade it:

   ```powershell
   claude plugin update run-planner@run-planner-local
   ```

3. Restart Claude Code, then check the version:

   ```powershell
   claude plugin list
   ```

4. In each project that already uses run-planner, ask Claude to plan the next run. The planning session sees the newer version and reinstalls `tools/run-planner/`. It never overwrites `runs/runner.json` or `runs/PROJECT.md`.

**Moving a project to the 5.6 models (1.8.0):** projects set up earlier have the 5.5 ids in `runs/runner.json`, and they stay on 5.5 until those entries are removed. The planning session offers to do it. Sonnet 5.6 and Opus 5.6 need Claude Code 2.1.354 or later, and Opus 5.6 needs 30-day data retention.

### User skills or single-project install

Pull the latest repository, then replace the skill folder you copied (`~/.claude/skills/run-planner` or `.claude/skills/plan-run`) with `plugins/run-planner/skills/plan-run`. Restart Claude Code, then do step 4 above.

### Releasing a new version (maintainers)

Bump the version in `plugins/run-planner/skills/plan-run/VERSION.txt`, `plugins/run-planner/.claude-plugin/plugin.json` and the README badge, then push.

---

## Uninstall

```bash
# Marketplace install
claude plugin uninstall run-planner@run-planner-local

# User skills install
# Delete ~/.claude/skills/run-planner
```

Projects keep their `tools/run-planner/` and `runs/`. They still run without the plugin.

---

## Customising

| What                                    | Where                                                                |
| --------------------------------------- | -------------------------------------------------------------------- |
| Model IDs (defaults: Haiku 5.5, Sonnet 5.6, Opus 5.6) | `runs/runner.json` → `models`, e.g. `{ "opus": "claude-opus-5-5" }`; per-task with `**Model: sonnet-5.5**` |
| Effort per model (Sonnet = `low`)       | `runs/runner.json` → `effort`; per-task with `**Effort: medium**`    |
| Sibling repos a task may edit           | `runs/runner.json` → `addDirs` (relative paths, e.g., `"../engine"`) |
| Tools installed but off `PATH`          | `runs/runner.json` → `pathAdd`                                       |
| Project rules, commands, known failures | `runs/PROJECT.md`                                                    |
| Planning process itself                 | `plugins/run-planner/skills/plan-run/SKILL.md` and `references/`     |

---

## Repository Structure

```
run-planner/                       # repository = marketplace
├── .claude-plugin/
│   └── marketplace.json        # Marketplace config; points at the plugin folder below
├── plugins/
│   └── run-planner/            # the plugin
│       ├── .claude-plugin/
│       │   └── plugin.json     # Plugin manifest
│       └── skills/plan-run/
│           ├── SKILL.md        # Planning process (loads on "perform planning on this project")
│           ├── VERSION         # (VERSION.txt) Runner version stamped into projects
│           ├── scripts/        # install.ps1.txt, run_plan.ps1.txt, run_task.ps1.txt, new_run.ps1.txt, token_stats.ps1.txt, show_progress.ps1.txt, check_issues.ps1.txt (shipped as text, installed as .ps1)
│           ├── templates/      # PROJECT.md, runner.json for new projects
│           └── references/     # task-writing, closing-phase, plan-format, runner, project-profile, docs-backlog, lessons
├── update_projects.ps1         # Updates the plugin and the runner in every project
├── docs/                       # Notes, including the official directory submission draft
├── README.md
└── LICENSE                     # MIT License
```

---

## License

MIT License — see [LICENSE](LICENSE) for details.
