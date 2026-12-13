; ---------------------------------------------------------------------------
; Object 79 - shared checkpoint / PAST / FUTURE pole, MD CPU.
; Word subtype: low byte checkpoint number/camera lock; bits 8-9 head mode;
; Bit 10 starts the portal flash on yellow. Bits 11/12 select the path.
; One constructor selects a direct state. Signs never save checkpoint data.
; All heads borrow the Sonic 1 six-tile stem. See build_checkpoint_art.py.
Pole_child:		equ objoff_30 ; root: orbiting ball; ball: reciprocal parent
Pole_phase:		equ objoff_32 ; orbit step / time-post animation index
Pole_timer:		equ objoff_33 ; updates left in the animation
Pole_baseframe:		equ objoff_34 ; PAST 6 / FUTURE 8
Checkpoint_StarGroup:	equ objoff_36 ; word: this checkpoint's live portal slot

Obj79:
		move.l	#Map_Obj79,obMap(a0)
		move.b	#Map_Obj79_height,height_pixels(a0)
		move.b	#Map_Obj79_width,width_pixels(a0)
		clr.w	obGfx(a0)	; absolute words address the pole and time-sign banks
		ori.b	#4,obRender(a0)
		move.w	#$280,obPriority(a0)
		move.b	#2,obRoutine(a0)
		clr.w	Checkpoint_StarGroup(a0)
		move.w	obSubtype(a0),d0
		andi.w	#PoleType_Mask,d0
		cmpi.w	#PoleType_Past,d0
		beq.w	TimePole_Init
		cmpi.w	#PoleType_Future,d0
		beq.w	TimePole_Init
		move.l	#Checkpoint_Main,code(a0)
		bsr.w	Pole_ReadState
		btst	#0,d0
		bne.w	Checkpoint_SetActive
		bra.s	Checkpoint_Main

; Zero handles belong to Debug or scripted objects, never placement entry zero.
Pole_ReadState:
		move.w	respawn_addr(a0),d0
		beq.s	Pole_Consume.return
		jmp	(Object_RespawnRead).l

Pole_Consume:
		move.w	respawn_addr(a0),d0
		beq.s	.return
		jmp	(Object_RespawnConsume).l
.return:	rts

Checkpoint_Main:
		moveq	#0,d1
		move.b	(v_lastlamp).w,d1
		andi.b	#$7F,d1
		move.w	obSubtype(a0),d2
		andi.w	#$7F,d2
		cmp.b	d2,d1
		bhs.s	.already
		moveq	#8,d4
		bsr.w	Pole_Contact
		bcc.w	Pole_Draw
		bsr.w	Lamppost_StoreInfo
		bsr.s	Pole_Consume
		move.w	#SndID_Checkpoint,d0
		jsr	(PlaySound_Special).l
		move.b	#4,obRoutine(a0)
		move.w	#1,obFrame(a0)		; a touched checkpoint defaults to red
		bsr.w	Checkpoint_SpawnStars
		bsr.w	Checkpoint_SpawnBall
		bra.w	Pole_Draw
.already:
		bsr.s	Pole_Consume
Checkpoint_SetActive:
		move.w	#1,obFrame(a0)
		bsr.s	Checkpoint_SeatOrb
		bra.s	Pole_Draw
Checkpoint_SeatOrb:
		clr.w	Pole_child(a0)
		move.b	#4,obRoutine(a0)
		move.l	#Pole_Active,code(a0)
		rts
Pole_Active:
Pole_Draw:
		jmp	(MarkObjGone).l

; One temporary child follows a 32-step radius-eight orbit twice. No live
; trigonometry or per-frame mapping rebuild. A full pool seats the orb immediately.
; =============== S U B R O U T I N E =======================================

Checkpoint_SpawnBall:
		jsr	(FindFreeObj).l
		bne.s	Checkpoint_SeatOrb
		move.l	#Checkpoint_Ball,code(a1)
		move.w	a1,Pole_child(a0)
		move.w	a0,Pole_child(a1)
		move.l	obMap(a0),obMap(a1)
		move.w	obGfx(a0),obGfx(a1)
		move.b	#4,obRender(a1)
		move.w	#$200,obPriority(a1)	; the moving ball passes over the cap
		move.b	#8,width_pixels(a1)
		move.b	#8,height_pixels(a1)
		move.w	obFrame(a0),d0
		addq.w	#3,d0			; red/yellow standalone frames 4/5
		move.w	d0,obFrame(a1)
		move.b	#64,Pole_timer(a1)
		move.w	obX(a0),obX(a1)
		move.w	obY(a0),obY(a1)
		subi.w	#32,obY(a1)
		move.w	#3,obFrame(a0)
		move.l	#Checkpoint_WaitBall,code(a0)
		rts

Checkpoint_WaitBall:
		movea.w	Pole_child(a0),a1
		cmpi.l	#Checkpoint_Ball,code(a1)
		bne.w	Checkpoint_SetActive
		move.w	a0,d0
		cmp.w	Pole_child(a1),d0
		bne.w	Checkpoint_SetActive
		bra.w	Pole_Draw

Checkpoint_Ball:
		movea.w	Pole_child(a0),a1
		cmpi.l	#Checkpoint_WaitBall,code(a1)
		bne.s	.delete
		move.w	a0,d0
		cmp.w	Pole_child(a1),d0
		bne.s	.delete
		subq.b	#1,Pole_timer(a0)
		beq.s	.finish
		subq.b	#1,Pole_phase(a0)	; original checkpoint orbit direction
		andi.b	#31,Pole_phase(a0)
		moveq	#0,d0
		move.b	Pole_phase(a0),d0
		add.w	d0,d0
		lea	Checkpoint_Orbit(pc,d0.w),a2
		move.b	(a2)+,d0
		ext.w	d0
		add.w	obX(a1),d0
		move.w	d0,obX(a0)
		move.b	(a2),d0
		ext.w	d0
		add.w	obY(a1),d0
		move.w	d0,obY(a0)
		jmp	(DisplaySprite).l
.finish:
		move.w	obFrame(a0),d0
		subq.w	#3,d0			; seat the same color the child was drawing
		move.w	d0,obFrame(a1)
		exg	a0,a1
		bsr.w	Checkpoint_SeatOrb
		exg	a0,a1
		jmp	(DeleteObject).l

.delete:
		jmp	(DeleteObject).l

; World offsets from the pole. Center on the cap at Y-24 and start/end
; at the seated ball position (Y-32).
Checkpoint_Orbit:
		dc.b 0,-32,2,-32,3,-31,4,-31,6,-30,7,-28,7,-27,8,-26
		dc.b 8,-24,8,-22,7,-21,7,-20,6,-18,4,-17,3,-17,2,-16
		dc.b 0,-16,-2,-16,-3,-17,-4,-17,-6,-18,-7,-20,-7,-21,-8,-22
		dc.b -8,-24,-8,-26,-7,-27,-7,-28,-6,-30,-4,-31,-3,-31,-2,-32
		even

; =============== S U B R O U T I N E =======================================

TimePole_Init:
		movem.w	d0,-(sp)
		jsr	(Object_PathPriority).l
		movem.w	(sp)+,d0
		move.b	#6,Pole_baseframe(a0)
		cmpi.w	#PoleType_Past,d0
		beq.s	.frame
		addq.b	#2,Pole_baseframe(a0)
.frame:
		moveq	#0,d1
		move.b	Pole_baseframe(a0),d1
		move.w	d1,obFrame(a0)
		move.l	#TimePole_Main,code(a0)
		bsr.w	Pole_ReadState
		btst	#0,d0
		beq.s	TimePole_Main
		bra.w	TimePole_Done

TimePole_Main:
		moveq	#22,d4
		bsr.w	Pole_Contact
		bcc.w	Pole_Draw
		bsr.w	Pole_Consume
		clr.b	(TimeWarp_Frames).w
		move.b	#-1,(TimeWarp_Direction).w
		cmpi.b	#6,Pole_baseframe(a0)
		beq.s	.past
		move.b	#1,(TimeWarp_Direction).w
.past:
		move.b	#60,Pole_timer(a0)
		clr.b	Pole_phase(a0)
		move.b	#1,obTimeFrame(a0)
		move.l	#TimePole_Spin,code(a0)
		move.w	#SndID_Checkpoint,d0
		jsr	(PlaySound_Special).l
		bra.w	Pole_Draw

TimePole_Spin:
		subq.b	#1,Pole_timer(a0)
		beq.s	TimePole_Done
		subq.b	#1,obTimeFrame(a0)
		bpl.w	Pole_Draw
		move.b	#1,obTimeFrame(a0)
		addq.b	#1,Pole_phase(a0)
		andi.b	#7,Pole_phase(a0)
		moveq	#0,d0
		move.b	Pole_phase(a0),d0
		cmpi.b	#6,Pole_baseframe(a0)
		beq.s	.past
		addq.w	#8,d0
.past:
		moveq	#0,d1
		move.b	TimePole_Frames(pc,d0.w),d1
		move.w	d1,obFrame(a0)
		bra.w	Pole_Draw
TimePole_Done:
		moveq	#0,d1
		move.b	Pole_baseframe(a0),d1
		move.w	d1,obFrame(a0)
		addq.w	#1,obFrame(a0)
		move.b	#4,obRoutine(a0)
		move.l	#Pole_Active,code(a0)
		bra.w	Pole_Draw
TimePole_Frames:
		dc.b 6,10,11,10,7,10,11,10
		dc.b 8,10,11,10,9,10,11,10

; ---------------------------------------------------------------------------
; S3&K starpost entrance, skdisasm 5ce792968973cdf6a5b4858a01d28af9d9f151b7,
; sub_2D3C8 / loc_2D47E. Four orbiting stars share one composite SST and one
; synchronized four-tile DPLC slot. The six source tiles are three poses.
; The portal keeps its copied world-space center for movement and entry.
; The reciprocal slot link controls the checkpoint orb's color.
StarpostStars_age:	equ objoff_30 ; word, 1..512; touch starts at 128
StarpostStars_phase:	equ objoff_32 ; word, advances ten per update
StarpostStars_frame:	equ objoff_34 ; byte, mapping/DPLC pose 1..3
StarpostStars_Checkpoint: equ objoff_36 ; word, checkpoint slot for orb color
StarpostStars_Count = 4

Checkpoint_SpawnStars:
		cmpi.w	#20,(v_rings).w
		blo.s	.return
		tst.w	(f_demo).w
		bne.s	.return
		jsr	(FindFreeObj).l
		bne.s	.return
		move.l	#Checkpoint_Stars,code(a1)
		move.l	#Map_CheckpointStars,obMap(a1)
		move.w	#make_art_tile(ArtTile_CheckpointStars,0,0),obGfx(a1)
		move.b	#$44,obRender(a1)
		move.b	#40,mainspr_width(a1)
		move.b	#40,mainspr_height(a1)
		move.b	#StarpostStars_Count,mainspr_childsprites(a1)
		move.w	obX(a0),obX(a1)
		move.w	obY(a0),d0
		subi.w	#$30,d0
		move.w	d0,obY(a1)
		move.w	a0,StarpostStars_Checkpoint(a1)
		move.w	a1,Checkpoint_StarGroup(a0)
		btst	#2,obSubtype(a0)	; bit 10 selects the portal's first color
		beq.s	.return
		move.w	#2,obFrame(a0)
.return:	rts

Checkpoint_Stars:
		out_of_range.w	StarpostStars_Close
		addq.w	#1,StarpostStars_age(a0)
		move.w	StarpostStars_age(a0),d0
		cmpi.w	#$200,d0
		bhi.w	StarpostStars_Close
		bsr.w	StarpostStars_UpdateOrb
		addi.w	#10,StarpostStars_phase(a0)
		; Every group shares this clock and physical cache, including two
		; neighboring checkpoints. A refused complete upload leaves it unchanged.
		move.w	(Timer_frames).w,d0
		lsr.w	#1,d0
		andi.w	#3,d0
		cmpi.w	#3,d0
		bne.s	.pose
		moveq	#1,d0
.pose:
		addq.w	#1,d0
		move.b	d0,StarpostStars_frame(a0)
		lea	(DPLC_CheckpointStars).l,a2
		lea	(StarpostStars_ArtFrame).w,a3
		move.w	#ArtTile_CheckpointStars*tile_size,d4
		move.l	#Art_StarpostStars,d6
		jsr	(Load_DynamicPLC).l
		bcs.w	.return
		move.l	d7,-(sp)
		moveq	#StarpostStars_Count-1,d7
		move.w	StarpostStars_phase(a0),d6
		lea	subspr_data(a0),a2
.star:
		move.w	d6,d0
		jsr	(CalcSine).l
		asr.w	#5,d0
		asr.w	#3,d1
		move.w	d1,d3
		move.w	d6,d2
		andi.w	#$3E0,d2
		lsr.w	#5,d2
		moveq	#2,d5
		moveq	#0,d4
		cmpi.w	#$10,d2
		ble.s	.fold
		neg.w	d1
.fold:
		andi.w	#$F,d2
		cmpi.w	#8,d2
		ble.s	.wave
		neg.w	d2
		andi.w	#7,d2
.wave:
		lsr.w	#1,d2
		beq.s	.double
		add.w	d1,d4
.double:
		asl.w	#1,d1
		dbf	d5,.wave
		asr.w	#4,d4
		add.w	d4,d0
		move.w	StarpostStars_age(a0),d1
		cmpi.w	#$80,d1
		ble.s	.scale
		cmpi.w	#$180,d1
		ble.s	.position
		neg.w	d1
		addi.w	#$200,d1
.scale:
		muls.w	d1,d0
		muls.w	d1,d3
		asr.w	#7,d0
		asr.w	#7,d3
.position:
		add.w	obX(a0),d3
		add.w	obY(a0),d0
		move.w	d3,(a2)+
		move.w	d0,(a2)+
		clr.b	(a2)+
		move.b	StarpostStars_frame(a0),(a2)+
		addi.w	#$40,d6
		dbf	d7,.star
		move.l	(sp)+,d7
		cmpi.w	#$80,StarpostStars_age(a0)
		blo.s	.draw
		bsr.w	StarpostStars_CheckEntry
		tst.b	d0
		bne.s	StarpostStars_Close
.draw:
		move.w	#$200,d0
		jmp	(DisplaySprite3).l
.return:	rts

StarpostStars_Close:
		moveq	#-1,d0
		bsr.s	StarpostStars_UpdateOrb
		jmp	(DeleteObject).l

; d0.w = portal age, or -1 to unlink the orb and restore red.
; A recycled checkpoint or orbit slot never receives another post's color.
StarpostStars_UpdateOrb:
		move.w	StarpostStars_Checkpoint(a0),d1
		beq.s	.return
		movea.w	d1,a1
		move.w	a0,d1
		cmp.w	Checkpoint_StarGroup(a1),d1
		bne.s	.return
		move.l	code(a1),d2
		cmpi.l	#Pole_Active,d2
		beq.s	.phase
		cmpi.l	#Checkpoint_WaitBall,d2
		bne.s	.return
.phase:
		tst.w	d0
		bmi.s	.close
		move.b	obSubtype(a1),d1
		eor.b	d1,d0			; subtype bit 10 inverts the initial phase
		lsr.b	#2,d0
		andi.w	#1,d0			; red and yellow each last four updates
		bra.s	.color
.close:
		clr.w	Checkpoint_StarGroup(a1)
		moveq	#0,d0
.color:
		cmpi.l	#Checkpoint_WaitBall,d2
		beq.s	.orbit
		addq.w	#1,d0
		move.w	d0,obFrame(a1)
.return:	rts
.orbit:
		movea.w	Pole_child(a1),a2
		cmpi.l	#Checkpoint_Ball,code(a2)
		bne.s	.return
		move.w	a1,d1
		cmp.w	Pole_child(a2),d1
		bne.s	.return
		addq.w	#4,d0
		move.w	d0,obFrame(a2)
		rts

; Like S3&K, only the main actor enters (including solo Tails). Touching the
; visible stars is sufficient; the companion never pulls Sonic into a stage.
StarpostStars_CheckEntry:
		moveq	#0,d0
		cmpi.w	#Level,(v_gamemode).w
		bne.s	.return
		tst.b	(f_timecount).w
		beq.s	.return
		tst.w	(Debug_placement_mode).w
		bne.s	.return
		tst.b	(f_lockctrl).w
		bne.s	.return
		tst.b	(f_playerctrl).w
		bmi.s	.return
		lea	(v_player).w,a1
		tst.l	code(a1)
		beq.s	.return
		cmpi.b	#6,obRoutine(a1)
		bhs.s	.return
		tst.b	obControl(a1)
		bmi.s	.return
		move.l	a0,-(sp)
		movea.l	a1,a0
		jsr	(Player_TouchBounds).l
		movea.l	(sp)+,a0
		addi.w	#16,d4
		addi.w	#16,d5
		lea	subspr_data(a0),a1
		moveq	#StarpostStars_Count-1,d1
.star:
		move.w	(a1),d0
		sub.w	d2,d0
		addq.w	#8,d0
		cmp.w	d4,d0
		bhs.s	.next
		move.w	2(a1),d0
		sub.w	d3,d0
		addq.w	#8,d0
		andi.w	#Level_YWrapMask,d0
		cmp.w	d5,d0
		blo.s	.enter
.next:
		addq.w	#next_subspr,a1
		dbf	d1,.star
		moveq	#0,d0
.return:	rts
.enter:
		move.b	#1,(Starpost_BonusActive).l
		move.w	#BonusStage,(v_gamemode).w
		clr.b	(f_timecount).w
		moveq	#1,d0
		rts

; d4 = trigger half-width; carry set and a1 = the actual live contacting actor.
; Preserve d7, the object executor's DBF counter. Filter by each actor's own
; collision path when requested; one actor cannot lend the other its layer.
Pole_Contact:
		tst.w	(Debug_placement_mode).w
		bne.s	.miss
		tst.b	(f_playerctrl).w
		bmi.s	.miss
		lea	(v_player).w,a1
		bsr.s	.actor
		bcs.s	.return
		lea	(v_player2).w,a1
.actor:
		tst.l	code(a1)
		beq.s	.miss
		cmpi.b	#6,obRoutine(a1)
		bhs.s	.miss
		tst.b	obControl(a1)
		bmi.s	.miss
		move.w	obX(a1),d0
		sub.w	obX(a0),d0
		add.w	d4,d0
		move.w	d4,d1
		add.w	d1,d1
		cmp.w	d1,d0
		bhs.s	.miss
		move.w	obY(a1),d0
		sub.w	obY(a0),d0
		addi.w	#64,d0
		cmpi.w	#104,d0
		bhs.s	.miss
		jsr	(Object_MatchesPath).l
		bne.s	.miss
		ori.b	#1,ccr
.return:	rts
.miss:
		andi.b	#$FE,ccr
		rts

; Existing checkpoint snapshot/respawn contract; time poles never enter it.
Lamppost_StoreInfo:
		move.w	obSubtype(a0),d0
		move.b	d0,(v_lastlamp).w
		move.b	(v_lastlamp).w,(v_lastlamp+1).w
		move.w	obX(a0),(v_lamp_xpos).w
		move.w	obY(a0),(v_lamp_ypos).w
		move.w	(v_player+obGfx).w,(v_lamp_mainchar).w
		move.w	(v_player+obTopSolidBit).w,(v_lamp_solid).w
		jsr	(Player_SizeFlags).l
		move.b	d1,(v_lamp_size_flags).w
		move.w	(v_rings).w,(v_lamp_rings).w
		move.b	(v_lifecount).w,(v_lamp_lives).w
		move.l	(v_time).w,(v_lamp_time).w
	;	move.b	(Dynamic_Resize_Routine).w,(v_lamp_dle).w
		move.w	(Camera_Max_Y_pos).w,(v_lamp_limitbtm).w
		move.w	(Camera_RAM).w,(v_lamp_scrx).w
		move.w	(Camera_Y_pos).w,(v_lamp_scry).w
		move.w	(Camera_BG_X_pos).w,(v_lamp_bgscrx).w
		move.w	(Camera_BG_Y_pos).w,(v_lamp_bgscry).w
		move.w	(Camera_BG2_X_pos).w,(v_lamp_bg2scrx).w
		move.w	(Camera_BG2_Y_pos).w,(v_lamp_bg2scry).w
		move.w	(Camera_BG3_X_pos).w,(v_lamp_bg3scrx).w
		move.w	(Camera_BG3_Y_pos).w,(v_lamp_bg3scry).w
		move.w	(v_waterpos2).w,(v_lamp_wtrpos).w
		move.b	(v_wtr_routine).w,(v_lamp_wtrrout).w
		move.b	(f_wtr_state).w,(v_lamp_wtrstat).w
		rts
; End of function Lamppost_StoreInfo


; =============== S U B	R O U T	I N E =======================================


Lamppost_LoadInfo:
		move.b	(v_lastlamp+1).w,(v_lastlamp).w
		move.w	(v_lamp_xpos).w,(v_player+obX).w
		move.w	(v_lamp_ypos).w,(v_player+obY).w
		tst.b	(Starpost_BonusActive).l
		beq.s	.death
		move.w	(Starpost_BonusRings).l,(v_rings).w
		move.b	(Starpost_BonusLifeFlags).l,(v_lifecount).w
		move.l	(Starpost_BonusTime).l,(v_time).w
		bra.s	.graphics
.death:
		move.w	(v_lamp_rings).w,(v_rings).w
		move.b	(v_lamp_lives).w,(v_lifecount).w
		clr.w	(v_rings).w
		clr.b	(v_lifecount).w
		move.l	(v_lamp_time).w,(v_time).w
		move.b	#60-1,(v_timecent).w
		subq.b	#1,(v_timesec).w
.graphics:
		move.w	(v_lamp_mainchar).w,(v_player+obGfx).w
		move.w	(v_lamp_solid).w,(v_player+obTopSolidBit).w
	;	move.b	(v_lamp_dle).w,(Dynamic_Resize_Routine).w
		move.b	(v_lamp_wtrrout).w,(v_wtr_routine).w
		move.w	(v_lamp_limitbtm).w,(Camera_Max_Y_pos).w
		move.w	(v_lamp_limitbtm).w,(Camera_Max_Y_pos_target).w
		move.w	(v_lamp_scrx).w,(Camera_RAM).w
		move.w	(v_lamp_scry).w,(Camera_Y_pos).w
		move.w	(v_lamp_bgscrx).w,(Camera_BG_X_pos).w
		move.w	(v_lamp_bgscry).w,(Camera_BG_Y_pos).w
		move.w	(v_lamp_bg2scrx).w,(Camera_BG2_X_pos).w
		move.w	(v_lamp_bg2scry).w,(Camera_BG2_Y_pos).w
		move.w	(v_lamp_bg3scrx).w,(Camera_BG3_X_pos).w
		move.w	(v_lamp_bg3scry).w,(Camera_BG3_Y_pos).w
		tst.b	(Water_flag).w	; does the level have water?
		beq.s	+		; if not, branch to skip loading water stuff
		move.w	(v_lamp_wtrpos).w,(v_waterpos2).w
		move.b	(v_lamp_wtrrout).w,(v_wtr_routine).w
		move.b	(v_lamp_wtrstat).w,(f_wtr_state).w
+
		tst.b	(v_lastlamp).w
		bpl.s	.return
		move.w	(v_lamp_xpos).w,d0
		subi.w	#$A0,d0
		move.w	d0,(Camera_Min_X_pos).w
.return:	rts
; End of function Lamppost_LoadInfo
