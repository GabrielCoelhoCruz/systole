#!/bin/sh
# Renders the film: `./render.sh` makes systole.mp4. Needs blood and ffmpeg, which only packs the pictures and the sound together.
set -eu
cd "$(dirname "$0")"
if [ "${1:-}" != quick ]; then
    app=../Systole.app/Contents/MacOS/systole
    [ -x "$app" ] || ../build.sh
    mkdir -p shots
    for scene in home forgotten likes artist; do "$app" --demo $scene "$PWD/shots/$scene.png" 2>/dev/null; done
    n=0
    for ms in 46500 49500 52500 55500; do "$app" --demo home "$PWD/shots/words$n.png" $ms 2>/dev/null; n=$((n + 1)); done
fi
blood build film.main -o film
./film sound sound.wav
./film frames | ffmpeg -loglevel error -y -f rawvideo -pixel_format bgr0 -video_size 1920x1080 -framerate 60 -i - -i sound.wav \
    -c:v libx264 -preset medium -crf 17 -pix_fmt yuv420p -colorspace bt709 -color_primaries bt709 -color_trc bt709 -c:a aac -b:a 256k -movflags +faststart -shortest systole.mp4
