# authentik 2026.11.0 findings (observed on the running image)

Facts Tasks 2 to 4 rely on. Everything here was read from the running
`ghcr.io/goauthentik/server:2026.11.0` container or its HTTP API.

## Boot requirements
- `AUTHENTIK_WEB__BASE_URL` is mandatory. Without it gunicorn dies with
  `ImproperlyConfigured: No base URL is configured` and the server restarts in a loop.
- Cold first boot (migrations) takes several minutes; `/-/health/ready/` and
  `/-/health/live/` both return **200** (not 204).
- Container user is `authentik` (uid 1000); the image's `/blueprints`, `/web/dist` are root-owned,
  so `COPY` in the Dockerfile (root during build) is the way to add files.

## 1. Blueprints
- Read from `/blueprints` (config `blueprints_dir`), discovered **recursively** with
  `rglob("**/*.yaml")`: files must end in `.yaml`. Custom blueprints go in `/blueprints/custom/`.
- `!File <absolute path>` exists: returns the file's text, `.strip()`ped; sequence form
  `!File [path, default]` gives a fallback. Other tags: `!Env`, `!Find`, `!Context`, `!KeyOf`,
  `!Format`, `!If`, `!Condition`, ...
- Built-in `/blueprints/default/default-brand.yaml` creates a brand with
  `domain: authentik-default` (`default: true`) **only if no default brand exists**
  (`!Condition [NOR, !Find [authentik_brands.brand, [default, True]]]`). Our blueprint therefore
  targets `identifiers: {domain: authentik-default}`, so there is exactly one brand whichever
  blueprint applies first, and it matches any host (default fallback).

## 2. Files, fonts and images
- Anything under `/web/dist` is served unauthenticated and stably at `/static/dist/<path>`
  (probed: `.woff2` -> `font/woff2`, `.svg` -> `image/svg+xml`, `.txt` -> `text/plain`).
  **Fonts ship in the image at `/web/dist/assets/fonts/` -> URL `/static/dist/assets/fonts/<file>`.**
- Brand logo/favicon accept `/static/...` paths (default brand uses
  `/static/dist/assets/icons/icon_left_brand.svg`, `/static/dist/assets/icons/icon.png`). The static
  backend lists only `.svg/.png/.jpg/.jpeg` under `/web/dist/assets/icons|images`, so logo and favicon go to
  `/web/dist/assets/images/`.
- The media store (`/data/media/public/...`, `/data/media` -> symlink to `/media`) serves files via
  **signed URLs that expire in 15 min** (`/files/media/public/<name>?token=...`): unusable from CSS.
  Not used.

## 3. Brand fields (blueprint `authentik_brands.brand`, all strings unless noted)
`domain`, `default` (bool), `branding_title`, `branding_logo`, `branding_favicon`,
`branding_custom_css`, `branding_default_flow_background`, `branding_map_tiles`.
Default brand today: title `authentik`, custom css `""`, flow background
`/static/dist/assets/images/flow_background.jpg`.

## 4. Flow executor `::part` hooks (from `/web/dist/web/src/flow/chunks/YX3P3OFO.js`)
Host element `ak-flow-executor`, shadow structure:
`div.pf-c-login[part=login]` > `ak-locale-select[part=locale-select]`, `main.pf-c-login__main[part=main]`
(the card) containing `div.pf-c-login__main-header[part=branding]` (logo), the stage, and
`footer.pf-c-login__footer[part=footer]` (links). Also `content`, `content-iframe`, `drawer*`, `list`,
`list-item`, `list-item-link`, `label`, `select`. Locale select re-exports
`locale-select-label`, `locale-select-select`.
