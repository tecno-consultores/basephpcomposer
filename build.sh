#!/usr/bin/env bash
# Made by Sinfallas <sinfallas@gmail.com>
# Licence: GPL-2.0-only

set -euo pipefail

if [[ "${EUID}" -eq 0 ]]; then
  printf '\033[0;31mERROR: NO debe ejecutarse como root.\033[0m\n' >&2
  exit 1
fi

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

readonly IMAGE_NAME="sinfallas/basephpcomposer"
readonly BUILDER_NAME="${BUILDER_NAME:-basephpcomposer-builder}"
readonly BUILDKIT_CONFIG="${SCRIPT_DIR}/buildkitd.toml"
readonly BAKE_FILE="${SCRIPT_DIR}/docker-bake.hcl"
readonly DEFAULT_VERSIONS=(8.2 8.3 8.4 8.5)
readonly LATEST_VERSION="${LATEST_VERSION:-8.5}"
readonly PLATFORMS="${PLATFORMS:-linux/arm64,linux/amd64}"
readonly TRIVY_IMAGE="aquasec/trivy:0.76.2@sha256:8f6bb947dbc528902e11f2f5be52f7b519f6a39d5d148f41166f2040499768fb"
readonly TRIVY_DB_REPOS="public.ecr.aws/aquasecurity/trivy-db:2,ghcr.io/aquasecurity/trivy-db:2,mirror.gcr.io/aquasec/trivy-db:2"
readonly TRIVY_JAVA_DB_REPOS="public.ecr.aws/aquasecurity/trivy-java-db:1,ghcr.io/aquasecurity/trivy-java-db:1,mirror.gcr.io/aquasec/trivy-java-db:1"

LOCAL_ONLY=0
VALIDATE_ONLY=0
ARM64_CHECK=0
PRINT_ONLY=0
CHECK_ONLY=0
BAKE_JOBS="${BAKE_JOBS:-2}"
SELECTED_VERSIONS=()

usage() {
  cat <<EOF
Uso: ${BASH_SOURCE[0]} [opciones] [versiones...]

Opciones:
  --local          Compila matriz en plataforma local, valida example/ + Trivy y etiqueta localmente sin publicar.
  --validate-only  Compila y valida example/ + Trivy sin etiquetar ni publicar.
  --arm64-check    Compila y valida linux/arm64 (PHP ${LATEST_VERSION}) sin publicar.
  --print          Muestra el plan resuelto de docker-bake.hcl y sale.
  --check          Ejecuta docker buildx bake --check y trivy config sobre Dockerfile.
  -j, --jobs N     Concurrencia máxima de Bake en validación local (por defecto: ${BAKE_JOBS}; publicación multi-arch serializada por versión).
  -h, --help       Muestra esta ayuda.

Versiones soportadas (opcional, por defecto todas): ${DEFAULT_VERSIONS[*]}
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --local)
      LOCAL_ONLY=1
      shift
      ;;
    --validate-only)
      VALIDATE_ONLY=1
      shift
      ;;
    --arm64-check)
      ARM64_CHECK=1
      shift
      ;;
    --print)
      PRINT_ONLY=1
      shift
      ;;
    --check)
      CHECK_ONLY=1
      shift
      ;;
    -j | --jobs)
      if [[ $# -lt 2 || ! "$2" =~ ^[1-9][0-9]*$ ]]; then
        printf '\033[0;31mERROR: --jobs requiere un entero positivo.\033[0m\n' >&2
        exit 1
      fi
      BAKE_JOBS="$2"
      shift 2
      ;;
    --jobs=*)
      val="${1#*=}"
      if [[ ! "$val" =~ ^[1-9][0-9]*$ ]]; then
        printf '\033[0;31mERROR: --jobs requiere un entero positivo.\033[0m\n' >&2
        exit 1
      fi
      BAKE_JOBS="$val"
      shift
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    8.2 | 8.3 | 8.4 | 8.5)
      SELECTED_VERSIONS+=("$1")
      shift
      ;;
    php-8-2 | php-8-3 | php-8-4 | php-8-5)
      ver="${1#php-}"
      SELECTED_VERSIONS+=("${ver//-/.}")
      shift
      ;;
    *)
      printf '\033[0;31mERROR: Opción o versión desconocida: %s\033[0m\n' "$1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

if [[ "${#SELECTED_VERSIONS[@]}" -eq 0 ]]; then
  SELECTED_VERSIONS=("${DEFAULT_VERSIONS[@]}")
fi

PHP_VERSIONS_CSV="$(IFS=,; printf '%s' "${SELECTED_VERSIONS[*]}")"
readonly LOCAL_ONLY VALIDATE_ONLY ARM64_CHECK PRINT_ONLY CHECK_ONLY BAKE_JOBS PHP_VERSIONS_CSV

case "$(uname -m)" in
  x86_64 | amd64) HOST_PLATFORM="linux/amd64" ;;
  aarch64 | arm64) HOST_PLATFORM="linux/arm64" ;;
  *)
    printf '\033[0;31mERROR: Arquitectura de host no soportada: %s.\033[0m\n' "$(uname -m)" >&2
    exit 1
    ;;
esac
readonly HOST_PLATFORM

CREATED_BUILDER=0
limpiar_recursos_temporales() {
  local v
  for v in "${SELECTED_VERSIONS[@]}"; do
    docker image rm -f "${IMAGE_NAME}:validate-${v}" >/dev/null 2>&1 || true
  done
  docker image rm -f "${IMAGE_NAME}:validate-arm64-${LATEST_VERSION}" >/dev/null 2>&1 || true
  if [[ "$CREATED_BUILDER" -eq 1 ]]; then
    docker buildx rm -f "$BUILDER_NAME" >/dev/null 2>&1 || true
    CREATED_BUILDER=0
  fi
}
trap limpiar_recursos_temporales EXIT

if ! docker info >/dev/null 2>&1 || ! docker buildx version >/dev/null 2>&1; then
  printf '\033[0;31mERROR: Docker o docker buildx no están disponibles.\033[0m\n' >&2
  exit 1
fi

if [[ ! -f "${SCRIPT_DIR}/Dockerfile" || ! -f "$BAKE_FILE" || ! -f "${SCRIPT_DIR}/example/composer.json" ]]; then
  printf '\033[0;31mERROR: Faltan Dockerfile, docker-bake.hcl o example/composer.json en %s.\033[0m\n' "$SCRIPT_DIR" >&2
  exit 1
fi

CURRENT_DATE="${BUILD_DATE:-$(date -u +'%Y-%m-%dT%H:%M:%SZ')}"
readonly CURRENT_DATE

auditar_trivy_config() {
  printf '\033[1;33m==> Auditando Dockerfile con Trivy config...\033[0m\n'
  docker run --rm --restart=no --network none \
    -v "${SCRIPT_DIR}:/src:ro" \
    "$TRIVY_IMAGE" config \
    --file-patterns 'dockerfile:^Dockerfile.*$' \
    --severity HIGH,CRITICAL \
    --exit-code 1 \
    /src
}

if [[ "$PRINT_ONLY" -eq 1 ]]; then
  env REGISTRY_REPO="$IMAGE_NAME" BUILD_DATE="$CURRENT_DATE" HOST_PLATFORM="$HOST_PLATFORM" \
    PLATFORMS="$PLATFORMS" PHP_VERSIONS="$PHP_VERSIONS_CSV" LATEST_VERSION="$LATEST_VERSION" \
    docker buildx bake --file "$BAKE_FILE" --print validate validate-arm64 release
  exit 0
fi

if [[ "$CHECK_ONLY" -eq 1 ]]; then
  env REGISTRY_REPO="$IMAGE_NAME" BUILD_DATE="$CURRENT_DATE" HOST_PLATFORM="$HOST_PLATFORM" \
    PLATFORMS="$PLATFORMS" PHP_VERSIONS="$PHP_VERSIONS_CSV" LATEST_VERSION="$LATEST_VERSION" \
    docker buildx bake --file "$BAKE_FILE" --check validate release
  auditar_trivy_config
  exit 0
fi

asegurar_builder() {
  local platforms_info
  if ! docker buildx inspect "$BUILDER_NAME" >/dev/null 2>&1; then
    if [[ -f "$BUILDKIT_CONFIG" ]]; then
      docker buildx create --name "$BUILDER_NAME" --driver docker-container --buildkitd-config "$BUILDKIT_CONFIG" --bootstrap >/dev/null
    else
      docker buildx create --name "$BUILDER_NAME" --driver docker-container --bootstrap >/dev/null
    fi
    CREATED_BUILDER=1
  fi
  platforms_info="$(docker buildx inspect --bootstrap "$BUILDER_NAME")"
  if [[ "$platforms_info" != *"linux/arm64"* || "$platforms_info" != *"linux/amd64"* ]]; then
    docker run --privileged --rm tonistiigi/binfmt --install all
    docker buildx inspect --bootstrap "$BUILDER_NAME" >/dev/null
  fi
}

publicar_version() {
  local ver="$1"
  local attempt
  local max_attempts=2

  for ((attempt = 1; attempt <= max_attempts; attempt++)); do
    printf '\033[1;34m==> [3/3] Publicando PHP %s multi-arch (%s) [intento %d/%d]...\033[0m\n' \
      "$ver" "$PLATFORMS" "$attempt" "$max_attempts"
    if env REGISTRY_REPO="$IMAGE_NAME" BUILD_DATE="$CURRENT_DATE" HOST_PLATFORM="$HOST_PLATFORM" \
      PLATFORMS="$PLATFORMS" PHP_VERSIONS="$ver" LATEST_VERSION="$LATEST_VERSION" \
      docker buildx bake --builder "$BUILDER_NAME" --file "$BAKE_FILE" --jobs 1 --push release; then
      return 0
    fi
    if [[ "$attempt" -lt "$max_attempts" ]]; then
      printf '\033[1;33mWARN: Falló la publicación de PHP %s; re-inicializando builder %s antes de reintentar...\033[0m\n' \
        "$ver" "$BUILDER_NAME" >&2
      asegurar_builder
    fi
  done

  printf '\033[0;31mERROR: No se pudo publicar PHP %s tras %d intentos.\033[0m\n' "$ver" "$max_attempts" >&2
  return 1
}

validar_imagen() {
  local php_ver="$1"
  local test_tag="$2"
  local expected_arch="${3:-}"
  local host_uid host_gid source_label
  host_uid="$(id -u)"
  host_gid="$(id -g)"

  printf '\033[1;33m==> Validando %s (PHP %s, USER www, --network none --read-only, example/ + negativo)...\033[0m\n' "$test_tag" "$php_ver"
  source_label="$(docker image inspect --format '{{index .Config.Labels "org.opencontainers.image.source"}}' "$test_tag")"
  if [[ "$source_label" != "https://github.com/tecno-consultores/basephpcomposer" ]]; then
    printf '\033[0;31mERROR: Label oci.source inesperado: %s\033[0m\n' "$source_label" >&2
    exit 1
  fi

  docker run --rm --restart=no --network none --read-only \
    --tmpfs /tmp:rw,exec,nosuid,nodev \
    -e "EXPECTED_PHP=${php_ver}" \
    -e "EXPECTED_ARCH=${expected_arch}" \
    "$test_tag" bash -euo pipefail -c '
      [[ "$(whoami)" == "www" ]]
      if [[ -n "${EXPECTED_ARCH}" ]]; then
        [[ "$(uname -m)" == "${EXPECTED_ARCH}" ]]
      fi
      actual_php="$(php -r "echo PHP_MAJOR_VERSION.\".\".PHP_MINOR_VERSION;")"
      [[ "$actual_php" == "${EXPECTED_PHP}" ]]
      php-fpm -t >/dev/null 2>&1
      composer --version >/dev/null
      phpunit --version >/dev/null
      phpstan --version >/dev/null
    '

  docker run --rm --restart=no --network none --read-only \
    --tmpfs /tmp:rw,exec,nosuid,nodev \
    -u "${host_uid}:${host_gid}" \
    -e HOME=/tmp \
    -e COMPOSER_HOME=/tmp/composer \
    -v "${SCRIPT_DIR}/example:/src:ro" \
    "$test_tag" bash -euo pipefail -c '
      cp -a /src/. /tmp/work
      cd /tmp/work
      composer validate --strict --no-check-publish --no-check-lock
      composer dump-autoload --no-interaction --optimize >/dev/null
      php -d pcov.enabled=1 -d pcov.directory=src /opt/qa11x/composer/vendor/bin/phpunit \
        --configuration=phpunit.xml \
        --coverage-cobertura /tmp/cobertura.xml
      [[ -s /tmp/cobertura.xml ]]
      php -r '\''
        $xml = simplexml_load_file("/tmp/cobertura.xml");
        if ($xml === false) { fwrite(STDERR, "Invalid cobertura XML\n"); exit(1); }
        $rate = (float) $xml["line-rate"];
        if ($rate < 0.95) { fwrite(STDERR, "Coverage below 95%: " . $rate . "\n"); exit(1); }
      '\''
      phpstan analyse --configuration=phpstan.neon --no-progress
      if phpstan analyse --level=max --no-progress --memory-limit=1G tests/negative_fixtures/BadTypes.php >/dev/null 2>&1; then
        echo "ERROR: phpstan no falló con BadTypes.php" >&2
        exit 1
      fi
    '

  printf '\033[1;33m==> Auditando %s con Trivy image (HIGH/CRITICAL = 0)...\033[0m\n' "$test_tag"
  docker run --rm --restart=no \
    -v /var/run/docker.sock:/var/run/docker.sock:ro \
    -v qa11x_trivy_cache:/root/.cache/trivy \
    "$TRIVY_IMAGE" image \
    --db-repository "$TRIVY_DB_REPOS" \
    --java-db-repository "$TRIVY_JAVA_DB_REPOS" \
    --severity HIGH,CRITICAL \
    --ignore-unfixed \
    --exit-code 1 \
    "$test_tag"
}

asegurar_builder
auditar_trivy_config

if [[ "$ARM64_CHECK" -eq 1 ]]; then
  printf '\033[1;34m==> [ARM64] Compilando y validando PHP %s (linux/arm64)...\033[0m\n' "$LATEST_VERSION"
  env REGISTRY_REPO="$IMAGE_NAME" BUILD_DATE="$CURRENT_DATE" HOST_PLATFORM="$HOST_PLATFORM" \
    PLATFORMS="$PLATFORMS" PHP_VERSIONS="$PHP_VERSIONS_CSV" LATEST_VERSION="$LATEST_VERSION" \
    docker buildx bake --builder "$BUILDER_NAME" --file "$BAKE_FILE" --jobs "$BAKE_JOBS" validate-arm64
  validar_imagen "$LATEST_VERSION" "${IMAGE_NAME}:validate-arm64-${LATEST_VERSION}" "aarch64"
  printf '\033[1;32m✔ Validación linux/arm64 completada con éxito.\033[0m\n'
  exit 0
fi

printf '\033[1;34m==> [1/3] Compilando PHP %s en %s con docker buildx bake (jobs=%s)...\033[0m\n' "${SELECTED_VERSIONS[*]}" "$HOST_PLATFORM" "$BAKE_JOBS"
env REGISTRY_REPO="$IMAGE_NAME" BUILD_DATE="$CURRENT_DATE" HOST_PLATFORM="$HOST_PLATFORM" \
  PLATFORMS="$PLATFORMS" PHP_VERSIONS="$PHP_VERSIONS_CSV" LATEST_VERSION="$LATEST_VERSION" \
  docker buildx bake --builder "$BUILDER_NAME" --file "$BAKE_FILE" --jobs "$BAKE_JOBS" validate

printf '\033[1;34m==> [2/3] Validando PHP %s...\033[0m\n' "${SELECTED_VERSIONS[*]}"
for ver in "${SELECTED_VERSIONS[@]}"; do
  validar_imagen "$ver" "${IMAGE_NAME}:validate-${ver}"
done

if [[ "$LOCAL_ONLY" -eq 1 ]]; then
  for ver in "${SELECTED_VERSIONS[@]}"; do
    docker tag "${IMAGE_NAME}:validate-${ver}" "${IMAGE_NAME}:${ver}"
    if [[ "$ver" == "$LATEST_VERSION" ]]; then
      docker tag "${IMAGE_NAME}:validate-${ver}" "${IMAGE_NAME}:latest"
    fi
  done
  printf '\033[1;32m✔ Imágenes locales certificadas y etiquetadas (%s).\033[0m\n' "${SELECTED_VERSIONS[*]}"
  exit 0
fi

if [[ "$VALIDATE_ONLY" -eq 1 ]]; then
  printf '\033[1;32m✔ Validación local completada (--validate-only).\033[0m\n'
  exit 0
fi

printf '\033[1;34m==> [2.5/3] Validación previa linux/arm64 (PHP %s) antes de publicar...\033[0m\n' "$LATEST_VERSION"
env REGISTRY_REPO="$IMAGE_NAME" BUILD_DATE="$CURRENT_DATE" HOST_PLATFORM="$HOST_PLATFORM" \
  PLATFORMS="$PLATFORMS" PHP_VERSIONS="$PHP_VERSIONS_CSV" LATEST_VERSION="$LATEST_VERSION" \
  docker buildx bake --builder "$BUILDER_NAME" --file "$BAKE_FILE" --jobs "$BAKE_JOBS" validate-arm64
validar_imagen "$LATEST_VERSION" "${IMAGE_NAME}:validate-arm64-${LATEST_VERSION}" "aarch64"

printf '\033[1;34m==> [3/3] Publicando PHP %s multi-arch (%s) de forma serializada...\033[0m\n' "${SELECTED_VERSIONS[*]}" "$PLATFORMS"
for ver in "${SELECTED_VERSIONS[@]}"; do
  publicar_version "$ver"
done

printf '\033[1;32mfinalizado...\033[0m\n'
exit 0
