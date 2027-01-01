"""Draws the characters' expressions into one picture, 4 x 6 faces: all of them, then the
same with the mouth the other way, for talking.
Run: python make_faces.py <browser, Edge or Chrome> <picture to write> <bolt or pip>
The order is that of CharacterModel.Face."""
import os
import subprocess
import sys
import tempfile

import chibi_drawing as draw

CELL = 384
# What a face covers, in the units of the drawings: x from -96, y from -324, this wide and high.
LEFT, TOP, SPAN = -96, -324, 192
# Eyes, brows and mouth.
EXPRESSIONS = [
    ("open", "flat", "smile"),  # NEUTRAL
    ("closed", "flat", "smile"),  # BLINK
    ("open", "up", "open"),  # TALK
    ("happy", "up", "open"),  # JOY
    ("focus", "angry", "smirk"),  # FOCUS
    ("focus", "angry", "frown"),  # ANGRY
    ("sad", "sad", "frown"),  # SAD
    ("wide", "sad", "wavy"),  # PANIC
    ("hurt", "sad", "o"),  # HURT
    ("dizzy", "sad", "wavy"),  # DIZZY
    ("wide", "up", "o"),  # SURPRISED
    ("wink", "up", "cat"),  # WINK
]
# What a mouth changes to while talking.
TALKING = {"smile": "open", "open": "smile", "smirk": "open", "frown": "o", "wavy": "o", "o": "small", "cat": "open"}
LOOKS = {
    "bolt": dict(c=("#155f8f", "#6ff0ff"), brow="#a8481a"),
    "pip": dict(c=("#a8385f", "#ffa3c4"), girl=True, brow="#1f8f92"),
}


def main() -> None:
    browser, target, who = sys.argv[1:4]
    size = CELL / SPAN
    body = f'<rect width="{CELL * 4}" height="{CELL * 6}" fill="{draw.SKIN[0]}"/>'
    for i, parts in enumerate(EXPRESSIONS + [(eyes, brows, TALKING[mouth]) for eyes, brows, mouth in EXPRESSIONS]):
        x, y = (i % 4) * CELL, (i // 4) * CELL
        body += f'<g transform="translate({x - LEFT * size} {y - TOP * size}) scale({size})">{draw.face(parts, **LOOKS[who])}</g>'
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as folder:
        page = os.path.join(folder, "faces.html")
        with open(page, "w", encoding="utf8") as file:
            file.write(f'<body style="margin:0"><svg width="{CELL * 4}" height="{CELL * 6}" style="display:block">{body}</svg>')
        subprocess.run([browser, "--headless", "--disable-gpu", "--hide-scrollbars", f"--user-data-dir={folder}/profile",
                        f"--window-size={CELL * 4},{CELL * 6}", f"--screenshot={os.path.abspath(target)}", "file:///" + page.replace(os.sep, "/")],
                       check=True, stderr=subprocess.DEVNULL)


main()
