// Pure helpers for the PR title/body and the issues a branch closes.

export const FIRST_BASE_REF = 'origin/main';
export const BASE_REF_PREFIX = 'refs/mission-base/';
const PR_TITLE = 'chore: issue queue';
const RANGE_MIN = 3;
const ISSUE_FOOTER = /^(?:Refs|Closes|Fixes|Subsumes):?[ \t]+(#\d+(?:[ \t,]+#\d+)*)[ \t]*$/gim;
const ISSUE_REF = /#(\d+)/g;

/** Issue numbers named by a message's footers, in footer order, repeats kept. */
function footerRefs(message) {
  return [...(message ?? '').matchAll(ISSUE_FOOTER)].flatMap((footer) =>
    [...footer[1].matchAll(ISSUE_REF)].map((ref) => Number(ref[1])),
  );
}

/**
 * Issue numbers in the Refs/Closes/Fixes/Subsumes footers of the messages, ascending and unique.
 * @param {string[]} messages
 * @returns {number[]}
 */
export function referencedIssues(messages) {
  return [...new Set(messages.flatMap(footerRefs))].sort((a, b) => a - b);
}

/** Issues one commit message closes, in footer order. @param {string} [message] @returns {number[]} */
export function closedBy(message) {
  return footerRefs(message);
}

/** The PR's `Closes #N` lines, ascending and unique, for every commit message given. @param {string[]} messages */
export function closesLines(messages) {
  return referencedIssues(messages).map((n) => `Closes #${n}`);
}

/** `#174–#177, #242`: runs of three or more consecutive numbers fold. @param {number[]} numbers */
export function issueRanges(numbers) {
  const runs = [];
  for (const n of numbers) {
    const last = runs.at(-1);
    if (last && n === last.at(-1) + 1) last.push(n);
    else runs.push([n]);
  }
  return runs
    .flatMap((run) => (run.length >= RANGE_MIN ? [`#${run[0]}–#${run.at(-1)}`] : run.map((n) => `#${n}`)))
    .join(', ');
}

/** The Conventional Commits PR title: `chore: issue queue (14 missions, #1–#3)`. @param {number[]} issues */
export function prTitle(issues) {
  if (issues.length === 0) return PR_TITLE;
  const missions = `${issues.length} mission${issues.length === 1 ? '' : 's'}`;
  return `${PR_TITLE} (${missions}, ${issueRanges(issues)})`;
}

/** One bullet per commit subject, then a Closes line per issue. @param {string[]} subjects @param {number[]} issues */
export function prBody(subjects, issues) {
  const bullets = subjects.map((subject) => `- **${subject}**`);
  const closes = issues.map((n) => `Closes #${n}`);
  return [...bullets, ...(closes.length ? ['', ...closes] : [])].join('\n') + '\n';
}

/** The git range the PR shows: all of the branch, so earlier pushed issues still close. */
export const prRange = (branch) => `${FIRST_BASE_REF}..${branch}`;

/** `#N` for each `refs/mission-base/N` ref name: the missions halted part way. */
export function haltedMissions(refNames, prefix = BASE_REF_PREFIX) {
  return refNames.map((ref) => `#${ref.slice(prefix.length)}`);
}

/**
 * Findings of `compare(before, after)` for every changed path matching `pattern`, each tagged `(path)`.
 * @param {{sha: string, changed: string[], pattern: RegExp, compare: Function, jsonAt: Function}} input
 */
export function diffAcross({ sha, changed, pattern, compare, jsonAt }) {
  return changed
    .filter((path) => pattern.test(path))
    .flatMap((path) => compare(jsonAt(`${sha}^`, path), jsonAt(sha, path)).map((x) => `${x} (${path})`));
}
