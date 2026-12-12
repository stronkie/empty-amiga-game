# Stronkie Music Kit (SMK) - the music for every Stronkie Soft Amiga game

Mark's rule (12-12-2026): **every Amiga game uses this kit for its music.** No more
beeper tunes (tiny 16-64 byte waves on 3 channels, no drums, every note the same
volume). Music made with the kit sounds like a real 90s Amiga release, is mixed at
the right volume under the sound effects, and is checked before it goes in a build.
First used in Christmas Chaos V0.4.

| | |
|---|---|
| `player/smk_player.s` + `smk_vars.s` | the 68000 ProTracker player (include it, see below) |
| `smk/instruments.py` | 27 instruments made from scratch (no samples of other people) |
| `smk/song.py` | the composer: song = parts with melody, chords, instruments, styles, dynamics |
| `smk/render.py` | plays a module like an A500 (Paula, hard stereo, the A500 filters) |
| `smk/mix.py` | balances left/right, sets the loudness, checks the song, writes MP3 previews |
| `smk_check.py` | check any .mod: `python3 smk_check.py song.mod [menu|game|jingle] [--mp3 out.mp3]` |
| `template/make_music.py` | start of a new game's music script: copy it to the game's `tools/` |

## The 10 rules the kit takes care of
1. **One shared player** with all 4 channels and the effects musicians use: arpeggio,
   slides, portamento, vibrato, sample offset (9), volume slides, speed + **BPM** (F),
   filter (E0), fine slides (E1/E2), retrigger (E9), fine volume (EA/EB), note cut (EC),
   note delay (ED). Modules also load in ProTracker / OpenMPT, so Mark can edit them.
2. **Real instruments**: an attack (pluck, bow, breath, hammer) + a loop, made in
   `instruments.py`: flute, music box, glockenspiel, strings, choir, horn, brass,
   e-piano, harp, pizzicato, bass, slap bass, pad, tubular bell, PWM lead, and drums
   (kick, snare, brushes, hi-hats, shaker, sleigh bells, crash, toms, timpani,
   orchestra hit, clap). A game's bank is 60-100 KB of chip RAM, shared by all songs.
3. **Drums and a groove** in every song (drum styles in `song.py`: pop, rock, drive,
   swing, brushes, march, waltz, jingle, boss, ...), fills before a new part, a crash on it.
4. **The right volume**: the mixer sets each song's master volume so the title sits at
   -21 LUFS and in-game music at -24 LUFS; sound effects stay on top. Instruments
   are loudness-matched, so a flute is not 10 dB louder than a choir.
5. **Expression**: louder downbeats, softer phrase ends, delayed vibrato on long
   notes, soft releases, swelling pads, crescendos (`level` / `grow` per part).
6. **Stereo balance**: Paula plays channels 0 + 3 left, 1 + 2 right (lead + bass left,
   voice 2 + drums right); the mixer evens the sides out within 1.5 dB.
7. **Song structure**: intro (plays once), verse, chorus, bridge, a key change (`tr`),
   2-3 minutes before the loop; the loop jumps back to the first real part.
8. **Amiga tricks**: echo voice, harmony voice, counter melody, chord arpeggios,
   broken-chord bells, walking / galloping basses.
9. **The filter on purpose**: `Song(..., filter=False)` turns the A500 low-pass off for
   bright songs; `True` (default) keeps it on for warm ones.
10. **Check before building**: `mix.automix()` prints loudness, loudness range (the
   song must rise and fall: LRA >= 5 LU), balance and tone (not harsh, not muddy) and
   writes an MP3 preview of every song. Send Mark the MP3s with the build.

## Using it in a game (68000)
```asm
	; code section
	include	"smk_player.s"
	; a bss section
	include	"smk_vars.s"
	; chip data: the sample bank (build/samples.bin from the music script) and
	; nullspr: dc.l 0,0

	move.w	#$f,mt_mask		; all 4 channels (#$d keeps channel 1 for effects)
	lea	song,a0			; module (header + patterns)
	lea	samplebank,a1		; shared bank (or sub.l a1,a1: samples follow the patterns)
	bsr	mt_init
	move.w	#40,mt_master		; the master volume the music script printed for this song
	st	mt_on
	...
	bsr	smk_frame		; once every frame
	...
	moveq	#0,d0			; fade out over 50 frames
	moveq	#50,d1
	bsr	smk_fade_to
	bsr	mt_end			; stop
```
Assemble with `-I $AMIGA_TK/music/player`. The player keeps time with the CIA-B TOD
(screen lines), so the tempo is right on every Amiga, in WinUAE and under WHDLoad.
For a jingle set `mt_once` to 1 before `st mt_on`: the player stops at the end.

## Writing a song (Python)
```python
sys.path.insert(0, os.path.join(os.environ['AMIGA_TK'], 'music'))
from smk import Song, P, M, mix
BANK = ['flute', 'strings', 'choir', 'horn', 'harp', 'bass', 'kick', 'snare', 'hat', 'ohat', 'crash', 'tom']
s = Song('Title', BANK, bpm=128)            # bar=16 (4/4) or bar=12 (3/4)
#   channels=4 (default), 3 (lead, voice, bass+drums: channel 3 free for effects, mask $7)
#   or 2 (lead + bass/drums: channels 2 + 3 free, mask $3)
s.add(P(4, chords=['C', 'Am', 'F', 'G'], voice='harpbells', vinst='harp', drums='tick', bass='root',
        level=0.45, grow=0.7))                                       # intro, plays once
s.add(P(8, melody=M('E4:4 G4:4 C5:8 ...'), lead='flute', chords=[...], voice='echo',
        drums='pop', bass='walk', level=0.65), loop_here=True)       # verse
s.add(P(8, melody=..., lead='horn', voice='harm', vinst='choir', drums='rock', bass='pump', level=0.95))
s.add(P(8, melody=..., lead='brass', voice='counter', counter=M('...'), vinst='strings', tr=2, level=1.0))
s.build()
rep, st, rate = mix.automix(s, 'menu')     # 'menu' title music, 'game' in-game, 'jingle'
data, core_len = s.module()                 # full .mod / header + patterns only (shared bank)
mix.preview(st, rate, 'title.mp3', measured=rep['lufs'])
```
Part options: `melody` (`M('note:rows ...')`, 4 rows a beat, `-` rest, `~` tie),
`chords` (one a bar, `'C|G'` = two in a bar, `'C/E'` slash chords, m 7 maj7 6 sus dim ...),
`lead` + `lead_oct`, `voice` = echo / harm / counter / arp / pad / bells / harpbells / broken
(+ `vinst`, `delay`, `step`, `counter`), `drums` (style name), `bass` = root / two / walk /
bounce / pump / waltz / waltz1 / oct16 / gallop (+ `binst`), `tr` (key change in
semitones), `level` + `grow` (dynamics), `crash`, `fill`, `end_crash`, `staccato`.

Every melody must be public domain (traditional, or the composer died more than 70
years ago) or our own. Never a film or game theme, never a pop song.
