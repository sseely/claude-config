#!/usr/bin/env node
// Shared morning report: what needs a person's eyes for every unpushed commit on the queue branch.
//   MISSION_BRANCH=<branch> IQ_CUSTOM_DIR=<dir> node mission-report.mjs <out-path> "<status line>"
// cwd is the queue tree. Env: MISSION_BRANCH (required), IQ_CUSTOM_DIR (project report.mjs, optional),
// IQ_DRIVER_DIR (snapshot path), IQ_CLAUDE_SHA, and the log dir from IQ_LOG_DIR / MISSION_LOG_DIR
// (default `<cwd>/.claude/mission-logs`). Project hooks: see decisions.md "Contract: report module".
// A failure anywhere still writes a short report with the status line and the error, then exits 1.
import { existsSync, readFileSync, realpathSync, renameSync, writeFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import {
  BASE_REF_PREFIX, FIRST_BASE_REF, autoConfirmedDecisions, haltedMissions, outsideWriteSet,
  prBody, prRange, prTitle, referencedIssues, renderReport, writeSetOf,
} from './report/core.mjs';
import { projectOf } from './report/project.mjs';
import { parseReviewTasks } from './report/review.mjs';
import { git, gh, issuesLabelled, jsonAt, landedEpicsLeft, lines, nameStatus, textAt } from './report/shell.mjs';

const BRIEF_PATH = /^plans\/([^/]+)\//;
const TASK_FILE = /(^|\/)T[^/]*\.md$/;
const PROJECT_REPORT = join('scripts', 'report.mjs');
const DECISIONS_FILE = 'decisions.md';
const JOURNAL_FILE = 'decision-journal.md';
const REVIEW_TASKS_SUFFIX = '-review-tasks.md';
const PR_BODY_FILE = 'pr-body.md';
const RUNNING_PREFIX = 'running';
const UNKNOWN = 'unknown';
const PATH_LIMIT = 15;
const DEFAULT_LOG_DIR = join('.claude', 'mission-logs');
// These name the same things as the bash libs (lib/labels.sh, lib/review.sh): keep them in step.
const RULING_LABEL = 'needs-ruling';
const PLANNED_LABEL = 'queue:planned';
const ON_BRANCH_LABEL = 'queue:on-branch';
const GH_FAILED = 'not checked: gh issue list failed';

const env = (name) => process.env[name];
const logDir = () => env('IQ_LOG_DIR') ?? env('MISSION_LOG_DIR') ?? resolve(DEFAULT_LOG_DIR);

/** The checked project module; a failed import is kept as a report section, not a crash. */
async function loadProject() {
  const file = env('IQ_CUSTOM_DIR') ? join(env('IQ_CUSTOM_DIR'), PROJECT_REPORT) : undefined;
  if (!file || !existsSync(file)) return projectOf({});
  try {
    return projectOf(await import(pathToFileURL(file).href));
  } catch (error) {
    return projectOf({}, error);
  }
}

/** Write-set entries of every task file in the brief, and its auto-confirmed decisions, at the mission's commit. */
function briefFacts(briefDir, sha) {
  if (!briefDir) return { decisions: [], writeSet: [], journal: undefined };
  const files = lines(git('ls-tree', '-r', '--name-only', sha, briefDir));
  const decisions = textAt(sha, `${briefDir}${DECISIONS_FILE}`);
  return {
    decisions: decisions === undefined ? [] : autoConfirmedDecisions(decisions),
    writeSet: files.filter((p) => TASK_FILE.test(p)).flatMap((p) => writeSetOf(textAt(sha, p) ?? '')),
    journal: files.includes(`${briefDir}${JOURNAL_FILE}`) ? `${briefDir}${JOURNAL_FILE}` : undefined,
  };
}

/** The review facts for a brief: counts, refuted findings, halt reason; undefined without a file. */
function reviewOf(brief) {
  const file = brief ? join(logDir(), `${brief}${REVIEW_TASKS_SUFFIX}`) : undefined;
  return file && existsSync(file) ? parseReviewTasks(readFileSync(file, 'utf8')) : undefined;
}

const coreSections = (outside, decisions, review) => [
  { title: 'Changed outside the write-set', items: outside, empty: 'none', cap: PATH_LIMIT },
  { title: 'Auto-confirmed decisions', items: decisions, empty: 'none' },
  ...(review?.halted ? [{ title: 'Review halted', items: [review.halted] }] : []),
];

/** One mission: core sections, project sections, review facts. */
function missionOf(sha, project) {
  const entries = nameStatus(sha);
  const changed = entries.map((e) => e.path);
  const brief = changed.map((p) => BRIEF_PATH.exec(p)?.[1]).find(Boolean);
  const briefDir = brief ? `plans/${brief}/` : undefined;
  const facts = briefFacts(briefDir, sha);
  const review = reviewOf(brief);
  const outside = outsideWriteSet(changed, facts.writeSet, briefDir ?? '', project.generatedFile);
  const ctx = { sha, base: `${sha}^`, changed, entries, git, textAt, jsonAt, briefDir };
  return {
    brief,
    review,
    mission: {
      ...commitFacts(sha),
      sections: [...coreSections(outside, facts.decisions, review), ...project.missionSections(ctx)],
      journal: facts.journal,
      review: review && { fixed: review.fixed, refuted: review.refutedCount },
    },
  };
}

/** A commit's short sha, subject and shortstat line. */
const commitFacts = (sha) => ({
  sha: git('rev-parse', '--short', sha) ?? sha,
  subject: git('log', '-1', '--format=%s', sha) ?? UNKNOWN,
  stat: lines(git('show', '--shortstat', '--format=', sha))[0]?.trim() ?? 'no changes',
});

/** Title and body over the whole branch (what the PR shows). Writes the body beside the report. */
function writePr(out, branch) {
  const range = prRange(branch);
  const messages = (git('log', '--format=%B%x00', range) ?? '').split('\0');
  const issues = referencedIssues(messages);
  const bodyFile = join(dirname(resolve(out)), PR_BODY_FILE);
  writeAtomic(bodyFile, prBody(lines(git('log', '--reverse', '--format=%s', range)), issues));
  return { title: prTitle(issues), bodyFile };
}

/** Readers never see a half-written file. */
function writeAtomic(file, text) {
  const temp = `${file}.${process.pid}.tmp`;
  writeFileSync(temp, text);
  renameSync(temp, file);
}

const driverLine = () => `${env('IQ_CLAUDE_SHA') ?? UNKNOWN}, snapshot ${env('IQ_DRIVER_DIR') ?? UNKNOWN}`;
const labelled = (label, exclude) => issuesLabelled(label, exclude) ?? [GH_FAILED];

/** The unpushed mission shas; throws when git cannot list them (an empty list would read as "nothing"). */
function unpushed(branch) {
  const pushedRef = `origin/${branch}`;
  const pushed = git('rev-parse', '--quiet', '--verify', pushedRef) !== undefined;
  const baseRef = pushed ? pushedRef : FIRST_BASE_REF;
  const listed = git('rev-list', '--reverse', `${baseRef}..${branch}`);
  if (listed === undefined) throw new Error(`git rev-list ${baseRef}..${branch} failed`);
  return { pushed, baseRef, shas: lines(listed) };
}

async function build(out, status, branch) {
  const project = await loadProject();
  const { pushed, baseRef, shas } = unpushed(branch);
  const running = status.startsWith(RUNNING_PREFIX) ? status : undefined;
  const found = shas.map((sha) => missionOf(sha, project));
  return renderReport({
    branch, status, running, baseRef, pushed, driver: driverLine(),
    halted: running ? [] : haltedMissions(lines(git('for-each-ref', '--format=%(refname)', BASE_REF_PREFIX))),
    pr: project.writePrBody ? writePr(out, branch) : undefined,
    missions: found.map((f) => f.mission),
    rulings: labelled(RULING_LABEL, project.rulingsExcludeLabels),
    planned: labelled(PLANNED_LABEL),
    epicsLeft: landedEpicsLeft(ON_BRANCH_LABEL) ?? [GH_FAILED],
    refuted: found.flatMap((f) => (f.review?.refuted ?? []).map((r) => `${f.brief}: ${r}`)),
    extraOpen: project.openSections({ git, gh, issuesLabelled }),
    prelude: project.signingPrelude,
    extraCommands: project.extraSignCommands,
  });
}

/** The report that is still written when building the real one failed. */
const fallbackReport = (branch, status, error) => [
  `# Morning report, ${branch}`, `**Status:** ${status}`, `**Driver:** ${driverLine()}`,
  `**The full report failed:** ${error?.message ?? error}`,
  'Do not sign or push from this report; read the driver output.', '',
].join('\n\n');

export async function main([out, status = UNKNOWN]) {
  const branch = env('MISSION_BRANCH');
  if (!out || !branch) throw new Error('usage: MISSION_BRANCH=<branch> mission-report.mjs <out> "<status>"');
  try {
    writeAtomic(out, await build(out, status, branch));
  } catch (error) {
    writeAtomic(out, fallbackReport(branch, status, error));
    throw error;
  }
}

// Real paths on both sides: symlinked invocations and macOS temp dirs differ otherwise.
if (process.argv[1] && import.meta.url === pathToFileURL(realpathSync(process.argv[1])).href) {
  await main(process.argv.slice(2));
}
