# Mark's rules for every Stronkie Soft Amiga game

## The machine
- Target: **Amiga 500, 68000 CPU (7 MHz), Kickstart 3.1, Workbench 3.1, 1 MB chip RAM** (8372A Fat Agnus: 512 KB mainboard + 512 KB trapdoor, both chip; no fast/slow RAM), joystick in port 2. Must also run on an A500 with an ACA500(plus) and in WinUAE - Mark tests on all three.
- An **Enhanced** edition (more chip RAM, faster CPU, ACA500 at 42 MHz, ...) goes on the SAME itch page as the normal game, never on its own page. It must say clearly what it needs and refuse to run (with a message) on a machine that is too small or slow.
- Write 68000 assembly (vasm, Motorola syntax, `-m68000 -Fhunkexe -kick1hunks`): no 68020+ instructions (no `muls.l/divu.l`, `extb.l`, bitfields, scaled index `(a0,d0.w*4)`, FPU), word/long access on even addresses. A game that needs a 68020 must be reworked to the 68000. Take over the system cleanly and give it back on exit (quit to Workbench works).
- Logic-heavy games (RTS, strategy) may use **C with vbcc** for the game rules (`vbcc/`, Mark's OK 20-12-2026 for Stronkie RTS), with the drawing and inner loops in 68000 assembly; compile with `-cpu=68000`.

## Names and credits
- Credit line everywhere: **"Created By Mark Stronks, Stronkie Soft"** (© year).
- The **Stronkie Soft logo** (`art/stronkiesoft_logo.png`) on the loading screen and on the title screen.
- Use own names for things: no trademarked game names in the game, files or itch page (e.g. "Man, don't get annoyed" style renames).
- Files: `Stronkies<Game>_V<x.y>.adf`, `..._V<x.y>_harddrive.zip`, `..._V<x.y>_WHDLoad.zip` (or .lha), `..._Demo.adf`, `..._Manual.pdf`, `..._Box.pdf`, `..._DiskLabels.pdf`. Multi-disk: `_Disk1`, `_Disk2`.
- Show the version number on the title or credits screen.

## Every game has
- The **Stronkie Soft boot intro** (`intro/`, SSIntro) before the game on the floppy versions: first line of the disk's startup-sequence (added from 27-11-2026, floppies first).
- A **free demo** (limited: a few levels / one event / one mode), with DEMO on the title and in the game, and a page at the end saying what the full game has. The demo stays frozen when the full game is updated.
- A **developer mode** with cheats and shortcuts, opened with **CTRL + ALT + D** (either ALT key; the same key in every Stronkie Soft game since 5 Dec 2026 - Mark's rule; press again to switch off) - **never F10**, never a typed word (the cheats GHOST in Ghost Zappers and MARK STRONKS in Tycoon stay as they are), because F10 quits WHDLoad. Show "DEV" on screen while it is on, and do not save records while it is on. Add the keys to `Stronkie Soft - Games, Developer Modes & Cheats.xlsx` in Dropbox\Amiga.
- A **hard disk installer** on the game disk (see `templates/installer/`) and a hard drive / CF card zip (a drawer with the game, its icon and the ReadMe).
- A **WHDLoad version** for every release (see `WHDLOAD.md`) - F10 quits.
- A **print kit**: instruction manual (A5 booklet PDF), 3D fold-up box (A3 PDF, with the system requirements) and disk labels (A4 PDF) - `printkit/`.
- **Music: always the Stronkie Music Kit** (`music/`, Mark's rule since 12-12-2026): the SMK player, the kit's
  instruments (real instruments + drums, no tiny beeper waves), songs written with `music/smk` (intro, verse, chorus,
  bridge, key change, dynamics, echo / harmony voices), mixed by the kit (title -21 LUFS, in-game -24 LUFS, left/right
  balanced, so effects and voices stay on top) and checked (`mix.automix` / `smk_check.py`: no CHECK lines). Send Mark
  the MP3 previews with the build. Music on/off key (M). Melodies: public domain or our own, never a film / game / pop theme.
- A ReadMe on the disk with controls, requirements and the changelog.
- **Speed (Mark's rule since 12-12-2026): use `engine/`**: a steady 50 Hz loop (`framelock.s`, music in the VBL hook), double buffering for anything that moves, blitter bobs / hardware sprites instead of CPU drawing, lookup tables instead of MULS/DIVS in loops, the DEV speed meter (`perf_set` from the DEV toggle), and a `budget` test in the harness before a release. Enhanced editions get the same changes as the normal game.
- Floppy builds are **packed** (`tools/pack`) so they load fast.

## Versions
- V0.x while in development, V1.0 (or V2.0) = "Final Release"; after that only bug fixes unless Mark asks for more.
- Every build gets a new version number and a changelog entry (what changed and why).
- Keep older ADFs in `previous versions/` in the repo.

## Never
- Never mention the GitHub repo or a GitHub link on itch pages, in readmes or game files (the full games are in the repos).
- Never use the built-in browser for itch - only the Claude in Chrome extension (on the "Feb2026" computer if several are connected).
