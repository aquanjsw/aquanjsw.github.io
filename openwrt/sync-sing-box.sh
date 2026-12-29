#!/usr/bin/env bash

arch="x86_64"
base_dir=""

usage() {
  local exit_code="${1:-1}"
  echo "Usage: $0 [-a <arch>] -b <base_dir>" >&2
  exit "$exit_code"
}

while getopts ":a:b:h" opt; do
  case "$opt" in
    a)
      arch="$OPTARG"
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
  echo "Error: base_dir (-b) is required (dirname of packages.adb)" >&2
  usage
fi

mkdir -p "$base_dir"

upstream_version=$(curl -sL \
  -H "Accept: application/vnd.github+json" \
  -H "Authorization: Bearer $GITHUB_TOKEN" \
  -H "X-GitHub-Api-Version: 2026-03-10" \
  https://api.github.com/repos/SagerNet/sing-box/tags?per_page=1 \
  | jq -r '.[0].name')
upstream_version=${upstream_version#v}

adb_fpath="${base_dir}/packages.adb"
local_version=""
if [ -f "$adb_fpath" ]; then
  local_version=$(apk adbdump "$adb_fpath" | yq '.packages.[] | select(.name == "sing-box") | .version')
fi

if [[ "$local_version" == "$upstream_version" ]]; then
  echo "sing-box is up to date"
  exit 0
fi

url="https://github.com/SagerNet/sing-box/releases/download/v${upstream_version}/sing-box_${upstream_version}_openwrt_${arch}.apk"

apk_version=$(echo "$upstream_version" | sed -E 's/-([a-z]+)\.([0-9]+)/_\1\2/')
curl -sL --output-dir "$base_dir" "$url" -o "sing-box-${apk_version}-r0.apk"
