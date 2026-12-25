# sinfallas/basephpcomposer

[![Docker Pulls](https://img.shields.io/docker/pulls/sinfallas/basephpcomposer?style=flat&logo=docker&color=blue)](https://hub.docker.com/r/sinfallas/basephpcomposer)
[![Multi-Arch](https://img.shields.io/badge/Arch-linux%2Famd64%20%7C%20linux%2Farm64-informational)](https://hub.docker.com/r/sinfallas/basephpcomposer)
[![Non-Root](https://img.shields.io/badge/User-www%20(1000%3A1000)%20non--root-brightgreen)](https://hub.docker.com/r/sinfallas/basephpcomposer)
[![License: GPL-2.0-only](https://img.shields.io/badge/License-GPL--2.0--only-blue.svg)](https://github.com/tecno-consultores/basephpcomposer/blob/main/LICENSE)
[![Docs](https://img.shields.io/badge/Docs-EN%20%7C%20ES-0db7ed)](https://docs-11x.tecnoconsultores.net/qa-11x/docker-images/)

A ready-to-use, non-root, multi-architecture **PHP-FPM + Composer** container image on Debian `trixie-slim` (`packages.sury.org/php`) preloaded with common production extensions (**PostgreSQL**, **SQLite**, **Redis**, **GD**, **OPcache**, **PCOV**) plus global **PHPStan** and **PHPUnit** — usable both as a hardened **PHP-FPM app runtime** and as a **CLI test/lint runner** with zero host installs.

**Works 100% standalone** in any PHP/Laravel/Symfony app, Docker Compose stack, or CI/CD pipeline. It is also used as an official PHP image by the [QA-11X](https://docs-11x.tecnoconsultores.net/qa-11x/) ecosystem, though **no QA-11X setup is required**.

---

## Quick Start (Standalone Usage)

### 1. Run Composer, PHPStan, and PHPUnit on your project

```bash
docker run --rm \
  -u "$(id -u):$(id -g)" \
  -e HOME=/tmp \
  -e COMPOSER_HOME=/tmp/composer \
  -v "$(pwd):/var/www" \
  -w /var/www \
  sinfallas/basephpcomposer:latest \
  bash -euo pipefail -c "phpstan analyse --no-progress && phpunit"
```

### 2. Use as a hardened PHP-FPM service in `docker-compose.yml`

```yaml
services:
  php-fpm:
    image: sinfallas/basephpcomposer:8.5
    read_only: true
    cap_drop:
      - ALL
    security_opt:
      - no-new-privileges:true
    tmpfs:
      - /tmp:rw,exec,nosuid,nodev
    environment:
      HOME: /tmp
      COMPOSER_HOME: /tmp/composer
    ports:
      - "127.0.0.1:9000:9000"
    volumes:
      - .:/var/www:ro
```

---

## Supported Tags & Architectures

| Tag | PHP / Base OS | Architectures | Channel |
| :--- | :--- | :--- | :--- |
| `latest`, `8.5` | PHP `8.5` FPM (`debian:trixie-slim` + Sury) | `linux/amd64`, `linux/arm64` | Current default |
| `8.4` | PHP `8.4` FPM (`debian:trixie-slim` + Sury) | `linux/amd64`, `linux/arm64` | Active supported branch |
| `8.3` | PHP `8.3` FPM (`debian:trixie-slim` + Sury) | `linux/amd64`, `linux/arm64` | Active supported branch |
| `8.2` | PHP `8.2` FPM (`debian:trixie-slim` + Sury) | `linux/amd64`, `linux/arm64` | Maintenance branch |

---

## What's Included

- **PHP-FPM & CLI Tools:** PHP `8.2`–`8.5` (`php-fpm` default CMD on port `9000`), `composer` v2, global `phpstan` and `phpunit` in `/usr/local/bin`.
- **PHP Extensions:** `bcmath`, `curl`, `gd`, `intl`, `mbstring`, `pcntl`, `pcov`, `pdo`, `pdo_pgsql`, `pgsql`, `pdo_sqlite`, `sqlite3`, `redis`, `sockets`, `xml` (`dom`, `simplexml`, `xmlreader`, `xmlwriter`), `zip`, `Zend OPcache`.
- **Hardened INI Defaults:** `expose_php=Off`, `display_errors=Off`, strict HttpOnly/Secure/SameSite session cookies, `memory_limit=2G`, PCOV coverage ready (`pcov.enabled=1`).
- **Container Defaults:** `USER www` (`1000:1000`, also supports arbitrary `-u "$(id -u):$(id -g)"`), `WORKDIR /var/www`, `EXPOSE 9000`, `HOME=/tmp`, `COMPOSER_HOME=/tmp/composer`.

---

## Documentation, Source & Support

- **Full Standalone Guide, CI/CD & Coverage Recipes:** [English](https://docs-11x.tecnoconsultores.net/qa-11x/docker-images/) · [Español](https://docs-11x.tecnoconsultores.net/es/qa-11x/docker-images/)
- **Docker Troubleshooting (UID/GID, caches & read-only tips):** [docs-11x.tecnoconsultores.net/qa-11x/docker-troubleshooting/](https://docs-11x.tecnoconsultores.net/qa-11x/docker-troubleshooting/)
- **Source Code, Dockerfile & Local Build Guide:** [github.com/tecno-consultores/basephpcomposer](https://github.com/tecno-consultores/basephpcomposer)
- **License:** [GPL-2.0-only](https://github.com/tecno-consultores/basephpcomposer/blob/main/LICENSE) — Copyright (C) 2026 Jesus Palencia (Tecno Consultores)
