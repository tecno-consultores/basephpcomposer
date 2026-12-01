variable "REGISTRY_REPO" {
  default = "sinfallas/basephpcomposer"
}

variable "BUILD_DATE" {
  default = ""
}

variable "PLATFORMS" {
  default = ["linux/arm64", "linux/amd64"]
}

group "default" {
  targets = ["php-8-2", "php-8-3", "php-8-4", "php-8-5"]
}

target "_common" {
  context    = "."
  dockerfile = "Dockerfile"
  platforms  = PLATFORMS
  args = {
    BUILD_DATE = BUILD_DATE
  }
}

target "php-8-2" {
  inherits = ["_common"]
  args = {
    PHP_VERSION = "8.2"
  }
  tags = ["${REGISTRY_REPO}:8.2"]
}

target "php-8-3" {
  inherits = ["_common"]
  args = {
    PHP_VERSION = "8.3"
  }
  tags = ["${REGISTRY_REPO}:8.3"]
}

target "php-8-4" {
  inherits = ["_common"]
  args = {
    PHP_VERSION = "8.4"
  }
  tags = ["${REGISTRY_REPO}:8.4"]
}

target "php-8-5" {
  inherits = ["_common"]
  args = {
    PHP_VERSION = "8.5"
  }
  tags = [
    "${REGISTRY_REPO}:8.5",
    "${REGISTRY_REPO}:latest",
  ]
}
