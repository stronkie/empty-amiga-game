;=============================================================================
;  Stronkie Music Kit (SMK) - ProTracker player for every Stronkie Soft game
;  68000 only (vasm -m68000), no interrupts, no OS. Created By Mark Stronks,
;  Stronkie Soft (c) 2026.
;
;  Plays 4-channel M.K. modules made by the kit (music/smk) or by ProTracker /
;  OpenMPT. Effects: 0 arpeggio, 1/2 slides, 3 portamento, 4 vibrato, 5, 6,
;  9 sample offset, A volume slide, B jump, C volume, D break, F speed + BPM,
;  E0 filter, E1/E2 fine slides, E9 retrigger, EA/EB fine volume, EC note
;  cut, ED note delay.
;
;  Use (see music/README.md):
;    include "smk_player.s"  in the code section
;    include "smk_vars.s"    in a bss section (any memory)
;    lea module,a0 / lea samples,a1 (or sub.l a1,a1: samples follow the
;        patterns) / bsr mt_init      - start a song
;    bsr smk_frame                    - once every frame (vertical blank)
;    bsr mt_end                       - stop
;    mt_mask: channels the music may use (bit set = music), e.g. #$d keeps
;        channel 1 free for a sound effect
;    mt_master: 0..64 master volume, smk_fade_to: d0 = target, d1 = frames
;    mt_ended: set when the song wrapped; mt_once <> 0: the song plays once
;        (a jingle) and mt_on is cleared at its end
;    mt_on (byte): $ff = playing (mt_init does not set it: st mt_on)
;  Timing uses the CIA-B TOD (counts screen lines), so the tempo is right on
;  every Amiga and the BPM from Fxx (>= 32) is honoured.
;  Needs: CUSTOM ($dff000) and DMACON/VHPOSR equates, nullspr (2 longs of
;  zero in chip memory) - all Stronkie Soft games have them.
;=============================================================================
CH_SPTR		equ	0
CH_SLEN		equ	4
CH_LPTR		equ	6
CH_LLEN		equ	10
CH_VOL		equ	12
CH_PER		equ	14
CH_TPT		equ	16
CH_TPS		equ	18
CH_VIBPOS	equ	20
CH_VIBCMD	equ	21
CH_CMD		equ	22
CH_SMP		equ	24
CH_NPER		equ	26
CH_DLY		equ	28
CH_OFFS		equ	30
CH_BPTR		equ	32
CH_BLEN		equ	36
CH_SIZE		equ	40

; a0 = module, a1 = sample bank (0 = the samples follow the patterns)
mt_init:
	clr.w	mt_pend
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	a0,mt_song
	moveq	#0,d0
	move.b	950(a0),d0
	move.w	d0,mt_songlen
	move.l	a1,d0
	bne.s	.bank
	lea	952(a0),a2		; highest pattern -> samples after it
	moveq	#127,d1
	moveq	#0,d2
.hp	move.b	(a2)+,d3
	cmp.b	d2,d3
	bls.s	.hn
	move.b	d3,d2
.hn	dbf	d1,.hp
	addq.w	#1,d2
	moveq	#10,d1
	lsl.l	d1,d2
	lea	1084(a0),a1
	add.l	d2,a1
.bank	lea	20(a0),a2
	lea	mt_samples,a3
	moveq	#30,d7
.smp	moveq	#0,d0
	move.w	22(a2),d0
	move.l	a1,(a3)
	moveq	#0,d1
	move.b	25(a2),d1
	move.w	d1,8(a3)
	moveq	#0,d1
	move.w	26(a2),d1
	moveq	#0,d2
	move.w	28(a2),d2
	cmp.w	#1,d2
	bls.s	.noloop
	move.l	a1,d3
	add.l	d1,d3
	add.l	d1,d3
	move.l	d3,10(a3)
	move.w	d2,14(a3)
	add.w	d2,d1
	move.w	d1,4(a3)
	bra.s	.nx
.noloop	move.l	#nullspr,10(a3)
	move.w	#1,14(a3)
	move.w	d0,4(a3)
.nx	add.l	d0,a1
	add.l	d0,a1
	lea	30(a2),a2
	lea	16(a3),a3
	dbf	d7,.smp
	lea	mt_chan,a0
	move.w	#4*CH_SIZE/2-1,d0
.cc	clr.w	(a0)+
	dbf	d0,.cc
	move.w	#6,mt_speed
	move.w	#5,mt_count
	clr.w	mt_pos
	clr.w	mt_row
	clr.w	mt_ended
	move.w	#125,mt_bpm
	move.w	#312,mt_lpt
	clr.w	mt_acc
	bsr	smk_readtod
	move.l	d0,mt_tod
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; stop the music (the sound effect channel is left alone)
mt_end:	movem.l	d0/a5,-(sp)
	clr.w	mt_pend
	lea	CUSTOM,a5
	moveq	#0,d0
	move.w	mt_mask,d0
	btst	#0,d0
	beq.s	.1
	clr.w	$a8(a5)
.1	btst	#1,d0
	beq.s	.2
	clr.w	$b8(a5)
.2	btst	#2,d0
	beq.s	.3
	clr.w	$c8(a5)
.3	btst	#3,d0
	beq.s	.4
	clr.w	$d8(a5)
.4	and.w	#$000f,d0
	move.w	d0,DMACON(a5)
	movem.l	(sp)+,d0/a5
	rts

; d0 = target master volume (0..64), d1 = frames
smk_fade_to:
	movem.l	d0-d2,-(sp)
	move.w	d0,mt_ftarget
	tst.w	d1
	bne.s	.s
	move.w	d0,mt_master
	clr.w	mt_fstep
	bra.s	.x
.s	move.w	mt_master,d2
	lsl.w	#8,d2
	move.w	d2,mt_m8
	lsl.w	#8,d0
	sub.w	d2,d0
	ext.l	d0
	divs.w	d1,d0
	bne.s	.n
	moveq	#1,d0
	tst.w	mt_ftarget
	bne.s	.n
	moveq	#-1,d0
.n	move.w	d0,mt_fstep
.x	movem.l	(sp)+,d0-d2
	rts

; d0.l = CIA-B TOD (24 bits, horizontal lines)
smk_readtod:
	moveq	#0,d0
	move.b	$bfda00,d0
	lsl.l	#8,d0
	move.b	$bfd900,d0
	lsl.l	#8,d0
	move.b	$bfd800,d0
	rts

; once a frame: the fade, then as many ticks as the BPM asks for
smk_frame:
	movem.l	d0-d7/a0-a6,-(sp)
	lea	CUSTOM,a5
	move.w	mt_fstep,d1
	beq.s	.nof
	move.w	mt_m8,d0
	add.w	d1,d0
	move.w	mt_ftarget,d2
	lsl.w	#8,d2
	tst.w	d1
	bmi.s	.dn
	cmp.w	d2,d0
	blt.s	.fs
	bra.s	.fe
.dn	cmp.w	d2,d0
	bgt.s	.fs
.fe	move.w	d2,d0
	clr.w	mt_fstep
.fs	move.w	d0,mt_m8
	lsr.w	#8,d0
	move.w	d0,mt_master
.nof	bsr	smk_loops		; loop pointers of last frame's notes
	tst.b	mt_on
	beq.s	.x
	bsr	smk_readtod
	move.l	mt_tod,d1
	move.l	d0,mt_tod
	sub.l	d1,d0
	and.l	#$ffffff,d0
	bne.s	.run
	move.w	mt_lpt,d0		; TOD stopped (emulator?): one frame of lines
	cmp.w	#313,d0
	bls.s	.add
	move.w	#313,d0
	bra.s	.add
.run	cmp.l	#313*5,d0
	bls.s	.add
	move.w	#313,d0			; a long stop (loading): carry on gently
.add	add.w	mt_acc,d0
	moveq	#3,d7			; at most 4 ticks a frame
.t	cmp.w	mt_lpt,d0
	blo.s	.done
	sub.w	mt_lpt,d0
	move.w	d0,mt_acc
	move.w	d7,-(sp)
	bsr	mt_music		; (uses every register)
	move.w	(sp)+,d7
	tst.b	mt_on
	beq.s	.x
	move.w	mt_acc,d0
	dbf	d7,.t
	moveq	#0,d0
.done	move.w	d0,mt_acc
.x	movem.l	(sp)+,d0-d7/a0-a6
	rts

; set the loop part of the notes started last time (mt_pend = channels)
smk_loops:
	move.w	mt_pend,d7
	beq.s	.x
	clr.w	mt_pend
	lea	mt_chan,a1
	lea	$a0(a5),a3
	moveq	#0,d6
.lp	btst	d6,d7
	beq.s	.l1
	move.l	CH_LPTR(a1),(a3)
	move.w	CH_LLEN(a1),4(a3)
.l1	lea	CH_SIZE(a1),a1
	lea	$10(a3),a3
	addq.w	#1,d6
	cmp.w	#4,d6
	bne.s	.lp
.x	rts

;---------------------------------------------------------------- one tick
mt_music:
	tst.w	mt_pend			; notes started in this same frame?
	beq.s	.np0
	bsr	mt_wait			; (only when the player catches up)
	bsr	smk_loops
.np0	addq.w	#1,mt_count
	move.w	mt_count,d0
	cmp.w	mt_speed,d0
	blo	mt_effects
	clr.w	mt_count
	move.l	mt_song,a0
	move.w	mt_pos,d0
	lea	952(a0),a2
	move.b	(a2,d0.w),d0
	and.w	#$ff,d0
	moveq	#10,d1
	lsl.l	d1,d0
	lea	1084(a0),a2
	add.l	d0,a2
	move.w	mt_row,d0
	lsl.w	#4,d0
	add.w	d0,a2
	lea	mt_chan,a1
	moveq	#0,d7			; channels to trigger
	moveq	#0,d6
	clr.w	mt_break
.ch	move.l	(a2)+,d0
	move.w	d0,d2
	and.w	#$0fff,d2
	move.w	d2,CH_CMD(a1)
	move.l	d0,d1
	swap	d1
	move.w	d1,d3
	and.w	#$0fff,d3		; period
	and.w	#$f000,d1
	lsr.w	#8,d1
	move.w	d0,d4
	lsr.w	#8,d4
	lsr.w	#4,d4
	or.w	d4,d1			; sample number
	beq.s	.nos
	move.w	d1,CH_SMP(a1)
	subq.w	#1,d1
	lsl.w	#4,d1
	lea	mt_samples,a3
	add.w	d1,a3
	move.l	(a3),CH_SPTR(a1)
	move.l	(a3),CH_BPTR(a1)
	move.w	4(a3),CH_SLEN(a1)
	move.w	4(a3),CH_BLEN(a1)
	move.w	8(a3),CH_VOL(a1)
	move.l	10(a3),CH_LPTR(a1)
	move.w	14(a3),CH_LLEN(a1)
.nos	move.w	d2,d4
	and.w	#$0f00,d4		; effect << 8
	moveq	#0,d5
	move.b	d2,d5			; parameter
	clr.w	CH_DLY(a1)
	tst.w	d3
	beq	.nop
	cmp.w	#$0300,d4
	beq	.tp
	cmp.w	#$0500,d4
	beq	.tp
	; a new note: 9xx sample offset
	cmp.w	#$0900,d4
	bne.s	.no9
	tst.w	d5
	beq.s	.o9
	move.w	d5,CH_OFFS(a1)
.o9	move.w	CH_OFFS(a1),d0
	lsl.w	#7,d0			; words
	move.l	CH_BPTR(a1),a3
	move.w	CH_BLEN(a1),d1
	cmp.w	d1,d0
	blo.s	.o9b
	move.w	d1,d0
	subq.w	#1,d0
.o9b	sub.w	d0,d1
	move.w	d1,CH_SLEN(a1)
	add.w	d0,d0
	add.w	d0,a3
	move.l	a3,CH_SPTR(a1)
.no9	; EDx note delay: trigger later
	cmp.w	#$0e00,d4
	bne.s	.now
	move.w	d5,d0
	and.w	#$f0,d0
	cmp.w	#$d0,d0
	bne.s	.now
	move.w	d5,d0
	and.w	#$f,d0
	beq.s	.now
	move.w	d0,CH_DLY(a1)
	move.w	d3,CH_NPER(a1)
	bra.s	.nop
.now	move.w	d3,CH_PER(a1)
	move.w	d3,CH_NPER(a1)
	clr.b	CH_VIBPOS(a1)
	bset	d6,d7
	bra.s	.nop
.tp	move.w	d3,CH_TPT(a1)
.nop	lsr.w	#8,d4
	cmp.w	#$c,d4
	bne.s	.e1
	cmp.w	#64,d5
	bls.s	.v
	moveq	#64,d5
.v	move.w	d5,CH_VOL(a1)
	bra	.edone
.e1	cmp.w	#$f,d4
	bne.s	.e2
	tst.w	d5
	beq	.edone
	cmp.w	#32,d5
	bhs.s	.bpm
	move.w	d5,mt_speed
	bra	.edone
.bpm	move.w	d5,mt_bpm		; lines a tick = 39062 / BPM
	move.l	#39062,d0
	divu.w	d5,d0
	move.w	d0,mt_lpt
	bra	.edone
.e2	cmp.w	#3,d4
	bne.s	.e3
	tst.w	d5
	beq	.edone
	move.w	d5,CH_TPS(a1)
	bra	.edone
.e3	cmp.w	#4,d4
	bne.s	.e4
	move.b	CH_VIBCMD(a1),d0
	move.b	d5,d1
	and.b	#$0f,d1
	beq.s	.v1
	and.b	#$f0,d0
	or.b	d1,d0
.v1	move.b	d5,d1
	and.b	#$f0,d1
	beq.s	.v2
	and.b	#$0f,d0
	or.b	d1,d0
.v2	move.b	d0,CH_VIBCMD(a1)
	bra	.edone
.e4	cmp.w	#$d,d4
	bne.s	.e5
	move.w	d5,d0
	lsr.w	#4,d0
	mulu.w	#10,d0
	and.w	#$f,d5
	add.w	d5,d0
	move.w	d0,mt_brow
	move.w	#1,mt_break
	bra	.edone
.e5	cmp.w	#$b,d4
	bne.s	.e6
	subq.w	#1,d5
	move.w	d5,mt_pos
	clr.w	mt_brow
	move.w	#1,mt_break
	bra	.edone
.e6	cmp.w	#$e,d4
	bne	.edone
	move.w	d5,d0
	lsr.w	#4,d0
	and.w	#$f,d5
	tst.w	d0
	bne.s	.ee1
	bclr	#1,$bfe001		; E00 filter on (power LED bright)
	tst.w	d5
	beq	.edone
	bset	#1,$bfe001		; E01 filter off
	bra	.edone
.ee1	cmp.w	#1,d0
	bne.s	.ee2
	sub.w	d5,CH_PER(a1)
	cmp.w	#113,CH_PER(a1)
	bge	.edone
	move.w	#113,CH_PER(a1)
	bra	.edone
.ee2	cmp.w	#2,d0
	bne.s	.eea
	add.w	d5,CH_PER(a1)
	cmp.w	#856,CH_PER(a1)
	ble	.edone
	move.w	#856,CH_PER(a1)
	bra	.edone
.eea	cmp.w	#$a,d0
	bne.s	.eeb
	add.w	d5,CH_VOL(a1)
	cmp.w	#64,CH_VOL(a1)
	bls	.edone
	move.w	#64,CH_VOL(a1)
	bra	.edone
.eeb	cmp.w	#$b,d0
	bne	.edone
	sub.w	d5,CH_VOL(a1)
	bpl	.edone
	clr.w	CH_VOL(a1)
.edone	lea	CH_SIZE(a1),a1
	addq.w	#1,d6
	cmp.w	#4,d6
	bne	.ch
	; start the new notes (only on the music's channels)
	and.w	mt_mask,d7
	move.w	d7,DMACON(a5)
	lea	mt_chan,a1
	lea	$a0(a5),a3
	moveq	#0,d6
.hw	btst	d6,mt_mask+1
	beq.s	.h2
	btst	d6,d7
	beq.s	.h1
	move.l	CH_SPTR(a1),(a3)
	move.w	CH_SLEN(a1),4(a3)
.h1	move.w	CH_PER(a1),6(a3)
	bsr	mt_vol
.h2	lea	CH_SIZE(a1),a1
	lea	$10(a3),a3
	addq.w	#1,d6
	cmp.w	#4,d6
	bne.s	.hw
	tst.w	d7
	beq.s	.nodma
	bsr	mt_wait
	move.w	d7,d0
	or.w	#$8000,d0
	move.w	d0,DMACON(a5)
	; the loop pointers go in at the next frame (smk_loops): Paula has
	; long taken the new start by then - saves a 5-line wait every row
	or.w	d7,mt_pend
.nodma	tst.w	mt_break
	beq.s	.nb
	move.w	mt_brow,mt_row
	bra.s	.np
.nb	addq.w	#1,mt_row
	cmp.w	#64,mt_row
	blo.s	.r
	clr.w	mt_row
.np	addq.w	#1,mt_pos
	move.w	mt_pos,d0
	cmp.w	mt_songlen,d0
	blo.s	.r
	clr.w	mt_pos
	move.w	#1,mt_ended
	tst.w	mt_once
	beq.s	.r
	clr.b	mt_on			; a jingle: stops at its end
	bsr	mt_end
.r	rts

; a1 = channel, a3 = Paula channel: volume x master
mt_vol:	move.w	CH_VOL(a1),d0
	mulu.w	mt_master,d0
	lsr.w	#6,d0
	move.w	d0,8(a3)
	rts

; about 5 lines: lets Paula take a new sample start
mt_wait:
	movem.l	d0-d1,-(sp)
	moveq	#4,d1
.a	move.b	CUSTOM+VHPOSR,d0
.b	cmp.b	CUSTOM+VHPOSR,d0
	beq.s	.b
	dbf	d1,.a
	movem.l	(sp)+,d0-d1
	rts

; a1 = channel, a3 = Paula channel, d0 = channel number: start the note again
mt_retrig:
	movem.l	d0-d1,-(sp)
	moveq	#0,d1
	bset	d0,d1
	move.w	d1,DMACON(a5)
	move.w	CH_PER(a1),6(a3)
	bsr	mt_vol
	bsr	mt_wait
	move.l	CH_SPTR(a1),(a3)
	move.w	CH_SLEN(a1),4(a3)
	or.w	#$8000,d1
	move.w	d1,DMACON(a5)
	bsr	mt_wait
	move.l	CH_LPTR(a1),(a3)
	move.w	CH_LLEN(a1),4(a3)
	movem.l	(sp)+,d0-d1
	rts

;---------------------------------------------------------- ticks 1..speed-1
mt_effects:
	lea	mt_chan,a1
	lea	$a0(a5),a3
	moveq	#0,d7			; channel number
.ch	btst	d7,mt_mask+1
	beq	.next
	move.w	CH_CMD(a1),d2
	moveq	#0,d5
	move.b	d2,d5
	move.w	d2,d4
	lsr.w	#8,d4
	cmp.w	#$e,d4
	bne.s	.notE
	; E9x retrigger, ECx cut, EDx delay
	move.w	d5,d0
	lsr.w	#4,d0
	and.w	#$f,d5
	cmp.w	#9,d0
	bne.s	.ec
	tst.w	d5
	beq	.out
	moveq	#0,d1
	move.w	mt_count,d1
	divu.w	d5,d1
	swap	d1
	tst.w	d1
	bne	.out
	move.w	d7,d0
	bsr	mt_retrig
	bra	.next
.ec	cmp.w	#$c,d0
	bne.s	.ed
	cmp.w	mt_count,d5
	bne	.out
	clr.w	CH_VOL(a1)
	bra	.out
.ed	cmp.w	#$d,d0
	bne	.out
	move.w	CH_DLY(a1),d1
	beq	.out
	cmp.w	mt_count,d1
	bne	.next
	clr.w	CH_DLY(a1)
	move.w	CH_NPER(a1),CH_PER(a1)
	clr.b	CH_VIBPOS(a1)
	move.w	d7,d0
	bsr	mt_retrig
	bra	.next
.notE	move.w	CH_PER(a1),d3
	beq	.next
	tst.w	d4
	bne.s	.f1
	tst.w	d5
	beq	.out
	moveq	#0,d0
	move.w	mt_count,d0
	divu.w	#3,d0
	swap	d0
	tst.w	d0
	beq	.out
	cmp.w	#1,d0
	bne.s	.a2
	lsr.w	#4,d5
	bra.s	.a3
.a2	and.w	#$f,d5
.a3	lea	mt_periods,a0
	moveq	#0,d0
.fi	cmp.w	(a0,d0.w),d3
	bhs.s	.fo
	addq.w	#2,d0
	cmp.w	#35*2,d0
	blo.s	.fi
.fo	add.w	d5,d5
	add.w	d5,d0
	cmp.w	#35*2,d0
	bls.s	.a4
	moveq	#35*2,d0
.a4	move.w	(a0,d0.w),6(a3)
	bra	.vol
.f1	cmp.w	#1,d4
	bne.s	.f2
	sub.w	d5,d3
	cmp.w	#113,d3
	bge.s	.s1
	moveq	#113,d3
.s1	move.w	d3,CH_PER(a1)
	bra	.out
.f2	cmp.w	#2,d4
	bne.s	.f3
	add.w	d5,d3
	cmp.w	#856,d3
	ble.s	.s1
	move.w	#856,d3
	bra.s	.s1
.f3	cmp.w	#3,d4
	beq.s	.tp
	cmp.w	#5,d4
	bne.s	.f4
	bsr	.tp0
	bra	.vs
.tp	bsr	.tp0
	bra	.vol
.f4	cmp.w	#4,d4
	beq.s	.vib
	cmp.w	#6,d4
	bne.s	.f5
	bsr	.vib0
	bra	.vs
.vib	bsr	.vib0
	bra	.vol
.f5	cmp.w	#$a,d4
	beq	.vs
	bra	.out
.tp0	move.w	CH_TPT(a1),d0
	beq.s	.tpx
	move.w	CH_TPS(a1),d1
	cmp.w	d0,d3
	beq.s	.tpx
	blo.s	.up
	sub.w	d1,d3
	cmp.w	d0,d3
	bge.s	.tps
	move.w	d0,d3
	bra.s	.tps
.up	add.w	d1,d3
	cmp.w	d0,d3
	ble.s	.tps
	move.w	d0,d3
.tps	move.w	d3,CH_PER(a1)
.tpx	move.w	d3,6(a3)
	rts
.vib0	moveq	#0,d0
	move.b	CH_VIBPOS(a1),d0
	move.w	d0,d1
	and.w	#31,d1
	lea	mt_vibtab,a0
	moveq	#0,d6
	move.b	(a0,d1.w),d6
	moveq	#0,d1
	move.b	CH_VIBCMD(a1),d1
	and.w	#$f,d1
	mulu.w	d1,d6
	lsr.w	#7,d6
	btst	#5,d0
	beq.s	.vp
	neg.w	d6
.vp	add.w	d3,d6
	move.w	d6,6(a3)
	move.b	CH_VIBCMD(a1),d1
	lsr.b	#4,d1
	add.b	d1,d0
	and.b	#63,d0
	move.b	d0,CH_VIBPOS(a1)
	rts
.vs	move.w	d5,d0
	lsr.w	#4,d0
	beq.s	.vd
	add.w	d0,CH_VOL(a1)
	cmp.w	#64,CH_VOL(a1)
	bls.s	.vol
	move.w	#64,CH_VOL(a1)
	bra.s	.vol
.vd	and.w	#$f,d5
	sub.w	d5,CH_VOL(a1)
	bpl.s	.vol
	clr.w	CH_VOL(a1)
	bra.s	.vol
.out	move.w	CH_PER(a1),6(a3)
.vol	bsr	mt_vol
.next	lea	CH_SIZE(a1),a1
	lea	$10(a3),a3
	addq.w	#1,d7
	cmp.w	#4,d7
	bne	.ch
	rts

mt_periods:
	dc.w	856,808,762,720,678,640,604,570,538,508,480,453
	dc.w	428,404,381,360,339,320,302,285,269,254,240,226
	dc.w	214,202,190,180,170,160,151,143,135,127,120,113
mt_vibtab:
	dc.b	0,24,49,74,97,120,141,161,180,197,212,224,235,244,250,253
	dc.b	255,253,250,244,235,224,212,197,180,161,141,120,97,74,49,24
	even
