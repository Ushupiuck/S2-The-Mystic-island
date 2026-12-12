; ===========================================================================
; Mega-CD sub-68000 terrain executor, included by mcd-main.asm.
; Resident blocks/layout/collision tables are in PRG RAM alongside the chunks.
; Complete object/sensor operations use the Gate Array mailbox. Tile streaming
; produces ordered VDP records in Word RAM; only the MD consumes those records.
; ===========================================================================

terrainshape: macro
		moveq	#0,d1
		move.b	obHeight(a0),d1
		movea.w	d1,a5			; normal radius, retained across tile scans
		move.b	obWidth(a0),d1
		movea.w	d1,a6			; tangent radius, retained across tile scans
		endm

; Every site starts with CMPI.B #value,d16(a0). The loader can replace
; that one opcode with BRA.S over the selector when both index lanes match.
MCD_TerrainPathCompare = $0C28
MCD_TerrainPathBytes = 22
MCD_TerrainPathSkip = $6000|(MCD_TerrainPathBytes-2)

terrainpath: macro pathfield,firstvalue
.entry:
		cmpi.b	#firstvalue,pathfield(a0)
		beq.s	.primary
		move.l	(MCD_TerrainPath2_Sub).w,(MCD_TerrainPath_Sub).w
		bra.s	.ready
.primary:
		move.l	(MCD_TerrainPath1_Sub).w,(MCD_TerrainPath_Sub).w
.ready:
		if *-.entry<>MCD_TerrainPathBytes
			fatal "CD terrain path branch must skip the whole selector"
		endif
		endm

; Hot collision state lives beside the code below $6000. Absolute-word
; accesses also keep the path selector short enough to patch with one word.
MCD_TerrainPath_Sub:		dc.l	MCD_TerrainIndex_Sub
MCD_TerrainPath1_Sub:		dc.l	MCD_TerrainIndex_Sub
MCD_TerrainPath2_Sub:		dc.l	MCD_TerrainIndex_Sub+1
MCD_TerrainPrimary_Sub:		dc.b	0
MCD_TerrainSecondary_Sub:	dc.b	0

; ---------------------------------------------------------------------------
; Level-load transfer. MD prepared the shared collision bank once.
; CD decoding already wrote resident blocks, layout and chunks during loading.
MCD_SubTerrainLoad:
		lea	(MCD_SubWordRAM+(MCD_TerrainIndexStage-MCD_WordRAM)).l,a0
		lea	(MCD_TerrainIndex_Sub).l,a1
		move.l	a1,(MCD_TerrainPath1_Sub).w
		move.l	a1,(MCD_TerrainPath_Sub).w
		lea	1(a1),a2
		move.l	a2,(MCD_TerrainPath2_Sub).w
		move.w	#bytesToLcnt(MCD_TerrainData_SubEnd-MCD_TerrainIndex_Sub),d1
.copy:
		move.l	(a0)+,(a1)+
		dbf	d1,.copy
		bsr.s	MCD_SubPatchTerrainPaths

; Fold the upper row lookups onto the $800-pixel foreground in wrapping acts.
; Both rendering and every collision sensor use these same resident offsets.
; Ordinary acts retain all 32 authored rows; background dimensions stay separate.
MCD_SubTerrainInitLayout:
		tst.w	(MCD_SubMainArgument).w
		bpl.s	.ready
		lea	(MCD_TerrainLayout_Sub+PlaneLayout_FG).l,a0
		lea	((Level_YWrapMask+1)/$80)*2(a0),a1
		moveq	#PlaneLayout_Rows-(Level_YWrapMask+1)/$80-1,d0
.wrap:
		move.w	(a0)+,(a1)+
		dbf	d0,.wrap
.ready:
		bsr.w	Plane_Invalidate
		bset	#0,(MCD_SubMemoryMode).w
		moveq	#0,d0
		rts

; Install the selector for this level's resident index bank. Independent
; solidity bits still reach every sensor even when the index bytes match.
; The CD load command owns the code and indices until it acknowledges MD.
MCD_SubPatchTerrainPaths:
		lea	(MCD_TerrainIndex_Sub).l,a0
		move.w	#MCD_TerrainIndexCapacity/2-1,d0
.compare:
		move.b	(a0)+,d1
		cmp.b	(a0)+,d1
		dbne	d0,.compare
		bne.s	.distinct
		move.w	#MCD_TerrainPathSkip,d1
		bra.s	.install
.distinct:
		move.w	#MCD_TerrainPathCompare,d1
.install:
		lea	MCD_TerrainPathPatchList(pc),a1
		moveq	#(MCD_TerrainPathPatchList_End-MCD_TerrainPathPatchList)/2-1,d0
.patch:
		movea.w	(a1)+,a0
		move.w	d1,(a0)
		dbf	d0,.patch
		rts

; Indexed script access avoids exposing/stopping PRG RAM for a single word.
; Argument 1 = chunk row<<8 | column; argument 2 = word chunk ID.
MCD_SubTerrainLayout:
		move.w	(MCD_SubMainArgument).w,d1	; chunk row<<8 | column
		move.w	d1,d2
		lsr.w	#7,d2
		andi.w	#$3E,d2
		lea	(MCD_TerrainLayout_Sub+PlaneLayout_FG).l,a0
		move.w	(a0,d2.w),d2
		andi.w	#$FF,d1
		add.w	d1,d1
		add.w	PlaneLayout_ColumnTable(a0,d1.w),d2
		cmpi.w	#MCD_CommandLayoutWrite,d0
		bne.s	.read
		move.w	(MCD_SubMainArgument+2).w,(a0,d2.w)
.read:
		moveq	#0,d0
		move.w	(a0,d2.w),d0
		rts

; One complete floor/wall query, including its neighbour scan, flips and angle.
MCD_SubTerrainProbe:
		lea	(MCD_SubMainArgument).w,a0
.path_select:
		terrainpath 10,0			; explicit index lane after the five words
		move.w	(a0)+,d3
		move.w	(a0)+,d2
		move.w	(a0)+,d5
		move.w	(a0)+,d6
		movea.w	(a0)+,a3
		lea	(MCD_TerrainPrimary_Sub).w,a4
		move.b	1(a0),(a4)
		pea	MCD_SubTerrainResult(pc)	; either scan returns into the reply writer
		cmpi.w	#MCD_CommandTerrainWall,d0
		beq.w	MCD_SubFindWall
		bra.w	MCD_SubFindFloor

; Common enemy/ring floor command: no generic command dispatch or X round trip.
; MCD_SubFindFloor supplies a1 before the normal result writer uses it.
MCD_SubTerrainObjectFloor:
		lea	(MCD_TerrainObject_Sub).l,a0
		move.w	(MCD_SubMainArgument).w,d3
		move.w	(MCD_SubMainArgument+2).w,obY(a0)
		move.w	(MCD_SubMainArgument+4).w,obHeight(a0)
		bsr.w	MCD_SubObjHitFloor2
		bra.w	MCD_SubTerrainResult

; Common-height floor points share one dispatch/mailbox round trip. No SST
; copy is needed; a5/a6 retain the input/output cursors across tile scans.
MCD_SubTerrainFloorBatch:
		lea	(MCD_SubMainArgument).w,a5
		lea	(MCD_SubOwnResult+4).w,a6
		moveq	#0,d0
		move.b	(MCD_SubMainCommand).w,d0
		ext.w	d0
		movea.w	d0,a0			; common signed height survives every scan
		moveq	#0,d7
		move.b	(MCD_SubMainFlags).w,d7
.point:
		move.w	(a5)+,d3
		move.w	(a5)+,d2
		add.w	a0,d2
		lea	(MCD_TerrainPrimary_Sub).w,a4
		clr.b	(a4)
		movea.w	#$10,a3
		clr.w	d6
		moveq	#$C,d5
		bsr.w	MCD_SubFindFloor
		move.w	d1,(a6)+
		dbf	d7,.point
		moveq	#0,d0
		rts

; Six words supply only the fields used by terrain, rather than copying an SST.
; Ground attachment uses its final byte for fractional vertical speed.
; Player paired sensors, distance selection and ground attachment all run here.
MCD_SubTerrainObject:
		lea	(MCD_TerrainObject_Sub).l,a0
		lea	(MCD_SubMainArgument).w,a1
		move.w	(a1)+,obX(a0)
		move.w	(a1)+,obY(a0)
		move.w	(a1)+,obHeight(a0)
		move.b	(a1)+,obAngle(a0)
		move.b	(a1)+,obStatus(a0)
		move.w	(a1)+,obTopSolidBit(a0)
		cmpi.b	#MCD_TerrainAnglePos,(MCD_SubMainCommand+1).w
		bne.s	.sensor
		move.b	(a1)+,stick_to_convex(a0)
		move.b	(MCD_SubMainFlags).w,obVelY(a0)
		move.b	(a1),obVelY+1(a0)
		; AnglePos uses its own reply layout. Call it directly and publish
		; only the fields read by the MD attachment wrapper.
		moveq	#0,d1			; an object-supported rider has no terrain distance
		bsr.w	MCD_SubAnglePos
		move.w	d1,(MCD_SubOwnResult+$C).w
		move.w	obX(a0),d0
		move.w	obY(a0),(MCD_SubOwnResult+4).w
		move.b	obAngle(a0),(MCD_SubOwnResult+6).w
		move.b	obStatus(a0),(MCD_SubOwnResult+7).w
		move.w	(MCD_TerrainPrimary_Sub).w,(MCD_SubOwnResult+$A).w
		rts
		; Relative offsets let the sensors return directly to the reply writer.
.entries:
		dc.w	MCD_SubCheckRoomOverhead-.entries
		dc.w	MCD_SubTerrainFloorPair-.entries
		dc.w	MCD_SubProbeCeiling-.entries
		dc.w	MCD_SubChkFloorEdge-.entries
		dc.w	MCD_SubChkFloorEdge_Part2-.entries
		dc.w	MCD_SubObjHitFloor-.entries
		dc.w	0			; $28 uses the dedicated object-floor executor
		dc.w	MCD_SubTerrainRightSensor-.entries
		dc.w	MCD_SubTerrainLeftSensor-.entries
		dc.w	MCD_SubObjHitWallRight-.entries
		dc.w	MCD_SubObjHitWallLeft-.entries
		dc.w	MCD_SubObjHitCeiling-.entries
.sensor:
		moveq	#0,d1
		move.b	(MCD_SubMainCommand+1).w,d1
		subi.w	#MCD_TerrainRoomOverhead,d1
		add.w	d1,d1
		move.w	.entries(pc,d1.w),d1
		move.w	obX(a0),d3
		moveq	#0,d0
		move.b	(MCD_SubMainCommand).w,d0
		jsr	.entries(pc,d1.w)

MCD_SubTerrainResult:
		move.w	d1,(MCD_SubOwnResult+4).w
		move.w	d2,(MCD_SubOwnResult+6).w
		move.w	d3,(MCD_SubOwnResult+8).w
		move.w	(MCD_TerrainPrimary_Sub).w,(MCD_SubOwnResult+$A).w
		move.w	(a1),(MCD_SubOwnResult+$C).w
		rts

; The MD hands over Word RAM only for building a changed-strip stream.
; Full initial planes use the same constructor with argument 1.
MCD_SubTerrainDraw:
		lea	(MCD_TerrainFrame_Sub).l,a0
		lea	(MCD_TerrainCamera_Sub).l,a1
		moveq	#bytesToLcnt(MCD_TerrainFrame_SubEnd-MCD_TerrainCamera_Sub),d0
.frame:
		move.l	(a0)+,(a1)+
		dbf	d0,.frame
		lea	(MCD_TerrainStream_Sub).l,a6
		tst.w	(MCD_SubMainArgument).w
		beq.s	.draw
		bsr.w	Plane_Invalidate
.draw:
		bsr.w	Plane_DrawFrame
		move.l	a6,d0
		subi.l	#MCD_TerrainStream_Sub,d0
		move.w	d0,(MCD_ObjectStreamBytes_Sub).l
		bsr.w	MCD_SubObjectsFrame
		bsr.w	MCD_SubPLCStep
		moveq	#0,d0
		move.w	(MCD_ObjectStreamBytes_Sub).l,d0
		bset	#0,(MCD_SubMemoryMode).w
		rts

		if PlaneDraw_MaxRecordBytes>MCD_TerrainStreamCapacity-$40
		fatal "Plane constructor exceeds its Word RAM stream allocation"
		endif
		include "_inc/Mega CD Plane Drawing.asm"

; Cached a5/a6 are the active normal/tangent radii. Ground attachment,
; jump clearance and growth reuse the same four paired sensor implementations.
MCD_SubAnglePos:
		btst	#status.player.on_object,obStatus(a0)
		beq.s	.terrain
		clr.w	(MCD_TerrainPrimary_Sub).w
		rts
.terrain:
		terrainshape
.path_select:
		terrainpath obTopSolidBit,$C
		move.w	#$0303,(MCD_TerrainPrimary_Sub).w
		moveq	#0,d0
		move.b	obAngle(a0),d0
		lea	MCD_SubTerrainQuadrants(pc),a1
		move.b	(a1,d0.w),d7
		move.b	obTopSolidBit(a0),d5
		bsr.w	MCD_SubDirectionalPair
		tst.b	stick_to_convex(a0)
		beq.s	.angle
		bsr.w	MCD_SubConvexPair
		tst.w	d6
		bmi.w	.detach
.angle:
		cmp.b	obAngle(a0),d3
		beq.s	.distance		; a matching normal needs no clamp or write
		tst.b	stick_to_convex(a0)
		bne.s	.set_angle
		move.b	d3,d0
		sub.b	obAngle(a0),d0
		bpl.s	.angle_delta
		neg.b	d0
.angle_delta:
		cmpi.b	#$20,d0
		blo.s	.set_angle
		; Smooth normal changes retain attachment. Only a discontinuous
		; change to level support can release the incoming uphill tangent.
		tst.b	d7
		bne.s	.clamp
		tst.b	d3
		bne.s	.clamp
		tst.w	d1
		bmi.s	.clamp
		bsr.w	MCD_SubCrestRelease
		tst.w	d2
		bmi.w	.detach
.clamp:
		move.b	d7,d3			; retain the quadrant actually probed
.set_angle:
		move.b	d3,obAngle(a0)
.distance:
		tst.w	d1
		beq.s	.return
		bpl.s	.reach
		cmpi.w	#-$E,d1
		blt.s	.return
		bra.s	.attach
.reach:
		tst.b	stick_to_convex(a0)
		bne.s	.attach
		; S2/S3&K speed-dependent attachment, shared by all four normals.
		move.b	(MCD_SubMainCommand).w,d0
		btst	#6,d7
		beq.s	.speed
		move.b	(MCD_SubMainFlags).w,d0
.speed:
		bpl.s	.positive
		neg.b	d0
.positive:
		addq.b	#4,d0
		cmpi.b	#$E,d0
		blo.s	.limit
		move.b	#$E,d0
.limit:
		cmp.b	d0,d1
		bgt.s	.detach
.attach:
		tst.b	d7
		beq.s	.floor
		cmpi.b	#$C0,d7
		beq.s	.right
		cmpi.b	#$80,d7
		beq.s	.ceiling
		sub.w	d1,obX(a0)
		rts
.right:
		add.w	d1,obX(a0)
		rts
.ceiling:
		sub.w	d1,obY(a0)
		rts
.floor:
		add.w	d1,obY(a0)
.return:
		rts
.detach:
		bset	#status.player.in_air,obStatus(a0)
		bclr	#status.player.pushing,obStatus(a0)
		bset	#MCD_ServiceDetached,(MCD_SubOwnFlags).w
		rts

; A rising tangent reaching horizontal ground keeps its momentum if even
; one update of gravity cannot turn it back toward that support. The caller
; has already established an unpenetrated floor and honours stick_to_convex.
; Confirm level support one foot span ahead: a momentary flat normal inside
; a continuing wave is not a horizontal exit. Preserve both paired results.
MCD_SubCrestRelease:
		move.w	obVelY(a0),d2
		bpl.s	.return
		addi.w	#Player_AirGravity,d2
		btst	#status.player.underwater,obStatus(a0)
		beq.s	.gravity
		subi.w	#Player_AirGravity-Player_WaterGravity,d2
.gravity:
		tst.w	d2
		bpl.s	.return
		movem.w	d0-d1/d3,-(sp)
		move.w	(MCD_TerrainPrimary_Sub).w,-(sp)
		move.w	obY(a0),d2
		add.w	a5,d2
		move.w	obX(a0),d3
		tst.b	(MCD_SubMainCommand).w
		bmi.s	.left
		add.w	a6,d3
		add.w	a6,d3
		bra.s	.probe
.left:
		sub.w	a6,d3
		sub.w	a6,d3
.probe:
		lea	(MCD_TerrainPrimary_Sub).w,a4
		move.b	#3,(a4)
		movea.w	#$10,a3
		clr.w	d6
		move.b	obTopSolidBit(a0),d5
		bsr.w	MCD_SubFindFloor
		moveq	#0,d2
		cmp.w	4(sp),d1
		bne.s	.restore
		btst	#0,(a4)
		bne.s	.release
		tst.b	(a4)
		bne.s	.restore
.release:
		moveq	#-1,d2
.restore:
		move.w	(sp)+,(MCD_TerrainPrimary_Sub).w
		movem.w	(sp)+,d0-d1/d3
.return:
		rts

; d7.b = outward normal. d5 remains the caller's top or L/R/B solidity.
MCD_SubDirectionalPair:
		tst.b	d7
		beq.w	MCD_SubFloorSensors
		bmi.s	.up_or_right
		bra.w	MCD_SubLeftPair
.up_or_right:
		btst	#6,d7
		beq.w	MCD_SubCeilingPair
		bra.w	MCD_SubRightPair

; =============== S U B R O U T I N E =======================================


MCD_SubFindTerrainBlock:
		move.w	d2,d0
		lsr.w	#6,d0
		andi.w	#$3E,d0
		lea	(MCD_TerrainLayout_Sub+PlaneLayout_FG).l,a1
		move.w	(a1,d0.w),d0
		move.w	d3,d1
		lsr.w	#3,d1
		move.w	d1,d4
		lsr.w	#3,d1
		andi.w	#$1FE,d1
		add.w	PlaneLayout_ColumnTable(a1,d1.w),d0
		move.w	(a1,d0.w),d1
		lsl.w	#2,d1
		lea	Plane_ChunkAddresses(pc),a1
		movea.l	(a1,d1.w),a1
		move.w	d2,d0
		andi.w	#$70,d0
		andi.w	#$E,d4
		or.w	d4,d0			; row and column occupy separate bits
		adda.w	d0,a1
		move.w	(a1),d4			; keep flip/solidity bits beside the block ID
		move.w	d4,d0
		andi.w	#$3FF,d0
		rts
; ===========================================================================
; Scans vertically for up to 2 16x16 blocks to find solid ground or ceiling.
; d2 = y_pos
; d3 = x_pos
; d5 = ($c,$d) or ($e,$f) - solidity type bit (L/R/B or top)
; d6 = $0000 for no flip, $0800 for vertical flip
; a3 = delta-y for next location to check if current one is empty
; a4 = pointer to angle buffer
; returns relevant block ID in (a1)
; returns distance in d1
; returns angle in (a4)

MCD_SubFindFloor:
		bsr.w	MCD_SubFindTerrainBlock
		beq.s	MCD_Subloc_12DBE
		btst	d5,d4
		bne.s	MCD_Subloc_12DCC

MCD_Subloc_12DBE:
		add.w	a3,d2
		bsr.w	MCD_SubFindFloor2
		sub.w	a3,d2
		addi.w	#$10,d1
		rts
; ---------------------------------------------------------------------------

MCD_Subloc_12DCC:
		movea.l	(MCD_TerrainPath_Sub).w,a2
		add.w	d0,d0
		move.b	(a2,d0.w),d0
		andi.w	#$FF,d0
		beq.s	MCD_Subloc_12DBE
		lea	(MCD_TerrainAngles_Sub).l,a2
		move.b	(a2,d0.w),(a4)
		lsl.w	#4,d0
		move.w	d3,d1
		btst	#$A,d4
		beq.s	+
		not.w	d1
		neg.b	(a4)
+
		btst	#$B,d4
		beq.s	+
		neg.b	(a4)
		eori.b	#$80,(a4)		; reflect Y as $80 - angle
+
		andi.w	#$F,d1
		add.w	d0,d1
		lea	(MCD_TerrainHeights_Sub).l,a2
		move.b	(a2,d1.w),d0
		ext.w	d0
		eor.w	d6,d4
		btst	#$B,d4
		beq.s	+
		neg.w	d0
+
		tst.w	d0
		beq.w	MCD_Subloc_12DBE
		bmi.s	MCD_Subloc_12E38
		cmpi.b	#$10,d0
		beq.s	MCD_Subloc_12E44
		move.w	d2,d1
		andi.w	#$F,d1
		add.w	d1,d0
		moveq	#$F,d1
		sub.w	d0,d1
		rts
; ---------------------------------------------------------------------------

MCD_Subloc_12E38:
		move.w	d2,d1
		andi.w	#$F,d1
		add.w	d1,d0
		bpl.w	MCD_Subloc_12DBE

MCD_Subloc_12E44:
		sub.w	a3,d2
		bsr.w	MCD_SubFindFloor2
		add.w	a3,d2
		subi.w	#$10,d1
		rts
; End of function MCD_SubFindFloor


; =============== S U B R O U T I N E =======================================


MCD_SubFindFloor2:
		bsr.w	MCD_SubFindTerrainBlock
		beq.s	MCD_Subloc_12E64
		btst	d5,d4
		bne.s	MCD_Subloc_12E72

MCD_Subloc_12E64:
		moveq	#$F,d1
		move.w	d2,d0
		andi.w	#$F,d0
		sub.w	d0,d1
		rts
; ---------------------------------------------------------------------------

MCD_Subloc_12E72:
		movea.l	(MCD_TerrainPath_Sub).w,a2
		add.w	d0,d0
		move.b	(a2,d0.w),d0
		andi.w	#$FF,d0
		beq.s	MCD_Subloc_12E64
		lea	(MCD_TerrainAngles_Sub).l,a2
		move.b	(a2,d0.w),(a4)
		lsl.w	#4,d0
		move.w	d3,d1
		btst	#$A,d4
		beq.s	MCD_Subloc_12E96
		not.w	d1
		neg.b	(a4)

MCD_Subloc_12E96:
		btst	#$B,d4
		beq.s	MCD_Subloc_12EA6
		neg.b	(a4)
		eori.b	#$80,(a4)		; reflect Y as $80 - angle

MCD_Subloc_12EA6:
		andi.w	#$F,d1
		add.w	d0,d1
		lea	(MCD_TerrainHeights_Sub).l,a2
		move.b	(a2,d1.w),d0
		ext.w	d0
		eor.w	d6,d4
		btst	#$B,d4
		beq.s	MCD_Subloc_12EC2
		neg.w	d0

MCD_Subloc_12EC2:
		tst.w	d0
		beq.w	MCD_Subloc_12E64
		bmi.s	MCD_Subloc_12ED8
		move.w	d2,d1
		andi.w	#$F,d1
		add.w	d1,d0
		moveq	#$F,d1
		sub.w	d0,d1
		rts
; ---------------------------------------------------------------------------

MCD_Subloc_12ED8:
		move.w	d2,d1
		andi.w	#$F,d1
		add.w	d1,d0
		bpl.w	MCD_Subloc_12E64
		not.w	d1
		rts
; End of function MCD_SubFindFloor2


; =============== S U B R O U T I N E =======================================


MCD_SubFindWall:
		bsr.w	MCD_SubFindTerrainBlock
		beq.s	MCD_Subloc_12EFA
		btst	d5,d4
		bne.s	MCD_Subloc_12F08

MCD_Subloc_12EFA:
		add.w	a3,d3
		bsr.w	MCD_SubFindWall2
		sub.w	a3,d3
		addi.w	#$10,d1
		rts
; ---------------------------------------------------------------------------

MCD_Subloc_12F08:
		movea.l	(MCD_TerrainPath_Sub).w,a2
		add.w	d0,d0
		move.b	(a2,d0.w),d0
		andi.w	#$FF,d0
		beq.s	MCD_Subloc_12EFA
		lea	(MCD_TerrainAngles_Sub).l,a2
		move.b	(a2,d0.w),(a4)
		lsl.w	#4,d0
		move.w	d2,d1
		btst	#$B,d4
		beq.s	MCD_Subloc_12F34
		not.w	d1
		neg.b	(a4)
		eori.b	#$80,(a4)		; reflect Y as $80 - angle

MCD_Subloc_12F34:
		btst	#$A,d4
		beq.s	MCD_Subloc_12F3C
		neg.b	(a4)

MCD_Subloc_12F3C:
		andi.w	#$F,d1
		add.w	d0,d1
		lea	(MCD_TerrainWidths_Sub).l,a2
		move.b	(a2,d1.w),d0
		ext.w	d0
		eor.w	d6,d4
		btst	#$A,d4
		beq.s	MCD_Subloc_12F58
		neg.w	d0

MCD_Subloc_12F58:
		tst.w	d0
		beq.w	MCD_Subloc_12EFA
		bmi.s	MCD_Subloc_12F74
		cmpi.b	#$10,d0
		beq.s	MCD_Subloc_12F80
		move.w	d3,d1
		andi.w	#$F,d1
		add.w	d1,d0
		moveq	#$F,d1
		sub.w	d0,d1
		rts
; ---------------------------------------------------------------------------

MCD_Subloc_12F74:
		move.w	d3,d1
		andi.w	#$F,d1
		add.w	d1,d0
		bpl.w	MCD_Subloc_12EFA

MCD_Subloc_12F80:
		sub.w	a3,d3
		bsr.w	MCD_SubFindWall2
		add.w	a3,d3
		subi.w	#$10,d1
		rts
; End of function MCD_SubFindWall


; =============== S U B R O U T I N E =======================================


MCD_SubFindWall2:
		bsr.w	MCD_SubFindTerrainBlock
		beq.s	MCD_Subloc_12FA0
		btst	d5,d4
		bne.s	MCD_Subloc_12FAE

MCD_Subloc_12FA0:
		moveq	#$F,d1
		move.w	d3,d0
		andi.w	#$F,d0
		sub.w	d0,d1
		rts
; ---------------------------------------------------------------------------

MCD_Subloc_12FAE:
		movea.l	(MCD_TerrainPath_Sub).w,a2
		add.w	d0,d0
		move.b	(a2,d0.w),d0
		andi.w	#$FF,d0
		beq.s	MCD_Subloc_12FA0
		lea	(MCD_TerrainAngles_Sub).l,a2
		move.b	(a2,d0.w),(a4)
		lsl.w	#4,d0
		move.w	d2,d1
		btst	#$B,d4
		beq.s	MCD_Subloc_12FDA
		not.w	d1
		neg.b	(a4)
		eori.b	#$80,(a4)		; reflect Y as $80 - angle

MCD_Subloc_12FDA:
		btst	#$A,d4
		beq.s	MCD_Subloc_12FE2
		neg.b	(a4)

MCD_Subloc_12FE2:
		andi.w	#$F,d1
		add.w	d0,d1
		lea	(MCD_TerrainWidths_Sub).l,a2
		move.b	(a2,d1.w),d0
		ext.w	d0
		eor.w	d6,d4
		btst	#$A,d4
		beq.s	MCD_Subloc_12FFE
		neg.w	d0

MCD_Subloc_12FFE:
		tst.w	d0
		beq.w	MCD_Subloc_12FA0
		bmi.s	MCD_Subloc_13014
		move.w	d3,d1
		andi.w	#$F,d1
		add.w	d1,d0
		moveq	#$F,d1
		sub.w	d0,d1
		rts
; ---------------------------------------------------------------------------

MCD_Subloc_13014:
		move.w	d3,d1
		andi.w	#$F,d1
		add.w	d1,d0
		bpl.w	MCD_Subloc_12FA0
		not.w	d1
		rts
; End of function MCD_SubFindWall2

; =============== S U B R O U T I N E =======================================

; Projected forward probe: ordinary contacts read the compact packet in place.
; Only a boundary-crossing miss prepares the scratch actor for a motion sweep.
; The twelve-byte packet carries X speed and fractional Y speed in spare fields.
MCD_SubTerrainForward:
		lea	(MCD_SubMainArgument).w,a0
		moveq	#0,d1
		move.b	MCD_TerrainPacketRadii+1(a0),d1
		movea.w	d1,a6
.path_select:
		terrainpath MCD_TerrainPacketSolidity,$C
		move.b	MCD_TerrainPacketSolidity+1(a0),d5
		move.w	MCD_TerrainPacketX(a0),d3
		move.w	MCD_TerrainPacketY(a0),d2
		moveq	#0,d0
		move.b	(MCD_SubMainCommand).w,d0
		move.b	d0,(MCD_TerrainPrimary_Sub).w
		move.b	d0,(MCD_TerrainSecondary_Sub).w
		; The request zero-extends its input angle. Place the shared table
		; within the PC-indexed range, avoiding a pointer and scratch copy.
		move.b	MCD_SubTerrainQuadrants(pc,d0.w),d7
		andi.b	#$38,d0
		bne.s	.front
		; A near-cardinal tangent samples the lower side of the current body.
		; Keep the sample inside its normal radius, including compact shapes.
		moveq	#0,d1
		move.b	MCD_TerrainPacketRadii(a0),d1
		sub.w	a6,d1
		subq.w	#1,d1
		ble.s	.front
		move.b	MCD_TerrainPacketAngle(a0),d0
		move.b	MCD_SubTerrainQuadrants(pc,d0.w),d0
		beq.s	.bias_floor
		cmpi.b	#$40,d0
		beq.s	.bias_left
		cmpi.b	#$80,d0
		beq.s	.bias_ceiling
		add.w	d1,d3
		bra.s	.front
.bias_left:
		sub.w	d1,d3
		bra.s	.front
.bias_ceiling:
		sub.w	d1,d2
		bra.s	.front
.bias_floor:
		add.w	d1,d2
.front:
		move.w	d2,-(sp)			; biased Y then X for a crossed-wall retry
		move.w	d3,-(sp)
		pea	MCD_SubForwardFinish(pc)
		; Tangential reach is the live width plus one contact pixel in every
		; orientation. No full-size or miniature reach is stored here.
		tst.b	d7
		beq.w	MCD_SubForwardFloor
		cmpi.b	#$40,d7
		beq.w	MCD_SubForwardLeft
		cmpi.b	#$80,d7
		beq.w	MCD_SubForwardCeiling
		bra.w	MCD_SubForwardRight

; Match CD/S2/S3&K's asymmetric 45-degree boundary rounding exactly.
; Indexed reads replace the repeated sign/rounding branches in hot callers.
MCD_SubTerrainQuadrants:
		dc.b	$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
		dc.b	$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
		dc.b	$00,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40
		dc.b	$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40
		dc.b	$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40
		dc.b	$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40
		dc.b	$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80
		dc.b	$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80
		dc.b	$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80
		dc.b	$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80
		dc.b	$80,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0
		dc.b	$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0
		dc.b	$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0
		dc.b	$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0
		dc.b	$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
		dc.b	$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00

; Ordinary forward contacts retain the direct packet path. Only a miss
; that crossed a tile boundary needs the scratch actor and directional sweep.
; Entry stack: biased X/Y, return address. D2.b is the probed normal.
MCD_SubForwardFinish:
		tst.w	d1
		ble.w	.direct
		move.w	MCD_TerrainForwardXSpeed(a0),d7
		btst	#6,d2
		bne.s	.axis
		move.b	(MCD_SubMainFlags).w,d7
		lsl.w	#8,d7
		move.b	MCD_TerrainForwardYFraction(a0),d7
.axis:
		move.b	d2,d6
		addi.b	#$40,d6
		bpl.s	.positive
		tst.w	d7
		bpl.w	.direct
		neg.w	d7
		bra.s	.step
.positive:
		tst.w	d7
		ble.w	.direct
.step:
		addi.w	#$FF,d7
		lsr.w	#8,d7
		move.w	(sp),d6
		btst	#6,d2
		bne.s	.phase_axis
		move.w	2(sp),d6
.phase_axis:
		cmpi.b	#$40,d2
		beq.s	.reverse
		cmpi.b	#$80,d2
		beq.s	.reverse
		add.w	a6,d6
		addq.w	#1,d6
		bra.s	.phase
.reverse:
		sub.w	a6,d6
		subq.w	#1,d6
		not.w	d6
.phase:
		andi.w	#$F,d6
		cmp.w	d7,d6
		bhs.s	.direct

		move.l	a1,-(sp)
		move.w	(MCD_TerrainPrimary_Sub).w,-(sp)
		move.w	a6,-(sp)
		lea	(MCD_TerrainObject_Sub).l,a1
		move.w	8(sp),obX(a1)
		move.w	10(sp),obY(a1)
		move.b	MCD_TerrainPacketSolidity+1(a0),obTopSolidBit(a1)
		move.b	MCD_TerrainPacketSolidity+1(a0),obLRBSolidBit(a1)
		movea.l	a1,a0
		movea.w	a6,a5
		addq.w	#1,a5			; forward vertical reach is width plus one
		btst	#6,d2
		bne.s	.sweep
		suba.w	a6,a6			; vertical retry samples this single X twice
.sweep:
		move.w	d7,d6
		bsr.w	MCD_SubSweepMotion
		tst.w	d1
		bmi.s	.hit
		movea.l	4(sp),a1
		move.w	2(sp),(MCD_TerrainPrimary_Sub).w
		bra.s	.restore
.hit:
		move.b	3(sp),(MCD_TerrainSecondary_Sub).w
.restore:
		movea.w	(sp),a6
		lea	12(sp),sp
		bra.w	MCD_SubTerrainResult
.direct:
		addq.w	#4,sp
		bra.w	MCD_SubTerrainResult

; A tight convex arc can leave both sensors in the old quadrant just before
; its 45-degree seam. Retry the neighboring quadrant only after a truly empty
; scan, accepting nearby real support with a continuous surface angle. The
; forced-attachment flag must never turn an empty scan into a 16px translation.
; D6.w returns zero on real support, -1 when neither quadrant found it.
MCD_SubConvexPair:
		; Ground pairs reach the normal radius on every axis. Airborne waist
		; probes instead use tangent radius + 1, so their phase helper differs.
		move.w	obY(a0),d6
		btst	#6,d7
		beq.s	.axis
		move.w	obX(a0),d6
.axis:
		tst.b	d7
		beq.s	.positive
		cmpi.b	#$C0,d7
		beq.s	.positive
		sub.w	a5,d6
		not.w	d6
		bra.s	.phase
.positive:
		add.w	a5,d6
.phase:
		andi.w	#$F,d6
		neg.w	d6
		addi.w	#$1F,d6
		cmp.w	d6,d1
		blt.s	.supported
		movem.l	d0-d3/d7/a1,-(sp)
		move.w	(MCD_TerrainPrimary_Sub).w,-(sp)
		move.b	obAngle(a0),d6
		sub.b	d7,d6
		bmi.s	.previous
		addi.b	#$40,d7
		bra.s	.query
.previous:
		subi.b	#$40,d7
.query:
		bsr.w	MCD_SubDirectionalPair
		cmpi.w	#-$E,d1
		blt.s	.miss
		cmpi.w	#$E,d1
		bgt.s	.miss
		move.b	d3,d6
		sub.b	obAngle(a0),d6
		bpl.s	.delta
		neg.b	d6
.delta:
		cmpi.b	#$20,d6
		bhs.s	.miss
		lea	26(sp),sp
.supported:
		moveq	#0,d6
		rts
.miss:
		move.w	(sp)+,(MCD_TerrainPrimary_Sub).w
		movem.l	(sp)+,d0-d3/d7/a1
		moveq	#-1,d6
		rts

MCD_SubCheckRoomOverhead:
		terrainshape
.path_select:
		terrainpath obTopSolidBit,$C
		move.b	obLRBSolidBit(a0),d5
		move.b	d0,(MCD_TerrainPrimary_Sub).w
		move.b	d0,(MCD_TerrainSecondary_Sub).w
		lea	MCD_SubTerrainQuadrants(pc),a1
		move.b	(a1,d0.w),d7
		bra.w	MCD_SubDirectionalPair

MCD_SubTerrainFloorPair:
		terrainshape
.path_select:
		terrainpath obTopSolidBit,$C
MCD_SubFloorPair:
		move.b	obTopSolidBit(a0),d5
MCD_SubFloorSensors:
		move.w	obY(a0),d2
		add.w	a5,d2
		move.w	obX(a0),d3
		add.w	a6,d3
		lea	(MCD_TerrainPrimary_Sub).w,a4
		movea.w	#$10,a3
		clr.w	d6
		bsr.w	MCD_SubFindFloor
		move.w	d1,-(sp)
		; Tile scans preserve both sensor coordinates, step and solidity.
		sub.w	a6,d3
		sub.w	a6,d3
		lea	(MCD_TerrainSecondary_Sub).w,a4
		bsr.w	MCD_SubFindFloor
		move.w	(sp)+,d0
		clr.b	d2
MCD_SubChoosePair:
		move.b	(MCD_TerrainSecondary_Sub).w,d3
		cmp.w	d0,d1
		ble.s	.angle
		move.b	(MCD_TerrainPrimary_Sub).w,d3
		exg	d0,d1
.angle:
		btst	#0,d3
		beq.s	.return
		move.b	d2,d3
.return:
		rts

; Airborne misses retry crossed tiles along the approached normal. Ordinary
; contacts keep their original result. Each query's empty-distance sentinel
; must be rejected explicitly; at high speed it is not a crossed surface.
MCD_SubAirFloorPair:
		bsr.w	MCD_SubFloorPair
		bra.w	MCD_SubAirSweep
MCD_SubAirCeilingPair:
		bsr.w	MCD_SubCeilingPair
		bra.w	MCD_SubAirSweep
MCD_SubAirRightSensor:
		bsr.w	MCD_SubRightSensor
		bra.w	MCD_SubAirSweep
MCD_SubAirLeftSensor:
		bsr.w	MCD_SubLeftSensor
MCD_SubAirSweep:
		tst.w	d1
		ble.w	MCD_SubSweepMotion.return
		tst.b	d2
		beq.s	.falling
		cmpi.b	#$80,d2
		beq.s	.rising
		cmpi.b	#$40,d2
		beq.s	.left
		move.w	obVelX(a0),d6
		ble.w	MCD_SubSweepMotion.return
		bra.s	.step
.left:
		move.w	obVelX(a0),d6
		bpl.w	MCD_SubSweepMotion.return
		neg.w	d6
		bra.s	.step
.falling:
		move.w	obVelY(a0),d6
		ble.w	MCD_SubSweepMotion.return
		bra.s	.step
.rising:
		move.w	obVelY(a0),d6
		bpl.w	MCD_SubSweepMotion.return
		neg.w	d6
		; Air movement precedes gravity. Bound the upward step by restoring
		; that update, including fractional carry and underwater gravity.
		addi.w	#Player_AirGravity,d6
		btst	#status.player.underwater,obStatus(a0)
		beq.s	.step
		subi.w	#Player_AirGravity-Player_WaterGravity,d6
.step:
		addi.w	#$FF,d6
		lsr.w	#8,d6
; D6.w is an already rounded motion step. Grounded forward retries enter here
; with their own scalar geometry, avoiding the airborne gravity allowance.
MCD_SubSweepMotion:
		move.l	d7,-(sp)
		move.w	d6,d7
		bsr.w	MCD_SubAirRayPhase
		cmp.w	d7,d6
		bhs.w	.restore_d7		; the sensor stayed within its tile
		; Saved frame: normal, Y, X, D0-D3, D7.
		movem.w	d0-d3,-(sp)
		move.w	obX(a0),-(sp)
		move.w	obY(a0),-(sp)
		move.w	d2,d6
		andi.w	#$FF,d6
		move.w	d6,-(sp)
		move.w	d7,d6
		neg.w	d6
		bsr.w	MCD_SubAirMoveNormal
.query:
		move.b	obLRBSolidBit(a0),d5
		tst.w	(sp)
		beq.s	.floor
		cmpi.w	#$80,(sp)
		beq.s	.ceiling
		cmpi.w	#$40,(sp)
		beq.s	.left_query
		bsr.w	MCD_SubRightSensor
		bra.s	.sampled
.left_query:
		bsr.w	MCD_SubLeftSensor
		bra.s	.sampled
.ceiling:
		bsr.w	MCD_SubCeilingPair
		bra.s	.sampled
.floor:
		bsr.w	MCD_SubFloorPair
.sampled:
		tst.w	d1
		bmi.s	.miss			; the earlier sensor was already inside it
		bsr.w	MCD_SubAirRayPhase
		neg.w	d6
		addi.w	#$1F,d6			; empty distance for this two-tile scan
		cmp.w	d6,d1
		bhs.s	.advance
		cmp.w	d7,d1
		bhs.s	.miss			; the real surface lies beyond this step
		tst.w	(sp)
		beq.s	.paired
		cmpi.w	#$80,(sp)
		bne.s	.contact
.paired:
		cmp.w	d6,d0
		bhs.s	.far_empty
		sub.w	d7,d0
		bra.s	.contact
.far_empty:
		move.w	6(sp),d0		; a missing second sensor must stay outside
.contact:
		sub.w	d7,d1
		move.w	(sp),d2
		move.w	2(sp),obY(a0)
		move.w	4(sp),obX(a0)
		lea	14(sp),sp		; discard saved probe results after a real crossing
		move.l	(sp)+,d7
		rts
.advance:
		cmpi.w	#$10,d7
		bls.s	.miss
		subi.w	#$10,d7
		move.w	(sp),d2
		moveq	#$10,d6
		bsr.w	MCD_SubAirMoveNormal
		bra.w	.query			; inspect every crossed tile, nearest first
.miss:
		move.w	2(sp),obY(a0)
		move.w	4(sp),obX(a0)
		addq.w	#6,sp
		movem.w	(sp)+,d0-d3
.restore_d7:
		move.l	(sp)+,d7
.return:
		rts

; Sensor phase in the scan's direction. Only D6 is scratch.
MCD_SubAirRayPhase:
		tst.b	d2
		beq.s	.floor
		cmpi.b	#$80,d2
		beq.s	.ceiling
		move.w	obX(a0),d6
		cmpi.b	#$40,d2
		beq.s	.left
		add.w	a6,d6
		addq.w	#1,d6
		bra.s	.phase
.left:
		sub.w	a6,d6
		subq.w	#1,d6
		not.w	d6
		bra.s	.phase
.ceiling:
		move.w	obY(a0),d6
		sub.w	a5,d6
		not.w	d6
		bra.s	.phase
.floor:
		move.w	obY(a0),d6
		add.w	a5,d6
.phase:
		andi.w	#$F,d6
		rts

; Move by signed D6 along D2.b's scan normal. A5/A6 retain the radii.
MCD_SubAirMoveNormal:
		tst.b	d2
		beq.s	.floor
		cmpi.b	#$80,d2
		beq.s	.ceiling
		cmpi.b	#$40,d2
		beq.s	.left
		add.w	d6,obX(a0)
		rts
.left:
		sub.w	d6,obX(a0)
		rts
.ceiling:
		sub.w	d6,obY(a0)
		rts
.floor:
		add.w	d6,obY(a0)
		rts

MCD_SubForwardFloor:
		add.w	a6,d2
		addq.w	#1,d2
		lea	(MCD_TerrainPrimary_Sub).w,a4
		movea.w	#$10,a3
		clr.w	d6
		bsr.w	MCD_SubFindFloor
		clr.b	d2
		bra.w	MCD_SubSingleAngle

; Sonic_HitFloor:
MCD_SubChkFloorEdge:
		move.w	obX(a0),d3
MCD_SubChkFloorEdge_Part2:			; S3&K edge balancing also probes an offset X in d3
		move.w	obY(a0),d2
		moveq	#0,d0
		move.b	obHeight(a0),d0
		ext.w	d0
		add.w	d0,d2
.path_select:
		terrainpath obTopSolidBit,$C
		lea	(MCD_TerrainPrimary_Sub).w,a4
		clr.b	(a4)
		movea.w	#$10,a3
		clr.w	d6
		move.b	obTopSolidBit(a0),d5
		bsr.w	MCD_SubFindFloor
		move.b	(MCD_TerrainPrimary_Sub).w,d3
		btst	#0,d3
		beq.s	.return
		clr.b	d3
.return:	rts
; End of function MCD_SubChkFloorEdge


; =============== S U B R O U T I N E =======================================

;  ObjGetFloorDist, ObjFloorDist:
MCD_SubObjHitFloor:
		move.w	obX(a0),d3


MCD_SubObjHitFloor2:
		move.w	obY(a0),d2
		moveq	#0,d0
		move.b	obHeight(a0),d0
		ext.w	d0
		add.w	d0,d2
		lea	(MCD_TerrainPrimary_Sub).w,a4
		clr.b	(a4)
		movea.w	#$10,a3
		clr.w	d6
		moveq	#$C,d5
		bsr.w	MCD_SubFindFloor
		move.b	(MCD_TerrainPrimary_Sub).w,d3
		btst	#0,d3
		beq.s	.return
		clr.b	d3
.return:	rts
; End of function MCD_SubObjHitFloor

; ---------------------------------------------------------------------------

MCD_SubRightPair:
		move.w	obY(a0),d2
		sub.w	a6,d2
		move.w	obX(a0),d3
		add.w	a5,d3
		lea	(MCD_TerrainPrimary_Sub).w,a4
		movea.w	#$10,a3
		clr.w	d6
		bsr.w	MCD_SubFindWall
		move.w	d1,-(sp)
		add.w	a6,d2
		add.w	a6,d2
		lea	(MCD_TerrainSecondary_Sub).w,a4
		bsr.w	MCD_SubFindWall
		move.w	(sp)+,d0
		move.b	#$C0,d2
		bra.w	MCD_SubChoosePair


MCD_SubTerrainRightSensor:
.path_select:
		terrainpath obTopSolidBit,$C
		moveq	#0,d1
		move.b	obWidth(a0),d1
		movea.w	d1,a6
		move.b	obLRBSolidBit(a0),d5
MCD_SubRightSensor:
		move.w	obY(a0),d2
		move.w	obX(a0),d3
MCD_SubForwardRight:
		add.w	a6,d3
		addq.w	#1,d3
		lea	(MCD_TerrainPrimary_Sub).w,a4
		movea.w	#$10,a3
		clr.w	d6
		bsr.w	MCD_SubFindWall
		move.b	#$C0,d2
MCD_SubSingleAngle:
		move.b	(MCD_TerrainPrimary_Sub).w,d3
		btst	#0,d3
		beq.s	.return
		move.b	d2,d3
.return:
		rts


MCD_SubObjHitWallRight:
		move.w	obX(a0),d3
		move.w	obY(a0),d2
		lea	(MCD_TerrainPrimary_Sub).w,a4
		clr.b	(a4)
		movea.w	#$10,a3
		clr.w	d6
		moveq	#$D,d5
		bsr.w	MCD_SubFindWall
		move.b	(MCD_TerrainPrimary_Sub).w,d3
		btst	#0,d3
		beq.s	.return
		move.b	#$C0,d3
.return:	rts
; End of function MCD_SubObjHitWallRight


; =============== S U B R O U T I N E =======================================


; Proposed X/Y and radii, both solidity bits, outward direction in the
; command high byte. Test the pair and center with one retained shape/path.
MCD_SubTerrainHeadroom:
		lea	(MCD_TerrainObject_Sub).l,a0
		lea	(MCD_SubMainArgument).w,a1
		move.w	(a1)+,obX(a0)
		move.w	(a1)+,obY(a0)
		move.w	(a1)+,obHeight(a0)
		move.w	(a1),obTopSolidBit(a0)
		terrainshape
.path_select:
		terrainpath obTopSolidBit,$C
		move.b	obLRBSolidBit(a0),d5
		move.b	(MCD_SubMainCommand).w,d7
		moveq	#0,d6
		move.b	(MCD_SubMainArgument+8).w,d6
		bne.w	MCD_SubHeadroomSweep
MCD_SubHeadroomFinal:
		bsr.s	MCD_SubHeadroomProbe
		move.w	d1,d0
		rts

; Preserve the nearer positive pair distance as well as actual penetration.
; Growth needs the first surface crossed between the old and proposed head.
MCD_SubHeadroomProbe:
		tst.b	(MCD_SubMainArgument+9).w
		beq.s	.standard
		bsr.w	MCD_SubRiderSidePair
		bra.s	.sampled
.standard:
		bsr.w	MCD_SubDirectionalPair
.sampled:
		tst.w	d1
		bmi.s	.return
		move.w	d1,-(sp)
		bsr.w	MCD_SubNormalCenter
		move.w	(sp)+,d0
		cmp.w	d0,d1
		ble.s	.return
		move.w	d0,d1
.return:
		rts

; Scan from the old edge toward the new one, every crossed tile. A thin wall
; can be behind the final edge; a thick wall's local negative distance can
; also underestimate a long carry. Retain the first surface in either case.
; Use the proposed tangent radius and restore the actor copy on CD. Query
; the final edge only when the sweep did not already find a real surface.
MCD_SubHeadroomSweep:
		move.w	obX(a0),-(sp)
		move.w	obY(a0),-(sp)
		move.w	d6,-(sp)
		move.b	d7,d2
		neg.w	d6
		bsr.w	MCD_SubAirMoveNormal
.query:
		bsr.s	MCD_SubHeadroomProbe
		tst.w	d1
		bmi.s	.project
		move.w	d2,d6
		cmpi.b	#$80,d7
		beq.s	.phase
		tst.b	d7
		beq.s	.phase
		move.w	d3,d6
.phase:
		andi.w	#$F,d6
		neg.w	d6
		addi.w	#$1F,d6			; exclude the empty two-tile distance
		cmp.w	d6,d1
		blo.s	.project
		; Inside the same tile the final edge checks the same two empty
		; cells. Its miss distance is the old distance minus the travel.
		subi.w	#$10,d6
		cmp.w	(sp),d6
		blo.s	.advance
.project:
		; An edge already inside solid returns deeper than the whole step,
		; so carry resolution cannot eject an existing ceiling overlap sideways.
		sub.w	(sp),d1
		addq.w	#2,sp
		move.w	(sp)+,obY(a0)
		move.w	(sp)+,obX(a0)
		move.w	d1,d0
		rts
.advance:
		cmpi.w	#$10,(sp)
		bls.s	.clear
		subi.w	#$10,(sp)
		move.b	d7,d2
		moveq	#$10,d6
		bsr.w	MCD_SubAirMoveNormal
		bra.s	.query
.clear:
		addq.w	#2,sp
		move.w	(sp)+,obY(a0)
		move.w	(sp)+,obX(a0)
		bra.w	MCD_SubHeadroomFinal

; Rider lateral clearance uses the head and the last pixel inside the body.
; The row at Y+height is the foot-contact boundary, not a lateral wall.
; Keep the upper sample unchanged; a symmetric radius reduction would also
; drop the head sample and could reintroduce the rising-girder corner bug.
; d7 is $40 (left) or $C0 (right), a5 normal radius, a6 tangent radius.
MCD_SubRiderSidePair:
		move.w	obY(a0),d2
		sub.w	a6,d2
		move.w	obX(a0),d3
		lea	(MCD_TerrainPrimary_Sub).w,a4
		cmpi.b	#$40,d7
		beq.s	.left
		add.w	a5,d3
		movea.w	#$10,a3
		clr.w	d6
		bra.s	.sample
.left:
		sub.w	a5,d3
		eori.w	#$F,d3
		movea.w	#-$10,a3
		move.w	#$400,d6
.sample:
		bsr.w	MCD_SubFindWall
		move.w	d1,-(sp)
		add.w	a6,d2
		add.w	a6,d2
		subq.w	#1,d2			; exclude exactly the foot-contact row
		lea	(MCD_TerrainSecondary_Sub).w,a4
		bsr.w	MCD_SubFindWall
		move.w	(sp)+,d0
		move.b	d7,d2
		bra.w	MCD_SubChoosePair

; Ordinary ceiling/era probes use the same pair. Nonzero d0 also checks the
; center; angle buffers are private to CD unless the normal result publishes.
MCD_SubProbeCeiling:
		terrainshape
.path_select:
		terrainpath obTopSolidBit,$C
		move.b	obLRBSolidBit(a0),d5
		tst.b	d0
		beq.w	MCD_SubCeilingPair
		bsr.w	MCD_SubCeilingPair
		tst.w	d1
		bmi.s	.return
		move.b	#$80,d7
		bra.s	MCD_SubNormalCenter
.return:
		rts

MCD_SubNormalCenter:
		move.w	obY(a0),d2
		move.w	obX(a0),d3
		lea	(MCD_TerrainPrimary_Sub).w,a4
		cmpi.b	#$80,d7
		beq.s	.ceiling
		tst.b	d7
		beq.s	.floor
		cmpi.b	#$40,d7
		beq.s	.left
		add.w	a5,d3
		movea.w	#$10,a3
		clr.w	d6
		bra.w	MCD_SubFindWall
.left:
		sub.w	a5,d3
		eori.w	#$F,d3
		movea.w	#-$10,a3
		move.w	#$400,d6
		bra.w	MCD_SubFindWall
.ceiling:
		sub.w	a5,d2
		eori.w	#$F,d2
		movea.w	#-$10,a3
		move.w	#$800,d6
		bra.w	MCD_SubFindFloor
.floor:
		add.w	a5,d2
		movea.w	#$10,a3
		clr.w	d6
		bra.w	MCD_SubFindFloor

MCD_SubCeilingPair:
		move.w	obY(a0),d2
		sub.w	a5,d2
		eori.w	#$F,d2
		move.w	obX(a0),d3
		add.w	a6,d3
		lea	(MCD_TerrainPrimary_Sub).w,a4
		movea.w	#-$10,a3
		move.w	#$800,d6
		bsr.w	MCD_SubFindFloor
		move.w	d1,-(sp)
		sub.w	a6,d3
		sub.w	a6,d3
		lea	(MCD_TerrainSecondary_Sub).w,a4
		bsr.w	MCD_SubFindFloor
		move.w	(sp)+,d0
		move.b	#$80,d2
		bra.w	MCD_SubChoosePair

MCD_SubForwardCeiling:
		sub.w	a6,d2
		subq.w	#1,d2
		eori.w	#$F,d2
		lea	(MCD_TerrainPrimary_Sub).w,a4
		movea.w	#-$10,a3
		move.w	#$800,d6
		bsr.w	MCD_SubFindFloor
		move.b	#$80,d2
		bra.w	MCD_SubSingleAngle


MCD_SubObjHitCeiling:
		move.w	obY(a0),d2
		move.w	obX(a0),d3
		moveq	#0,d0
		move.b	obHeight(a0),d0
		ext.w	d0
		sub.w	d0,d2
		eori.w	#$F,d2
		lea	(MCD_TerrainPrimary_Sub).w,a4
		movea.w	#-$10,a3
		move.w	#$800,d6
		moveq	#$D,d5
		bsr.w	MCD_SubFindFloor
		move.b	(MCD_TerrainPrimary_Sub).w,d3
		btst	#0,d3
		beq.s	.return
		move.b	#$80,d3
.return:	rts
; ---------------------------------------------------------------------------

MCD_SubLeftPair:
		move.w	obY(a0),d2
		sub.w	a6,d2
		move.w	obX(a0),d3
		sub.w	a5,d3
		eori.w	#$F,d3
		lea	(MCD_TerrainPrimary_Sub).w,a4
		movea.w	#-$10,a3
		move.w	#$400,d6
		bsr.w	MCD_SubFindWall
		move.w	d1,-(sp)
		add.w	a6,d2
		add.w	a6,d2
		lea	(MCD_TerrainSecondary_Sub).w,a4
		bsr.w	MCD_SubFindWall
		move.w	(sp)+,d0
		move.b	#$40,d2
		bra.w	MCD_SubChoosePair


MCD_SubTerrainLeftSensor:
.path_select:
		terrainpath obTopSolidBit,$C
		moveq	#0,d1
		move.b	obWidth(a0),d1
		movea.w	d1,a6
		move.b	obLRBSolidBit(a0),d5
MCD_SubLeftSensor:
		move.w	obY(a0),d2
		move.w	obX(a0),d3
MCD_SubForwardLeft:
		sub.w	a6,d3
		subq.w	#1,d3
		eori.w	#$F,d3
		lea	(MCD_TerrainPrimary_Sub).w,a4
		movea.w	#-$10,a3
		move.w	#$400,d6
		bsr.w	MCD_SubFindWall
		move.b	#$40,d2
		bra.w	MCD_SubSingleAngle

; Subroutine to detect when an object hits a wall to its left.

MCD_SubObjHitWallLeft:
		move.w	obX(a0),d3
		move.w	obY(a0),d2
		eori.w	#$F,d3
		lea	(MCD_TerrainPrimary_Sub).w,a4
		clr.b	(a4)
		movea.w	#-$10,a3
		move.w	#$400,d6
		moveq	#$D,d5
		bsr.w	MCD_SubFindWall
		move.b	(MCD_TerrainPrimary_Sub).w,d3
		btst	#0,d3
		beq.s	.return
		move.b	#$40,d3
.return:	rts
; ---------------------------------------------------------------------------

; ---------------------------------------------------------------------------
; Whole airborne contact pass: both walls, ceiling and paired floor sensors.
; The request is twelve bytes plus the solidity nibbles in the command byte.
; MD's communication flag supplies the wind-tunnel condition. No Word-RAM or
; PRG-RAM handoff is needed. Only actual inertia changes are applied by MD.
MCD_SubTerrainAir:
		lea	(MCD_TerrainObject_Sub).l,a0
		lea	(MCD_SubMainArgument).w,a1
		move.w	(a1)+,obX(a0)
		move.w	(a1)+,obY(a0)
		move.l	(a1)+,obVelX(a0)
		move.w	(a1)+,obHeight(a0)
		move.b	(a1)+,obAngle(a0)
		move.b	(a1)+,obStatus(a0)
		move.b	(MCD_SubMainCommand).w,d0
		move.b	d0,d1
		lsr.b	#4,d0
		andi.b	#$F,d1
		move.b	d0,obTopSolidBit(a0)
		move.b	d1,obLRBSolidBit(a0)
		terrainshape
		bsr.w	MCD_Air_Sonic_DoLevelCollision
		move.w	obY(a0),(MCD_SubOwnResult+2).w
		move.l	obVelX(a0),(MCD_SubOwnResult+4).w
		move.w	obInertia(a0),(MCD_SubOwnResult+8).w
		move.w	obHeight(a0),(MCD_SubOwnResult+$A).w
		move.b	obAngle(a0),(MCD_SubOwnResult+$C).w
		move.b	obStatus(a0),(MCD_SubOwnResult+$D).w
		move.w	obX(a0),d0
		rts

; Player landing bookkeeping changes animation, radii and ancillary state,
; but no later terrain probe uses them in this pass. Apply that callback on MD
; after the coherent contact result, preserving each character's own behavior.
MCD_SubAirLand:
		bset	#MCD_ServiceLanded,(MCD_SubOwnFlags).w
		rts

; As in S2's corrected lateral landing, either foot may reach a slope.
; The vertical speed and eight-pixel margin reject floors behind both feet.
terrainlandingdepth: macro miss
		move.b	obVelY(a0),d2
		addq.b	#8,d2
		neg.b	d2
		cmp.b	d2,d1
		bge.s	.in_reach
		cmp.b	d2,d0
		blt.s	miss
.in_reach:
		endm

MCD_Air_Sonic_DoLevelCollision:
.path_select:
		terrainpath obTopSolidBit,$C
		move.b	obLRBSolidBit(a0),d5
		move.w	obVelX(a0),d0				; get X speed
		move.w	obVelY(a0),d1				; get Y speed
		bpl.s	MCD_Air_SonAirCol_PosY				; if it's positive, branch
		cmp.w	d0,d1					; are we moving towards the left?
		bgt.w	MCD_Air_Sonic_FloorLeft				; if so, branch
		neg.w	d0					; negate for right cheeck
		cmp.w	d0,d1					; are we moving towards the right?
		bge.w	MCD_Air_Sonic_FloorRight			; if so, branch
		bra.w	MCD_Air_Sonic_FloorUp				; we are moving upwards
; ===========================================================================

MCD_Air_SonAirCol_PosY:
		cmp.w	d0,d1					; are we moving towards the right?
		blt.w	MCD_Air_Sonic_FloorRight			; if so, branch
		neg.w	d0					; negate for left check
		cmp.w	d0,d1					; are we moving towards the left?
		ble.w	MCD_Air_Sonic_FloorLeft				; if so, branch
		bsr.w	MCD_SubAirLeftSensor
		tst.w	d1
		bpl.s	+
		; A shallow floor sampled at the waist belongs to the landing pair.
		; Clipping it as a side wall first would erase horizontal momentum.
		move.b	d3,d0
		addi.b	#$20,d0
		cmpi.b	#$40,d0
		blo.s	+
		sub.w	d1,obX(a0)
		clr.w	obVelX(a0)
		bset	#MCD_ServiceWall,(MCD_SubOwnFlags).w
+
		bsr.w	MCD_SubAirRightSensor
		tst.w	d1
		bpl.s	+
		; A shallow floor sampled at the waist belongs to the landing pair.
		; Clipping it as a side wall first would erase horizontal momentum.
		move.b	d3,d0
		addi.b	#$20,d0
		cmpi.b	#$40,d0
		blo.s	+
		add.w	d1,obX(a0)
		clr.w	obVelX(a0)
		bset	#MCD_ServiceWall,(MCD_SubOwnFlags).w
+
		bsr.w	MCD_SubAirFloorPair
		tst.w	d1
		bpl.s	.return
		terrainlandingdepth .return
		add.w	d1,obY(a0)
		move.b	d3,obAngle(a0)
		bsr.w	MCD_SubAirLand
		move.b	d3,d0
		addi.b	#$20,d0
		andi.b	#$40,d0
		bne.s	MCD_Air_loc_105C0
		move.b	d3,d0
		addi.b	#$10,d0
		andi.b	#$20,d0
		beq.s	MCD_Air_loc_105B2
		asr	obVelY(a0)
		bset	#MCD_ServiceInertia,(MCD_SubOwnFlags).w
		move.w	obVelY(a0),obInertia(a0)
		tst.b	d3
		bpl.s	.return
		neg.w	obInertia(a0)

.return:
		rts
; ---------------------------------------------------------------------------

MCD_Air_loc_105B2:
		clr.w	obVelY(a0)
		bset	#MCD_ServiceInertia,(MCD_SubOwnFlags).w
		move.w	obVelX(a0),obInertia(a0)
		rts
; ---------------------------------------------------------------------------

MCD_Air_loc_105C0:
		clr.w	obVelX(a0)
		cmpi.w	#$FC0,obVelY(a0)
		ble.s	MCD_Air_loc_105D4
		move.w	#$FC0,obVelY(a0)

MCD_Air_loc_105D4:
		bset	#MCD_ServiceInertia,(MCD_SubOwnFlags).w
		move.w	obVelY(a0),obInertia(a0)
		tst.b	d3
		bpl.s	.return
		neg.w	obInertia(a0)

.return:
		rts
; ---------------------------------------------------------------------------

MCD_Air_Sonic_FloorLeft:
		bsr.w	MCD_SubAirLeftSensor
		bra.s	MCD_Air_HorizontalWall
MCD_Air_Sonic_FloorRight:
		bsr.w	MCD_SubAirRightSensor
MCD_Air_HorizontalWall:
		tst.w	d1
		bpl.s	.ceiling
		tst.w	obVelY(a0)
		bmi.s	.rising_wall
		move.b	d3,d0
		addi.b	#$20,d0
		cmpi.b	#$40,d0
		blo.s	.ceiling		; the landing pair follows a shallow curve
		bra.s	.wall
.rising_wall:
		; A fast head crossing can put the waist inside a thin roof first.
		; That normal belongs to the ceiling pair, not a side-wall shove.
		moveq	#0,d0
		move.b	d3,d0
		lea	MCD_SubTerrainQuadrants(pc),a1
		cmpi.b	#$80,(a1,d0.w)
		beq.s	.ceiling
.wall:
		tst.b	d2			; right sensor returns $C0, left $40
		bmi.s	.clip
		neg.w	d1
.clip:
		add.w	d1,obX(a0)
		clr.w	obVelX(a0)
		bset	#MCD_ServiceWall,(MCD_SubOwnFlags).w
		bset	#MCD_ServiceInertia,(MCD_SubOwnFlags).w
		move.w	obVelY(a0),obInertia(a0)
.ceiling:
		move.b	d2,d7			; keep the leading side even if the wall stopped X speed
		bsr.w	MCD_SubAirCeilingPair
		tst.w	d1
		bpl.s	MCD_Air_HorizontalFloor
		; One head sensor can be inside a wall the player is leaving.
		; Resolve the shorter overlap. Both head sensors inside a roof
		; already establish ceiling contact without a third tile scan.
		tst.w	d0
		bmi.s	.roof
		exg	d1,d7			; save roof depth across the trailing waist probe
		tst.b	d1
		bmi.s	.trailing_left
		bsr.w	MCD_SubAirRightSensor
		bra.s	.trailing
.trailing_left:
		bsr.w	MCD_SubAirLeftSensor
.trailing:
		tst.w	d1
		bpl.s	.head
		cmp.w	d7,d1
		ble.s	.head
		tst.b	d2
		bmi.s	.clear_side
		neg.w	d1
.clear_side:
		add.w	d1,obX(a0)		; velocity already carries us out
		bra.s	MCD_Air_HorizontalFloor
.head:
		move.w	d7,d1
.roof:
		sub.w	d1,obY(a0)
		tst.w	obVelY(a0)
		bpl.s	.return
		clr.w	obVelY(a0)
.return:
		rts

MCD_Air_HorizontalFloor:
		tst.w	obVelY(a0)
		bmi.s	.rising
		bsr.w	MCD_SubAirFloorPair
		tst.w	d1
		bpl.s	.return
		terrainlandingdepth .return
.land:
		add.w	d1,obY(a0)
		move.b	d3,obAngle(a0)
		bsr.w	MCD_SubAirLand
		clr.w	obVelY(a0)
		bset	#MCD_ServiceInertia,(MCD_SubOwnFlags).w
		move.w	obVelX(a0),obInertia(a0)
.return:
		rts
.rising:
		tst.b	(MCD_SubMainFlags).w	; wind tunnels can pull a rising actor onto the floor
		beq.s	.return
		bsr.w	MCD_SubFloorPair
		tst.w	d1
		bmi.s	.land
		rts
; ---------------------------------------------------------------------------

MCD_Air_Sonic_FloorUp:
		bsr.w	MCD_SubAirLeftSensor
		tst.w	d1
		bpl.s	MCD_Air_loc_10658
		moveq	#0,d0
		move.b	d3,d0
		lea	MCD_SubTerrainQuadrants(pc),a1
		cmpi.b	#$80,(a1,d0.w)
		beq.s	MCD_Air_loc_10658
		sub.w	d1,obX(a0)
		clr.w	obVelX(a0)
		bset	#MCD_ServiceWall,(MCD_SubOwnFlags).w

MCD_Air_loc_10658:
		bsr.w	MCD_SubAirRightSensor
		tst.w	d1
		bpl.s	MCD_Air_loc_1066A
		moveq	#0,d0
		move.b	d3,d0
		lea	MCD_SubTerrainQuadrants(pc),a1
		cmpi.b	#$80,(a1,d0.w)
		beq.s	MCD_Air_loc_1066A
		add.w	d1,obX(a0)
		clr.w	obVelX(a0)
		bset	#MCD_ServiceWall,(MCD_SubOwnFlags).w

MCD_Air_loc_1066A:
		bsr.w	MCD_SubAirCeilingPair
		tst.w	d1
		bpl.s	.return
		sub.w	d1,obY(a0)
		move.b	d3,d0
		addi.b	#$20,d0
		andi.b	#$40,d0
		bne.s	MCD_Air_loc_1068A
		clr.w	obVelY(a0)
.return:	rts
; ---------------------------------------------------------------------------

MCD_Air_loc_1068A:
		move.b	d3,obAngle(a0)
		bsr.w	MCD_SubAirLand
		bset	#MCD_ServiceInertia,(MCD_SubOwnFlags).w
		move.w	obVelY(a0),obInertia(a0)
		tst.b	d3
		bpl.s	.return
		neg.w	obInertia(a0)

.return:
		rts
; ---------------------------------------------------------------------------

; Each entry names the first opcode of one shape-index selector.
MCD_TerrainPathPatchList:
		dc.w	MCD_SubTerrainProbe.path_select
		dc.w	MCD_SubAnglePos.path_select,MCD_SubTerrainForward.path_select
		dc.w	MCD_SubCheckRoomOverhead.path_select,MCD_SubTerrainFloorPair.path_select
		dc.w	MCD_SubChkFloorEdge_Part2.path_select,MCD_SubTerrainRightSensor.path_select
		dc.w	MCD_SubTerrainHeadroom.path_select,MCD_SubProbeCeiling.path_select
		dc.w	MCD_SubTerrainLeftSensor.path_select,MCD_Air_Sonic_DoLevelCollision.path_select
MCD_TerrainPathPatchList_End:
