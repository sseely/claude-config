// Pure renderer for the morning report. Section shape: {title, items, empty?, cap?}.

const NONE = 'none';
const DEFAULT_EMPTY = NONE;
// Items carry issue titles, commit subjects and review text: one line each, and
// no run of backticks that could open a code block and swallow the report.
const LINE_BREAK = /\s*[\r\n]+\s*/g;
const FENCE = /`{3,}/g;

/** An item as one inline markdown line. @param {string} text */
export const inline = (text) => String(text).replace(LINE_BREAK, ' ').replace(FENCE, "'''");

/**
 * @typedef {{title: string, items: string[], empty?: string, cap?: number}} Section
 */

/** `**Title:**` and one bullet per item (capped), or the section's empty text. @param {Section} s */
export function renderSection({ title, items, empty = DEFAULT_EMPTY, cap }) {
  const shown = cap !== undefined && items.length > cap
    ? [...items.slice(0, cap), `...and ${items.length - cap} more`]
    : items;
  return [`**${title}:**`, ...(shown.length ? shown : [empty]).map((item) => `- ${inline(item)}`)].join('\n');
}

/** `Review: 3 fixed, 1 refuted`. @param {{fixed: number, refuted: number}} review */
export const reviewLine = ({ fixed, refuted }) => `Review: ${fixed} fixed, ${refuted} refuted`;

/**
 * One mission's block: heading, stat, its sections, journal, review line.
 * @param {{sha: string, subject: string, stat: string, sections?: Section[], journal?: string,
 *   review?: {fixed: number, refuted: number}}} mission
 */
export function renderMission(mission) {
  return [
    `### ${mission.sha} ${inline(mission.subject)}`,
    mission.stat,
    ...(mission.sections ?? []).map(renderSection),
    mission.journal ? `Journal: \`${mission.journal}\`` : '',
    mission.review ? reviewLine(mission.review) : '',
  ]
    .filter(Boolean)
    .join('\n\n');
}

/**
 * Signing rewrites shas, so it waits for running or halted work. `prelude` lines precede the commands,
 * `extraCommands` follow the core sign/push ones; `pr` ({title, bodyFile}) replaces `--fill`.
 * Every hand-over opens a new PR, pushed branch or not: the advice never edits an existing one.
 */
export function signingAdvice({
  running, halted = [], baseRef, pushed, workBranch, pr, prelude = [], extraCommands = [],
}) {
  if (running) return `Do not sign or push yet: ${running}.`;
  if (halted.length) {
    return `Do not sign or push yet: ${halted.join(', ')} halted part way, and signing would move its base. Resolve it first.`;
  }
  const prArgs = pr ? `--title '${pr.title}' --body-file '${pr.bodyFile}'` : '--fill';
  return [
    ...prelude,
    '```sh',
    `git rebase --force-rebase -S ${baseRef}`,
    pushed ? 'git push' : `git push -u origin ${workBranch}`,
    `gh pr create --draft --base main ${prArgs}`,
    ...extraCommands,
    '```',
  ].join('\n');
}

/** The open-questions sections every report has, then the project's. */
function openSections(input) {
  return [
    { title: 'Rulings waiting on you', items: input.rulings ?? [] },
    { title: 'Briefs written, not finished', items: input.planned ?? [] },
    { title: 'Missions halted part way', items: input.halted ?? [] },
    { title: 'Landed epics with open sub-issues', items: input.epicsLeft ?? [] },
    { title: 'Refuted review findings', items: input.refuted ?? [] },
    ...(input.extraOpen ?? []),
  ];
}

/**
 * The whole report. `input`: {branch, status, driver?, missions, rulings, planned, halted, epicsLeft,
 * refuted, extraOpen, baseRef, pushed, pr?, prelude?, extraCommands?, running?}. Renderer options the shared
 * entry does not pass, kept for project tests that render pieces directly: `workBranch` (defaults to
 * `branch`) and `extraTail` (sections after the sign commands).
 */
export function renderReport(input) {
  return [
    `# Morning report, ${input.branch}`,
    `**Status:** ${input.status}`,
    ...(input.driver ? [`**Driver:** ${input.driver}`] : []),
    `**Unpushed missions and commits:** ${input.missions.length}`,
    ...input.missions.map(renderMission),
    '## Open questions and held issues',
    ...openSections(input).map(renderSection),
    '## Sign and push',
    signingAdvice({ ...input, workBranch: input.workBranch ?? input.branch }),
    ...(input.extraTail ?? []).map(renderSection),
  ].join('\n\n') + '\n';
}
