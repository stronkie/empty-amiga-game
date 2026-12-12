;=============================================================================
;  Stronkie Soft engine - blit.s: blitter drawing for interleaved screens
;  Created By Mark Stronks, Stronkie Soft (c) 2026.
;
;  The everyday drawing jobs done by the blitter instead of the 68000:
;  filled boxes, clearing, copying parts of a background back, 16x16 tiles
;  and masked 16x16 overlays. While the blitter works the CPU can go on.
;
;  Screens are INTERLEAVED (like bobs.s): line y of plane p starts at
;  y * bl_row + p * bl_bpr, so a blit over all planes is ONE blit.
;  Tiles/overlays are interleaved the same way: row 0 plane 0, row 0
;  plane 1, ... (one word per plane line); an overlay mask is repeated
;  for every plane.
;
;    moveq #40,d0 / moveq #5,d1 / move.w #256,d2 / bsr bl_init
;    a1 = screen for all calls below
;    bl_fill      d0 x, d1 y, d2 w, d3 h, d4 colour   (pixel exact)
;    bl_copy      a0 = source screen (same layout), d0-d3 as bl_fill
;    bl_clear     whole screen to colour 0
;    bl_copyall   a0 -> a1, whole screen
;    bl_tile16    a0 = tile, a1 = address in the screen (word aligned)
;    bl_cookie16  a0 = tile, a2 = mask, a1 = address (word aligned)
;  CPU code that draws on a screen the blitter may still be busy with
;  must do BWAIT first (engine_macros.i).
;  Needs tables.s (tb_rows), engine_vars.s, TB_MAXROWS >= screen lines.
;=============================================================================

; d0.w = bytes per plane line, d1.w = planes, d2.w = lines
bl_init:
	movem.l	d0-d2,-(sp)
	move.w	#$8240,$dff096		; blitter DMA on
	move.w	d0,bl_bpr
	move.w	d1,bl_planes
	move.w	d2,bl_lines
	mulu.w	d1,d0
	move.w	d0,bl_row
	move.w	d2,d1
	bsr	tb_init			; tb_rows[y] = y * bytes per screen line
	movem.l	(sp)+,d0-d2
	rts

; d0 x, d1 y, d2 w -> a0 = first word in screen a1, d5 = words, d6 FWM, d7 LWM
bl_area:
	lea	tb_rows,a0
	move.w	d1,d5
	add.w	d5,d5
	add.w	d5,d5
	move.l	(a0,d5.w),d5
	move.w	d0,d6
	lsr.w	#4,d6
	add.w	d6,d6
	add.w	d6,d5
	lea	(a1,d5.l),a0
	move.w	d0,d5
	add.w	d2,d5
	subq.w	#1,d5			; last x
	move.w	d5,d7
	and.w	#15,d7
	move.w	#$7fff,d6
	lsr.w	d7,d6
	not.w	d6
	move.w	d6,d7			; LWM
	lsr.w	#4,d5
	move.w	d0,d6
	lsr.w	#4,d6
	sub.w	d6,d5
	addq.w	#1,d5			; words
	move.w	d0,d6
	and.w	#15,d6
	moveq	#-1,d1
	lsr.w	d6,d1
	move.w	d1,d6			; FWM
	rts

; bl_fill: a1 screen, d0 x, d1 y, d2 w, d3 h, d4 colour
bl_fill:
	movem.l	d0-d7/a0-a3/a5,-(sp)
	tst.w	d2
	ble	.x
	tst.w	d3
	ble	.x
	lea	$dff000,a5
	move.w	d1,a3			; (bl_area uses d1)
	bsr	bl_area
	move.w	a3,d1
	BWAIT
	move.w	#0,$42(a5)
	move.w	d6,$44(a5)
	move.w	d7,$46(a5)
	move.w	#$ffff,$74(a5)		; A = all ones, the masks cut the edges
	move.w	bl_planes,d7
	moveq	#-1,d6
	lsl.w	d7,d6
	not.w	d6			; all-planes colour
	and.w	d6,d4
	move.w	#$030a,d1		; C,D: D = C and not A (clear)
	tst.w	d4
	beq.s	.all
	move.w	#$03fa,d1		; D = C or A (set)
	cmp.w	d6,d4
	beq.s	.all
	; mixed colour: clear all planes in one blit, then set the 1 planes
	move.w	#$030a,d1
	bsr	.allp
	move.w	#$03fa,d1
	move.w	bl_row,d0
	sub.w	d5,d0
	sub.w	d5,d0			; modulo: to the same plane one line down
	move.w	d3,d2
	lsl.w	#6,d2
	or.w	d5,d2			; size (lines <= 256)
	moveq	#0,d6			; plane
.pl:	btst	d6,d4
	beq.s	.np
	BWAIT
	move.w	d1,$40(a5)
	move.l	a0,$48(a5)
	move.l	a0,$54(a5)
	move.w	d0,$60(a5)
	move.w	d0,$66(a5)
	move.w	d2,$58(a5)
.np:	add.w	bl_bpr,a0
	addq.w	#1,d6
	cmp.w	bl_planes,d6
	bne.s	.pl
	bra.s	.x
.all:	bsr.s	.allp
.x:	movem.l	(sp)+,d0-d7/a0-a3/a5
	rts
; all planes at once: d1 con0, a0 first word, d3 lines, d5 words
.allp:	movem.l	d0/d2-d3/a0,-(sp)
	move.w	bl_bpr,d0
	sub.w	d5,d0
	sub.w	d5,d0			; modulo: next plane line
.ch:	move.w	d3,d2
	cmp.w	#128,d2
	bls.s	.c1
	moveq	#127,d2
	addq.w	#1,d2
.c1:	sub.w	d2,d3
	mulu.w	bl_planes,d2		; blit lines
	BWAIT
	move.w	d1,$40(a5)
	move.l	a0,$48(a5)
	move.l	a0,$54(a5)
	move.w	d0,$60(a5)
	move.w	d0,$66(a5)
	move.w	d2,-(sp)
	lsl.w	#6,d2
	or.w	d5,d2
	move.w	d2,$58(a5)
	move.w	(sp)+,d2
	divu.w	bl_planes,d2		; (only once per 128 lines)
	mulu.w	bl_row,d2
	add.l	d2,a0
	tst.w	d3
	bne.s	.ch
	movem.l	(sp)+,d0/d2-d3/a0
	rts

; bl_copy: a0 source screen, a1 screen, d0 x, d1 y, d2 w, d3 h (pixel exact)
bl_copy:
	movem.l	d0-d7/a0-a5,-(sp)
	tst.w	d2
	ble	.x
	tst.w	d3
	ble	.x
	lea	$dff000,a5
	move.l	a0,a2
	move.w	d1,a3
	bsr	bl_area			; a0 = destination word
	move.l	a0,d0
	sub.l	a1,d0
	lea	(a2,d0.l),a2		; same place in the source
	BWAIT
	move.l	#$07ca0000,d1		; B,C,D: D = A ? B : C
	cmp.w	#-1,d6
	bne.s	.m
	cmp.w	#-1,d7
	bne.s	.m
	move.l	#$05cc0000,d1		; whole words: D = B (B,D only)
.m:	move.l	d1,$40(a5)
	move.w	d6,$44(a5)
	move.w	d7,$46(a5)
	move.w	#$ffff,$74(a5)
	move.w	bl_bpr,d0
	sub.w	d5,d0
	sub.w	d5,d0
.ch:	move.w	d3,d2
	cmp.w	#128,d2
	bls.s	.c1
	moveq	#127,d2
	addq.w	#1,d2
.c1:	sub.w	d2,d3
	move.w	d2,d4
	mulu.w	bl_planes,d2
	BWAIT
	move.l	a2,$4c(a5)
	move.l	a0,$48(a5)
	move.l	a0,$54(a5)
	move.w	d0,$60(a5)
	move.w	d0,$62(a5)
	move.w	d0,$66(a5)
	lsl.w	#6,d2
	or.w	d5,d2
	move.w	d2,$58(a5)
	mulu.w	bl_row,d4
	add.l	d4,a0
	add.l	d4,a2
	tst.w	d3
	bne.s	.ch
.x:	movem.l	(sp)+,d0-d7/a0-a5
	rts

; bl_clear: a1 screen -> colour 0
bl_clear:
	movem.l	d0-d2/a0/a5,-(sp)
	lea	$dff000,a5
	move.l	a1,a0
	bsr	bl_whole
	BWAIT
	move.l	#$01000000,$40(a5)	; D only, minterm 0
.l:	BWAIT
	move.l	a0,$54(a5)
	move.w	#0,$66(a5)
	move.w	d1,$58(a5)
	add.l	d2,a0
	dbf	d0,.l
	movem.l	(sp)+,d0-d2/a0/a5
	rts

; bl_copyall: a0 source -> a1 screen, all of it
bl_copyall:
	movem.l	d0-d2/a0-a2/a5,-(sp)
	lea	$dff000,a5
	move.l	a0,a2
	move.l	a1,a0
	bsr	bl_whole
	BWAIT
	move.l	#$09f00000,$40(a5)	; A -> D
	move.l	#$ffffffff,$44(a5)
.l:	BWAIT
	move.l	a2,$50(a5)
	move.l	a0,$54(a5)
	move.l	#0,$64(a5)		; A and D modulo 0
	move.w	d1,$58(a5)
	add.l	d2,a0
	add.l	d2,a2
	dbf	d0,.l
	movem.l	(sp)+,d0-d2/a0-a2/a5
	rts

; whole screen as blits of 32 screen lines: d0 = count-1, d1 = size, d2 = bytes
bl_whole:
	move.w	bl_lines,d0
	lsr.w	#5,d0
	subq.w	#1,d0
	move.w	bl_planes,d1
	lsl.w	#5,d1			; 32 lines x planes
	lsl.w	#6,d1
	move.w	bl_bpr,d2
	lsr.w	#1,d2
	or.w	d2,d1
	moveq	#0,d2
	move.w	bl_row,d2
	lsl.l	#5,d2
	rts

; bl_tile16: a0 interleaved 16x16 tile, a1 = word in the screen
bl_tile16:
	movem.l	d0/a5,-(sp)
	lea	$dff000,a5
	BWAIT
	move.l	#$09f00000,$40(a5)
	move.l	#$ffffffff,$44(a5)
	move.l	a0,$50(a5)
	move.l	a1,$54(a5)
	move.w	#0,$64(a5)
	move.w	bl_bpr,d0
	subq.w	#2,d0
	move.w	d0,$66(a5)
	move.w	bl_planes,d0
	lsl.w	#4,d0
	lsl.w	#6,d0
	addq.w	#1,d0
	move.w	d0,$58(a5)
	movem.l	(sp)+,d0/a5
	rts

; bl_cookie16: a0 tile, a2 mask (both interleaved), a1 = word in the screen
bl_cookie16:
	movem.l	d0/a5,-(sp)
	lea	$dff000,a5
	BWAIT
	move.l	#$0fca0000,$40(a5)	; A mask, B tile, C/D screen
	move.l	#$ffffffff,$44(a5)
	move.l	a2,$50(a5)
	move.l	a0,$4c(a5)
	move.l	a1,$48(a5)
	move.l	a1,$54(a5)
	move.l	#0,$64(a5)		; A, D mod set below; B mod 0
	move.w	#0,$62(a5)
	move.w	bl_bpr,d0
	subq.w	#2,d0
	move.w	d0,$60(a5)
	move.w	d0,$66(a5)
	move.w	bl_planes,d0
	lsl.w	#4,d0
	lsl.w	#6,d0
	addq.w	#1,d0
	move.w	d0,$58(a5)
	movem.l	(sp)+,d0/a5
	rts
