import json
import shutil
import subprocess
import sys
import unittest
import zipfile
from pathlib import Path

from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parents[1]
DIST = ROOT / "dist"
ARCHIVE = DIST / "0100E95004038000.dsmod.zip"


def build():
    subprocess.run([sys.executable, ROOT / "tools/build.py"], check=True)


class Demo(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        build()

    def test_package(self):
        original = ARCHIVE.read_bytes()
        build()
        self.assertEqual(original, ARCHIVE.read_bytes())
        with zipfile.ZipFile(ARCHIVE) as z:
            self.assertIsNone(z.testzip())
            metadata = json.loads(z.read("package.json"))
            manifest = json.loads(z.read("dualscreen/manifest.json"))
            self.assertEqual(metadata["title_id"], "0100E95004038000")
            self.assertEqual(metadata["title_id"], manifest["title_id"])
            self.assertNotIn("module", manifest)
            pages = {p["id"] for p in manifest["pages"]}
            allowed = {"package.json", "dualscreen/manifest.json"}
            for page in manifest["pages"]:
                targets = set()
                for widget in page["widgets"]:
                    allowed.add("dualscreen/" + widget["src"].removeprefix("file:"))
                    if "on_tap" in widget:
                        action = manifest["actions"][widget["on_tap"]]
                        self.assertEqual(action["kind"], "page")
                        targets.add(action["page"])
                self.assertEqual(pages, targets)
            self.assertEqual(set(z.namelist()), allowed)

    def test_touch(self):
        with sync_playwright() as pw:
            browser = pw.chromium.launch(executable_path=shutil.which("chromium"))
            page = browser.new_page(
                viewport={"width": 1240, "height": 1080}, has_touch=True
            )
            page.set_default_timeout(4000)
            page.set_content((DIST / "index.html").read_text(encoding="utf8"))
            for state, description in [
                ("Exploring", "2650/2650"),
                ("In battle", "0/3890"),
                ("No save", "No save"),
                ("Exploring", "1890/2140"),
            ]:
                button = page.get_by_role("button", name=state)
                button.tap()
                self.assertEqual(button.get_attribute("aria-pressed"), "true")
                image = page.get_by_role("img")
                self.assertIn(description, image.get_attribute("alt"))
                self.assertEqual(
                    image.evaluate(
                        "async el=>{await el.decode();return el.naturalWidth}"
                    ),
                    1240,
                )
                self.assertEqual(image.bounding_box()["height"], 1080)
                if state == "Exploring":
                    page.screenshot(path=DIST / "party.png")
            page.set_viewport_size({"width": 390, "height": 844})
            page.get_by_role("button", name="In battle").tap()
            self.assertLessEqual(page.locator("main").bounding_box()["width"], 390)
            browser.close()
