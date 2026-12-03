#!/usr/bin/env python3
"""Crop explicitly mapped item icons from a WolvenKit-exported atlas and PNG.

Offline developer utility; it does not install images into the runtime.
Requires Python 3 and Pillow. See --help.
"""
import argparse
import json
import math
import re
import sys
from pathlib import Path

from PIL import Image

ITEM_ID = re.compile(r"[a-z0-9][a-z0-9_-]*")


def read_json(path):
    with path.open(encoding="utf-8-sig") as source:
        return json.load(source)


def crop_icons(atlas, texture, mapping, output):
    """Validate all requested parts before writing; never overwrite files."""
    slot = atlas["Data"]["RootChunk"]["slots"]["Elements"][0]
    depot = slot["texture"]["DepotPath"]["$value"]
    expected = Path(depot.replace("\\", "/")).stem
    if texture.stem.casefold() != expected.casefold():
        raise ValueError(f"Texture filename must match atlas texture: {expected}.png")
    if not isinstance(mapping, dict) or not mapping:
        raise ValueError("Mapping must be a non-empty JSON object: item ID -> atlas part")
    parts = {}
    for part in slot["parts"]:
        name = part["partName"]["$value"]
        parts.setdefault(name, []).append(part["clippingRectInUVCoords"])

    with Image.open(texture) as source:
        image = source.convert("RGBA")
    width, height = image.size
    plan = []
    for item_id, name in sorted(mapping.items()):
        if not ITEM_ID.fullmatch(item_id) or not isinstance(name, str):
            raise ValueError(f"Invalid mapping for {item_id!r}")
        matches = parts.get(name, [])
        if len(matches) != 1:
            raise ValueError(f"{item_id}: expected one part {name!r}, found {len(matches)}")
        uv = matches[0]
        left, top, right, bottom = (uv[k] for k in ("Left", "Top", "Right", "Bottom"))
        if not all(isinstance(v, (int, float)) and not isinstance(v, bool)
                   and math.isfinite(v) and 0 <= v <= 1 for v in (left, top, right, bottom)):
            raise ValueError(f"{item_id}: invalid UV rectangle")
        box = (round(left * width), round(top * height),
               round(right * width), round(bottom * height))
        if box[0] >= box[2] or box[1] >= box[3]:
            raise ValueError(f"{item_id}: empty or inverted rectangle")
        target = output / f"{item_id}.png"
        if target.exists() or target.is_symlink():
            raise FileExistsError(f"Refusing to overwrite {target}")
        icon = image.crop(box)
        if icon.getchannel("A").getbbox() is None:
            raise ValueError(f"{item_id}: icon is fully transparent")
        plan.append((target, icon))

    output.mkdir(parents=True, exist_ok=True)
    for target, icon in plan:
        # Exclusive creation also protects against an output appearing after validation.
        with target.open("xb") as destination:
            icon.save(destination, format="PNG")
    return [target for target, _ in plan]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--atlas", required=True, type=Path, help="Serialized .inkatlas.json")
    parser.add_argument("--texture", required=True, type=Path, help="Matching exported PNG")
    parser.add_argument("--mapping", required=True, type=Path, help="JSON object of KR IDs to exact atlas part names")
    parser.add_argument("--output", required=True, type=Path, help="Scratch output directory (not runtime)")
    args = parser.parse_args()
    try:
        paths = crop_icons(read_json(args.atlas), args.texture, read_json(args.mapping), args.output)
    except (OSError, ValueError, KeyError, TypeError, IndexError) as exc:
        print(f"Extraction failed: {exc}", file=sys.stderr)
        return 1
    print(f"Extracted {len(paths)} icon(s) to {args.output}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
