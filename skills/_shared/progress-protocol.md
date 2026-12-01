# Scaffold progress protocol

Shared by the nine scaffolding skills. `<skill>` is the calling skill's
name; its progress file is `.<skill>-progress.md` in the working directory
(`.bootstrap-progress.md` for project-bootstrap). The calling SKILL.md owns
the checklist and the step ids; this file never names a skill-specific id.

## Progress file shape

```
repo_root: <git rev-parse --show-toplevel, else pwd>
started: <date>
collected_inputs: true|false

## Inputs
key: value

## Steps
- [ ] <id>
- [x] <id>
```

`## Inputs` holds the answers gathered in the input step (one `key: value`
per line). `## Steps` is the skill's own checklist, and the heading is
always exactly `## Steps`: the resume check looks for it. Every step in the
skill, including sub-steps such as `1b` or `7b`, has an id and a checkbox
line; the skill's SKILL.md defines the ids.

**`repo_root` without git:** run `git rev-parse --show-toplevel`; if the
directory is not a git repo, use the output of `pwd` instead. Never leave the
line missing or empty, or the resume check discards the file on every run.

## Resume check

Run before anything else. If `.<skill>-progress.md` does not exist, return
to the calling skill and continue at Step 1.

If it exists:
1. Read it.
2. Compare its `repo_root` line to the current root (`git rev-parse
   --show-toplevel`, or `pwd` when not in a git repo). If it differs or is
   missing, the file came from another project or an older
   version of the skill: print `Discarding stale progress file`, delete
   it, and continue to Step 1 as a fresh run.
3. Print the `started` date and the checked items, then ask: "Resume from
   [first unchecked item], or start over?" On "start over", delete the
   file and continue to Step 1.
4. If `collected_inputs: true` is present, extract the stored inputs (and
   anything else the calling skill says it records, such as an approved
   plan) — do not re-ask or re-derive any answer already recorded.
5. Find the first checkbox in `## Steps` that is still `[ ]`.
6. Print: `Resuming from [step name].`
7. Apply the resume stub, worded exactly:
   "skip Step 1 (inputs); jump to the first unchecked id". Each calling
   skill's stub uses this wording, naming its own input step in place of
   Step 1. Skip only the input step; jump to the
   first unchecked id, whichever step it names. Do not skip any unchecked
   id, including verification steps that sit between input gathering and
   the main work.

## Step execution policy

After a step succeeds, mark its checkbox `- [x] <id>` in the progress file.
If a step's verify check fails, stop and report the full error. Do not
continue to the next step. The user resolves the issue and resumes: Step 0
picks up at the first unchecked item on the next run.

Write every file with the Write or Edit tool, never a shell heredoc or
`echo`/`cat >` redirection. The complexity hook runs only on Write/Edit, so
a heredoc bypasses it.

A step that is intentionally skipped (the calling skill says when) is left
unmarked unless the skill says otherwise.

## Migrations

Write every database migration to `src/db/migrations/NNN_<name>.sql`. `NNN`
is the next free 3-digit prefix: find the highest existing prefix in that
directory and add one (highest `018_` means `019_`); with no files yet, start
at `001_`. A skill that writes several migrations numbers them in order, so
foreign-key dependencies sort correctly.

Never apply a migration to a remote database (any `$DATABASE_URL` that is not
the local test database) without explicit user approval. The test harness
(`test/globalSetup.ts`) applies the files in `src/db/migrations/` to the test
database, so a migration written there is covered without extra steps.

## Cleanup

After the final summary is printed, delete `.<skill>-progress.md`. It is a
crash-recovery checkpoint, not a record of the run: left behind, the next
invocation of the skill in this project would offer to resume into a
finished run. Do not commit it.
