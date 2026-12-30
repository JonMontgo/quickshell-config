#!/usr/bin/env python3
"""Live voice spectrum for the dictation pill.

Reads the default microphone and prints one JSON array of bar levels (0-1),
low to high pitch, per frame. Quickshell only runs this while Handy records.

Usage: bar-dictation.py [BAR_COUNT]
"""

import json
import signal
import subprocess
import sys

import numpy as np

RATE = 16000
WINDOW = 1024
HOP = 400  # 40 frames per second
LOW_HZ = 100
HIGH_HZ = 6000

NOISE_MARGIN_DB = 8  # how far above the background noise a bar starts moving
MIN_RANGE_DB = 24  # stops quiet rooms from being amplified to full height
CEILING_FALL_DB = 0.1  # per frame, so the scale adapts to quieter speech
FLOOR_RISE_DB = 0.05  # per frame, so the noise floor follows the room
DECAY = 0.78


def band_slices(count):
    edges = np.geomspace(LOW_HZ, HIGH_HZ, count + 1) * WINDOW / RATE
    return [
        slice(int(lo), max(int(lo) + 1, int(np.ceil(hi))))
        for lo, hi in zip(edges, edges[1:])
    ]


def main():
    count = int(sys.argv[1]) if len(sys.argv) > 1 else 24
    bands = band_slices(count)
    taper = np.hanning(WINDOW)
    samples = np.zeros(WINDOW)
    levels = np.zeros(count)
    floor = None
    ceiling = -np.inf

    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    recorder = subprocess.Popen(
        [
            "parec",
            "--client-name=quickshell-dictation",
            "--format=s16le",
            f"--rate={RATE}",
            "--channels=1",
            "--latency-msec=25",
        ],
        stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL,
    )
    try:
        while True:
            chunk = recorder.stdout.read(HOP * 2)
            if len(chunk) < HOP * 2:
                break
            fresh = np.frombuffer(chunk, dtype="<i2") / 32768
            samples = np.concatenate((samples[HOP:], fresh))
            # The mic delivers pure silence while it wakes up, which would
            # otherwise be learned as the noise floor.
            if not samples[0] and not samples.any():
                continue

            power = np.abs(np.fft.rfft((samples - samples.mean()) * taper)) ** 2
            db = 10 * np.log10(np.array([power[b].mean() for b in bands]) + 1e-6)

            floor = db if floor is None else np.minimum(db, floor + FLOOR_RISE_DB)
            above = db - floor - NOISE_MARGIN_DB
            ceiling = max(above.max(), ceiling - CEILING_FALL_DB, MIN_RANGE_DB)
            levels = np.maximum(np.clip(above / ceiling, 0, 1), levels * DECAY)
            print(json.dumps([round(float(v), 3) for v in levels]), flush=True)
    except BrokenPipeError:
        pass
    finally:
        recorder.terminate()


if __name__ == "__main__":
    main()
