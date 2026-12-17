# Duel Network ad (vertical video, 47 s)

An ad for sharing on WhatsApp: 1080x1920, 30 fps, H.264 + AAC.

| Time | Scene |
|------|-------|
| 0-4 | "Partuk Corporation presents" |
| 4-10 | Real players' hands (free Mixkit clips): every weekend / every local / every duel / time to evolve |
| 10-20 | Hagurumon → Guardromon → Andromon → HiAndromon, one app feature per stage |
| 20-23 | Logo |
| 23-35 | Six app screens, a Digimon beside each |
| 35-42 | Top-cut finals: Shoutmon X4 deletes Beelstarmon, "Crown your champion." |
| 42-47 | Call to action: duel-network.web.app |

## Build
```
python prep.py          # sprites, clips, screens, fonts -> work/  (needs tool/shots/out)
python music.py         # original synth soundtrack -> work/music.wav
python render.py stills 12 37.8   # check frames -> out/still_*.png
python render.py video [name.mp4]  # -> out/duel-network-promo.mp4 (or the given name)
```
`index.html?play` previews it live in a browser (serve this folder over http).

## Rights
- Hagurumon-line sprites: Bandai Namco game art (local `digimon-up-sprites` rip): fan, non-commercial use only.
  Shoutmon X4: Digimon Story Super Xros Wars (DS) battle sprites; Beelstarmon: official model/art, pixelated by
  `prep.py`. Both downloaded from wikimon.net. (v1 of the video used figures drawn in code instead.)
  Digimon are Bandai/Toei's: fine for a fan WhatsApp share, **not** for the Play Store listing video.
- Player footage: Mixkit free licence (clips 100377, 100372, 100425).
- Music: synthesised by `music.py`, no samples.

`work/`, `dl/`, `out/` are git-ignored (third-party art and footage stay out of the repo).
