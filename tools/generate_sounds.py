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


def roar(seconds=2.2):
    """The dragon breathes fire: a growl under a flame that rushes and flutters."""
    out, a, b, low, phase = [], 0.0, 0.0, 0.0, 0.0
    for i in range(int(RATE * seconds)):
        t = i / RATE
        noise = random.uniform(-1, 1)
        a += 0.16 * (noise - a)
        b += 0.015 * (a - b)
        low += 0.02 * (noise - low)
        envelope = min(t / 0.18, 1.0) * min((seconds - t) / 0.9, 1.0) ** 1.4
        flutter = 0.75 + 0.25 * math.sin(2 * math.pi * 13 * t + 3 * math.sin(7 * t))
        phase += 2 * math.pi * (62 + 16 * math.sin(math.pi * t / seconds) + 40 * low) / RATE
        growl = math.tanh(2.5 * math.sin(phase) + 1.2 * math.sin(2.02 * phase)) * (0.6 + 0.4 * math.sin(2 * math.pi * 27 * t))
        out.append(((a - b) * 1.5 * flutter + 2.2 * low + 0.22 * growl * math.exp(-t * 0.9)) * envelope)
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


# The sounds of the boost follow measurements of real recordings (New Year's fireworks
# heard from a street, in the public domain on Wikimedia Commons). Nothing of the
# recordings themselves is used, only what they show:
# - A blast is a pressure wave without any tone. It falls by 10 dB in 0.02 s, by 20 dB in
#   about 0.1 s and by 30 dB in about 0.4 s, and its tail is made of echoes.
# - The hiss of a rocket swells in about 0.15 s, is strongest at 2 to 12 kHz and darkens
#   as the rocket gets farther away.
# - A whistle lies at 2.7 to 5 kHz, has strong overtones and glides down, not up.


def add_wave(out, start, level, width):
    """The pressure wave of an explosion: a sudden peak and a longer, shallower suction.
    A `width` of a few milliseconds sounds large and deep, a fraction of one like a snap."""
    first = int(start * RATE)
    count = min(int(width * 9 * RATE), len(out) - first)
    step = 1 / (width * RATE)
    for i in range(count):
        x = i * step
        out[first + i] += level * (1 - x) * math.exp(-x)


def echo_level(t):
    """How loud the echoes are after `t` seconds, measured from the recordings."""
    points = [(0.0, -4), (0.02, -12), (0.1, -21), (0.4, -31), (1.0, -42), (2.5, -62)]
    for (t0, a), (t1, b) in zip(points, points[1:]):
        if t < t1:
            return 10 ** ((a + (b - a) * (t - t0) / (t1 - t0)) / 20)
    return 0.0


def blast(seconds, width, bass, echoes=900):
    out = [0.0] * int(RATE * seconds)
    add_wave(out, 0.0, 1.0, width)
    add_wave(out, 0.0007, 0.5, width * 0.12)
    # The ground and the houses near by answer one by one.
    for _ in range(4):
        t = random.uniform(0.05, 0.42)
        add_wave(out, t, random.uniform(0.7, 1.5) * echo_level(t) * 1.6, width * (1.3 + 2 * t))
    # Farther away the echoes run together, and lose their high sounds on the way.
    for _ in range(echoes):
        t = seconds * 0.97 * random.random() ** 2.2
        wide = width * random.uniform(0.1, 1.0) * (0.5 + 2.2 * t)
        add_wave(out, t, random.choice((-1, 1)) * random.uniform(0.2, 1.0) * echo_level(t) * 0.75, wide)
    # The air rolls: a low noise without a pitch, felt more than heard.
    low = lower = 0.0
    for i in range(len(out)):
        t = i / RATE
        low += 0.022 * (random.uniform(-1, 1) - low)
        lower += 0.022 * (low - lower)
        out[i] += bass * lower * min(t / 0.004, 1.0) * (6.0 * math.exp(-t * 11) + 1.6 * math.exp(-t * 2.6))
    for i in range(len(out)):
        out[i] *= min((len(out) - i) / (0.5 * RATE), 1.0)
    return drive(out, 3.6)


def rise(seconds, bright, dark, rough=0.35, body=0.35, kick=0.5, tone=None, hiss=1.0):
    """A rocket takes off with a kick and tears away. Its hiss glides from `bright` to
    `dark` Hz. `tone` adds a whistle."""
    out = [0.0] * int(RATE * seconds)
    low = band = deep = 0.0
    gate = target = 1.0
    for i in range(len(out)):
        t = i / RATE
        glide = t / seconds
        noise = random.uniform(-1, 1)
        f = 2 * math.sin(math.pi * min(bright * (dark / bright) ** glide, 5000) / RATE)
        low += f * band
        band += f * (noise - low - 1.3 * band)
        deep += 0.06 * (noise - deep)
        # The burning is uneven, and the wind tears at the sound.
        if i % 160 == 0:
            target = 1 - rough * random.random() ** 0.7
        gate += 0.03 * (target - gate)
        air = 0.45 * noise * (1 - glide) ** 2
        swell = min(t / 0.13, 1.0) ** 1.6
        # Loud while it is close, then it is soon far away.
        away = 1.0 if glide < 0.28 else 10 ** (-2.0 * (glide - 0.28) / 0.72)
        sample = hiss * (band + air + body * 2.5 * deep) * gate * swell * away
        if tone:
            sample += tone(t, glide)
        out[i] = sample * min((1 - glide) / 0.08, 1.0)
    if kick:
        add_wave(out, 0.0, kick, 0.0028)
        for _ in range(60):
            t = 0.25 * random.random() ** 2
            add_wave(out, t, random.choice((-1, 1)) * kick * echo_level(t), 0.0016)
    return drive(out, 1.7)


def screamer(start, end, level, turn=0.0):
    """The tone of a whistling rocket. With `turn` it spins and comes and goes."""
    phase, drift = [0.0], [0.0]

    def tone(t, glide):
        drift[0] = 0.999 * drift[0] + random.gauss(0, 0.00025)
        frequency = (start + (end - start) * glide) * (1 + drift[0])
        swell = 1.0
        if turn:
            spin = math.sin(turn * t)
            frequency *= 1 + 0.05 * spin
            swell = 0.5 + 0.5 * spin
        phase[0] += 2 * math.pi * frequency / RATE
        sound = math.sin(phase[0]) + 0.3 * math.sin(2 * phase[0] + 0.6)
        if frequency < 4800:
            sound += 0.2 * math.sin(3 * phase[0] + 1.1)
        return level * sound * swell * min(t / 0.03, 1.0) * (1 - 0.6 * glide)
    return tone


def crackles(seconds, count):
    """Stars that go off one after another: every snap is a tiny blast with its echoes."""
    out = [0.0] * int(RATE * seconds)
    for _ in range(count):
        start = (seconds - 0.2) * random.triangular(0, 1, 0.25)
        level = random.uniform(0.15, 1.0) ** 1.5
        width = random.uniform(0.00012, 0.0004)
        add_wave(out, start, level, width)
        for _ in range(14):
            t = 0.12 * random.random() ** 2
            add_wave(out, start + t, random.choice((-1, 1)) * level * echo_level(t) * 1.3, width * random.uniform(1, 3))
    return drive(out, 1.8)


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

# The more real and louder versions for the boost of the speaker button.
(OUT / "boost").mkdir(exist_ok=True)
save("boost/boom1.wav", blast(1.9, 0.0032, 1.5), 0.95)
save("boost/boom2.wav", blast(2.3, 0.0048, 2.2), 0.95)
save("boost/boom3.wav", blast(1.7, 0.0023, 1.1), 0.95)
save("boost/launch.wav", rise(1.15, 5000, 1500))
save("boost/launch2.wav", rise(1.4, 4200, 1100, 0.45, 0.5, 0.6))
save("boost/sputter.wav", rise(1.05, 4800, 1800, 0.95, 0.4, 0.45))
save("boost/whistle1.wav", rise(1.7, 4500, 2500, 0.3, 0.2, 0.4, screamer(4700, 3200, 0.5), 0.45), 0.6)
save("boost/whistle2.wav", rise(1.7, 4500, 2500, 0.3, 0.2, 0.4, screamer(2900, 2600, 0.5), 0.45), 0.6)
save("boost/streak.wav", rise(0.75, 5000, 900, 0.3, 0.6, 0.25))
save("boost/spiral.wav", rise(2.4, 4000, 1800, 0.4, 0.3, 0.4, screamer(3300, 2700, 0.4, 14.0), 0.6))
save("boost/crackle.wav", crackles(1.3, 75))

save("roar.wav", roar())
