"""Creates the firework sounds in audio/ (standard library only)."""
import math
import random
import struct
import wave
from pathlib import Path

RATE = 32000
OUT = Path(__file__).resolve().parent.parent / "audio"


def save(name, samples, peak=0.9):
    top = max(abs(s) for s in samples)
    fade = min(len(samples), 800)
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


def sputter(seconds=1.3):
    """A rougher, shorter rise: the hiss stutters as the motor burns unevenly."""
    out, a, b, gate = [], 0.0, 0.0, 1.0
    for i in range(int(RATE * seconds)):
        t = i / RATE
        a += (0.25 + 0.3 * t / seconds) * (random.uniform(-1, 1) - a)
        b += 0.06 * (a - b)
        if i % 400 == 0:
            gate = random.uniform(0.35, 1.0)
        envelope = min(t / 0.02, 1.0) * (1 - t / seconds) ** 1.2
        out.append((a - b) * envelope * gate)
    return out


def whistle(seconds, start, end, wobble, breath):
    """A whistling rocket: a clear tone that glides from `start` to `end` Hz."""
    out, phase, a = [], 0.0, 0.0
    for i in range(int(RATE * seconds)):
        t = i / RATE
        glide = t / seconds
        frequency = start + (end - start) * glide ** 0.7
        frequency *= 1 + wobble * math.sin(2 * math.pi * 7.5 * t)
        phase += 2 * math.pi * frequency / RATE
        a += 0.3 * (random.uniform(-1, 1) - a)
        tone = math.sin(phase) + 0.25 * math.sin(2 * phase) + 0.1 * math.sin(3 * phase)
        envelope = min(t / 0.12, 1.0) * (1 - glide) ** 0.6
        out.append((tone * (1 - breath) + a * breath * 2.0) * envelope)
    return out


def streak(seconds=0.9):
    """A fast swish that falls in pitch as it passes, for a rocket drawn by hand."""
    out, low, band = [], 0.0, 0.0
    for i in range(int(RATE * seconds)):
        t = i / RATE
        glide = t / seconds
        cutoff = 0.55 * (1 - glide) ** 1.5 + 0.04
        low += cutoff * (random.uniform(-1, 1) - low)
        band += 0.12 * (low - band)
        envelope = min(t / 0.01, 1.0) * math.exp(-glide * 3.2)
        out.append((low - band) * envelope)
    return out


def spiral(seconds=3.2, turn=14.0):
    """A corkscrew: a whistle that warbles and swells with every turn of the head."""
    out, phase, a, b = [], 0.0, 0.0, 0.0
    for i in range(int(RATE * seconds)):
        t = i / RATE
        glide = t / seconds
        spin = math.sin(turn * t)
        frequency = (900 + 500 * glide) * (1 + 0.09 * spin)
        phase += 2 * math.pi * frequency / RATE
        a += 0.35 * (random.uniform(-1, 1) - a)
        b += 0.05 * (a - b)
        swell = 0.55 + 0.45 * spin
        envelope = min(t / 0.08, 1.0) * (1 - glide) ** 0.8
        out.append((0.8 * math.sin(phase) + 1.6 * (a - b)) * swell * envelope)
    return out


def waterfall(seconds=7.0):
    """A soft, bright rustle that swells as the curtain spreads and then thins out."""
    out, a, b, spark = [], 0.0, 0.0, 0.0
    for i in range(int(RATE * seconds)):
        t = i / RATE
        a += 0.6 * (random.uniform(-1, 1) - a)
        b += 0.15 * (a - b)
        if random.random() < 0.002:
            spark = random.uniform(0.5, 2.0)
        spark *= 0.994
        envelope = min(t / 0.9, 1.0) * min((seconds - t) / 3.0, 1.0) ** 1.5
        out.append((a - b) * (0.5 + spark) * envelope)
    return out


def wheel(seconds=5.6, turn=7.75, slowing=2.4):
    """A spinning sun: a hiss with a throb that slows down like the wheel itself."""
    out, a, b, phase = [], 0.0, 0.0, 0.0
    for i in range(int(RATE * seconds)):
        t = i / RATE
        left = 1 - t / seconds
        speed = math.exp(-t / slowing)
        a += (0.2 + 0.4 * speed) * (random.uniform(-1, 1) - a)
        b += 0.05 * (a - b)
        phase += 2 * math.pi * (350 + 650 * speed) / RATE
        # Two nozzles pass the listener on every half turn.
        throb = 0.6 + 0.4 * math.sin(2 * turn * slowing * (1 - speed))
        envelope = min(t / 0.05, 1.0) * left ** 1.2
        out.append(((a - b) * 1.5 + 0.12 * math.sin(phase)) * throb * envelope)
    return out


def fizzle(seconds=0.9):
    """A shell that fails to open: a dull pop and a hiss that chokes."""
    out, a, b, gate = [], 0.0, 0.0, 1.0
    for i in range(int(RATE * seconds)):
        t = i / RATE
        glide = t / seconds
        a += (0.5 - 0.35 * glide) * (random.uniform(-1, 1) - a)
        b += 0.06 * (a - b)
        if i % 900 == 0:
            gate = random.uniform(1 - glide, 1.0)
        pop = 0.5 * math.sin(2 * math.pi * 130 * t) * math.exp(-t * 35)
        out.append(pop + (a - b) * gate * min(t / 0.02, 1.0) * (1 - glide) ** 1.8)
    return out


def fire(seconds=21.0):
    """A fuse that hisses around the letters, then a crackling fire that dies down."""
    out, a, b, low, snap = [], 0.0, 0.0, 0.0, 0.0
    for i in range(int(RATE * seconds)):
        t = i / RATE
        noise = random.uniform(-1, 1)
        a += 0.55 * (noise - a)
        b += 0.12 * (a - b)
        low += 0.02 * (noise - low)
        fuse = min(t / 0.05, 1.0) * (1 - min(t / 14.0, 1.0)) ** 0.7
        burning = min(t / 2.0, 1.0) * min((seconds - t) / 7.0, 1.0) ** 1.5
        if random.random() < 0.0007 * burning:
            snap = random.uniform(0.6, 2.5)
        snap *= 0.988
        sputter = 0.75 + 0.25 * math.sin(2 * math.pi * 17 * t + 3 * math.sin(5 * t))
        out.append((a - b) * (0.8 * fuse * sputter + 0.1 * burning + snap * burning) + 1.8 * low * burning)
    return out


def pop(seconds=0.5):
    """A ball leaves the tube of a Roman candle: a hollow thump and a short whoosh."""
    out, a, b, phase = [], 0.0, 0.0, 0.0
    for i in range(int(RATE * seconds)):
        t = i / RATE
        phase += 2 * math.pi * (150 + 170 * math.exp(-t * 30)) / RATE
        a += 0.3 * (random.uniform(-1, 1) - a)
        b += 0.05 * (a - b)
        thump = math.sin(phase) * min(t / 0.002, 1.0) * math.exp(-t * 26)
        out.append(thump + (a - b) * 0.9 * min(t / 0.01, 1.0) * math.exp(-t * 11))
    return out


def knock(seconds=0.9):
    """A cardboard rocket hits a window: a hard tap, a dull thump and the pane ringing."""
    out, a, phase = [], 0.0, 0.0
    pane = [(410, 0.5, 13), (873, 0.4, 17), (1490, 0.28, 22), (2380, 0.2, 30), (3710, 0.12, 42)]
    for i in range(int(RATE * seconds)):
        t = i / RATE
        attack = min(t / 0.001, 1.0)
        a += 0.5 * (random.uniform(-1, 1) - a)
        phase += 2 * math.pi * (85 + 110 * math.exp(-t * 40)) / RATE
        ring = sum(level * math.sin(2 * math.pi * f * t) * math.exp(-t * decay) for f, level, decay in pane)
        out.append(attack * (1.3 * math.sin(phase) * math.exp(-t * 15) + 0.6 * ring + 1.2 * a * math.exp(-t * 130)))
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


def drive(samples, amount):
    """Presses the peaks down, which makes the rest louder and adds overtones."""
    top = max(abs(s) for s in samples)
    return [math.tanh(s / top * amount) for s in samples]


def mighty_boom(seconds, pitch, rumble):
    """The boom of the boost: a hard crack, a punch in the chest and a long low rumble.
    The overtones of the punch carry the bass to speakers too small for it."""
    out, low, lower, phase = [], 0.0, 0.0, 0.0
    for i in range(int(RATE * seconds)):
        t = i / RATE
        noise = random.uniform(-1, 1)
        a = 0.014 + 0.6 * math.exp(-t * 32)
        low += a * (noise - low)
        lower += 0.035 * (low - lower)
        phase += 2 * math.pi * (pitch + 120 * math.exp(-t * 20)) / RATE
        punch = math.sin(phase) + 0.45 * math.sin(2 * phase) + 0.25 * math.sin(3 * phase)
        out.append(low * 1.5 * math.exp(-t * 10)
                   + lower * 5.5 * math.exp(-t * rumble)
                   + 1.3 * punch * min(t / 0.002, 1.0) * math.exp(-t * 4.2))
    return drive(out, 2.6)


def angry_hiss(seconds, start, end, rough=0.6, thump=0.5, fall=0.9, tone=None):
    """The rises of the boost: a tearing hiss whose colour glides from `start` to `end` Hz,
    with the kick of the take-off below it. `tone` adds a whistle or a warble."""
    out, low, band, gate, target = [], 0.0, 0.0, 1.0, 1.0
    for i in range(int(RATE * seconds)):
        t = i / RATE
        glide = t / seconds
        noise = random.uniform(-1, 1)
        # A resonant filter: a hiss with a pitch sounds sharper than plain noise.
        f = 2 * math.sin(math.pi * (start + (end - start) * glide) / RATE)
        low += f * band
        band += f * (noise - low - 0.55 * band)
        # The motor burns in tatters.
        if i % 110 == 0:
            target = 1 - rough * random.random()
        gate += 0.06 * (target - gate)
        envelope = min(t / 0.012, 1.0) * (1 - glide) ** fall
        kick = math.sin(2 * math.pi * (60 * t + 2.2 * (1 - math.exp(-t * 22)))) * min(t / 0.003, 1.0) * math.exp(-t * 9)
        sample = (band + 0.3 * noise) * gate
        if tone:
            sample += tone(t, glide)
        out.append(sample * envelope + thump * 1.6 * kick)
    return drive(out, 2.2)


def whistling(start, end, wobble, level):
    phase = [0.0]

    def tone(t, glide):
        frequency = (start + (end - start) * glide ** 0.7) * (1 + wobble * math.sin(2 * math.pi * 7.5 * t))
        phase[0] += 2 * math.pi * frequency / RATE
        return level * (math.sin(phase[0]) + 0.4 * math.sin(2 * phase[0]) + 0.2 * math.sin(3 * phase[0]))
    return tone


def warble(turn=14.0):
    phase = [0.0]

    def tone(t, glide):
        spin = math.sin(turn * t)
        phase[0] += 2 * math.pi * (900 + 500 * glide) * (1 + 0.09 * spin) / RATE
        return (0.55 + 0.45 * spin) * (0.8 * math.sin(phase[0]) + 0.3 * math.sin(2 * phase[0]))
    return tone


random.seed(2027)
OUT.mkdir(exist_ok=True)
save("boom1.wav", boom(2.0, 42, 2.4))
save("boom2.wav", boom(2.3, 34, 1.9))
save("launch.wav", launch())
save("crackle.wav", clicks(1.3, 85, 420, 1.0))
save("hit.wav", clicks(0.6, 28, 900, 1.8))
save("launch2.wav", launch(2.1))
save("sputter.wav", sputter())
save("whistle1.wav", whistle(1.9, 1300, 2600, 0.0, 0.25))
save("whistle2.wav", whistle(2.0, 2200, 1500, 0.015, 0.15), 0.7)
save("streak.wav", streak())
save("spiral.wav", spiral())
save("waterfall.wav", waterfall())
save("wheel.wav", wheel())
save("fizzle.wav", fizzle())
save("fire.wav", fire())
save("pop.wav", pop())
save("knock.wav", knock())

# The louder versions for the boost of the speaker button. As long as the ordinary ones,
# because the sounds are stretched to the flight of the rocket.
(OUT / "boost").mkdir(exist_ok=True)
save("boost/boom1.wav", mighty_boom(2.4, 50, 2.0), 0.95)
save("boost/boom2.wav", mighty_boom(2.8, 41, 1.6), 0.95)
save("boost/launch.wav", angry_hiss(1.6, 1500, 4200))
save("boost/launch2.wav", angry_hiss(2.1, 1100, 3400, 0.7, 0.7))
save("boost/sputter.wav", angry_hiss(1.3, 2000, 5000, 0.95, 0.5))
save("boost/whistle1.wav", angry_hiss(1.9, 1800, 4200, 0.6, 0.4, 0.7, whistling(1300, 2600, 0.0, 0.5)))
save("boost/whistle2.wav", angry_hiss(2.0, 3400, 2200, 0.6, 0.4, 0.7, whistling(2200, 1500, 0.015, 0.5)))
save("boost/streak.wav", angry_hiss(0.9, 5200, 900, 0.5, 0.3, 1.8))
save("boost/spiral.wav", angry_hiss(3.2, 1400, 3200, 0.5, 0.4, 0.8, warble()))
