# vbcc - C compiler for Amiga 500 games (added 20-12-2026, Stronkie RTS)

For games that are mostly logic (RTS, strategy, tycoon, AI-heavy): write the game rules in C, and keep the hot drawing code
(tiles, blitter bobs, scrolling, inner loops) in 68000 assembly. Mark chose this mix for Stronkie RTS.

## Build (once per chat, about 1-2 minutes, no questions)
```sh
sh $AMIGA_TK/vbcc/build.sh            # -> /home/claude/vbcc
export VBCC=/home/claude/vbcc PATH=$VBCC/bin:$PATH
```
`vbcc-src.tar.gz` is vbcc + vasm + vlink as packed by github.com/asig/vbcc (from sun.hasenbraten.de / compilers.de), with the
Kickstart 1.3 target and NDK 1.3 C headers, plus the already-answered `dtgen` files (`vbcc/machines/m68k/dt.h`, `dt.c`)
so the build never stops for questions. Kickstart 1.3 calls work on Kickstart 3.1 too.

## Use
```sh
vc +kick13 -O=1021 -cpu=68000 -c99 -c game.c -o game.o      # C -> object (68000 code only)
vasmm68k_mot -quiet -m68000 -Fhunk -kick1hunks -o draw.o draw.s   # asm parts
vc +kick13 -nostdlib startup.o game.o draw.o -o Game       # or link with vlink directly
```
- Don't define `DOSBase` yourself when you use vbcc's startup.o (it already does).
- Games that take over the hardware: link without `-lvc` and with an own startup (see Stronkie RTS `src/start.s`).
- Hot loops: no `long * long` / `long / long` in C (vbcc calls a slow library routine on the 68000); use `short` math,
  shifts or tables, or put the loop in asm.
- Use `__chip` for data that the blitter/copper/sprites read: `__chip UWORD sprite[] = {...};`

## Compiler bug: use -O=1021, never -O2 / -O3 (found 20-12-2026, Stronkie RTS)
This vbcc build has an optimiser bug (optimisation bit 2, part of -O2 = -O=1023): when a function reads two fields of
a struct through a pointer (`d->kind`, then `d->ref`), it can point a register at the first field and still add the
second field's offset from the struct start - so it reads the wrong bytes (Stronkie RTS: garbage build-menu labels).
Compile with **`-O=1021`** (everything on except that bit); `-O=1` is also correct. Test case: `vbcc/bugtest.c`.

## Licence (checked 20-12-2026)
vbcc: free for non-commercial use, and **commercial use is allowed when the target is M68k + AmigaOS**; the resulting
programs may be sold without further licensing - so paid itch releases are fine. vasm/vlink: see their own docs (free for
M68k AmigaOS, commercial too).
