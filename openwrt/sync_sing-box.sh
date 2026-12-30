#!/usr/bin/env bash

set -euo pipefail

mkdir -p "$ROOT"

DB_PATH="$ROOT/packages.adb"

sync() {
  local name="$1"
  local replaces="$2"
  local upstream_version="$3"
  local local_version=""

  if [ -f "$DB_PATH" ]; then
    local_version=$(apk adbdump "$DB_PATH" \
      | yq ".packages.[] | select(.name == \"$name\") | .version")
  fi

  if [[ "$local_version" == "$upstream_version" ]]; then
    echo "Skipping $name, already the latest version: $upstream_version"
    return
  fi

  local url="https://github.com/SagerNet/sing-box/releases/download/v${upstream_version}/sing-box_${upstream_version}_openwrt_${ARCH}.apk"
  local src
  src=$(mktemp)
  curl -sL "$url" -o "$src"

  local files_dir
  files_dir=$(mktemp -d)
  apk extract --allow-untrusted --destination "$files_dir" "$src"

  trap 'rm -rf "$files_dir" "$src"' RETURN

  local src_opts
  readarray -d '' -t src_opts < <(apk adbdump "$src" | to_mkpkg_opts.py \
    --info "name:$name" \
    --info "provides:sing-box-any" \
    --info "replaces:$replaces")
  local version
  version=$(apk adbdump "$src" | yq -r '.info.version')
  apk --root "$APK_ROOT_DIR" mkpkg "${src_opts[@]}" \
    --files "$files_dir" \
    --output "$ROOT/$name-$version.apk"
}

echo "INFO: Fetching dev upstream version"
UPSTREAM_VERSION_DEV=$(curl -sL \
  -H "Accept: application/vnd.github+json" \
  -H "Authorization: Bearer $GITHUB_TOKEN" \
  -H "X-GitHub-Api-Version: 2026-03-10" \
  https://api.github.com/repos/SagerNet/sing-box/tags?per_page=1 \
  | jq -r '.[0].name')
if [ -z "$UPSTREAM_VERSION_DEV" ]; then
  echo "Failed to get dev upstream version"
  exit 1
fi
UPSTREAM_VERSION_DEV=${UPSTREAM_VERSION_DEV#v}

echo "INFO: Fetching upstream version"
UPSTREAM_VERSION=$(curl -sL \
  -H "Accept: application/vnd.github+json" \
  -H "Authorization: Bearer $GITHUB_TOKEN" \
  -H "X-GitHub-Api-Version: 2026-03-10" \
  https://api.github.com/repos/SagerNet/sing-box/releases/latest \
  | jq -r '.name'
)
if [ -z "$UPSTREAM_VERSION" ]; then
  echo "Failed to get upstream version"
  exit 1
fi

# prepare apk root
# https://github.com/SagerNet/sing-box/blob/1914b7044e237153661c19205a4f9f9fc525354d/.github/build_openwrt_apk.sh#L5-L15
# apk mkpkg resolves owner/group names through --root/etc/{passwd,group}.
APK_ROOT_DIR=$(mktemp -d)
trap 'rm -rf "$APK_ROOT_DIR"' EXIT
mkdir -p "$APK_ROOT_DIR/etc"
cat > "$APK_ROOT_DIR/etc/passwd" <<EOF
root:x:$(id -u):$(id -g):root:/root:/sbin/nologin
EOF
cat > "$APK_ROOT_DIR/etc/group" <<EOF
root:x:$(id -g):root
EOF

sync sing-box 'sing-box-dev sing-box-tiny' "$UPSTREAM_VERSION"
sync sing-box-dev 'sing-box sing-box-tiny' "$UPSTREAM_VERSION_DEV"
