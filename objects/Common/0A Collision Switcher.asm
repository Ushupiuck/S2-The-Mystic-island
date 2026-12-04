; ---------------------------------------------------------------------------
; Object $0A - per-actor collision path and sprite priority switcher.
; ---------------------------------------------------------------------------

PathSwitch_Door		equ $100	; the act must load the MMZ2 door art
PathSwitch_Revolving	equ $200	; alternate the current path from the boarded base
PathSwitch_DoorBaseY	equ 88
PathSwitch_DoorBaseH	equ 8
PathSwitch_DoorRailH	equ 80
switch_inside		equ objoff_34	; bits 7/6: primary/companion inside the trigger
switch_previous		equ objoff_34	; invisible line: one previous side per actor ($01 = unset)
switch_turn		equ objoff_35	; remaining door animation updates
switch_half_width	equ objoff_36
switch_half_height	equ objoff_38

CollisionSwitcher:
		move.l	#Map_Obj03,obMap(a0)
		move.b	#Map_Obj03_height,height_pixels(a0)
		move.w	#make_art_tile(ArtTile_Ring,0,0),obGfx(a0)
		move.b	#4,obRender(a0)
		move.b	#sprite_bound($10,Map_Obj03_width),width_pixels(a0)
		move.w	#$280,obPriority(a0)

		move.w	obSubtype(a0),d0
		move.w	d0,d1
		andi.w	#7,d1
		move.b	d1,obFrame(a0)
		andi.w	#3,d1
		moveq	#$20,d2
		lsl.w	d1,d2
		btst	#8,d0
		bne.s	.door
		move.l	#CollisionSwitcher_Line,code(a0)
		move.w	#$0101,switch_previous(a0)
		move.w	d2,switch_half_height(a0)	; line half-length on either axis
		bra.w	CollisionSwitcher_Line
.door:
		btst	#9,d0
		bne.w	CollisionSwitcher_RevolveInit
		move.l	#CollisionSwitcher_Run,code(a0)
		move.l	#Map_MMZ_RevolveDoor,obMap(a0)
		move.w	#ArtTile_MMZ_Atlas,obGfx(a0)
		move.b	#Map_MMZ_RevolveDoor_width,width_pixels(a0)
		move.b	#Map_MMZ_RevolveDoor_height,height_pixels(a0)
		move.b	#2,obFrame(a0)
		moveq	#PathSwitch_DoorRailH,d2
.door_axis:
		btst	#2,d0
		beq.s	.set_extent
		clr.b	obFrame(a0)
		moveq	#Map_MMZ_RevolveDoor_width,d2	; horizontal door span

.set_extent:
		moveq	#8,d1
		btst	#2,d0
		beq.s	.store_extent
		exg	d1,d2
.store_extent:
		move.w	d1,switch_half_width(a0)
		move.w	d2,switch_half_height(a0)

CollisionSwitcher_Run:
		tst.w	(Debug_placement_mode).w
		bne.s	.draw
.bounds:
		move.w	obX(a0),d2
		move.w	d2,d3
		sub.w	switch_half_width(a0),d2
		add.w	switch_half_width(a0),d3
		move.w	obY(a0),d4
		move.w	d4,d5
		sub.w	switch_half_height(a0),d4
		add.w	switch_half_height(a0),d5

		lea	(v_player).w,a1
		moveq	#7,d6
		bsr.w	CollisionSwitcher_Actor
		lea	(v_player2).w,a1
		moveq	#6,d6
		bsr.w	CollisionSwitcher_Actor

.draw:
		move.w	obSubtype(a0),d0
		bra.w	CollisionSwitcher_DrawDoor

; d2-d5 = trigger bounds [min,max), d6 = this actor's occupancy bit.
CollisionSwitcher_Actor:
		tst.l	code(a1)
		beq.s	.missing
		move.w	obX(a1),d1
		cmp.w	d2,d1
		blo.s	.exit
		cmp.w	d3,d1
		bhs.s	.exit
		move.w	obY(a1),d1
		cmp.w	d4,d1
		blo.s	.exit
		cmp.w	d5,d1
		bhs.s	.exit
.enter:
		bset	d6,switch_inside(a0)
		bne.s	.return
		move.w	obSubtype(a0),d0
		move.b	#16,switch_turn(a0)
.return:
		rts

.missing:
		bclr	d6,switch_inside(a0)
		rts

.exit:
		bclr	d6,switch_inside(a0)
		beq.s	.return
		move.w	obSubtype(a0),d0
		btst	#7,d0
		beq.s	.side
		btst	#1,obStatus(a1)
		bne.s	.return
.side:
		btst	#2,d0
		bne.s	.vertical_crossing
		move.w	obX(a1),d1
		cmp.w	obX(a0),d1
		bra.s	.select_side
.vertical_crossing:
		move.w	obY(a1),d1
		cmp.w	obY(a0),d1
.select_side:
		bhs.s	CollisionSwitcher_Apply
CollisionSwitcher_ApplyNegative:
		lsr.w	#1,d0				; left/up settings into the right/down bits
CollisionSwitcher_Apply:
		move.w	#$0C0D,d1
		btst	#3,d0
		beq.s	.path
		move.w	#$0E0F,d1
.path:
		move.w	d1,obTopSolidBit(a1)
		bclr	#7,obGfx(a1)
		btst	#5,d0
		beq.s	.sound
		bset	#7,obGfx(a1)
.sound:
		tst.b	(Debug_mode_flag).w
		beq.s	CollisionSwitcher_Actor.return
		move.w	#SndID_Checkpoint,d0
		jmp	(PlaySound_Special).l

; Invisible S2 lines trigger on a side change within the perpendicular span.
; A fast roll can cross the entire door band in one update.
CollisionSwitcher_Line:
		tst.w	(Debug_placement_mode).w
		beq.s	.active
		move.w	#$0101,switch_previous(a0)
		bra.s	.draw
.active:
		moveq	#obX,d5
		moveq	#obY,d6
		btst	#2,obFrame(a0)
		beq.s	.bounds
		exg	d5,d6
.bounds:
		move.w	(a0,d5.w),d2		; crossing coordinate
		move.w	switch_half_height(a0),d4
		move.w	(a0,d6.w),d3
		sub.w	d4,d3			; first coordinate along the line
		add.w	d4,d4			; full span
		lea	switch_previous(a0),a2
		lea	(v_player).w,a1
		bsr.s	CollisionSwitcher_LineActor
		addq.l	#1,a2
		lea	(v_player2).w,a1
		bsr.s	CollisionSwitcher_LineActor
.draw:
		tst.b	(Debug_mode_flag).w
		bne.w	MarkObjGone
		bra.w	MarkObjGone2

CollisionSwitcher_LineActor:
		tst.l	code(a1)
		beq.s	.missing
		cmp.w	(a1,d5.w),d2
		sls	d1			; $FF on the right/down side, including equality
		cmp.b	(a2),d1
		beq.s	.return
		move.b	(a2),d0
		move.b	d1,(a2)
		subq.b	#1,d0
		beq.s	.return			; initialize a newly loaded gate/actor
		move.w	(a1,d6.w),d0
		sub.w	d3,d0
		cmp.w	d4,d0
		bhs.s	.return
		move.w	obSubtype(a0),d0
		tst.b	d0
		bpl.s	.side
		btst	#status.player.in_air,obStatus(a1)
		bne.s	.return
.side:
		tst.b	d1
		bmi.w	CollisionSwitcher_Apply
		bra.w	CollisionSwitcher_ApplyNegative
.missing:
		move.b	#1,(a2)
.return:
		rts

; Either actor starts the same short turn. The horizontal mapping alternates
; panel poses; the upright rail alternates its shading using the sprite flip.
CollisionSwitcher_DrawDoor:
.standard:
		moveq	#2,d1
		btst	#2,d0
		beq.s	.pose
		moveq	#0,d1
.pose:
		bclr	#0,obRender(a0)
		tst.b	switch_turn(a0)
		beq.s	.draw
		subq.b	#1,switch_turn(a0)
		btst	#2,switch_turn(a0)
		beq.s	.draw
		tst.b	d1
		bne.s	.flip_rail
		moveq	#1,d1
		bra.s	.draw
.flip_rail:
		bset	#0,obRender(a0)
.draw:
		move.b	d1,obFrame(a0)
		bra.w	MarkObjGone

; The authored MMZ2 variant keeps a timed half-turn and three orbiting rails.
; Three visual helpers reuse the atomic platform-group allocator and links.
; They occupy separate queue tiers so the rear rails stay behind either path.
switch_phase		equ objoff_2E
switch_radius		equ objoff_2F
switch_direction	equ objoff_30
switch_cap_phase	equ objoff_31
switch_riders		equ objoff_32
switch_deferred		equ objoff_33
switch_rail_phase	equ objoff_2E
PathSwitch_TurnTime	equ 32

CollisionSwitcher_RevolveInit:
		moveq	#3,d6
		jsr	(PlatformGroup_Preflight).l
		bne.w	.return
		move.l	#CollisionSwitcher_Revolve,code(a0)
		move.l	#Map_MMZ_RevolveDoor,obMap(a0)
		move.w	#ArtTile_MMZ_Atlas,obGfx(a0)
		move.w	#$80,obPriority(a0)
		move.b	#$14,obRender(a0)
		move.b	#Map_MMZ_RevolveDoor_width,width_pixels(a0)
		move.b	#Map_MMZ_RevolveDoor_height,height_pixels(a0)
		move.b	#3,obFrame(a0)
		clr.b	switch_phase(a0)
		move.b	#32,switch_radius(a0)
		clr.w	switch_direction(a0)
		clr.w	switch_riders(a0)
		lea	.phases(pc),a2
		moveq	#2,d5
.make:
		jsr	(PlatformGroup_Allocate).l
		move.l	#CollisionSwitcher_Rail,code(a1)
		move.l	#Map_MMZ_RevolveDoor,obMap(a1)
		move.w	#ArtTile_MMZ_Atlas,obGfx(a1)
		move.b	#$14,obRender(a1)
		move.b	#8,width_pixels(a1)
		move.b	#PathSwitch_DoorRailH,height_pixels(a1)
		move.b	#2,obFrame(a1)
		move.b	(a2)+,switch_rail_phase(a1)
		bsr.w	CollisionSwitcher_PositionRail
		dbf	d5,.make
		bra.s	CollisionSwitcher_Revolve
.return:	rts
.phases:	dc.b $40,$95,$EA,0

CollisionSwitcher_Revolve:
		out_of_range.w	CollisionSwitcher_RevolveUnload
		; Reject a recycled rail before holding any player.
		lea	platgroup_members(a0),a3
		moveq	#2,d5
.check:
		movea.w	(a3)+,a1
		bsr.w	CollisionSwitcher_OwnsRail
		bne.w	CollisionSwitcher_RevolveUnload
		dbf	d5,.check
		tst.w	(Debug_placement_mode).w
		bne.w	.release
		addi.w	#PathSwitch_DoorBaseY,obY(a0)
		moveq	#40+sonic_solid_width,d1
		moveq	#PathSwitch_DoorBaseH,d2
		moveq	#PathSwitch_DoorBaseH+1,d3
		move.w	obX(a0),d4
		jsr	(PlatformObject).l
		subi.w	#PathSwitch_DoorBaseY,obY(a0)
		lea	(v_player).w,a1
		moveq	#7,d6
		bsr.w	CollisionSwitcher_RevolveActor
		lea	(v_player2).w,a1
		moveq	#6,d6
		bsr.w	CollisionSwitcher_RevolveActor
		tst.b	switch_turn(a0)
		beq.s	.draw
		clr.b	switch_deferred(a0)
		lea	(v_player).w,a1
		moveq	#7,d6
		bsr.w	CollisionSwitcher_TurnPlayer
		lea	(v_player2).w,a1
		moveq	#6,d6
		bsr.w	CollisionSwitcher_TurnPlayer
		tst.b	switch_deferred(a0)
		bne.s	.draw			; a complete player pose must fit before advancing
		move.b	switch_direction(a0),d0
		add.b	d0,switch_phase(a0)
		addq.b	#1,switch_cap_phase(a0)
		cmpi.b	#6,switch_cap_phase(a0)
		blo.s	.cap_ready
		clr.b	switch_cap_phase(a0)
.cap_ready:
		subq.b	#1,switch_turn(a0)
		bne.s	.draw
		lea	(v_player).w,a1
		moveq	#7,d6
		bsr.w	CollisionSwitcher_FinishTurn
		lea	(v_player2).w,a1
		moveq	#6,d6
		bsr.w	CollisionSwitcher_FinishTurn
		bsr.w	CollisionSwitcher_ReleaseTurn
.draw:
		movea.l	a0,a4
		lea	platgroup_members(a0),a3
		moveq	#2,d5
.rails:
		movea.w	(a3)+,a1
		bsr.w	CollisionSwitcher_PositionRail
		movea.l	a1,a0
		jsr	(DisplaySprite).l
		movea.l	a4,a0
		dbf	d5,.rails
		moveq	#3,d0
		tst.b	switch_turn(a0)
		beq.s	.frame
		cmpi.b	#3,switch_cap_phase(a0)	; CD cap poses alternate every three updates
		blo.s	.frame
		moveq	#4,d0
.frame:
		move.b	d0,obFrame(a0)
		jmp	(DisplaySprite).l
.release:
		bsr.w	CollisionSwitcher_ReleaseTurn
		clr.b	switch_turn(a0)
		bra.s	.draw

; d6 selects this player's held/occupancy bit. Support ownership prevents a
; jump or airborne crossing from triggering a turn. Boarding is latched until
; the actor leaves the center, so standing still cannot retrigger it.
CollisionSwitcher_RevolveActor:
		btst	d6,switch_riders(a0)
		bne.w	.held
		tst.l	code(a1)
		beq.w	.outside
		move.w	obX(a1),d0
		sub.w	obX(a0),d0
		addq.w	#8,d0
		cmpi.w	#16,d0
		bhs.w	.outside
		jsr	(ObjectOwnsRider).l
		bne.w	.outside
		btst	d6,switch_inside(a0)
		bne.w	.return
		cmpi.b	#2,obRoutine(a1)
		bne.w	.return
		tst.b	obControl(a1)
		bne.w	.return
		btst	#status.player.rolling,obStatus(a1)
		bne.w	.return			; wait for the ordinary standing-size transition
		bset	d6,switch_inside(a0)
		bset	d6,switch_riders(a0)
		move.b	#$83,obControl(a1)
		move.b	#AniIDSonAni_Blank,obAnim(a1)	; separate Tails rotor stays hidden
		clr.l	obVelX(a1)
		clr.w	obInertia(a1)
		clr.b	flip_angle(a1)
		tst.b	switch_turn(a0)
		bne.s	.held
		move.b	#PathSwitch_TurnTime,switch_turn(a0)
		move.b	#24,switch_radius(a0)
		move.b	#4,switch_direction(a0)
		move.b	obTopSolidBit(a1),d0
		lsr.b	#1,d0
		move.b	obStatus(a1),d1
		eor.b	d1,d0
		btst	#0,d0			; current path XOR facing selects the turn direction
		beq.s	.held
		neg.b	switch_direction(a0)
.held:
		cmpi.b	#2,obRoutine(a1)
		bne.s	.lost
		cmpi.b	#$83,obControl(a1)
		bne.s	.lost
		jsr	(ObjectOwnsRider).l
		bne.s	.lost
		move.w	obX(a0),obX(a1)
		clr.w	obXSub(a1)
.return:	rts
.outside:
		bclr	d6,switch_inside(a0)
		rts
.lost:
		bclr	d6,switch_riders(a0)
		cmpi.b	#$83,obControl(a1)
		bne.s	.return
		clr.b	obControl(a1)
		rts

; Use the existing CD turning poses in Sonic's ordinary frame table. Tails
; uses his S3&K front/back poses; miniature forms select their own mappings.
CollisionSwitcher_TurnPlayer:
		btst	d6,switch_riders(a0)
		beq.w	.return
		movem.l	d0-d7/a0-a6,-(sp)
		moveq	#PathSwitch_TurnTime,d0
		sub.b	switch_turn(a0),d0
		lsr.w	#2,d0
		move.w	d0,d7
		lea	.sonic(pc),a2
		cmpi.b	#CharacterID_Tails,character_id(a1)
		bne.s	.path
		lea	.tails(pc),a2
		cmpi.l	#Map_MiniTails,obMap(a1)
		bne.s	.path
		lea	.mini_tails(pc),a2
.path:
		cmpi.b	#$0C,obTopSolidBit(a1)
		beq.s	.pose
		addq.w	#8,a2
.pose:
		move.b	(a2,d0.w),d0
		movea.l	a1,a0
		move.w	d0,-(sp)
		cmpi.b	#CharacterID_Tails,character_id(a0)
		beq.s	.tails_art
		jsr	(LoadSonicDynPLC_Frame).l
		bra.s	.loaded
.tails_art:
		jsr	(LoadTailsDynPLC_Frame).l
.loaded:
		movem.w	(sp)+,d0
		bcs.s	.defer
		move.b	d0,obFrame(a0)
		move.b	obStatus(a0),d0
		andi.b	#1,d0
		cmpi.w	#7,d7
		bne.s	.flip
		eori.b	#1,d0			; CD's final pose is the mirrored ordinary stand
.flip:
		andi.b	#$FC,obRender(a0)
		or.b	d0,obRender(a0)
		movem.l	(sp)+,d0-d7/a0-a6
		rts
.defer:
		movem.l	(sp)+,d0-d7/a0-a6
		st	switch_deferred(a0)
.return:	rts
.sonic:	dc.b 1,$F4,$F4,$F5,$F5,$F6,$F6,1
		dc.b 1,$F4,$F4,1,1,$F8,$F8,1
.tails:	dc.b 1,$E7,$E7,$E9,$E9,$E8,$E8,1
		dc.b 1,$E7,$E7,1,1,$E6,$E6,1
.mini_tails:	dc.b 1,$F6,$F6,$F8,$F8,$F9,$F9,1
		dc.b 1,$F6,$F6,1,1,$F7,$F7,1

CollisionSwitcher_FinishTurn:
		btst	d6,switch_riders(a0)
		beq.s	.return
		eori.w	#$0202,obTopSolidBit(a1)
		bset	#7,obGfx(a1)
		btst	#1,obTopSolidBit(a1)
		beq.s	.priority_ready
		bclr	#7,obGfx(a1)
.priority_ready:
		eori.b	#1,obStatus(a1)
.return:	rts

CollisionSwitcher_ReleaseTurn:
		lea	(v_player).w,a1
		moveq	#7,d6
		bsr.s	.actor
		lea	(v_player2).w,a1
		moveq	#6,d6
.actor:
		bclr	d6,switch_riders(a0)
		beq.s	.return
		cmpi.b	#$83,obControl(a1)
		bne.s	.return
		clr.b	obControl(a1)
		cmpi.b	#4,obRoutine(a1)
		bhs.s	.return			; hurt/death retain their current pose
		move.b	#AniIDSonAni_Walk,obAnim(a1)
		move.b	#$FF,obPrevAni(a1)
.return:	rts

; a0 root, a1 rail. The allocator's reciprocal link rejects a recycled SST.
CollisionSwitcher_OwnsRail:
		cmpi.l	#CollisionSwitcher_Rail,code(a1)
		bne.s	.return
		move.w	a0,d0
		cmp.w	platgroup_owner(a1),d0
		bne.s	.return
		move.w	platgroup_link(a1),d0
		move.w	a1,d1
		cmp.w	(a0,d0.w),d1
.return:	rts

CollisionSwitcher_PositionRail:
		moveq	#0,d0
		move.b	switch_rail_phase(a1),d0
		add.b	switch_phase(a0),d0
		move.w	#$80,obPriority(a1)
		tst.b	d0
		bmi.s	.front
		move.w	#$300,obPriority(a1)
.front:
		jsr	(CalcSine).l
		moveq	#0,d0
		move.b	switch_radius(a0),d0
		muls.w	d0,d1
		asr.l	#8,d1
		add.w	obX(a0),d1
		move.w	d1,obX(a1)
		move.w	obY(a0),obY(a1)
		rts

CollisionSwitcher_Rail:
		movea.l	a0,a2
		movea.w	platgroup_owner(a0),a0
		cmpi.l	#CollisionSwitcher_Revolve,code(a0)
		bne.s	.delete
		movea.l	a2,a1
		bsr.w	CollisionSwitcher_OwnsRail
		bne.s	.delete
		movea.l	a2,a0
		rts
.delete:
		movea.l	a2,a0
		jmp	(DeleteObject).l

CollisionSwitcher_RevolveUnload:
		bsr.w	CollisionSwitcher_ReleaseTurn
		jsr	(ReleaseObjectRiders).l
		movea.l	a0,a4
		lea	platgroup_members(a0),a3
		moveq	#2,d5
.next:
		movea.w	(a3)+,a1
		bsr.w	CollisionSwitcher_OwnsRail
		bne.s	.skip
		exg	a0,a1
		jsr	(DeleteObject).l
		movea.l	a4,a0
.skip:
		dbf	d5,.next
		jmp	(UnloadObject).l

Map_MMZ_RevolveDoor:
		binclude "mappings/sprite/MMZ RevolveDoor.bin"
		even
