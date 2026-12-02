# syntax=docker/dockerfile:1
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 Jesus Palencia <sinfallas@gmail.com> (Creado en Tecno Consultores)
# Imagen Base Oficial QA 11X para PHP & Composer (Multi-Arch: linux/amd64, linux/arm64)
# Basada en Debian 13 (trixie-slim) + paquetes .deb precompilados de packages.sury.org/php

ARG PHP_VERSION=8.5

# ------------------------------------------------------------------------------
# Stage 1: Base común Debian Trixie + Sury + librerías compartidas (1x por arch)
# Compartida por PHP 8.2, 8.3, 8.4 y 8.5 para evitar reinstalar ~55 paquetes 4 veces.
# ------------------------------------------------------------------------------
FROM debian:trixie-slim AS sury-base

ARG TARGETARCH

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

RUN rm -f /etc/apt/apt.conf.d/docker-clean \
    && printf 'Binary::apt::APT::Keep-Downloaded-Packages "true";\n' > /etc/apt/apt.conf.d/keep-cache \
    && printf 'force-unsafe-io\n' > /etc/dpkg/dpkg.cfg.d/02apt-speedup

RUN --mount=type=cache,target=/var/cache/apt,id=apt-cache-${TARGETARCH}-base,sharing=locked \
    --mount=type=cache,target=/var/lib/apt/lists,id=apt-lists-${TARGETARCH}-base,sharing=locked \
    DEBIAN_FRONTEND=noninteractive apt-get update -qq \
    && DEBIAN_FRONTEND=noninteractive apt-get -y dist-upgrade \
    && DEBIAN_FRONTEND=noninteractive apt-get -y --no-install-recommends --no-install-suggests install \
        ca-certificates \
        curl \
        git \
        nano \
        systemd-standalone-tmpfiles \
        unzip \
        wget \
        zip \
    && install -d -m 0755 /usr/share/keyrings \
    && curl -fsSL https://packages.sury.org/php/apt.gpg -o /usr/share/keyrings/sury-php.gpg \
    && test -s /usr/share/keyrings/sury-php.gpg \
    && chmod 0644 /usr/share/keyrings/sury-php.gpg \
    && printf 'Types: deb\nURIs: https://packages.sury.org/php/\nSuites: trixie\nComponents: main\nSigned-By: /usr/share/keyrings/sury-php.gpg\n' \
        > /etc/apt/sources.list.d/sury-php.sources \
    && DEBIAN_FRONTEND=noninteractive apt-get update -qq \
    && DEBIAN_FRONTEND=noninteractive apt-get -y --no-install-recommends --no-install-suggests install \
        libargon2-1 \
        libedit2 \
        libgd3 \
        libicu76 \
        liblz4-1 \
        libonig5 \
        libpq5 \
        libsodium23 \
        libxml2 \
        libxslt1.1 \
        libzip5 \
        libzstd1 \
        media-types \
        php-common \
        procps \
        psmisc \
        ucf \
    && DEBIAN_FRONTEND=noninteractive apt-get -y autoremove --purge \
    && groupadd -g 1000 www \
    && useradd -u 1000 -ms /bin/bash -g www www \
    && mkdir -p /home/www/.composer /tmp/composer /var/www /etc/profile.d /usr/local/etc/php/conf.d \
    && rm -rf /tmp/*

COPY --from=composer:2 /usr/bin/composer /usr/bin/composer
RUN chmod 0755 /usr/bin/composer

# ------------------------------------------------------------------------------
# Stage 2: Base nativa (BUILDPLATFORM) para resolver herramientas QA PHP puras
# Se ejecuta una sola vez de forma nativa (sin QEMU) y se reutiliza en 8.2-8.5.
# ------------------------------------------------------------------------------
FROM --platform=$BUILDPLATFORM debian:trixie-slim AS qa-tools-base

ARG BUILDARCH

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

RUN rm -f /etc/apt/apt.conf.d/docker-clean \
    && printf 'Binary::apt::APT::Keep-Downloaded-Packages "true";\n' > /etc/apt/apt.conf.d/keep-cache \
    && printf 'force-unsafe-io\n' > /etc/dpkg/dpkg.cfg.d/02apt-speedup

RUN --mount=type=cache,target=/var/cache/apt,id=apt-cache-${BUILDARCH}-qatools,sharing=locked \
    --mount=type=cache,target=/var/lib/apt/lists,id=apt-lists-${BUILDARCH}-qatools,sharing=locked \
    DEBIAN_FRONTEND=noninteractive apt-get update -qq \
    && DEBIAN_FRONTEND=noninteractive apt-get -y --no-install-recommends --no-install-suggests install \
        ca-certificates \
        curl \
        unzip \
    && install -d -m 0755 /usr/share/keyrings \
    && curl -fsSL https://packages.sury.org/php/apt.gpg -o /usr/share/keyrings/sury-php.gpg \
    && test -s /usr/share/keyrings/sury-php.gpg \
    && chmod 0644 /usr/share/keyrings/sury-php.gpg \
    && printf 'Types: deb\nURIs: https://packages.sury.org/php/\nSuites: trixie\nComponents: main\nSigned-By: /usr/share/keyrings/sury-php.gpg\n' \
        > /etc/apt/sources.list.d/sury-php.sources

COPY --from=composer:2 /usr/bin/composer /usr/bin/composer

# ------------------------------------------------------------------------------
# Stage 3: Instalación nativa de PHPStan + PHPUnit por versión PHP (en paralelo, sin QEMU)
# ------------------------------------------------------------------------------
FROM qa-tools-base AS qa-tools

ARG BUILDARCH
ARG PHP_VERSION=8.5

RUN --mount=type=cache,target=/var/cache/apt,id=apt-cache-${BUILDARCH}-qa-${PHP_VERSION},sharing=locked \
    --mount=type=cache,target=/var/lib/apt/lists,id=apt-lists-${BUILDARCH}-qa-${PHP_VERSION},sharing=locked \
    DEBIAN_FRONTEND=noninteractive apt-get update -qq \
    && DEBIAN_FRONTEND=noninteractive apt-get -y --no-install-recommends --no-install-suggests install \
        "php${PHP_VERSION}-cli" \
        "php${PHP_VERSION}-curl" \
        "php${PHP_VERSION}-mbstring" \
        "php${PHP_VERSION}-xml" \
        "php${PHP_VERSION}-zip"

RUN --mount=type=cache,target=/tmp/composer-cache,id=composer-cache-${PHP_VERSION},sharing=locked \
    mkdir -p /opt/qa11x/composer \
    && COMPOSER_HOME=/opt/qa11x/composer \
       COMPOSER_CACHE_DIR=/tmp/composer-cache \
       COMPOSER_ALLOW_SUPERUSER=1 \
       COMPOSER_MEMORY_LIMIT=-1 \
       composer global require --no-interaction --no-progress --prefer-dist \
           phpstan/phpstan \
           phpunit/phpunit \
    && rm -rf /opt/qa11x/composer/cache

# ------------------------------------------------------------------------------
# Stage 4: Imagen final runtime + QA (no-root, compatible drop-in con php:*-fpm)
# Cache IDs por versión PHP permiten compilar 8.2, 8.3, 8.4 y 8.5 en paralelo real.
# ------------------------------------------------------------------------------
FROM sury-base AS final

ARG TARGETARCH
ARG PHP_VERSION=8.5
ARG BUILD_DATE=""

LABEL org.opencontainers.image.authors="Jesus Palencia <sinfallas@gmail.com> (Creado en Tecno Consultores)" \
      org.opencontainers.image.title="sinfallas/basephpcomposer" \
      org.opencontainers.image.description="Base PHP ${PHP_VERSION} FPM & Composer QA-11X v2 image (Debian Trixie + Sury + PHPStan + PHPUnit + PCOV)" \
      org.opencontainers.image.source="https://github.com/tecno-consultores/basephpcomposer" \
      org.opencontainers.image.url="https://hub.docker.com/r/sinfallas/basephpcomposer" \
      org.opencontainers.image.licenses="GPL-2.0-only" \
      org.opencontainers.image.version="${PHP_VERSION}" \
      org.opencontainers.image.created="${BUILD_DATE}"

WORKDIR /var/www

# Paquetes binarios .deb precompilados (cero compilación C/C++ bajo QEMU):
# - phpX.Y-fpm incluye cli, common (pdo, sockets, phar, posix, fileinfo, etc.) y opcache (built-in en 8.5)
# - phpX.Y-pgsql incluye pgsql + pdo_pgsql
# - phpX.Y-curl, phpX.Y-xml y phpX.Y-sqlite3 aseguran paridad completa con php:*-fpm oficial
RUN --mount=type=cache,target=/var/cache/apt,id=apt-cache-${TARGETARCH}-php-${PHP_VERSION},sharing=locked \
    --mount=type=cache,target=/var/lib/apt/lists,id=apt-lists-${TARGETARCH}-php-${PHP_VERSION},sharing=locked \
    DEBIAN_FRONTEND=noninteractive DEBCONF_NONINTERACTIVE_SEEN=true UCF_FORCE_CONFFNEW=1 \
    apt-get update -qq \
    && DEBIAN_FRONTEND=noninteractive DEBCONF_NONINTERACTIVE_SEEN=true UCF_FORCE_CONFFNEW=1 \
    apt-get -y --no-install-recommends --no-install-suggests install \
        "php${PHP_VERSION}-fpm" \
        "php${PHP_VERSION}-bcmath" \
        "php${PHP_VERSION}-curl" \
        "php${PHP_VERSION}-gd" \
        "php${PHP_VERSION}-intl" \
        "php${PHP_VERSION}-mbstring" \
        "php${PHP_VERSION}-pcov" \
        "php${PHP_VERSION}-pgsql" \
        "php${PHP_VERSION}-redis" \
        "php${PHP_VERSION}-sqlite3" \
        "php${PHP_VERSION}-xml" \
        "php${PHP_VERSION}-zip" \
    && DEBIAN_FRONTEND=noninteractive apt-get -y autoremove --purge \
    && ln -sf "/usr/sbin/php-fpm${PHP_VERSION}" /usr/local/sbin/php-fpm \
    && rm -rf /tmp/*

COPY ./php.ini /etc/php/${PHP_VERSION}/cli/php.ini
COPY ./php.ini /etc/php/${PHP_VERSION}/fpm/php.ini
COPY --from=qa-tools /opt/qa11x/composer /opt/qa11x/composer

RUN for bin in phpstan phpunit; do \
      if [[ -e "/opt/qa11x/composer/vendor/bin/${bin}" ]]; then \
        ln -sf "/opt/qa11x/composer/vendor/bin/${bin}" "/usr/local/bin/${bin}"; \
      fi; \
    done \
    && { \
         echo "memory_limit = 2G"; \
         echo "pcov.enabled = 1"; \
         echo "pcov.directory = auto"; \
         echo "pcov.exclude = \"~vendor~\""; \
       } > /usr/local/etc/php/conf.d/qa-11x.ini \
    && sed -i -E 's/^(listen\.owner|listen\.group|listen\.mode)[[:space:]]*=/;\1 =/' "/etc/php/${PHP_VERSION}/fpm/pool.d/www.conf" \
    && { \
         echo "[global]"; \
         echo "daemonize = no"; \
         echo "error_log = /proc/self/fd/2"; \
         echo "pid = /tmp/php-fpm.pid"; \
         echo ""; \
         echo "[www]"; \
         echo "user = www"; \
         echo "group = www"; \
         echo "listen = 9000"; \
         echo "access.log = /proc/self/fd/2"; \
         echo "clear_env = no"; \
         echo "catch_workers_output = yes"; \
         echo "decorate_workers_output = no"; \
       } > "/etc/php/${PHP_VERSION}/fpm/pool.d/zz-docker.conf" \
    && printf 'export PATH="/var/www/vendor/bin:/opt/qa11x/composer/vendor/bin:$PATH"\nexport COMPOSER_HOME="${COMPOSER_HOME:-/tmp/composer}"\n' > /etc/profile.d/qa11x-php.sh \
    && chmod 0644 /etc/profile.d/qa11x-php.sh \
    && chmod -R a+rX /opt/qa11x /usr/local/bin /usr/local/sbin /usr/bin/composer /usr/local/etc/php "/etc/php/${PHP_VERSION}" \
    && chown -R www:www /home/www /var/www \
    && rm -rf /root/.composer /root/.cache /tmp/* \
    && mkdir -p /tmp/composer \
    && chmod 1777 /tmp/composer

ENV HOME=/tmp \
    COMPOSER_HOME=/tmp/composer \
    COMPOSER_MEMORY_LIMIT=-1 \
    COMPOSER_NO_INTERACTION=1 \
    PHP_INI_SCAN_DIR=":/usr/local/etc/php/conf.d" \
    PATH="/var/www/vendor/bin:/opt/qa11x/composer/vendor/bin:${PATH}"

USER www
EXPOSE 9000
STOPSIGNAL SIGQUIT
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
  CMD php-fpm -t >/dev/null 2>&1 && php -v >/dev/null || exit 1
CMD ["php-fpm"]
