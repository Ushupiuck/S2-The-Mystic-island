; Mega Drive main-68000 stage background. Plane B alternates between two
; preloaded tilemaps. The CD ASIC fills the hidden pattern bank in two passes:
; far scenery with a scanline wave, then the transparent bird/fish checker.

S1_SSBGLoad:
		jsr	(MCD_AcquireWordRAM).l
		bcs.w	MCD_Unavailable
		lea	(SSBG_StampData).l,a0
		lea	(MCD_SSStampMaps).l,a1
		move.w	#bytesToLcnt(SSBG_StampData_End-SSBG_StampData),d0
.copy:
		move.l	(a0)+,(a1)+
		dbf	d0,.copy
		; Blank tile zero even when VRAM clear is disabled.
		locVRAM 0
		moveq	#0,d0
		rept	tile_size/4
		move.l	d0,(vdp_data_port).l
		endm
		copyTilemap	SSBG_PlaneMaps,vram_bg,64,32
		copyTilemap	SSBG_PlaneMaps+plane_size_64x32,SSBG_Plane0,64,32
		copyTilemap	SSBG_PlaneMaps+2*plane_size_64x32,SSBG_Plane1,64,32
		move.b	#1,(v_ssbg_front_page).w	; first composite goes into page 0
		rts

; Run after the playfield's final PRG-RAM read. The ASIC renders between
; these short setup/poll commands. Busy replies leave the upload state alone.
S1SS_BgUpdate:
		; Music_Prepare runs before the next VBlank and can need Word RAM.
		tst.w	(Music_PendingSong).l
		bne.w	.return
		tst.w	(v_ssbg_ready_pose).w
		beq.s	.job
		tst.w	(v_bsbganim).w
		bne.w	.return
		bsr.w	S1SS_BgRequestedPose	; discard an old pose left behind by an opaque transition
		cmp.w	(v_ssbg_ready_pose).w,d1
		beq.w	.return
		clr.w	(v_ssbg_ready_pose).w
.job:
		move.b	(v_ssbg_job_state).w,d0
		beq.s	.start
		cmpi.b	#SSBG_RenderFar,d0
		beq.s	.near
		cmpi.b	#SSBG_RenderNear,d0
		beq.w	.collect
		bra.w	.upload
.start:
		bsr.w	S1SS_BgRequestedPose
		tst.w	d1
		beq.w	.return
		move.w	d1,-(sp)
		jsr	(MCD_ReleaseWordRAM).l
		bcs.s	.discard
		move.w	(v_hscrolltablebuffer+2).w,d0
		move.w	(v_ssbg_clock).w,d2
		moveq	#0,d1			; bubbles behind the fish
		cmpi.w	#8,(sp)
		blo.s	.coords
		moveq	#1,d1			; clouds behind the birds
		move.w	d0,d3
		asr.w	#1,d3
		add.w	d3,d0			; clouds drift against the checker
		moveq	#0,d2			; the clouds scroll horizontally
.coords:
		move.w	d0,(MCD_MainArgument+2).l
		move.w	d2,(MCD_MainArgument+4).l
		move.w	(v_ssbg_clock).w,(MCD_MainArgument+6).l
		moveq	#MCD_CommandSSBg,d0
		jsr	(MCD_Command).l
		bcs.s	.discard
		tst.w	d0
		bne.s	.discard
		move.w	(sp)+,(v_ssbg_job_pose).w
		move.b	#SSBG_RenderFar,(v_ssbg_job_state).w
		rts
.discard:
		addq.w	#2,sp
		rts
.near:
		jsr	(MCD_ReleaseWordRAM).l
		bcs.w	.return
		move.w	(v_ssbg_job_pose).w,d1
		lsr.w	#1,d1
		addq.w	#1,d1			; pose IDs 2..12 select stamp maps 2..7
		moveq	#MCD_CommandSSBg,d0
		jsr	(MCD_Command).l
		bcs.w	.return
		tst.w	d0
		bne.s	.return
		move.b	#SSBG_RenderNear,(v_ssbg_job_state).w
		rts
.collect:
		moveq	#-1,d1			; collect only after the ASIC stops
		moveq	#MCD_CommandSSBg,d0
		jsr	(MCD_Command).l
		bcs.s	.return
		tst.w	d0
		bne.s	.return
		move.b	#SSBG_Upload,(v_ssbg_job_state).w
		clr.w	(v_ssbg_uploaded).w
.upload:
		cmpi.w	#VDP_Command_Buffer_Slot,(VDP_Command_Buffer_Slot).w
		beq.s	.return
		jsr	(MCD_AcquireWordRAM).l
		bcs.s	.return
		moveq	#0,d1
		move.w	(v_ssbg_uploaded).w,d1
		move.w	d1,d2
		addi.l	#MCD_SSImage,d1
		addi.w	#SSBG_Pattern0,d2
		tst.b	(v_ssbg_front_page).w
		bne.s	.queue
		addi.w	#SSBG_Pattern1-SSBG_Pattern0,d2
.queue:
		move.w	#SSBG_UploadBytes/2,d3
		bsr.w	QueueDMATransfer
		addi.w	#SSBG_UploadBytes,(v_ssbg_uploaded).w
		cmpi.w	#SSBG_ImageBytes,(v_ssbg_uploaded).w
		blo.s	.return
		move.w	(v_ssbg_job_pose).w,(v_ssbg_ready_pose).w
		clr.b	(v_ssbg_job_state).w
.return:
		rts

; Prefetch the first checker behind the opaque transition, or the next pose
; while the current one is visible. Long poses refresh the parallax.
S1SS_BgRequestedPose:
		move.w	(v_bsbganim).w,d1
		beq.s	.opaque
		cmpi.w	#SSBG_PrefetchLead+SSBG_JobFrames-1,(v_palbs_time).w
		bhi.s	.hold
		move.w	(v_palbs_num).w,d0
		bsr.s	S1SS_BgCycleEntry
		move.b	1(a0),d1
		cmpi.w	#SSBG_PrefetchLead,(v_palbs_time).w
		bls.s	.return
		; Reserve the ASIC and upload slots before the next pose is due.
		cmp.w	(v_bsbganim).w,d1
		bne.s	.idle
.hold:
		cmpi.w	#6,d1
		beq.s	.return
		cmpi.w	#12,d1
		beq.s	.return
.idle:
		moveq	#0,d1
.return:
		rts
.opaque:
		move.w	(v_palbs_num).w,d2
		moveq	#31,d3
.look:
		move.w	d2,d0
		bsr.s	S1SS_BgCycleEntry
		move.b	1(a0),d1
		bne.s	.return
		addq.w	#1,d2
		dbf	d3,.look
		rts

S1SS_BgCycleEntry:
		andi.w	#$1F,d0
		move.w	d0,d1
		add.w	d0,d0
		add.w	d1,d0
		lea	(S1SS_BgCycle).l,a0
		adda.w	d0,a0
		moveq	#0,d1
		rts

; DMA has consumed the complete page before this step. The palette
; clock waits only if the next discrete pose still lacks a complete page.
S1SS_BgVBlank:
		tst.w	(f_pause).w
		bne.w	.scroll
		; Match the old checker motion: one pixel per hold frame.
		move.w	(v_bsbganim).w,d0
		cmpi.w	#6,d0
		beq.s	.pan_left
		cmpi.w	#12,d0
		bne.s	.next_pose
		addq.w	#1,(v_hscrolltablebuffer+2).w
		bra.s	.tick
.pan_left:
		subq.w	#1,(v_hscrolltablebuffer+2).w
.tick:
		addq.w	#1,(v_ssbg_clock).w
.next_pose:
		tst.w	(v_palbs_time).w
		bne.s	.palette
		move.w	(v_palbs_num).w,d0
		bsr.s	S1SS_BgCycleEntry
		move.b	1(a0),d1
		beq.s	.palette
		cmp.w	(v_bsbganim).w,d1
		beq.s	.palette
		cmp.w	(v_ssbg_ready_pose).w,d1
		bne.s	.motion
.palette:
		bsr.w	PalCycle_S1SS
.motion:
		move.w	(v_bsbganim).w,d0
		beq.s	.opaque
		cmp.w	(v_ssbg_ready_pose).w,d0
		bne.s	.scroll
		move.w	d0,(v_ssbg_display_pose).w
		clr.w	(v_ssbg_ready_pose).w
		bchg	#0,(v_ssbg_front_page).w
		beq.s	.page1
		move.w	#$8400+(SSBG_Plane0>>13),(vdp_control_port).l
		bra.s	.scroll
.page1:
		move.w	#$8400+(SSBG_Plane1>>13),(vdp_control_port).l
		bra.s	.scroll
.opaque:
		clr.w	(v_ssbg_clock).w
		tst.w	(v_ssbg_display_pose).w
		beq.s	.scroll
		clr.w	(v_ssbg_display_pose).w
		move.w	#$8400+(vram_bg>>13),(vdp_control_port).l
.scroll:
		locVRAM vram_hscroll
		move.l	(v_hscrolltablebuffer).w,(vdp_data_port).l
		rts

; The far layer uses three P3 shades. P3's low slots still color the
; playfield, and 13..15 can be shared with the opaque transition.
S1SS_BgPalette:
		tst.w	(v_ssbg_display_pose).w
		beq.s	.return
		move.l	#vdpComm($7A,CRAM,WRITE),(vdp_control_port).l
		move.w	(v_palette+$50).w,(vdp_data_port).l
		move.w	(v_palette+$54).w,(vdp_data_port).l
		move.w	(v_palette+$58).w,(vdp_data_port).l
.return:
		rts
