# Stronkie Soft engine - shared speed code for every Amiga game

Mark's speed list (12-12-2026, "Engine speed" tab in `Stronkie Soft - Games, Developer Modes & Cheats.xlsx`).
All 68000, Kickstart 3.1, 1 MB chip. Include what a game needs:

```asm
TB_MAXROWS equ 256          ; optional: lines in tb_rows (default 256)
BOB_MAX    equ 48           ; optional: most bobs per frame (default 64)
	include	"engine/engine_macros.i"   ; FIRST: equates + PERF / PERF_IDLE / BWAIT macros
	...code...
	include	"engine/framelock.s"   ; 1/2 steady 50 Hz loop (VBL interrupt, catch-up steps)
	include	"engine/dblbuf.s"      ; 4   double buffering
	include	"engine/tables.s"      ; 7   tb_rows, tb_sin/tb_cos, tb_div (needs tables_gen.i)
	include	"engine/bobs.s"        ; 6   interleaved cookie-cut bobs + dirty rectangles
	include	"engine/blit.s"        ;     blitter boxes, clears, copies, 16x16 tiles/overlays (interleaved)
	include	"engine/sprites.s"     ; 9   hardware sprite positions + pointers
	include	"engine/copper.s"      ;     copper gradients (free CPU time)
	include	"engine/perf.s"        ; 1   DEV mode speed meter (perf_set)
	include	"engine/tables_gen.i"
	...bss section...
	include	"engine/engine_vars.s"
```
Assemble with `-I $AMIGA_TK` (or copy `engine/` into the game's `src/`).

| # | Item | File | How a game uses it |
|---|---|---|---|
| 1 | Speed meter | `perf.s` | `PERF PERF_LOGIC` / `PERF_DRAW` / `PERF_MUSIC` / `PERF_BLIT` marks, `PERF_IDLE` before the frame wait; `perf_set` (d0 = DEV mode on/off) from the DEV toggle. Coloured bands in the background show each part's time; a band running past the bottom = a missed frame |
| 1 | Frame budget test | `tools/amiga.c` | script: `budget fl_wait` ... `budgetreport name` prints lines per pass, frames per pass and the CPU work as % of a frame (counts the blitter's time - about 2 clocks per word per channel - and roughly the CPU time taken by 5-6 lowres / 3-4 hires bitplanes; still an estimate: leave 15-20 % room). The report also lists where the time went in the slow frames |
| 2 | Steady 50 Hz loop | `framelock.s` | `fl_install` (or `fl_install_os` for games that keep AmigaOS running, or call `fl_tick` from an own VBL handler), main loop: `fl_wait` -> run the logic d0 times -> draw once. Put `smk_frame` in the VBL hook so music never slows down |
| 3 | WHDLoad preload | `tools/make_whdload.py` | already writes `PRELOAD` in the icon tooltypes: check own-made WHDLoad icons |
| 4 | Double buffering | `dblbuf.s` | `db_init` (2 screens + the copper's BPLxPT moves), draw on `db_draw`, `db_flip`, then `fl_wait` |
| 5 | Music player | `music/player/smk_player.s` | V1.1: one 5-line Paula wait per row instead of two (loop pointers go in at the next frame, `smk_loops`) |
| 6 | Blitter bobs | `bobs.s` | interleaved screens; `bob_init`, every frame `bob_restore` then `bob_draw` per object; one blit for all planes |
| 7 | Lookup tables | `tables.s` | `tb_rows` instead of `mulu #row`, `tb_sin`/`tb_cos` instead of computed sines, `tb_div` instead of `divu` |
| 8 | Loading during the tally screen | game code | start the next level's load/unpack while the "level complete" screen shows (music keeps playing in the VBL hook) |
| 9 | Hardware sprites | `sprites.s` | `spr_pos` (x, y, height) + `spr_setptrs` |
| 10 | Enhanced editions | game code | fast RAM for code/data when there (no speed check: Mark's rule); same engine |
| - | Blitter drawing | `blit.s` | `bl_init` (bytes per line, planes, lines), then `bl_fill` / `bl_copy` / `bl_clear` / `bl_copyall` / `bl_tile16` / `bl_cookie16` on an interleaved screen; CPU drawing on the same screen does `BWAIT` first. Convert old plane-after-plane data with `tools/interleave_asm.py` (first used in Spook City V3.3) |
| - | Copper effects | `copper.s` | `cop_gradient` |
| - | Controls | `input.i` + `input.s` + `input_vars.s` | joystick port 2, 2-button pads (fire 2 on pin 9: POTGO `$ff00`, POTINP bit 14) and keys. `IN_ACTION "JUMP",IN_UP,IN_M_ALL` table, `in_init`, `in_read` every step (`in_dir`, `in_btn`, `in_act`, `in_actnew`), `in_key` from the game's key handler (or `st in_kpoll` when the game polls the keyboard), `in_controls` (a0 = chip buffer `IN_BUFSIZE`, a1 = title) is the ready-made CONTROLS screen; save `in_getcfg`/`in_setcfg` (10 bytes) with the high scores. First used in Christmas Chaos V0.8 |

`test/input_test.s` tests the CONTROLS screen (harness: `fireb N` = 2nd button only, `joy dir N b`).

`test/engine_test.s` uses all of it (32 bobs, double buffer, sprite, gradient, meter):
```sh
bin/vasmm68k_mot -quiet -m68000 -Fhunkexe -kick1hunks -I. -o build/EngineTest engine/test/engine_test.s
printf 'budget fl_wait\nrun 120\nshot build/engine.ppm\nrun 250\nbudgetreport engine_test\n' > build/et.script
build/amiga build/EngineTest . build/et.script
```
Result 12-12-2026: 1 frame per pass, CPU work 39 % of a frame, no errors.

Notes
- **Blitter DMA**: `bob_init` switches it on; a game that blits on its own must set DMACON bit 6 (BLTEN, `$8240`) - Robot V0.8 had it off, and a BWAIT then waits forever.
- `db_flip` + `fl_wait`: fl_wait also waits for a vertical blank after the flip, so a long frame never draws on the screen that is still showing (seen in the emulator test before the fix: objects drawn twice).
- `fl_install` reads the VBR only on a 68010+ (exec AttnFlags) through `Supervisor()`: the 68000 never runs that instruction; Enhanced editions on the ACA500 get the right vector table.
- `bob_draw` skips bobs that are not completely on screen; blit height (lines x planes) must stay under 1024.
- The harness now has a full area-mode blitter (A/B/C/D, shifts, masks, any minterm, descending), real level 3 interrupts for games with their own `$6c` vector, and allows writes to the interrupt vectors `$64-$7c`.
