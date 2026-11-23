"""Google Play store graphics from the golden screenshots.

    flutter test tool/shots --update-goldens
    python tool/make_store.py

Writes store/phone_0N.png (1080x1920, no alpha) and store/feature-1024x500.png.
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
SHOTS = ROOT / "tool" / "shots" / "out"
OUT = ROOT / "store"
RUBIK = str(ROOT / "assets" / "fonts" / "Rubik.ttf")

BG_TOP, BG_BOTTOM = (27, 49, 76), (13, 17, 23)
W, H = 1080, 1920

PHONE = [
    ("en_08_home", "Run your tournament\nfrom your phone"),
    ("en_01_host_rounds", "Pairings, timer and\nresults in one place"),
    ("en_07_player_pairings", "Players join with a code\nand see their table"),
    ("en_06_player_report", "Report results,\nopponent confirms"),
    ("en_10_stats", "Track your decks\nand win rate"),
    ("en_12_memory", "Dice, coin and\na memory gauge"),
]


def font(size, weight=700):
    f = ImageFont.truetype(RUBIK, size)
    try:
        f.set_variation_by_axes([weight])
    except Exception:
        pass
    return f


def gradient(w, h):
    im = Image.new("RGB", (w, h))
    d = ImageDraw.Draw(im)
    for y in range(h):
        t = y / (h - 1)
        d.line([(0, y), (w, y)], fill=tuple(round(a + (b - a) * t) for a, b in zip(BG_TOP, BG_BOTTOM)))
    return im


def phone(name, caption, n):
    im = gradient(W, H)
    d = ImageDraw.Draw(im)
    f = font(68)
    d.multiline_text((W / 2, 190), caption, font=f, fill=(240, 243, 248), anchor="mm", align="center", spacing=18)

    shot = Image.open(SHOTS / f"{name}.png").convert("RGB")
    sw = 800
    sh = round(shot.height * sw / shot.width)
    shot = shot.resize((sw, sh), Image.LANCZOS)
    x, y, r = (W - sw) // 2, 380, 44
    # The screenshot runs off the bottom edge, like a phone peeking in.
    mask = Image.new("L", (sw, sh), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, sw, sh + r), r, fill=255)
    d.rounded_rectangle((x - 8, y - 8, x + sw + 8, y + sh + r), r + 8, fill=(46, 56, 72))
    im.paste(shot, (x, y), mask)
    im.save(OUT / f"phone_{n:02d}.png")


def feature():
    w, h = 1024, 500
    im = gradient(w, h)
    d = ImageDraw.Draw(im)
    icon = Image.open(OUT / "icon-512.png").convert("RGBA").resize((260, 260), Image.LANCZOS)
    mask = Image.new("L", icon.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, 260, 260), 56, fill=255)
    im.paste(icon.convert("RGB"), (90, 120), mask)
    d.text((400, 205), "Duel Network", font=font(84), fill=(240, 243, 248), anchor="lm")
    d.text((403, 295), "Card-game tournaments, live on every phone", font=font(27, 500), fill=(160, 172, 190), anchor="lm")
    im.save(OUT / "feature-1024x500.png")


if __name__ == "__main__":
    for i, (name, cap) in enumerate(PHONE, 1):
        phone(name, cap, i)
    feature()
    print("ok")
