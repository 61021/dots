#!/usr/bin/env python3
"""Generate the kw sound theme (stereo/*.oga) that kw-sound plays first.

One instrument, a muted felt mallet, in one key (D major pentatonic) so no two
sounds clash. Direction carries meaning: rising = arrived / connected / on,
falling = left / disconnected / off. One note is information, two a state
change, three or more session-level or critical. Register names the domain:
low = power, middle = devices, session and controls, high = notifications and
network. Damping sets length: short for controls, longer for the session.

Every sound is normalised to the same short-term loudness plus its own `rel` dB,
so the mix stays even; overall loudness is kw-sound's MASTER_GAIN.

Run: python3 generate.py   (numpy, scipy, ffmpeg), then
     systemctl --user restart kw-sounds   (re-renders and re-uploads changed files)
"""

import subprocess
import tempfile
from pathlib import Path

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, fftconvolve, lfilter, sosfilt

SR = 48000
OUT = Path(__file__).resolve().parent
TARGET = -13.0  # short-term LUFS of a rel 0 sound in the source file
KITTY_GAIN = 0.85 * 0.18  # kw-sound's default volume x master; kitty plays bell files raw

N = {
    'A3': 220.00, 'B3': 246.94,
    'D4': 293.66, 'E4': 329.63, 'F#4': 369.99, 'A4': 440.00, 'B4': 493.88,
    'D5': 587.33, 'E5': 659.26, 'F#5': 739.99, 'A5': 880.00,
}

# (frequency ratio, gain, decay time constant in s) of an undamped note
PARTIALS = [(1, 1, 0.25), (2, 0.35, 0.12), (3, 0.12, 0.07), (4, 0.05, 0.05)]


def tone(freq: float, damp: float = 1.0, amp: float = 1.0) -> np.ndarray:
    t = np.arange(int(SR * 0.25 * damp * 7)) / SR
    x = sum(g * np.sin(2 * np.pi * freq * r * t) * np.exp(-t / (tau * damp)) for r, g, tau in PARTIALS)
    a = int(SR * 0.004)
    x[:a] *= np.sin(np.linspace(0, np.pi / 2, a)) ** 2
    n = int(SR * 0.006)
    hammer = np.random.default_rng(int(freq)).standard_normal(n)
    x[:n] += 0.12 * sosfilt(butter(2, 1200, fs=SR, output='sos'), hammer) * np.linspace(1, 0, n)
    return amp * sosfilt(butter(2, 1800, fs=SR, output='sos'), x)


def seq(notes: list[str], gap: float = 0.0, damp: float = 1.0, amps: list[float] | None = None) -> np.ndarray:
    amps = amps or [1.0] + [0.85] * (len(notes) - 1)
    parts = [(int(i * gap * SR), tone(N[n], damp, amps[i])) for i, n in enumerate(notes)]
    y = np.zeros(max(o + len(x) for o, x in parts))
    for o, x in parts:
        y[o:o + len(x)] += x
    return y


def shutter() -> np.ndarray:
    rng = np.random.default_rng(7)
    y = np.zeros(int(SR * 0.12))
    n = int(SR * 0.02)
    for t0, amp in ((0.0, 1.0), (0.045, 0.7)):
        burst = rng.standard_normal(n) * np.exp(-np.arange(n) / SR / 0.005)
        y[int(t0 * SR):int(t0 * SR) + n] += amp * burst
    y = sosfilt(butter(2, [700, 2500], 'bandpass', fs=SR, output='sos'), y)
    tick = seq(['E5'], damp=0.3, amps=[0.6])
    y = np.pad(y, (0, max(0, len(tick) - len(y))))
    y[:len(tick)] += tick
    return y


def finish(y: np.ndarray) -> np.ndarray:
    rng = np.random.default_rng(1)
    t = np.arange(int(SR * 0.3)) / SR
    ir = sosfilt(butter(1, 3500, fs=SR, output='sos'), rng.standard_normal(len(t)) * np.exp(-t / 0.06))
    ir /= np.sqrt(np.sum(ir ** 2))
    y = np.pad(y, (0, len(ir) - 1)) + 0.18 * fftconvolve(y, ir)
    y = sosfilt(butter(2, 180, 'highpass', fs=SR, output='sos'), y)
    y = sosfilt(butter(2, 8000, fs=SR, output='sos'), y)
    end = np.nonzero(np.abs(y) > np.abs(y).max() * 3e-3)[0][-1]
    y = y[:end + 1]
    fade = min(len(y), int(SR * 0.02))
    y[-fade:] *= np.linspace(1, 0, fade)
    return y


def loudness(y: np.ndarray, win: float = 0.2) -> float:
    z = lfilter([1.53512485958697, -2.69169618940638, 1.19839281085285],
                [1, -1.69065929318241, 0.73248077421585], np.pad(y, (0, int(SR * win))))
    z = lfilter([1, -2, 1], [1, -1.99004745483398, 0.99007225036621], z) ** 2
    w = int(SR * win)
    return -0.691 + 10 * np.log10(np.convolve(z, np.ones(w) / w, 'valid').max() + 1e-12)


def write(path: Path, y: np.ndarray) -> None:
    with tempfile.NamedTemporaryFile(suffix='.wav') as tmp:
        wavfile.write(tmp.name, SR, (np.clip(y, -1, 1) * 32767).astype(np.int16))
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', tmp.name, '-c:a', 'libvorbis', '-q:a', '5', str(path)],
                       check=True)


SOUNDS: dict[str, tuple[np.ndarray, float]] = {
    'message': (seq(['A4', 'D5'], 0.09), 0),
    'message-low': (seq(['D5']), -6),
    'dialog-warning': (seq(['D5', 'A4', 'F#4'], 0.12), 2),
    'message-attention': (seq(['F#4', 'F#4'], 0.11, damp=0.5), -3),
    'bell': (seq(['A4'], damp=0.6), -5),
    'device-added': (seq(['D4', 'A4'], 0.09), -2),
    'device-removed': (seq(['A4', 'D4'], 0.09), -2),
    'power-plug': (seq(['A3', 'E4'], 0.1), -2),
    'power-unplug': (seq(['E4', 'A3'], 0.1), -2),
    'battery-low': (seq(['F#4', 'D4'], 0.13), 0),
    'battery-caution': (seq(['F#4', 'D4', 'F#4', 'D4'], 0.13), 1),
    'network-connectivity-established': (seq(['B4', 'E5'], 0.09), -4),
    'network-connectivity-lost': (seq(['E5', 'B4'], 0.09), -4),
    'outcome-success': (seq(['D4', 'F#4', 'A4'], 0.07), -3),
    'outcome-failure': (seq(['E4', 'D4'], 0.11, damp=0.7), -2),
    'service-logout': (seq(['D5', 'D4'], 0.08), -3),
    'service-login': (seq(['D4', 'D5'], 0.08), -3),
    'desktop-login': (seq(['D4', 'F#4', 'A4', 'D5'], 0.1, damp=1.2), -3),
    'desktop-logout': (seq(['D5', 'A4', 'F#4', 'D4'], 0.1, damp=1.2), -3),
    'dialog-warning-auth': (seq(['A4', 'B4'], 0.1, damp=0.6), -3),
    'microphone-on': (seq(['E4', 'A4'], 0.06, damp=0.5), -4),
    'microphone-off': (seq(['A4', 'E4'], 0.06, damp=0.5), -4),
    'camera-shutter': (shutter(), -6),
}
for step in range(21):  # pitch follows the level: D4 at 0 % up to D5 at 100 %
    SOUNDS[f'audio-volume-change-{step:02d}'] = (tone(N['D4'] * 2 ** (step / 20), damp=0.4), -8)
SOUNDS['audio-volume-change'] = SOUNDS['audio-volume-change-10']


def main() -> None:
    (OUT / 'stereo').mkdir(exist_ok=True)
    for name, (raw, rel) in SOUNDS.items():
        y = finish(raw)
        y *= 10 ** ((TARGET + rel - loudness(y)) / 20)
        peak = 20 * np.log10(np.abs(y).max())
        if peak > -1:
            raise SystemExit(f'{name}: peak {peak:.1f} dBFS, lower TARGET')
        write(OUT / 'stereo' / f'{name}.oga', y)
        if name == 'bell':
            write(OUT / 'kitty-bell.oga', y * KITTY_GAIN)
        print(f'{name:34} {len(y) / SR * 1000:4.0f} ms  peak {peak:5.1f} dBFS')


if __name__ == '__main__':
    main()
