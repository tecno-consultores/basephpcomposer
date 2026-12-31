# Changelog

All notable changes to `sinfallas/basephpcomposer` are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.3.0] - 2026-12-31

### Added
- Added standalone Docker Hub overview (`DOCKERHUB.md`).

### Changed
- Rebuilt multi-architecture images (`8.2`, `8.3`, `8.4`, `8.5`, `latest`) with PHP patch releases `8.2.37`, `8.3.38`, `8.4.29`, and `8.5.14` from Sury Debian Trixie, refreshed `composer:2`, and updated `phpunit`.
- Migrated legacy `changelog` to Keep a Changelog format (`CHANGELOG.md`).

## [2026-12-02]

### Added
- Added offline `example/` PHP QA suite (PHPUnit + PCOV + PHPStan positive/negative fixtures), `validate`/`release` matrix in `docker-bake.hcl`, `HEALTHCHECK`, `GPL-2.0-only` SPDX metadata, Trivy `0.76.2` gate, and updated `README.md`.

## [2026-12-01]

### Changed
- Migrated base image to `debian:trixie-slim` with precompiled `packages.sury.org/php` `.deb` packages and parallel 4-stage `docker buildx bake` pipeline (`8.2`–`8.5`).

### Fixed
- Removed duplicate `upload_max_filesize` and `post_max_size` overrides from `qa-11x.ini` so canonical `php.ini` limits apply cleanly.

## [2026-11-13]

### Security
- Hardened non-root runtime (`USER www`, `HOME=/tmp`, `/tmp/composer` `1777`) and preinstalled global QA-11X v2 PHP tools (`phpstan`, `phpunit`) in `/opt/qa11x/composer`.

## [2024-11-23]

### Added
- Initial release of `sinfallas/basephpcomposer`.
