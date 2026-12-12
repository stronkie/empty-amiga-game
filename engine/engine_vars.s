; Stronkie Soft engine - variables (include in a bss section, any memory)
	even
fl_count	ds.w	1
fl_last		ds.w	1
fl_hook		ds.l	1
fl_oldvec	ds.l	1
fl_vbr		ds.l	1
fl_flipat	ds.w	1
fl_flip		ds.b	1
fl_on		ds.b	1
fl_novbr	ds.b	1		; set before fl_install when there is no exec (WHDLoad, no Kickstart)
	even
fl_is		ds.b	22		; struct Interrupt for fl_install_os
	even
perf_bg		ds.w	1
perf_on		ds.b	1
	even
db_show		ds.l	1
db_draw		ds.l	1
db_cop		ds.l	1
db_step		ds.l	1
db_planes	ds.w	1
bob_row		ds.w	1		; bytes in one interleaved screen line (all planes)
bob_bpr		ds.w	1		; bytes per plane line (width / 8)
bob_planes	ds.w	1
bob_bg		ds.l	1		; clean background screen
bob_bufa	ds.l	1
bob_lista	ds.l	1		; -> current restore list of buffer A / B
bob_listb	ds.l	1
bob_cnta	ds.w	1
bob_cntb	ds.w	1
bob_rest_a	ds.b	BOB_MAX*8	; restore entries: offset.l, size.w, mod.w
bob_rest_b	ds.b	BOB_MAX*8
tb_rows		ds.l	TB_MAXROWS	; screen offset of every line (tb_init)
	even
bl_bpr		ds.w	1		; blit.s: bytes per plane line
bl_planes	ds.w	1
bl_lines	ds.w	1
bl_row		ds.w	1		; bytes per interleaved screen line
	even
