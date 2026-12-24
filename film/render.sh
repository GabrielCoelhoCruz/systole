#!/bin/sh
# Renders the film: `./render.sh` makes systole.mp4 and the banner and link picture in ../docs. Needs blood and ffmpeg, which only packs the pictures and the sound together.
# `./render.sh quick` keeps the covers and the pictures of the app that are already here. JOBS sets how many pieces are drawn at once.
set -eu
cd "$(dirname "$0")"
raw="-loglevel error -y -f rawvideo -pixel_format bgr0 -video_size 1920x1080 -framerate 60 -i -"
if [ "${1:-}" = piece ]; then
    ./film frames $(($2 * 60)) $(($2 * 60 + 60)) | ffmpeg $raw -vf scale=out_color_matrix=bt709:out_range=tv \
        -c:v libx264 -threads 2 -preset fast -crf 15 -pix_fmt yuv420p -colorspace bt709 -color_primaries bt709 -color_trc bt709 "parts/$(printf %02d "$2").mp4"
    exit
fi
if [ "${1:-}" = cover ]; then
    ./film cover "$2" | ffmpeg -loglevel error -y -f rawvideo -pixel_format bgr0 -video_size 1024x1024 -i - -vf scale=512:512:flags=area -q:v 3 "covers/$2.jpg"
    exit
fi
blood build film.main -o film
if [ "${1:-}" != quick ]; then
    [ -x ../Systole.app/Contents/MacOS/systole ] || ../build.sh
    mkdir -p shots covers
    seq 0 13 | xargs -P "${JOBS:-6}" -n 1 ./render.sh cover
    # From the root, where the demo finds the covers.
    (cd .. && for scene in home artist tiny; do Systole.app/Contents/MacOS/systole --demo $scene "$PWD/film/shots/$scene.png" 2>/dev/null; done)
fi
./film sound sound.wav
./film banner | ffmpeg $raw -filter_complex "split[a][b];[a]crop=1920:760:0:160[wide];[b]crop=1920:960:0:90,scale=1280:640:flags=area[card]" \
    -map "[wide]" -frames:v 1 ../docs/banner.png -map "[card]" -frames:v 1 ../docs/card.png
rm -rf parts && mkdir parts
# 2940 pictures, 60 at a time.
seq 0 48 | xargs -P "${JOBS:-6}" -n 1 ./render.sh piece
for n in $(seq -w 0 48); do echo "file 'parts/$n.mp4'"; done > parts.txt
ffmpeg -loglevel error -y -f concat -safe 0 -i parts.txt -i sound.wav -c:v copy -c:a aac -b:a 256k -movflags +faststart -shortest systole.mp4
rm -rf parts parts.txt
