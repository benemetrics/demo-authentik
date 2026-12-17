# authentik with the Benemetrics theme baked in. Use it for both the server and
# the worker, in place of ghcr.io/goauthentik/server.
ARG AUTHENTIK_VERSION=2026.11.0
FROM ghcr.io/goauthentik/server:${AUTHENTIK_VERSION}

# Anything under /web/dist is served, without a token, at /static/dist/<path>.
COPY branding/fonts/ /web/dist/assets/fonts/
COPY branding/logo.svg /web/dist/assets/images/benemetrics-logo.svg
COPY branding/favicon.svg /web/dist/assets/images/benemetrics-favicon.svg

# Blueprints are discovered recursively under /blueprints (*.yaml only). The
# brand blueprint reads the CSS with !File, so the stylesheet lives next to it.
COPY blueprints/benemetrics.yaml /blueprints/custom/benemetrics.yaml
COPY branding/benemetrics.css /blueprints/custom/benemetrics.css
