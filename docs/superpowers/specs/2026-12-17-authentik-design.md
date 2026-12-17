# demo-authentik: Benemetrics-themed authentik image and demo stack

Date: 2026-12-17. Status: draft for approval.

## Intent and why

The repo currently builds a Keycloak image with the Benemetrics login theme
baked in. We are moving the identity provider to authentik. The user's reason
beyond "I want authentik" was not given; nothing below depends on it.

The sign-in page must keep looking like the Benemetrics app: Space Grotesk and
JetBrains Mono, the app's colour tokens and radius, a top bar with the
`benemetrics_` wordmark, a "Welcome back" heading with the product lede, and a
small footer line. The app stays light-only.

The repo ships two things:

1. An **image** (`ghcr.io/<repo>:<authentik-version>` and `latest`) that is the
   stock authentik server image with the Benemetrics theme and a blueprint
   baked in. Usable anywhere the stock `ghcr.io/goauthentik/server` is, for both
   the `server` and `worker` roles.
2. A **`compose.yml` demo stack** (PostgreSQL, server, worker) that starts the
   image with one command and shows the themed login page, with an OIDC
   provider and application ready for the Benemetrics app.

## Goals

- `docker compose up` yields a working authentik whose login flow looks like the
  app, with no clicking in the admin UI.
- The theme survives restarts and image upgrades: it lives in the image and a
  blueprint, not in hand-edited database state.
- The OIDC provider and application the app needs (`oidc.issuer`,
  `oidc.clientId` in the Benemetrics Helm chart) exist after first boot.
- Publish workflow and README match the new setup.

## Non-goals

- No dark mode.
- No production hardening (secrets management, TLS, backups, email delivery).
  The compose file is a demo and says so.
- No Helm chart or Kubernetes manifests.
- No migration of Keycloak users or realm data. This repo only held theming.
- No theming of the admin interface or the user (library) interface, only the
  flow executor pages (login, recovery, enrolment, consent, MFA) and the brand
  assets around them.

## Anti-goals (failure even if it technically works)

- The theme only works after someone pastes CSS into the admin UI.
- Styling that targets authentik internals (hashed class names, deep shadow DOM
  paths) so it breaks on the next minor release without notice.
- Secrets or a real admin password committed to the repo.

## Constraints

- authentik 2025.10 and later has no Redis; the stack is PostgreSQL plus
  server plus worker, all from one image. Pin the newest stable tag after
  checking Docker Hub (2026.8.x was the newest found; confirm). Pin by exact
  version, never `latest`.
- Brand custom CSS exists from 2025.4.0. The docs advise CSS variables first and
  documented `::part` selectors second, and warn that direct element styling is
  fragile across updates.
- Brand logo, favicon and background take a file reference relative to
  authentik's media store (`/data/media/public/...`), not a container path.
- Brand custom CSS lives in the database; only a blueprint (or the API) can set
  it reproducibly.

## Approaches considered

- **A. Themed image only.** Same shape as the Keycloak repo. Smallest, but
  nothing in the repo runs it, so the theme cannot be seen or tested here.
- **B. Themed image plus runnable `compose.yml` (chosen).** A plus a demo stack.
  The compose file is also the test harness for the theme.
- **C. Config only, no image.** Compose with CSS and blueprint mounted. No
  registry needed, but the theme is not a pullable artifact and consumers must
  copy files.

B chosen by the user.

## Design

### Repo layout

```
Dockerfile                      FROM ghcr.io/goauthentik/server:<ver>; COPY theme + blueprint
compose.yml                     postgresql, server, worker; .env.example for secrets
.env.example
branding/
  benemetrics.css               brand custom CSS (tokens + variable/::part mapping)
  fonts/*.woff2                 moved from the Keycloak theme
  logo.svg, favicon.svg         wordmark icon from the Keycloak template
blueprints/
  benemetrics.yaml              brand + OIDC provider + application
README.md, .github/workflows/image.yml   rewritten
```

The Keycloak `Dockerfile` and `themes/` are deleted. Fonts and the stylesheet
tokens are carried over, not re-created.

### Theme mechanism

- **Colours, radius, fonts** are applied through authentik's CSS variables
  (PatternFly v5 tokens plus the `--ak-*` variables the docs list), reusing the
  `--bm-*` token values from the existing `benemetrics.css`.
- **Top bar, heading, lede, footer** are added with CSS that targets
  documented `::part`s of the flow executor where they exist. Where a part is
  missing, fall back to pseudo-elements on the flow executor host
  (`ak-flow-executor::before/::after`) rather than reaching into shadow DOM
  internals. If a piece cannot be done robustly in CSS, it is dropped and
  reported rather than hacked (the wordmark and heading are the first things to
  keep; the footer is the first to give up).
- **Fonts** are shipped as files under the media store path and referenced from
  the CSS by URL. How the files reach `/data/media/public` from the image
  (baked into the image versus a mounted volume seeded at start) and the URL
  authentik serves them at is **unverified**: confirm against the running image
  first, because it decides the layout of `Dockerfile` and `compose.yml`.
- **Brand** is a blueprint entry for `authentik_brands.brand` setting title,
  logo, favicon and `branding_custom_css` (loaded from `branding/benemetrics.css`
  at image build, inlined into the blueprint, or via the `!File` blueprint tag if
  it exists in the pinned version: builder's choice, verify).

### Blueprint

`blueprints/benemetrics.yaml`, copied into the image's blueprint directory so
authentik applies it on start and re-applies it on change. It defines:

- the Benemetrics brand (default for the demo domain);
- an OAuth2/OIDC provider with an explicit `client_id`, using the default
  authorisation flow and the standard scope mappings;
- an application bound to that provider.

My calls, to be confirmed or changed: `client_id` = `benemetrics`; public client
(PKCE) unless the app uses a client secret; redirect URIs for local development
only (`http://localhost:3000/...`, exact path from the app); slug `benemetrics`,
so the issuer is `http://localhost:9000/application/o/benemetrics/`.

### compose.yml

PostgreSQL 16, `server` and `worker` from the built image, a named volume for
the media store, ports 9000/9443. Secrets (`AUTHENTIK_SECRET_KEY`, DB password,
bootstrap admin password and token) come from `.env`, which is git-ignored;
`.env.example` documents them. Image is built locally by default and can be
switched to the published tag with one variable.

### Publishing

`.github/workflows/image.yml` keeps its trigger and login steps. The version is
read from the `Dockerfile` (`ARG AUTHENTIK_VERSION=...`) exactly as the Keycloak
workflow did. Tags: `<authentik-version>` and `latest`.

### Verification

Done means, on a clean `docker compose up -d --build`:

1. server and worker healthy, blueprint applied without errors (visible in the
   worker log and the admin UI blueprint status);
2. the login page screenshot matches the Benemetrics look (fonts load, colours,
   radius, bar, heading) at desktop and mobile widths;
3. the OIDC discovery document is served at the issuer URL and lists the
   configured endpoints;
4. a second `up` after `down` (volumes kept) and after `down -v` both end in the
   same themed state with no manual step.

## Left to the builder

- Exact authentik version pin and the compose healthchecks.
- Whether the CSS is inlined, loaded with `!File`, or set by a bootstrap step.
- How fonts and logo get into the media store.
- Which `::part` hooks exist in the pinned version, and what to drop if a piece
  cannot be styled robustly.
- Recovery, enrolment and MFA stages: check they render acceptably, fix only
  what looks broken.

## Open question for the user

The app's real OIDC details: its client id, whether it uses a client secret or
PKCE only, and its redirect/callback URL(s). The defaults above are placeholders
for a local demo.
