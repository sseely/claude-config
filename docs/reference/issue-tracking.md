# Issue tracking

How skills record planned work and progress in GitHub issues. Linked from
`skills/plan-mission/`, `skills/code-review/`, `skills/self-improve/`,
`skills/upgrade-deps/` and `autonomous-execution.md`.

The knowvah organization defines the issue types and forms. The forms in
`knowvah/.github` (`.github/ISSUE_TEMPLATE/`) are the source of truth; if they
and this file differ, follow the forms and report the difference.

## Does this repository track work in issues?

```sh
gh repo view --json nameWithOwner,hasIssuesEnabled
gh api "orgs/<owner>/issue-types" --jq '.[] | select(.is_enabled) | .name'
```

| Result | What to do |
|---|---|
| Issues on, types listed | Use this file in full |
| Issues on, no types (a personal repository returns 404) | Same, but omit `--type`. Do not add labels that stand in for types |
| Issues off, no GitHub remote, or `gh` fails | Track in the brief or task file only, and say so in one line |

A repository's own `.github/ISSUE_TEMPLATE` files, `CLAUDE.md` or `AGENTS.md`
override this file.

## Types and body sections

Usual nesting: Epic, Feature, User Story, Task. Skip levels that add nothing.
A Bug can sit at any level. An issue has one parent.

| Type | Use for | Body sections (`##` headings) |
|---|---|---|
| Epic | A large body of work, delivered through sub-issues | Goal, Scope, Done when |
| Feature | New functionality | Problem, Proposal, Done when |
| User Story | An outcome a user would see; title starts `Story: ` | Story ("**As a** …, **I want** …, **so that** …."), Done when, Notes |
| Task | A specific piece of work | Work, Done when |
| Bug | Something that behaves incorrectly | What happens, What should happen, Steps to reproduce, Version and environment |

## One issue per deliverable

A deliverable is a result someone can check and close on its own, usually one
to a few batches of a brief. The brief's small tasks (T1, T2, …) are not
issues: list them as plain bullets inside the deliverable that owns them.

- One deliverable: one issue, no epic.
- Several: one Epic with the deliverables as sub-issues.
- "Done when" comes from the acceptance criteria, in words that make sense
  without the brief. `plans/` is usually gitignored, so an issue never depends
  on a reader opening it.

## Creating issues

1. **Search first:** `gh issue list --state all --search "<key terms>"`. Reuse
   an open issue that covers the work, and use an open epic that covers it as
   the parent. Ask before moving an issue that already has a parent.
2. **Get approval:** show the tree (type, title, parent, blocked by, and new or
   existing `#N`) and create nothing until the user approves it. An
   unattended run creates none.
3. **Create parents first,** and record each number on disk before creating the
   next one, so a resumed run does not file duplicates:

   ```sh
   gh issue create --type Epic --title "…" --body-file <file>
   gh issue create --type Task --parent <epic> --blocked-by <N> \
     --title "…" --body-file <file>
   gh issue edit <existing> --parent <epic>
   ```

4. **Order:** for a dependency, set `--blocked-by` and also write
   "Blocked by #N" in the body. The issue queue reads the body line.

- Never put secrets or personal data in an issue. In a public repository, do
  not file an unfixed security vulnerability as an issue: tell the user and
  suggest a private security advisory.
- `queue:*` and `needs-ruling` labels belong to the issue queue and the
  maintainer. Do not add or remove them here.

## Progress

| When | Do |
|---|---|
| Work on a deliverable starts | Comment: started, and the branch |
| It is finished and its gates pass | Comment: what was done, the commits, the gate results |
| Work stops early | Comment: the reason, and what is needed to continue |
| Commit | Footer `Refs: #N` |
| Pull request | `Closes #N` in the body for each deliverable it finishes |

- Do not close a deliverable by hand: merging the pull request closes it.
  GitHub does not close an epic with its last sub-issue, so include the epic in
  the `Closes` list only when that pull request finishes it.
- Work found on the way that is out of scope: propose a new issue to the user;
  do not add it to the current one.
- A failed `gh` call never stops the work. Record it, retry at the next update,
  and list anything still unposted in the final report.
