# The WHDLoad version

Every release has one: a drawer with the slave, the game and icons, zipped
(`..._V<x.y>_WHDLoad.zip`) and/or as LhA (`.lha`, written by `tools/make_whdload.py`
without an LhA program). F10 quits. Needs WHDLoad installed on the Amiga.

The games use their **own slaves with no Kickstart image** (so nobody needs a
ROM file). `templates/whdload/`:

| File | How it works |
|---|---|
| `slave_noKick_hunkloader.s` | Slot Machine: loads `SSlots.game` hunk by hunk itself (resload_LoadFileOffset), relocates, saves the high scores with resload_SaveFile |
| `slave_baseball.s` | Baseball Enhanced: same idea, chip memory layout for a 1 MB chip game, two data files |
| `slave_simple_resload.s` | Wurtel Tiel 1: resload_LoadFile + resload_Relocate (simplest) |

The game must not call the OS while it runs under such a slave (it takes over
the hardware anyway); file access goes through small hooks the slave patches in.
Keep the WHDLoad build's game file UNPACKED.

`tools/make_whdload.py` (from Slot Machine) builds the drawer, the slave's
project icon (default tool WHDLoad), the drawer icon and the .lha - change the
names at the top.


## Games that need AmigaOS: the Kickstart 3.1 booter (kickemu)

A game that uses AmigaOS while it runs (loads files with AmigaDOS, starts other programs - like
Stronkie's Cafe, which runs Mark's other games) can not use the no-Kickstart slaves above.
`templates/whdload/slave_kick31_os.s` (from Stronkie's Cafe, based on Wepl's public domain
`kick31.asm`) boots a real **Kickstart 3.1** inside WHDLoad, makes the slave's `data/` drawer a hard
disk (HDINIT), assigns volume names to it (DOSASSIGN) and runs the game's program from there
(BOOTDOS). 1 MB chip, no fast memory, 68000 (NO68020). The player needs WHDLoad and
`DEVS:Kickstarts/kick40063.A600` (+ `.RTB`; the Kickstart 3.1 40.063 ROM of the A500/A600 - with
`NO68020` kick31.s takes only this one, 40.068 A1200/A4000 need a 68020) - say so in the ReadMe.

Build (vasm, hunk exe):

```sh
vasmm68k_mot -quiet -m68000 -Fhunkexe -nosym -I<dir with slave_ver.i> \
  -I$WHD/Include -I$WHD/Src/sources -I$AMIGA_TK/ndk/whd_lvo -I$AMIGA_TK/ndk/Include_I \
  -o Game.slave slave_kick31_os.s
```

- `$WHD` = the WHDLoad developer files (`Tools for Claude/WHDLoad dev`, e.g. /home/claude/whddev/WHDLoad).
- `ndk/Include_I` = the NDK 3.2 R4 assembler includes (Hyperion's free NDK; keep this repo private).
- `ndk/whd_lvo/lvo/<lib>.i` = the NDK's `lvo/<lib>_lib.i`, renamed the way WHDLoad's kick31.s
  includes them (`lvo/dos.i`) and with include guards (kick31.s includes some twice).
- Do not set `DEBUG` (vasm sees it as a directive). Cafe's `tools/make_whd.py` builds the slave,
  the icon (default tool WHDLoad, `SLAVE=`, `PRELOAD`) and the .lha/.zip with `data/`.
- Untested in vAmigaWeb (no WHDLoad there): test it on the CF card.

### Hunks that do not fit in EXPMEM (from Stronkie's Soccer Manager, 2026-12-07)
`slave_baseball.s` now puts a non-chip hunk into chip memory (BASEMEM) when EXPMEM is full,
instead of stopping with "can't load". Soccer Manager V0.3 grew to 260 KB of code+data with
EXPMEM $40000 and its WHDLoad version did not start. Test every slave in the harness
(`amiga Game.slave datadir script`) - a resload_Abort right after GetFileSize means the load failed.
