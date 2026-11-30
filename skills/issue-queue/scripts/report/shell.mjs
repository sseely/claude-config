// The impure edge of the report entry: git and gh through spawnSync, so tests can shadow `gh` on PATH.
import { spawnSync } from 'node:child_process';

const EXTERNAL_TIMEOUT_MS = 30_000;
const MAX_BUFFER = 1 << 28;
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

/** `#N title` lines of open issues carrying a label. */
export function issuesLabelled(label) {
  return lines(gh('issue', 'list', '--label', label, '--state', 'open', '--limit', ISSUE_LIMIT,
    '--json', 'number,title', '--jq', '.[] | "#\\(.number) \\(.title)"'));
}

/** `{status, path}` per file a commit changed (renames keep the new path). */
export function nameStatus(sha) {
  return lines(git('show', '--name-status', '--format=', sha)).map((line) => {
    const fields = line.split('\t');
    return { status: fields[0], path: fields.length > NAME_STATUS_FIELDS ? fields.at(-1) : fields[1] };
  });
}
