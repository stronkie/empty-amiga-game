#!/usr/bin/env python3
"""smk_check.py song.mod [menu|game|jingle] [--master N] [--mp3 out.mp3]

Checks any ProTracker module the way the Stronkie Music Kit checks its own songs:
loudness at the given master volume, loudness range (dynamics), left/right
balance and tone, and prints the master volume that hits the kit's target.
Created By Mark Stronks, Stronkie Soft (c) 2026
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from smk import mix

args = sys.argv[1:]
if not args:
    print(__doc__)
    sys.exit(1)
path = args[0]
kind = args[1] if len(args) > 1 and not args[1].startswith('--') else 'menu'
master = int(args[args.index('--master') + 1]) if '--master' in args else 64
mod = open(path, 'rb').read()
rep, st, rate = mix.check(mod, master=master, kind=kind)
if rep['lufs'] is not None:
    rep['master'] = max(1, min(64, round(master * 10 ** ((mix.TARGET[kind] - rep['lufs']) / 20))))
print(mix.report_line(os.path.basename(path), rep))
print(f"suggested master volume for '{kind}': {rep['master']}")
if '--mp3' in args:
    mix.preview(st, rate, args[args.index('--mp3') + 1], measured=rep['lufs'])
