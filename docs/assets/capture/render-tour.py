#!/usr/bin/env python3
"""Build a silent 24-second slideshow from four unmodified English screenshots."""
from pathlib import Path
import subprocess

root = Path(__file__).resolve().parents[3]
screens = root / 'docs/assets/screenshots/en'
output = root / 'docs/assets/demo'
names = ['01-workspace', '02-transcript', '03-summary', '04-action-items']
command = ['ffmpeg', '-hide_banner', '-loglevel', 'error', '-y']
for name in names:
    command += ['-loop', '1', '-t', '6', '-i', str(screens / (name + '.png'))]
filters = [
    f'[{index}:v]scale=1600:-2:flags=lanczos,setsar=1,format=yuv420p[v{index}]'
    for index in range(4)
]
filters += ['[v0][v1][v2][v3]concat=n=4:v=1:a=0,fps=12[out]']
command += [
    '-filter_complex', ';'.join(filters), '-map', '[out]', '-an',
    '-c:v', 'libx264', '-preset', 'medium', '-crf', '22',
    '-movflags', '+faststart', str(output / 'memozia-workflow.mp4')
]
subprocess.run(command, check=True)
subprocess.run([
    'ffmpeg', '-hide_banner', '-loglevel', 'error', '-y',
    '-i', str(output / 'memozia-workflow.mp4'),
    '-filter_complex',
    'fps=1/6,scale=960:-2:flags=lanczos,split[a][b];'
    '[a]palettegen=max_colors=128[p];'
    '[b][p]paletteuse=dither=bayer:bayer_scale=3',
    '-loop', '0', str(output / 'memozia-workflow.gif')
], check=True)
print('Wrote the 24-second MP4 and GIF slideshow.')
