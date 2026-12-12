; ===========================================================================
; Mega Drive main-68000 terrain callers, included by md-main.asm.
; Geometry and tilemap construction execute in Mega CD Terrain.asm on CD.
; Main retains player/object control and the actual VDP writes.
; ===========================================================================

; The MD supplies ROM data once per level. Resident CD tables then serve every
; frame without further block/layout/height copies.
MCD_LoadTerrain:
		lea	(MCD_TerrainIndexStage).l,a1
		movea.l	(v_colladdr1).w,a0
		move.w	(MCD_TerrainIndexBytes).l,d0
		move.w	#MCD_TerrainIndexCapacity,d1
		sub.w	d0,d1			; only clear the unused tail
		lsr.w	#1,d0
		subq.w	#1,d0
.index:
		move.w	(a0)+,(a1)+
		dbf	d0,.index
		lsr.w	#2,d1
		bcc.s	.clear_longs
		clr.w	(a1)+			; an odd number of unused index words
.clear_longs:
		subq.w	#1,d1
		bmi.s	.profiles
.clear:
		clr.l	(a1)+
		dbf	d1,.clear
.profiles:
		; The ROM bank follows the staging order: heights, widths, angles.
		lea	(ColArray1).l,a0
		move.w	#bytesToLcnt(CollisionProfiles_End-ColArray1),d0
.copy:
		move.l	(a0)+,(a1)+
		dbf	d0,.copy
		jsr	(MCD_ReleaseWordRAM).l
		jcs	MCD_Unavailable
		moveq	#MCD_CommandTerrainLoad,d0
		move.w	(Camera_Min_Y_pos).w,d1	; negative enables the foreground Y seam
		jsr	(MCD_Command).l
		jcs	MCD_Unavailable
		move.b	#1,(MCD_TerrainReady).l
		move.b	#1,(MCD_SubControl+1).l
		rts

; ===========================================================================
; Preserve d7, which was not scratch in the original collision ABI. Each entry
; submits one whole operation; paired player sensors never make separate calls.
; Ordinary players push a landing callback. Gliding needs both contact bits
; from the same pass so it can try the wall first at a floor corner.
Player_AirCollision:
MCD_PlayerAirCollision:
		bsr.s	Player_AirContacts
		btst	#MCD_ServiceLanded,d0
		beq.s	.airborne
		movea.l	(sp)+,a1
		jmp	(a1)
.airborne:
		addq.w	#4,sp
		rts

; Return the contact flags in d0.b before another request can reuse them.
Player_AirContacts:
		move.l	a5,-(sp)
		move.w	sr,-(sp)
		disable_ints
		lea	(MCD_MainArgument).l,a5
		move.w	obX(a0),(a5)+
		move.w	obY(a0),(a5)+
		move.l	obVelX(a0),(a5)+
		move.w	obHeight(a0),(a5)+
		move.b	obAngle(a0),(a5)+
		move.b	obStatus(a0),(a5)+
		; Send this actor's boolean, not the shared player bitfield.
		move.b	(f_wtunnelmode).w,d0
		cmpa.w	#v_player2,a0
		bne.s	+
		lsr.b	#1,d0
+
		andi.b	#1,d0
		move.b	d0,(MCD_MainFlags).l
		moveq	#0,d0
		move.b	obTopSolidBit(a0),d0
		lsl.w	#4,d0
		or.b	obLRBSolidBit(a0),d0
		lsl.w	#8,d0
		ori.b	#MCD_CommandTerrainAir,d0
		bsr.w	MCD_TerrainRequest
		lea	(MCD_SubResult).l,a5
		move.w	(a5),obX(a0)
		move.w	2(a5),obY(a0)
		move.l	4(a5),obVelX(a0)
		move.b	(MCD_SubFlags).l,d0
		btst	#MCD_ServiceInertia,d0
		beq.s	.inertia
		move.w	8(a5),obInertia(a0)
.inertia:
		move.w	$A(a5),obHeight(a0)
		move.b	$C(a5),obAngle(a0)
		move.b	$D(a5),obStatus(a0)
		move.b	obAngle(a0),d3
		move.w	(sp)+,sr
		movea.l	(sp)+,a5
		rts

terraincall: macro operation
		move.l	d7,-(sp)
		moveq	#operation,d7
		bra.w	MCD_TerrainObject
		endm

AnglePos:
		terraincall MCD_TerrainAnglePos
CalcRoomInFront:
		terraincall MCD_TerrainRoomInFront
sub_13102:
		terraincall MCD_TerrainRoomOverhead
loc_13146:
		terraincall MCD_TerrainFloorPair
Sonic_DontRunOnWalls:
		terraincall MCD_TerrainCeilingPair
ChkFloorEdge:
		terraincall MCD_TerrainFloorEdge
ChkFloorEdge_Part2:
		terraincall MCD_TerrainFloorEdgeX
ObjHitFloor:
		move.w	obX(a0),d3
ObjHitFloor2:
		; The common enemy/ring probe needs just X, Y and its radii. Keep the
		; six-byte packet separate from the player's twelve-byte contact state.
		move.w	sr,-(sp)
		disable_ints
		move.w	d3,(MCD_MainArgument).l
		move.w	obY(a0),(MCD_MainArgument+2).l
		move.w	obHeight(a0),(MCD_MainArgument+4).l
		moveq	#MCD_TerrainObjectFloorX,d0
		bsr.w	MCD_TerrainRequest
		move.w	(MCD_SubResult+4).l,d1
		move.w	(MCD_SubResult+8).l,d3
		move.b	(MCD_SubResult+$A).l,(Primary_Angle).w
		move.w	(sp)+,sr
		tst.w	d1
		rts
sub_132EE:
		terraincall MCD_TerrainRightSensor
Sonic_HitWall:
		terraincall MCD_TerrainLeftSensor
ObjHitWallRight:
		terraincall MCD_TerrainObjectRight
ObjHitWallLeft:
		terraincall MCD_TerrainObjectLeft
ObjHitCeiling:
		terraincall MCD_TerrainObjectCeiling

MCD_TerrainObject:
		movem.l	d4-d6/a5-a6,-(sp)
		move.w	sr,-(sp)
		disable_ints
		lea	(MCD_MainArgument).l,a5
		move.w	d0,d4
		cmpi.b	#MCD_TerrainAnglePos,d7
		bne.s	.inputAngle
		; Ground attachment needs the signed integer X/Y speeds. Reuse the
		; otherwise unused command high byte and flags byte for this operation.
		move.b	obVelX(a0),d4
		move.b	obVelY(a0),(MCD_MainFlags).l
.inputAngle:
		lsl.w	#8,d4		; input angle / integer X speed in command high byte
		or.w	d7,d4
		cmpi.b	#MCD_TerrainFloorEdgeX,d7
		beq.s	.haveX
		cmpi.b	#MCD_TerrainObjectRight,d7
		beq.s	.offsetX
		cmpi.b	#MCD_TerrainObjectLeft,d7
		beq.s	.offsetX
		move.w	obX(a0),d3
		bra.s	.haveX
.offsetX:
		add.w	obX(a0),d3
.haveX:
		move.w	obY(a0),d2
		cmpi.b	#MCD_TerrainRoomInFront,d7
		bne.s	.coordinates
		; Project on MD while velocities are already local; send the resulting
		; coordinates rather than extending the compact request with velocities.
		move.l	obX(a0),d3
		move.l	obY(a0),d2
		move.w	obVelX(a0),d1
		ext.l	d1
		asl.l	#8,d1
		add.l	d1,d3
		move.w	obVelY(a0),d1
		ext.l	d1
		asl.l	#8,d1
		add.l	d1,d2
		swap	d2
		swap	d3
.coordinates:
		move.w	d3,(a5)+
		move.w	d2,(a5)+
		move.w	obHeight(a0),(a5)+
		move.b	obAngle(a0),(a5)+
		cmpi.b	#MCD_TerrainRoomInFront,d7
		beq.s	.forwardPacket
		move.b	obStatus(a0),(a5)+
		move.w	obTopSolidBit(a0),(a5)+
		move.b	stick_to_convex(a0),(a5)+
		cmpi.b	#MCD_TerrainAnglePos,d7
		bne.s	.sensorPacket
		move.b	obVelY+1(a0),(a5)+
		bra.s	.request
.sensorPacket:
		move.b	obPrevAni(a0),(a5)+
		bra.s	.request
.forwardPacket:
		move.b	obVelY+1(a0),(a5)+
		move.w	obTopSolidBit(a0),(a5)+
		move.w	obVelX(a0),(a5)+
		move.b	obVelY(a0),(MCD_MainFlags).l
.request:
		move.w	d4,d0
		bsr.w	MCD_TerrainRequest
		lea	(MCD_SubResult).l,a5
		cmpi.b	#MCD_TerrainAnglePos,d7
		beq.s	.attach
		move.w	(a5),d0
		move.w	4(a5),d1
		move.w	6(a5),d2
		move.w	8(a5),d3
		bra.s	.angles
.attach:
		move.w	(a5),obX(a0)
		move.w	4(a5),obY(a0)
		move.b	6(a5),obAngle(a0)
		move.b	7(a5),obStatus(a0)
		btst	#MCD_ServiceDetached,(MCD_SubFlags).l
		beq.s	.distance
		move.b	#1,obPrevAni(a0)
.distance:
		move.w	$C(a5),d1
.angles:
		move.b	$A(a5),(Primary_Angle).w
		move.b	$B(a5),(Secondary_Angle).w
		move.w	(sp)+,sr
		movem.l	(sp)+,d4-d6/a5-a6
		move.l	(sp)+,d7
		tst.w	d1		; callers branch on distance immediately after returning
		rts

; Vertical rider clearance retains its explicit Y/radii contract. Pose
; expansion also supplies a proposed X and outward direction through the same
; shape packet; the command high byte carries the direction. Byte eight
; supplies outward edge travel, normally when the normal radius grows.
; Only d0-d3 are scratch. No writes to the actor or MD angle buffers.
Player_ProbeHeadroom:
		move.w	obX(a0),d3
		move.b	#$80,d1
Player_ProbeShapeRoom:
		move.l	a5,-(sp)
		move.w	sr,-(sp)
		disable_ints
		lea	(MCD_MainArgument).l,a5
		move.w	d3,(a5)+
		move.w	d2,(a5)+
		move.w	d0,(a5)+
		move.w	obTopSolidBit(a0),(a5)
		moveq	#0,d2
		move.b	obHeight(a0),d2
		btst	#status.player.in_air,obStatus(a0)
		bne.s	.height
		cmpi.b	#AniIDSonAni_Duck,obAnim(a0)
		beq.s	.compact
		cmpi.b	#AniIDSonAni_Spindash,obAnim(a0)
		bne.s	.height
.compact:
		jsr	(Player_RollSize).l
		lsr.w	#8,d0
		cmp.w	d2,d0
		bhs.s	.height
		move.w	d0,d2
.height:
		moveq	#0,d0
		move.b	(MCD_MainArgument+4).l,d0
		sub.w	d2,d0
		bhi.s	.sweep
		clr.w	d0
.sweep:
		add.w	d0,d0			; support-preserving growth moves the head twice
		move.b	d0,2(a5)
		clr.b	3(a5)			; ordinary clearance uses both boundary pixels
Player_ProbeShapeRoomRequest:
		lsl.w	#8,d1
		move.b	#MCD_TerrainHeadroom,d1
		move.w	d1,d0
		bsr.w	MCD_TerrainRequest
		move.w	(sp)+,sr
		movea.l	(sp)+,a5
		move.w	d0,d1
		rts

; The same shape query with explicit outward travel in d4.w. Moving supports
; sweep the carried body's leading edge, including thin walls crossed in one
; update. Normal/tangent radii and proposed X/Y retain the d0-d3 contract;
; d4 and the actor are preserved. Duplicate the short packet setup so growth
; and ordinary clearance pay no extra dispatch or register-save cost.
Player_ProbeShapeRoomTravel:
		move.l	a5,-(sp)
		move.w	sr,-(sp)
		disable_ints
		lea	(MCD_MainArgument).l,a5
		move.w	d3,(a5)+
		move.w	d2,(a5)+
		move.w	d0,(a5)+
		move.w	obTopSolidBit(a0),(a5)
		move.b	d4,2(a5)
		move.b	#1,3(a5)		; rider side sweep: exclude the foot-contact row
		bra.s	Player_ProbeShapeRoomRequest

; Explicit-coordinate API retained for callers such as the terrain conveyor.
FindFloor:
		move.l	d7,-(sp)
		moveq	#MCD_CommandTerrainFloor,d7
		bra.s	MCD_TerrainProbe
FindWall:
		move.l	d7,-(sp)
		moveq	#MCD_CommandTerrainWall,d7
MCD_TerrainProbe:
		movem.l	d4-d6/a5,-(sp)
		move.w	sr,-(sp)
		disable_ints
		lea	(MCD_MainArgument).l,a5
		move.w	d3,(a5)+
		move.w	d2,(a5)+
		move.w	d5,(a5)+
		move.w	d6,(a5)+
		move.w	a3,(a5)+
		move.l	(Collision_addr).w,d0
		cmp.l	(v_colladdr2).w,d0
		seq	(a5)+
		move.b	(a4),(a5)
		move.w	d7,d0
		bsr.w	MCD_TerrainRequest
		lea	(MCD_SubResult).l,a5
		move.w	(a5),d0
		move.w	4(a5),d1
		move.w	6(a5),d2
		move.w	8(a5),d3
		move.b	$A(a5),(a4)
		move.w	(sp)+,sr
		movem.l	(sp)+,d4-d6/a5
		move.l	(sp)+,d7
		tst.w	d1
		rts

; All six argument words are staged. Publish the token last. PRG RAM remains
; with CD throughout the request and reply; no per-probe bus request occurs.
; Caller masks interrupts, preserves inputs that it needs, and drains async
; work before using this serial mailbox.
MCD_TerrainRequest:
		move.w	(MCD_MainToken).l,d2
		cmp.w	(MCD_SubAck).l,d2
		jne	MCD_Unavailable
		not.w	d2
		move.w	d0,(MCD_MainCommand).l
		move.w	d2,(MCD_MainToken).l
		move.b	#1,(MCD_SubControl+1).l
		move.w	#MCD_WaitLimit,d3
		jsr	(MCD_WaitReply).l
		jcs	MCD_Unavailable
		rts

; Level-script layout access. d0.w = chunk row<<8 | column, d1.w = new ID.
; d0.w returns the word ID; d2-d3 are scratch, matching the mailbox service.
Layout_Read:
MCD_ReadLayout:
		move.w	sr,-(sp)
		disable_ints
		move.w	d0,(MCD_MainArgument).l
		moveq	#MCD_CommandLayoutRead,d0
		bsr.w	MCD_TerrainRequest
		move.w	(sp)+,sr
		rts

; ---------------------------------------------------------------------------
Layout_Write:
MCD_WriteLayout:
		move.w	sr,-(sp)
		disable_ints
		move.w	d0,(MCD_MainArgument).l
		move.w	d1,(MCD_MainArgument+2).l
		moveq	#MCD_CommandLayoutWrite,d0
		bsr.w	MCD_TerrainRequest
		move.w	(sp)+,sr
		rts

; Copy only a camera/flag snapshot. The CD uses resident geometry and returns
; an ordered strip stream. Main can render sprites and process loaders meanwhile.
MCD_BeginTerrainJob:
		tst.w	(MCD_TerrainPending).l
		bne.w	.return
		tst.b	(MCD_TerrainReady).l
		bne.s	.level
		; Non-level scenes still run bounded CD PLC work through the same
		; Word-RAM frame transport, without reading uninitialized terrain.
		jsr	(MCD_PreparePLCBudget).l
		tst.b	(MCD_PLCBudget).l
		beq.s	.return
		move.w	sr,-(sp)
		disable_ints
		moveq	#0,d1
		moveq	#MCD_CommandArtFrame,d0
		bsr.w	MCD_StartTerrainDraw
		move.w	(sp)+,sr
		rts
.level:
		; Preparing the frame checks object demand and budgets PLC work.
		move.w	sr,-(sp)
		disable_ints
		bsr.w	MCD_PrepareTerrainFrame
		moveq	#0,d1
		moveq	#MCD_CommandTerrainDraw,d0
		bsr.w	MCD_StartTerrainDraw
		move.w	(sp)+,sr
.return:
		rts

MCD_PrepareTerrainFrame:
		lea	(MCD_TerrainFrame).l,a0
		lea	(Camera_RAM).w,a1
		moveq	#bytesToLcnt(Camera_Positions_End-Camera_Positions),d0
.camera:
		move.l	(a1)+,(a0)+
		dbf	d0,.camera
		move.l	(Scroll_flags).w,(a0)+
		move.l	(Scroll_flags_BG2).w,(a0)+
		move.w	(Current_ZoneAndAct).w,(a0)+
		move.b	(Screen_redraw_flag).w,(a0)+
		move.b	(Current_Timezone).w,(a0)+	; reuses the aligned frame header byte
		move.w	(v_bgscrposy_vdp).w,(a0)+
		clr.w	(a0)+
		move.l	a0,-(sp)
		jsr	(GetLevelPlaneRecord).l
		movea.l	(sp)+,a0
		move.l	16(a2),(a0)+
		move.l	20(a2),(a0)+
		jsr	(MCD_PrepareObjectFrame).l
		jsr	(MCD_PreparePLCBudget).l
		clr.l	(Scroll_flags).w
		clr.l	(Scroll_flags_BG2).w
		clr.b	(Screen_redraw_flag).w
		rts

MCD_StartTerrainDraw:
		jsr	(MCD_ReleaseWordRAM).l
		jcs	MCD_Unavailable
		move.w	(MCD_SubAck).l,d2
		not.w	d2
		move.w	d0,(MCD_MainCommand).l
		move.w	d1,(MCD_MainArgument).l
		move.w	d2,(MCD_MainToken).l
		move.w	#1,(MCD_TerrainPending).l
		cmpi.w	#MCD_CommandArtFrame,d0
		bne.s	.terrain
		move.w	#3,(MCD_TerrainPending).l
.terrain:
		move.b	#1,(MCD_SubControl+1).l
		rts

; Finish before requesting a full VBlank, never wait for CD in the VDP handler.
MCD_FinishTerrainJob:
		move.w	(MCD_TerrainPending).l,d1
		cmpi.w	#1,d1
		beq.s	.working
		cmpi.w	#3,d1
		bne.s	.return
.working:
		move.w	sr,-(sp)
		disable_ints
		move.w	(MCD_MainToken).l,d2
		move.b	#1,(MCD_SubControl+1).l
		move.w	#MCD_WaitLimit,d3
		jsr	(MCD_WaitReply).l
		jcs	MCD_Unavailable
		clr.w	(MCD_TerrainPending).l
		cmpi.w	#3,d1
		beq.s	.art
		move.w	d0,(MCD_TerrainStreamBytes).l
		move.w	#2,(MCD_TerrainPending).l
.art:
		move.w	(MCD_SubResult+4).l,d0
		beq.s	.ready
		move.w	d0,(MCD_PLCPrepared).l
.ready:
		move.w	(sp)+,sr
.return:
		rts

; Output-only VDP boundary: command, data-long count, data. The buffer is stable
; and MD-owned from FinishTerrainJob until the last record has been consumed.
LoadTilesAsYouMove:
		cmpi.w	#2,(MCD_TerrainPending).l
		bne.s	.return
		lea	(MCD_TerrainStream).l,a0
		movea.l	a0,a1
		moveq	#0,d0
		move.w	(MCD_TerrainStreamBytes).l,d0
		adda.l	d0,a1
		lea	(vdp_control_port).l,a5
		lea	(vdp_data_port).l,a6
		bra.s	.check
.record:
		move.l	(a0)+,(a5)
		move.w	(a0)+,d0
		subq.w	#1,d0
		bmi.s	.check
.data:
		move.l	(a0)+,(a6)
		dbf	d0,.data
.check:
		cmpa.l	a0,a1
		bhi.s	.record
		clr.w	(MCD_TerrainPending).l
.return:
		rts

LoadTilesFromStart:
		move.w	sr,-(sp)
		disable_ints
		bsr.w	MCD_PrepareTerrainFrame
		moveq	#1,d1
		moveq	#MCD_CommandTerrainDraw,d0
		bsr.w	MCD_StartTerrainDraw
		bsr.w	MCD_FinishTerrainJob
		bsr.w	LoadTilesAsYouMove
		move.w	(sp)+,sr
		rts

; Drain jobs before another scene reuses PRG/Word RAM. Level restarts call this
; before any RAM clear, so an in-flight job cannot lose its ownership state.
MCD_StopTerrain:
		bsr.w	MCD_FinishTerrainJob
		jsr	(MCD_FinishRingJob).l
		clr.b	(MCD_TerrainReady).l
		clr.w	(MCD_TerrainPending).l
		clr.w	(MCD_ObjectReplyPending).l
		clr.w	(MCD_KosDMAWords).l
		clr.w	(MCD_PLCPrepared).l
		jsr	(MCD_AcquireWordRAM).l
		jcs	MCD_Unavailable
		jmp	(MCD_RequireProgramRAM).l
