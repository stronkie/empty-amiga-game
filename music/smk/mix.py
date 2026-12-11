"""Stronkie Music Kit - the mixer and the quality check.

automix(song, kind): balances left / right (per channel gain), sets the master
volume so the song sits at the kit's loudness target, and checks dynamics and tone.
check(module) gives the numbers, preview() writes a WAV + MP3 to listen to.

Targets (measured on the rendered Amiga output, 1.0 = Paula full volume):
  menu / title music  -21 LUFS     in-game music  -24 LUFS   (sound effects stay on top)
  left / right balance within 1.5 dB
  loudness range (LRA) at least 5 LU for songs (they rise and fall, not flat)
  harsh band 2-6 kHz at most 22 %, muddy band 120-400 Hz at most 38 % of the energy
Created By Mark Stronks, Stronkie Soft (c) 2026
"""
import os
import subprocess
import tempfile
import numpy as np
from . import render as RD

TARGET = {'menu': -21.0, 'game': -24.0, 'jingle': -21.0}


def loudness(st, rate):
    """(integrated LUFS, LRA) with ffmpeg's EBU R128 meter"""
    with tempfile.TemporaryDirectory() as t:
        p = os.path.join(t, 'a.wav')
        RD.write_wav(p, st, rate)
        r = subprocess.run(['ffmpeg', '-hide_banner', '-nostats', '-i', p, '-af', 'ebur128', '-f', 'null', '-'],
                           capture_output=True, text=True).stderr
    I = LRA = None
    summ = r[r.rfind('Summary:'):]
    for line in summ.splitlines():
        line = line.strip()
        if line.startswith('I:'):
            I = float(line.split()[1])
        elif line.startswith('LRA:'):
            LRA = float(line.split()[1])
    return I, LRA


def bands(st, rate):
    x = st.mean(1)
    x = x[: rate * 120]
    S = np.abs(np.fft.rfft(x * np.hanning(len(x)))) ** 2
    f = np.fft.rfftfreq(len(x), 1 / rate)
    tot = S.sum() + 1e-12
    def share(a, b):
        return float(S[(f >= a) & (f < b)].sum() / tot)
    return {'low': share(20, 120), 'mud': share(120, 400), 'mid': share(400, 2000),
            'harsh': share(2000, 6000), 'air': share(6000, 20000)}


def side_db(st):
    l = np.sqrt(np.mean(st[:, 0] ** 2)) + 1e-9
    r = np.sqrt(np.mean(st[:, 1] ** 2)) + 1e-9
    return 20 * np.log10(l / r)


def check(mod, master=64, seconds=None, kind='menu'):
    st, rate = RD.render(mod, seconds=seconds, master=master)
    I, LRA = loudness(st, rate)
    b = bands(st, rate)
    rep = {'lufs': I, 'lra': LRA, 'balance_db': float(side_db(st)), 'peak': float(np.abs(st).max()),
           'seconds': len(st) / rate, **b}
    rep['ok'] = problems(rep, kind)
    return rep, st, rate


def problems(rep, kind):
    out = []
    t = TARGET[kind]
    if rep['lufs'] is not None and abs(rep['lufs'] - t) > 1.5:
        out.append(f"loudness {rep['lufs']:.1f} LUFS (target {t:.0f})")
    if abs(rep['balance_db']) > 1.5:
        out.append(f"left/right {rep['balance_db']:+.1f} dB")
    if kind != 'jingle' and rep['lra'] is not None and rep['lra'] < 5:
        out.append(f"flat: LRA {rep['lra']:.1f} LU (min 5)")
    if rep['harsh'] > 0.22:
        out.append(f"harsh: {rep['harsh'] * 100:.0f}% in 2-6 kHz")
    if rep['mud'] > 0.38:
        out.append(f"muddy: {rep['mud'] * 100:.0f}% in 120-400 Hz")
    return out


def automix(song, kind='menu', verbose=True):
    """balance the sides and set song.master; returns the check report"""
    song.gain = [1.0, 1.0, 1.0, 1.0]
    for it in range(4):
        mod, _ = song.module()
        st, rate = RD.render(mod, master=64)
        bal = side_db(st)
        if abs(bal) <= 0.8:
            break
        # turn the louder side down (never push a channel over full volume)
        f = 10 ** (-abs(bal) / 20)
        side = (0, 3) if bal > 0 else (1, 2)
        for c in side:
            song.gain[c] *= f ** 0.9
    I, LRA = loudness(st, rate)
    t = TARGET[kind]
    m = 64 * 10 ** ((t - I) / 20) if I is not None else 64
    song.master = int(max(8, min(64, round(m))))
    mod, _ = song.module()
    rep, st, rate = check(mod, master=song.master, kind=kind)
    rep['master'] = song.master
    rep['gain'] = [round(g, 2) for g in song.gain]
    if verbose:
        print(report_line(song.name, rep))
    return rep, st, rate


def report_line(name, rep):
    s = (f"{name:28s} {rep['seconds']:5.0f}s  {rep['lufs']:6.1f} LUFS  LRA {rep['lra']:4.1f}  "
         f"L/R {rep['balance_db']:+4.1f} dB  harsh {rep['harsh'] * 100:3.0f}%  mud {rep['mud'] * 100:3.0f}%  "
         f"master {rep.get('master', '-')}")
    s += '  OK' if not rep['ok'] else '  CHECK: ' + '; '.join(rep['ok'])
    return s


def preview(st, rate, path_mp3, lufs_for_listening=-16.0, measured=None):
    """MP3 at a comfortable listening level (the game plays it quieter, under the effects)"""
    I = measured if measured is not None else loudness(st, rate)[0]
    g = 10 ** ((lufs_for_listening - I) / 20) if I else 1.0
    pk = np.abs(st).max() * g
    if pk > 0.98:
        g *= 0.98 / pk
    with tempfile.TemporaryDirectory() as t:
        w = os.path.join(t, 'a.wav')
        RD.write_wav(w, st, rate, g)
        subprocess.run(['ffmpeg', '-y', '-v', 'error', '-i', w, '-codec:a', 'libmp3lame', '-b:a', '192k', path_mp3],
                       check=True)
