; engine/input.i - equates + IN_ACTION macro for engine/input.s (include early)
IN_UP		equ	0
IN_F1		equ	1
IN_F2		equ	2
IN_SPACE	equ	3
IN_RETURN	equ	4
IN_LALT		equ	5
IN_RALT		equ	6
IN_NSRC		equ	7
IN_M_ALL	equ	$7f
IN_M_BTN	equ	$7e		; everything but UP
IN_MAXACT	equ	6
IN_CFGSIZE	equ	2+IN_MAXACT
IN_MAGIC	equ	$5343		; "SC"
IN_BUFSIZE	equ	10240+320
IN_D_RIGHT	equ	0
IN_D_LEFT	equ	1
IN_D_DOWN	equ	2
IN_D_UP		equ	3

IN_ACTION	macro			; name, default source, allowed mask
	dc.b	\2,0
	dc.w	\3
	dc.b	\1,0
	even
	endm

