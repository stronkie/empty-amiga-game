;=============================================================================
;  Stronkie Soft engine - tables.s: lookup tables instead of MULS/DIVS (68000)
;  Created By Mark Stronks, Stronkie Soft (c) 2026.
;
;  On a 68000 a DIVS costs up to ~158 cycles and a MULS ~70; a table read
;  ~12-16. Use these in loops that run every frame.
;
;    tb_init      d0.w = bytes per screen line (all planes), d1.w = lines:
;                 tb_rows[y] = y * d0 (longs, built by adding: no MULU)
;    tb_sin       d0.w = angle (256 = full circle) -> d0.w = sin * 16384
;    tb_cos       same for cosine
;    tb_div       d0.w = x (0..32767), d1.w = n (1..511) -> d0.w = x / n
;                 (one MULU instead of a DIVU; exact to 1 for x < 32768)
;  tables_gen.i holds the sine and 1/n tables (engine/make_tables.py).
;  TB_MAXROWS (default 256) = size of tb_rows, set it before engine_vars.s.
;=============================================================================
tb_init:
	movem.l	d0-d2/a0,-(sp)
	lea	tb_rows,a0
	moveq	#0,d2
	and.l	#$ffff,d0
	subq.w	#1,d1
.l	move.l	d2,(a0)+
	add.l	d0,d2
	dbf	d1,.l
	movem.l	(sp)+,d0-d2/a0
	rts

tb_cos:
	add.w	#64,d0
tb_sin:
	move.l	a0,-(sp)
	and.w	#255,d0
	add.w	d0,d0
	lea	tb_sin_t,a0
	move.w	(a0,d0.w),d0
	move.l	(sp)+,a0
	rts

tb_div:
	move.l	a0,-(sp)
	and.w	#511,d1
	add.w	d1,d1
	lea	tb_recip_t,a0
	mulu.w	(a0,d1.w),d0
	swap	d0
	move.l	(sp)+,a0
	rts

tb_sin_t	equ	tb_sin_data
tb_recip_t	equ	tb_recip_data
