// Unit tests for the shared report core (pure functions only).
//   node --test skills/issue-queue/scripts/tests/
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import {
  autoConfirmedDecisions, writeSetOf, outsideWriteSet, signingAdvice, renderReport, renderMission,
  referencedIssues, issueRanges, prTitle, prBody, closesLines, haltedMissions,
  prRange, reviewLine, inline,
} from '../report/core.mjs';
import { projectOf } from '../report/project.mjs';

const PR = { title: 'chore: issue queue (2 missions, #7, #9)', bodyFile: '/l/pr-body.md' };
const BRANCH = 'chore/issue-queue';

test('autoConfirmedDecisions stops at the next section', () => {
  assert.deepEqual(autoConfirmedDecisions('# T\n## Auto-confirmed (unattended)\n### D1 — a\ntext\n### D2 — b\n## Other\n### D3 — c\n'), ['D1 — a', 'D2 — b']);
});

test('autoConfirmedDecisions with none', () => assert.deepEqual(autoConfirmedDecisions('# T\n### D1\n'), []));

test('autoConfirmedDecisions reads decision tables, in the section or the whole file', () => {
  const section = '## Auto-confirmed (unattended)\n\nIntro.\n\n| ID  | Decision |\n| --- | -------- |\n' +
    '| W1  | **Scope.** One brief for 7g |\n| W2b | Plain `text`: more. |\n\n## Baseline\n| B1 | **Not this** |\n';
  assert.deepEqual(autoConfirmedDecisions(section), ['W1 — Scope', 'W2b — Plain text: more']);
  const titled = '# Decisions (auto-confirmed at planning)\n\n| ID | Decision |\n|----|----------|\n' +
    `| TR1 | **Evidence: one JVM recorder** per algorithm |\n| TR2 | ${'x'.repeat(120)} |\n\n| V1 | **Later table** |\n`;
  const rows = autoConfirmedDecisions(titled);
  assert.deepEqual(rows[0], 'TR1 — Evidence: one JVM recorder');
  assert.equal(rows.length, 2);
  assert.ok(rows[1].endsWith('…') && rows[1].length < 100);
  const split = '# D (auto-confirmed)\n\n| ID | Decision |\n|----|----------|\n| TR1 | **Evidence** a |\n| TR4 | **Staging** b |\n\n' +
    '## Auto-confirmed (unattended)\n\n| Row | Rejected options | Evidence |\n|---|---|---|\n| TR1 | goldens only | x |\n';
  assert.deepEqual(autoConfirmedDecisions(split), ['TR1 — Evidence', 'TR4 — Staging']);
});

test('autoConfirmedDecisions returns headings and tables both forms', () => {
  const md = '## Auto-confirmed\n| ID | Decision |\n|--|--|\n| A1 | **Table** row |\n';
  assert.deepEqual(autoConfirmedDecisions(md), ['A1 — Table']);
  assert.deepEqual(autoConfirmedDecisions('## Auto-confirmed\n### A2 — heading\n'), ['A2 — heading']);
});

test('writeSetOf reads only its section', () => {
  assert.deepEqual(writeSetOf('`no`\n## Write-set\n- `a/b.ts`\n- `c.ts`\n## Next\n`x`'), ['a/b.ts', 'c.ts']);
});

test('writeSetOf reads a section or a Write-set line', () => {
  assert.deepEqual(writeSetOf('`no`\n## Write-set\n- `a/b.ts`\n## Next\n`x`'), ['a/b.ts']);
  assert.deepEqual(writeSetOf('**Task:** `no`\n\n**Write-set:** `src/a.ts`, `src/b/*.ts`,\nnew tests beside them.\n**Read-set:** `c.ts`'), ['src/a.ts', 'src/b/*.ts']);
  assert.deepEqual(writeSetOf('nothing here'), []);
});

test('outsideWriteSet skips the brief and honours names', () => {
  assert.deepEqual(outsideWriteSet(['plans/m/x', 'a/b.ts', 'src/z.ts'], ['a/b.ts'], 'plans/m/'), ['src/z.ts']);
  assert.deepEqual(outsideWriteSet(['src/z.ts'], [], 'plans/m/'), []);
});

test('outsideWriteSet skips the brief, notes, generated files, and honours globs', () => {
  const changed = ['plans/m/x.md', 'src/a.ts', 'src/b/c.ts', 'src/z.ts', 'test/gen/p.json', '.agent-notes/m.md'];
  assert.deepEqual(outsideWriteSet(changed, ['src/a.ts', 'src/b/*.ts'], 'plans/m/', /^test\/gen\//), ['src/z.ts']);
  assert.deepEqual(outsideWriteSet(changed, ['src/a.ts', 'src/b/*.ts'], 'plans/m/'), ['src/z.ts', 'test/gen/p.json']);
});

test('signingAdvice holds while running or halted', () => {
  assert.match(signingAdvice({ running: 'running #1', halted: [], baseRef: 'x', pushed: false }), /Do not sign.*running #1/);
  assert.match(signingAdvice({ halted: ['#2'], baseRef: 'x', pushed: false }), /#2 halted/);
});

test('signingAdvice first time vs later', () => {
  const first = signingAdvice({ halted: [], baseRef: 'origin/main', pushed: false, workBranch: BRANCH });
  assert.match(first, /rebase --force-rebase -S origin\/main/);
  assert.match(first, /push -u origin chore\/issue-queue/);
  assert.match(first, /pr create --draft --base main --fill/);
  const later = signingAdvice({ halted: [], baseRef: 'o', pushed: true, workBranch: BRANCH });
  assert.match(later, /\ngit push\ngh pr create --draft --base main --fill\n/);
  assert.doesNotMatch(later, /pr edit/);
});

test('signingAdvice asks for gates through the injected prelude and extra commands', () => {
  const first = signingAdvice({
    halted: [], baseRef: 'origin/main', pushed: false, workBranch: BRANCH, pr: PR,
    prelude: ['Run the full survey first.'], extraCommands: ['npm run gate'],
  });
  assert.match(first, /^Run the full survey first\.\n```sh\n/);
  assert.match(first, /-S origin\/main\ngit push -u origin chore\/issue-queue\n/);
  assert.match(first, /gh pr create --draft --base main --title 'chore: issue queue \(2 missions, #7, #9\)' --body-file '\/l\/pr-body\.md'\nnpm run gate\n```$/);
  assert.doesNotMatch(first, /--fill/);
  const later = signingAdvice({ halted: [], baseRef: 'o', pushed: true, workBranch: BRANCH, pr: PR });
  assert.match(later, /git push\ngh pr create --draft --base main --title '[^']+' --body-file '\/l\/pr-body\.md'\n/);
  assert.doesNotMatch(later, /pr edit/);
});

test('referencedIssues collects Refs/Closes/Fixes/Subsumes footers, sorted and unique', () => {
  const messages = ['fix(a): x\n\nwhy #99 matters\n\nRefs: #185\n', 'docs: y\n', 'fix(b): z\n\nRefs: #174, #242\nCloses #185\nSubsumes: #150 #151\nFixes: #7\n'];
  assert.deepEqual(referencedIssues(messages), [7, 150, 151, 174, 185, 242]);
  assert.deepEqual(referencedIssues(['chore: nothing\n']), []);
});

test('issueRanges folds runs of three or more', () => {
  assert.equal(issueRanges([174, 175, 176, 177, 242, 258]), '#174–#177, #242, #258');
  assert.equal(issueRanges([7, 8, 10]), '#7, #8, #10');
  assert.equal(issueRanges([]), '');
});

test('prTitle is a Conventional Commits title that counts the missions', () => {
  assert.equal(prTitle([148, 149, 150]), 'chore: issue queue (3 missions, #148–#150)');
  assert.equal(prTitle([131]), 'chore: issue queue (1 mission, #131)');
  assert.equal(prTitle([]), 'chore: issue queue');
});

test('prBody lists the commits, then one Closes line per issue', () => {
  assert.equal(prBody(['fix(a): x', 'docs: y'], [174, 242]), '- **fix(a): x**\n- **docs: y**\n\nCloses #174\nCloses #242\n');
  assert.equal(prBody(['docs: y'], []), '- **docs: y**\n');
});

test('referencedIssues reads Refs and a combined ticket\'s Subsumes line, nothing else', () => {
  const message = 'fix(x): y\n\nSee #9 in the body.\n\nRefs: #200\nSubsumes: #150 #151\n';
  assert.deepEqual(referencedIssues([message]), [150, 151, 200]);
  assert.deepEqual(referencedIssues(['chore: no footer']), []);
  assert.deepEqual(referencedIssues([undefined]), []);
});

test('closesLines sorts, dedupes and formats across commits', () => {
  assert.deepEqual(closesLines(['Refs: #74', 'Refs: #72\nSubsumes: #74 #81', '']), ['Closes #72', 'Closes #74', 'Closes #81']);
});

test('prRange uses origin/main..branch', () => assert.equal(prRange(BRANCH), `origin/main..${BRANCH}`));

test('haltedMissions lists the mission base refs as issue numbers', () => {
  assert.deepEqual(haltedMissions(['refs/mission-base/12', 'refs/mission-base/40']), ['#12', '#40']);
});

test('reviewLine counts fixed and refuted', () => assert.equal(reviewLine({ fixed: 3, refuted: 1 }), 'Review: 3 fixed, 1 refuted'));

const mission = {
  sha: 'abc', subject: 'fix: x', stat: '1 file', journal: 'j.md', review: { fixed: 2, refuted: 1 },
  sections: [
    { title: 'Rows lost', items: [], empty: 'not measured, this commit re-ran no survey' },
    { title: 'Accepted', items: ['y'] },
    { title: 'Decisions nobody has reviewed', items: ['D1'] },
    { title: 'Outside', items: Array.from({ length: 5 }, (_, i) => `f${i}`), cap: 2 },
  ],
};

test('renderMission renders sections, caps, journal and review line', () => {
  const out = renderMission(mission);
  assert.match(out, /^### abc fix: x\n\n1 file/);
  assert.match(out, /\*\*Rows lost:\*\*\n- not measured/);
  assert.match(out, /\*\*Outside:\*\*\n- f0\n- f1\n- \.\.\.and 3 more/);
  assert.match(out, /Journal: `j\.md`/);
  assert.match(out, /Review: 2 fixed, 1 refuted/);
});

test('renderReport shows unmeasured honestly and lists rulings, halts and refuted findings', () => {
  const out = renderReport({
    branch: BRANCH, status: 'ok', missions: [mission], rulings: ['#1 r'], planned: ['m1'], halted: ['#9'],
    refuted: ['x.mjs:4 not a bug'], extraOpen: [{ title: 'Follow-ups', items: ['#5 f'] }], baseRef: 'b', pushed: true,
  });
  assert.match(out, /^# Morning report, chore\/issue-queue\n\n\*\*Status:\*\* ok/);
  assert.match(out, /Unpushed missions and commits:\*\* 1/);
  assert.match(out, /not measured/);
  assert.match(out, /- y/);
  assert.match(out, /- D1/);
  assert.match(out, /Rulings waiting on you:\*\*\n- #1 r/);
  assert.match(out, /Briefs written, not finished:\*\*\n- m1/);
  assert.match(out, /Missions halted part way:\*\*\n- #9/);
  assert.match(out, /Refuted review findings:\*\*\n- x\.mjs:4 not a bug/);
  assert.match(out, /Follow-ups:\*\*\n- #5 f/);
  assert.match(out, /## Sign and push\n\nDo not sign or push yet: #9 halted/);
  const clean = renderReport({ branch: BRANCH, status: 'ok', missions: [], halted: [], baseRef: 'b', pushed: true });
  assert.match(clean, /## Sign and push\n\n```sh\ngit rebase --force-rebase -S b\ngit push\ngh pr create --draft --base main --fill\n```\n$/);
  assert.match(clean, /Unpushed missions and commits:\*\* 0/);
});

test('the dead brief filters are gone', () => {
  const src = ['core', 'decisions', 'pr', 'render'].map((n) => readFileSync(new URL(`../report/${n}.mjs`, import.meta.url), 'utf8')).join('');
  assert.doesNotMatch(src, /decision-journal\.md|roadmap\.md/);
});

test('autoConfirmedDecisions: a mere mention without the heading or table is nothing', () => {
  assert.deepEqual(autoConfirmedDecisions('# T\nNo decisions were auto-confirmed.\n### D1 — reviewed\n'), []);
  assert.deepEqual(autoConfirmedDecisions('# T\n### Auto-confirmed\n### D1 — x\n'), []);
});

test('autoConfirmedDecisions: the heading must start a line', () => {
  assert.deepEqual(autoConfirmedDecisions('# T\nsee ## Auto-confirmed below\n### D9 — no\n'), []);
});

test('outsideWriteSet: a bare glob names nothing, a short name is not a suffix match', () => {
  assert.deepEqual(outsideWriteSet(['src/a.js', 'docs/b.md'], ['*.md'], 'plans/x/'), ['src/a.js', 'docs/b.md']);
  assert.deepEqual(outsideWriteSet(['src-evil/x.js', 'src/y.js'], ['src'], 'plans/x/'), ['src-evil/x.js']);
  assert.deepEqual(outsideWriteSet(['lib/data.js', 'lib/a.js'], ['a.js'], 'plans/x/'), ['lib/data.js']);
  assert.deepEqual(outsideWriteSet(['src/a/b.js', 'test/c.js'], ['src/*'], 'plans/x/'), ['test/c.js']);
});

test('inline keeps an item on one line and defuses code fences', () => {
  assert.equal(inline('a\n```\nb'), "a ''' b");
  assert.match(renderReport({ branch: BRANCH, status: 's', missions: [], baseRef: 'b', pushed: true,
    rulings: ['#3 title\n```sh\nrm -rf /'] }), /- #3 title '''sh rm -rf \//);
});

test('renderReport puts the driver line under the status', () => {
  const out = renderReport({ branch: BRANCH, status: 's', driver: 'abc, snapshot /x', missions: [], baseRef: 'b', pushed: true });
  assert.match(out, /\*\*Status:\*\* s\n\n\*\*Driver:\*\* abc, snapshot \/x\n\n\*\*Unpushed/);
});

test('projectOf drops mistyped exports and strips g/y from generatedFile', () => {
  const p = projectOf({ generatedFile: /^gen\//g, signingPrelude: 'not an array', writePrBody: 'yes', extraSignCommands: [1] });
  assert.equal(p.signingPrelude, undefined);
  assert.equal(p.extraSignCommands, undefined);
  assert.equal(p.writePrBody, false);
  assert.equal(p.generatedFile.flags.includes('g'), false);
  assert.equal(['gen/a', 'gen/b', 'gen/c'].every((path) => p.generatedFile.test(path)), true);
  assert.deepEqual(projectOf({}).missionSections({}), []);
});

test('projectOf keeps a string-array rulingsExcludeLabels and drops anything else', () => {
  assert.deepEqual(projectOf({ rulingsExcludeLabels: ['a'] }).rulingsExcludeLabels, ['a']);
  assert.equal(projectOf({ rulingsExcludeLabels: 'a' }).rulingsExcludeLabels, undefined);
  assert.equal(projectOf({ rulingsExcludeLabels: [1] }).rulingsExcludeLabels, undefined);
  assert.equal(projectOf({}).rulingsExcludeLabels, undefined);
});

test('projectOf turns a throwing or malformed section export into one failure section', () => {
  const p = projectOf({
    missionSections: () => { throw new Error('boom'); },
    openSections: () => [{ title: 'ok', items: ['a', 2] }, { title: 'bad' }, null],
  });
  assert.deepEqual(p.missionSections({}), [{ title: 'Project report failed', items: ['missionSections: boom'] }]);
  assert.deepEqual(p.openSections({}), [{ title: 'ok', items: ['a', '2'], empty: undefined, cap: undefined }]);
  assert.deepEqual(projectOf({ openSections: () => 'x' }).openSections({}),
    [{ title: 'Project report failed', items: ['openSections: did not return an array'] }]);
  assert.match(projectOf({}, new Error('syntax')).openSections({})[0].items[0], /did not load: syntax/);
});
