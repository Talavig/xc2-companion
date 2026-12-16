"""Generate the offline package and its standalone HTML preview."""

import base64
import json
from pathlib import Path
from tempfile import TemporaryDirectory

from art import panel
from vendor.build_dualscreen_package import build_package

ROOT = Path(__file__).resolve().parents[1]
TITLE = "0100E95004038000"
DIST = ROOT / "dist"


def generate():
    scenes = json.loads((ROOT / "fixtures/scenes.json").read_text(encoding="utf8"))
    tabs = [(s, [44 + i * 390, 950, 372, 100]) for i, s in enumerate(scenes)]
    manifest = {
        "format": 1,
        "name": "XC2 Party - Offline Demo",
        "title_id": TITLE,
        "min_runtime": 18,
        "canvas_w": 1240,
        "canvas_h": 1080,
        "pages": [],
        "actions": {},
    }
    descriptions = {}
    images = {}
    DIST.mkdir(exist_ok=True)
    with TemporaryDirectory() as tmp:
        assets = Path(tmp) / "dualscreen"
        assets.mkdir()
        for scene in scenes:
            key = scene["id"]
            manifest["actions"][key] = {"kind": "page", "page": key}
            members = [
                f"{driver}, {role}, level {level}, {blade}, {hp}/{maximum} HP"
                for driver, blade, role, level, hp, maximum in scene["party"]
            ]
            descriptions[key] = ". ".join(
                [
                    "Sample data",
                    scene["title"],
                    scene["location"],
                    f"Gauge {scene['gauge']}/3",
                    *members,
                ]
            )
            page = panel(scene, tabs)
            widgets = []
            for action, rect in [(None, [0, 0, 1240, 1080]), *tabs]:
                x, y, w, h = rect
                name = key + ("-" + action["id"] if action else "") + ".png"
                path = assets / name
                page.crop((x, y, x + w, y + h)).save(path)
                src = "file:" + name
                images[src] = (
                    "data:image/png;base64,"
                    + base64.b64encode(path.read_bytes()).decode()
                )
                widget = {"type": "image", "rect": rect, "src": src}
                if action:
                    widget["on_tap"] = action["id"]
                widgets.append(widget)
            manifest["pages"].append(
                {"id": key, "title": scene["title"], "widgets": widgets}
            )
        data = json.dumps(manifest, indent=2) + "\n"
        (assets / "manifest.json").write_text(data, encoding="utf8")
        archive = build_package(Path(tmp), DIST, "0.1.0", min_runtime=18)
        source = ROOT / "packages/XenobladeChronicles2/dualscreen"
        source.mkdir(parents=True, exist_ok=True)
        for asset in assets.iterdir():
            (source / asset.name).write_bytes(asset.read_bytes())
    template = (ROOT / "preview/index.html").read_text(encoding="utf8")
    payload = {"manifest": manifest, "images": images, "descriptions": descriptions}
    html = template.replace("__DATA__", json.dumps(payload).replace("<", r"\u003c"))
    (DIST / "index.html").write_text(html, encoding="utf8")
    print(archive)


if __name__ == "__main__":
    generate()
