# basephpcomposer

[![Descargas de Docker](https://img.shields.io/docker/pulls/sinfallas/basephpcomposer?style=flat&logo=docker&color=blue)](https://hub.docker.com/r/sinfallas/basephpcomposer)

Multi-architecture (`linux/amd64`, `linux/arm64`) PHP-FPM & Composer base image built on `debian:trixie-slim` with precompiled `.deb` packages from `packages.sury.org/php` for fast ARM64 builds without QEMU source compilation.

Supported tags: `8.2`, `8.3`, `8.4`, `8.5`, `latest` (`8.5`).

## Installed packages & QA tools

* `composer` (v2)
* `phpstan` (global QA tool)
* `phpunit` (global QA tool)
* `ca-certificates`, `curl`, `git`, `nano`, `unzip`, `wget`, `zip`

## Installed PHP extensions

* `bcmath`
* `curl`
* `gd`
* `intl`
* `mbstring`
* `opcache` (built-in on PHP 8.5)
* `pcntl`
* `pcov`
* `pdo`, `pdo_pgsql`, `pgsql`, `pdo_sqlite`, `sqlite3`
* `redis`
* `sockets`
* `xml` (`dom`, `simplexml`, `xmlreader`, `xmlwriter`)
* `zip`

## Local multi-arch build

Builds all supported versions (`8.2`, `8.3`, `8.4`, `8.5`, `latest`) in parallel using `docker-bake.hcl`:

```bash
./build.sh
```

Build a single target locally without pushing:

```bash
docker buildx bake php-8-5 --set php-8-5.platform=linux/arm64 --load
```

## Get this image on

* https://hub.docker.com/r/sinfallas/basephpcomposer

Copyright (C) 2026 Jesus Palencia <sinfallas@gmail.com> (Creado en Tecno Consultores)
