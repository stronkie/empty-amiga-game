"""Stronkie Music Kit - the instrument bank.

Every instrument is made here from scratch (additive synthesis, physical models,
filtered noise), so no samples from other people end up in Mark's games.

Melodic instruments are a one-shot attack (the real start of the sound: a pluck,
a bow, a breath, a hammer) followed by a loop, so a short sample can hold a note
for ever and still sound like an instrument. `cyc` is the length of one wave
cycle in the loop: 32 = middle C (C4) plays at ProTracker C-2, 16 = an octave
higher (bells, glockenspiel), 64 = an octave lower (bass, pads).

Drums are one-shots at a fixed rate; their `note` is the ProTracker note index
they are played at (12 = C-2).

Peak level is always near full scale (8 bits need every bit); loudness is set by
the default volume `vol` and by the mixer (music/smk/mix.py), never by making the
sample quieter.

Created By Mark Stronks, Stronkie Soft (c) 2026
"""
import math
import numpy as np

PAL_CLOCK = 3546895
PERIODS = [856, 808, 762, 720, 678, 640, 604, 570, 538, 508, 480, 453,
           428, 404, 381, 360, 339, 320, 302, 285, 269, 254, 240, 226,
           214, 202, 190, 180, 170, 160, 151, 143, 135, 127, 120, 113]
RATE = {k: PAL_CLOCK / p for k, p in enumerate(PERIODS)}
R8 = RATE[12]     # C-2  8287 Hz
R11 = RATE[19]    # G-2 11745 Hz
R16 = RATE[24]    # C-3 16574 Hz
R22 = RATE[31]    # G-3 22168 Hz (top of the range a 68000 player can play)

_rnd = np.random.RandomState(2026)
LOUD = 19.0      # default volume x loop RMS for melodic instruments (equal loudness)


def norm(x, peak=0.96):
    x = np.asarray(x, float)
    x = x - x.mean() * 0          # keep DC as made (loops need exact cycles)
    m = np.abs(x).max()
    return x / m * peak if m > 0 else x


def lowpass(x, a, passes=1):
    """one-pole low-pass, a in (0,1]: higher = brighter"""
    y = np.asarray(x, float).copy()
    for _ in range(passes):
        v = 0.0
        out = np.empty_like(y)
        for i in range(len(y)):
            v += a * (y[i] - v)
            out[i] = v
        y = out
    return y


def highpass(x, a):
    return np.asarray(x, float) - lowpass(x, a)


def harmonics(n, cyc, amps, ratio=1.0, phases=None):
    """n samples, `cyc` samples a cycle (times ratio), amplitude amps[k-1] of harmonic k"""
    i = np.arange(n)
    x = np.zeros(n)
    for k, a in enumerate(amps, 1):
        if a == 0 or k * ratio >= cyc / 2:
            continue
        ph = 0.0 if phases is None else phases[k - 1]
        x += a * np.sin(2 * np.pi * k * ratio * i / cyc + ph)
    return x


def cycles(cyc, count, amp_fn):
    """build `count` cycles where amp_fn(c) gives the harmonic list for cycle c"""
    return np.concatenate([harmonics(cyc, cyc, amp_fn(c)) for c in range(count)])


def ensemble(cyc, count, amps, detune=1, voices=3):
    """several slightly detuned voices; the loop is `count` cycles so the beating loops cleanly"""
    n = cyc * count
    x = harmonics(n, cyc, amps)
    for v in range(1, voices):
        d = detune * ((v + 1) // 2) * (1 if v % 2 else -1)
        x += 0.8 * harmonics(n, cyc, amps, (count + d) / count)
    return x


class Inst:
    def __init__(self, name, data, vol, loop_start=0, loop_len=0, cyc=0, note=12, kind='melodic', octave=0):
        d = np.clip(np.round(np.asarray(data) * 127), -128, 127).astype(np.int8)
        b = bytearray(d.tobytes())
        if len(b) % 2:
            b.append(0)
        if loop_len == 0:
            b[0:2] = b'\0\0'                  # one-shot: ProTracker repeats the first word
        self.name, self.data, self.vol = name, bytes(b), vol
        self.loop_start, self.loop_len, self.cyc = loop_start, loop_len, cyc
        self.note, self.kind, self.octave = note, kind, octave
        x = np.frombuffer(self.data, np.int8).astype(float) / 128
        seg = x[loop_start:loop_start + loop_len] if loop_len >= 512 else x[:max(64, len(x) // 3)]
        self.rms = float(np.sqrt(np.mean(seg ** 2)) + 1e-6)
        if kind == 'melodic':
            # loudness-matched default volume: every instrument as loud as the others
            self.vol = int(min(64, round(LOUD / self.rms)))

    def __len__(self):
        return len(self.data)


def melodic(name, attack, loop, cyc, vol, octave=0, drive=0.0):
    x = np.concatenate([attack, loop]) if len(attack) else loop
    x = norm(x)
    if drive:
        x = np.tanh(x * (1 + drive)) / np.tanh(1 + drive)
    return Inst(name, x, vol, len(attack), len(loop), cyc, octave=octave)


SMALL = False     # set_small(True): lighter drums for games that must fit 512 KB


def set_small(on=True):
    """512 KB games: drums a fifth lower in sample rate and 25 % shorter (about 40 % less chip RAM)"""
    global SMALL
    SMALL = on
    _cache.clear()


def drum(name, x, vol, note):
    x = np.asarray(x, float)
    if SMALL and note >= 19:
        r = 2 ** (-7 / 12)
        n = int(len(x) * r * 0.75)
        src = np.arange(n) / r
        x = np.interp(src, np.arange(len(x)), lowpass(x, 0.6))
        fade = max(1, n // 6)
        x[-fade:] *= np.linspace(1, 0, fade)
        note -= 7
    return Inst(name, norm(x), vol, cyc=0, note=note, kind='drum')


def _t(dur, rate):
    return np.arange(int(dur * rate)) / rate


# ------------------------------------------------------------------ melodic
def flute():
    """breathy flute / recorder: nearly pure, a chiff of breath at the start"""
    cyc = 32
    amps = [1.0, 0.18, 0.09, 0.03, 0.015]
    att_c = 24
    att = np.concatenate([harmonics(cyc, cyc, [a * (1 + 1.6 * math.exp(-c / 3) * (k > 0)) for k, a in enumerate(amps)])
                          * min(1, 0.35 + c / 8) for c in range(att_c)])
    att += highpass(_rnd.uniform(-1, 1, len(att)), 0.5) * 0.22 * np.exp(-np.arange(len(att)) / 260)
    lc = 48
    loop = harmonics(cyc * lc, cyc, amps)
    br = highpass(_rnd.uniform(-1, 1, cyc * lc), 0.6) * 0.04
    loop = loop + br
    return melodic('flute', att, loop, cyc, 46)


def musicbox():
    """celesta / music box: a bright hammered tine that rings out (loop = a soft pure tail)"""
    cyc = 16
    n = cyc * 220
    i = np.arange(n)
    env = np.exp(-i / n * 4.2)
    x = (np.sin(2 * np.pi * i / cyc) + 0.42 * np.sin(2 * np.pi * i * 3.0 / cyc) * np.exp(-i / n * 7)
         + 0.22 * np.sin(2 * np.pi * i * 4.07 / cyc) * np.exp(-i / n * 12)
         + 0.12 * np.sin(2 * np.pi * i * 6.8 / cyc) * np.exp(-i / n * 22)) * env
    x[:12] += np.linspace(0.5, 0, 12) * np.sign(np.sin(2 * np.pi * np.arange(12) * 9.1 / cyc))
    tail = np.sin(2 * np.pi * np.arange(cyc * 4) / cyc) * env[-1]
    return melodic('musicbox', x, tail, cyc, 50, octave=1)


def glock():
    """glockenspiel: very bright metal bar, longer ring"""
    cyc = 16
    n = cyc * 300
    i = np.arange(n)
    env = np.exp(-i / n * 3.4)
    x = (np.sin(2 * np.pi * i / cyc) + 0.5 * np.sin(2 * np.pi * i * 2.76 / cyc) * np.exp(-i / n * 5)
         + 0.25 * np.sin(2 * np.pi * i * 5.40 / cyc) * np.exp(-i / n * 9)) * env
    tail = np.sin(2 * np.pi * np.arange(cyc * 4) / cyc) * env[-1]
    return melodic('glock', x, tail, cyc, 44, octave=1)


def strings():
    """string section: bowed attack (soft, a little rosin noise), lush detuned loop"""
    cyc = 32
    amps = [1 / k * math.exp(-k / 6.5) for k in range(1, 16)]
    lc = 64
    loop = ensemble(cyc, lc, amps, detune=1, voices=3)
    att_c = 40
    att = np.concatenate([harmonics(cyc, cyc, [a * (0.6 + 0.4 * c / att_c) for a in amps]) * (0.15 + 0.85 * (c / att_c) ** 1.5)
                          for c in range(att_c)]) * 2.2
    att += highpass(_rnd.uniform(-1, 1, len(att)), 0.4) * 0.05
    return melodic('strings', att, loop, cyc, 38, drive=0.6)


def choir():
    """choir 'aah': three formants on an ensemble of voices, a soft swell to start"""
    cyc = 32
    f0 = R8 / cyc
    amps = []
    for k in range(1, 16):
        f = k * f0
        amps.append(1.0 * math.exp(-((f - 760) / 230) ** 2) + 0.55 * math.exp(-((f - 1180) / 260) ** 2)
                    + 0.16 * math.exp(-((f - 2700) / 380) ** 2) + 0.28 / k)
    lc = 64
    loop = ensemble(cyc, lc, amps, detune=1, voices=4)
    att_c = 32
    att = np.concatenate([harmonics(cyc, cyc, amps) * (0.1 + 0.9 * (c / att_c) ** 2) for c in range(att_c)]) * 2.5
    return melodic('choir', att, loop, cyc, 40, drive=1.2)


def horn():
    """French horn / warm brass: round, a short brassy 'blat' at the start"""
    cyc = 32
    def amps(b):
        return [1 / k ** (1.45 - 0.5 * b) for k in range(1, 16)]
    att_c = 14
    att = np.concatenate([harmonics(cyc, cyc, amps(math.exp(-c / 4))) * min(1, 0.3 + c / 5) for c in range(att_c)])
    lc = 64
    loop = harmonics(cyc * lc, cyc, amps(0)) + 0.85 * harmonics(cyc * lc, cyc, amps(0), (lc + 1) / lc)
    return melodic('horn', att, loop, cyc, 44)


def brass():
    """bright brass section (fanfares, big chorus)"""
    cyc = 32
    amps = [1 / k * (1 if k < 7 else 0.7) for k in range(1, 16)]
    att_c = 10
    att = np.concatenate([harmonics(cyc, cyc, [a * (0.5 + 0.5 * c / att_c) for a in amps]) for c in range(att_c)])
    lc = 64
    loop = harmonics(cyc * lc, cyc, amps) + 0.9 * harmonics(cyc * lc, cyc, amps, (lc + 1) / lc)
    return melodic('brass', att, loop, cyc, 42)


def epiano():
    """electric piano (tine): bell-like attack, warm round tail"""
    cyc = 32
    att_c = 90
    i = np.arange(cyc * att_c)
    n = len(i)
    x = (np.sin(2 * np.pi * i / cyc + 1.2 * np.exp(-i / n * 8) * np.sin(2 * np.pi * i * 1 / cyc))
         * np.exp(-i / n * 1.6)
         + 0.25 * np.sin(2 * np.pi * i * 7 / cyc) * np.exp(-i / n * 30))
    tail = np.sin(2 * np.pi * np.arange(cyc * 2) / cyc) * math.exp(-1.6) + 0.0
    return melodic('epiano', x, tail, cyc, 46)


def harp():
    """harp: plucked string (Karplus-Strong), loops its last cycle"""
    cyc = 32
    att_c = 60
    buf = lowpass(_rnd.uniform(-1, 1, cyc), 0.55)
    out = []
    for c in range(att_c + 1):
        out.append(buf.copy())
        buf = 0.5 * (buf + np.roll(buf, -1)) * 0.996
    x = np.concatenate(out)
    x -= x.mean()
    return melodic('harp', x[:-cyc], x[-cyc:], cyc, 48)


def pizz():
    """pizzicato strings: short plucked section"""
    cyc = 32
    att_c = 26
    out = []
    for v in range(3):
        buf = lowpass(_rnd.uniform(-1, 1, cyc + v), 0.5)
        seg = []
        for c in range(att_c * cyc // (cyc + v) + 2):
            seg.append(buf.copy())
            buf = 0.5 * (buf + np.roll(buf, -1)) * 0.975
        out.append(np.concatenate(seg)[:att_c * cyc])
    x = sum(out)
    x -= x.mean()
    tail = np.zeros(cyc * 2)
    return melodic('pizz', x, tail, cyc, 48)


def bass():
    """upright / finger bass: a thumb pluck, then a round tone (clean low end, no mud)"""
    cyc = 64
    att_c = 16
    def amps(b):
        return [1.0, 0.32 + 0.3 * b, 0.14 + 0.35 * b, 0.06 + 0.3 * b, 0.25 * b, 0.15 * b, 0.1 * b]
    att = np.concatenate([harmonics(cyc, cyc, amps(math.exp(-c / 3))) for c in range(att_c)])
    att[:24] += _rnd.uniform(-0.4, 0.4, 24) * np.linspace(1, 0, 24)
    loop = harmonics(cyc * 2, cyc, amps(0))
    return melodic('bass', att, loop, cyc, 46)


def slapbass():
    """bright slap / synth bass for the driving parts"""
    cyc = 64
    att_c = 10
    att = np.concatenate([harmonics(cyc, cyc, [1 / k * (math.exp(-c / 2.5) if k > 2 else 1) for k in range(1, 20)])
                          for c in range(att_c)])
    loop = harmonics(cyc * 2, cyc, [1.0, 0.5, 0.25, 0.1])
    return melodic('slapbass', att, loop, cyc, 52)


def pad():
    """warm synth pad (soft saw ensemble with a slow swell)"""
    cyc = 32
    amps = [1 / k * math.exp(-k / 4) for k in range(1, 16)]
    lc = 64
    loop = ensemble(cyc, lc, amps, detune=2, voices=3)
    att_c = 48
    att = np.concatenate([harmonics(cyc, cyc, amps) * (c / att_c) ** 2 for c in range(att_c)]) * 2.2
    return melodic('pad', att, loop, cyc, 34, drive=0.6)


def tubular():
    """church / tubular bell: deep inharmonic strike"""
    cyc = 32
    n = cyc * 260
    i = np.arange(n)
    env = np.exp(-i / n * 3.0)
    x = (np.sin(2 * np.pi * i / cyc) + 0.6 * np.sin(2 * np.pi * i * 2.0 / cyc) * np.exp(-i / n * 2)
         + 0.45 * np.sin(2 * np.pi * i * 3.01 / cyc) * np.exp(-i / n * 4)
         + 0.3 * np.sin(2 * np.pi * i * 4.17 / cyc) * np.exp(-i / n * 6)
         + 0.4 * np.sin(2 * np.pi * i * 0.5 / cyc) * np.exp(-i / n * 2)) * env
    tail = np.sin(2 * np.pi * np.arange(cyc * 2) / cyc) * env[-1]
    return melodic('tubular', x, tail, cyc, 46)


def pwm():
    """pulse lead with a sweeping width (the classic Amiga lead)"""
    cyc, lc = 32, 64
    x = np.zeros(cyc * lc)
    for c in range(lc):
        d = 0.14 + 0.34 * (0.5 - 0.5 * math.cos(2 * math.pi * c / lc))
        amps = [2 / (math.pi * k) * math.sin(math.pi * k * d) * math.exp(-k / 10) for k in range(1, 16)]
        ph = [math.pi / 2 - math.pi * k * d for k in range(1, 16)]
        seg = harmonics(cyc, cyc, amps, phases=ph)
        x[c * cyc:(c + 1) * cyc] = seg - seg.mean()
    return melodic('pwm', np.zeros(0), x, cyc, 40)


# ------------------------------------------------------------------ drums
def kick():
    t = _t(0.24, R11)
    f = 48 + 120 * np.exp(-t * 30)
    x = np.sin(2 * np.pi * np.cumsum(f) / R11) * np.exp(-t * 11)
    x[:40] += highpass(_rnd.uniform(-1, 1, 40), 0.5) * np.linspace(0.5, 0, 40)
    return drum('kick', np.tanh(x * 1.5), 50, 19)


def snare():
    t = _t(0.2, R16)
    n = len(t)
    nz = highpass(_rnd.uniform(-1, 1, n), 0.25)
    body = np.sin(2 * np.pi * np.cumsum(190 + 40 * np.exp(-t * 60)) / R16) * np.exp(-t * 28)
    return drum('snare', nz * np.exp(-t * 15) * 0.9 + body * 0.75, 48, 24)


def brush():
    """brushed snare: soft swish, for the gentle parts"""
    t = _t(0.18, R16)
    n = len(t)
    nz = lowpass(highpass(_rnd.uniform(-1, 1, n), 0.3), 0.6)
    env = np.minimum(1, t * 120) * np.exp(-t * 14)
    return drum('brush', nz * env, 40, 24)


def hat():
    t = _t(0.05, R22)
    n = len(t)
    x = highpass(_rnd.uniform(-1, 1, n), 0.6)
    m = sum(np.sign(np.sin(2 * np.pi * f * t)) for f in (3400, 4700, 6100, 7300)) / 4
    return drum('hat', (x * 0.8 + m * 0.35) * np.exp(-t * 75), 26, 31)


def ohat():
    t = _t(0.2, R22)
    n = len(t)
    x = highpass(_rnd.uniform(-1, 1, n), 0.6)
    m = sum(np.sign(np.sin(2 * np.pi * f * t)) for f in (3400, 4700, 6100, 7300)) / 4
    return drum('ohat', (x * 0.8 + m * 0.35) * np.exp(-t * 14), 24, 31)


def shaker():
    t = _t(0.09, R22)
    n = len(t)
    x = highpass(_rnd.uniform(-1, 1, n), 0.7)
    env = np.minimum(1, t * 90) * np.exp(-t * 40)
    return drum('shaker', x * env, 24, 31)


def sleigh():
    """sleigh bells: a cluster of little bells shaken (a few random bursts)"""
    t = _t(0.26, R22)
    n = len(t)
    x = np.zeros(n)
    for b in range(9):
        f = _rnd.uniform(3800, 8200)
        st = int(_rnd.uniform(0, 0.05) * R22)
        tt = t[:n - st]
        x[st:] += np.sin(2 * np.pi * f * tt + _rnd.uniform(0, 6)) * np.exp(-tt * _rnd.uniform(14, 26))
    x += highpass(_rnd.uniform(-1, 1, n), 0.7) * 0.4 * np.exp(-t * 30)
    am = 0.6 + 0.4 * np.abs(np.sin(2 * np.pi * 18 * t))
    return drum('sleigh', x * am * np.minimum(1, t * 300), 34, 31)


def crash():
    t = _t(0.7, R16)
    n = len(t)
    x = highpass(_rnd.uniform(-1, 1, n), 0.4)
    m = sum(np.sign(np.sin(2 * np.pi * f * t + _rnd.uniform(0, 6))) for f in (2900, 3700, 4900, 5600)) / 4
    cy = (x * 0.75 + m * 0.3) * (np.exp(-t * 4.5) * 0.9 + 0.1 * np.exp(-t * 40))
    k = np.zeros(n)                  # a kick under it: a crash always lands on beat 1
    kt = t[:int(0.18 * R16)]
    k[:len(kt)] = np.sin(2 * np.pi * np.cumsum(48 + 120 * np.exp(-kt * 30)) / R16) * np.exp(-kt * 13)
    return drum('crash', cy * 0.6 + k * 0.85, 46, 24)


def tom():
    t = _t(0.26, R11)
    f = 130 + 70 * np.exp(-t * 18)
    x = np.sin(2 * np.pi * np.cumsum(f) / R11) * np.exp(-t * 10)
    x[:30] += _rnd.uniform(-0.4, 0.4, 30) * np.linspace(1, 0, 30)
    return drum('tom', x, 50, 19)


def timpani():
    t = _t(0.6, R8)
    x = (np.sin(2 * np.pi * 98 * t) + 0.5 * np.sin(2 * np.pi * 98 * 1.5 * t) * np.exp(-t * 6)
         + 0.3 * np.sin(2 * np.pi * 98 * 1.98 * t) * np.exp(-t * 4)) * np.exp(-t * 4.5)
    x[:50] += _rnd.uniform(-0.5, 0.5, 50) * np.linspace(1, 0, 50)
    return drum('timpani', x, 54, 12)


def orchhit():
    t = _t(0.36, R11)
    n = len(t)
    x = np.zeros(n)
    for f in (110, 220, 261.6, 329.6, 440, 523.3):
        for d in (0.996, 1.004):
            x += (2 * ((f * d * t) % 1.0) - 1) / 6
    x = lowpass(x, 0.4) * np.exp(-t * 6)
    x += np.sin(2 * np.pi * 70 * t) * np.exp(-t * 9) * 0.9
    return drum('orch', np.tanh(x * 1.3), 54, 19)


def clap():
    t = _t(0.16, R16)
    n = len(t)
    nz = highpass(_rnd.uniform(-1, 1, n), 0.35)
    env = np.zeros(n)
    for k in range(3):
        st = int(k * 0.011 * R16)
        env[st:] += np.exp(-t[:n - st] * (60 if k < 2 else 18))
    return drum('clap', nz * env, 44, 24)


ALL = {
    'flute': flute, 'musicbox': musicbox, 'glock': glock, 'strings': strings, 'choir': choir,
    'horn': horn, 'brass': brass, 'epiano': epiano, 'harp': harp, 'pizz': pizz, 'bass': bass,
    'slapbass': slapbass, 'pad': pad, 'tubular': tubular, 'pwm': pwm,
    'kick': kick, 'snare': snare, 'brush': brush, 'hat': hat, 'ohat': ohat, 'shaker': shaker,
    'sleigh': sleigh, 'crash': crash, 'tom': tom, 'timpani': timpani, 'orch': orchhit, 'clap': clap,
}

_cache = {}


def get(name):
    if name not in _cache:
        _cache[name] = ALL[name]()
    return _cache[name]


def bank(names):
    """the instruments for a game, in this order (sample 1, 2, ...); max 31"""
    assert len(names) <= 31
    return [get(n) for n in names]
