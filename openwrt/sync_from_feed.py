#!/usr/bin/env python3
import argparse
import subprocess
from collections import defaultdict
from pathlib import Path

import requests
import yaml
from yaml import CLoader as Loader

TMP_PATH = "/tmp/packages.adb"


def parse_adb(fpath) -> list:
    return yaml.load(
        subprocess.run(
            ["apk", "adbdump", fpath], stdout=subprocess.PIPE, check=True
        ).stdout.decode("utf-8"),
        Loader=Loader,
    ).get("packages", [])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(
        formatter_class=argparse.ArgumentDefaultsHelpFormatter,
        description="Sync from feeds",
    )
    parser.add_argument(
        "-d", "--directory", help="local directory for syncing", required=True
    )
    parser.add_argument(
        "-f",
        "--feed",
        help="remote url",
        default="https://downloads.openwrt.org/snapshots/packages/x86_64/packages/",
    )
    parser.add_argument(
        "-p",
        "--packages",
        nargs="*",
        default=[],
        help="package names to sync, will be inferred from local repo if not specified",
    )
    args = parser.parse_args()
    local_dir = Path(args.directory)
    feed_url: str = args.feed.rstrip("/")
    requested_pkg_names: list[str] = args.packages

    local_dir.mkdir(parents=True, exist_ok=True)

    local_map = defaultdict(dict)

    if not requested_pkg_names:
        local_adb = local_dir / "packages.adb"

        if not local_adb.exists():
            raise FileNotFoundError(f"local packages.adb not found at {local_adb}")

        local_db = parse_adb(local_adb)
        for package in local_db:
            local_map[package["name"]] = package
            requested_pkg_names.append(package["name"])

    # prepare upstream_map

    with requests.get(feed_url + "/packages.adb") as r, open(TMP_PATH, "wb") as f:
        f.write(r.content)

    upstream_db = parse_adb(TMP_PATH)

    upstream_map = {}
    for package in upstream_db:
        if package["name"] in requested_pkg_names:
            upstream_map[package["name"]] = package

    # compare two maps and then sync

    for pkgname in requested_pkg_names:
        if not pkgname in upstream_map:
            print(f"WARN: package {pkgname} not found in upstream feed")
            continue

        if local_map[pkgname].get("version", "") != upstream_map[pkgname]["version"]:
            # download
            print(f"INFO: downloading {pkgname}...")
            fname = f"{pkgname}-{upstream_map[pkgname]['version']}.apk"
            furl = feed_url + "/" + fname
            fpath = local_dir / fname
            with requests.get(furl) as r, open(fpath, "wb") as f:
                f.write(r.content)
