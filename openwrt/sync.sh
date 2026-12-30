#!/usr/bin/env bash

set -euo pipefail

ARCHS="${ARCHS:-x86_64}"
IFS=' ' read -ra ARCHS <<< "$ARCHS"

for ARCH in "${ARCHS[@]}"; do
  ROOT="$BASE_DIR/$ARCH"
  mkdir -p "$ROOT"

  ARCH="$ARCH" ROOT="$ROOT" sync_sing-box.sh
  FEED="https://downloads.openwrt.org/snapshots/packages/$ARCH/packages/" \
    PACKAGES="miniupnpd-nftables" \
    ROOT="$ROOT" sync_from_feed.sh

  pushd "$ROOT"
  apk mkndx --allow-untrusted -o packages.adb --sign-key "$KEY" ./*.apk
  popd
done
