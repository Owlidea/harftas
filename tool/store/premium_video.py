#!/usr/bin/env python3
"""App Preview (886x1920, 30 fps, <= 30 s) for one caption language.

The raw footage (docs/magaza-video/<word lang>/app_preview_<word lang>.mp4,
drawn by the app's own code in screens_test.dart "preview video") plays
through the glass cut out of the premium ground; a caption per scene fades
over it; the name in game tiles opens and closes it; the game's own music
loop runs under it.

  python3 tool/store/premium_video.py <lang>   (after the layers:
  STORE_PREMIUM=1 PREMIUM_VIDEO=1 PREMIUM_LANGS=<lang> flutter test test_screens/store_premium_test.dart)

Writes docs/magaza-video-premium/<lang>/app_preview_<lang>.mp4.
"""
import json
import pathlib
import subprocess
import sys

lang = sys.argv[1]
layers = pathlib.Path('build/premium_video') / lang
layout = json.loads((layers / 'layout.json').read_text())
wl = layout['word_lang']
raw = pathlib.Path(f'docs/magaza-video/{wl}/app_preview_{wl}.mp4')
music = pathlib.Path('assets/audio/music_loop.ogg')
out = pathlib.Path(f'docs/magaza-video-premium/{lang}/app_preview_{lang}.mp4')
out.parent.mkdir(parents=True, exist_ok=True)

INTRO = 1.6  # opening card
RAW = 25.4  # footage used: the game, the Daily Puzzle, the Word Book
OUTRO = 2.6  # closing card
TOTAL = INTRO + RAW + OUTRO  # 29.6 s
FADE = 0.3
# Caption scenes on the final timeline: (layer, start, end).
SCENES = [
    ('cap_0.png', INTRO, INTRO + 9.9),  # placing blocks, popping words
    ('cap_1.png', INTRO + 9.9, INTRO + 19.9),  # streak, multiplier
    ('cap_2.png', INTRO + 19.9, INTRO + 22.9),  # Daily Puzzle
    ('cap_3.png', INTRO + 22.9, INTRO + RAW),  # Word Book
]

x, y, w, h = layout['screen']
# One pixel larger on every side, under the cut-out's antialiased edge.
sx, sy = round(x) - 1, round(y) - 1
sw, sh = round(w) + 2, round(h) + 2
sw -= sw % 2
sh -= sh % 2

inputs = ['-i', str(raw)]
for name in ['ground.png', *[s[0] for s in SCENES], 'intro.png', 'outro.png']:
    inputs += ['-loop', '1', '-framerate', '30', '-t', f'{TOTAL}', '-i', str(layers / name)]
inputs += ['-stream_loop', '-1', '-i', str(music)]
music_idx = 1 + 1 + len(SCENES) + 2

f = [
    f'color=c=0x062420:s=886x1920:r=30:d={TOTAL}[bg]',
    f'[0:v]trim=0:{RAW},setpts=PTS-STARTPTS+{INTRO}/TB,fps=30,scale={sw}:{sh}:flags=lanczos[vid]',
    f'[bg][vid]overlay={sx}:{sy}:eof_action=repeat[v0]',
    '[v0][1:v]overlay=0:0[v1]',
]
cur = 'v1'
for i, (_, a, b) in enumerate(SCENES):
    idx = 2 + i
    f.append(
        f'[{idx}:v]format=rgba,fade=t=in:st={a:.2f}:d={FADE}:alpha=1,'
        f'fade=t=out:st={b - FADE:.2f}:d={FADE}:alpha=1[c{i}]'
    )
    f.append(f'[{cur}][c{i}]overlay=0:0[w{i}]')
    cur = f'w{i}'
intro_idx = 2 + len(SCENES)
outro_idx = intro_idx + 1
f.append(f'[{intro_idx}:v]format=rgba,fade=t=out:st={INTRO - 0.35:.2f}:d=0.35:alpha=1[in]')
f.append(f'[{outro_idx}:v]format=rgba,fade=t=in:st={INTRO + RAW:.2f}:d=0.4:alpha=1[out]')
f.append(f'[{cur}][in]overlay=0:0[w_in]')
f.append('[w_in][out]overlay=0:0,format=yuv420p[v]')
f.append(
    f'[{music_idx}:a]atrim=0:{TOTAL},asetpts=PTS-STARTPTS,afade=t=in:st=0:d=0.6,'
    f'afade=t=out:st={TOTAL - 1.4:.2f}:d=1.4,volume=0.9,aresample=48000,aformat=channel_layouts=stereo[a]'
)

cmd = [
    'ffmpeg', '-y', '-loglevel', 'error', *inputs,
    '-filter_complex', ';'.join(f),
    '-map', '[v]', '-map', '[a]', '-t', f'{TOTAL}', '-r', '30',
    '-c:v', 'libx264', '-profile:v', 'high', '-level', '4.0', '-pix_fmt', 'yuv420p',
    '-crf', '17', '-preset', 'slow',
    '-c:a', 'aac', '-b:a', '256k', '-ar', '48000', '-ac', '2',
    '-movflags', '+faststart', str(out),
]
subprocess.run(cmd, check=True)
print(out)
