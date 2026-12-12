;=============================================================================
;  Stronkie Soft engine - perf.s: speed meter for DEV mode (68000)
;  Created By Mark Stronks, Stronkie Soft (c) 2026.
;
;  While perf_on is set (switch it on together with DEV mode), PERF writes a
;  colour into COLOR00: the background shows coloured bands, one per part of
;  the frame. The higher a band reaches on the screen, the more time that
;  part takes. If the last band runs past the bottom of the screen, the game
;  missed a frame (50 fps) there.
;
;    PERF	PERF_LOGIC	; before the game logic   (red)
;    PERF	PERF_DRAW	; before drawing          (green)
;    PERF	PERF_MUSIC	; before smk_frame        (blue)
;    PERF	PERF_BLIT	; waiting for the blitter (yellow)
;    PERF_IDLE			; done: back to the game's own colour, wait
;
;  perf_bg: the game's normal COLOR00 (set it once, default black).
;  Include perf.s in the code section and perf_vars in a bss section.
;  Costs nothing while perf_on is 0 (one tst.b per mark).
;=============================================================================
; (equates and the PERF / PERF_IDLE macros are in engine_macros.i)

; d0 = 0 off, else on (call from the DEV mode toggle)
perf_set:
	tst.w	d0
	sne	perf_on
	bne.s	.x
	move.w	perf_bg,$dff180
.x	rts
