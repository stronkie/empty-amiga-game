;=============================================================================
;  Stronkie Soft engine - sprites.s: hardware sprites (68000)
;  Created By Mark Stronks, Stronkie Soft (c) 2026.
;
;  Hardware sprites cost no CPU or blitter time: use them for the player,
;  the mouse/joystick cursor, bullets and the score instead of bobs.
;  Sprite data (chip RAM): 2 control words, then 2 words per line, then 2
;  zero words. Standard screen window ($2c81): x 0..319, y 0..255.
;
;    lea	player_spr,a0
;    move.w	x,d0
;    move.w	y,d1
;    moveq	#16,d2		; height
;    bsr	spr_pos
;    lea	cop_spr,a0	; copper list: dc.w $120,0,$122,0 ... $13e,0
;    lea	spr_table,a1	; 8 longs: sprite data or a null sprite
;    bsr	spr_setptrs	; once (or when a sprite changes data)
;=============================================================================
spr_pos:
	movem.l	d0-d3,-(sp)
	add.w	#$80,d0			; hstart
	add.w	#$2c,d1			; vstart
	add.w	d1,d2			; vstop
	moveq	#0,d3
	btst	#8,d1
	beq.s	.a
	bset	#2,d3
.a	btst	#8,d2
	beq.s	.b
	bset	#1,d3
.b	lsr.w	#1,d0
	bcc.s	.c
	bset	#0,d3
.c	move.b	d1,(a0)
	move.b	d0,1(a0)
	move.b	d2,2(a0)
	move.b	d3,3(a0)
	movem.l	(sp)+,d0-d3
	rts

spr_setptrs:
	movem.l	d0-d1/a0-a1,-(sp)
	moveq	#7,d1
.l	move.l	(a1)+,d0
	swap	d0
	move.w	d0,2(a0)
	swap	d0
	move.w	d0,6(a0)
	addq.l	#8,a0
	dbf	d1,.l
	movem.l	(sp)+,d0-d1/a0-a1
	rts
