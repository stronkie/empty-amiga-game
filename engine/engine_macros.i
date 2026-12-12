;=============================================================================
;  Stronkie Soft engine - engine_macros.i: include this FIRST (top of main.s)
;  Set BOB_MAX / TB_MAXROWS before it to change the defaults.
;=============================================================================
	ifnd	TB_MAXROWS
TB_MAXROWS	equ	256
	endc


	ifnd	BOB_MAX
BOB_MAX	equ	64
	endc

BWAIT	macro
	tst.b	$dff002
.bw\@:	btst	#6,$dff002
	bne.s	.bw\@
	endm


PERF_LOGIC	equ	$0d00
PERF_DRAW	equ	$00b0
PERF_MUSIC	equ	$006f
PERF_BLIT	equ	$0cc0
PERF_OTHER	equ	$0c0c

PERF	macro
	tst.b	perf_on
	beq.s	.perf\@
	move.w	#\1,$dff180
.perf\@:
	endm

PERF_IDLE	macro
	tst.b	perf_on
	beq.s	.perfi\@
	move.w	perf_bg,$dff180
.perfi\@:
	endm

