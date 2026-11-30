// The project report module ($IQ_CUSTOM_DIR/scripts/report.mjs) as the core may use it.
// Contract (decisions.md "Contract: report module"): every export is optional and typed. A missing,
// mistyped or throwing export never costs the whole report: it is dropped, or replaced by a section
// that says it failed.

const FAILED_TITLE = 'Project report failed';
const STATEFUL_FLAGS = /[gy]/g;

const isStringArray = (value) => Array.isArray(value) && value.every((item) => typeof item === 'string');

/** A RegExp without g/y, whose `lastIndex` would make `.test()` alternate between calls. */
function statelessRegExp(value) {
  if (!(value instanceof RegExp)) return undefined;
  return value.global || value.sticky ? new RegExp(value.source, value.flags.replace(STATEFUL_FLAGS, '')) : value;
}

/** One Section, or undefined when the value is not shaped like one. @returns {import('./render.mjs').Section} */
function sectionOf(value) {
  if (!value || typeof value.title !== 'string' || !Array.isArray(value.items)) return undefined;
  const cap = Number.isInteger(value.cap) && value.cap >= 0 ? value.cap : undefined;
  const empty = typeof value.empty === 'string' ? value.empty : undefined;
  return { title: value.title, items: value.items.map(String), empty, cap };
}

const failedSection = (what, error) => ({ title: FAILED_TITLE, items: [`${what}: ${error?.message ?? error}`] });

/** Calls a project section export; its sections, or one section naming the failure. */
function sectionsFrom(fn, name, ctx) {
  if (typeof fn !== 'function') return [];
  try {
    const result = fn(ctx);
    if (!Array.isArray(result)) return [failedSection(name, 'did not return an array')];
    return result.map(sectionOf).filter(Boolean);
  } catch (error) {
    return [failedSection(name, error)];
  }
}

/**
 * The checked view of a project module.
 * @param {object} mod the imported module namespace, or {}
 * @param {Error} [loadError] why the import failed, if it did
 */
export function projectOf(mod, loadError) {
  return {
    generatedFile: statelessRegExp(mod.generatedFile),
    signingPrelude: isStringArray(mod.signingPrelude) ? mod.signingPrelude : undefined,
    extraSignCommands: isStringArray(mod.extraSignCommands) ? mod.extraSignCommands : undefined,
    writePrBody: mod.writePrBody === true,
    rulingsExcludeLabels: isStringArray(mod.rulingsExcludeLabels) ? mod.rulingsExcludeLabels : undefined,
    missionSections: (ctx) => sectionsFrom(mod.missionSections, 'missionSections', ctx),
    openSections: (ctx) => [
      ...(loadError ? [failedSection('report.mjs did not load', loadError)] : []),
      ...sectionsFrom(mod.openSections, 'openSections', ctx),
    ],
  };
}
