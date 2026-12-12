;=============================================================================
;  engine_test.s - test/demo of the Stronkie Soft engine (68000, KS 3.1)
;  32 masked bobs on a 5-plane interleaved screen with double buffering,
;  dirty-rectangle restore, a steady 50 Hz loop (framelock), sine tables,
;  a hardware sprite, a copper sky gradient and the DEV speed meter.
;  Created By Mark Stronks, Stronkie Soft (c) 2026.
;  vasmm68k_mot -m68000 -Fhunkexe -kick1hunks -I.. -o build/EngineTest engine_test.s
;=============================================================================
TB_MAXROWS	equ	256
BOB_MAX		equ	40
	include	"engine/engine_macros.i"
NBOBS		equ	20
BPR		equ	40		; bytes per plane line
PLANES		equ	5
ROW		equ	BPR*PLANES
SCRSIZE		equ	ROW*256
	ifnd	RUNFRAMES
RUNFRAMES	equ	3000
	endc

	section	code,code
start:
	move.l	4.w,a6
	jsr	-132(a6)		; Forbid
	lea	$dff000,a5
	move.w	$02(a5),old_dma
	move.w	$1c(a5),old_int
	; build background, bob gfx, copper list
	bsr	make_bg
	bsr	make_bob
	bsr	make_copper
	; engine
	lea	screen_a,a0
	lea	screen_b,a1
	lea	cop_bpl,a2
	moveq	#PLANES,d0
	moveq	#BPR,d1
	bsr	db_init
	lea	background,a0
	lea	screen_a,a1
	moveq	#BPR,d0
	moveq	#PLANES,d1
	bsr	bob_init
	; both buffers start as the background
	lea	background,a0
	lea	screen_a,a1
	lea	screen_b,a2
	move.w	#SCRSIZE/4-1,d0
.cp	move.l	(a0),(a1)+
	move.l	(a0)+,(a2)+
	dbf	d0,.cp
	lea	spr_ptrs,a1
	lea	cop_spr,a0
	bsr	spr_setptrs
	move.w	#$0004,perf_bg
	moveq	#1,d0
	bsr	perf_set		; meter on (DEV mode in a game)
	; take over the display
	move.w	#$7fff,$9a(a5)
	move.w	#$7fff,$96(a5)
	move.l	#copper,$80(a5)
	move.w	d0,$88(a5)
	move.w	#$83e0,$96(a5)		; DMA: master, bitplanes, copper, blitter, sprites
	sub.l	a0,a0
	bsr	fl_install
	clr.l	frames
	clr.w	angle

	bsr	fl_wait
main_loop:				; (the budget test measures from here to fl_wait)
	PERF	PERF_LOGIC
	move.w	d0,d7
	add.w	d0,steps_total
	subq.w	#1,d7
.step	bsr	game_step		; one 1/50 s of game logic
	dbf	d7,.step
	PERF	PERF_DRAW
	bsr	bob_restore
	bsr	draw_bobs
	PERF	PERF_BLIT
	BWAIT
	bsr	db_flip
	addq.l	#1,frames
	cmp.l	#RUNFRAMES,frames
	bhs.s	.end
	PERF_IDLE
	bsr	fl_wait
	bra	main_loop
.end

	bsr	fl_remove
	move.w	#$7fff,$96(a5)
	move.w	old_dma,d0
	or.w	#$8000,d0
	move.w	d0,$96(a5)
	move.w	old_int,d0
	or.w	#$c000,d0
	move.w	d0,$9a(a5)
	move.l	4.w,a6
	jsr	-138(a6)		; Permit
	moveq	#0,d0
	rts

game_step:
	addq.w	#1,angle
	; the sprite goes left and right
	move.w	angle,d0
	add.w	d0,d0
	bsr	tb_sin
	asr.w	#7,d0			; -128..128
	add.w	#152,d0
	moveq	#40,d1
	moveq	#16,d2
	lea	sprite0,a0
	bsr	spr_pos
	rts

draw_bobs:
	moveq	#NBOBS-1,d7
	moveq	#0,d6			; phase
.b	move.w	angle,d0
	add.w	d6,d0
	move.w	d0,d5
	bsr	tb_sin
	muls.w	#136,d0
	swap	d0			; >>16 (x2 = >>14 * 136 / 4 ... radius 34*4)
	asl.w	#2,d0
	add.w	#152,d0			; x
	move.w	d0,d4
	move.w	d5,d0
	add.w	d5,d0
	bsr	tb_cos
	muls.w	#100,d0
	swap	d0
	asl.w	#2,d0
	add.w	#120,d0			; y
	move.w	d0,d1
	move.w	d4,d0
	lea	bob_gfx,a0
	lea	bob_mask,a1
	moveq	#1,d2			; 1 word = 16 pixels
	moveq	#16,d3
	bsr	bob_draw
	addq.w	#8,d6
	dbf	d7,.b
	rts

make_bg:
	lea	background,a0
	moveq	#0,d1			; line
.y	moveq	#PLANES-1,d2
	moveq	#0,d3			; plane
.p	move.w	d1,d0
	lsr.w	#3,d0
	btst	d3,d0			; stripes: colour = line / 8 (low 5 bits)
	sne	d4
	ext.w	d4
	moveq	#BPR/2-1,d5
.x	move.w	d4,(a0)+
	dbf	d5,.x
	addq.w	#1,d3
	dbf	d2,.p
	addq.w	#1,d1
	cmp.w	#256,d1
	blo.s	.y
	rts

; a 16x16 ball: colour 31 (all planes), mask = the ball, both interleaved
make_bob:
	lea	ball,a0
	lea	bob_gfx,a1
	lea	bob_mask,a2
	moveq	#15,d1
.l	move.w	(a0)+,d0
	moveq	#PLANES-1,d2
.p	move.w	d0,(a1)+
	move.w	d0,(a2)+
	dbf	d2,.p
	dbf	d1,.l
	rts

make_copper:
	lea	cop_grad,a0
	lea	sky,a1
	move.w	#$2c,d0
	move.w	#32,d1
	move.w	#$182,d2		; colour 1 changes per line at the top
	bsr	cop_gradient
	move.l	#$fffffffe,(a0)
	; sky table
	lea	sky,a1
	moveq	#31,d1
	moveq	#0,d0
.s	move.w	d0,(a1)+
	addq.w	#$001,d0
	btst	#1,d1
	beq.s	.n
	add.w	#$010,d0
.n	dbf	d1,.s
	rts

	include	"engine/framelock.s"
	include	"engine/dblbuf.s"
	include	"engine/tables.s"
	include	"engine/bobs.s"
	include	"engine/sprites.s"
	include	"engine/copper.s"
	include	"engine/perf.s"
	include	"engine/tables_gen.i"

ball:	dc.w	$07e0,$1ff8,$3ffc,$7ffe,$7ffe,$ffff,$ffff,$ffff
	dc.w	$ffff,$ffff,$ffff,$7ffe,$7ffe,$3ffc,$1ff8,$07e0

	section	vars,bss
old_dma	ds.w	1
old_int	ds.w	1
angle	ds.w	1
steps_total ds.w	1
frames	ds.l	1
sky	ds.w	32
	include	"engine/engine_vars.s"

	section	chipdata,data_c
copper:	dc.w	$008e,$2c81,$0090,$2cc1,$0092,$0038,$0094,$00d0
	dc.w	$0100,$5200,$0102,0,$0104,$0024
	dc.w	$0108,ROW-BPR,$010a,ROW-BPR	; interleaved modulos
	dc.w	$0180,$0004,$0182,$0fff,$0184,$02d1,$0186,$03c1,$0188,$04b2,$018a,$05a2,$018c,$0693,$018e,$0783
	dc.w	$0190,$0874,$0192,$0964,$0194,$0a55,$0196,$0b45,$0198,$0c36,$019a,$0d26,$019c,$0e17,$019e,$0f07
	dc.w	$01a0,$00f8,$01a2,$01e8,$01a4,$02d9,$01a6,$03c9,$01a8,$04ba,$01aa,$05aa,$01ac,$069b,$01ae,$078b
	dc.w	$01b0,$087c,$01b2,$096c,$01b4,$0a5d,$01b6,$0b4d,$01b8,$0c3e,$01ba,$0d2e,$01bc,$0e1f,$01be,$0ff0
cop_spr:	dc.w	$120,0,$122,0,$124,0,$126,0,$128,0,$12a,0,$12c,0,$12e,0
	dc.w	$130,0,$132,0,$134,0,$136,0,$138,0,$13a,0,$13c,0,$13e,0
cop_bpl:	dc.w	$e0,0,$e2,0,$e4,0,$e6,0,$e8,0,$ea,0,$ec,0,$ee,0,$f0,0,$f2,0
cop_grad:	ds.b	32*8+8
	even
spr_ptrs:	dc.l	sprite0,nullspr,nullspr,nullspr,nullspr,nullspr,nullspr,nullspr
sprite0:	dc.w	0,0
	rept	16
	dc.w	$ffff,$0ff0
	endr
	dc.w	0,0
nullspr:	dc.l	0,0

	section	chipbss,bss_c
background	ds.b	SCRSIZE
screen_a	ds.b	SCRSIZE
screen_b	ds.b	SCRSIZE
bob_gfx		ds.w	16*PLANES
bob_mask	ds.w	16*PLANES
