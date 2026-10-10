# Scaffold progress protocol

Shared by the nine scaffolding skills. `<skill>` is the calling skill's
name; its progress file is `.<skill>-progress.md` in the working directory
(`.bootstrap-progress.md` for project-bootstrap). The calling SKILL.md owns
the checklist and the step ids; this file never names a skill-specific id.

## Progress file shape

```
repo_root: <output of git rev-parse --show-toplevel>
started: <date>
collected_inputs: true|false

## Inputs
key: value

## Steps
- [ ] <id>
- [x] <id>
```

`## Inputs` holds the answers gathered in the input step (one `key: value`
per line). `## Steps` is the skill's own checklist; the skill's SKILL.md
defines the ids.

## Resume check

Run before anything else. If `.<skill>-progress.md` does not exist, return
to the calling skill and continue at Step 1.

If it exists:
1. Read it.
2. Compare its `repo_root` line to `git rev-parse --show-toplevel`. If it
   differs or is missing, the file came from another project or an older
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
7. Skip the input-gathering step(s) the calling skill names and jump to the
   first unchecked checkbox, whichever step it names. Do not skip any
   unchecked step, including verification steps that sit between input
   gathering and the main work.

## Step execution policy

After a step succeeds, mark its checkbox `- [x] <id>` in the progress file.
If a step's verify check fails, stop and report the full error. Do not
continue to the next step. The user resolves the issue and resumes: Step 0
picks up at the first unchecked item on the next run.

A step that is intentionally skipped (the calling skill says when) is left
unmarked unless the skill says otherwise.

## Cleanup

After the final summary is printed, delete `.<skill>-progress.md`. It is a
crash-recovery checkpoint, not a record of the run: left behind, the next
invocation of the skill in this project would offer to resume into a
finished run. Do not commit it.
