# React/Vite app path

Progress file: `.brand-knowvah-progress.md` (protocol:
`~/.claude/skills/_shared/progress-protocol.md`). Step 0 (resume check) and the
project-type question (Q0) are in `SKILL.md`; this file covers the React/Vite
path, Steps 1–16. On resume, skip Steps 1–2 and jump to the first unchecked
step.

---

## Step 1 — Gather inputs

For a React/Vite app, ask these before doing any work:

1. **App subtitle** — what goes after the dash in the title tag?
   E.g. "Live Polling", "Audience Insights". Used in `index.html`.
2. **Subdomain** — which `*.knowvah.com` subdomain will this deploy to?
   (Informational only — used in the summary.)
3. **Has `auth-setup` been run?** — determines whether ThemeContext and
   Sidebar can reference `useAuth()`. Yes/No.
4. **Has `compliance-setup` been run?** — determines whether `index.html`
   needs the Termly embed and whether `AnalyticsProvider` needs the consent
   gate. Yes/No.
5. **Has `analytics-setup` been run?** — determines whether App.tsx wraps
   routes with `<AnalyticsProvider>` and includes `PageViewTracker`. Yes/No.
6. **What are this app's main nav items?** — list the page names and their
   routes. Used to populate `NAV_ITEMS` in Sidebar and routes in
   `constants/routes.ts`.
7. **Does this app have a credits model?** — show/hide the credits badge in
   the sidebar. Yes/No.
8. **Does this app have an admin role?** — show/hide the admin nav section.
   Yes/No.
9. **Termly site UUID** (if compliance-setup was run) — the
   `data-website-uuid` value for the Termly embed script.

After all questions are answered, write `.brand-knowvah-progress.md` in the
working directory before doing any further work:

```
# Brand-Knowvah Progress
repo_root: <output of git rev-parse --show-toplevel>
started: <ISO 8601 timestamp>
collected_inputs: true

## Inputs
<record each collected input as a key: value line>

## Steps
- [ ] install-dependencies
- [ ] copy-index-css
- [ ] write-index-html
- [ ] write-storage-ts
- [ ] write-routes-ts
- [ ] write-theme-context
- [ ] write-topbar
- [ ] write-layout
- [ ] write-sidebar
- [ ] copy-logo
- [ ] write-app-tsx
- [ ] wire-main-tsx
- [ ] configure-tailwind
- [ ] add-i18n-keys
- [ ] verify
```

---

## Step 2 — Install dependencies

Check `ui/package.json`. Install any missing packages:

```bash
# Required
npm install react-router-dom @heroicons/react

# Tailwind CSS v4 (skip if already installed; Step 14 wires the Vite plugin)
npm install tailwindcss @tailwindcss/vite

# Only if not already present
npm install react-i18next i18next   # if i18n-setup was run
npm install posthog-js@1.438.7      # if analytics-setup was run
```

Mark `- [x] install-dependencies`.

---

## Step 3 — Copy and adapt `index.css`

Copy `ui/index.css` from `ui/index.css` (the template). No changes needed —
the full Warm Studio token set is self-contained.

If `ui/src/index.css` already exists, **replace it entirely**.

The font is JetBrains Mono, loaded from Google Fonts in `index.html`. Do not
add a `font-family` declaration to the CSS — Tailwind's base reset handles
font inheritance from `body`.

Mark `- [x] copy-index-css`.

---

## Step 4 — Write `ui/index.html`

Copy from `ui/index.html`. Adapt:

- Replace `"Knowvah – App Name"` with `"Knowvah – <subtitle from step 1>"`.
- If **compliance-setup was run**: replace `XXXXXXXX-XXXX-XXXX-XXXX-XXXXXXXXXXXX`
  with the Termly UUID from step 1 Q9.
- If **compliance-setup was NOT run**: remove the entire `<script>` block
  containing the Termly embed.

Mark `- [x] write-index-html`.

---

## Step 5 — Write `src/constants/storage.ts`

Copy from `ui/constants_storage.ts`. Adapt:

- Update the `LANG` value prefix to match this app's name if different from
  `knowvah`. E.g. `'myapp_lang'`.

Mark `- [x] write-storage-ts`.

---

## Step 6 — Write `src/constants/routes.ts`

Copy from `ui/constants_routes.ts`. Replace the placeholder routes with this
app's actual page structure (from step 1 Q6):

- Keep `HOME`, `DASHBOARD`, `SETTINGS`, `LOGIN` (auth-setup uses these).
- Keep policy routes (`PRIVACY_POLICY`, `TERMS`, `COOKIE_POLICY`, `CONSENT`)
  only if compliance-setup was run (Step 9 removes the matching footer links
  in the same case).
- Keep `ADMIN_DASHBOARD` only if this app has an admin role (step 1 Q8).
- Add dynamic routes as functions:
  ```typescript
  ITEM: (id: string) => `/items/${id}` as const,
  ```

Mark `- [x] write-routes-ts`.

---

## Step 7 — Write `src/contexts/ThemeContext.tsx`

Copy from `ui/ThemeContext.tsx`.

- If **auth-setup was run**: no changes — `useAuth()` is already in scope.
- If **auth-setup was NOT run**: replace the `useAuth()` call and the
  `effectiveThemeMode` logic with a simple default:
  ```typescript
  // Remove: const { user, loading: authLoading } = useAuth();
  // Remove: const effectiveThemeMode = ...
  const effectiveThemeMode = themeMode; // always honour stored preference
  ```
  Also remove the `import { useAuth } from './AuthContext';` line.

Mark `- [x] write-theme-context`.

---

## Step 8 — Write `src/components/TopBar.tsx`

Copy from `ui/TopBar.tsx`. No changes needed.

Mark `- [x] write-topbar`.

---

## Step 9 — Write `src/components/Layout.tsx`

Copy from `ui/Layout.tsx`. Adapt:

- If **compliance-setup was NOT run**: remove `CANNY_FEEDBACK_URL` and the
  conditional feedback link in the footer, **and the three policy `<Link>`s**
  (`PRIVACY_POLICY`, `TERMS`, `COOKIE_POLICY`) with the `useTranslation` import
  and `t` if they become unused. Step 6 removes those routes in the same case,
  so leaving the links makes `npx tsc --noEmit` fail.
- Update i18n namespace references if 'auth' and 'common' are named
  differently in this project.

Mark `- [x] write-layout`.

---

## Step 10 — Write `src/components/Sidebar.tsx`

Copy from `ui/Sidebar.tsx`. Adapt:

1. **NAV_ITEMS**: replace with the items from step 1 Q6. Import the matching
   Heroicons.
2. **Credits badge**: if step 1 Q7 = No, remove the `CreditsBadge` component and
   its `<CreditsBadge .../>` usage.
3. **Admin section**: if step 1 Q8 = No, remove the `AdminNavSection` component
   and its usage entirely.
4. **Brand name**: update the text `Knowvah` after the logo `<img>` to match
   this app's display name (or keep "Knowvah" if that's the brand).
5. If **auth-setup was NOT run**: the `user` object shape may differ. Update
   type casts on `user.credits_available`, `user.is_admin`, `user.profile_url`
   to match the actual user type.

Mark `- [x] write-sidebar`.

---

## Step 11 — Copy the Knowvah logo

Copy `knowvah_logo.svg` from this skill's template directory to
`ui/public/knowvah_logo.svg` in the new project.

Mark `- [x] copy-logo`.

---

## Step 12 — Write `src/App.tsx`

Copy from `ui/App.tsx`. Adapt:

1. **Lazy imports**: replace the placeholder page imports with this app's
   actual pages. Remove policy page imports if compliance-setup was not run.
2. **AnalyticsProvider**: if analytics-setup was NOT run, remove the import
   and the `<AnalyticsProvider>` wrapper. Replace `useAnalytics()` with a
   no-op shim or remove the `identify` call from `RequireAuth`.
3. **CannyFeedback**: if compliance-setup was NOT run, remove the import and
   the `{AppID && <CannyFeedback ...>}` block.
4. **Consent gate**: if compliance-setup was NOT run, remove the
   `consent_required` check inside `RequireAuth`.
5. **Routes**: wire up the pages from step 1 Q6. Public routes go outside the
   `<RequireAuth><Layout /></RequireAuth>` wrapper; authenticated routes go
   inside it.
6. **Admin routes**: if step 1 Q8 = No, remove admin route entries.
7. **`AuthUser` fields**: if `/auth-setup` was run, extend its `AuthUser`
   interface with `consent_required?: boolean` (if compliance-setup's
   consent gate is used) and `credits_available?: number` (if this app has
   a credits model) instead of casting `user` in `App.tsx`/`Sidebar.tsx` —
   the templates below already assume this.

Mark `- [x] write-app-tsx`.

---

## Step 13 — Wire CSS into `main.tsx`

Ensure `ui/src/main.tsx` imports the CSS:

```typescript
import './index.css';
```

Wrap the app with `<BrowserRouter>` if not already:

```typescript
import { BrowserRouter } from 'react-router-dom';
import App from './App';

ReactDOM.createRoot(document.getElementById('root')!).render(
  <React.StrictMode>
    <BrowserRouter>
      <App />
    </BrowserRouter>
  </React.StrictMode>,
);
```

Mark `- [x] wire-main-tsx`.

---

## Step 14 — Configure Tailwind

Tailwind v4 is CSS-first: there is no JS config file and no `content` glob.
Ensure:

1. `@tailwindcss/vite` is registered in `vite.config.ts` (or the project's
   existing PostCSS setup is kept):
   ```typescript
   import tailwindcss from '@tailwindcss/vite';
   export default defineConfig({ plugins: [react(), tailwindcss()] });
   ```
2. `index.css` starts with `@import "tailwindcss";` (Step 3's template already
   does).
3. Add `@source "<path>";` to `index.css` only if classes live outside
   auto-detected paths (e.g. a sibling package).

No custom theme extension is needed — the design system runs entirely through
CSS custom properties referenced as `bg-[var(--bg)]` etc.

Mark `- [x] configure-tailwind`.

---

## Step 15 — Add i18n keys

If i18n-setup was run, add the sidebar translation keys to the `common`
namespace:

**`locales/en/common.json`** — add under existing keys:
```json
{
  "sidebar": {
    "expand": "Expand sidebar",
    "collapse": "Collapse sidebar"
  },
  "nav": {
    "dashboard": "Dashboard",
    "settings": "Settings",
    "signOut": "Sign out",
    "adminSection": "Admin",
    "adminDashboard": "Dashboard"
  },
  "credits": {
    "remaining": "{{count}} credits remaining"
  }
}
```

The footer keys `login.footer.{privacy,terms,cookies,feedback}` are defined by
compliance-setup (`i18n/en_auth_consent.json`); if it was not run, Layout has no
policy links (Step 9).

Run `npm run translate` (if the translate script exists) to populate the
other 17 locales.

Mark `- [x] add-i18n-keys`.

---

## Step 16 — Verify

**Failure policy: if `npx tsc --noEmit` fails, stop immediately and report the
full error output. Do not continue. The user must resolve type errors and
re-run (Step 0 will resume from this step).**

0. Run `npx tsc --noEmit` — fix any type errors before proceeding.
1. Run `npm run dev` — the app should load with the warm cream background and
   dark charcoal sidebar.
2. Toggle OS dark mode — theme should switch immediately.
3. Collapse/expand the sidebar — state should persist across page refresh.
4. Resize to mobile — sidebar should be hidden, hamburger button visible.
5. Click the hamburger — drawer should slide in with overlay.

Mark `- [x] verify`.

---

## Operational Readiness

**SLIs to define before going live:**
- Theme-token load success rate: % of page loads where `index.css` custom properties resolve before first paint (target: 100%, no FOUC)
- OS dark-mode sync correctness: % of sessions where the initial theme matches `prefers-color-scheme` or the stored override (target: 100%)
- Sidebar state persistence rate: % of reloads where collapsed/expanded state matches the last `localStorage` value (target: 100%)

**Key failure modes:**
- CSS token file missing from the build output → app renders unstyled (no cream/charcoal theme); detected by visual diffing or unstyled-page reports; mitigation: verify `index.css` is included in the Vite build, add a build-time asset check
- `ThemeContext` `localStorage` read throws (private browsing, storage disabled) → provider crashes on mount; detected by a client error-rate spike on mount; mitigation: wrap storage access in try/catch, fall back to system preference
- Sidebar collapse state desyncs across open tabs → confusing UX, not a hard failure; detected via user reports; mitigation: known gap — add a `storage` event listener if cross-tab sync becomes a requirement

**Rollback classification:** Reversible — brand-knowvah only writes CSS tokens, context, and component files scoped to this project; no data migration; revert via git.


---

## Summary output

```
## knowvah-brand complete

App: <subtitle> at <subdomain>.knowvah.com

Files written:
  ui/index.html                          — JetBrains Mono, favicon, <Termly: yes/no>
  ui/src/index.css                       — Warm Studio tokens (4 theme combinations)
  ui/src/constants/storage.ts
  ui/src/constants/routes.ts             — <N> routes
  ui/src/contexts/ThemeContext.tsx       — OS-aware, auth-gated custom prefs
  ui/src/components/TopBar.tsx           — mobile-only hamburger header
  ui/src/components/Layout.tsx           — sidebar + main + footer shell
  ui/src/components/Sidebar.tsx          — collapsible, <N> nav items
  ui/src/App.tsx                         — AuthProvider → ThemeProvider → ...
  ui/public/knowvah_logo.svg             — from this skill's ui/knowvah_logo.svg template

Nav items configured: <list>
Credits badge: <yes/no>
Admin section: <yes/no>
Compliance (Termly + Canny): <yes/no>
Analytics (PostHog): <yes/no>

Remaining manual steps:
  - Set VITE_CANNY_APP_ID in your hosting env (if compliance-setup was run)
  - Set VITE_CANNY_FEEDBACK_URL in your hosting env (if compliance-setup was run)
  - Deploy to <subdomain>.knowvah.com
```
