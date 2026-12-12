;=============================================================================
;  Stronkie Soft engine - framelock.s: a steady 50 Hz game loop (68000)
;  Created By Mark Stronks, Stronkie Soft (c) 2026.
;
;  The vertical-blank interrupt counts frames. The main loop asks fl_wait how
;  many frames went by since the last time and runs the game logic that many
;  times (at most FL_MAXSTEP), then draws once. So the game keeps the same
;  speed when a frame is too slow (no slow motion), on the A500, the ACA500
;  and in WinUAE - and the music never slows down.
;
;    lea	my_vbl_hook,a0	; or sub.l a0,a0: no hook
;    bsr	fl_install	; while the OS is still alive (reads the VBR)
;  .loop
;    bsr	fl_wait		; d0.w = frames to run (1..FL_MAXSTEP)
;    subq.w	#1,d0
;  .step	move.w	d0,-(sp)
;    bsr	game_logic	; one 1/50 s step (input, movement, collisions)
;    move.w	(sp)+,d0
;    dbf	d0,.step
;    bsr	game_draw	; once
;    bra	.loop
;    ...
;    bsr	fl_remove	; before giving the system back
;
;  Saving to disk with the OS in between: bsr fl_remove before giving the
;  system back, bsr fl_install (a0 = hook) after taking it again. (fl_wait
;  also switches VERTB on again if a re-takeover cleared INTENA.)
;  The hook runs inside the interrupt (all registers saved): put smk_frame
;  there so the music keeps time even while the game is busy or loading.
;  The hook must be short (no blitter waits, no disk).
;  For games that keep the OS running (Cafe, adventures with AmigaDOS
;  loading) use fl_install_os / fl_remove_os: same fl_wait, through exec's
;  AddIntServer.
;  VBR: on a 68010+ (Enhanced editions on the ACA500) the vector table can
;  be moved; fl_install reads the VBR with exec's Supervisor() and only on a
;  68010+ (exec AttnFlags), so the 68000 path never sees that instruction.
;=============================================================================
FL_MAXSTEP	equ	4

fl_install:
	movem.l	d0-d1/a0-a1/a5-a6,-(sp)
	move.l	a0,fl_hook
	clr.w	fl_count
	clr.w	fl_last
	moveq	#0,d0
	tst.b	fl_novbr		; no exec (WHDLoad without Kickstart):
	bne.s	.v0			; the vectors are at 0
	move.l	4.w,a6
	btst	#0,$129(a6)		; AttnFlags: AFB_68010
	beq.s	.v0
	lea	fl_getvbr(pc),a5
	jsr	-30(a6)			; Supervisor()
.v0	move.l	d0,fl_vbr
	move.l	d0,a0
	move.w	#$0020,$dff09a		; VERTB off while we change the vector
	move.l	$6c(a0),fl_oldvec
	lea	fl_vbl(pc),a1
	move.l	a1,$6c(a0)
	move.w	#$0020,$dff09c
	move.w	#$c020,$dff09a		; master + VERTB on
	st	fl_on
	movem.l	(sp)+,d0-d1/a0-a1/a5-a6
	rts

fl_getvbr:
	dc.w	$4e7a,$0801		; movec vbr,d0 (68010+ only, see above)
	rte

fl_remove:
	tst.b	fl_on
	beq.s	.x
	sf	fl_on
	move.l	a0,-(sp)
	move.l	fl_vbr,a0
	move.w	#$0020,$dff09a
	move.l	fl_oldvec,$6c(a0)
	move.w	#$c020,$dff09a
	move.l	(sp)+,a0
.x	rts

fl_vbl:
	btst	#5,$dff01f		; INTREQR: VERTB?
	beq.s	.other
	movem.l	d0-d7/a0-a6,-(sp)
	addq.w	#1,fl_count
	move.l	fl_hook,d0
	beq.s	.nh
	move.l	d0,a0
	jsr	(a0)
.nh	movem.l	(sp)+,d0-d7/a0-a6
	move.w	#$0020,$dff09c
	move.w	#$0020,$dff09c		; twice: fast CPUs clear it too early
.other	move.l	d0,-(sp)		; COPER/BLIT pending AND enabled? (BLIT is
	move.w	$dff01e,d0		; flagged after every blit, enabled or not)
	and.w	$dff01c,d0
	and.w	#$0050,d0
	beq.s	.done
	tst.l	fl_oldvec		; no old handler (WHDLoad, own vector table):
	bne.s	.chain			; just acknowledge it
	move.w	d0,$dff09c
	move.w	d0,$dff09c
.done	move.l	(sp)+,d0
	rte
.chain	move.l	(sp)+,d0
	move.l	fl_oldvec,-(sp)	; not ours: the old level 3 handler
	rts

; d0.w = frames since the last call (waits for at least 1, at most FL_MAXSTEP)
; (before fl_install / after fl_remove it waits for line 300 and returns 1)
fl_wait:
	tst.b	fl_on			; not installed (yet / any more): wait for
	bne.s	.on			; line 300 like the old loops did
	move.l	d1,-(sp)
.p1	move.l	$dff004,d0
	and.l	#$1ff00,d0
	cmp.l	#300<<8,d0
	beq.s	.p1
.p2	move.l	$dff004,d0
	and.l	#$1ff00,d0
	cmp.l	#300<<8,d0
	bne.s	.p2
	move.l	(sp)+,d1
	moveq	#1,d0
	rts
.on	btst	#5,$dff01d		; INTENAR: VERTB switched off by the game
	bne.s	.ok2			; (re-takeover after a save)? on again
	move.w	#$c020,$dff09a
.ok2	tst.b	fl_flip			; dblbuf: a vertical blank after the flip?
	beq.s	.w
.f	move.w	fl_count,d0
	cmp.w	fl_flipat,d0
	beq.s	.f
	sf	fl_flip
.w	move.w	fl_count,d0
	sub.w	fl_last,d0
	beq.s	.w
	add.w	d0,fl_last
	cmp.w	#FL_MAXSTEP,d0
	bls.s	.ok
	moveq	#FL_MAXSTEP,d0
.ok	rts

; d0.w = frames since the last call, without waiting (0 = none yet)
fl_peek:
	move.w	fl_count,d0
	sub.w	fl_last,d0
	rts

;---------------------------------------------------------------- OS version
; a0 = hook (or 0). Needs exec alive; uses AddIntServer(INTB_VERTB = 5).
fl_install_os:
	movem.l	d0-d1/a0-a1/a6,-(sp)
	move.l	a0,fl_hook
	clr.w	fl_count
	clr.w	fl_last
	lea	fl_is,a1
	move.b	#2,8(a1)		; LN_TYPE = NT_INTERRUPT
	move.b	#10,9(a1)		; LN_PRI
	clr.l	14(a1)			; IS_DATA
	lea	fl_osserver(pc),a0
	move.l	a0,18(a1)		; IS_CODE
	moveq	#5,d0
	move.l	4.w,a6
	jsr	-168(a6)		; AddIntServer
	st	fl_on
	movem.l	(sp)+,d0-d1/a0-a1/a6
	rts

fl_remove_os:
	tst.b	fl_on
	beq.s	.x
	sf	fl_on
	movem.l	d0-d1/a0-a1/a6,-(sp)
	lea	fl_is,a1
	moveq	#5,d0
	move.l	4.w,a6
	jsr	-174(a6)		; RemIntServer
	movem.l	(sp)+,d0-d1/a0-a1/a6
.x	rts

fl_osserver:
	movem.l	d2-d7/a2-a4,-(sp)
	addq.w	#1,fl_count
	move.l	fl_hook,d0
	beq.s	.nh
	move.l	d0,a0
	jsr	(a0)
.nh	movem.l	(sp)+,d2-d7/a2-a4
	lea	$dff000,a0		; server chain rule: Z set, a0 = custom
	moveq	#0,d0
	rts

; games that already have their own level 3 / vertical-blank handler: call
; this from it (once per vertical blank) instead of fl_install
fl_tick:
	addq.w	#1,fl_count
	rts
