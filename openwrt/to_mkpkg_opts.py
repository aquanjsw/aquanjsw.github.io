#!/usr/bin/env python3
import argparse
import sys
from tempfile import NamedTemporaryFile

import yaml

UNWANTED_INFOS = ["hashes", "installed-size"]

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--info", action="append", default=[])
    args = parser.parse_args()

    manual_infos = {}
    for info in args.info:
        key, value = info.split(":", 1)
        manual_infos[key] = value

    raw = sys.stdin.read()
    metas: dict = yaml.safe_load(raw)
    infos = metas["info"]

    opts = []
    unwanted_infos = UNWANTED_INFOS + list(manual_infos.keys())
    for key, value in infos.items():
        if key in unwanted_infos:
            continue
        if isinstance(value, list):
            value = " ".join(value)
        opts.extend(["--info", f"{key}:{value}"])

    for info in args.info:
        opts.extend(["--info", f"{info}"])

    for key, value in metas.get("scripts", {}).items():
        with NamedTemporaryFile("w", delete=False) as f:
            f.write(value)
            f.flush()
            opts.extend(["--script", f"{key}:{f.name}"])

    for opt in opts:
        sys.stdout.write(opt + "\0")
