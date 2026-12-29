#!/usr/bin/env bash

set -euo pipefail

key=${FEED_KEYFILE:-?FEED_KEYFILE must be set}

archs=("x86_64")
base_dir=""

usage() {
  local exit_code="${1:-1}"
  echo "Usage: $0 [-a <archs>] -b <base_dir>"
  echo "  -a <archs>     Comma-separated list of architectures to build for,"
  echo "                 e.g. 'x86_64,aarch64_cortex-a72'."
  echo "                 See https://downloads.openwrt.org/snapshots/packages/"
  echo "                 for a complete list of architectures."
  echo "                 Defaults to x86_64 only by default"
  echo "  -b <base_dir>  Base directory for the build"
  echo "  -h             Show this help message"
  exit "$exit_code"
}

while getopts ":a:b:h" opt; do
  case "$opt" in
    a)
      IFS=', ' read -ra archs <<< "$OPTARG"
      ;;
    b)
      base_dir="$OPTARG"
      ;;
    h)
      usage 0
      ;;
    \?)
      echo "Invalid option: -$OPTARG" >&2
      usage 1
      ;;
    :)
      echo "Option -$OPTARG requires an argument." >&2
      usage 1
      ;;
  esac
done
shift $((OPTIND - 1))

if [[ -z "$base_dir" ]]; then
  echo "Error: -b <base_dir> is required" >&2
  usage 1
fi


for arch in "${archs[@]}"; do
  arch_dir="${base_dir}/${arch}"
  mkdir -p "${arch_dir}"

  sync-sing-box.sh -a "${arch}" -b "${arch_dir}" || true

  sync_from_feed.py -d "${arch_dir}" \
    -f https://downloads.openwrt.org/snapshots/packages/x86_64/packages/ \
    -p miniupnpd-nftables || true

  pushd "${arch_dir}"
  apk mkndx --allow-untrusted -o packages.adb --sign-key "${key}" ./*.apk
  popd
done
