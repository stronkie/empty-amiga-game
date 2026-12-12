;=============================================================================
;  engine/input.s - Stronkie Soft shared input: joystick, 2-button pad and
;  keyboard, with a ready-made CONTROLS screen where the player picks what
;  JUMP, FIRE, ... are on (UP, FIRE 1, FIRE 2, SPACE, RETURN, ALT keys).
;  68000, Kickstart 3.1, any A500.  Created By Mark Stronks, Stronkie Soft.
;
;  Game side (include "engine/input.i" before the action table):
;    in_acts:  IN_ACTION "JUMP",IN_UP,IN_M_ALL      ; name, default, allowed
;              IN_ACTION "FIRE",IN_F1,IN_M_BTN
;    lea in_acts,a0 / moveq #2,d0 / bsr in_init     ; once
;    bsr in_read                ; every logic step (reads port 2 + keys)
;      in_dir   bits IN_D_RIGHT/LEFT/DOWN/UP  (joystick or cursor keys)
;      in_btn   bit 0 = fire 1, bit 1 = fire 2 (raw)
;      in_act   bit n = action n held,  in_actnew = newly pressed
;    move.b d0,... / bsr in_key  ; from the game's own keyboard handler,
;                                ; d0.b = raw key code (bit 7 = released)
;    lea chipbuf,a0 / lea title,a1 / bsr in_controls
;      takes over the display with its own 1-plane screen + copper list
;      in a0 (IN_BUFSIZE bytes chip RAM - the game's screen is fine), then
;      returns: the game puts back its own copper list and redraws.
;      in_dirty is set: save the 10 bytes in_getcfg/in_setcfg give.
;      Games that poll the keyboard (no level 2 interrupt): st in_kpoll.
;  The second button: pin 9 of joystick port 2 (POTGO $ff00, POTINP bit 14),
;  Sega style pads and 2-button sticks.  One-button sticks work as before.
;=============================================================================
	ifnd	IN_MAXACT
	include	"engine/input.i"
	endc

;--- in_init: a0 = action table, d0 = number of actions (1-6) ---------------
in_init:
	movem.l	d0-d2/a0-a2,-(sp)
	cmp.w	#IN_MAXACT,d0
	bls.s	.ok
	moveq	#IN_MAXACT,d0
.ok	move.w	d0,in_nact
	lea	in_actp,a1
	subq.w	#1,d0
.t	move.l	a0,(a1)+
	addq.l	#4,a0
.s	tst.b	(a0)+
	bne.s	.s
	move.l	a0,d1
	addq.l	#1,d1
	and.w	#$fffe,d1
	move.l	d1,a0
	dbf	d0,.t
	lea	in_keys,a0
	moveq	#128/4-1,d0
.k	clr.l	(a0)+
	dbf	d0,.k
	clr.l	in_dir
	sf	in_dirty
	bsr	in_defaults
	move.w	#$ff00,$dff034		; POTGO: pin 9 readable (fire 2)
	movem.l	(sp)+,d0-d2/a0-a2
	rts

;--- in_defaults: every action back on its default --------------------------
in_defaults:
	movem.l	d0/a0-a2,-(sp)
	move.w	#IN_MAGIC,in_cfg
	lea	in_actp,a1
	lea	in_cfg+2,a2
	move.w	in_nact,d0
	subq.w	#1,d0
.d	move.l	(a1)+,a0
	move.b	(a0),(a2)+
	dbf	d0,.d
	movem.l	(sp)+,d0/a0-a2
	rts

;--- in_read: joystick port 2, fire 1/2, keys -> in_dir/btn/act/actnew -------
in_read:
	movem.l	d0-d6/a0-a1,-(sp)
	lea	$dff000,a0
	move.w	$0c(a0),d0		; JOY1DAT
	moveq	#0,d1
	btst	#1,d0
	beq.s	.nr
	bset	#IN_D_RIGHT,d1
.nr	btst	#9,d0
	beq.s	.nl
	bset	#IN_D_LEFT,d1
.nl	move.w	d0,d2
	lsr.w	#1,d2
	eor.w	d0,d2
	btst	#0,d2
	beq.s	.nd
	bset	#IN_D_DOWN,d1
.nd	btst	#8,d2
	beq.s	.nu
	bset	#IN_D_UP,d1
.nu	lea	in_keys,a1
	tst.b	$4e(a1)
	beq.s	.k1
	bset	#IN_D_RIGHT,d1
.k1	tst.b	$4f(a1)
	beq.s	.k2
	bset	#IN_D_LEFT,d1
.k2	tst.b	$4d(a1)
	beq.s	.k3
	bset	#IN_D_DOWN,d1
.k3	tst.b	$4c(a1)
	beq.s	.k4
	bset	#IN_D_UP,d1
.k4	moveq	#0,d2
	btst	#7,$bfe001		; fire 1, port 2
	bne.s	.f1
	bset	#0,d2
.f1	btst	#6,$16(a0)		; POTINP bit 14: fire 2, port 2
	bne.s	.f2
	bset	#1,d2
.f2	move.w	#$ff00,$34(a0)
	; sources: bit0 UP, 1 F1, 2 F2, 3 SPACE, 4 RETURN, 5 LALT, 6 RALT
	moveq	#0,d3
	btst	#IN_D_UP,d1
	beq.s	.s0
	bset	#IN_UP,d3
.s0	move.b	d2,d0
	add.b	d0,d0
	or.b	d0,d3
	tst.b	$40(a1)
	beq.s	.s3
	bset	#IN_SPACE,d3
.s3	tst.b	$44(a1)
	beq.s	.s4
	bset	#IN_RETURN,d3
.s4	tst.b	$64(a1)
	beq.s	.s5
	bset	#IN_LALT,d3
.s5	tst.b	$65(a1)
	beq.s	.s6
	bset	#IN_RALT,d3
.s6	moveq	#0,d0
	lea	in_cfg+2,a1
	moveq	#0,d5
.a	move.b	(a1)+,d6
	btst	d6,d3
	beq.s	.an
	bset	d5,d0
.an	addq.w	#1,d5
	cmp.w	in_nact,d5
	blt.s	.a
	move.b	in_act,d6
	move.b	d0,in_act
	not.b	d6
	and.b	d0,d6
	move.b	d6,in_actnew
	move.b	d1,in_dir
	move.b	d2,in_btn
	move.b	d3,in_src
	movem.l	(sp)+,d0-d6/a0-a1
	rts

;--- in_bound: d0 = source (IN_UP...) -> d0 = action using it, or -1 -------
in_bound:
	movem.l	d1/a0,-(sp)
	lea	in_cfg+2,a0
	moveq	#0,d1
.b	cmp.w	in_nact,d1
	bcc.s	.no
	cmp.b	(a0)+,d0
	beq.s	.yes
	addq.w	#1,d1
	bra.s	.b
.yes	move.l	d1,d0
	bra.s	.x
.no	moveq	#-1,d0
.x	movem.l	(sp)+,d1/a0
	rts

;--- in_key: d0.b = raw key code from the game's keyboard handler -----------
in_key:
	movem.l	d0-d1/a0,-(sp)
	moveq	#$7f,d1
	and.b	d0,d1
	lea	in_keys,a0
	tst.b	d0
	spl	0(a0,d1.w)
	movem.l	(sp)+,d0-d1/a0
	rts

;--- in_getcfg: a0 = 10 bytes out / in_setcfg: a0 = 10 bytes in -------------
in_getcfg:
	movem.l	d0/a0-a1,-(sp)
	lea	in_cfg,a1
	moveq	#IN_CFGSIZE-1,d0
.g	move.b	(a1)+,(a0)+
	dbf	d0,.g
	movem.l	(sp)+,d0/a0-a1
	rts
in_setcfg:				; d0 = 0 taken, -1 not valid (defaults)
	movem.l	d1-d3/a0-a2,-(sp)
	cmp.b	#IN_MAGIC>>8,(a0)
	bne.s	.bad
	cmp.b	#IN_MAGIC&$ff,1(a0)
	bne.s	.bad
	lea	2(a0),a1
	lea	in_actp,a2
	move.w	in_nact,d1
	subq.w	#1,d1
.c	moveq	#0,d2
	move.b	(a1)+,d2
	cmp.b	#IN_NSRC,d2
	bcc.s	.bad
	move.l	(a2)+,a0
	move.w	2(a0),d3
	btst	d2,d3
	beq.s	.bad
	dbf	d1,.c
	move.l	a1,a0
	sub.w	in_nact,a0
	subq.l	#2,a0
	lea	in_cfg,a1
	moveq	#IN_CFGSIZE-1,d1
.p	move.b	(a0)+,(a1)+
	dbf	d1,.p
	moveq	#0,d0
	bra.s	.x
.bad	bsr	in_defaults
	moveq	#-1,d0
.x	movem.l	(sp)+,d1-d3/a0-a2
	rts

;=============================================================================
;  CONTROLS screen
;=============================================================================
IN_ROW0		equ	6		; first action row (2 rows apart)
in_controls:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	a0,in_buf
	move.l	a1,in_ttl
	clr.w	in_sel
	bsr	in_build
	bsr	in_vwait
	move.l	in_buf,d0
	add.l	#10240,d0
	move.l	d0,$dff080
	move.w	d0,$dff088
	move.w	#$8380,$dff096
.rel	bsr	in_vwait
	bsr	in_pollkey
	bsr	in_read
	bsr	in_drawtest
	tst.b	in_btn
	bne.s	.rel
	tst.b	in_dir
	bne.s	.rel
	tst.b	in_keys+$44
	bne.s	.rel
	clr.w	in_rep
	sf	in_lastf
.loop	bsr	in_vwait
	bsr	in_pollkey
	move.l	in_buf,d0
	add.l	#10240,d0
	move.l	d0,$dff080
	bsr	in_read
	bsr	in_drawtest
	tst.b	in_keys+$45		; ESC = back
	bne	.done
	move.b	in_dir,d0
	beq	.nodir
	tst.w	in_rep
	beq.s	.first
	subq.w	#1,in_rep
	bne	.fire
	move.w	#6,in_rep
	bra.s	.dir
.first	move.w	#16,in_rep
.dir	btst	#IN_D_UP,d0
	beq.s	.d1
	bsr	in_drawsel0
	subq.w	#1,in_sel
	bpl.s	.u1
	move.w	in_nact,d1
	addq.w	#1,d1
	move.w	d1,in_sel
.u1	bsr	in_drawsel
	bra.s	.fire
.d1	btst	#IN_D_DOWN,d0
	beq.s	.d2
	bsr	in_drawsel0
	addq.w	#1,in_sel
	move.w	in_nact,d1
	addq.w	#1,d1
	cmp.w	in_sel,d1
	bge.s	.u2
	clr.w	in_sel
.u2	bsr	in_drawsel
	bra.s	.fire
.d2	moveq	#-1,d1
	btst	#IN_D_LEFT,d0
	bne.s	.chg
	moveq	#1,d1
	btst	#IN_D_RIGHT,d0
	beq.s	.fire
.chg	bsr	in_change
	bra.s	.fire
.nodir	clr.w	in_rep
.fire	move.b	in_btn,d0
	tst.b	in_keys+$44
	beq.s	.nret
	bset	#0,d0
.nret	move.b	in_lastf,d1
	move.b	d0,in_lastf
	not.b	d1
	and.b	d1,d0
	beq	.loop
	move.w	in_sel,d0
	cmp.w	in_nact,d0
	bcs.s	.fact
	beq.s	.fdef
	bra.s	.done
.fact	moveq	#1,d1
	bsr	in_change
	bra	.loop
.fdef	bsr	in_defaults
	bsr	in_drawall
	bra	.loop
.done
.rel2	bsr	in_vwait
	bsr	in_pollkey
	bsr	in_read
	tst.b	in_btn
	bne.s	.rel2
	tst.b	in_dir
	bne.s	.rel2
	tst.b	in_keys+$45
	bne.s	.rel2
	tst.b	in_keys+$44
	bne.s	.rel2
	st	in_dirty
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; in_pollkey: games that poll the keyboard themselves (no level 2
; interrupt) set in_kpoll: the CONTROLS screen then reads the keys itself
in_pollkey:
	tst.b	in_kpoll
	beq.s	.x
	movem.l	d0-d1,-(sp)
	move.b	$bfed01,d0		; ICR (reading clears it)
	btst	#3,d0
	beq.s	.n
	move.b	$bfec01,d0
	bset	#6,$bfee01		; handshake: SP output low
	not.b	d0
	ror.b	#1,d0
	bsr	in_key
	move.b	$dff006,d1		; ~3 lines (85 us and more)
	addq.b	#3,d1
.w	cmp.b	$dff006,d1
	bne.s	.w
	bclr	#6,$bfee01
.n	movem.l	(sp)+,d0-d1
.x	rts

; wait for line 300 (once per frame, PAL)
in_vwait:
	move.l	d0,-(sp)
.w1	move.l	$dff004,d0
	and.l	#$1ff00,d0
	cmp.l	#300<<8,d0
	bcc.s	.w1
.w2	move.l	$dff004,d0
	and.l	#$1ff00,d0
	cmp.l	#300<<8,d0
	bcs.s	.w2
	move.l	(sp)+,d0
	rts

; in_change: d1 = +1/-1, action in_sel: next allowed source not used by others
in_change:
	movem.l	d0-d5/a0-a1,-(sp)
	move.w	in_sel,d0
	cmp.w	in_nact,d0
	bcc.s	.x
	lea	in_actp,a0
	move.w	d0,d2
	lsl.w	#2,d2
	move.l	0(a0,d2.w),a0
	move.w	2(a0),d3		; allowed mask
	lea	in_cfg+2,a1
	moveq	#0,d4
	move.b	0(a1,d0.w),d4
	moveq	#IN_NSRC-1,d5
.n	add.w	d1,d4
	bpl.s	.n1
	moveq	#IN_NSRC-1,d4
.n1	cmp.w	#IN_NSRC,d4
	bcs.s	.n2
	moveq	#0,d4
.n2	btst	d4,d3
	beq.s	.nx
	; used by another action?
	move.w	in_nact,d2
	subq.w	#1,d2
.u	cmp.w	d2,d0
	beq.s	.un
	cmp.b	0(a1,d2.w),d4
	beq.s	.nx
.un	dbf	d2,.u
	move.b	d4,0(a1,d0.w)
	bsr	in_drawsel
	bra.s	.x
.nx	dbf	d5,.n
.x	movem.l	(sp)+,d0-d5/a0-a1
	rts

; in_build: copper list + clear + every text
in_build:
	movem.l	d0-d1/a0-a2,-(sp)
	move.l	in_buf,a0
	move.w	#10240/4-1,d0
.c	clr.l	(a0)+
	dbf	d0,.c
	lea	in_coptpl,a1
	move.w	#(in_coptpl_end-in_coptpl)/2-1,d0
.t	move.w	(a1)+,(a0)+
	dbf	d0,.t
	move.l	in_buf,a0
	lea	10240(a0),a1		; copper list
	move.l	a0,d0
	move.w	d0,in_cop_bpl-in_coptpl+6(a1)
	swap	d0
	move.w	d0,in_cop_bpl-in_coptpl+2(a1)
	lea	10240+256(a0),a2	; null sprite
	clr.l	(a2)
	move.l	a2,d0
	lea	in_cop_spr-in_coptpl+2(a1),a2
	moveq	#8-1,d1
.s	swap	d0
	move.w	d0,(a2)
	swap	d0
	move.w	d0,4(a2)
	addq.l	#8,a2
	dbf	d1,.s
	bsr	in_drawall
	movem.l	(sp)+,d0-d1/a0-a2
	rts

in_drawall:
	movem.l	d0-d2/a0,-(sp)
	lea	in_s_ctrl(pc),a0
	moveq	#2,d1
	bsr	in_ctxt
	move.l	in_ttl,a0
	moveq	#4,d1
	bsr	in_ctxt
	move.w	in_sel,-(sp)
	moveq	#0,d2
.a	move.w	d2,in_sel
	bsr	in_drawsel0
	addq.w	#1,d2
	move.w	in_nact,d0
	addq.w	#1,d0
	cmp.w	d0,d2
	ble.s	.a
	move.w	(sp)+,in_sel
	bsr	in_drawsel
	lea	in_s_h1(pc),a0
	moveq	#26,d1
	bsr	in_ctxt
	lea	in_s_h2(pc),a0
	moveq	#27,d1
	bsr	in_ctxt
	lea	in_s_h3(pc),a0
	moveq	#29,d1
	bsr	in_ctxt
	lea	in_s_h4(pc),a0
	moveq	#30,d1
	bsr	in_ctxt
	movem.l	(sp)+,d0-d2/a0
	rts

; row of item in_sel -> d1
in_selrow:
	move.w	in_sel,d1
	add.w	d1,d1
	add.w	#IN_ROW0,d1
	rts

; draw item in_sel plain (in_drawsel0) or marked (in_drawsel)
in_drawsel0:
	movem.l	d0-d3/a0-a1,-(sp)
	moveq	#0,d3
	bra.s	in_ds
in_drawsel:
	movem.l	d0-d3/a0-a1,-(sp)
	moveq	#1,d3
	; selection bar in the copper list
	bsr	in_selrow
	lsl.w	#3,d1
	add.w	#$2c,d1
	move.l	in_buf,a0
	lea	10240(a0),a0
	move.w	d1,d0
	lsl.w	#8,d0
	move.b	#$07,d0
	move.w	d0,in_cop_sel-in_coptpl(a0)
	add.w	#$0800,d0
	move.w	d0,in_cop_sel-in_coptpl+8(a0)
in_ds:	bsr	in_selrow
	bsr	in_clrrow
	move.w	in_sel,d2
	cmp.w	in_nact,d2
	bcs.s	.act
	lea	in_s_def(pc),a0
	beq.s	.c
	lea	in_s_done(pc),a0
.c	bsr	in_ctxt
	bra.s	.x
.act	lea	in_actp,a1
	lsl.w	#2,d2
	move.l	0(a1,d2.w),a0
	addq.l	#4,a0
	moveq	#4,d0
	bsr	in_txt
	move.w	in_sel,d2
	lea	in_cfg+2,a1
	moveq	#0,d0
	move.b	0(a1,d2.w),d0
	lsl.w	#2,d0
	lea	in_srcn(pc),a1
	add.w	d0,a1
	move.l	(a1),a0
	moveq	#25,d0
	bsr	in_txt
	tst.w	d3
	beq.s	.x
	lea	in_s_lt(pc),a0
	moveq	#23,d0
	bsr	in_txt
	lea	in_s_gt(pc),a0
	moveq	#36,d0
	bsr	in_txt
.x	movem.l	(sp)+,d0-d3/a0-a1
	rts

; live test lines (rows 22/23)
in_drawtest:
	movem.l	d0-d3/a0-a1,-(sp)
	moveq	#22,d1
	bsr	in_clrrow
	lea	in_s_press(pc),a0
	moveq	#2,d0
	bsr	in_txt
	moveq	#9,d0
	lea	in_s_dirs(pc),a1
	move.b	in_dir,d2
	moveq	#3,d3
.d	btst	d3,d2
	beq.s	.dn
	move.l	a1,a0
	bsr	in_txt
	addq.w	#6,d0
.dn	addq.l	#6,a1
	dbf	d3,.d
	btst	#0,in_btn
	beq.s	.b1
	lea	in_s_f1(pc),a0
	bsr	in_txt
	addq.w	#7,d0
.b1	btst	#1,in_btn
	beq.s	.b2
	lea	in_s_f2(pc),a0
	bsr	in_txt
.b2	moveq	#23,d1
	bsr	in_clrrow
	lea	in_s_game(pc),a0
	moveq	#2,d0
	bsr	in_txt
	moveq	#9,d0
	moveq	#0,d3
	lea	in_actp,a1
.g	cmp.w	in_nact,d3
	bcc.s	.x
	btst	d3,in_act
	beq.s	.gn
	move.l	a1,-(sp)
	move.w	d3,d2
	lsl.w	#2,d2
	move.l	0(a1,d2.w),a0
	addq.l	#4,a0
	bsr	in_txt
.len	tst.b	(a0)+
	beq.s	.l2
	addq.w	#1,d0
	bra.s	.len
.l2	addq.w	#1,d0
	move.l	(sp)+,a1
.gn	addq.w	#1,d3
	bra.s	.g
.x	movem.l	(sp)+,d0-d3/a0-a1
	rts

; in_ctxt: a0 = string centred on row d1
in_ctxt:
	movem.l	d0/a0,-(sp)
	moveq	#0,d0
.l	tst.b	(a0)+
	beq.s	.e
	addq.w	#1,d0
	bra.s	.l
.e	neg.w	d0
	add.w	#40,d0
	asr.w	#1,d0
	bpl.s	.p
	moveq	#0,d0
.p	move.l	4(sp),a0
	bsr	in_txt
	movem.l	(sp)+,d0/a0
	rts

; in_txt: a0 = string, d0 = column, d1 = row
in_txt:
	movem.l	d0-d2/a0-a2,-(sp)
	move.l	in_buf,a1
	move.w	d1,d2
	mulu	#320,d2
	add.l	d2,a1
	add.w	d0,a1
	lea	in_font(pc),a2
.c	moveq	#0,d2
	move.b	(a0)+,d2
	beq.s	.x
	cmp.w	#40,d0
	bge.s	.x
	sub.w	#32,d2
	bcc.s	.ok
	moveq	#0,d2
.ok	lsl.w	#3,d2
	move.b	0(a2,d2.w),(a1)
	move.b	1(a2,d2.w),40(a1)
	move.b	2(a2,d2.w),80(a1)
	move.b	3(a2,d2.w),120(a1)
	move.b	4(a2,d2.w),160(a1)
	move.b	5(a2,d2.w),200(a1)
	move.b	6(a2,d2.w),240(a1)
	move.b	7(a2,d2.w),280(a1)
	addq.l	#1,a1
	addq.w	#1,d0
	bra.s	.c
.x	movem.l	(sp)+,d0-d2/a0-a2
	rts

; in_clrrow: d1 = row
in_clrrow:
	movem.l	d0/a0,-(sp)
	move.l	in_buf,a0
	move.w	d1,d0
	mulu	#320,d0
	add.l	d0,a0
	moveq	#80-1,d0
.c	clr.l	(a0)+
	dbf	d0,.c
	movem.l	(sp)+,d0/a0
	rts

in_coptpl:
	dc.w	$0100,$1200,$0102,$0000,$0104,$0000,$0108,$0000,$010a,$0000
	dc.w	$008e,$2c81,$0090,$2cc1,$0092,$0038,$0094,$00d0
in_cop_bpl:
	dc.w	$00e0,0,$00e2,0
in_cop_spr:
	dc.w	$0120,0,$0122,0,$0124,0,$0126,0,$0128,0,$012a,0,$012c,0,$012e,0
	dc.w	$0130,0,$0132,0,$0134,0,$0136,0,$0138,0,$013a,0,$013c,0,$013e,0
	dc.w	$0180,$0012,$0182,$0fd4
	dc.w	$5c07,$fffe,$0182,$0fff
in_cop_sel:
	dc.w	$5c07,$fffe,$0180,$035a
	dc.w	$6407,$fffe,$0180,$0012
	dc.w	$dc07,$fffe,$0182,$08f8
	dc.w	$ec07,$fffe,$0182,$0999
	dc.w	$ffff,$fffe
in_coptpl_end:

in_srcn:	dc.l	in_n0,in_n1,in_n2,in_n3,in_n4,in_n5,in_n6
in_n0:		dc.b	"UP",0
in_n1:		dc.b	"FIRE 1",0
in_n2:		dc.b	"FIRE 2",0
in_n3:		dc.b	"SPACE",0
in_n4:		dc.b	"RETURN",0
in_n5:		dc.b	"LEFT ALT",0
in_n6:		dc.b	"RIGHT ALT",0
in_s_ctrl:	dc.b	"- CONTROLS -",0
in_s_def:	dc.b	"DEFAULTS",0
in_s_done:	dc.b	"DONE",0
in_s_lt:	dc.b	"<",0
in_s_gt:	dc.b	">",0
in_s_press:	dc.b	"PRESS",0
in_s_game:	dc.b	"GAME",0
in_s_dirs:	dc.b	"UP",0,0,0,0,"DOWN",0,0,"LEFT",0,0,"RIGHT",0
in_s_f1:	dc.b	"FIRE1",0
in_s_f2:	dc.b	"FIRE2",0
in_s_h1:	dc.b	"UP/DOWN CHOOSE  LEFT/RIGHT CHANGE",0
in_s_h2:	dc.b	"FIRE = OK    ESC = BACK",0
in_s_h3:	dc.b	"2-BUTTON PAD: FIRE 2 = 2ND BUTTON",0
in_s_h4:	dc.b	"CURSOR KEYS MOVE TOO",0
	even
in_font:	incbin	"engine/input_font.bin"
	even
