#!/usr/bin/env node
// Shared morning report: what needs a person's eyes for every unpushed commit on the queue branch.
//   MISSION_BRANCH=<branch> IQ_CUSTOM_DIR=<dir> node mission-report.mjs <out-path> "<status line>"
// cwd is the queue tree. Env: MISSION_BRANCH (required), IQ_CUSTOM_DIR (project report.mjs, optional),
// IQ_DRIVER_DIR (snapshot path), IQ_CLAUDE_SHA, and the log dir from IQ_LOG_DIR / MISSION_LOG_DIR
// (default `<cwd>/.claude/mission-logs`). Project hooks: see decisions.md "Contract: report module".
import { existsSync, readdirSync, readFileSync, realpathSync, writeFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import {
  BASE_REF_PREFIX, FIRST_BASE_REF, autoConfirmedDecisions, haltedMissions, outsideWriteSet,
  prBody, prRange, prTitle, referencedIssues, renderReport, writeSetOf,
} from './report/core.mjs';
import { parseReviewTasks } from './report/review.mjs';
import { git, gh, issuesLabelled, jsonAt, lines, nameStatus, textAt } from './report/shell.mjs';

const BRIEF_PATH = /^plans\/([^/]+)\//;
const TASK_FILE = /(^|\/)T[^/]*\.md$/;
const PROJECT_REPORT = join('scripts', 'report.mjs');
const REVIEW_TASKS_SUFFIX = '-review-tasks.md';
const PR_BODY_FILE = 'pr-body.md';
const RUNNING_PREFIX = 'running';
const UNKNOWN = 'unknown';
const PATH_LIMIT = 15;
const DEFAULT_LOG_DIR = join('.claude', 'mission-logs');

const env = (name) => process.env[name];
const logDir = () => env('IQ_LOG_DIR') ?? env('MISSION_LOG_DIR') ?? resolve(DEFAULT_LOG_DIR);
const filesUnder = (dir) => (existsSync(dir) ? readdirSync(dir, { recursive: true }).map(String) : []);

/** The project's report module, or `{}` when it has none (core-only). */
async function loadProject() {
  const file = env('IQ_CUSTOM_DIR') ? join(env('IQ_CUSTOM_DIR'), PROJECT_REPORT) : undefined;
  return file && existsSync(file) ? import(pathToFileURL(file).href) : {};
}

/** Write-set entries of every task file in the brief, and its auto-confirmed decisions. */
function briefFacts(briefDir) {
  if (!briefDir) return { decisions: [], writeSet: [], journal: undefined };
  const decisionsFile = join(briefDir, 'decisions.md');
  return {
    decisions: existsSync(decisionsFile) ? autoConfirmedDecisions(readFileSync(decisionsFile, 'utf8')) : [],
    writeSet: filesUnder(briefDir).filter((p) => TASK_FILE.test(p))
      .flatMap((p) => writeSetOf(readFileSync(join(briefDir, p), 'utf8'))),
    journal: ['decision-journal.md'].map((f) => join(briefDir, f)).find((f) => existsSync(f)),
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
  const facts = briefFacts(briefDir);
  const review = reviewOf(brief);
  const outside = outsideWriteSet(changed, facts.writeSet, briefDir ?? '', project.generatedFile);
  const ctx = { sha, base: `${sha}^`, changed, entries, git, textAt, jsonAt, briefDir };
  return {
    brief,
    review,
    mission: {
      sha: git('rev-parse', '--short', sha),
      subject: git('log', '-1', '--format=%s', sha),
      stat: lines(git('show', '--shortstat', '--format=', sha))[0]?.trim() ?? 'no changes',
      sections: [...coreSections(outside, facts.decisions, review), ...(project.missionSections?.(ctx) ?? [])],
      journal: facts.journal,
      review: review && { fixed: review.fixed, refuted: review.refuted.length },
    },
  };
}

/** Title and body over the whole branch (what the PR shows). Writes the body beside the report. */
function writePr(out, branch) {
  const range = prRange(branch);
  const messages = (git('log', '--format=%B%x00', range) ?? '').split('\0');
  const issues = referencedIssues(messages);
  const bodyFile = join(dirname(resolve(out)), PR_BODY_FILE);
  writeFileSync(bodyFile, prBody(lines(git('log', '--reverse', '--format=%s', range)), issues));
  return { title: prTitle(issues), bodyFile };
}

/** The driver identity line, spliced under the status so the report names what produced it. */
function withDriverHeader(report) {
  const header = `**Driver:** ${env('IQ_CLAUDE_SHA') ?? UNKNOWN}, snapshot ${env('IQ_DRIVER_DIR') ?? UNKNOWN}`;
  return report.replace('\n\n**Unpushed', `\n\n${header}\n\n**Unpushed`);
}

export async function main([out, status = UNKNOWN]) {
  const branch = env('MISSION_BRANCH');
  if (!out || !branch) throw new Error('usage: MISSION_BRANCH=<branch> mission-report.mjs <out> "<status>"');
  const project = await loadProject();
  const pushedRef = `origin/${branch}`;
  const pushed = git('rev-parse', '--quiet', '--verify', pushedRef) !== undefined;
  const baseRef = pushed ? pushedRef : FIRST_BASE_REF;
  const shas = lines(git('rev-list', '--reverse', `${baseRef}..${branch}`));
  const running = status.startsWith(RUNNING_PREFIX) ? status : undefined;
  const found = shas.map((sha) => missionOf(sha, project));
  const ctx = { git, gh, issuesLabelled };
  const report = renderReport({
    branch, status, running, baseRef, pushed,
    halted: running ? [] : haltedMissions(lines(git('for-each-ref', '--format=%(refname)', BASE_REF_PREFIX))),
    pr: writePrOrNothing(out, branch, project),
    missions: found.map((f) => f.mission),
    rulings: issuesLabelled('needs-ruling'),
    planned: issuesLabelled('queue:planned'),
    refuted: found.flatMap((f) => (f.review?.refuted ?? []).map((r) => `${f.brief}: ${r}`)),
    extraOpen: project.openSections?.(ctx) ?? [],
    prelude: project.signingPrelude,
    extraCommands: project.extraSignCommands,
  });
  writeFileSync(out, withDriverHeader(report));
}

const writePrOrNothing = (out, branch, project) => (project.writePrBody ? writePr(out, branch) : undefined);

// Real paths on both sides: symlinked invocations and macOS temp dirs differ otherwise.
if (process.argv[1] && import.meta.url === pathToFileURL(realpathSync(process.argv[1])).href) {
  await main(process.argv.slice(2));
}
