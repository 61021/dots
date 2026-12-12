#!/usr/bin/env python3
"""Generate the kw sound theme (stereo/*.oga) that kw-sound plays first.

One key (D major pentatonic) so no two sounds clash. Direction carries meaning:
rising = arrived / connected / on, falling = left / disconnected / off. One note
is information, two a state change, three or more session-level or critical.
Timbre names the domain: glass = notifications, wood = devices and controls,
soft = power and lock, chime = network and session.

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
TARGET = -22.0  # short-term LUFS of a rel 0 sound in the source file
KITTY_GAIN = 0.85 * 0.18  # kw-sound's default volume x master; kitty plays bell files raw

N = {
    'D4': 293.66, 'E4': 329.63, 'F#4': 369.99, 'A4': 440.00, 'B4': 493.88,
    'D5': 587.33, 'E5': 659.26, 'F#5': 739.99, 'A5': 880.00, 'B5': 987.77,
    'D6': 1174.66, 'E6': 1318.51,
}

# partials: (frequency ratio, gain, decay time constant in s)
TIMBRES = {
    'glass': {'attack': 0.003, 'partials': [(1, 1, 0.16), (2, 0.16, 0.07), (3, 0.04, 0.035)]},
    'wood': {'attack': 0.002, 'partials': [(1, 1, 0.08), (3.93, 0.3, 0.015), (2, 0.07, 0.04)]},
    'soft': {'attack': 0.012, 'partials': [(1, 1, 0.16), (2, 0.12, 0.08)]},
    'chime': {'attack': 0.003, 'partials': [(1, 1, 0.22), (2.76, 0.2, 0.07), (5.4, 0.05, 0.03), (2, 0.08, 0.14)]},
}


def tone(freq: float, timbre: str, amp: float = 1.0) -> np.ndarray:
    spec = TIMBRES[timbre]
    longest = max(tau for _, _, tau in spec['partials'])
    t = np.arange(int(SR * longest * 7)) / SR
    glide = 1 + 0.012 * np.exp(-t / 0.02)
    phase = 2 * np.pi * freq * np.cumsum(glide) / SR
    x = sum(g * np.sin(phase * r) * np.exp(-t / tau) for r, g, tau in spec['partials'])
    a = int(SR * spec['attack'])
    x[:a] *= np.sin(np.linspace(0, np.pi / 2, a)) ** 2
    return amp * x


def seq(timbre: str, notes: list[str], gap: float = 0.0, amps: list[float] | None = None) -> np.ndarray:
    amps = amps or [1.0] * len(notes)
    parts = [(int(i * gap * SR), tone(N[n], timbre, amps[i])) for i, n in enumerate(notes)]
    y = np.zeros(max(o + len(x) for o, x in parts))
    for o, x in parts:
        y[o:o + len(x)] += x
    return y


def shutter() -> np.ndarray:
    rng = np.random.default_rng(7)
    y = np.zeros(int(SR * 0.12))
    n = int(SR * 0.012)
    for t0, amp in ((0.0, 1.0), (0.042, 0.7)):
        burst = rng.standard_normal(n) * np.exp(-np.arange(n) / SR / 0.004)
        y[int(t0 * SR):int(t0 * SR) + n] += amp * burst
    y = sosfilt(butter(2, [1200, 4500], 'bandpass', fs=SR, output='sos'), y)
    tick = seq('wood', ['E6'], amps=[0.08])
    y[:len(tick)] += tick[:len(y)]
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


G, W, S, C = 'glass', 'wood', 'soft', 'chime'
SOUNDS: dict[str, tuple[np.ndarray, float]] = {
    'message': (seq(G, ['A5', 'D6'], 0.075, [1, 0.8]), 0),
    'message-low': (seq(G, ['D6']), -6),
    'dialog-warning': (seq(C, ['D6', 'A5', 'F#5'], 0.11), 2),
    'message-attention': (seq(W, ['B5', 'B5'], 0.1, [1, 0.75]), -3),
    'bell': (seq(W, ['E5']), -5),
    'device-added': (seq(W, ['D5', 'A5'], 0.085), -2),
    'device-removed': (seq(W, ['A5', 'D5'], 0.085), -2),
    'power-plug': (seq(S, ['A4', 'E5'], 0.1), -2),
    'power-unplug': (seq(S, ['E5', 'A4'], 0.1), -2),
    'battery-low': (seq(S, ['F#5', 'D5'], 0.12), 0),
    'battery-caution': (seq(S, ['F#5', 'D5', 'F#5', 'D5'], 0.12), 2),
    'network-connectivity-established': (seq(C, ['A5', 'E6'], 0.09), -4),
    'network-connectivity-lost': (seq(C, ['E6', 'A5'], 0.09), -4),
    'outcome-success': (seq(C, ['D5', 'F#5', 'A5'], 0.065), -3),
    'outcome-failure': (seq(W, ['F#4', 'D4'], 0.1), -2),
    'service-logout': (seq(S, ['D5', 'D4'], 0.075), -3),
    'service-login': (seq(S, ['D4', 'D5'], 0.075), -3),
    'desktop-login': (seq(C, ['D5', 'F#5', 'A5', 'D6'], 0.09), -3),
    'desktop-logout': (seq(C, ['D6', 'A5', 'F#5', 'D5'], 0.09), -3),
    'dialog-warning-auth': (seq(W, ['A4', 'B4'], 0.09), -3),
    'microphone-on': (seq(W, ['E5', 'A5'], 0.055), -4),
    'microphone-off': (seq(W, ['A5', 'E5'], 0.055), -4),
    'camera-shutter': (shutter(), -4),
}
for step in range(21):  # pitch follows the level: A4 at 0 % up to A5 at 100 %
    tick = tone(440 * 2 ** (step / 20), W)
    SOUNDS[f'audio-volume-change-{step:02d}'] = (tick, -8)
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
