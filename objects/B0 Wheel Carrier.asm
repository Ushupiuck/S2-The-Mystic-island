; Wheeled carrier derived from Sonic CD's ObjMovingSpring (scddisasm main).
; The mount table names any ordinary object routine and its subtype/flip.
; The carrier owns position and lifetime. Spring constructors may make one
; validated transition to their direct orientation handler.
; A zero child and zero type mean allocation can retry. On consumption only
; the child is cleared, keeping the full expected code as the spent marker.
wheel_child =		objoff_2E	; word: signed link into the dynamic SST pool
wheel_type =		objoff_30	; long: expected child routine
wheel_old_x =		objoff_34	; word: pre-step X for rollback and riders
wheel_old_y =		objoff_36	; word: pre-step Y for rollback and riders
wheel_offset =		objoff_38	; signed word: mount Y relative to axle
wheel_payload_x =	objoff_3A	; signed bytes: left/right bounds, right exclusive
wheel_payload_y =	obAngle		; signed bytes: top/bottom bounds, bottom exclusive
wheel_home =		objoff_3C	; word: landing X for bounded patrols
wheel_limit =		objoff_3E	; byte: patrol half-range, zero follows terrain
wheel_turn =		objoff_3F	; byte: reached a patrol endpoint this update

; =============== S U B R O U T I N E =======================================

; Low nibble selects WheelPayloads. Bit 8 explicitly enables bounded
; patrols (bit 7 shortens the range). Mount before the first terrain check.
WheelCarrier:
		tst.b	obRoutine(a0)
		bne.s	.ready
		move.b	#2,obRoutine(a0)
		move.l	#Map_MovSpring,obMap(a0)
		move.w	#(Map_MovSpring_height<<8)|Map_MovSpring_width,height_pixels(a0)
		move.l	#($200<<16)|ArtTile_Wheel,obPriority(a0)
		move.b	#4,obRender(a0)
		move.w	#$0708,obHeight(a0)
		move.w	#$180,obVelX(a0)
		btst	#0,obStatus(a0)
		beq.s	.patrol_setup
		neg.w	obVelX(a0)
.patrol_setup:
		move.w	obSubtype(a0),d0
		btst	#8,d0
		bne.s	.bounded
		cmpi.b	#id_MMZ,(Current_Zone).w	; default for the editor's byte presets
		bne.w	.mount
.bounded:
		move.b	#80,wheel_limit(a0)
		btst	#7,d0
		beq.w	.mount
		move.b	#64,wheel_limit(a0)
		bra.w	.mount
.ready:
		move.w	obX(a0),wheel_old_x(a0)
		move.w	obY(a0),wheel_old_y(a0)
		cmpi.b	#2,obRoutine(a0)
		bne.s	.roll
		jsr	(ObjectMoveAndFall).l
		bsr.w	.wall
		bmi.s	.reverse
		bsr.w	ObjHitFloor
		bpl.s	.mount
		add.w	d1,obY(a0)
		clr.w	obVelY(a0)
		move.b	#4,obRoutine(a0)
		move.w	obX(a0),wheel_home(a0)
		bra.s	.mount
.roll:
		; Landing clears Y velocity; rolling only integrates horizontal speed.
		move.w	obVelX(a0),d0
		ext.l	d0
		lsl.l	#8,d0
		add.l	d0,obX(a0)
		tst.b	wheel_limit(a0)
		beq.s	.probe_roll
		bsr.w	.limit_step
.probe_roll:
		bsr.w	.wall
		bmi.s	.reverse
		bsr.w	ObjHitFloor
		moveq	#12,d0
		add.w	d1,d0
		cmpi.w	#24,d0
		bhi.s	.reverse
		add.w	d1,obY(a0)
		tst.b	wheel_turn(a0)
		beq.s	.mount
		bra.s	.turn
.reverse:
		move.w	wheel_old_x(a0),obX(a0)
		move.w	wheel_old_y(a0),obY(a0)
.turn:
		clr.b	wheel_turn(a0)
		neg.w	obVelX(a0)
		bchg	#0,obStatus(a0)
.mount:
		move.w	wheel_child(a0),d0
		bne.s	.carry
		tst.l	wheel_type(a0)
		bne.s	.draw
		jsr	(FindFreeObj).l
		bne.w	.draw
		bsr.w	WheelCarrier_GetRecipe
		move.l	(a2)+,d0
		move.l	d0,code(a1)
		move.l	d0,wheel_type(a0)
		move.w	a1,wheel_child(a0)
		move.w	(a2)+,wheel_offset(a0)
		move.w	(a2)+,obSubtype(a1)
		move.b	(a2),obStatus(a1)
		move.b	(a2)+,obRender(a1)
		addq.w	#1,a2              ; explicit pad keeps payload bounds word aligned
		move.w	(a2)+,wheel_payload_x(a0)
		move.w	(a2),wheel_payload_y(a0)
		move.w	respawn_addr(a0),respawn_addr(a1)
		bra.s	.position
.carry:
		movea.w	d0,a1
		bsr.w	WheelCarrier_CheckChild
		bne.s	.consumed
		movea.l	a1,a2
		lea	(v_player).w,a1
		moveq	#status.npc.p1_standing,d6
		bsr.s	.rider
		lea	(v_player2).w,a1
		moveq	#status.npc.p2_standing,d6
		bsr.s	.rider
		movea.l	a2,a1
.position:
		move.l	obX(a0),obX(a1)
		move.l	obY(a0),obY(a1)
		move.w	wheel_offset(a0),d0
		add.w	d0,obY(a1)
		clr.l	obVelX(a1)
		bra.s	.draw
.consumed:
		clr.w	wheel_child(a0)
		; A destroyed monitor must not become a new monitor on backtracking.
		clr.w	respawn_addr(a0)
.draw:
		lea	(Ani_MovSpring).l,a1
		jsr	(AnimateSprite).l
		out_of_range2	.unload
		jmp	(DisplaySprite).l
.rider:
		tst.b	obControl(a1)
		bmi.s	.return
		btst	#status.player.on_object,obStatus(a1)
		beq.s	.return
		moveq	#0,d0
		move.b	standonobject(a1),d0
		mulu.w	#object_size,d0
		addi.l	#v_objspace,d0
		cmp.l	a2,d0
		bne.s	.return
		move.w	obX(a0),d2
		sub.w	wheel_old_x(a0),d2
		add.w	d2,obX(a1)
		neg.w	d2			; shared carry uses old X minus new X
		move.w	obY(a0),d0
		sub.w	wheel_old_y(a0),d0
		add.w	obY(a1),d0
		move.l	a0,-(sp)
		movea.l	a2,a0			; the rider owns the payload's surface
		jsr	(Object_MoveRiderXY).l
		movea.l	(sp)+,a0
.return:
		rts
.unload:
		move.w	wheel_child(a0),d0
		beq.s	.delete
		movea.w	d0,a1
		bsr.w	WheelCarrier_CheckChild
		bne.s	.delete
		move.l	a0,-(sp)
		movea.l	a1,a0
		jsr	(ReleaseObjectRiders).l
		cmpi.l	#Monitor_Carried,code(a0)
		bne.s	.delete_child
		jsr	(Monitor_Retire).l
		bra.s	.child_done
.delete_child:
		jsr	(DeleteQueuedObject).l
.child_done:
		movea.l	(sp)+,a0
.delete:
		jmp	(UnloadObject).l

; Use the existing directional wall probes, as Splats does. Probe the upper
; rim so traversable steps/slopes are still handled by the floor check.
.wall:
		subq.w	#8,obY(a0)
		moveq	#8,d3
		tst.w	obVelX(a0)
		bmi.s	.leftwall
		bsr.w	ObjHitWallRight
		bra.s	.walltested
.leftwall:
		not.w	d3
		bsr.w	ObjHitWallLeft
.walltested:
		addq.w	#8,obY(a0)
		tst.w	d1
		bmi.w	.wallreturn
		move.w	wheel_child(a0),d0
		beq.w	.wallreturn
		movea.w	d0,a1
		bsr.w	WheelCarrier_CheckChild
		bne.w	.wallreturn
		cmpi.l	#Monitor_Carried,d0
		bne.s	.payloadlive
		cmpi.b	#4,obRoutine(a1)	; the carried shell has no intact monitor collision
		bhs.w	.wallreturn
.payloadlive:
		; Check the payload at its own height. Eight-pixel spacing also
		; catches low overhangs that do not meet the wheels themselves.
		movem.l	d5/d7/a5-a6,-(sp)
		move.w	obY(a0),-(sp)
		move.w	obY(a0),d0
		add.w	wheel_offset(a0),d0
		move.b	wheel_payload_y(a0),d7
		ext.w	d7
		add.w	d0,d7
		move.b	wheel_payload_y+1(a0),d1
		ext.w	d1
		add.w	d0,d1
		subq.w	#1,d1
		movea.w	d1,a5
		; Direction and horizontal offset are constant throughout this sweep.
		lea	(ObjHitWallRight).l,a6
		move.b	wheel_payload_x+1(a0),d5
		tst.w	obVelX(a0)
		bpl.s	.payloadside
		lea	(ObjHitWallLeft).l,a6
		move.b	wheel_payload_x(a0),d5
		subq.b	#1,d5
.payloadside:
		ext.w	d5
.payloadwall:
		move.w	d7,obY(a0)
		move.w	d5,d3
		jsr	(a6)
		tst.w	d1
		bmi.s	.payloadreturn
		cmp.w	a5,d7
		beq.s	.payloadreturn
		addq.w	#8,d7
		cmp.w	a5,d7
		ble.s	.payloadwall
		move.w	a5,d7
		bra.s	.payloadwall
.payloadreturn:
		move.w	(sp)+,obY(a0)
		movem.l	(sp)+,d5/d7/a5-a6
.wallreturn:
		tst.w	d1
		rts

		; Clamp the proposed step before the shared terrain/payload probes.
		; The caller reverses after verifying the clamped position is clear.
.limit_step:
		moveq	#0,d0
		move.b	wheel_limit(a0),d0
		move.w	wheel_home(a0),d1
		tst.w	obVelX(a0)
		bmi.s	.left
		add.w	d0,d1
		cmp.w	obX(a0),d1
		bgt.s	.within
		bra.s	.endpoint
.left:
		sub.w	d0,d1
		cmp.w	obX(a0),d1
		blt.s	.within
		bgt.s	.endpoint
		tst.w	obX+2(a0)
		bne.s	.within
.endpoint:
		move.w	d1,obX(a0)
		clr.w	obX+2(a0)
		st	wheel_turn(a0)
.within:
		rts

; Validate the placement handle and current payload code. A spring is the only
; payload here whose constructor changes its manager pointer. Adopt exactly
; the orientation selected by this carrier's recipe, not an arbitrary object.
; Z = valid; d0.l = live code on success. Preserve wall-probe d1 and a1.
; a2 is scratch on the one-time spring transition.
WheelCarrier_CheckChild:
		move.w	respawn_addr(a1),d0
		cmp.w	respawn_addr(a0),d0
		bne.s	.return
		move.l	code(a1),d0
		cmp.l	wheel_type(a0),d0
		beq.s	.return
		cmpi.l	#Springs,wheel_type(a0)
		bne.s	.return
		bsr.s	WheelCarrier_GetRecipe
		cmpi.l	#Springs,(a2)
		bne.s	.return
		moveq	#$70,d0
		and.w	6(a2),d0		; recipe's spring orientation
		move.b	8(a2),d2		; payload flip, never the carrier's direction
		jsr	(Springs_GetConfig).l
		move.l	(a2),d0
		cmp.l	code(a1),d0
		bne.s	.return
		move.l	d0,wheel_type(a0)
		cmp.l	d0,d0		; return Z without changing the live code
.return:	rts
; ===========================================================================
; a0 = carrier; a2 = selected recipe. Scratch d0/d2; preserve a1/d1.
WheelCarrier_GetRecipe:
		moveq	#$F,d0
		and.w	obSubtype(a0),d0
		cmpi.w	#WheelPayload_Count,d0
		blo.s	.valid
		moveq	#0,d0		; invalid recipe falls back to red up spring
.valid:
		; Fourteen-byte records: (index * 8 - index) * 2.
		move.w	d0,d2
		lsl.w	#3,d0
		sub.w	d2,d0
		add.w	d0,d0
		lea	WheelPayloads(pc,d0.w),a2
		rts
; ===========================================================================
; Routine, Y offset, subtype, facing flags, then the payload's collision box
; relative to its center (left/right/top/bottom). Right/bottom are exclusive.
; Bounds include the table's facing flags; the carrier's flip only steers it.
WheelPayload_size = 14
WheelPayloads:
		dc.l	Springs
		dc.w	-16
		dc.w	$00
		dc.b	0,0; red up spring
		dc.b	-16,16,-8,8
		dc.l	Springs
		dc.w	-16
		dc.w	$02
		dc.b	0,0; yellow up spring
		dc.b	-16,16,-8,8
		dc.l	Springs
		dc.w	-16
		dc.w	$10
		dc.b	0,0; red side spring
		dc.b	-8,8,-16,16
		dc.l	Springs
		dc.w	-16
		dc.w	$12
		dc.b	1,0; yellow side spring facing left
		dc.b	-8,8,-16,16
		dc.l	Springs
		dc.w	-16
		dc.w	$30
		dc.b	0,0; red diagonal spring
		dc.b	-21,11,-15,17
		dc.l	Monitor_Carried
		dc.w	-21
		dc.w	MonitorType_Rings
		dc.b	0,0; ring monitor
		dc.b	-16,16,-17,15
		dc.l	Monitor_Carried
		dc.w	-21
		dc.w	MonitorType_Shield
		dc.b	0,0; shield monitor
		dc.b	-16,16,-17,15
		dc.l	Spikes
		dc.w	-15
		dc.w $A0
		dc.b 0,0; single S1 upward spike
		dc.b	-4,4,-16,16
WheelPayload_Count = (*-WheelPayloads)/WheelPayload_size
		if WheelPayload_size<>14
		fatal "Wheel payload lookup assumes fourteen-byte records."
		endif
