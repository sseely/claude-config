// Pure readers for a brief's markdown: auto-confirmed decisions, write-sets, write-set violations.

const DECISION_ROW = /^\|\s*([A-Z]{1,4}\d+[a-z]?)\s*\|\s*(.+?)\s*\|\s*$/;
const DECISION_HEADER = /^\|\s*ID\s*\|\s*Decision\s*\|\s*$/i;
const DECISION_SUMMARY_MAX = 90;
const AUTO_CONFIRMED_HEADING = /^## Auto-confirmed.*$/m;
const WRITE_SET_HEADING = /^## Write-set.*$/m;
const NEXT_SECTION = /^## /m;
const BACKTICKED_PATH = /`([^`\s]+)`/g;
const WRITE_SET_LINE = /\*\*Write-set:\*\*([^\n]*(?:\n(?!\*\*)[^\n]+)*)/;
const AGENT_NOTES = /^\.agent-notes\//;
const NO_GENERATED_FILES = /(?!)/;

/** The text after a `## ` heading line (line-anchored) up to the next `## ` heading, or undefined. */
function sectionOf(markdown, heading) {
  const match = heading.exec(markdown);
  if (!match) return undefined;
  const rest = markdown.slice(match.index + match[0].length);
  const end = rest.search(NEXT_SECTION);
  return end < 0 ? rest : rest.slice(0, end);
}

/** A table cell's lead: its first bold run if it opens with one, else its start, trimmed to a line. */
function decisionSummary(cell) {
  const bold = /^\*\*(.+?)\*\*/.exec(cell);
  const text = (bold ? bold[1] : cell).replace(/[*`]/g, '').replace(/[.:]$/, '');
  return text.length > DECISION_SUMMARY_MAX ? `${text.slice(0, DECISION_SUMMARY_MAX - 1)}…` : text;
}

/** `ID — summary` per row of the `| ID | Decision |` table, or of the first table of decision ids. */
function decisionTableRows(text) {
  const lines = text.split('\n');
  const header = lines.findIndex((line) => DECISION_HEADER.test(line));
  const first = header >= 0 ? header + 1 : lines.findIndex((line) => DECISION_ROW.test(line));
  if (first < 0) return [];
  const rows = [];
  for (let i = first; i < lines.length && lines[i].startsWith('|'); i++) {
    const match = DECISION_ROW.exec(lines[i]);
    if (match) rows.push(`${match[1]} — ${decisionSummary(match[2])}`);
  }
  return rows;
}

/**
 * The unreviewed decisions of a decisions.md planned unattended: `### D1 — title` headings under
 * `## Auto-confirmed`, an `| ID | Decision |` table there, or that table at the top of the file. Nothing when
 * the file never says auto-confirmed.
 * @param {string} markdown
 * @returns {string[]}
 */
export function autoConfirmedDecisions(markdown) {
  if (!/auto-confirmed/i.test(markdown)) return [];
  const section = sectionOf(markdown, AUTO_CONFIRMED_HEADING);
  const headings = [...(section ?? '').matchAll(/^### (.+)$/gm)].map((match) => match[1]);
  if (headings.length > 0) return headings;
  const tableAtTop = markdown.split('\n').some((line) => DECISION_HEADER.test(line));
  if (tableAtTop) return decisionTableRows(markdown);
  // Without the heading or the table, "auto-confirmed" is only mentioned (e.g. "none were").
  return section === undefined ? [] : decisionTableRows(section);
}

const backticked = (text) => [...text.matchAll(BACKTICKED_PATH)].map((match) => match[1]);

/**
 * Backticked paths of a task file's write-set (a `## Write-set` section or a `**Write-set:**` line).
 * @param {string} markdown
 * @returns {string[]}
 */
export function writeSetOf(markdown) {
  const section = sectionOf(markdown, WRITE_SET_HEADING);
  if (section !== undefined) return backticked(section);
  const line = WRITE_SET_LINE.exec(markdown);
  return line ? backticked(line[1]) : [];
}

/** Does a write-set entry name this path? Exact, a whole trailing path segment run, or a glob's
 * non-empty stem (`src/*` -> `src/`); a bare `*.md` names nothing rather than everything. */
function names(entry, path) {
  if (path === entry || path.endsWith(`/${entry}`)) return true;
  if (!entry.includes('*')) return path.startsWith(entry.endsWith('/') ? entry : `${entry}/`);
  const stem = entry.replace(/\*.*$/, '');
  return stem !== '' && path.startsWith(stem);
}

/**
 * Changed paths no write-set names. The brief dir, agent notes and `generatedFile` matches are exempt;
 * entries match by name, trailing path segments, a directory prefix, or the text before a `*` glob.
 * @param {string[]} changed
 * @param {string[]} writeSet
 * @param {string} briefDir
 * @param {RegExp} [generatedFile] project's generated-file pattern
 * @returns {string[]}
 */
export function outsideWriteSet(changed, writeSet, briefDir, generatedFile = NO_GENERATED_FILES) {
  if (writeSet.length === 0) return [];
  const named = (path) => writeSet.some((entry) => names(entry, path));
  return changed.filter(
    (path) => !path.startsWith(briefDir) && !AGENT_NOTES.test(path) && !generatedFile.test(path) && !named(path),
  );
}
