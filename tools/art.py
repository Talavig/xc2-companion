"""Original second-screen panels, rendered at double resolution for smooth edges."""

import math
import random
from functools import lru_cache

from PIL import Image, ImageDraw, ImageFont

INK = "#0b1826"
WHITE = "#f4fbff"
MUTED = "#adcad9"
GOLD = "#ffda88"
MINT = "#60ead2"
ROLES = {"Attacker": "#ff907a", "Healer": MINT, "Tank": "#89bcff"}


@lru_cache
def font(size, bold):
    return ImageFont.truetype(
        "DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf", 2 * size
    )


def panel(scene, tabs):
    im = Image.new("RGB", (2480, 2160), INK)
    d = ImageDraw.Draw(im)

    def box(x, y, w, h, color, r=0):
        d.rounded_rectangle(
            (2 * x, 2 * y, 2 * (x + w) - 1, 2 * (y + h) - 1), radius=2 * r, fill=color
        )

    def label(x, y, value, size, color=WHITE, anchor="lm", bold=True):
        d.text(
            (2 * x, 2 * y), str(value), font=font(size, bold), fill=color, anchor=anchor
        )

    def poly(points, color):
        d.polygon([(2 * x, 2 * y) for x, y in points], fill=color)

    # Sunset over the cloud sea
    rng = random.Random(27)
    for y in range(250):
        t = y / 249
        box(
            0,
            y,
            1240,
            1,
            tuple(
                round(a + (b - a) * t) for a, b in zip((26, 66, 103), (255, 185, 137))
            ),
        )
    for _ in range(95):
        x, y = rng.randrange(1240), rng.randrange(140)
        box(x, y, 2, 2, WHITE)
    box(916, 47, 144, 144, "#ffe3a7", 72)
    for y in (120, 142, 160):
        box(rng.randrange(800, 970), y, rng.randrange(140, 270), 4, "#ffcf9f", 2)
    for x, y, s in [(735, 150, 0.53), (1140, 125, 0.68), (870, 180, 0.28)]:

        def island(points, c, x=x, y=y, s=s):
            poly([(x + a * s, y + b * s) for a, b in points], c)

        island(
            [
                (-130, 0),
                (-72, 41),
                (-59, 91),
                (-35, 53),
                (0, 148),
                (42, 64),
                (58, 78),
                (73, 37),
                (138, 0),
            ],
            "#304667",
        )
        island(
            [(-130, 0), (-60, -17), (13, -23), (75, -10), (138, 0), (15, 13)], "#4c7885"
        )
        for dx, h in [(-45, 80), (-14, 140), (14, 69), (56, 51)]:
            island(
                [
                    (dx - 13, -9),
                    (dx - 9, -h + 26),
                    (dx, -h),
                    (dx + 9, -h + 26),
                    (dx + 13, -9),
                ],
                "#273c5b",
            )
    for y, c in [(211, "#566583"), (230, "#354b69"), (250, INK)]:
        for x in range(0, 1350, 57):
            r = rng.randrange(29, 66)
            box(x - r, y - r, 2 * r, 2 * r, c, r)
        box(0, y, 1240, 80, c)
    for x in range(660):
        alpha = int(218 * (1 - (x / 660) ** 3))
        ImageDraw.Draw(im, "RGBA").line(
            (2 * x, 0, 2 * x, 520), fill=(11, 24, 38, alpha), width=2
        )
    label(52, 54, "XC2    /    PARTY", 25, MINT)
    label(48, 125, scene["location"], 51)
    label(52, 187, "OFFLINE DEMO    •    SAMPLE DATA", 22, GOLD)
    label(52, 291, "PARTY GAUGE", 24, MUTED)
    for i in range(3):
        x = 310 + 298 * i
        box(x, 281, 280, 18, "#274052", 9)
        fill = round(280 * min(1, max(0, scene["gauge"] - i)))
        if fill:
            box(x, 281, fill, 18, GOLD, 9)
    if not scene["party"]:
        label(620, 592, "No save loaded", 50, anchor="mm")
        label(
            620,
            660,
            "Select Exploring or In battle to try sample data.",
            30,
            MUTED,
            "mm",
            False,
        )
    for i, (driver, blade, role, level, hp, total) in enumerate(scene["party"]):
        y = 350 + i * 194
        accent = ROLES[role]
        box(44, y, 1152, 174, "#162d40", 21)
        cx, cy = 143, y + 87
        for r, c in [(70, accent), (67, INK), (58, "#21394e")]:
            poly(
                [
                    (
                        cx + r * math.sin(j * math.pi / 3),
                        cy + r * math.cos(j * math.pi / 3),
                    )
                    for j in range(6)
                ],
                c,
            )

        def symbol(points, c=accent, cx=cx, cy=cy):
            poly([(cx + x, cy + y) for x, y in points], c)

        if role == "Attacker":
            symbol([(-32, 15), (8, -39), (2, -8), (32, -15), (-8, 39), (-2, 8)])
        elif role == "Healer":
            box(cx - 10, cy - 34, 20, 68, accent, 4)
            box(cx - 34, cy - 10, 68, 20, accent, 4)
        else:
            symbol([(-30, -24), (0, -34), (30, -24), (26, 12), (0, 36), (-26, 12)])
            symbol([(0, -24), (21, -17), (17, 9), (0, 24)], INK)
        label(247, y + 54, driver, 43)
        label(413, y + 58, f"Lv. {level}", 26, GOLD)
        label(248, y + 117, role.upper(), 22, accent)
        label(617, y + 55, "BLADE", 20, MUTED)
        label(718, y + 53, blade, 29)
        health = MINT if hp / total > 0.25 else "#ff867d"
        label(1148, y + 55, "KO" if not hp else "HP", 23, health, "rm")
        box(617, y + 87, 531, 14, "#355166", 7)
        if hp:
            box(617, y + 87, round(531 * hp / total), 14, health, 7)
        label(1148, y + 134, f"{hp:,}  /  {total:,}", 28, WHITE, "rm")
    for item, rect in tabs:
        x, y, w, h = rect
        active = scene == item
        box(x, y, w, h, MINT if active else "#1c354a", 16)
        label(x + w / 2, y + h / 2, item["title"], 32, INK if active else WHITE, "mm")
    return im.resize((1240, 1080), Image.Resampling.LANCZOS)
