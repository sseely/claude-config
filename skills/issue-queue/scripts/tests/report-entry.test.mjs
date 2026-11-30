// Tests for the shared report entry (mission-report.mjs) and its review-tasks parser.
//   node --test 'skills/issue-queue/scripts/tests/*.test.mjs'
// Runs the CLI against temp git repos; gh is a stub script first on PATH (no network, no real gh).
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, symlinkSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';
import { parseReviewTasks } from '../report/review.mjs';

const HERE = dirname(fileURLToPath(import.meta.url));
const CLI = join(HERE, '..', 'mission-report.mjs');
const BRANCH = 'chore/issue-queue';
const SHA = 'abc1234cafe';
const SNAPSHOT = '/logs/driver-snapshot/4242';
const BRIEF = 'demo-brief';
const REVIEW_FILE = [
  '# Code review tasks', '## Critical', '- [x] a.js:1 null deref', '- [x] b.js:2 off by one',
  '## Warning', '1. c.js:3 stale comment', '## Refuted findings', '- d.js:4 not a bug, see e.js:9', '',
].join('\n');

const sh = (cwd, cmd, args, env = {}) =>
  spawnSync(cmd, args, { cwd, encoding: 'utf8', env: { ...process.env, ...env } });

/** A queue repo: main pushed (as origin/main ref), one mission commit on `branch`. */
function fixture(branch = BRANCH) {
  const root = mkdtempSync(join(tmpdir(), 'iq-report-'));
  const repo = join(root, 'repo');
  const bin = join(root, 'bin');
  mkdirSync(repo);
  mkdirSync(bin);
  writeFileSync(join(bin, 'gh'), '#!/bin/sh\nexit 0\n', { mode: 0o755 });
  const git = (...args) => sh(repo, 'git', ['-c', 'commit.gpgsign=false', ...args]);
  git('init', '-q', '-b', 'main');
  git('config', 'user.email', 't@example.com');
  git('config', 'user.name', 'T');
  writeFileSync(join(repo, 'README.md'), 'x\n');
  git('add', '-A');
  git('commit', '-qm', 'init');
  git('update-ref', 'refs/remotes/origin/main', 'HEAD');
  git('checkout', '-q', '-b', branch);
  mkdirSync(join(repo, 'plans', BRIEF), { recursive: true });
  writeFileSync(join(repo, 'plans', BRIEF, 'T1.md'), '## Write-set\n\n- `src/a.js`\n');
  mkdirSync(join(repo, 'src'));
  writeFileSync(join(repo, 'src', 'a.js'), 'a\n');
  writeFileSync(join(repo, 'stray.txt'), 's\n');
  git('add', '-A');
  git('commit', '-qm', 'feat: mission one\n\nRefs: #5');
  return { root, repo, bin, git, out: join(root, 'report.md'), logs: join(root, 'logs'), custom: join(root, 'custom') };
}

function run(fx, status = 'done', extra = {}, entry = CLI) {
  mkdirSync(fx.logs, { recursive: true });
  const env = {
    PATH: `${fx.bin}:${process.env.PATH}`, MISSION_BRANCH: BRANCH, MISSION_LOG_DIR: fx.logs,
    IQ_CUSTOM_DIR: fx.custom, IQ_DRIVER_DIR: SNAPSHOT, IQ_CLAUDE_SHA: SHA, ...extra,
  };
  const result = sh(fx.repo, process.execPath, [entry, fx.out, status], env);
  assert.equal(result.status, 0, result.stderr);
  return existsSync(fx.out) ? readFileSync(fx.out, 'utf8') : undefined;
}

test('parseReviewTasks counts fixed items and lists refuted ones', () => {
  assert.deepEqual(parseReviewTasks(REVIEW_FILE), {
    fixed: 3, refuted: ['d.js:4 not a bug, see e.js:9'], halted: undefined,
  });
});

test('parseReviewTasks: a REVIEW line overrides the counts and carries a halt', () => {
  assert.equal(parseReviewTasks('- x\nREVIEW: done 7 0\n').fixed, 7);
  assert.equal(parseReviewTasks('- x\nREVIEW: halted needs a ruling\n').halted, 'needs a ruling');
  assert.deepEqual(parseReviewTasks(''), { fixed: 0, refuted: [], halted: undefined });
});

test('report is written when invoked through a symlink', () => {
  const fx = fixture();
  const link = join(fx.root, 'link.mjs');
  symlinkSync(CLI, link);
  const report = run(fx, 'done', {}, link);
  assert.match(report, /^# Morning report, chore\/issue-queue/);
  assert.match(report, /### [0-9a-f]+ feat: mission one/);
});

test('core-only report without a project module', () => {
  const fx = fixture();
  const report = run(fx);
  assert.match(report, /\*\*Status:\*\* done/);
  assert.match(report, /\*\*Unpushed missions and commits:\*\* 1/);
  assert.match(report, /git rebase --force-rebase -S origin\/main/);
  assert.match(report, /Changed outside the write-set:\*\*\n- stray\.txt/);
  assert.equal(existsSync(join(fx.root, 'pr-body.md')), false);
});

test('header names IQ_CLAUDE_SHA and the snapshot path', () => {
  const report = run(fixture());
  assert.match(report, new RegExp(`\\*\\*Driver:\\*\\* ${SHA}, snapshot ${SNAPSHOT}`));
});

test('project module exports are all included', () => {
  const fx = fixture();
  mkdirSync(join(fx.custom, 'scripts'), { recursive: true });
  writeFileSync(join(fx.custom, 'scripts', 'report.mjs'), [
    'export const generatedFile = /^stray\\.txt$/;',
    "export const signingPrelude = ['PRELUDE-LINE'];",
    "export const extraSignCommands = ['npm run extra:gate'];",
    'export const writePrBody = true;',
    'export const missionSections = (ctx) => [{ title: `Mine ${ctx.base.endsWith(\"^\")} ${ctx.entries[0].status}`,',
    "  items: [ctx.changed.join('|'), String(typeof ctx.git), String(ctx.briefDir)] }];",
    "export const openSections = (ctx) => [{ title: 'Project open', items: [`${typeof ctx.gh}${typeof ctx.issuesLabelled}`] }];",
  ].join('\n'));
  const report = run(fx);
  assert.match(report, /PRELUDE-LINE/);
  assert.match(report, /npm run extra:gate/);
  assert.match(report, /\*\*Mine true A:\*\*\n- plans\/demo-brief\/T1\.md\|src\/a\.js\|stray\.txt/);
  assert.match(report, /- function\n- plans\/demo-brief\//);
  assert.match(report, /\*\*Project open:\*\*\n- functionfunction/);
  assert.match(report, /Changed outside the write-set:\*\*\n- none/);
  const body = readFileSync(join(fx.root, 'pr-body.md'), 'utf8');
  assert.match(body, /- \*\*feat: mission one\*\*/);
  assert.match(body, /Closes #5/);
  assert.match(report, /--body-file '[^']*pr-body\.md'/);
});

test('review line and refuted findings render from the review-tasks file', () => {
  const fx = fixture();
  mkdirSync(fx.logs, { recursive: true });
  writeFileSync(join(fx.logs, `${BRIEF}-review-tasks.md`), REVIEW_FILE);
  const report = run(fx);
  assert.match(report, /Review: 3 fixed, 1 refuted/);
  assert.match(report, /\*\*Refuted review findings:\*\*\n- demo-brief: d\.js:4 not a bug, see e\.js:9/);
});

test('a halted review surfaces its reason; no file means no review line', () => {
  const fx = fixture();
  assert.doesNotMatch(run(fx), /Review: /);
  mkdirSync(fx.logs, { recursive: true });
  writeFileSync(join(fx.logs, `${BRIEF}-review-tasks.md`), '- x\nREVIEW: halted gates red\n');
  assert.match(run(fx), /Review halted:\*\*\n- gates red/);
});

test('a running status is do-not-sign mode and hides halted missions', () => {
  const fx = fixture();
  fx.git('update-ref', 'refs/mission-base/9', 'HEAD');
  const running = run(fx, 'running after-queue checks');
  assert.match(running, /Do not sign or push yet: running after-queue checks\./);
  assert.doesNotMatch(running, /```sh/);
  assert.match(run(fx), /Do not sign or push yet: #9 halted part way/);
});

test('report lists rulings and planned issues from gh', () => {
  const fx = fixture();
  writeFileSync(join(fx.bin, 'gh'), [
    '#!/bin/sh', 'case "$*" in', '*needs-ruling*) echo "#3 ruling me";;', '*queue:planned*) echo "#4 planned one";;', 'esac', '',
  ].join('\n'), { mode: 0o755 });
  const report = run(fx);
  assert.match(report, /Rulings waiting on you:\*\*\n- #3 ruling me/);
  assert.match(report, /Briefs written, not finished:\*\*\n- #4 planned one/);
});

test('MISSION_BRANCH selects the diffed branch', () => {
  const fx = fixture('feature/other');
  const report = run(fx, 'done', { MISSION_BRANCH: 'feature/other' });
  assert.match(report, /^# Morning report, feature\/other/);
  assert.match(report, /feat: mission one/);
  assert.match(report, /git push -u origin feature\/other/);
});
