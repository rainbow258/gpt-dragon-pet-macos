#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
bash build.sh
"build/小龙娘.app/Contents/MacOS/WhiteDragon" --movie
cd Preview/实测
trap 'rm -f frames.rgba' EXIT
ff="${FFMPEG:-ffmpeg}"
"$ff" -loglevel error -y -f rawvideo -pixel_format rgba -video_size 288x312 -framerate 60 -i frames.rgba -vcodec libx264 -pix_fmt yuv420p -crf 14 -movflags +faststart ../小龙娘演示.mp4
"$ff" -loglevel error -y -i ../小龙娘演示.mp4 -filter_complex 'fps=25,scale=240:260:flags=lanczos,split[s0][s1];[s0]palettegen=stats_mode=diff[p];[s1][p]paletteuse=dither=bayer:bayer_scale=4' -loop 0 ../小龙娘演示.gif
