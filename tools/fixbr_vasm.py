#!/usr/bin/env python3
# fixbr: assemble with vasm and turn "bxx.s" that are out of range into "bxx"
import subprocess, re, sys, os
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'src'))
args = sys.argv[1:] or []
for it in range(500):
    r = subprocess.run(['vasmm68k_mot', '-m68000', '-quiet', '-Fhunkexe', '-kick1hunks'] + args + ['-o', '/tmp/fixbr.out', 'main.s'], capture_output=True, text=True)
    out = r.stdout + r.stderr
    hits = re.findall(r'error 2029 in line (\d+) of "([^"]+)"', out)
    if not hits:
        print(out[-3000:])
        sys.exit(r.returncode)
    done = set()
    for ln, f in hits:
        if (f, ln) in done:
            continue
        done.add((f, ln))
        L = open(f).read().split('\n')
        L[int(ln) - 1] = re.sub(r'\b(b\w\w|bra|bsr)\.s\b', r'\1', L[int(ln) - 1], count=1)
        open(f, 'w').write('\n'.join(L))
        print('fixed', f, ln)
