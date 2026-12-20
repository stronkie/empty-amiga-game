# Testing

## 1. 68000 interpreter (fast, automatic)
`tools/m68k.c` is a small 68000 interpreter (Musashi-compatible API). `tools/amiga.c`
is the harness Blocks uses: fake chip RAM / custom chips, runs the game for N frames,
feeds joystick input and dumps the screen. `tools/emu68k.py` is the Python version
(Slot Machine / Battleships). Build: `gcc -O2 -w -Itools -o build/amiga tools/amiga.c tools/m68k.c -lm`.
`tools/pack/harness.c` shows the minimal version (run code until a PC is reached).

### Test harness extras (from Stronkie's Space Trader, 2026-11-22)
`tools/amiga.c` also does:
- Blitter: D-only fills (minterm 00/FF) and A->D copies (BLTCON0 09F0). Other modes still stop with an error.
- dos.library: `CON:` windows (Open/Read/Write, typed input from `conline`), Lock, UnLock, CreateDir (for hard disk installers). graphics.library LVO -456/-462 are allowed.
- Script commands: `mdelta dx dy` (move the mouse, port 1), `lhold n` (hold the left mouse button n frames), `down KEY` / `up KEY` (hold and release a key), `conline TEXT` (a line typed into a CON: window).
- `watch SYMBOL+off` now also reports byte and long writes, with d0-d7, a0, a1, sp and the return addresses on the stack - the quickest way to find who overwrites a variable.

`tools/asm68k.py -sym` writes a symbol hunk, so the harness can show routine names in its reports (build a `test.game` with it next to the release build).

`tools/fixbr.py` fixes "short branch out of range" errors by turning `bxx.s` into `bxx` until the source assembles.

### Test harness extras (from Stronkie's Clover Snake, 2026-11-27)
- WHDLoad slaves: `resload_LoadFile` and `resload_Relocate` are emulated, so a slave built from `slave_simple_resload.s` runs in the harness: `amiga Game.slave <data dir> script`. Build slaves with `-Fhunkexe -nosym` (not `-Fbin`).
- Key names `CTRL`, `LSHIFT`, `RSHIFT`, `LALT`, `RALT`, `LAMIGA`, `RAMIGA` for `down` / `up` (test dev-mode key combos).

## 2. Boot test in a real Amiga emulator (vAmigaWeb + AROS ROMs)
Boots the ADF like a real A500 (with the free AROS Kickstart replacement) in headless
Chrome and takes screenshots - this is how the packed releases were checked.
```sh
cd $AMIGA_TK/emu
cp /path/Game_V1.0.adf vamigaweb/emu/games/
python3 serve.py vamigaweb/emu &    # http://127.0.0.1:8000 (the emulator page is in emu/)
python3 test2.py Game_V1.0.adf shots/game 30,60,90 "35:Space;65:Digit1,Space"
#   adf (relative to games/), output prefix, screenshot times (s), "time:key,key;..."
```
Needs python playwright + /usr/bin/google-chrome (both in the sandbox). AROS is not
Kickstart 3.1: a game that runs there almost always runs on a real A500, but Mark
still tests on his A500, ACA500 and WinUAE before a Final Release. Compare old vs
new builds side by side (same timings) when you change loading or packing.

### Playing a mouse game in vAmigaWeb (from World of Stronkie remake, 2026-11-27)
`emu/webplay.py disk.adf outdir steps.txt` drives vAmigaWeb with the **mouse**: `g X Y` puts the
pointer on game pixel X,Y, `l` / `r` click, `k KEY` presses a key, `w S` waits, `s NAME` takes a
screenshot. The pointer is homed with small moves first: the Amiga's mouse counters are 8 bit,
so one move of 128 or more wraps around (that is why a single -200 move sends the pointer the
wrong way). Emulation in headless Chrome runs a bit slower than real time: wait generously.

`tools/adf.py`: the built-in boot block (used when no boot block file is given) pointed 6 bytes
past "dos.library" and did not boot (AROS showed "waiting for bootable media"); fixed 2026-11-27.
Pass `tools/bootblock.bin` to be sure.

## 3. Mark
After a build, give Mark the ADF (Downloads + Dropbox) and ask him to test on his
Amiga 500 / ACA500 / WinUAE. His CF card has an AGS2 "Game Selector" with all games
(WHDLoad versions).


### More tools (from Stronkie's Rescue Tycoon, 2026-11-28)
- `tools/fixbr_vasm.py` (run from a game repo with `src/main.s`): assembles with vasm and turns every short branch that is out of range (`error 2029`) into a normal one, until it assembles. Extra vasm options as arguments (`-DDEMO=1`).
- `tools/harness_musashi/`: the Musashi-based harness of Dev Tycoon (`sh build.sh`). Its blitter does the C+D fills (BLTCON0 `03fa`/`030a`) of the FillRect in Dev Tycoon / Rescue Tycoon that `tools/amiga.c` does not emulate, and has `dumpw SYMBOL count` too. Use it for games built on the Dev Tycoon framework. Mouse taps need the `MouseX/MouseY` symbols (not for slaves: use `press KEY`). `key` waits until the game stops polling (up to 3000 frames) - in a game that polls all the time use `press` + `run n`.

### Harness extras (from Stronkie Station Tycoon, 2026-12-04)
- `tools/harness_musashi`: `watch SYMBOL bytes` reports every write into that range with the pc and routine (find who overwrites data).
- Key names `F6`-`F9`, `CTRL`, `LSHIFT`, `RSHIFT`, `LALT`, `RALT`, `LAMIGA`, `RAMIGA` for `press` / `down` / `up` (dev-mode combos like CTRL + ALT + D).
- `clickat` / `tap` / `mouse` move the pointer in steps of 6 pixels (up to 150 frames): with 20-pixel steps the 8-bit mouse counters wrapped when a game frame took longer than one harness frame, and clicks landed in the wrong place.
- Station Tycoon has a small own print kit (`tools/print/make_print.py` in stronkie/amigaidle): manual, box and labels from screenshots + the logo, a quick start for a new game.


### Key combos in vAmigaWeb (from the DEV key change, 2026-12-05)
`emu/test3.py` = `test2.py` + key combos: `"40:Control+KeyD"` holds the modifiers through Playwright, `"40:RAW63-64-22"` sends Amiga raw keys straight into the emulator. Note: in our tests ALT never reached the games this way (not even the working CTRL + ALT + D of Slot Machine), so check DEV keys in the 68000 harness (`down CTRL` / `down LALT` / `key D`) or on Mark's A500. Also: Kickstart 1.x clears BSS hunks only up to 256 KB and some games (Snake Enhanced) have almost no chip memory left - a few bytes more can stop them booting; check the boot test after every change.


### Music tests (Stronkie Music Kit, from Christmas Chaos V0.4, 2026-12-12)
- `tools/harness_musashi/amiga.c` now emulates the CIA-B TOD (it counts screen lines), so the SMK player keeps
  its real tempo in the harness. Script `audio out.wav` / `run N` / `audioend` records Paula (mono, 22050 Hz).
- To check the 68000 player against the Python renderer: assemble a small program that calls `mt_init` and
  `smk_frame` once a frame (see music/README.md), record 30 s, and compare the loudness envelope with
  `smk.render.render(mod)` (they matched with 0.96 correlation and no tempo drift on Christmas Chaos).


### Harness extras (from Stronkie Soccer, 2026-12-12)
- `OSTOP=1` (with `CHIP1M=1`): the stand-in OS goes to the top of 1 MB chip, so a game with one big chip hunk (Soccer has 590 KB) fits.
- `prof on` / `prof off` / `prof dump N`: CPU cycles per routine (needs symbols: assemble without `-nosym`).
- WHDLoad: `resload_LoadFile` (8) and `resload_Relocate` (80) are emulated; note `resload_LoadFileOffset` is offset **76** (52 is resload_Control). Run slaves without `NOSLOW` (with it the slave sits inside the game's base memory).
- exec `SendIO` / `WaitIO` / `CheckIO`, `AddIntServer` / `RemIntServer` answer 0 (trackdisk reads fail cleanly -> the game's file fallback).
- `where` also shows return addresses in the first hunk.

### Timing in vAmigaWeb (from Stronkie Soccer)
The harness blitter is instant, so it can't tell if a frame fits. Measure in the game itself (dev mode):
count late frames with the CIA-A TOD (vertical blanks) and the lines a frame used with the CIA-B TOD
(screen lines; `VPOSR` wraps and hides frames that took longer than one). Soccer showed 60 % CPU in
the harness but 142 % in vAmigaWeb until the HUD redraw was fixed. Headless vAmigaWeb also runs
slower than real time, so don't judge speed from wall-clock time. AROS needs more memory than
Kickstart 3.1: a 1 MB-chip-only config does not get past the startup-sequence there; use the default.

### Auto-player for pinball (from Stronkie's Pinball V0.7, 2026-12-12)
`bot FRAMES [TABLE]` in a harness script plays a pinball game by itself: it reads `BallX`, `BallY`,
`BallVY`, `BallState`, `NumBalls` and `Slot1` (second ball) and holds Left / Right Shift when a ball comes
near a flipper (upper flippers of Stronkie's Pinball tables 1, 3 and 4 too), and pulls the plunger
(Cursor Down) for 50-63 frames when `BallState` is 1. It stops at game over. Use it for soak tests:
long games without crashes, balls that get stuck (a ball that stays in one place), scores that run
away (a feed loop in the table). Peek counters between `bot` calls to see which features got hit.

### Harness extras (from Stronkie RTS, 20-12-2026)
- `tools/amiga.c`: **level 2 interrupts** for games with their own `$68` keyboard handler (CIA-A serial port), so
  `press` / `key` reach games that don't poll; exec `CopyMem` (-624) and `AvailMem` (-216); dos `Seek` (-66).
  `tools/harness_musashi/amiga.c`: `Seek`, `CopyMem`, `Supervisor`, `OwnBlitter`/`DisownBlitter`, writes to `$64-$7f`.
- vbcc C games: link a test build without `-s` (see stronkie/rts `tools/testbuild.sh`) and export `MouseX`/`MouseY`
  labels so `mouse` / `clickat` work; `CFLAGS=-Dstatic=` makes every C function show up in `profdump`.
- Clicks/keys in the harness last only 2-3 frames: count button releases and key presses in the interrupts
  (Stronkie RTS `hw.s`: `_mouse_lrel`, `_key_new`) or a short click is missed when a frame takes long.
- `peek SYMBOL l` for C `int`/`long` variables (default is a 16-bit word).

### Stock A500 speed and Fast RAM in vAmigaWeb (from Stronkie RTS V1.2, 21-12-2026)
- `emu/webplay.py`: env `WP_LS` sets vAmigaWeb settings before boot, e.g.
  `WP_LS='{"OPT_CHIP_RAM":"1024","OPT_SLOW_RAM":"0","OPT_FAST_RAM":"8192","OPT_AGNUS_REVISION":"ECS_1MB","OPT_CPU_OVERCLOCKING":"0"}'`
  (`OPT_CPU_OVERCLOCKING` 6 = ~42 MHz). Steps `raw 63 64 22` (Amiga raw keys, hex: CTRL + ALT + D) and `kc K1 K2`.
- The vAmigaWeb default has **2 MB Fast RAM**: speed measured with the default is NOT stock A500 speed (code and
  logic data load into Fast RAM). AROS does not boot with chip only (nor chip + slow), and with 1 MB Fast AROS fills
  most of it. To measure stock speed: build the game with every hunk and every buffer in chip (Stronkie RTS:
  `tools/hunks_chip.py` on the program before crunching + `-DFORCECHIP` in its AllocMem wrapper) and run it with
  `OPT_FAST_RAM` 8192 - the OS sits in Fast RAM, the game is all in chip like on a stock A500.
- Real stock-A500 memory (is there room?) can't be checked there: count the program's hunks + AllocMems from the
  harness log and compare with what Kickstart 3.1 leaves on a 1 MB chip A500, and ask Mark to test.
