#!/bin/bash
# /ComfyUI/output/audio/의 flac을 /ComfyUI/output/songs.zip 하나로 묶는다. 30초마다 보고, 새 곡이 생겼을 때만 다시 묶는다.
# start.sh가 Pod 시작 때 백그라운드로 켠다. 이미 켜진 Pod에서는:
#   wget -q -O /ComfyUI/zip_songs.sh https://raw.githubusercontent.com/qwe179/inky-comfyui/main/zip_songs.sh && (nohup bash /ComfyUI/zip_songs.sh > /tmp/zip_songs.log 2>&1 &)
A=/ComfyUI/output/audio
Z=/ComfyUI/output/songs.zip
mkdir -p $A
while true; do
  if [ -n "$(find $A -maxdepth 1 -name '*.flac' -newer $Z 2>/dev/null)" ] || { [ ! -f $Z ] && ls $A/*.flac >/dev/null 2>&1; }; then
    python3 - "$A" "$Z" <<'P'
import glob, os, sys, zipfile
a, z = sys.argv[1], sys.argv[2]
files = sorted(glob.glob(os.path.join(a, "*.flac")))
with zipfile.ZipFile(z + ".tmp", "w") as f:
    for p in files:
        f.write(p, os.path.basename(p))
os.replace(z + ".tmp", z)
print(f"songs.zip: {len(files)}곡", flush=True)
P
  fi
  sleep 30
done
