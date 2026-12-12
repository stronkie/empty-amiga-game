; engine/input_vars.s - variables for engine/input.s (put in a bss section)
in_keys:	ds.b	128
in_cfg:		ds.b	IN_CFGSIZE
in_actp:	ds.l	IN_MAXACT
in_nact:	ds.w	1
in_dir:		ds.b	1
in_btn:		ds.b	1
in_act:		ds.b	1
in_actnew:	ds.b	1
in_src:		ds.b	1
in_lastf:	ds.b	1
in_dirty:	ds.b	1
in_kpoll:	ds.b	1
in_sel:		ds.w	1
in_rep:		ds.w	1
in_buf:		ds.l	1
in_ttl:		ds.l	1
