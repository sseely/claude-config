---
name: file-organizer
description: Intelligently organizes your files and folders across your computer by understanding context, finding duplicates, suggesting better structures, and automating cleanup tasks. Reduces cognitive load and keeps your digital workspace tidy without manual effort.
disable-model-invocation: true
---

# File Organizer

Organizes folders into a clean, logical structure. Nothing is ever permanently deleted: duplicates and junk are moved to Trash.

## Instructions

When a user requests file organization help:

1. **Understand the Scope**

   Ask clarifying questions:
   - Which directory needs organization?
   - What's the main problem? (Can't find things, duplicates, no structure?)
   - Any files or folders to avoid? (Current projects, sensitive data?)
   - How aggressively to organize? (Conservative vs. comprehensive)

   **Exclusions** — never touch these unless the user names them explicitly:
   - dotfiles and dot-directories
   - `~/Library`
   - any directory containing `.git` (git repos)
   - `node_modules`
   - app bundles (`*.app`)
   - sandbox and system directories

2. **Check for an Earlier Run, then Analyze Current State**

   If `<target>/.file-organizer-log.md` exists, an earlier run was made.
   Show its last 10 lines and the count of logged moves, and offer:
   - **Resume**: skip every source already logged as moved; plan only what
     is left.
   - **Undo**: reverse the log bottom-up (move each destination back to its
     source, never overwriting), then stop.
   - **Fresh**: ignore the log and keep appending to it.

   Wait for the user's choice. Then review the target directory:
   ```bash
   ls -la [target_directory]                       # structure
   du -sh [target_directory]/* | sort -rh | head -20  # largest
   find [target_directory] -type f | sed 's/.*\.//' | sort | uniq -c | sort -rn  # types
   ```

   Summarize: file counts, type breakdown, sizes, date ranges, issues.

3. **Identify Organization Patterns**

   Based on the files, determine logical groupings:

   **By Type** (documents, images, videos, archives, code, spreadsheets),
   **By Purpose** (work vs. personal, active vs. archive, reference, scratch),
   or **By Date** (current, previous years, archive candidates).

   **Naming**: use clear, specific, hyphenated names ("client-proposals", not
   "docs"); include dates in file names ("2024-10-17-meeting-notes.md") and
   strip download artifacts ("document (1).pdf" becomes "document.pdf").

4. **Find Duplicates**

   When requested, search for duplicates with a size-first pass, hashing
   only files that share a size:
   ```bash
   # Group by size (macOS: stat -f%z; Linux: stat -c%s); keep sizes seen twice
   find [directory] -type f -size +0 -exec stat -f '%z %N' {} + | sort -n > sizes.txt
   awk '{print $1}' sizes.txt | uniq -d > dup-sizes.txt

   # Hash same-size candidates only (macOS: md5 -r; Linux: md5sum)
   grep -F -w -f dup-sizes.txt sizes.txt | cut -d' ' -f2- | tr '\n' '\0' \
     | xargs -0 -n 50 md5 -r | sort | awk '{c[$1]++; l[$1]=l[$1] "\n" $0} END{for(h in c) if(c[h]>1) print l[h]}'
   ```

   Write scratch files outside the target. For each duplicate set: show
   paths, sizes and modification dates; recommend which to keep (usually
   newest or best-named). Move to Trash only after the step 5 approval.

5. **Propose Organization Plan**

   Present a plan before changing anything. It is shown to the user only,
   not written to the log.

   ```markdown
   # Organization Plan for [Directory]
   ## Current State
   [X files, Y folders, size, type breakdown, issues]

   ## Proposed Structure
   [Directory tree]

   ## Changes I'll Make
   1. **Create new folders**: [list]
   2. **Move files**: [N type → destination, ...]
   3. **Rename files**: [any renaming patterns]
   4. **Move to Trash**: [duplicates or junk files]

   ## Files Needing Your Decision
   [Uncertain files]
   Ready to proceed? (yes/no/modify)
   ```

   Wait for an explicit yes before executing.

6. **Execute Organization**

   After approval, organize systematically. The only record is one manifest,
   `<target>/.file-organizer-log.md`: tab-separated
   `timestamp  source  destination`, appended **after** each successful move.
   To undo, reverse its lines bottom-up (move each destination back to its
   source).

   ```bash
   LOG="<target>/.file-organizer-log.md"
   mkdir -p "path/to/new/folders"
   # -n never overwrites; on conflict skip, log SKIPPED-CONFLICT, report it
   if [ -e "new/path/file.pdf" ]; then
     printf '%s\tSKIPPED-CONFLICT\told/path/file.pdf\tnew/path/file.pdf\n' \
       "$(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$LOG"
   elif mv -n "old/path/file.pdf" "new/path/file.pdf"; then
     printf '%s\told/path/file.pdf\tnew/path/file.pdf\n' \
       "$(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$LOG"
   fi
   ```

   **Trash destination** for duplicates and junk: `~/.Trash` on macOS,
   `~/.local/share/Trash/files` on Linux. If the target is on another volume
   or Trash is unavailable, move to
   `<target>/_to-delete/<original-relative-path>` instead. Use the same
   `mv -n` and logging pattern.

   Rules:
   - Never run `rm`, `rmdir` on non-empty dirs, `find -delete`, or empty the
     Trash; the user does that
   - Log every move to `<target>/.file-organizer-log.md`, after it succeeds
   - Preserve original modification dates
   - Never overwrite: skip conflicting moves and list them in the summary
   - Stop and ask if you encounter unexpected situations

7. **Provide Summary and Maintenance Tips**

   After organizing:

   ```markdown
   # Organization Complete
   ## What Changed
   - Created [X] folders; organized [Y] files; archived [W] old files
   - Moved [N] duplicates to Trash ([Z] GB; empty Trash yourself to reclaim)
   - Skipped (SKIPPED-CONFLICT): [list, or none]

   ## New Structure
   [New folder tree]

   ## Maintenance Tips
   Weekly: sort new downloads. Monthly: archive completed projects.
   Quarterly: check for new duplicates.
   ```
