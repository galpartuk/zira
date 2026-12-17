"""Gathers the promo's assets into promo/work (git-ignored).

Sprites: from the local digimon-up-sprites rip (Bandai Namco art, fan use only).
Footage: free Mixkit clips (Mixkit licence), downloaded into promo/dl.
Screens: tool/shots/out (run `flutter test tool/shots --update-goldens` first).
"""

import shutil
import subprocess
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent
WORK = ROOT / "work"
DL = ROOT / "dl"
SPRITES = Path(r"C:\Users\Owner\digimon-up-sprites-review\digimon-up-sprites\sprites")
SHOTS = ROOT.parent / "tool" / "shots" / "out"

# (clip id, url, start s, length s, crop x centre 0..1)
CLIPS = [
    ("100377", "https://assets.mixkit.co/active_storage/video_items/100377/1723576821/100377-video-720.mp4", 1.0, 2.2, 0.55),
    ("100372", "https://assets.mixkit.co/active_storage/video_items/100372/1723575920/100372-video-720.mp4", 4.0, 2.2, 0.45),
    ("100425", "https://assets.mixkit.co/active_storage/video_items/100425/1724278458/100425-video-720.mp4", 0.5, 2.2, 0.55),
]

FRAMES = {
    "hagurumon": [6, 3, 2, 13, 14, 15, 16],
    "guardromon": [1, 2, 3, 12, 13, 14],
    "andromon": [2, 3, 4, 5, 6, 7],
    "hiandromon": [1, 2, 3, 4],
}

SCREENS = ["08_home", "11_player_lobby", "02_host_draft", "19_player_called", "06_player_report",
           "01_host_rounds", "18_standings", "12_memory", "21_player_final"]


# Shoutmon X4 (Super Xros Wars DS sprites) and Beelstarmon (official model/art), from wikimon.net.
# Beelstarmon has no game sprite, so its art is pixelated to match the others.
WIKIMON = {
    "x4_stand": ("/images/9/9f/Shoutmonx4_sxw_battle.png", None),
    "x4_attack": ("/images/4/42/Shoutmonx4_sxw_battle_attack.png", None),
    "x4_hit": ("/images/6/6e/Shoutmonx4_sxw_battle_hit.png", None),
    "beel_stand": ("/images/9/9d/Beel_Starmon_Model_TS.png", 185),
    "beel_shoot": ("/images/d/df/Beelstarmon_new_century.png", 190),
}


def wikimon_sprites():
    from PIL import Image

    for key, (path, height) in WIKIMON.items():
        src = DL / Path(path).name
        if not src.exists():
            req = urllib.request.Request("https://wikimon.net" + path, headers={"User-Agent": "Mozilla/5.0"})
            src.write_bytes(urllib.request.urlopen(req).read())
        img = Image.open(src).convert("RGBA")
        img = img.crop(img.getbbox())
        if height:
            img = img.resize((round(img.width * height / img.height), height), Image.LANCZOS)
            a = img.getchannel("A").point(lambda v: 255 if v > 120 else 0)
            img.putalpha(a)
        img.save(WORK / "sprites" / f"{key}.png")


def main():
    (WORK / "sprites").mkdir(parents=True, exist_ok=True)
    (WORK / "screens").mkdir(exist_ok=True)
    DL.mkdir(exist_ok=True)
    for name, nums in FRAMES.items():
        for n in nums:
            shutil.copy(SPRITES / name / f"{name}_{n}.png", WORK / "sprites" / f"{name}_{n}.png")
    wikimon_sprites()
    (WORK / "fonts").mkdir(exist_ok=True)
    for f in ["Rubik.ttf", "BarlowCondensed-Bold.ttf"]:
        shutil.copy(ROOT.parent / "assets" / "fonts" / f, WORK / "fonts" / f)
    for s in SCREENS:
        shutil.copy(SHOTS / f"en_{s}.png", WORK / "screens" / f"{s}.png")
    for cid, url, start, length, cx in CLIPS:
        src = DL / f"{cid}.mp4"
        if not src.exists():
            req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
            src.write_bytes(urllib.request.urlopen(req).read())
        out = WORK / "clips" / cid
        if out.exists():
            shutil.rmtree(out)
        out.mkdir(parents=True)
        # 1280x720 -> 405x720 vertical slice around cx -> 540x960, 30 fps
        crop = f"crop=405:720:min(max(0\\,{cx}*iw-202)\\,iw-405):0,scale=540:960,fps=30"
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-ss", str(start), "-t", str(length), "-i", str(src),
                        "-vf", crop, "-q:v", "3", str(out / "%03d.jpg")], check=True)
        print(cid, len(list(out.glob("*.jpg"))), "frames")


if __name__ == "__main__":
    main()
