---
name: powerpoint-addin-setup
description: Scaffold a PowerPoint Office Add-in (task pane and optional content surface) into an existing Vite + React project, covering HTTPS dev certs, manifest generation, React entry points, Vite config, and the wef manifest sync for sideloading.
user-invocable: true
allowed-tools: Read, Write, Edit, Bash, Glob, Grep, WebFetch, WebSearch
disable-model-invocation: true
model: sonnet
---

# /powerpoint-addin-setup

Scaffold a PowerPoint Office Add-in into an existing Vite + React project:
HTTPS dev cert (the step everyone forgets), manifest, HTML and React entry
points, Vite config, macOS wef sync, and sideloading.

Run after the main Vite + React project exists; the add-in shares its dev
server and build output.

---

## Step 0 — Resume check

Read `~/.claude/skills/_shared/progress-protocol.md` and run its resume
check now for progress file `.powerpoint-addin-setup-progress.md`. On resume,
skip Step 1 (inputs); jump to the first unchecked id. If no progress file
exists, continue to Step 1. Follow the protocol's step execution policy for
every step.


---

## Step 1 — Gather inputs

Ask before doing any work:

1. **Add-in display name** — shown in the ribbon/store. E.g. "Knowvah Live Polling".
2. **Provider name** — company/publisher. E.g. "Knowvah".
3. **Ribbon button label** — short label opening the task pane. E.g. "Live Polling".
4. **Ribbon button tooltip** — one sentence on what the button does.
5. **Support URL** — E.g. `https://myapp.com/support`.
6. **Surfaces needed** — Task pane only / Both (content surface = an iframe
   embedded in a slide).
7. **Dev server port** — default `3000`; change only on conflict.
8. **Backend proxy port** — default `8787` (Cloudflare Worker).
9. **Existing `vite.config.ts`?** — replace it or merge the add-in changes.
10. **Existing `onebox.sh` or equivalent dev startup script?** — create one or
    add the wef sync snippet.

After all questions are answered, write `.powerpoint-addin-setup-progress.md` in the
working directory before doing any further work:

```
# PowerPoint-Addin-Setup Progress
repo_root: <git rev-parse --show-toplevel, else pwd>
started: <ISO 8601 timestamp>
collected_inputs: true

## Inputs
<record each collected input as a key: value line>

## Steps
- [ ] install-dependencies
- [ ] install-dev-cert
- [ ] create-directory-structure
- [ ] write-manifest
- [ ] write-html-entry-points
- [ ] write-react-entry-points
- [ ] update-vite-config
- [ ] add-typescript-types
- [ ] wire-wef-sync
- [ ] verify
```

---

## Step 1b — Verify the Office Add-in manifest schema against current docs

The unified (JSON) and XML manifests are on different tracks. Before
templating, WebFetch the current schema reference and confirm the element
names, required `Hosts`/`Requirements` entries, and permission values the
templates use:

- Manifest reference — https://learn.microsoft.com/office/dev/add-ins/develop/add-in-manifests
- Task pane add-ins — https://learn.microsoft.com/office/dev/add-ins/design/task-pane-add-ins

If anything changed, update the templated values first.

---

## Step 2 — Install dependencies

```bash
cd ui   # or wherever your Vite project root is
npm install office-addin-dev-certs @types/office-js --save-dev
```

`office-addin-dev-certs` generates the localhost cert (Step 3); `@types/office-js`
types the `Office` global. Skip packages already in `package.json`.

Mark `- [x] install-dependencies`.

---

## Step 3 — Install and trust the dev certificate (user-run)

Office requires a system-trusted HTTPS cert even on localhost; without one
PowerPoint silently refuses to load the add-in (the most common "won't load"
cause). `office-addin-dev-certs install` changes the OS trust store (macOS
Keychain, login-password prompt), so **the agent must never run `install` or
`uninstall`** — the user runs them. Once per machine, not per project.

1. Print `npx office-addin-dev-certs install` and ask the user to run it in
   their own terminal (in Claude Code: `! npx office-addin-dev-certs install`).
2. Pause until the user confirms it finished.
3. Run the read-only `npx office-addin-dev-certs verify` and report. Expected: `Certificates are trusted by the system.` If it fails, show the
   output and ask the user to re-run `install`; do not continue.

**If the cert expires or is untrusted later:** ask the user to run
`npx office-addin-dev-certs uninstall` then `... install` themselves, then
re-run `verify`.

Mark `- [x] install-dev-cert` only after `verify` passes.

---

## Step 4 — Create the directory structure

```
ui/addin/manifest.xml                 ← sideloaded into PowerPoint
ui/addin/taskpane/index.html          ← task pane HTML entry
ui/addin/content/index.html           ← ADAPT: omit if task pane only (Q6)
ui/src/addin/taskpane/{main,App}.tsx  ← Office.onReady → React root; UI
ui/src/addin/content/{main,App}.tsx   ← ADAPT: omit if task pane only
```

Mark `- [x] create-directory-structure`.

---

## Step 5 — Write the manifest

Copy from `templates/manifest.xml`. Replace every `XXXXXXXX` placeholder:

- `<Id>`: fresh GUID —
  `node -e "const {randomUUID}=require('crypto');console.log(randomUUID())"`
- `<ProviderName>` Q2; `<DisplayName>` Q1; `<Description>` Q4 (or expand);
  `<SupportUrl>` Q5
- Group id, Control id, TaskpaneId — add-in name with dots, no spaces (e.g.
  `Knowvah.Group`, `Knowvah.OpenTaskPane`, `Knowvah.TaskPane`)
- `Group.Label` Q2; `TaskPane.Label` Q3; `TaskPane.Tooltip` Q4

If Q6 = Task pane only: remove the `<AllFormFactors>` block containing
`PresentationContent` and the `<bt:Url id="ContentApp.Url">` Resources entry.

Write to `ui/addin/manifest.xml`.

Mark `- [x] write-manifest`.

---

## Step 6 — Write the HTML entry points

Copy `templates/taskpane_index.html` to `ui/addin/taskpane/index.html` and,
if Q6 = Both, `templates/content_index.html` to
`ui/addin/content/index.html`; replace `XXXXXXXX` in each `<title>` with the
add-in name.

**Critical:** load `office.js` from Microsoft's CDN in each HTML file; never
bundle it (breaks the add-in runtime).

Mark `- [x] write-html-entry-points`.

---

## Step 7 — Write the React entry points

**Task pane** — copy `templates/taskpane_main.tsx` to
`ui/src/addin/taskpane/main.tsx`; create placeholder
`ui/src/addin/taskpane/App.tsx`:

```tsx
export default function App() {
  return <div style={{ padding: 16 }}>Task pane loaded.</div>;
}
```

**Content surface** (if step 1 Q6 = Both) — copy `templates/content_main.tsx`
to `ui/src/addin/content/main.tsx`; create placeholder
`ui/src/addin/content/App.tsx` the same way, returning
`Content surface loaded.`

**Critical:** use `Office.onReady()`; never call `createRoot` before it fires
(Office APIs, incl. `document.settings`, are unavailable until then).

Mark `- [x] write-react-entry-points`.

---

## Step 8 — Update Vite config

Copy from `templates/vite.config.ts`. Adapt:

- `rollupOptions.input`: only the Q6 surfaces (drop `addin-content` if task
  pane only).
- Proxy ports per Q7 and Q8.
- Update or remove `manualChunks` to match actual dependencies.
- Remove the `@shared` alias if there is no `shared/` directory.

If `vite.config.ts` exists (Q9 = Yes): merge the HTTPS block (`httpsOptions`)
into `server` and the add-in entry points into `rollupOptions.input`; do not
replace the file.

Mark `- [x] update-vite-config`.

---

## Step 9 — Add TypeScript types for Office

Add `"office-js"` to `compilerOptions.types` in `tsconfig.json` (or
`tsconfig.app.json`), creating `types` if absent; this exposes the `Office`
global without imports.

Mark `- [x] add-typescript-types`.

---

## Step 10 — Wire the wef sync into the dev startup script

On macOS, PowerPoint loads sideloaded manifests from the `wef` folder;
syncing the manifest there on startup avoids manual re-uploads. (Windows has
no `wef` sync — see Step 11.)

**If the project has an `onebox.sh`** (Q10 = Yes): copy
`templates/onebox_addin_snippet.sh` in after the Docker services are up and
before Vite starts; replace `XXXXXXXX-manifest.xml` with
`<your-addin-name>-manifest.xml`.

**From scratch**, create `onebox.sh` with at minimum:

```bash
#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

VITE_PID=""   # must be set before the trap: cleanup can fire before Vite starts
cleanup() {
  [ -n "$VITE_PID" ] && kill "$VITE_PID" 2>/dev/null || true
}
trap cleanup EXIT INT TERM

# Sync manifest
if [ "$(uname -s)" = "Darwin" ]; then
  WEF_DIR="$HOME/Library/Containers/com.microsoft.Powerpoint/Data/Documents/wef"
  mkdir -p "$WEF_DIR"
  cp "$SCRIPT_DIR/ui/addin/manifest.xml" "$WEF_DIR/<your-addin-name>-manifest.xml"
  echo "Manifest synced. Restart PowerPoint (Cmd+Q then relaunch) to pick up changes."
fi

cd "$SCRIPT_DIR/ui" && npm run dev &
VITE_PID=$!
wait "$VITE_PID"
```

**Note:** After syncing, fully quit PowerPoint (Cmd+Q) and relaunch; closing
the window is not enough (a PowerPoint quirk, not a sync bug).

Mark `- [x] wire-wef-sync`.

---

## Step 11 — Sideload the add-in in PowerPoint

1. Start the dev server (`./onebox.sh` or `npm run dev`).
2. In PowerPoint: Insert → Add-ins → Manage My Add-ins → Upload My Add-in →
   select `ui/addin/manifest.xml`.
3. The button appears in the Home ribbon; clicking it opens the task pane
   showing "Task pane loaded."

**If the task pane is blank or won't open:**
- Run `npx office-addin-dev-certs verify`; if untrusted, ask the user to
  re-run `install` themselves (Step 3).
- Confirm Vite serves `https://`; right-click the pane → Inspect for errors.

**Ribbon button missing after sideloading:** Cmd+Q PowerPoint, relaunch, retry.

### Windows sideload (documentation only; macOS steps above use `wef`)

- Shared-folder catalog: put `manifest.xml` in a shared folder, add its network
  path under File → Options → Trust Center → Trusted Add-in Catalogs (tick
  "Show in Menu", restart PowerPoint), then Home → Add-ins → Advanced →
  SHARED FOLDER → select the add-in → Add.
- Or, from `ui/`: `npx office-addin-debugging start addin/manifest.xml desktop`
  (needs `office-addin-debugging` installed).
- Source: https://learn.microsoft.com/en-us/office/dev/add-ins/testing/create-a-network-shared-folder-catalog-for-task-pane-and-content-add-ins
  and https://learn.microsoft.com/en-us/office/dev/add-ins/testing/debug-desktop-using-edge-chromium

---

## Step 12 — Verify

**Failure policy: if a gating check fails, stop immediately and report the
full error output. Do not continue. The user must resolve the failure and
re-run (Step 0 will resume from this step).**

This skill ships no test files, so the gate is the type check, the manifest
validation and the build. Run from the repo root (adjust `ui/` if the Vite
project lives elsewhere):

0. `npx tsc --noEmit` (in `ui/`) — fix type errors before proceeding.
1. `npx office-addin-manifest validate ui/addin/manifest.xml` — must print
   `The manifest is valid.` (checked 2026-11-30 with `office-addin-manifest`
   3.0.1; it reports through Microsoft's acceptance-test service, so it needs
   network access). A failure lists the rejected elements: fix the manifest
   and re-run; do not drop the check. Known: the validator rejects the
   `PresentationContent` extension point (Q6 = Both). If that is the only
   error, report it to the user as an open decision, do not silently remove
   the content surface.
2. `npm run build` (in `ui/`) succeeds with every entry point in the output.

Manual checks (the user runs them; they need PowerPoint and do not gate
`verify`, so list them under `Not run:` in the summary):

3. `npm run dev` starts on `https://localhost:<port>` (not http).
4. After sideloading, the ribbon button opens the task pane ("Task pane
   loaded."); the content surface (if used) shows "Content surface loaded."

Mark `- [x] verify`.

---

## Operational Readiness

**SLIs:** sideload success rate (task pane reaches "Task pane loaded", target
>99%); dev-cert trust failures per dev-server start (target 0%); manifest
passes `office-addin-manifest validate` at generation (Step 12, target 100%).

**Failure modes:**
- Dev cert untrusted/expired → blank pane; the Step 12 sideload check (item 4) fails; the user
  re-runs the Step 3 install (agent never does).
- Manifest schema drift → sideload rejected; Step 1b check fails before
  generation and Step 12 validate fails after it; re-fetch the schema, pin a
  known-good manifest.
- Stale `wef` sync → old manifest/ribbon button missing; sync on every
  dev-server start, not just first setup.

**Rollback:** Reversible — local/dev-only artifacts; revert via git and re-run
the cert/sideload steps.

---

## Summary output

```
## powerpoint-addin-setup complete

Add-in: <display name>
Surfaces: <task pane only | task pane + content>
Dev server: https://localhost:<port>

Files written (paths under ui/; content-surface files only if applicable):
  addin/manifest.xml                       — sideload this in PowerPoint
  addin/{taskpane,content}/index.html      — HTML entries
  src/addin/{taskpane,content}/main.tsx    — Office.onReady → React root
  src/addin/{taskpane,content}/App.tsx     — placeholder UI
  vite.config.ts                           — HTTPS + add-in entry points
  onebox.sh                                — dev startup with wef manifest sync

Checks run: npx tsc --noEmit, npx office-addin-manifest validate
ui/addin/manifest.xml, npm run build
Not run: dev-server and sideload checks (Step 12 items 3-4; need PowerPoint)

One-time manual step (user runs it; done if cert verify passed):
  npx office-addin-dev-certs install       — installs trusted localhost cert

Next steps: replace placeholder App.tsx files; update manifest.xml prod URLs
(replace localhost:3000); add icon-16/32/80.png under
ui/public/addin/assets/; after manifest changes Cmd+Q PowerPoint, relaunch,
re-sideload.
```

---

## Cleanup

Delete `.powerpoint-addin-setup-progress.md` per the progress protocol.
