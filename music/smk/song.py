"""Stronkie Music Kit - the composer: turns a song description into a ProTracker module.

A song is a list of parts (intro, verse, chorus, bridge, ...). Each part has its own
melody, chords, instruments, drum style, bass style, a second voice and a dynamic
level, so a song can build up, breathe and come back bigger. The kit adds the
"musician" on top: accents, louder downbeats, softer phrase ends, delayed vibrato on
long notes, soft releases, swelling pads, drum fills, crashes on new parts, echo and
harmony voices, a key change, and an intro that only plays once (the loop jumps
back to the first real part).

Channels (Amiga stereo: 0 + 3 left, 1 + 2 right):
  0 lead (left)   1 second voice (right, games borrow it for sound effects)
  2 drums (right) 3 bass (left)
The mixer (mix.py) balances left / right and sets the master volume afterwards.

Melody text: "D4:4 B4:4 -:8" = note:length in rows (4 rows a beat), '-' is a rest,
'~' ties the previous note on.
Created By Mark Stronks, Stronkie Soft (c) 2026
"""
import math
from . import instruments as I

NAMES = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B']
FLAT = {'Db': 'C#', 'Eb': 'D#', 'Gb': 'F#', 'Ab': 'G#', 'Bb': 'A#'}
CHORDS = {'': (0, 4, 7), 'm': (0, 3, 7), '7': (0, 4, 7, 10), 'dim': (0, 3, 6), 'm7': (0, 3, 7, 10),
          'maj7': (0, 4, 7, 11), 'sus': (0, 5, 7), 'sus4': (0, 5, 7), '6': (0, 4, 7, 9), 'add9': (0, 4, 7, 14),
          'aug': (0, 4, 8), 'm6': (0, 3, 7, 9), '9': (0, 4, 7, 10, 14)}

SUSTAINED = {'flute', 'strings', 'choir', 'horn', 'brass', 'pad', 'pwm'}
VIB = {'flute': 0x52, 'strings': 0x42, 'choir': 0x42, 'horn': 0x43, 'brass': 0x43, 'pwm': 0x44, 'pad': 0x32}


def midi(n):
    nm, octv = n[:-1], int(n[-1])
    return 12 * (octv + 1) + NAMES.index(FLAT.get(nm, nm))


def M(s):
    """melody text -> [(midi or None, rows)]"""
    out = []
    for tok in s.split():
        n, l = tok.split(':')
        l = int(l)
        if n == '~' and out:
            out[-1] = (out[-1][0], out[-1][1] + l)
        else:
            out.append((None if n == '-' else midi(n), l))
    return out


def chord(sym, tr=0):
    """'G', 'Am', 'D7', 'C/E' -> (root pitch class, intervals, bass pitch class)"""
    sym, _, slash = sym.partition('/')
    root = sym[0]
    rest = sym[1:]
    if rest[:1] in ('#', 'b'):
        root += rest[0]
        rest = rest[1:]
    r = (NAMES.index(FLAT.get(root, root)) + tr) % 12
    b = r if not slash else (NAMES.index(FLAT.get(slash, slash)) + tr) % 12
    return r, CHORDS[rest], b


def note_index(m, inst):
    """midi note -> ProTracker note index 0..35 for this instrument (folded into range)"""
    cyc = inst.cyc or 32
    shift = int(round(math.log2(cyc / 32))) * 12
    idx = m - 48 + shift
    while idx < 0:
        idx += 12
    while idx > 35:
        idx -= 12
    return idx


# drum letters: instrument, velocity (0..1 of the instrument's volume), note override
DRUMKIT = {
    'k': ('kick', 1.0), 'K': ('kick', 1.15),
    's': ('snare', 1.0), 'S': ('snare', 1.2), 'r': ('snare', 0.5), 'g': ('snare', 0.32),
    'b': ('brush', 1.0), 'B': ('brush', 1.25), 'w': ('brush', 0.6),
    'h': ('hat', 0.9), 'H': ('hat', 1.25), 'o': ('ohat', 1.0),
    'z': ('shaker', 1.0), 'Z': ('shaker', 1.3),
    'j': ('sleigh', 1.0), 'J': ('sleigh', 1.35),
    'c': ('crash', 1.0), 'C': ('crash', 1.0),
    't': ('tom', 1.0, 26), 'm': ('tom', 1.0, 22), 'l': ('tom', 1.05, 18), 'f': ('tom', 1.1, 14),
    'p': ('timpani', 1.0), 'P': ('timpani', 1.2, 17),
    'x': ('orch', 1.0), 'X': ('orch', 1.0, 15), 'q': ('clap', 1.0),
}

# drum styles: (bars played in turn, fill bar); 16 steps = a 4/4 bar, 12 = 3/4
DRUMS = {
    'none':     (['................'], '................'),
    'sleigh':   (['j.j.j.j.j.j.j.j.', 'j.j.j.j.j.jjJ.j.'], 'j.j.j.j.jjjjJJJJ'),
    'sleigh4':  (['J...j...J...j...'], 'J...j...JjJjJJJJ'),
    'brushes':  (['k.w.B.w.k.w.B.ww', 'k.w.B.w.k.k.B.w.'], 'k.w.B.w.BwBwBBBB'),
    'jingle':   (['k.j.S.j.k.j.S.j.', 'k.j.S.j.k.k.S.jJ'], 'k.j.S.j.SrSrttmm'),
    'swing':    (['k..jS..jk..jS..j', 'k..jS..jk.kjS..J'], 'k..jS..jSrSrtmlf'),
    'pop':      (['k.h.S.h.k.h.S.h.', 'k.h.S.h.k.kHS.ho'], 'k.h.S.h.SrSrttmf'),
    'rock':     (['k.H.S.H.k.HkS.Ho', 'k.H.S.HkkkH.S.Ho'], 'S.SSttttmmmmffSS'),
    'drive':    (['k.hhS.hhk.hhS.hh', 'kkhhS.hhk.hhS.Sg'], 'SrSrSSttmmllffSS'),
    'boss':     (['x.k.S.k.k.k.S.gg', 'k.k.S.k.kxS.S.gg'], 'SSSSttttmmmmffff'),
    'march':    (['k...S...k...S.rr', 'k...S...k.k.S.rr'], 'S.rrS.rrSSSStmlf'),
    'half':     (['k.......S.......', 'k.......S...k...'], 'k.......SrSrSSSS'),
    'tick':     (['h...h...h...h...'], 'h...h...h.h.SrSr'),
    'waltz':    (['k...h.S.h.S.', 'k...h.S.h.SS'], 'k...S.SSttmf'),
    'waltz2':   (['k.h.S.h.S.h.', 'k.h.S.hkS.ho'], 'SrSrttmmllff'),
    'jwaltz':   (['k...j.j.j.j.', 'k...j.j.jjJ.'], 'k...JJJJjjjj'),
    'bwaltz':   (['k...w.B.w.B.', 'k...w.B.w.Bw'], 'k...B.BBwwBB'),
    'tick3':    (['h...h...h...'], 'h...h...SrSr'),
    'carol':    (['k.h.H.k.H.h.', 'k.h.H.k.S.hh'], 'SrSrSSttmmff'),
    'carol2':   (['k.hHS.k.hHS.', 'k.hHS.kkhHSS'], 'SSSSttmmllff'),
    'roll':     (['p...............'], 'pppppppppppppppp'),
}

# where a 16-step bar puts its weight: downbeat, beats, 8ths, 16ths
def beat_weight(step, rows_per_beat=4):
    if step == 0:
        return 1.0
    if step % rows_per_beat == 0:
        return 0.92 if (step // rows_per_beat) % 2 == 0 else 0.9
    if step % (rows_per_beat // 2 or 1) == 0:
        return 0.8
    return 0.7


class Part:
    def __init__(self, bars=None, **kw):
        self.kw = kw
        self.kw['bars'] = bars

    def __getitem__(self, k):
        return self.kw[k]

    def get(self, k, d=None):
        return self.kw.get(k, d)


def P(bars=None, **kw):
    return Part(bars, **kw)


class Song:
    """Song(name, bank, bpm=125, speed=6, bar=16): `bank` = list of instrument names
    (the game's sample bank, shared by all songs). loop=False plays once (a jingle).
    filter=True turns the Amiga low-pass filter on (soft, warm), False = off (bright)."""

    def __init__(self, name, bank, bpm=125, speed=6, bar=16, loop=True, filter=True, rows_per_beat=4, channels=4):
        self.name, self.bank = name, list(bank)
        self.inst = {n: I.get(n) for n in self.bank}
        self.sn = {n: i + 1 for i, n in enumerate(self.bank)}
        self.bpm, self.speed, self.bar, self.loop, self.filter = bpm, speed, bar, loop, filter
        self.rpb = rows_per_beat
        # channels=2: for games whose effects need channels 2 + 3 all the time: the lead on
        # channel 0 (left) and bass + drums on channel 1 (right), the classic "boom-chick":
        # the bass is the kick, snares and crashes win over the bass, hats fill the gaps.
        # channels=3: lead, voice and bass + drums on channel 2; channel 3 stays free for effects
        self.channels = channels
        self.gain = [1.0, 1.0, 1.0, 1.0]      # set by the mixer (balance)
        self.parts = []
        self.loop_part = 0
        self.master = 64                       # set by the mixer (loudness)

    # ---------------------------------------------------------------- input
    def add(self, part, loop_here=False):
        if loop_here:
            self.loop_part = len(self.parts)
        self.parts.append(part)
        return self

    # ---------------------------------------------------------------- build
    def build(self):
        bar = self.bar
        self.part_rows = []
        rows = []
        for pi, p in enumerate(self.parts):
            chords = p.get('chords')
            nb = p['bars'] or len(chords)
            per_pat = bar * (64 // bar)
            total = nb * bar
            R = [[None] * 4 for _ in range(total)]
            lv, lv2 = p.get('level', 1.0), p.get('grow', p.get('level', 1.0))
            self._lvf = lambda r, lv=lv, lv2=lv2, total=total: lv + (lv2 - lv) * (r / max(1, total - 1))
            self._lead(p, R, nb)
            self._voice(p, R, nb)
            self._bass(p, R, nb)
            self._drums(p, R, nb, pi)
            if self.channels == 2:
                R = [self._merge2(row) for row in R]
            elif self.channels == 3:
                R = [self._merge3(row) for row in R]
            # every part starts on a new pattern (so the loop can jump to it)
            pad = (-total) % per_pat
            self.part_rows.append((len(rows), total, pad))
            rows += R
            if pad:
                rows.append('BREAK')
                rows += [None] * (pad - 1)
        self.rows = rows
        return self

    def _merge2(self, row):
        lead, voice, drum, bass = row
        loud = drum is not None and drum.get('i') in ('snare', 'clap', 'crash', 'orch', 'brush', 'timpani')
        if loud:
            combo = drum
        elif bass is not None and bass.get('i'):
            combo = bass
        elif drum is not None and drum.get('i'):
            combo = drum
        else:
            combo = bass
        return [lead, combo, None, None]

    def _merge3(self, row):
        # channels=3: for games whose effects need channel 3 all the time: lead (0), the
        # harmony / arpeggio voice (1) and bass + drums merged on channel 2 (the boom-chick of _merge2)
        lead, voice, drum, bass = row
        return [lead, voice, self._merge2(row)[1], None]

    def _vol(self, inst, frac, r=0):
        """volume for an instrument: its loudness-matched default x the musician's touch x the part's level"""
        return max(0, min(64, int(round(self.inst[inst].vol * frac * self._lvf(r)))))

    def _cell(self, inst=None, m=None, vol=None, eff=0, par=0, drum_note=None):
        c = {'i': inst, 'n': None, 'v': vol, 'e': eff, 'p': par}
        if inst is not None:
            ins = self.inst[inst]
            c['n'] = drum_note if drum_note is not None else (ins.note if ins.kind == 'drum' else note_index(m, ins))
        return c

    def _lead(self, p, R, nb):
        mel = p.get('melody')
        if not mel:
            return
        inst = p.get('lead', 'flute')
        tr = p.get('tr', 0) + p.get('lead_oct', 0) * 12
        total = len(R)
        pos = p.get('pickup', 0)
        self._notes = []
        stacc = p.get('staccato', False)
        for k, (m, ln) in enumerate(mel):
            if pos >= total:
                break
            if m is None:
                if R[pos][0] is None:
                    R[pos][0] = self._cell(eff=0xC, par=0)
                self._notes.append((pos, None, ln))
                pos += ln
                continue
            m += tr
            step = pos % self.bar
            w = beat_weight(step, self.rpb)
            nxt = mel[k + 1] if k + 1 < len(mel) else (None, 0)
            phrase_end = nxt[0] is None or ln >= 2 * self.rpb
            frac = (0.82 + 0.18 * w) * (0.92 if phrase_end and ln < self.rpb else 1.0)
            R[pos][0] = self._cell(inst, m, self._vol(inst, frac, pos), 0xC, None)
            self._notes.append((pos, m, ln))
            if inst in SUSTAINED:
                # delayed vibrato on long notes, a soft release before a rest
                for q in range(1, ln):
                    if pos + q >= total:
                        break
                    if ln >= 2 * self.rpb and q >= self.rpb // 2 + 1:
                        R[pos + q][0] = self._cell(eff=0x4, par=VIB.get(inst, 0x42))
                end = pos + ln - 1
                if (stacc or nxt[0] is None) and end < total and end > pos:
                    R[end][0] = self._cell(eff=0xA, par=0x08 if stacc else 0x04)
            pos += ln

    def _voice(self, p, R, nb):
        mode = p.get('voice', 'none')
        if mode == 'none':
            return
        total = len(R)
        tr = p.get('tr', 0)
        vinst = p.get('vinst')
        chords = p.get('chords')
        bar = self.bar
        if mode == 'echo':
            d = p.get('delay', 3)
            amt = p.get('echo_vol', 0.55)
            for r in range(total):
                c = R[r][0]
                if c is None or r + d >= total:
                    continue
                cc = dict(c)
                if cc['v'] is not None:
                    cc['v'] = int(cc['v'] * amt)
                if cc['e'] == 0x4:
                    cc['e'], cc['p'] = 0, 0
                if R[r + d][1] is None:
                    R[r + d][1] = cc
            return
        if mode == 'counter':
            line = p.get('counter')
            pos = 0
            vi = vinst or 'strings'
            for m, ln in line:
                if pos >= total:
                    break
                if m is None:
                    R[pos][1] = self._cell(eff=0xC, par=0)
                else:
                    w = beat_weight(pos % bar, self.rpb)
                    R[pos][1] = self._cell(vi, m + tr, self._vol(vi, 0.8 * (0.85 + 0.15 * w), pos), 0xC)
                    if vi in SUSTAINED and ln >= 2 * self.rpb:
                        for q in range(self.rpb, ln):
                            if pos + q < total:
                                R[pos + q][1] = self._cell(eff=0x4, par=0x32)
                pos += ln
            return
        if mode == 'harm':
            vi = vinst or 'strings'
            for r, m, ln in self._notes:
                if m is None:
                    R[r][1] = self._cell(eff=0xC, par=0)
                    continue
                root, iv, _ = chord(chords[min(r // bar, len(chords) - 1)].split('|')[0], tr)
                tones = [(root + i) % 12 for i in iv]
                h = m - 3
                while h % 12 not in tones or m - h < 3:
                    h -= 1
                if m - h > 9:
                    h = m - 3 if (m - 3) % 12 in tones else m - 4
                R[r][1] = self._cell(vi, h, self._vol(vi, 0.72, r), 0xC)
            return
        for bi in range(nb):
            spans = chords[bi % len(chords)].split('|')
            hl = bar // len(spans)
            for h, sym in enumerate(spans):
                r0 = bi * bar + h * hl
                root, iv, _ = chord(sym, tr)
                if mode == 'arp':
                    vi = vinst or 'strings'
                    base = 60 + root if root < 7 else 48 + root
                    par = (iv[1] << 4) | iv[2]
                    R[r0][1] = self._cell(vi, base, self._vol(vi, 0.7, r0), 0xC)
                    for k in range(1, hl):
                        R[r0 + k][1] = self._cell(eff=0, par=par)
                elif mode == 'pad':
                    vi = vinst or 'choir'
                    top = 67 + (root + iv[1] - 7) % 12      # G4..F#5: above the bass, out of the mud
                    v_end = self._vol(vi, 0.7, r0)
                    v0 = max(1, v_end // 2)
                    R[r0][1] = self._cell(vi, top, v0, 0xC)
                    up = v_end - v0                    # swell up over half the chord
                    t = self.speed - 1
                    x = max(1, min(15, -(-up // (t * max(1, hl // 2)))))
                    k = 1
                    while up > 0 and k < hl:
                        step = min(x, max(1, up // t))
                        R[r0 + k][1] = self._cell(eff=0xA, par=step << 4)
                        up -= step * t
                        k += 1
                    for q in range(k, hl):
                        R[r0 + q][1] = self._cell(eff=0x4, par=0x22)
                elif mode in ('bells', 'harpbells', 'broken'):
                    vi = vinst or {'bells': 'musicbox', 'harpbells': 'harp'}.get(mode, 'harp')
                    lo = 67 if vi in ('musicbox', 'glock') else 60
                    tones = sorted({lo + (root + i - lo % 12) % 12 for i in iv[:3]})
                    seq = tones + [tones[0] + 12] + tones[::-1][1:]
                    step = p.get('step', 2)
                    for j, k in enumerate(range(0, hl, step)):
                        n = seq[j % len(seq)]
                        w = beat_weight((h * hl + k) % bar, self.rpb)
                        R[r0 + k][1] = self._cell(vi, n, self._vol(vi, 0.62 * (0.8 + 0.2 * w), r0 + k), 0xC)

    def _bass(self, p, R, nb):
        style = p.get('bass', 'none')
        if style == 'none':
            return
        total = len(R)
        tr = p.get('tr', 0)
        bi_ = p.get('binst', 'bass')
        chords = p.get('chords')
        bar = self.bar
        for bi in range(nb):
            spans = chords[bi % len(chords)].split('|')
            hl = bar // len(spans)
            for h, sym in enumerate(spans):
                r0 = bi * bar + h * hl
                root, iv, bass_pc = chord(sym, tr)
                b0 = 36 + bass_pc
                if b0 > 43:
                    b0 -= 12
                fifth = b0 + 7 if bass_pc == root else 36 + root + 7
                ivs = list(iv) + [12]
                if style == 'root':
                    hits = [(0, b0, hl)]
                elif style == 'two':
                    hits = [(0, b0, hl // 2), (hl // 2, fifth, hl // 2)] if hl >= 8 else [(0, b0, hl)]
                elif style == 'pump':
                    hits = [(k, b0 + (12 if (k // 2) % 2 else 0), 1) for k in range(0, hl, 2)]
                elif style == 'walk':
                    st = max(2, hl // 4)
                    seq = [0, ivs[1], ivs[2], (ivs[1] + 5) if ivs[1] + 5 < 12 else 9]
                    hits = [(k, b0 + seq[j % 4], st - 1) for j, k in enumerate(range(0, hl, st))]
                elif style == 'bounce':
                    st = max(2, hl // 4)
                    hits = [(k, (b0 if j % 2 == 0 else fifth), st - 1) for j, k in enumerate(range(0, hl, st))]
                elif style == 'waltz':
                    third = hl // 3
                    hits = [(0, b0, 2 * third - 1), (2 * third, fifth, third - 1)]
                elif style == 'waltz1':
                    hits = [(0, b0, hl - 1)]
                elif style == 'oct16':
                    hits = [(k, b0 + (12 if k % 2 else 0), 1) for k in range(hl)]
                elif style == 'gallop':
                    hits = []
                    for k in range(0, hl, 4):
                        hits += [(k, b0, 1), (k + 2, b0, 1), (k + 3, b0 + 12, 1)]
                    hits = [x for x in hits if x[0] < hl]
                else:
                    raise ValueError(style)
                for k, m, ln in hits:
                    w = beat_weight((h * hl + k) % bar, self.rpb)
                    R[r0 + k][3] = self._cell(bi_, m, self._vol(bi_, 0.85 + 0.15 * w, r0 + k), 0xC)
                    e = r0 + k + ln
                    if ln < hl - k and e < total and R[e][3] is None:
                        R[e][3] = self._cell(eff=0xA, par=0x0c)          # let go of the string

    def _drums(self, p, R, nb, pi):
        name = p.get('drums', 'none')
        bars, fill = DRUMS[name]
        bar = self.bar
        last_part = pi == len(self.parts) - 1
        for bi in range(nb):
            is_last = bi == nb - 1
            if is_last and p.get('fill', True) and not (last_part and not self.loop):
                pat = fill
            else:
                pat = bars[bi % len(bars)]
            pat = list((pat * 2)[:bar])
            if bi == 0 and p.get('crash', True) and pi > 0:
                pat[0] = 'c'
            if is_last and last_part and p.get('end_crash', False):
                pat[-4] = 'c'
            for k, ch in enumerate(pat):
                if ch not in DRUMKIT:
                    continue
                spec = DRUMKIT[ch]
                inst, vel = spec[0], spec[1]
                if inst not in self.inst:          # not in this game's bank: the nearest one
                    inst = {'ohat': 'hat', 'brush': 'snare', 'shaker': 'hat', 'clap': 'snare', 'timpani': 'tom',
                            'orch': 'crash', 'sleigh': 'hat'}.get(inst, inst)
                    if inst not in self.inst:
                        continue
                w = beat_weight(k, self.rpb)
                dn = spec[2] if len(spec) > 2 else None
                R[bi * bar + k][2] = self._cell(inst, None, self._vol(inst, vel * (0.78 + 0.22 * w), bi * bar + k), 0xC, None, dn)

    def _dynamics(self, p, R, nb):
        """part level, crescendo (grow) and decrescendo (fade) over the part's bars"""
        lv = p.get('level', 1.0)
        lv2 = p.get('grow', lv)
        total = len(R)
        for r in range(total):
            f = lv + (lv2 - lv) * (r / max(1, total - 1))
            for c in range(4):
                cell = R[r][c]
                if cell and cell.get('v') is not None:
                    cell['v'] = cell['v'] * f

    # ---------------------------------------------------------------- output
    def _segments(self):
        """split the rows into patterns: (first row, rows) - a part always starts a pattern"""
        rows = self.rows
        starts = {s: k for k, (s, _, _) in enumerate(self.part_rows)}
        segs = []
        i = 0
        while i < len(rows):
            n = 0
            while i + n < len(rows) and n < 64:
                if n > 0 and (i + n) in starts:
                    break
                if rows[i + n] == 'BREAK':
                    break
                n += 1
            segs.append((i, n, starts.get(i)))
            j = i + n
            if j < len(rows) and rows[j] == 'BREAK':
                while j < len(rows) and j not in starts:
                    j += 1
            i = j
        return segs

    def module(self, with_samples=True):
        """the ProTracker module: (bytes, length without the samples)"""
        segs = self._segments()
        cmds0 = [(0xF, self.speed), (0xF, self.bpm), (0xE, 0x00 if self.filter else 0x01)]
        loop_pos = 0
        pats, order, seen = [], [], {}
        for k, (i, n, part) in enumerate(segs):
            if part == self.loop_part:
                loop_pos = k
            pat = bytearray(1024)
            for r in range(n):
                row = self.rows[i + r]
                for c in range(4):
                    if row[c]:
                        self._put(pat, r, c, row[c])
            if k == 0:                       # speed, BPM, filter: first free slots in the first rows
                cmds = list(cmds0) if self.speed != 6 else cmds0[1:]
                for r in range(min(n, 16)):
                    for c in (3, 2, 0, 1):
                        o = r * 16 + c * 4
                        if cmds and pat[o + 2] & 0xf == 0 and pat[o + 3] == 0:
                            e, p = cmds.pop(0)
                            pat[o + 2] = (pat[o + 2] & 0xf0) | e
                            pat[o + 3] = p
                assert not cmds, 'no room for the speed / BPM / filter commands'
            last = k == len(segs) - 1
            if last or n < 64:
                e, p = (0xB, loop_pos) if (last and self.loop) else (0xD, 0)
                r = n - 1
                if last and not self.loop and n == 64:
                    r = -1                        # a jingle just runs off the end (mt_once stops it)
            if (last or n < 64) and r >= 0:
                for c in (0, 1, 3, 2, -1):
                    if c == -1:
                        c = 2
                        o = r * 16 + c * 4
                        break
                    o = r * 16 + c * 4
                    if pat[o + 2] & 0xf == 0 and pat[o + 3] == 0:
                        break
                pat[o + 2] = (pat[o + 2] & 0xf0) | e
                pat[o + 3] = p
            key = bytes(pat)
            if key not in seen:
                seen[key] = len(pats)
                pats.append(pat)
            order.append(seen[key])
        assert len(order) <= 128 and len(pats) <= 64, (len(order), len(pats))
        h = bytearray(self.name.encode()[:20].ljust(20, b'\0'))
        for i in range(31):
            if i < len(self.bank):
                s = self.inst[self.bank[i]]
                h += s.name.encode().ljust(22, b'\0') + (len(s.data) // 2).to_bytes(2, 'big') + bytes([0, s.vol])
                h += (s.loop_start // 2).to_bytes(2, 'big') + (s.loop_len // 2 if s.loop_len else 1).to_bytes(2, 'big')
            else:
                h += bytes(22) + bytes([0, 0, 0, 0, 0, 0, 0, 1])
        h += bytes([len(order), 127])
        h += bytes(order + [0] * (128 - len(order)))
        h += b'M.K.'
        for p in pats:
            h += p
        core_len = len(h)
        if with_samples:
            for n in self.bank:
                h += self.inst[n].data
        return bytes(h), core_len

    def _put(self, pat, r, c, cell):
        o = r * 16 + c * 4
        smp = self.sn[cell['i']] if cell.get('i') else 0
        per = I.PERIODS[cell['n']] if cell.get('n') is not None else 0
        eff, par = cell.get('e', 0), cell.get('p', 0)
        if eff == 0xC and cell.get('v') is not None:
            par = max(0, min(64, int(round(cell['v'] * self.gain[c]))))
        if par is None:
            par = 0
        pat[o] = (smp & 0xf0) | (per >> 8)
        pat[o + 1] = per & 0xff
        pat[o + 2] = ((smp & 0x0f) << 4) | (eff & 0xf)
        pat[o + 3] = par & 0xff


def text(song):
    """the song as readable pattern text (art/music/*.txt), like ProTracker shows it"""
    L = [f'{song.name}  BPM {song.bpm}, speed {song.speed}, {song.bar} rows a bar, master {song.master}, '
         + ('loops to part %d' % (song.loop_part + 1) if song.loop else 'plays once'),
         'samples: ' + ', '.join(f'{i + 1:02X}={n}' for i, n in enumerate(song.bank)),
         'row  | lead (L)      | voice 2 (R)   | drums (R)     | bass (L)']
    for r, row in enumerate(song.rows):
        if row is None or row == 'BREAK':
            continue
        cells = []
        for c, cell in enumerate(row):
            if not cell:
                cells.append('---  ..  ...  ')
                continue
            nm = (f"{NAMES[cell['n'] % 12]:-<2}{1 + cell['n'] // 12}") if cell.get('n') is not None else '---'
            smp = song.sn[cell['i']] if cell.get('i') else 0
            par = cell['p']
            if cell['e'] == 0xC and cell.get('v') is not None:
                par = max(0, min(64, int(round(cell['v'] * song.gain[c]))))
            cells.append(f"{nm}  {smp:02X}  {cell['e']:X}{(par or 0):02X}  ")
        L.append(f'{r:4d} | ' + '| '.join(cells))
    return '\n'.join(L) + '\n'
