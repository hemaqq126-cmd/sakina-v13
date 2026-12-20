#!/usr/bin/env python3
"""Master a chosen adhan recording into the app's asset.

    python3 ci/master_adhan.py path/to/adhan.mp3

What it does, and why:
- decodes anything ffmpeg can read,
- trims leading silence so the adhan starts immediately,
- normalises to -9.5 LUFS integrated with a true peak of -2.2 dBFS. That peak
  leaves the 2 dB loudness enhancer in AdhanPlaybackService room to work without
  the output ever crossing 0 dBFS,
- writes ci/assets/adhan.ogg (mono 44.1 kHz Vorbis, small enough for the APK).

The measured numbers are printed, not assumed: read them before committing.
"""

import json
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "ci", "assets", "adhan.ogg")
TARGET_I = -9.5
TARGET_TP = -2.2


def measure(path):
    out = subprocess.run(
        ["ffmpeg", "-hide_banner", "-i", path, "-af", "ebur128=peak=true", "-f", "null", "-"],
        capture_output=True, text=True).stderr
    i = re.findall(r"I:\s+(-?[\d.]+) LUFS", out)
    p = re.findall(r"Peak:\s+(-?[\d.]+) dBFS", out)
    if not i or not p:
        raise SystemExit("could not measure " + path)
    return float(i[-1]), float(p[-1])


def main():
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    src = sys.argv[1]
    if not os.path.isfile(src):
        raise SystemExit("no such file: " + src)

    trimmed = "/tmp/adhan_trimmed.wav"
    subprocess.run([
        "ffmpeg", "-hide_banner", "-y", "-i", src,
        "-af", "silenceremove=start_periods=1:start_threshold=-45dB:start_duration=0.05",
        "-ar", "44100", "-ac", "1", trimmed,
    ], check=True, capture_output=True)

    i, tp = measure(trimmed)
    gain = TARGET_I - i
    if tp + gain > TARGET_TP:
        gain = TARGET_TP - tp
    print("source: I=%.1f LUFS  TP=%.1f dBFS  gain=%+.1f dB" % (i, tp, gain))

    subprocess.run([
        "ffmpeg", "-hide_banner", "-y", "-i", trimmed,
        "-af", "volume=%.2fdB" % gain,
        "-c:a", "libvorbis", "-q:a", "4", "-ar", "44100", "-ac", "1", OUT,
    ], check=True, capture_output=True)

    i2, tp2 = measure(OUT)
    print("written: %s  I=%.1f LUFS  TP=%.1f dBFS  %.0f KB"
          % (OUT, i2, tp2, os.path.getsize(OUT) / 1024))
    if tp2 > -1.0:
        print("WARNING: peak is hot, the playback boost could clip")
    if abs(i2 - TARGET_I) > 1.0:
        print("WARNING: loudness landed %.1f LU from target" % (i2 - TARGET_I))


if __name__ == "__main__":
    main()
