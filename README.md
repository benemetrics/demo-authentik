# demo-authentik

authentik with the Benemetrics sign-in page baked in, so logging in looks like
the app: the same fonts, colors and radii, a top bar with the `benemetrics_`
wordmark, a "Welcome back" heading with the product lede, and a small footer
line.

```
ghcr.io/benemetrics/demo-authentik:2026.11.0
```

The image is the stock authentik server image with the theme and one blueprint
copied in. The repo also ships a `compose.yml` demo stack (PostgreSQL, server,
worker) so you can see it working with one command. The blueprint creates the
brand, the sign-in flow and an OIDC provider and application for the app, so
nothing needs clicking in the admin UI.

![Sign-in page](docs/superpowers/notes/screenshots/login-desktop.png)

## Quick start

```sh
cp .env.example .env     # then replace every value; see the comments inside
docker compose up -d --build
```

The first start runs the database migrations and takes a few minutes. Then:

- Sign-in page: <http://localhost:9010/if/flow/benemetrics-authentication/>
- Admin UI: <http://localhost:9010/if/admin/>, user `akadmin`, password from
  `AUTHENTIK_BOOTSTRAP_PASSWORD` in `.env`

The host port is `AUTHENTIK_HTTP_PORT` (default 9010, because 9000 is often
taken by other dev tools). `AUTHENTIK_BASE_URL` must match it: it becomes
`AUTHENTIK_WEB__BASE_URL`, which authentik 2026.11 refuses to start without,
and it is the host of the OIDC issuer.

This is a demo: no TLS, no backups, no email delivery.

If `docker compose up -d --build` prints `AlreadyExists` while containers are
running (an old builder with the containerd image store), run
`docker compose build` and then `docker compose up -d`.

## What the blueprint sets up

`blueprints/benemetrics.yaml`, applied by authentik on start and again whenever
it changes:

| Thing | Value |
| --- | --- |
| Brand | title `benemetrics`, wordmark logo, favicon, the theme CSS; takes over the built-in default brand so it matches every host |
| Sign-in flow | slug `benemetrics-authentication`, title "Sign in"; reuses the stages and policies of the default flow |
| OIDC provider | `Benemetrics`, client id `benemetrics`, public client (PKCE), RS256, scopes `openid profile email` |
| Application | slug `benemetrics` |

For the Benemetrics app:

```
oidc.clientId: benemetrics
oidc.issuer:   http://localhost:9010/application/o/benemetrics/
```

The redirect URI in the blueprint is a placeholder for local development
(`^http://localhost:3000/.*$`). Replace it with the app's real callback URL(s)
in the provider entry of the blueprint.

## Using the image elsewhere

Use it for both `server` and `worker`, in place of `ghcr.io/goauthentik/server`.
Set `AUTHENTIK_IMAGE=ghcr.io/benemetrics/demo-authentik:2026.11.0` in `.env` to
make this repo's compose file pull it instead of building. Everything the stock
image needs (database, secret key, `AUTHENTIK_WEB__BASE_URL`) still applies.

## How the theme works

authentik's sign-in page is built from web components with shadow DOM, and the
brand's custom CSS is a plain `<style>` in the page, so the theme can only use
what authentik exposes: inherited PatternFly variables and the documented
`::part` hooks of `<ak-flow-executor>`. `branding/benemetrics.css` does exactly
that and never targets hashed class names. The details, and what was learned
about authentik 2026.11 while building it, are in
[docs/superpowers/notes/authentik-findings.md](docs/superpowers/notes/authentik-findings.md).

Fonts and images ship inside the image under `/web/dist/assets/`, which
authentik serves without a token at `/static/dist/assets/`.

Differences from the Keycloak version of this theme:

- The "Welcome back" heading and lede sit at the top of the card, not above it.
  The card header is the only place authentik exposes.
- Form inputs keep authentik's underline style rather than a boxed border.
- The page stays light under a dark OS preference, like the app.
- The language selector is icon-only on narrow screens (authentik's behaviour).

## Upgrading authentik

Change `ARG AUTHENTIK_VERSION=` in the `Dockerfile` (the workflow reads the
version from there). The `::part` hooks can change between releases, so run
`scripts/smoke.sh --fresh` and look at the sign-in page before publishing.

## Tests

```sh
scripts/smoke.sh            # checks the running stack
scripts/smoke.sh --fresh    # wipes this project's containers and volumes first
scripts/screenshot.sh out.png 1280 900 /if/flow/benemetrics-authentication/
```

The smoke test checks readiness, the brand, the theme CSS, the font files and
the OIDC discovery document (issuer and PKCE). `--fresh` proves the themed
state needs no manual step.

## Release

The workflow publishes the image on every push to `main`, tagged with the
authentik version in the `Dockerfile` and `latest`.
