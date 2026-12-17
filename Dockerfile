ARG KEYCLOAK_VERSION=26.4.7
FROM quay.io/keycloak/keycloak:${KEYCLOAK_VERSION}
COPY themes /opt/keycloak/themes
ENV KC_SPI_THEME__DEFAULT=benemetrics
RUN /opt/keycloak/bin/kc.sh build
