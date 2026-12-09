#!/usr/bin/env bash
# Download optional cross toolchains for ARMv5 BMC matrix builds.
# Usage: ./scripts/fetch-toolchains.sh [all|bmc-probes-ci|matrix]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TC="${ROOT}/toolchains"
PROFILE="${1:-${FETCH_PROFILE:-all}}"
mkdir -p "$TC"
cd "$TC"

CURL_OPTS=( -fL --connect-timeout 30 --max-time 900 --retry 2 --retry-delay 5 )

fetch_extract() {
  local url="$1" dir="$2"
  if [[ -d "$dir" ]]; then
    echo "OK: $dir already present"
    return 0
  fi
  local base
  base="$(basename "$url")"
  echo "Fetching $url ..."
  curl "${CURL_OPTS[@]}" -o "$base" "$url"
  case "$base" in
    *.tar.xz) tar -xJf "$base" ;;
    *.tar.bz2) tar -xjf "$base" ;;
    *.tar.gz|*.tgz) tar -xzf "$base" ;;
    *) echo "Unknown archive: $base" >&2; exit 1 ;;
  esac
  rm -f "$base"
  if [[ ! -d "$dir" ]]; then
    echo "WARN: expected directory $dir after extract; listing:" >&2
    ls -la >&2
    exit 1
  fi
}

fetch_extract_optional() {
  local url="$1" dir="$2"
  if fetch_extract "$url" "$dir"; then
    return 0
  fi
  echo "WARN: optional toolchain fetch failed (continuing): $url" >&2
  rm -f "$(basename "$url")" 2>/dev/null || true
  return 0
}

fetch_bootlin_glibc() {
  fetch_extract \
    "https://toolchains.bootlin.com/downloads/releases/toolchains/armv5-eabi/tarballs/armv5-eabi--glibc--stable-2017.05-toolchains-1-1.tar.bz2" \
    "armv5-eabi--glibc--stable"
  fetch_extract \
    "https://toolchains.bootlin.com/downloads/releases/toolchains/armv5-eabi/tarballs/armv5-eabi--glibc--stable-2018.11-1.tar.bz2" \
    "armv5-eabi--glibc--stable-2018.11-1"
}

fetch_musl() {
  # musl.cc is often unreachable from GitHub Actions; optional for BMC probe releases.
  fetch_extract_optional \
    "https://musl.cc/armv5l-linux-musleabi-cross.tgz" \
    "armv5l-linux-musleabi-cross"
}

fetch_uclibc() {
  fetch_extract_optional \
    "https://toolchains.bootlin.com/downloads/releases/toolchains/armv5-eabi/tarballs/armv5-eabi--uclibc--stable-2017.05-toolchains-1-1.tar.bz2" \
    "armv5-eabi--uclibc--stable"
}

case "$PROFILE" in
  bmc-probes-ci)
    echo "Profile: bmc-probes-ci (Bootlin glibc required; musl/uClibc best-effort)"
    fetch_bootlin_glibc
    fetch_musl
    fetch_uclibc
    ;;
  matrix)
    echo "Profile: matrix (musl + Bootlin glibc 2018.11)"
    fetch_extract \
      "https://musl.cc/armv5l-linux-musleabi-cross.tgz" \
      "armv5l-linux-musleabi-cross"
    fetch_extract \
      "https://toolchains.bootlin.com/downloads/releases/toolchains/armv5-eabi/tarballs/armv5-eabi--glibc--stable-2018.11-1.tar.bz2" \
      "armv5-eabi--glibc--stable-2018.11-1"
    ;;
  all)
    echo "Profile: all"
    fetch_extract \
      "https://musl.cc/armv5l-linux-musleabi-cross.tgz" \
      "armv5l-linux-musleabi-cross"
    fetch_bootlin_glibc
    fetch_uclibc
    ;;
  *)
    echo "Unknown profile: $PROFILE" >&2
    exit 1
    ;;
esac

echo "Toolchains ready under $TC (profile=$PROFILE)"