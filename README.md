# demo-keycloak

Keycloak with the Benemetrics login theme baked in, so the sign-in page looks
like the app: the same fonts, colors and radii, a top bar with the
`benemetrics_` wordmark, a "Welcome back" heading and a small footer.

```
ghcr.io/benemetrics/demo-keycloak:26.4.7
```

The image is Keycloak 26.4.7 with `themes/benemetrics` copied in and set as the
default theme (`KC_SPI_THEME__DEFAULT`), so a realm needs no `loginTheme`. Use
it wherever you would use `quay.io/keycloak/keycloak`: the compose files, or the
image field of a Keycloak deployment (for example the Keycloak operator's
`spec.image`). The Benemetrics Helm chart does not deploy Keycloak; it only needs
`oidc.issuer` and `oidc.clientId`.

## The theme

- `themes/benemetrics/login/template.ftl` is Keycloak 26.4.7's `keycloak.v2`
  login template with the header replaced by the top bar, heading and footer,
  and the dark-mode script removed (the app has no dark mode). Re-diff it
  against the new `keycloak.v2` template when Keycloak is upgraded.
- `themes/benemetrics/login/resources/css/benemetrics.css` carries the app's
  tokens and maps them onto PatternFly.
- `admin`, `account`, `email` and `welcome` only inherit the stock themes. They
  exist because the theme is the default for every theme type, and Keycloak
  fails with a 500 on a type the default theme lacks.

## Without the image

Copy `themes/benemetrics` into any Keycloak's `themes/` folder and choose it
under Realm settings, Themes, Login theme. Restart Keycloak after changes
(themes are cached outside dev mode).

## Release

The workflow publishes the image on every push to `main`, tagged with the
Keycloak version in the `Dockerfile` and `latest`. Change `KEYCLOAK_VERSION`
to upgrade.
