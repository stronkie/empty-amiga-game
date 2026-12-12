;=============================================================================
;  Stronkie Soft engine - dblbuf.s: double buffering (68000)
;  Created By Mark Stronks, Stronkie Soft (c) 2026.
;
;  Draw the next picture on the hidden screen, then db_flip: the copper list
;  shows it from the next frame on, and you draw on the other one. No more
;  flicker or "tearing" of moving objects.
;
;    lea	screenA,a0	; chip RAM, both the same size
;    lea	screenB,a1
;    lea	cop_bpl,a2	; copper list: dc.w $e0,0,$e2,0,$e4,0,$e6,0,...
;    moveq	#5,d0		; bitplanes
;    move.l	#40,d1		; bytes to the next plane: interleaved = bytes per
;				; plane line (40), not interleaved = plane size
;    bsr	db_init		; shows A, draws on B
;  .loop	... draw on (db_draw) ...
;    bsr	db_flip
;    bsr	fl_wait		; after the vertical blank the old screen is free
;
;  db_flip writes the copper list straight away: the copper reads it at the
;  top of the next frame, before the first visible line. fl_wait then waits
;  until a vertical blank has really passed AFTER the flip (even when the
;  frame ran long), so you never draw on the screen that is still showing.
;  Never draw on db_show.
;=============================================================================
db_init:
	move.l	a0,db_show
	move.l	a1,db_draw
	move.l	a2,db_cop
	move.w	d0,db_planes
	move.l	d1,db_step
	move.l	a0,d0
	bra.s	db_poke

db_flip:
	move.l	d0,-(sp)
	move.l	db_draw,d0
	move.l	db_show,db_draw
	move.l	d0,db_show
	bsr.s	db_poke
	move.w	fl_count,fl_flipat	; fl_wait: wait for a VBL after this
	st	fl_flip
	move.l	(sp)+,d0
	rts

; d0 = screen to show
db_poke:
	movem.l	d0/d2/a0,-(sp)
	move.l	db_cop,a0
	move.w	db_planes,d2
	subq.w	#1,d2
.l	swap	d0
	move.w	d0,2(a0)
	swap	d0
	move.w	d0,6(a0)
	addq.l	#8,a0
	add.l	db_step,d0
	dbf	d2,.l
	movem.l	(sp)+,d0/d2/a0
	rts
