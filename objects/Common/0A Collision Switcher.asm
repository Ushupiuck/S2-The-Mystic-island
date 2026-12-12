; ---------------------------------------------------------------------------
; Object $0A - per-actor collision path and sprite priority switcher.
; $00xx is the invisible line; $80xx adds the MMZ revolving assembly.
; The low byte keeps the same length, axis, path, priority and ground settings.
; ---------------------------------------------------------------------------

PathSwitch_Door		equ $8000	; the act must load the MMZ2 door art
PathSwitch_DoorBaseY	equ 88
PathSwitch_DoorBaseH	equ 8
PathSwitch_DoorRailH	equ 80
switch_inside		equ objoff_34	; bits 7/6: primary/companion latched on the base
switch_turn		equ objoff_35	; remaining door animation updates
switch_half_height	equ objoff_38	; half-length along either trigger axis
switch_previous		equ objoff_3A	; one previous side per actor ($01 = unset)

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
		move.w	d2,switch_half_height(a0)
		tst.w	d0
		bmi.w	CollisionSwitcher_RevolveInit
		move.l	#CollisionSwitcher_Line,code(a0)
		move.w	#$0101,switch_previous(a0)

; Invisible lines trigger on a side change within the perpendicular span.
; A fast roll can cross the whole line in one update. The continuation lets
; the MMZ prepass call the same checks without adding an RTS to the line path.
CollisionSwitcher_Line:
		tst.w	(Debug_placement_mode).w
		beq.s	.active
		move.w	#$0101,switch_previous(a0)
		bra.s	CollisionSwitcher_LineDraw
.active:
		pea	CollisionSwitcher_LineDraw(pc)
CollisionSwitcher_CheckActors:
		moveq	#obX,d5
		moveq	#obY,d6
		btst	#2,obSubtype+1(a0)
		beq.s	.bounds
		exg	d5,d6
.bounds:
		move.w	(a0,d5.w),d2
		move.w	switch_half_height(a0),d4
		move.w	(a0,d6.w),d3
		sub.w	d4,d3
		add.w	d4,d4
		lea	switch_previous(a0),a2
		lea	(v_player).w,a1
		bsr.s	CollisionSwitcher_Actor
		addq.l	#1,a2
		lea	(v_player2).w,a1
		bra.s	CollisionSwitcher_Actor
CollisionSwitcher_LineDraw:
		tst.b	(Debug_mode_flag).w
		beq.w	MarkObjGone2
		bra.w	MarkObjGone

; d2 = crossing coordinate, d3/d4 = perpendicular start/span, d5/d6 = axes.
; MMZ polls the same interval/ground checks at its base; only boarding/holding
; is specific to the animation. Ordinary stationary actors take no MMZ checks.
CollisionSwitcher_Actor:
		tst.l	code(a1)
		beq.s	CollisionSwitcher_ActorMissing
		cmp.w	(a1,d5.w),d2
		sls	d1			; $FF on the right/down side, including equality
		cmp.b	(a2),d1
		beq.s	CollisionSwitcher_ActorReturn
		move.b	(a2),d0
		move.b	d1,(a2)
		subq.b	#1,d0
		beq.s	CollisionSwitcher_ActorReturn			; initialize a newly loaded gate/actor
		move.w	(a1,d6.w),d0
		sub.w	d3,d0
		cmp.w	d4,d0
		bhs.s	CollisionSwitcher_ActorReturn
		move.w	obSubtype(a0),d0
		tst.b	d0
		bpl.s	.side
		btst	#status.player.in_air,obStatus(a1)
		bne.s	CollisionSwitcher_ActorReturn
.side:
		tst.w	d0
		bmi.w	CollisionSwitcher_DoorActor
		bra.s	CollisionSwitcher_ApplySide
CollisionSwitcher_ActorMissing:
		move.b	#1,(a2)
CollisionSwitcher_ActorReturn:
		rts

CollisionSwitcher_ApplySide:
		tst.b	d1
		bmi.s	CollisionSwitcher_Apply
CollisionSwitcher_ApplyNegative:
		lsr.w	#1,d0			; left/up settings into the right/down bits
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
		beq.w	CollisionSwitcher_ActorReturn
		move.w	#SndID_Checkpoint,d0
		jmp	(PlaySound_Special).l

CollisionSwitcher_DoorActor:
		move.w	d6,-(sp)
		moveq	#6,d6
		cmpa.w	#v_player2,a1
		beq.s	.actor
		addq.w	#1,d6
.actor:
		bsr.w	CollisionSwitcher_RevolveActor
		move.w	(sp)+,d6
		rts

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
		move.w	#$0202,switch_previous(a0)	; poll boarding even without a side change
		bsr.w	CollisionSwitcher_CheckActors
		subi.w	#PathSwitch_DoorBaseY,obY(a0)
		; The common checker marks absent slots. Keep this cleanup local to
		; the animated variant, so an empty partner adds no work to a line.
		cmpi.b	#1,switch_previous(a0)
		bne.s	.companion
		bclr	#7,switch_inside(a0)
		bclr	#7,switch_riders(a0)
.companion:
		cmpi.b	#1,switch_previous+1(a0)
		bne.s	.present
		bclr	#6,switch_inside(a0)
		bclr	#6,switch_riders(a0)
.present:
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
		bne.w	.return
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
		clr.b	double_jump_flag(a1)
		move.b	#AniIDSonAni_Blank,obAnim(a1)	; separate Tails rotor stays hidden
		clr.l	obVelX(a1)
		clr.w	obInertia(a1)
		clr.b	flip_angle(a1)
		tst.b	switch_turn(a0)
		bne.s	.return
		move.b	#PathSwitch_TurnTime,switch_turn(a0)
		move.b	#24,switch_radius(a0)
		move.b	#4,switch_direction(a0)
		move.b	obTopSolidBit(a1),d0
		lsr.b	#1,d0
		move.b	obStatus(a1),d1
		eor.b	d1,d0
		btst	#0,d0			; current path XOR facing selects the turn direction
		beq.s	.return
		neg.b	switch_direction(a0)
.return:	rts
.outside:
		bclr	d6,switch_inside(a0)
		rts

; Each actor owns a front and a back sequence in its ordinary frame table.
; The miniature profiles use the same IDs except for Tails.
CollisionSwitcher_TurnPlayer:
		btst	d6,switch_riders(a0)
		beq.w	.return
		cmpi.b	#2,obRoutine(a1)
		bne.w	.lost
		cmpi.b	#$83,obControl(a1)
		bne.w	.lost
		jsr	(ObjectOwnsRider).l
		bne.w	.lost
		move.w	obX(a0),obX(a1)
		clr.w	obXSub(a1)
		movem.l	d0-d7/a0-a6,-(sp)
		moveq	#PathSwitch_TurnTime,d0
		sub.b	switch_turn(a0),d0
		lsr.w	#2,d0
		move.w	d0,d7
		lea	.knuckles(pc),a2
		cmpi.b	#CharacterID_Knuckles,character_id(a1)
		beq.s	.path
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
.lost:
		bra.w	CollisionSwitcher_ReleaseActor
.knuckles:	dc.b 1,$F1,$F1,$F2,$F2,$F3,$F3,1
		dc.b 1,$F9,$F9,$F8,$F8,$F7,$F7,1
.sonic:	dc.b 1,$F4,$F4,$F5,$F5,$F6,$F6,1
		dc.b 1,$F4,$F4,1,1,$F8,$F8,1
.tails:	dc.b 1,$E5,$E5,$E7,$E7,$E6,$E6,1
		dc.b 1,$E5,$E5,1,1,$E4,$E4,1
.mini_tails:	dc.b 1,$F4,$F4,$F6,$F6,$F7,$F7,1
		dc.b 1,$F4,$F4,1,1,$F5,$F5,1

CollisionSwitcher_FinishTurn:
		btst	d6,switch_riders(a0)
		beq.s	.return
		eori.b	#1,obStatus(a1)
		move.w	obSubtype(a0),d0
		btst	#2,d0
		bne.s	.vertical
		btst	#0,obStatus(a1)
		seq	d1			; unflipped player faces right after the half-turn
		bra.w	CollisionSwitcher_ApplySide
.vertical:
		move.w	obY(a1),d1
		sub.w	obY(a0),d1
		subi.w	#PathSwitch_DoorBaseY,d1
		spl	d1			; actor's up/down side of the base
		bra.w	CollisionSwitcher_ApplySide
.return:	rts

CollisionSwitcher_ReleaseTurn:
		lea	(v_player).w,a1
		moveq	#7,d6
		bsr.s	CollisionSwitcher_ReleaseActor
		lea	(v_player2).w,a1
		moveq	#6,d6
CollisionSwitcher_ReleaseActor:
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
