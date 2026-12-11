"""Stronkie Music Kit - plays a module like the Amiga does (for previews and checks).

Emulates the SMK player (music/player/smk_player.s) tick by tick and Paula's four
8-bit channels with hard stereo (0 + 3 left, 1 + 2 right), the A500's fixed
low-pass and the switchable "LED" filter (E00 on / E01 off). Output is float stereo
where 1.0 = Paula at full volume on both channels of a side.

  render(module_bytes, seconds=None, master=64, loops=1) -> (stereo array, rate)
Created By Mark Stronks, Stronkie Soft (c) 2026
"""
import numpy as np
from scipy.signal import butter, lfilter

PAL_CLOCK = 3546895
PERIODS = [856, 808, 762, 720, 678, 640, 604, 570, 538, 508, 480, 453,
           428, 404, 381, 360, 339, 320, 302, 285, 269, 254, 240, 226,
           214, 202, 190, 180, 170, 160, 151, 143, 135, 127, 120, 113]
VIBTAB = [0, 24, 49, 74, 97, 120, 141, 161, 180, 197, 212, 224, 235, 244, 250, 253,
          255, 253, 250, 244, 235, 224, 212, 197, 180, 161, 141, 120, 97, 74, 49, 24]
RATE = 44100


class Chan:
    def __init__(self):
        self.data = None       # int8 numpy array of the whole sample
        self.start = 0         # byte offset where playback starts
        self.length = 0        # bytes to play first
        self.ls = 0
        self.ll = 0
        self.pos = 0.0
        self.playing = False
        self.vol = 0
        self.per = 0
        self.hwper = 0
        self.tpt = 0
        self.tps = 0
        self.vibpos = 0
        self.vibcmd = 0
        self.cmd = 0
        self.smp = 0
        self.nper = 0
        self.dly = 0
        self.offs = 0
        self.inst = None


def parse(mod):
    samples = []
    off = 20
    for i in range(31):
        o = off + i * 30
        ln = int.from_bytes(mod[o + 22:o + 24], 'big') * 2
        vol = mod[o + 25]
        ls = int.from_bytes(mod[o + 26:o + 28], 'big') * 2
        ll = int.from_bytes(mod[o + 28:o + 30], 'big') * 2
        samples.append([ln, vol, ls, ll])
    songlen = mod[950]
    order = list(mod[952:952 + 128])
    npat = max(order[:128]) + 1
    pats = mod[1084:1084 + npat * 1024]
    p = 1084 + npat * 1024
    for s in samples:
        s.append(np.frombuffer(mod[p:p + s[0]], dtype=np.int8).astype(np.float32))
        p += s[0]
    return samples, songlen, order, pats


def render(mod, seconds=None, master=64, loops=1, rate=RATE):
    samples, songlen, order, pats = parse(mod)
    ch = [Chan() for _ in range(4)]
    speed, bpm, count = 6, 125, 5
    pos, row = 0, 0
    filt_on = True
    out_l, out_r = [], []
    filt_marks = []           # (sample index, on)
    total = 0
    limit = int(seconds * rate) if seconds else None
    wraps = 0
    visited = set()
    tick_acc = 0.0
    master_v = master

    def trigger(c):
        c.pos = float(c.start)
        c.playing = True

    def mix_tick(n):
        L = np.zeros(n, np.float32)
        Rr = np.zeros(n, np.float32)
        for k, c in enumerate(ch):
            if not c.playing or c.data is None or c.hwper <= 0:
                continue
            per = max(113, c.hwper)
            inc = PAL_CLOCK / per / rate
            idx = c.pos + inc * np.arange(n)
            end = c.start + c.length
            if c.ll > 2:
                over = idx >= end
                if over.any():
                    idx = np.where(over, c.ls + np.mod(idx - end, c.ll), idx)
                c.pos = idx[-1] + inc
                if c.pos >= end:
                    c.pos = c.ls + np.mod(c.pos - end, c.ll)
                    c.start, c.length = c.ls, c.ll
                    idx = idx  # values already wrapped
            else:
                valid = idx < end
                idx = np.where(valid, idx, 0)
                c.pos = c.pos + inc * n
                if not valid.any():
                    c.playing = False
                    continue
            v = c.data[np.clip(idx.astype(np.int64), 0, len(c.data) - 1)]
            if c.ll <= 2:
                v = np.where(valid, v, 0)
            vol = (c.vol * master_v // 64) / 64.0
            s = v * (vol / 128.0 / 2)
            if k in (0, 3):
                L += s
            else:
                Rr += s
        return L, Rr

    while True:
        # ---------------------------------------------------------- one tick
        count += 1
        if count >= speed:
            count = 0
            pat = order[pos]
            base = pat * 1024 + row * 16
            brk, brow, jump = False, 0, None
            for k, c in enumerate(ch):
                b = pats[base + k * 4: base + k * 4 + 4]
                smp = (b[0] & 0xf0) | (b[2] >> 4)
                per = ((b[0] & 0x0f) << 8) | b[1]
                eff = b[2] & 0x0f
                par = b[3]
                c.cmd = (eff << 8) | par
                if smp:
                    s = samples[smp - 1]
                    c.inst = s
                    c.data = s[4]
                    c.vol = s[1]
                    c.base_len = s[0] if s[3] <= 2 else s[2] + s[3]
                    c.ls, c.ll = s[2], (s[3] if s[3] > 2 else 0)
                c.dly = 0
                if per:
                    if eff in (3, 5):
                        c.tpt = per
                    else:
                        start, length = 0, getattr(c, 'base_len', 0)
                        if eff == 9:
                            if par:
                                c.offs = par
                            o = c.offs * 256
                            if o >= length:
                                o = length - 2
                            start, length = o, length - o
                        c.start, c.length = start, length
                        if eff == 0xE and (par >> 4) == 0xD and (par & 0xf):
                            c.dly = par & 0xf
                            c.nper = per
                        else:
                            c.per = per
                            c.hwper = per
                            c.vibpos = 0
                            trigger(c)
                if eff == 0xC:
                    c.vol = min(64, par)
                elif eff == 0xF and par:
                    if par < 32:
                        speed = par
                    else:
                        bpm = par
                elif eff == 3 and par:
                    c.tps = par
                elif eff == 4:
                    if par & 0x0f:
                        c.vibcmd = (c.vibcmd & 0xf0) | (par & 0x0f)
                    if par & 0xf0:
                        c.vibcmd = (c.vibcmd & 0x0f) | (par & 0xf0)
                elif eff == 0xD:
                    brk, brow = True, (par >> 4) * 10 + (par & 0xf)
                elif eff == 0xB:
                    jump = par
                    brk, brow = True, 0
                elif eff == 0xE:
                    x, y = par >> 4, par & 0xf
                    if x == 0:
                        filt_on = (y == 0)
                        filt_marks.append((total, filt_on))
                    elif x == 1:
                        c.per = max(113, c.per - y)
                    elif x == 2:
                        c.per = min(856, c.per + y)
                    elif x == 0xA:
                        c.vol = min(64, c.vol + y)
                    elif x == 0xB:
                        c.vol = max(0, c.vol - y)
                c.hwper = c.per
            # next row
            key = (pos, row)
            if brk:
                if jump is not None:
                    newpos = jump
                else:
                    newpos = pos + 1
                row = brow
                if jump is not None or newpos >= songlen:
                    wraps += 1
                    if newpos >= songlen:
                        newpos = 0
                pos = newpos
            else:
                row += 1
                if row >= 64:
                    row = 0
                    pos += 1
                    if pos >= songlen:
                        pos = 0
                        wraps += 1
            if wraps >= loops and not limit:
                done_after_tick = True
            else:
                done_after_tick = False
        else:
            done_after_tick = False
            for k, c in enumerate(ch):
                eff, par = c.cmd >> 8, c.cmd & 0xff
                if eff == 0xE:
                    x, y = par >> 4, par & 0xf
                    if x == 9 and y and count % y == 0:
                        trigger(c)
                    elif x == 0xC and count == y:
                        c.vol = 0
                    elif x == 0xD and c.dly and count == c.dly:
                        c.dly = 0
                        c.per = c.nper
                        c.hwper = c.per
                        c.vibpos = 0
                        trigger(c)
                    c.hwper = c.per
                    continue
                if not c.per:
                    continue
                if eff == 0 and par:
                    m = count % 3
                    if m == 0:
                        c.hwper = c.per
                    else:
                        add = (par >> 4) if m == 1 else (par & 0xf)
                        i = 0
                        while i < 35 and PERIODS[i] > c.per:
                            i += 1
                        c.hwper = PERIODS[min(35, i + add)]
                elif eff == 1:
                    c.per = max(113, c.per - par)
                    c.hwper = c.per
                elif eff == 2:
                    c.per = min(856, c.per + par)
                    c.hwper = c.per
                elif eff in (3, 5, 4, 6):
                    if eff in (3, 5) and c.tpt:
                        if c.per > c.tpt:
                            c.per = max(c.tpt, c.per - c.tps)
                        elif c.per < c.tpt:
                            c.per = min(c.tpt, c.per + c.tps)
                    c.hwper = c.per
                    if eff in (4, 6):
                        d = VIBTAB[c.vibpos & 31] * (c.vibcmd & 0xf) >> 7
                        if c.vibpos & 32:
                            d = -d
                        c.hwper = c.per + d
                        c.vibpos = (c.vibpos + (c.vibcmd >> 4)) & 63
                    if eff in (5, 6):
                        _volslide(c, par)
                elif eff == 0xA:
                    _volslide(c, par)
                    c.hwper = c.per
                else:
                    c.hwper = c.per
        n = int(tick_acc + rate * 2.5 / bpm) - int(tick_acc)
        tick_acc += rate * 2.5 / bpm
        L, Rr = mix_tick(n)
        out_l.append(L)
        out_r.append(Rr)
        total += n
        if limit and total >= limit:
            break
        if done_after_tick:
            break
        if total > rate * 900:
            break
    L = np.concatenate(out_l)
    Rr = np.concatenate(out_r)
    st = np.stack([L, Rr], 1)
    return amiga_filters(st, filt_marks, rate), rate


def _volslide(c, par):
    if par >> 4:
        c.vol = min(64, c.vol + (par >> 4))
    else:
        c.vol = max(0, c.vol - (par & 0xf))


def amiga_filters(st, marks, rate):
    """A500: fixed 1-pole low-pass ~4.4 kHz always, LED 2-pole Butterworth 3.3 kHz when on"""
    b1, a1 = butter(1, 4420 / (rate / 2))
    st = lfilter(b1, a1, st, axis=0)
    b2, a2 = butter(2, 3275 / (rate / 2))
    led = lfilter(b2, a2, st, axis=0)
    on = np.ones(len(st), bool)           # Kickstart leaves the filter on
    cur = True
    last = 0
    for i, v in marks:
        on[last:i] = cur
        cur, last = v, i
    on[last:] = cur
    return np.where(on[:, None], led, st).astype(np.float32)


def write_wav(path, st, rate, gain=1.0):
    import wave
    x = np.clip(st * gain, -1, 1)
    w = wave.open(path, 'wb')
    w.setnchannels(2)
    w.setsampwidth(2)
    w.setframerate(rate)
    w.writeframes((x * 32767).astype('<i2').tobytes())
    w.close()
