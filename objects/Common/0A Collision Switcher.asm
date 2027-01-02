; ---------------------------------------------------------------------------
; Object $0A - per-actor collision path and sprite priority switcher.
; $00xx is the invisible line; $80xx adds the MMZ revolving assembly.
; The low byte keeps the same length, axis, path, priority and ground settings.
; ---------------------------------------------------------------------------

PathSwitch_Door		equ $8000	; the act must load the MMZ2 door art
PathSwitch_DoorBaseY	equ 88
PathSwitch_DoorBaseH	equ 8
PathSwitch_DoorRailH	equ 80
PathSwitch_TurnTime	equ 32		; half-turn, in level updates
PathSwitch_TurnStep	equ $80/PathSwitch_TurnTime
PathSwitch_Hold		equ $83		; door owns movement and animation

; Root fields. The group allocator uses $2E-$31 only during setup.
switch_phase		equ objoff_2E	; orbit angle shared by the three rails
switch_direction	equ objoff_30	; signed angle step
switch_cap_timer	equ objoff_31	; shared three-update lamp delay
switch_riders		equ objoff_32	; bits 7/6: actors in this turn
switch_deferred		equ objoff_33	; wait for a complete pose upload
switch_inside		equ objoff_34	; bits 7/6: primary/companion latched on the base
switch_turn		equ objoff_35	; remaining door animation updates
switch_half_height	equ objoff_38	; half-length along either trigger axis
switch_previous		equ objoff_3A	; one previous side per actor ($01 = unset)

; Rail field. Each helper keeps its own angle relative to the root.
switch_rail_phase	equ objoff_2E

CollisionSwitcher:
		move.w	obSubtype(a0),d0
		move.w	d0,d1
		andi.w	#3,d1
		moveq	#$20,d2
		lsl.w	d1,d2
		move.w	d2,switch_half_height(a0)
		tst.w	d0
		bmi.w	CollisionSwitcher_RevolveInit

		andi.w	#7,d0
		move.w	d0,obFrame(a0)
		move.l	#Map_Obj03,obMap(a0)
		move.b	#Map_Obj03_height,height_pixels(a0)
		move.w	#make_art_tile(ArtTile_Ring,0,0),obGfx(a0)
		move.b	#4,obRender(a0)
		move.b	#sprite_bound($10,Map_Obj03_width),width_pixels(a0)
		move.w	#$280,obPriority(a0)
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
		beq.s	CollisionSwitcher_ActorReturn	; initialize a newly loaded gate/actor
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
		btst	#0,obStatus(a0)		; X-flipped lines change sprite priority only
		bne.s	.priority
		move.w	#$0C0D,d1
		btst	#3,d0
		beq.s	.path
		move.w	#$0E0F,d1
.path:
		move.w	d1,obTopSolidBit(a1)
.priority:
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
; ---------------------------------------------------------------------------
CollisionSwitcher_RevolveInit:
		moveq	#3,d6
		jsr	(PlatformGroup_Preflight).l
		bne.w	.return
		move.l	#CollisionSwitcher_Revolve,code(a0)
		move.l	#Map_MMZ_RevolveDoor,obMap(a0)
		move.w	#ArtTile_MMZ_Atlas,obGfx(a0)
		move.w	#$80,obPriority(a0)
		move.b	#$14,obRender(a0)
		move.w	#Map_MMZ_RevolveDoor_height<<8|Map_MMZ_RevolveDoor_width,height_pixels(a0)
		move.w	#3,obFrame(a0)
		clr.b	switch_phase(a0)
		clr.w	switch_riders(a0)
		clr.w	switch_inside(a0)
		lea	.phases(pc),a2
		moveq	#2,d5
.make:
		jsr	(PlatformGroup_Allocate).l
		move.l	#CollisionSwitcher_Rail,code(a1)
		move.l	#Map_MMZ_RevolveDoor,obMap(a1)
		move.w	#ArtTile_MMZ_Atlas,obGfx(a1)
		move.b	#$14,obRender(a1)
		move.w	#PathSwitch_DoorRailH<<8|8,height_pixels(a1)
		move.w	#2,obFrame(a1)
		move.w	obY(a0),obY(a1)
		move.b	(a2)+,switch_rail_phase(a1)
		bsr.w	CollisionSwitcher_PositionRail
		dbf	d5,.make
		bra.s	CollisionSwitcher_Revolve
.return:	rts
; Start with the middle pole in front and the two outside poles behind.
.phases:	dc.b $C0,$15,$6A,0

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
		; Admit both players on the first update only. Someone arriving
		; during the turn must get their own complete half-turn.
		tst.b	switch_turn(a0)
		bne.s	.restore
		move.b	obStatus(a0),d0
		andi.b	#standing_mask,d0
		bne.s	.board
		clr.b	switch_inside(a0)
		bra.s	.restore
.board:
		move.w	#$0202,switch_previous(a0)	; poll even without a side change
		bsr.w	CollisionSwitcher_CheckActors
.restore:
		subi.w	#PathSwitch_DoorBaseY,obY(a0)
		tst.b	switch_turn(a0)
		beq.w	.draw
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
		subq.b	#1,switch_turn(a0)
		beq.s	.finish
		subq.b	#1,switch_cap_timer(a0)
		bpl.s	.rotate
		move.b	#2,switch_cap_timer(a0)
		eori.w	#7,obFrame(a0)		; toggle both plates between frames 3 and 4
		bra.s	.rotate
.finish:
		lea	(v_player).w,a1
		moveq	#7,d6
		bsr.w	CollisionSwitcher_FinishTurn
		lea	(v_player2).w,a1
		moveq	#6,d6
		bsr.w	CollisionSwitcher_FinishTurn
		bsr.w	CollisionSwitcher_ReleaseTurn
		move.w	#3,obFrame(a0)
.rotate:
		moveq	#1,d4
		bra.s	.queue
.release:
		bsr.w	CollisionSwitcher_ReleaseTurn
		clr.w	switch_inside(a0)	; cancel the turn and allow a fresh entry
		move.w	#3,obFrame(a0)
.draw:
		moveq	#0,d4
.queue:
		; Only a committed angle change needs new X positions and depth.
		; Queue the cached helpers directly, keeping a0 on the root.
		lea	platgroup_members(a0),a3
		moveq	#2,d5
.rails:
		movea.w	(a3)+,a1
		tst.b	d4
		beq.s	.display
		bsr.w	CollisionSwitcher_PositionRail
.display:
		jsr	(DisplaySprite2).l
		dbf	d5,.rails
		jmp	(DisplaySprite).l

; ---------------------------------------------------------------------------
; d6 selects this player's held/occupancy bit. Support ownership prevents a
; jump or airborne crossing from triggering a turn. Boarding is latched until
; the actor leaves the center, so standing still cannot retrigger it.
CollisionSwitcher_RevolveActor:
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
		move.b	#PathSwitch_Hold,obControl(a1)
		clr.b	double_jump_flag(a1)
		move.b	#AniIDSonAni_Blank,obAnim(a1)	; separate Tails rotor stays hidden
		clr.l	obVelX(a1)
		clr.w	obInertia(a1)
		clr.b	flip_angle(a1)
		tst.b	switch_turn(a0)
		bne.s	.return
		move.b	#PathSwitch_TurnTime,switch_turn(a0)
		move.b	#3,switch_cap_timer(a0)	; count the boarding update
		move.b	#PathSwitch_TurnStep,switch_direction(a0)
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
		tst.l	code(a1)
		beq.w	.lost
		cmpi.b	#2,obRoutine(a1)
		bne.w	.lost
		cmpi.b	#PathSwitch_Hold,obControl(a1)
		bne.w	.lost
		jsr	(ObjectOwnsRider).l
		bne.w	.lost
		move.w	obX(a0),obX(a1)
		clr.w	obXSub(a1)
		; Hold the side views for four updates and the three intermediate
		; views for eight each. Retry a stalled pose at the same angle.
		moveq	#PathSwitch_TurnTime,d0
		sub.b	switch_turn(a0),d0
		beq.s	.sequence
		addq.w	#4,d0
		move.w	d0,d1
		andi.w	#7,d1
		bne.w	.return
		lsr.w	#3,d0
.sequence:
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
		addq.w	#6,a2
.pose:
		move.b	1(a2,d0.w),d0
		; Both loaders preserve the actor and d7. Keep the root and
		; pose record until the transfer has actually been accepted.
		movem.l	a0/a2,-(sp)
		movea.l	a1,a0
		cmpi.b	#CharacterID_Tails,character_id(a0)
		beq.s	.tails_art
		jsr	(LoadSonicDynPLC_Frame).l
		bra.s	.loaded
.tails_art:
		jsr	(LoadTailsDynPLC_Frame).l
.loaded:
		movea.l	a0,a1
		movem.l	(sp)+,a0/a2
		bcs.s	.defer
		move.w	d0,obFrame(a1)
		move.b	obStatus(a1),d0
		andi.b	#1,d0
		move.b	switch_turn(a0),d1
		cmp.b	(a2),d1
		bhi.s	.flip
		eori.b	#1,d0
.flip:
		andi.b	#$FC,obRender(a1)
		or.b	d0,obRender(a1)
.return:
		rts
.defer:
		st	switch_deferred(a0)
		rts
.lost:
		bclr	d6,switch_inside(a0)
		bra.w	CollisionSwitcher_ReleaseActor

; Each pair turns away from the camera on the primary path and back toward
; it on the secondary path. First byte = updates left when X flip changes,
; then side, quarter, center, opposite quarter and opposite side.
; Tails has only one front quarter view, so mirror it one pose earlier.
.knuckles:	dc.b  4,  1,$F9,$F8,$F7,  1
		dc.b  4,  1,$F1,$F2,$F3,  1
.sonic:		dc.b  4,  1,$F4,$F5,$F6,  1
		dc.b  4,  1,$F9,$F8,$F7,  1
.tails:		dc.b  4,$8E,$93,$94,$92,$8E
		dc.b 12,$8E,$90,$91,$90,$8E
.mini_tails:	dc.b  4,  1,$F7,$F7,$F6,  1
		dc.b  4,  1,$F8,$F5,$F4,  1

CollisionSwitcher_FinishTurn:
		btst	d6,switch_riders(a0)
		beq.s	.return
		eori.b	#1,obStatus(a1)
		move.w	obSubtype(a0),d0
		btst	#2,d0
		bne.s	.vertical
		; A two-path door connects its two sides even on a backwards
		; approach. Choose the exit whose configured path differs from
		; the rider's. A same-path door can still change just priority.
		move.w	d0,d1
		lsr.w	#1,d1
		eor.w	d0,d1
		btst	#3,d1
		beq.s	.facing
		move.b	obTopSolidBit(a1),d1
		lsl.b	#2,d1			; path bit 1 into the right-side bit
		eor.b	d0,d1
		btst	#3,d1
		sne	d1
		bra.w	CollisionSwitcher_ApplySide
.facing:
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
		tst.l	code(a1)
		beq.s	.return
		cmpi.b	#PathSwitch_Hold,obControl(a1)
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
		move.b	switch_rail_phase(a1),d0
		add.b	switch_phase(a0),d0
		move.w	#$80,obPriority(a1)
		tst.b	d0
		bmi.s	.front
		move.w	#$300,obPriority(a1)
.front:
		jsr	(CalcSine).w
		; Fixed 24-pixel orbit, including the very first idle frame.
		; 24 * cos / 256 = 3 * cos / 32, signed and within a word.
		move.w	d1,d0
		add.w	d1,d1
		add.w	d0,d1
		asr.w	#5,d1
		add.w	obX(a0),d1
		move.w	d1,obX(a1)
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
CollisionSwitcher_End:
