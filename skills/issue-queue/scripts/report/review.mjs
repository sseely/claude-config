// Parses `$LOG_DIR/<brief>-review-tasks.md`, the copy of the review session's code-review-tasks.md.
// Format (decisions.md pins only the file name, so this is the simplest robust reading):
//   - every top-level list item (`- `, `* `, `1. ` at the start of a line) is one finding; indented
//     sub-bullets are its evidence, not more findings;
//   - items under a heading that mentions "refuted" are refuted findings, all others were fixed;
//   - the driver appends the session's last line after each review run, so only the LAST `REVIEW:`
//     line counts: `REVIEW: done <fixed> <refuted>` sets both counts, `REVIEW: halted <reason>`
//     records a halt (an earlier halt is superseded by a later done).

const ITEM = /^(?:[-*]|\d+\.)\s+(?:\[[ xX]\]\s+)?(.+?)\s*$/;
const HEADING = /^#{1,6}\s+(.*)$/;
const REFUTED_HEADING = /refut/i;
const REVIEW_LINE = /^REVIEW:\s+(.+?)\s*$/gm;
const DONE = /^done\s+(\d+)\s+(\d+)/;
const HALTED = /^halted\s+(.+)$/;

/** Findings by section: fixed count and refuted texts. */
function itemsOf(markdown) {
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
  return { fixed, refuted };
}

/**
 * @param {string} markdown
 * @returns {{fixed: number, refuted: string[], refutedCount: number, halted: string | undefined}}
 */
export function parseReviewTasks(markdown) {
  const { fixed, refuted } = itemsOf(markdown);
  const last = [...markdown.matchAll(REVIEW_LINE)].at(-1)?.[1] ?? '';
  const done = DONE.exec(last);
  return {
    fixed: done ? Number(done[1]) : fixed,
    refuted,
    refutedCount: done ? Number(done[2]) : refuted.length,
    halted: HALTED.exec(last)?.[1],
  };
}
