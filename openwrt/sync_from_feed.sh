#!/usr/bin/env bash

set -euo pipefail

CLEANUP_PATHS=()
trap 'rm -rf "${CLEANUP_PATHS[@]}"' EXIT

UPSTREAM_DB_URL="$FEED/packages.adb"
UPSTREAM_DB=$(mktemp)
CLEANUP_PATHS+=("$UPSTREAM_DB")
curl -sL "$UPSTREAM_DB_URL" > "$UPSTREAM_DB"

if [[ ! -f "$UPSTREAM_DB" ]]; then
    echo "Failed to download upstream database from $UPSTREAM_DB_URL"
    exit 1
fi

LOCAL_DB="$ROOT/packages.adb"

get_pkg_version() {
  local db="$1"
  local pkgname="$2"
  # shellcheck disable=SC2034 # Output parameter via nameref
  local -n version="$3"

  if [[ ! -f "$db" ]]; then
    echo "WARN: Database $db not found"
    version=""
    return 1
  fi

  version=$(apk adbdump "$db" \
    | yq -r ".packages.[] | select(.name == \"$pkgname\") | .version")
}

get_sync_url() {
  local pkgname="$1"
  local -n sync_url="$2"

  local upstream_version
  get_pkg_version "$UPSTREAM_DB" "$pkgname" upstream_version
  if [[ -z "$upstream_version" ]]; then
    echo "WARN: Package $pkgname not found in upstream database"
    sync_url=""
    return 1
  fi

  local local_version
  get_pkg_version "$LOCAL_DB" "$pkgname" local_version || true
  if [[ "$local_version" == "$upstream_version" ]]; then
    echo "INFO: Package $pkgname is up to date"
    sync_url=""
    return 0
  fi

  sync_url="$FEED/$pkgname-$upstream_version.apk"
}

IFS=' ' read -ra PACKAGES <<< "$PACKAGES"

SYNC_URL=""
for pkgname in "${PACKAGES[@]}"; do
  get_sync_url "$pkgname" SYNC_URL
  if [[ -n "$SYNC_URL" ]]; then
    echo "INFO: Syncing $pkgname from $SYNC_URL"
    curl -sOL "$SYNC_URL" --output-dir "$ROOT"
  fi
done
