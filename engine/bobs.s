;=============================================================================
;  Stronkie Soft engine - bobs.s: fast blitter objects (68000)
;  Created By Mark Stronks, Stronkie Soft (c) 2026.
;
;  Moving objects ("bobs") drawn by the blitter in ONE blit for all planes
;  (interleaved bitplanes), with a mask, and "dirty rectangles": only the
;  places where a bob was drawn are restored from a clean background screen,
;  not the whole screen. Works with dblbuf.s (one restore list per buffer).
;
;  Screens are interleaved: line y of plane p is at y*bytes*planes + p*bytes.
;  Bob graphics and masks are interleaved the same way (the mask repeated
;  for every plane), width in words, NO extra word needed.
;
;    lea	background,a0	; clean picture (chip), same size as the screens
;    lea	screenA,a1	; buffer A of dblbuf
;    moveq	#40,d0		; bytes per plane line (320 pixels)
;    moveq	#5,d1		; planes
;    bsr	bob_init	; also builds tb_rows (tables.s) for 256 lines
;  frame:
;    bsr	bob_restore	; first: wipe last time's bobs of this buffer
;    lea	gfx,a0 / lea mask,a1 / x d0 / y d1 / width-in-words d2 /
;    height d3 / bsr bob_draw	; as many as you like
;    bsr	db_flip ...
;
;  bob_draw skips a bob that does not fit on the screen completely (the
;  game clips or keeps bobs inside; play fields have borders anyway).
;  Needs: tables.s (tb_rows), dblbuf.s (db_draw), engine_vars.s, BOB_MAX
;  (most bobs per frame, default 64) and TB_MAXROWS before engine_vars.s.
;=============================================================================
; (BOB_MAX and the BWAIT macro are in engine_macros.i)

; a0 = background, a1 = buffer A, d0.w = bytes per plane line, d1.w = planes
bob_init:
	movem.l	d0-d1,-(sp)
	move.w	#$8240,$dff096		; blitter DMA on (some games leave it off!)
	move.l	a0,bob_bg
	move.l	a1,bob_bufa
	move.w	d0,bob_bpr
	move.w	d1,bob_planes
	mulu.w	d1,d0
	move.w	d0,bob_row
	clr.w	bob_cnta
	clr.w	bob_cntb
	move.w	#TB_MAXROWS,d1
	bsr	tb_init
	movem.l	(sp)+,d0-d1
	rts

; -> a2 = restore entries, a3 = their counter (for the buffer being drawn)
bob_list:
	move.l	db_draw,a2
	cmp.l	bob_bufa,a2
	bne.s	.b
	lea	bob_rest_a,a2
	lea	bob_cnta,a3
	rts
.b	lea	bob_rest_b,a2
	lea	bob_cntb,a3
	rts

; put back the background where this buffer's bobs were last time
bob_restore:
	movem.l	d0-d2/a0-a5,-(sp)
	bsr.s	bob_list
	move.w	(a3),d2
	clr.w	(a3)
	subq.w	#1,d2
	bmi.s	.x
	lea	$dff000,a5
	move.l	bob_bg,a0
	move.l	db_draw,a1
	BWAIT
	move.l	#$09f00000,$40(a5)	; A -> D
	move.l	#$ffffffff,$44(a5)
.l	move.l	(a2)+,d0		; offset
	move.w	(a2)+,d1		; bltsize
	BWAIT
	move.w	(a2),$64(a5)		; A mod
	move.w	(a2)+,$66(a5)		; D mod
	lea	(a0,d0.l),a4
	move.l	a4,$50(a5)
	lea	(a1,d0.l),a4
	move.l	a4,$54(a5)
	move.w	d1,$58(a5)
	dbf	d2,.l
.x	movem.l	(sp)+,d0-d2/a0-a5
	rts

; a0 = graphics, a1 = mask, d0 = x, d1 = y, d2 = width (words), d3 = height
bob_draw:
	movem.l	d0-d7/a0-a5,-(sp)
	tst.w	d0
	bmi	.x
	tst.w	d1
	bmi	.x
	move.w	d1,d4
	add.w	d3,d4
	cmp.w	#TB_MAXROWS,d4
	bhi	.x
	move.w	d2,d4
	lsl.w	#4,d4
	add.w	d0,d4			; right edge
	move.w	bob_bpr,d5
	lsl.w	#3,d5
	cmp.w	d5,d4
	bhi	.x
	bsr	bob_list
	cmp.w	#BOB_MAX,(a3)
	bhs	.x
	; destination offset
	lea	tb_rows,a4
	add.w	d1,d1
	add.w	d1,d1
	move.l	(a4,d1.w),d6
	move.w	d0,d4
	lsr.w	#4,d4
	add.w	d4,d4
	ext.l	d4
	add.l	d4,d6			; d6 = offset in the screen
	; sizes
	move.w	d3,d5
	mulu.w	bob_planes,d5		; blit lines (all planes)
	cmp.w	#1023,d5
	bhi	.x
	lsl.w	#6,d5
	move.w	d2,d7
	addq.w	#1,d7			; one extra word for the shift
	or.w	d7,d5			; d5 = bltsize
	add.w	d7,d7
	move.w	bob_bpr,d4
	sub.w	d7,d4			; d4 = C/D modulo
	; remember for bob_restore
	move.w	(a3),d7
	addq.w	#1,(a3)
	lsl.w	#3,d7
	move.l	d6,(a2,d7.w)
	move.w	d5,4(a2,d7.w)
	move.w	d4,6(a2,d7.w)
	; blit: D = A ? B : C   (minterm $CA)
	lea	$dff000,a5
	move.l	db_draw,a2
	add.l	d6,a2
	and.w	#15,d0
	ror.w	#4,d0			; shift in bits 12-15
	move.w	d0,d1
	or.w	#$0fca,d0
	BWAIT
	move.w	d0,$40(a5)
	move.w	d1,$42(a5)
	move.l	#$ffff0000,$44(a5)	; last word masked off
	move.w	#-2,$64(a5)		; A mod
	move.w	#-2,$62(a5)		; B mod
	move.w	d4,$60(a5)
	move.w	d4,$66(a5)
	move.l	a1,$50(a5)		; A = mask
	move.l	a0,$4c(a5)		; B = graphics
	move.l	a2,$48(a5)		; C = screen
	move.l	a2,$54(a5)		; D = screen
	move.w	d5,$58(a5)
.x	movem.l	(sp)+,d0-d7/a0-a5
	rts
