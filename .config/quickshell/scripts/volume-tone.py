#!/usr/bin/env python3
"""A steady tone while a sound slider is held, so the level can be heard as it
moves, unless something is already playing. Runs until SIGTERM, then fades out so the release doesn't click. The
shell sets this stream's own volume (an app slider) by its node name."""
import math
import signal
import struct
import subprocess
import sys

RATE, HZ, AMP = 48000, 440, 0.18

# Set first: a release can come while the rest is still starting.
stopping = False
def stop(*_):
    global stopping
    stopping = True
signal.signal(signal.SIGTERM, stop)
signal.signal(signal.SIGINT, stop)
FADE = RATE * 30 // 1000

# Only into silence: while something already plays, that is what shows the level.
def playing() -> bool:
    import json
    try:
        out = subprocess.run(["pactl", "-f", "json", "list", "sink-inputs"], capture_output=True, text=True, timeout=1).stdout
        return any(not s.get("corked") and s.get("properties", {}).get("node.name") != "kw-volume-tone" for s in json.loads(out or "[]"))
    except (subprocess.TimeoutExpired, ValueError):
        return False

if stopping or playing():
    sys.exit(0)

player = subprocess.Popen(
    ["pacat", "--playback", "--raw", "--format=s16le", f"--rate={RATE}", "--channels=2",
     "--latency-msec=40", "--client-name=kw-volume-tone", "--stream-name=kw-volume-tone",
     "--property=node.name=kw-volume-tone", "--property=media.role=Notification"],
    stdin=subprocess.PIPE,
    # The player dies with this script, however it ends.
    preexec_fn=lambda: __import__("ctypes").CDLL("libc.so.6").prctl(1, signal.SIGKILL))

# A small pipe keeps little queued, so the tone stops right at the release.
__import__("fcntl").fcntl(player.stdin.fileno(), 1031, 4096)   # F_SETPIPE_SZ

# One second holds a whole number of 440 Hz cycles, so it loops without a seam.
wave = [AMP * math.sin(2 * math.pi * HZ * i / RATE) for i in range(RATE)]
def frames(samples, gain=lambda i: 1.0):
    return b"".join(struct.pack("<hh", v, v) for v in (int(32767 * s * gain(i)) for i, s in enumerate(samples)))

body = frames(wave)

try:
    player.stdin.write(frames(wave[:FADE], lambda i: i / FADE))
    pos = FADE
    chunk = RATE // 50   # 20 ms at a time, so a release is heard at once
    while not stopping:
        end = pos + chunk
        player.stdin.write(body[pos * 4:min(end, RATE) * 4] + (body[:(end - RATE) * 4] if end > RATE else b""))
        player.stdin.flush()
        pos = end % RATE
    tail = [wave[(pos + i) % RATE] for i in range(FADE)]
    player.stdin.write(frames(tail, lambda i: 1 - i / FADE))
    player.stdin.close()
    player.wait(timeout=1)
except (BrokenPipeError, subprocess.TimeoutExpired):
    player.kill()
sys.exit(0)
