# demo-authentik Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the Keycloak image in this repo with a Benemetrics-themed authentik image plus a `compose.yml` demo stack whose login page looks like the app and whose OIDC provider/application exist after first boot.

**Architecture:** `Dockerfile` extends the stock authentik server image with the theme assets and one blueprint. A blueprint creates the brand (custom CSS, logo, favicon), an OAuth2 provider and an application, so first boot needs no admin-UI clicks. `compose.yml` runs PostgreSQL, server and worker from that image. `scripts/smoke.sh` is the test harness every task uses.

**Tech Stack:** authentik (pinned exact version), PostgreSQL 16, Docker Compose, authentik blueprints (YAML), CSS (PatternFly v5 variables, `::part`), bash + curl + jq for the smoke test.

**Spec:** `docs/superpowers/specs/2026-12-17-authentik-design.md`

## Global Constraints

- authentik pinned by exact version tag in `ARG AUTHENTIK_VERSION=` in `Dockerfile`; never `latest`. Newest stable found was 2026.8.x: confirm on Docker Hub.
- No Redis. Containers: `postgresql`, `server`, `worker`.
- Light-only look, no dark mode.
- Fonts: Space Grotesk Variable and JetBrains Mono Variable, carried over from `themes/benemetrics/login/resources/fonts/`.
- Tokens: the `--bm-*` values in `themes/benemetrics/login/resources/css/benemetrics.css` (`:root` block) are the source of truth; copy them, do not re-derive.
- Wordmark: the bug-icon SVG and `benemetrics` + blinking `_` from `themes/benemetrics/login/template.ftl`. Heading "Welcome back"; lede "Error tracking, performance metrics, session replay and feature flags."; footer "self-hosted · works with Sentry SDKs".
- OIDC defaults (user may change): `client_id` = `benemetrics`, public client with PKCE, application slug `benemetrics`, issuer `http://localhost:9000/application/o/benemetrics/`, local-dev redirect URIs only.
- No secrets in git. `.env` is git-ignored; `.env.example` is committed with placeholders.
- Style via CSS variables first, documented `::part` second; never hashed class names or deep shadow-DOM paths. If a piece cannot be styled robustly, drop it and report (footer first).
- Keycloak `Dockerfile` and `themes/` are removed by the end.
- Commit messages end with: `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`

## Review Focus

- `docker compose down -v` then `up`: theme and OIDC provider still appear with no manual step (blueprint, not DB state, is the source).
- `docker compose up` a second time with volumes kept: blueprint re-applies without duplicate brand/provider/application.
- Narrow (mobile, 375px) viewport: wordmark bar and card do not overflow or overlap.
- Non-login flow pages (password recovery, MFA prompt, consent, an error/denied page) render legibly with the theme, not just the identification stage.
- Fonts fail to load (404): page falls back to system sans/mono and stays usable.

---

### Task 1: Stock stack and smoke harness

**Files:**
- Create: `compose.yml`, `.env.example`, `.gitignore` (add `.env`), `scripts/smoke.sh`
- Create: `docs/superpowers/notes/authentik-findings.md` (facts discovered here, used by Tasks 2 to 4)

**Interfaces:**
- Produces: `docker compose up -d --build` starts `postgresql`, `server`, `worker`; server reachable at `http://localhost:9000`. `scripts/smoke.sh [base_url]` exits non-zero on the first failed check and prints one line per check. Checks added by later tasks are marked `# task N`.
- Produces: the findings note answers, from the running pinned image: (1) where blueprints are read from and whether `!File` exists; (2) the exact path under the media store and the served URL for a file, and whether the image can ship files there or a volume must be seeded; (3) the brand field names accepted by a blueprint entry for logo, favicon, custom CSS; (4) which `::part` names the flow executor exposes.

- [ ] **Step 1: Write the smoke script with its first check** (failing): `smoke.sh` waits up to 120s for `GET /-/health/ready/` to return 204 and `GET /if/flow/default-authentication-flow/` to return 200.
- [ ] **Step 2: Run it** with nothing running; expected: FAIL (connection refused).
- [ ] **Step 3: Write `compose.yml` and `.env.example`** using the stock `ghcr.io/goauthentik/server:<pinned>` image for `server` and `worker` (worker command `worker`), PostgreSQL 16 with a healthcheck, named volumes for database and media store, bootstrap admin password and token from `.env` (`AUTHENTIK_BOOTSTRAP_PASSWORD`, `AUTHENTIK_BOOTSTRAP_TOKEN`), ports `9000:9000`. A header comment says this is a demo, not production.
- [ ] **Step 4: Run** `cp .env.example .env` with generated random values, `docker compose up -d`, then `scripts/smoke.sh`; expected: PASS.
- [ ] **Step 5: Investigate and record** the four findings above in `docs/superpowers/notes/authentik-findings.md` by inspecting the running container (`docker compose exec server ls /blueprints`, `/data`, `/web/dist`) and the admin API with the bootstrap token (`/api/v3/core/brands/`, `/api/v3/flows/instances/`). Quote file paths and field names exactly.
- [ ] **Step 6: Commit** `feat: stock authentik compose stack and smoke test`.

### Task 2: Image, assets and brand blueprint

**Files:**
- Create: `Dockerfile`, `blueprints/benemetrics.yaml` (brand entry only for now), `branding/benemetrics.css` (placeholder marker rule), `branding/logo.svg`, `branding/favicon.svg`, `branding/fonts/*.woff2` (move with `git mv` from the Keycloak theme)
- Modify: `compose.yml` (server and worker use `build: .`; image name overridable via `AUTHENTIK_IMAGE`), `scripts/smoke.sh`

**Interfaces:**
- Consumes: Task 1 findings note (asset paths, blueprint location, brand field names).
- Produces: image `demo-authentik:local` containing the blueprint and assets. Blueprint entry `authentik_brands.brand` with `domain: localhost`, `default: true`, `branding_title: benemetrics`, logo, favicon and `branding_custom_css`. Fonts reachable at a URL recorded in the findings note; CSS references that URL.
- Produces: smoke checks `# task 2`: `/api/v3/brands/current/` (public endpoint) returns `branding_title == "benemetrics"` and `branding_custom_css` contains the marker string `bm-theme-marker`; font URL returns 200 with a `font/woff2` content type.

- [ ] **Step 1: Add the two smoke checks** and run: expected FAIL (stock brand).
- [ ] **Step 2: Write `Dockerfile`**: `ARG AUTHENTIK_VERSION=<pinned>`, `FROM ghcr.io/goauthentik/server:${AUTHENTIK_VERSION}`, copy blueprint and assets to the locations from the findings note. Runs as the image's existing user; do not change it.
- [ ] **Step 3: Write the blueprint** (`version: 1`, `metadata.name: Benemetrics`, brand entry via `identifiers: {domain: localhost}` so re-apply updates instead of duplicating). Set the CSS as in the findings note (`!File` if available, else a build-time inline step documented in the Dockerfile).
- [ ] **Step 4: Rebuild and run** `docker compose up -d --build`; wait for the worker to log the blueprint as applied; run `scripts/smoke.sh`; expected PASS.
- [ ] **Step 5: Run `docker compose up -d` again** without `-v`; confirm `GET /api/v3/core/brands/` (bootstrap token) still lists exactly one brand with domain `localhost`.
- [ ] **Step 6: Commit** `feat: authentik image with brand blueprint and fonts`.

### Task 3: Theme CSS

**Files:**
- Modify: `branding/benemetrics.css` (replace marker with the real theme, keep `/* bm-theme-marker */`), `scripts/smoke.sh`
- Create: `scripts/screenshot.sh` (optional helper: headless Chromium or the T3 preview tools; whichever works here)

**Interfaces:**
- Consumes: Task 2 blueprint wiring; findings note `::part` list.
- Produces: final CSS. Sections in order: `@font-face` (URLs from the findings note), `:root` with the `--bm-*` tokens copied from the Keycloak CSS, authentik/PatternFly variable mappings (font families, primary and link colors, border color and radius, danger color), page background and text color on the flow executor host, wordmark bar, heading plus lede, footer.
- Produces: smoke check `# task 3`: the served CSS contains `--bm-primary` and a `@font-face` for each of the two families.

- [ ] **Step 1: Add the smoke check**, run: expected FAIL (marker-only CSS).
- [ ] **Step 2: Implement colors, fonts and radius through variables** and rebuild. Screenshot `http://localhost:9000/if/flow/default-authentication-flow/` at 1280px and 375px; compare against the Keycloak look (background `--bm-background`, card `--bm-card`, primary blue buttons, Space Grotesk text). Run smoke; expected PASS.
- [ ] **Step 3: Add the wordmark bar, "Welcome back" heading and lede** using the `::part` hooks and pseudo-elements allowed by the findings. Inline the bug-icon SVG as a data URI. Screenshot both widths; no overflow at 375px.
- [ ] **Step 4: Add the footer line.** If it needs anything outside documented parts or pseudo-elements, drop it and list it as dropped in the README.
- [ ] **Step 5: Check non-identification pages**: password stage, a recovery flow page, an error/denied page. Fix only what is unreadable or visibly broken. Record the screenshots' paths in the findings note.
- [ ] **Step 6: Font fallback check**: block the font URLs in the browser (or temporarily rename the file), confirm the page stays usable in system fonts, then restore.
- [ ] **Step 7: Commit** `feat: Benemetrics login theme for authentik`.

### Task 4: OIDC provider and application

**Files:**
- Modify: `blueprints/benemetrics.yaml`, `scripts/smoke.sh`

**Interfaces:**
- Consumes: Task 2 blueprint file.
- Produces: `authentik_providers_oauth2.oauth2provider` named `Benemetrics` (`client_id: benemetrics`, `client_type: public`, authorization flow `default-provider-authorization-implicit-consent`, invalidation flow default, standard `openid profile email` scope mappings found by managed name, redirect URIs as a list of `{matching_mode: strict, url: ...}` for local dev: `http://localhost:3000/` and the app's callback path if known) and `authentik_core.application` slug `benemetrics`, name `Benemetrics`, bound to it.
- Produces: smoke check `# task 4`: `GET /application/o/benemetrics/.well-known/openid-configuration` returns 200 with `.issuer == "http://localhost:9000/application/o/benemetrics/"`, and `code_challenge_methods_supported` includes `S256`.

- [ ] **Step 1: Add the smoke check**, run: expected FAIL (404).
- [ ] **Step 2: Add the provider and application entries** (use `!Find` for flows and scope mappings; `identifiers` keyed on `client_id` and slug so re-apply does not duplicate).
- [ ] **Step 3: Rebuild, wait for the worker to apply, run smoke**; expected PASS. Run `docker compose up -d` again and confirm exactly one provider and one application via the admin API.
- [ ] **Step 4: Commit** `feat: Benemetrics OIDC provider and application blueprint`.

### Task 5: Reproducibility from scratch

**Files:**
- Modify: `scripts/smoke.sh` (add `--fresh` flag: `docker compose down -v`, `up -d --build`, then all checks)

**Interfaces:**
- Consumes: all earlier checks.
- Produces: `scripts/smoke.sh --fresh` exits 0 only if, from a wiped state, every check passes with no manual step.

- [ ] **Step 1: Add `--fresh`** to the script.
- [ ] **Step 2: Run `scripts/smoke.sh --fresh`**; expected PASS. If any check fails only from a wiped state (for example the blueprint races the first-boot migration), fix the cause in `compose.yml` or the blueprint and re-run.
- [ ] **Step 3: Run it twice in a row** (second run without `--fresh` first, then `--fresh`); both PASS.
- [ ] **Step 4: Commit** `test: verify themed state from a clean start`.

### Task 6: Publishing, README, cleanup

**Files:**
- Modify: `.github/workflows/image.yml`, `README.md`
- Delete: `themes/` (what remains after the fonts moved)

**Interfaces:**
- Consumes: `ARG AUTHENTIK_VERSION=` line in `Dockerfile`.
- Produces: workflow tags `ghcr.io/<repo>:<AUTHENTIK_VERSION>` and `:latest`; README sections: what it is, quick start (`cp .env.example .env`, `docker compose up -d --build`, URLs), using the image in place of `ghcr.io/goauthentik/server` for both server and worker, the OIDC values for the app (`oidc.issuer`, `oidc.clientId`), how to upgrade the version, what was dropped from the Keycloak design (if the footer was dropped, say so).

- [ ] **Step 1: Update the workflow's version extraction** (`sed` on `ARG AUTHENTIK_VERSION=`); keep triggers, login and push steps. Validate the YAML (`python -c 'import yaml,sys; yaml.safe_load(open(sys.argv[1]))' .github/workflows/image.yml`); expected: no error.
- [ ] **Step 2: Rewrite the README** per the Interfaces list. Every command in it must be one you ran in Tasks 1 to 5.
- [ ] **Step 3: `git rm -r themes`**; grep the tree for `keycloak` (case-insensitive); expected: only the spec, plan and notes.
- [ ] **Step 4: Run `scripts/smoke.sh --fresh`** one last time; expected PASS.
- [ ] **Step 5: Commit** `feat: switch demo repo from Keycloak to authentik`.

---

## Self-review

- **Spec coverage:** image (T2), compose (T1), brand/theme (T2, T3), blueprint OIDC (T4), publishing and README (T6), verification list: healthy and applied (T1, T2), screenshots desktop and mobile (T3), discovery (T4), restart and `down -v` (T5). Non-goals respected: no Helm, no dark mode, no migration.
- **Types and names:** `scripts/smoke.sh`, `bm-theme-marker`, `benemetrics` client id and slug, `AUTHENTIK_VERSION` are used consistently across tasks.
- **Review Focus:** re-apply idempotency (T2 step 5, T4 step 3, T5), mobile (T3 step 3), non-login pages (T3 step 5), font fallback (T3 step 6), wiped-state boot (T5).
- **Open item carried from the spec:** the app's real client id, client type and callback URL(s) are placeholders in T4 and are the only values the user needs to confirm.
