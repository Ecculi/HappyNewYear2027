"""Creates the firework sounds in audio/ (standard library only)."""
import math
import random
import struct
import wave
from pathlib import Path

RATE = 32000
OUT = Path(__file__).resolve().parent.parent / "audio"


def save(name, samples, peak=0.9, loop=False):
    top = max(abs(s) for s in samples)
    fade = 0 if loop else min(len(samples), 800)
    for i in range(fade):
        samples[-1 - i] *= i / fade
    data = b"".join(struct.pack("<h", int(s / top * peak * 32767)) for s in samples)
    with wave.open(str(OUT / name), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(data)


def boom(seconds, pitch, rumble):
    out, low, lower, phase = [], 0.0, 0.0, 0.0
    for i in range(int(RATE * seconds)):
        t = i / RATE
        noise = random.uniform(-1, 1)
        # The low-pass closes quickly: a crack first, then only rumble.
        a = 0.012 + 0.45 * math.exp(-t * 28)
        low += a * (noise - low)
        lower += 0.03 * (low - lower)
        phase += 2 * math.pi * (pitch + 55 * math.exp(-t * 16)) / RATE
        out.append(low * 1.6 * math.exp(-t * 9)
                   + lower * 5.0 * math.exp(-t * rumble)
                   + 0.75 * math.sin(phase) * math.exp(-t * 5.5))
    return out


def launch(seconds=1.6):
    out, a, b = [], 0.0, 0.0
    for i in range(int(RATE * seconds)):
        t = i / RATE
        cutoff = 0.10 + 0.22 * t / seconds
        a += cutoff * (random.uniform(-1, 1) - a)
        b += 0.04 * (a - b)
        envelope = min(t / 0.06, 1.0) * (1 - t / seconds) ** 1.5
        out.append((a - b) * envelope)
    return out


def clicks(seconds, count, decay, spread):
    out = [0.0] * int(RATE * seconds)
    for _ in range(count):
        start = int(RATE * seconds * 0.9 * random.random() ** spread)
        level = random.uniform(0.2, 1.0) * (1 - start / len(out))
        previous = 0.0
        for j in range(min(int(RATE * 0.02), len(out) - start)):
            noise = random.uniform(-1, 1)
            out[start + j] += (noise - 0.6 * previous) * level * math.exp(-j / RATE * decay)
            previous = noise
    return out


def bells(seconds=2.0, hits=8):
    """Sleigh bells; tails wrap around so that the clip loops without a seam."""
    n = int(RATE * seconds)
    out = [0.0] * n
    for hit in range(hits):
        accent = 1.0 if hit % 2 == 0 else 0.55
        for _ in range(9):
            start = int(n * hit / hits + RATE * random.uniform(0, 0.03))
            pitch = random.uniform(2600, 5200)
            level = accent * random.uniform(0.4, 1.0)
            for j in range(int(RATE * 0.35)):
                t = j / RATE
                out[(start + j) % n] += level * (
                    math.sin(2 * math.pi * pitch * t) * math.exp(-t * 17)
                    + 0.5 * math.sin(2 * math.pi * pitch * 1.52 * t) * math.exp(-t * 26))
    return out


random.seed(2027)
OUT.mkdir(exist_ok=True)
save("boom1.wav", boom(2.0, 42, 2.4))
save("boom2.wav", boom(2.3, 34, 1.9))
save("launch.wav", launch())
save("crackle.wav", clicks(1.3, 85, 420, 1.0))
save("hit.wav", clicks(0.6, 28, 900, 1.8))
save("bells.wav", bells(), loop=True)
