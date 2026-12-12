;  input_test.s - test of engine/input.s: CONTROLS screen, then in_read each
;  frame (counts JUMP / FIRE presses).  vasmm68k_mot -m68000 -Fhunkexe -I. ...
	include	"engine/input.i"
	section	code,code
start:
	move.l	4.w,a6
	jsr	-132(a6)		; Forbid
	lea	$dff000,a5
	move.w	#$7fff,$9a(a5)
	lea	acts,a0
	moveq	#3,d0
	bsr	in_init
	lea	chipbuf,a0
	lea	title,a1
	bsr	in_controls
	st	t_back
.l	bsr	in_vwait
	bsr	in_read
	btst	#0,in_actnew
	beq.s	.n1
	addq.w	#1,t_jumps
.n1	btst	#1,in_actnew
	beq.s	.l
	addq.w	#1,t_fires
	bra.s	.l

acts:	IN_ACTION "JUMP",IN_UP,IN_M_ALL
	IN_ACTION "FIRE",IN_F1,IN_M_BTN
	IN_ACTION "SMART BOMB",IN_SPACE,IN_M_BTN
title:	dc.b	"INPUT TEST",0
	even
	include	"engine/input.s"

	section	vars,bss
t_back:	ds.w	1
t_jumps: ds.w	1
t_fires: ds.w	1
	include	"engine/input_vars.s"
	section	chip,bss_c
chipbuf: ds.b	IN_BUFSIZE
