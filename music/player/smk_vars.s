; Stronkie Music Kit - player variables (include in a bss section)
	even
mt_song		ds.l	1
mt_tod		ds.l	1
mt_mask		ds.w	1
mt_songlen	ds.w	1
mt_speed	ds.w	1
mt_count	ds.w	1
mt_pos		ds.w	1
mt_row		ds.w	1
mt_break	ds.w	1
mt_brow		ds.w	1
mt_master	ds.w	1
mt_ended	ds.w	1
mt_once		ds.w	1
mt_bpm		ds.w	1
mt_lpt		ds.w	1
mt_acc		ds.w	1
mt_m8		ds.w	1
mt_fstep	ds.w	1
mt_ftarget	ds.w	1
mt_pend		ds.w	1
mt_samples	ds.b	31*16
mt_chan		ds.b	4*CH_SIZE
mt_on		ds.b	1
	even
