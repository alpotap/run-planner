# Project profile

Read by the run-planner skill at the start of every planning session. Tasks never read this file: the planner copies the facts each task needs into that task.

## Table of contents

- [1. Repositories](#1-repositories)
- [2. Standing rules](#2-standing-rules)
- [3. Commands](#3-commands)
- [4. Environment facts](#4-environment-facts)
- [5. Known failing tests](#5-known-failing-tests)
- [6. Numbering](#6-numbering)
- [7. Documentation](#7-documentation)
- [8. Project lessons](#8-project-lessons)
- [9. Issue tracking](#9-issue-tracking)

## 1. Repositories

- **`<this repo>`**: <role, stack>.

## 2. Standing rules

- Tasks commit locally. They never push, and never open pull requests.
- Never delete the owner's credentials, data or tracked files to make something pass.
- <project rule>

## 3. Commands

| What                    | Command |
| ----------------------- | ------- |
| One test file           |         |
| Full suites (gate only) |         |
| Linter                  |         |
| Build / reload          |         |
| Docs build              |         |
| Screenshots             |         |
| Dev reset / seed        |         |

## 4. Environment facts

- Models: <checked in step 0: Opus 5.6 and Sonnet 5.6 both available, or which one is not and why>
- <none yet>

## 5. Known failing tests

- <none>

## 6. Numbering

- Last run's last phase: 0, so the first run starts at phase 1.
- Numbered heads: <e.g. migrations: the newest file in migrations/versions/>.

## 7. Documentation

- <where the docs live and how they are built, or "no docs">

## 8. Project lessons

- <none yet>

## 9. Issue tracking

- Promote findings to GitHub Issues: <yes / no, asked in step 0>
- Repository: <owner/name, default the origin remote>
- Label: ai-finding
- Next-run label: next-run (open issues with it go into the next plan, always)
- Extra labels by kind: adversary, walkthrough, blocked, postponed
