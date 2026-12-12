#!/usr/bin/env python3
"""Synthesizes the Dawa Time alarm chimes (stdlib only, no third-party licence).

A soft two-tone chime (E5 then C5, each note with a quick attack and an
exponential decay), repeated every 2 seconds, written as mono 16-bit 22.05 kHz
WAV files:

- assets/sounds/alarm_chime.wav      32 s, looped by the Android engine
- assets/sounds/alarm_chime_ios.wav  29 s, iOS plays at most 30 s

Run from the app folder: python3 tool/generate_chime.py
"""

import math
import os
import struct
import wave

RATE = 22050
PERIOD = 2.0  # seconds per chime
NOTES = ((659.25, 0.0), (523.25, 0.45))  # (frequency Hz, start offset s)
NOTE_LENGTH = 1.4
AMPLITUDE = 0.55


def _sample(t: float) -> float:
    within = t % PERIOD
    value = 0.0
    for freq, start in NOTES:
        local = within - start
        if 0.0 <= local < NOTE_LENGTH:
            attack = min(1.0, local / 0.01)
            envelope = attack * math.exp(-3.2 * local)
            # A soft bell: the fundamental plus a quiet octave.
            value += envelope * (math.sin(2 * math.pi * freq * local) + 0.25 * math.sin(4 * math.pi * freq * local))
    return value * AMPLITUDE / 1.25


def write(path: str, seconds: float) -> None:
    frames = bytearray()
    total = int(RATE * seconds)
    fade = int(RATE * 0.05)
    for i in range(total):
        value = _sample(i / RATE)
        if i > total - fade:
            value *= (total - i) / fade
        frames += struct.pack('<h', max(-32767, min(32767, int(value * 32767))))
    with wave.open(path, 'wb') as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes(bytes(frames))


def main() -> None:
    folder = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'sounds')
    os.makedirs(folder, exist_ok=True)
    write(os.path.join(folder, 'alarm_chime.wav'), 32)
    write(os.path.join(folder, 'alarm_chime_ios.wav'), 29)


if __name__ == '__main__':
    main()
