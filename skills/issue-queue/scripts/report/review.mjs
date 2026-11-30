// Parses `$LOG_DIR/<brief>-review-tasks.md`, the copy of the review session's code-review-tasks.md.
// Format (decisions.md pins only the file name, so this is the simplest robust reading):
//   - every list item (`- `, `* `, `1. `) is one finding;
//   - items under a heading that mentions "refuted" are refuted findings, all others were fixed;
//   - an optional `REVIEW: done <fixed> <refuted>` line overrides the fixed count, and an optional
//     `REVIEW: halted <reason>` line records a halted review.

const ITEM = /^\s*(?:[-*]|\d+\.)\s+(?:\[[ xX]\]\s+)?(.+?)\s*$/;
const HEADING = /^#{1,6}\s+(.*)$/;
const REFUTED_HEADING = /refut/i;
const DONE_LINE = /^REVIEW:\s+done\s+(\d+)\s+\d+/m;
const HALTED_LINE = /^REVIEW:\s+halted\s+(.+?)\s*$/m;

/**
 * @param {string} markdown
 * @returns {{fixed: number, refuted: string[], halted: string | undefined}}
 */
export function parseReviewTasks(markdown) {
  let inRefuted = false;
  let fixed = 0;
  const refuted = [];
  for (const line of markdown.split('\n')) {
    const heading = HEADING.exec(line);
    if (heading) inRefuted = REFUTED_HEADING.test(heading[1]);
    const item = heading ? undefined : ITEM.exec(line);
    if (!item) continue;
    if (inRefuted) refuted.push(item[1]);
    else fixed += 1;
  }
  const done = DONE_LINE.exec(markdown);
  return { fixed: done ? Number(done[1]) : fixed, refuted, halted: HALTED_LINE.exec(markdown)?.[1] };
}
