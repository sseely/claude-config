// The impure edge of the report entry: git and gh through spawnSync, so tests can shadow `gh` on PATH.
import { spawnSync } from 'node:child_process';
import { openSubIssueLines } from './epics.mjs';

const EXTERNAL_TIMEOUT_MS = 30_000;
// An upper bound, not an allocation: P's commits regenerate large survey JSON files.
const MAX_BUFFER = 1 << 28;
// Code review: gh lists at most this many issues and says nothing when it cuts
// off. Revisit if a queue label ever holds more than 200 open issues.
const ISSUE_LIMIT = '200';
const NAME_STATUS_FIELDS = 2;

/** stdout trimmed, or undefined when the command fails. */
export function run(command, args) {
  const result = spawnSync(command, args, {
    encoding: 'utf8', timeout: EXTERNAL_TIMEOUT_MS, maxBuffer: MAX_BUFFER,
  });
  return result.status === 0 ? result.stdout.trim() : undefined;
}

export const git = (...args) => run('git', args);
export const gh = (...args) => run('gh', args);
export const lines = (text) => (text ? text.split('\n').filter(Boolean) : []);

/** File text at a revision, or undefined. */
export const textAt = (sha, path) => git('show', `${sha}:${path}`);

/** Parsed JSON at a revision, or undefined when absent or invalid. */
export function jsonAt(sha, path) {
  const text = textAt(sha, path);
  if (text === undefined) return undefined;
  try {
    return JSON.parse(text);
  } catch {
    return undefined;
  }
}

const issueLine = (issue) => `#${issue.number} ${issue.title}`;

/** Issues from `gh issue list --json number,title,labels`, or undefined on a gh failure or bad JSON. */
function listWithLabels(label) {
  const out = gh('issue', 'list', '--label', label, '--state', 'open', '--limit', ISSUE_LIMIT,
    '--json', 'number,title,labels');
  if (out === undefined) return undefined;
  try {
    const issues = JSON.parse(out);
    return Array.isArray(issues) ? issues : undefined;
  } catch {
    return undefined;
  }
}

/**
 * `#N title` lines of open issues carrying a label; undefined when gh fails (never a false "none").
 * With `excludeLabels`, issues carrying any of those labels are left out (one gh query either way).
 */
export function issuesLabelled(label, excludeLabels = []) {
  if (excludeLabels.length === 0) {
    const out = gh('issue', 'list', '--label', label, '--state', 'open', '--limit', ISSUE_LIMIT,
      '--json', 'number,title', '--jq', '.[] | "#\\(.number) \\(.title)"');
    return out === undefined ? undefined : lines(out);
  }
  const issues = listWithLabels(label);
  const carries = (issue) => (issue.labels ?? []).some((l) => excludeLabels.includes(l?.name));
  return issues?.filter((issue) => !carries(issue)).map(issueLine);
}

/** The sub-issues each landed epic leaves open; undefined when gh fails or answers something unreadable. */
export function landedEpicsLeft(label) {
  const out = gh('issue', 'list', '--label', label, '--state', 'open', '--limit', ISSUE_LIMIT,
    '--json', 'number,title,url,subIssues');
  if (out === undefined) return undefined;
  try {
    return openSubIssueLines(JSON.parse(out));
  } catch {
    return undefined;
  }
}

/** `{status, path}` per file a commit changed (renames keep the new path; paths unquoted). */
export function nameStatus(sha) {
  return lines(git('-c', 'core.quotePath=false', 'show', '--name-status', '--format=', sha)).map((line) => {
    const fields = line.split('\t');
    return { status: fields[0], path: fields.length > NAME_STATUS_FIELDS ? fields.at(-1) : fields[1] };
  });
}
