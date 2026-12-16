# XC2 Party · Offline demo

A second-screen prototype for Xenoblade Chronicles 2 on Peanuts Native and Eden Duo. Targeting the AYN Thor at 1240 × 1080, title `0100E95004038000`, update 2.1.0.

<img src="packages/XenobladeChronicles2/dualscreen/field.png" width="520" alt="Offline party dashboard with three drivers and a party gauge">

Tap **Exploring**, **In battle** or **No save** to switch between simulated snapshots. All names and values are fixture data. This version has no live game connection, memory access or game inputs. Device compatibility is unverified.

## Try it

Download the **xc2-offline-demo** artifact from a successful [Actions run](https://github.com/Talavig/xc2-companion/actions), extract it and open `index.html` in a browser. The HTML is self-contained. For the experimental emulator demo, use **Install from file** in the game's companion settings with `0100E95004038000.dsmod.zip` intact.

## Develop

Use Python 3.12 and DejaVu Sans regular and bold (Debian package `fonts-dejavu-core`). On Windows activate with `.venv\\Scripts\\Activate.ps1` and use `py -3.12` for the first command.

```sh
python3 -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements.txt
python tools/build.py
python -m playwright install chromium
python -m unittest discover -s tests -v
```

Open `dist/index.html`. Edit `fixtures/scenes.json` and rebuild to change party data. Rows contain driver, Blade, role, level, HP and maximum HP. The party gauge spans 0–3. Keep three scenes with up to three drivers each. The generator renders the layout in `tools/art.py` to PNGs and builds the manifest and HTML from the same pages. Generated files in `packages/` are overwritten. Packaging stages only generated assets. Tests compare consecutive archives and exercise taps in Chromium.

## Live integration

See [Windows desktop setup](docs/windows.md) for the experimental Eden Duo CLI build.

Follow the [local validation checklist](docs/live.md). Never commit game content, keys, saves, firmware, dumps or extracted art. Only synthetic fixtures belong in this project.

## Credits and license

GPL v3. The vendored [Eden Duo package builder](https://github.com/igawa6/eden-duo-companions/blob/fc232c8877ffb0080976c237e85549d99fc25bdf/tools/build_dualscreen_package.py) is from igawa6/eden-duo-companions at the linked commit. See LICENSE. Original geometric artwork. Unofficial fan project.
