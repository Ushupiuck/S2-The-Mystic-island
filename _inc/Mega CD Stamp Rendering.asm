; Mega-CD sub-68000. Start a 128x128 stamp pass, or return the complete
; Word-RAM image to MD. The Gate Array continues independently after ack.
; First argument word: 0/1 far texture, 2..7 checker pose, -1 collect.
; Far passes also read starting X/Y and wave phase from the next three words.
MCD_SubSSBg:
		tst.b	(MCD_SubStampControl).w
		bmi.w	.busy
		move.w	(MCD_SubMainArgument).w,d0
		bmi.w	MCD_SubEntry.returnRAM
		cmpi.w	#8,d0
		bhs.w	.busy
		andi.b	#~MCD_StampPriorityMask&$FF,(MCD_SubMemoryMode).w
		moveq	#0,d1
		moveq	#0,d2
		moveq	#0,d3
		cmpi.w	#2,d0
		bhs.s	.checker
		move.w	(MCD_SubMainArgument+2).w,d1
		move.w	(MCD_SubMainArgument+4).w,d2
		move.w	(MCD_SubMainArgument+6).w,d3
		bra.s	.trace
.checker:
		ori.b	#MCD_StampOverwrite,(MCD_SubMemoryMode).w
.trace:
		lsl.w	#3,d1			; integer pixels to 13.3
		lsl.w	#3,d2
		moveq	#(MCD_SSImageSide-1),d4
		lea	(MCD_SSTrace_Sub).l,a0
		lea	MCD_SSStampWave(pc),a1
		cmpi.w	#2,d0
		blo.s	.far_lines
.near_lines:
		clr.w	(a0)+			; align the checker across the repeating page
		move.w	d2,(a0)+
		move.l	#$08000000,(a0)+	; 5.11: one source pixel per output pixel
		addq.w	#8,d2
		dbf	d4,.near_lines
		bra.s	.start
.far_lines:
		move.w	d3,d5
		andi.w	#$3F,d5
		move.b	(a1,d5.w),d5
		ext.w	d5			; signed 13.3 wave offset
		add.w	d1,d5
		move.w	d5,(a0)+
		move.w	d2,(a0)+
		move.l	#$08000000,(a0)+
		addq.w	#8,d2
		addq.w	#1,d3
		dbf	d4,.far_lines
.start:
		lea	(MCD_SubStampControl).w,a0
		move.w	#1,(a0)+		; repeated 256x256 map, sixteen-pixel stamps
		lsl.w	#7,d0			; $200-byte map stride, register uses longwords
		addi.w	#(MCD_SSStampMaps-MCD_WordRAM)/4,d0
		move.w	d0,(a0)+		; stamp map selector
		move.w	#MCD_SSImageSide/8-1,(a0)+		; number of tile rows minus one
		move.w	#(MCD_SSImage-MCD_WordRAM)/4,(a0)+
		clr.w	(a0)+			; image dot offset
		move.w	#MCD_SSImageSide,(a0)+	; output width in pixels
		move.w	#MCD_SSImageSide,(a0)+	; output height in pixels
		move.w	#(MCD_SSTrace-MCD_WordRAM)/4,(MCD_SubStampTraceBase).w
		moveq	#0,d0
		rts
.busy:
		moveq	#1,d0
		rts

; Other non-level users (such as a new song) keep the regular ownership
; API. Wait for the current hardware pass before handing Word RAM back.
MCD_SubWaitStamp:
		move.w	#MCD_WaitLimit,d3
.wait:
		tst.b	(MCD_SubStampControl).w
		bpl.s	.ready
		dbf	d3,.wait
		moveq	#-1,d0
		rts
.ready:
		moveq	#0,d0
		rts

; 64-line wave in eighths of a pixel. The foreground pass is straight.
MCD_SSStampWave:
		dc.b	0,4,7,10,14,17,20,23,25,28,30,32,33,34,35,36
		dc.b	36,36,35,34,33,32,30,28,25,23,20,17,14,10,7,4
		dc.b	0,-4,-7,-10,-14,-17,-20,-23,-25,-28,-30,-32,-33,-34,-35,-36
		dc.b	-36,-36,-35,-34,-33,-32,-30,-28,-25,-23,-20,-17,-14,-10,-7,-4
		even
