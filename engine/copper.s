;=============================================================================
;  Stronkie Soft engine - copper.s: copper effects instead of CPU (68000)
;  Created By Mark Stronks, Stronkie Soft (c) 2026.
;
;  The copper changes colours on every line by itself: sky gradients,
;  raster bars, "more colours" behind a playfield - for free CPU time.
;
;    lea	cop_grad,a0	; room in the copper list (8 bytes a line + 4)
;    lea	sky_colours,a1	; one colour word per line
;    move.w	#$2c,d0		; first screen line (raw beam line, $2c = top)
;    move.w	#256,d1		; lines
;    move.w	#$180,d2	; colour register (COLOR00)
;    bsr	cop_gradient	; a0 = end of what it wrote
;    move.l	#$fffffffe,(a0)	; end of the list (or carry on writing)
;  Lines past 255 get the $ffdf wait automatically (PAL bottom part).
;=============================================================================
cop_gradient:
	movem.l	d0-d1/d3,-(sp)
	subq.w	#1,d1
	bmi.s	.x
.l	cmp.w	#256,d0
	bne.s	.w
	move.l	#$ffdffffe,(a0)+
.w	move.w	d0,d3
	lsl.w	#8,d3
	move.b	#$07,d3
	move.w	d3,(a0)+
	move.w	#$fffe,(a0)+
	move.w	d2,(a0)+
	move.w	(a1)+,(a0)+
	addq.w	#1,d0
	dbf	d1,.l
.x	movem.l	(sp)+,d0-d1/d3
	rts
