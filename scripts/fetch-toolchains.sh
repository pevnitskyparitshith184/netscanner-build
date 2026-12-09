#!/usr/bin/env bash
# Download optional cross toolchains for ARMv5 BMC matrix builds.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TC="${ROOT}/toolchains"
mkdir -p "$TC"
cd "$TC"

fetch_extract() {
  local url="$1" dir="$2"
  if [[ -d "$dir" ]]; then
    echo "OK: $dir already present"
    return 0
  fi
  local base
  base="$(basename "$url")"
  echo "Fetching $url ..."
  curl -fL --retry 3 -o "$base" "$url"
  case "$base" in
    *.tar.xz) tar -xJf "$base" ;;
    *.tar.bz2) tar -xjf "$base" ;;
    *.tar.gz|*.tgz) tar -xzf "$base" ;;
    *) echo "Unknown archive: $base" >&2; exit 1 ;;
  esac
  rm -f "$base"
}

fetch_extract "https://musl.cc/armv5l-linux-musleabi-cross.tgz" "armv5l-linux-musleabi-cross"
# Oldest Bootlin armv5 **glibc** (2017.05 → glibc **2.24**); used for **dynamic** BMC builds.
fetch_extract \
  "https://toolchains.bootlin.com/downloads/releases/toolchains/armv5-eabi/tarballs/armv5-eabi--glibc--stable-2017.05-toolchains-1-1.tar.bz2" \
  "armv5-eabi--glibc--stable"
# Bootlin 2018.11 ≈ glibc 2.27-era (static matrix / probe C).
fetch_extract \
  "https://toolchains.bootlin.com/downloads/releases/toolchains/armv5-eabi/tarballs/armv5-eabi--glibc--stable-2018.11-1.tar.bz2" \
  "armv5-eabi--glibc--stable-2018.11-1"
# Oldest stable Bootlin armv5 uClibc (matches ~2016 BMC rootfs era).
fetch_extract \
  "https://toolchains.bootlin.com/downloads/releases/toolchains/armv5-eabi/tarballs/armv5-eabi--uclibc--stable-2017.05-toolchains-1-1.tar.bz2" \
  "armv5-eabi--uclibc--stable"

echo "Toolchains ready under $TC"