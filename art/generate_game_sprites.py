# /// script
# requires-python = ">=3.10"
# dependencies = ["pillow"]
# ///
"""Pixel-Sprites für die Minigames (Katzen, Pudding-Geschoss, Leckerli, Socke, Schmetterling,
Herzchen, Sterne, Wölkchen, Schwanzspitze). Gleiche warme Palette und Kontur wie der Hund.

    uv run art/generate_game_sprites.py

Schreibt nach pet/sprites/game/<name>_<frame>.png. Wer eigene Grafiken in Aseprite malt:
gleiche Dateinamen behalten, Größe ist frei.
"""

from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw

ART = Path(__file__).resolve().parent
OUT = ART.parent / "pet" / "sprites" / "game"

OUTLINE = (112, 62, 30, 255)
EYE = (78, 42, 36, 255)
HI = (255, 255, 250, 255)
BLUSH = (255, 146, 150, 255)


def rgba(r, g, b, a=255):
    return (r, g, b, a)


class Sprite:
    """Kleine Zeichenfläche. Konturen entstehen automatisch um alles Gemalte."""

    def __init__(self, w: int, h: int) -> None:
        self.w, self.h = w, h
        self.img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.px = self.img.load()

    def put(self, x, y, col) -> None:
        x, y = int(round(x)), int(round(y))
        if 0 <= x < self.w and 0 <= y < self.h:
            self.px[x, y] = col

    def rect(self, x, y, w, h, col) -> None:
        for yy in range(int(y), int(y + h)):
            for xx in range(int(x), int(x + w)):
                self.put(xx, yy, col)

    def ellipse(self, cx, cy, rx, ry, col) -> None:
        for yy in range(self.h):
            for xx in range(self.w):
                if ((xx + 0.5 - cx) / rx) ** 2 + ((yy + 0.5 - cy) / ry) ** 2 <= 1.0:
                    self.px[xx, yy] = col

    def outline(self, col=OUTLINE) -> "Sprite":
        src = self.img.copy()
        sp = src.load()
        for y in range(self.h):
            for x in range(self.w):
                if sp[x, y][3] != 0:
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < self.w and 0 <= ny < self.h and sp[nx, ny][3] > 0 and sp[nx, ny] != col:
                        self.px[x, y] = col
                        break
        return self

    def save(self, name: str) -> None:
        self.img.save(OUT / f"{name}.png")


# ---- Katzen (Gegner im Weltraum-Spiel) -------------------------------------------------

CATS = {
    "grey":   (rgba(168, 168, 186), rgba(132, 132, 152), rgba(224, 224, 236)),
    "black":  (rgba(84, 74, 96),    rgba(62, 54, 74),    rgba(140, 128, 156)),
    "orange": (rgba(246, 156, 72),  rgba(214, 118, 46),  rgba(255, 214, 160)),
}


def cat(colors, frame: int) -> Sprite:
    """16 x 15: runder Kopf, spitze Ohren, Pfötchen. 0 = Pfoten unten, 1 = Pfoten oben, 2 = fauchen."""
    body, shade, light = colors
    s = Sprite(16, 15)
    # spitze Ohren (Spitze außen oben), innen rosa
    for i in range(4):
        s.rect(3, 1 + i, i + 1, 1, body)
        s.rect(12 - i, 1 + i, i + 1, 1, body)
    s.put(4, 3, BLUSH); s.put(11, 3, BLUSH)
    s.ellipse(8, 7.5, 5.6, 4.6, body)                     # Kopf
    s.ellipse(8, 9.5, 3.2, 1.9, light)                    # Schnauze hell
    s.rect(3, 4, 2, 1, shade)                             # Streifen
    s.rect(11, 4, 2, 1, shade)
    s.rect(7, 3, 2, 1, shade)
    # Pfötchen
    for i, x in enumerate((3, 11)):
        py = (9 if i == 0 else 10) if frame == 1 else 12      # winkt mit einer Pfote höher
        s.ellipse(x + 1, py + 1, 1.5, 1.4, light)
    # Gesicht
    if frame == 2:
        s.put(5, 6, EYE); s.put(6, 7, EYE); s.put(10, 7, EYE); s.put(11, 6, EYE)   # böse Brauen
        s.put(5, 8, EYE); s.put(6, 8, EYE); s.put(10, 8, EYE); s.put(11, 8, EYE)
        s.rect(7, 10, 3, 2, rgba(200, 70, 80))                                     # offenes Maul
        s.put(7, 10, HI); s.put(9, 10, HI)                                         # Zähnchen
    else:
        eye = EYE if colors != CATS["black"] else rgba(170, 214, 90)
        for x in (5, 10):
            s.rect(x, 7, 2, 2, eye)
            if colors == CATS["black"]:
                s.put(x + 1, 8, rgba(40, 60, 30))
            s.put(x, 7, HI)
        s.put(8, 9, rgba(240, 120, 140))                                           # Näschen
        s.put(7, 10, EYE); s.put(9, 10, EYE)                                       # :3 Mäulchen
        s.put(4, 9, BLUSH); s.put(12, 9, BLUSH)
    s.outline()
    # Schnurrhaare über die Kontur
    for y in (9, 10):
        s.put(0, y, OUTLINE); s.put(15, y, OUTLINE)
    return s


def boss(frame: int) -> Sprite:
    """Kater Kuno, 26 x 22, mit Krönchen. 0/1 wippen, 2 fauchen."""
    body, shade, light = CATS["orange"]
    s = Sprite(26, 22)
    dy = 1 if frame == 1 else 0
    for side in (0, 1):
        x0 = 4 if side == 0 else 18
        for i in range(4):
            s.rect(x0 + (i if side == 0 else 0), 4 + i + dy, 4 - i, 1, body)
    s.ellipse(13, 12 + dy, 9.5, 7.5, body)
    s.ellipse(13, 15 + dy, 5, 3, light)
    for x in (6, 12, 18):
        s.rect(x, 6 + dy, 2, 2, shade)
    # Krone
    gold, gem = rgba(255, 210, 70), rgba(232, 72, 120)
    s.rect(9, 1 + dy, 8, 3, gold)
    for x in (9, 12, 16):
        s.put(x, 0 + dy, gold)
    s.put(13, 2 + dy, gem)
    if frame == 2:
        for x, y in ((7, 9), (8, 10), (18, 10), (19, 9)):
            s.put(x, y + dy, EYE)
        s.rect(7, 11 + dy, 3, 2, EYE); s.rect(16, 11 + dy, 3, 2, EYE)
        s.rect(11, 15 + dy, 5, 3, rgba(200, 70, 80)); s.put(11, 15 + dy, HI); s.put(15, 15 + dy, HI)
    else:
        for x in (7, 16):
            s.rect(x, 10 + dy, 3, 3, EYE)
            s.put(x, 10 + dy, HI)
        s.put(13, 14 + dy, rgba(240, 120, 140))
        s.put(12, 15 + dy, EYE); s.put(14, 15 + dy, EYE)
        s.rect(5, 14 + dy, 2, 1, BLUSH); s.rect(19, 14 + dy, 2, 1, BLUSH)
    s.outline()
    return s


def poof(frame: int) -> Sprite:
    """Wölkchen mit Sternchen, wenn eine Katze getroffen wird (4 Frames)."""
    s = Sprite(18, 18)
    cloud = rgba(250, 246, 236)
    r = [3.0, 5.5, 7.0, 6.0][frame]
    for a in range(6):
        ang = a / 6 * math.tau + frame * 0.3
        s.ellipse(9 + math.cos(ang) * r * 0.6, 9 + math.sin(ang) * r * 0.6, r * 0.55, r * 0.55, cloud)
    if frame < 3:
        s.outline(rgba(200, 180, 150))
    star = rgba(255, 214, 64)
    for a in range(4):
        ang = a / 4 * math.tau + 0.4 + frame * 0.2
        d = 3 + frame * 2.2
        x, y = 9 + math.cos(ang) * d, 9 + math.sin(ang) * d
        s.put(x, y, star); s.put(x + 1, y, star); s.put(x - 1, y, star); s.put(x, y + 1, star); s.put(x, y - 1, star)
    if frame == 3:
        s.img.putalpha(s.img.getchannel("A").point(lambda v: v * 0.6))
    return s


# ---- Geschosse ---------------------------------------------------------------------------

def pudding(frame: int) -> Sprite:
    """Puddingschüsselchen mit Karamell, wackelt (2 Frames)."""
    s = Sprite(9, 10)
    cream, caramel, dark = rgba(255, 226, 120), rgba(196, 112, 40), rgba(150, 80, 30)
    squish = 1 if frame == 1 else 0
    s.ellipse(4.5, 6.5, 4.0 + squish * 0.4, 3.5 - squish * 0.4, cream)
    s.ellipse(4.5, 3.6 + squish * 0.4, 3.0 + squish * 0.3, 1.8, caramel)
    s.put(3, 3 + squish, dark)
    s.put(2, 6, HI); s.put(2, 7, HI)
    s.put(4, 1 + squish, rgba(232, 72, 64))                 # Kirsche
    s.outline()
    return s


def hairball(frame: int) -> Sprite:
    s = Sprite(7, 7)
    fur, dark = rgba(190, 184, 200), rgba(140, 132, 152)
    s.ellipse(3.5, 3.5, 2.6, 2.6, fur)
    for i in range(3):
        ang = frame * 0.8 + i * 2.1
        s.put(3.5 + math.cos(ang) * 1.4, 3.5 + math.sin(ang) * 1.4, dark)
    s.outline(rgba(110, 100, 120))
    return s


# ---- Leckerli-Regen ----------------------------------------------------------------------

def sausage() -> Sprite:
    s = Sprite(12, 6)
    meat, hi = rgba(214, 92, 70), rgba(244, 150, 120)
    s.ellipse(6, 3, 5, 2.2, meat)
    s.rect(3, 2, 5, 1, hi)
    s.put(0, 3, rgba(240, 220, 190)); s.put(11, 3, rgba(240, 220, 190))
    s.outline()
    return s


def cookie() -> Sprite:
    s = Sprite(9, 9)
    s.ellipse(4.5, 4.5, 3.8, 3.8, rgba(222, 170, 96))
    for x, y in ((3, 3), (6, 4), (4, 6), (6, 6)):
        s.put(x, y, rgba(110, 62, 40))
    s.put(3, 2, rgba(246, 206, 140))
    s.outline()
    return s


def bone() -> Sprite:
    s = Sprite(13, 7)
    b, sh = rgba(250, 244, 226), rgba(214, 200, 170)
    s.rect(3, 2, 7, 3, b)
    for x, y in ((2, 2), (2, 4), (10, 2), (10, 4)):
        s.ellipse(x + 0.5, y + 0.5, 1.6, 1.6, b)
    s.rect(4, 4, 5, 1, sh)
    s.outline()
    return s


def sock() -> Sprite:
    """Ringelsocke (Minuspunkte!)."""
    s = Sprite(9, 12)
    a, b = rgba(120, 186, 236), rgba(255, 255, 250)
    s.rect(2, 0, 4, 8, a)
    s.ellipse(4.5, 8.5, 3.6, 2.6, a)
    for y in (1, 4, 7):
        s.rect(2, y, 4, 1, b)
    s.rect(6, 8, 2, 2, b)
    s.outline()
    return s


# ---- Schmetterling, Herzchen, Sterne, Schwanzspitze ---------------------------------------

def butterfly(frame: int) -> Sprite:
    """3 Flügelschläge: offen, halb, zu."""
    s = Sprite(13, 9)
    wing, wing2, body = rgba(255, 168, 210), rgba(170, 200, 255), rgba(110, 70, 60)
    spread = [5.0, 3.4, 1.6][frame]
    for side in (-1, 1):
        s.ellipse(6.5 + side * spread * 0.75, 3.2, spread * 0.6 + 0.6, 2.6, wing)
        s.ellipse(6.5 + side * spread * 0.55, 6.2, spread * 0.45 + 0.5, 1.8, wing2)
    s.rect(6, 2, 1, 6, body)
    s.outline(rgba(150, 90, 110))
    s.put(5, 0, body); s.put(7, 0, body)
    return s


def heart() -> Sprite:
    s = Sprite(9, 8)
    red = rgba(255, 110, 140)
    rows = ["0110110", "1111111", "1111111", "0111110", "0011100", "0001000"]
    for y, row in enumerate(rows):
        for x, c in enumerate(row):
            if c == "1":
                s.put(x + 1, y + 1, red)
    s.put(2, 2, HI)
    s.outline(rgba(170, 60, 90))
    return s


def star(frame: int) -> Sprite:
    s = Sprite(7, 7)
    gold = rgba(255, 214, 64)
    if frame == 0:
        s.rect(3, 0, 1, 7, gold); s.rect(0, 3, 7, 1, gold); s.rect(2, 2, 3, 3, gold)
        s.put(3, 3, HI)
    else:
        s.rect(3, 1, 1, 5, gold); s.rect(1, 3, 5, 1, gold); s.put(3, 3, HI)
    return s


def tail(frame: int) -> Sprite:
    """Puddings Schwanzspitze, guckt hinter einem Fenster hervor (Verstecken). Wedelt."""
    s = Sprite(10, 12)
    body, light = rgba(255, 207, 82), rgba(255, 238, 168)
    bend = [-1.5, 0.0, 1.5][frame]
    for i in range(9):
        t = i / 8
        x = 5 + math.sin(t * 2.2) * bend * 1.6 - (t - 0.5) * 1.5
        s.ellipse(x, 11 - i * 1.15, 1.8 - t * 0.5, 1.2, body)
    s.put(5 + bend, 2, light)
    s.outline()
    return s


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    made = []
    for name, cols in CATS.items():
        for f in range(3):
            cat(cols, f).save(f"cat_{name}_{f}"); made.append(f"cat_{name}_{f}")
    for f in range(3):
        boss(f).save(f"boss_{f}"); made.append(f"boss_{f}")
    for f in range(4):
        poof(f).save(f"poof_{f}"); made.append(f"poof_{f}")
    for f in range(2):
        pudding(f).save(f"pudding_{f}"); made.append(f"pudding_{f}")
    for f in range(3):
        hairball(f).save(f"hairball_{f}"); made.append(f"hairball_{f}")
    for name, fn in (("sausage", sausage), ("cookie", cookie), ("bone", bone), ("sock", sock), ("heart", heart)):
        fn().save(name); made.append(name)
    for f in range(3):
        butterfly(f).save(f"butterfly_{f}"); made.append(f"butterfly_{f}")
        tail(f).save(f"tail_{f}"); made.append(f"tail_{f}")
    for f in range(2):
        star(f).save(f"star_{f}"); made.append(f"star_{f}")

    # Vorschau 8x
    z = 8
    imgs = [Image.open(OUT / f"{n}.png") for n in made]
    cols = 10
    cell = 28 * z
    rows = math.ceil(len(imgs) / cols)
    sheet = Image.new("RGBA", (cols * cell, rows * (cell + 20)), (214, 228, 245, 255))
    d = ImageDraw.Draw(sheet)
    for i, (n, im) in enumerate(zip(made, imgs)):
        x, y = (i % cols) * cell, (i // cols) * (cell + 20)
        big = im.resize((im.width * z, im.height * z), Image.NEAREST)
        sheet.alpha_composite(big, (x + (cell - big.width) // 2, y + 20 + (cell - big.height) // 2))
        d.text((x + 6, y + 4), n, fill=(60, 40, 20, 255))
    sheet.save(ART / "preview_game.png")
    print(f"{len(made)} Spiel-Sprites in {OUT.relative_to(ART.parent)}, Vorschau: art/preview_game.png")


if __name__ == "__main__":
    main()
