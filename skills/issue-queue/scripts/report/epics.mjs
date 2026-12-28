// Pure: what an epic that landed (`queue:on-branch`) leaves open. Input rows come from
// `gh issue list --json number,title,url,subIssues`. The driver relabels only the issue it ran, and a
// mission may resolve only some sub-issues, so the report lists the rest for a person to judge.

const ISSUE_URL = /^https:\/\/[^/]+\/([^/]+\/[^/]+)\/issues\/(\d+)$/;
const OPEN = 'OPEN';

const repoOf = (url) => ISSUE_URL.exec(url)?.[1];

/** `#N`, or `owner/repo#N` when the sub-issue is in another repository. */
const refOf = (sub, epic) => (repoOf(sub.url) === repoOf(epic.url) ? `#${sub.number}` : `${repoOf(sub.url)}#${sub.number}`);

/**
 * One line per landed issue with sub-issues still open. A sub-issue that is itself in `landed` is on
 * the branch too, so it is not left over. Throws on a row without `subIssues.nodes`.
 * @param {{number: number, title: string, url: string,
 *   subIssues: {nodes: {number: number, state: string, url: string}[], totalCount: number}}[]} landed
 * @returns {string[]}
 */
export function openSubIssueLines(landed) {
  const onBranch = new Set(landed.map((issue) => issue.url));
  return landed.flatMap((epic) => {
    const left = epic.subIssues.nodes.filter((sub) => sub.state === OPEN && !onBranch.has(sub.url));
    if (left.length === 0) return [];
    const refs = left.map((sub) => refOf(sub, epic)).join(', ');
    return [`#${epic.number} ${epic.title}: ${left.length} of ${epic.subIssues.totalCount} open: ${refs}`];
  });
}
