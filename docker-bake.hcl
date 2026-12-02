variable "REGISTRY_REPO" {
  default = "sinfallas/basephpcomposer"
}

variable "PHP_VERSIONS" {
  default = "8.2,8.3,8.4,8.5"
}

variable "LATEST_VERSION" {
  default = "8.5"
}

variable "BUILD_DATE" {
  default = ""
}

variable "HOST_PLATFORM" {
  default = "linux/amd64"
}

variable "PLATFORMS" {
  default = "linux/arm64,linux/amd64"
}

group "default" {
  targets = ["validate"]
}

target "_common" {
  context    = "."
  dockerfile = "Dockerfile"
  pull       = true
  args = {
    BUILD_DATE = BUILD_DATE != "" ? BUILD_DATE : timestamp()
  }
}

target "validate" {
  inherits = ["_common"]
  name     = "validate-${replace(version, ".", "-")}"
  matrix = {
    version = split(",", PHP_VERSIONS)
  }
  args = {
    PHP_VERSION = version
  }
  platforms = [HOST_PLATFORM]
  tags      = ["${REGISTRY_REPO}:validate-${version}"]
  output    = ["type=docker,compression=uncompressed"]
}

target "validate-arm64" {
  inherits  = ["_common"]
  platforms = ["linux/arm64"]
  args = {
    PHP_VERSION = LATEST_VERSION
  }
  tags   = ["${REGISTRY_REPO}:validate-arm64-${LATEST_VERSION}"]
  output = ["type=docker,compression=uncompressed"]
}

target "release" {
  inherits = ["_common"]
  name     = "php-${replace(version, ".", "-")}"
  matrix = {
    version = split(",", PHP_VERSIONS)
  }
  args = {
    PHP_VERSION = version
  }
  platforms = split(",", PLATFORMS)
  tags = version == LATEST_VERSION ? [
    "${REGISTRY_REPO}:${version}",
    "${REGISTRY_REPO}:latest",
  ] : [
    "${REGISTRY_REPO}:${version}",
  ]
}
