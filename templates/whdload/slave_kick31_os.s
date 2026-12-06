;*---------------------------------------------------------------------------
;  whdload.s - WHDLoad slave for Stronkie's Cafe (Kickstart 3.1 booter)
;  Based on Wepl's kick31.asm example (public domain).  WHDLoad starts a real
;  Kickstart 3.1 (40.063, needs DEVS:Kickstarts/kick40063.A600 + .RTB) with
;  the game drawer as a hard disk, then runs Cafe (the loader) from there.
;  Cafe1:, Cafe2: and Cafe3: are assigned to that drawer, so the cafe finds
;  every game without disk swapping.  1 MB chip memory, like an Amiga 500.
;  Created By Mark Stronks, Stronkie Soft 2026
;---------------------------------------------------------------------------*

	INCLUDE	whdload.i
	INCLUDE	whdmacros.i
	INCLUDE	lvo/dos.i

CHIPMEMSIZE	= $100000	;1 MB chip memory (Amiga 500 with 8372A Agnus)
FASTMEMSIZE	= 0		;no fast memory
NUMDRIVES	= 1
WPDRIVES	= %0000

BOOTDOS				;run the game from _bootdos
CACHECHIP
DOSASSIGN
FONTHEIGHT	= 8
HDINIT				;the game drawer as a hard disk
IOCACHE		= 1024
NO68020				;68000
POINTERTICKS	= 1
SETKEYBOARD
STACKSIZE	= 8000

slv_Version	= 17
slv_Flags	= WHDLF_NoError|WHDLF_Examine
slv_keyexit	= $59	;F10

	INCLUDE	whdload/kick31.s

slv_CurrentDir	dc.b	"data",0
slv_name	dc.b	"Stronkie's Cafe",0
slv_copy	dc.b	"2026 Mark Stronks, Stronkie Soft",0
slv_info	dc.b	"Created By Mark Stronks, Stronkie Soft",10
		INCLUDE	"slave_ver.i"
		dc.b	0
slv_config	= slv_base
	EVEN

_bootdos	move.l	(_resload,pc),a2	;A2 = resload
		moveq	#OLTAG_DOS,d0
		move.l	(4),a6
		jsr	(_LVOTaggedOpenLibrary,a6)
		lea	(_dosbase,pc),a0
		move.l	d0,(a0)
		move.l	d0,a6			;A6 = dosbase
	;the cafe's disks are all here
		lea	(_vol1,pc),a0
		sub.l	a1,a1
		bsr	_dos_assign
		lea	(_vol2,pc),a0
		sub.l	a1,a1
		bsr	_dos_assign
		lea	(_vol3,pc),a0
		sub.l	a1,a1
		bsr	_dos_assign
	;the loader
		lea	(_program,pc),a0
		move.l	a0,d1
		jsr	(_LVOLoadSeg,a6)
		move.l	d0,d7
		beq	.program_err
		move.l	d7,a1
		add.l	a1,a1
		add.l	a1,a1
		moveq	#_args_end-_args,d0
		lea	(_args,pc),a0
		jsr	(4,a1)
		pea	TDREASON_OK		;the player quit the cafe
		move.l	(_resload,pc),a2
		jmp	(resload_Abort,a2)

.program_err	jsr	(_LVOIoErr,a6)
		pea	(_program,pc)
		move.l	d0,-(a7)
		pea	TDREASON_DOSREAD
		jmp	(resload_Abort,a2)

_vol1		dc.b	"Cafe1",0
_vol2		dc.b	"Cafe2",0
_vol3		dc.b	"Cafe3",0
_program	dc.b	"Cafe",0
_args		dc.b	10
_args_end
	EVEN
_dosbase	dc.l	0
