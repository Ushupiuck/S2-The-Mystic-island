; ---------------------------------------------------------------------------
; Object 14 - springs
; ---------------------------------------------------------------------------
Ani_obj41:	dc.w byte_E978-Ani_obj41
		dc.w byte_E97B-Ani_obj41
		dc.w byte_E987-Ani_obj41
		dc.w byte_E98A-Ani_obj41
		dc.w byte_E996-Ani_obj41
		dc.w byte_E999-Ani_obj41
byte_E978:	dc.b  $F,  0,afEnd
byte_E97B:	dc.b   0,  1,  0,  0,  2,  2,  2,  2
		dc.b   2,  2,afChange,  0
byte_E987:	dc.b  $F,  3,afEnd
byte_E98A:	dc.b   0,  4,  3,  3,  5,  5,  5,  5
		dc.b   5,  5,afChange,  2
byte_E996:	dc.b  $F,  6,afEnd
byte_E999:	dc.b   0,  7,  6,  6,  8,  8,  8,  8
		dc.b   8,  8,afChange,  4
		even

Ani_MovSpring:	dc.w	.frame1-Ani_MovSpring
.frame1:	dc.b	8,0,1,afEnd
		even
; ============================================================================
; Manager entry draws on the initialization frame.
Springs:	pea	Springs_Draw(pc)
		moveq	#$70,d0
		and.w	obSubtype(a0),d0
		move.b	obStatus(a0),d2	; explicit placement flips
		bsr.w	Springs_GetConfig
		move.l	(a2)+,code(a0)
		move.b	(a2)+,obAnim(a0)
		move.b	(a2)+,obRoutine(a0)
		move.w	(a2),obFrame(a0)
Spring_baseVelocity = objoff_34	; signed word (straight), signed X/Y long (diagonal)
Spring_tangentLimit = objoff_3A	; diagonal projection saturation magnitude
Spring_sfxTimer = objoff_38	; per-spring sound cooldown (frames)
Springs_Init_Common:
		clr.b	Spring_sfxTimer(a0)
		move.l	#Map_obj41,obMap(a0)
		btst	#1,obSubtype+1(a0)
		beq.s	.mappingReady
		move.l	#Map_obj41a,obMap(a0)
.mappingReady:
		move.w	#(Map_obj41_height<<8)|Map_obj41_width,height_pixels(a0)	; height & width
		move.l	#($200<<16)|make_art_tile(ArtTile_Springs,0,0),obPriority(a0)	; priority & art
		ori.b	#4,obRender(a0)
		moveq	#2,d0
		and.w	obSubtype(a0),d0	; color word offset (0/2)
		moveq	#0,d2
		move.b	obStatus(a0),d2
		cmpi.b	#8,obRoutine(a0)
		bhs.s	.diagonal
		add.w	d0,d0			; straight color offset (0/4)
		cmpi.b	#4,obRoutine(a0)
		beq.s	.horizontal
		andi.w	#2,d2			; vertical: Y-flip selects positive
		bra.s	.straight
.horizontal:
		andi.w	#1,d2
		eori.w	#1,d2			; horizontal: X-flip selects negative
		add.w	d2,d2
.straight:
		add.w	d2,d0
		move.w	Springs_Strengths_Straight(pc,d0.w),Spring_baseVelocity(a0)
		rts
.diagonal:
		move.w	Springs_TangentLimits(pc,d0.w),Spring_tangentLimit(a0)
		lsl.w	#3,d0			; diagonal color offset (0/16)
		andi.w	#3,d2
		lsl.w	#2,d2			; X/Y flip selects one of four vectors
		add.w	d2,d0
		move.l	Springs_Strengths_Diagonal(pc,d0.w),Spring_baseVelocity(a0)
		rts
; ============================================================================
; Precomputed signed impulses; never negate a base velocity at contact.
Springs_Strengths_Straight:
		dc.w -$1000,$1000,-$A00,$A00
Springs_Strengths_Diagonal:
		; red: normal, X, Y, XY
		dc.w $B40,-$B40,-$B40,-$B40,$B40,$B40,-$B40,$B40
		; yellow: normal, X, Y, XY
		dc.w $740,-$740,-$740,-$740,$740,$740,-$740,$740
Springs_TangentLimits:
		dc.w $7FFF-$B40,$7FFF-$740
; ===========================================================================
; Platform mounts are parent-driven. Their manager turn only validates
; ownership; the parent initializes or runs the vertical spring once.
Springs_MountedBehavior:
		tst.b	obRoutine(a0)
		bne.w	Springs_Up
		move.b	#2,obRoutine(a0)
		pea	Springs_Draw(pc)
		bra.w	Springs_Init_Common
; ============================================================================
; d0.w = subtype & $70, d2.b = placement flips; a2 = config. Preserve d1/a1.
; $20/$40 are internal slots, selected only by the placement Y-flip.
Springs_GetConfig:
		cmpi.b	#$10,d0
		beq.s	.valid
		cmpi.b	#$30,d0
		beq.s	.diagonal
		moveq	#0,d0		; vertical (including undefined orientations)
		btst	#1,d2
		beq.s	.valid
		moveq	#$20,d0
		bra.s	.valid
.diagonal:
		btst	#1,d2
		beq.s	.valid
		moveq	#$40,d0
.valid:
		lsr.w	#1,d0		; orientation nibble -> eight-byte record
		lea	Springs_Config(pc,d0.w),a2
		rts
; ===========================================================================
; Manager entry, animation byte, orientation byte, mapping frame word.
Springs_Config:	dc.l Springs_Up
		dc.b 0,2
		dc.w 0
		dc.l Springs_Horizontal
		dc.b 2,4
		dc.w 3
		dc.l Springs_Down
		dc.b 0,6
		dc.w 0
		dc.l Springs_DiagonallyUp
		dc.b 4,8
		dc.w 6
		dc.l Springs_DiagonallyDown
		dc.b 4,$A
		dc.w 6
; ===========================================================================
; loc_E302:
Springs_Up:
		moveq	#0,d1
		move.b	obActWid(a0),d1
		moveq	#9,d3
		move.w	obX(a0),d4
		lea	.actor(pc),a5
		bra.w	Springs_TestFaceBoth
.actor:
		jsr	(PlatformObject_SingleCharacter).l
		btst	d6,obStatus(a0)
		bne.s	.launch
		rts
.launch:
		jsr	(ReleaseObjectRider).l
		bsr.w	Player_ResetForLaunch
		move.w	obYSub(a0),obYSub(a1)
		move.w	#$100,obAnim(a0)
		addq.w	#8,obY(a1)
		move.w	Spring_baseVelocity(a0),obVelY(a1)
		bset	#1,obStatus(a1)
		bclr	#3,obStatus(a1)
		move.b	#$10,obAnim(a1)
		move.b	#2,obRoutine(a1)
		move.b	obSubtype+1(a0),d0
		moveq	#$D,d4
		and.b	d0,d4
		bne.s	Springs_LaunchSpecial

Springs_PlaySound:
		tst.b	Spring_sfxTimer(a0)
		bne.s	.return
		move.b	#8,Spring_sfxTimer(a0)
		move.w	#SndID_Spring,d0
		jmp	(PlaySound_Special).l
.return:	rts
; End of function Springs_Up
; ===========================================================================

Springs_LaunchSpecial:
		btst	#0,d0
		beq.s	Springs_FinishLaunch
		moveq	#1,d4
		move.w	d4,obInertia(a1)
		move.b	d4,flip_angle(a1)
		clr.b	obAnim(a1)
		moveq	#$50,d4
		and.b	d0,d4
		beq.s	.vertical
		move.w	#$0108,flips_remaining(a1)
		btst	#1,d0
		bne.s	.facing
		addq.b	#2,flips_remaining(a1)
		bra.s	.facing

.vertical:
		move.w	#$0004,flips_remaining(a1)
		btst	#1,d0
		bne.s	.facing
		addq.b	#1,flips_remaining(a1)

.facing:
		btst	#0,obStatus(a1)
		beq.s	Springs_FinishLaunch
		neg.b	flip_angle(a1)
		neg.w	obInertia(a1)
; ===========================================================================
Springs_FinishLaunch:
		andi.b	#$C,d0
		beq.w	Springs_PlaySound
		subq.b	#4,d0
		beq.s	.primary
		subq.b	#4,d0
		bne.w	Springs_PlaySound
		move.w	#$0E0F,obTopSolidBit(a1)
		bra.w	Springs_PlaySound

.primary:
		move.w	#$0C0D,obTopSolidBit(a1)
		bra.w	Springs_PlaySound
; ===========================================================================
Springs_Horizontal:
		moveq	#19,d1
		moveq	#15,d2
		moveq	#16,d3
		move.w	obX(a0),d4
		lea	Springs_HorizontalActor(pc),a5
		bsr.w	Springs_TestBothGuarded
Springs_AnimateAndDraw:
		tst.b	Spring_sfxTimer(a0)
		beq.s	.animate
		subq.b	#1,Spring_sfxTimer(a0)
.animate:	lea	Ani_obj41(pc),a1
		jsr	(AnimateSprite).l
Springs_Draw:
		out_of_range2	PlatformMount_CullChild
		bra.w	DisplaySprite
; Horizontal spring's solid-contact callback.
Springs_HorizontalActor:
		jsr	(SolidObject_Always_SingleCharacter).l
		subq.w	#1,d4 ; S3&K side-contact result, including airborne actors
		bne.s	.return
		move.b	obStatus(a0),d1
		move.w	obX(a0),d0
		cmp.w	obX(a1),d0
		scc	d0
		eor.b	d0,d1
		lsr.b	#1,d1
		bcc.s	sub_E474
.return:	rts

sub_E474:
		bsr.w	Player_ResetForLaunch
		move.w	#$300,obAnim(a0)
		move.w	Spring_baseVelocity(a0),obVelX(a1)
		addq.w	#8,obX(a1)
		bset	#0,obStatus(a1)
		btst	#0,obStatus(a0)
		bne.s	loc_E4A2
		bclr	#0,obStatus(a1)
		subi.w	#$10,obX(a1)

loc_E4A2:
		move.b	#$F,move_lock(a1)
		move.w	obVelX(a1),obInertia(a1)
		btst	#2,obStatus(a1)
		bne.s	loc_E4BC
		cmpi.b	#AniIDSonAni_Roll2,obAnim(a1)	; Preserve walk/run/jump/roll animations.
		bls.s	loc_E4BC
		clr.b	obAnim(a1)

loc_E4BC:
		move.b	obSubtype+1(a0),d0
		andi.b	#$9F,obStatus(a0)
		bclr	#status.player.pushing,obStatus(a1)
		moveq	#$D,d4
		and.b	d0,d4
		beq.w	Springs_PlaySound
		bra.w	Springs_LaunchSpecial


; ============================================================================
; loc_E606:
Springs_Down:
		lea	.actor(pc),a5
		bra.w	Springs_TestUndersideBoth
.actor:
		; The backing plate remains an ordinary one-way platform.
		moveq	#0,d1
		move.b	obActWid(a0),d1
		moveq	#9,d3
		move.w	obX(a0),d4
		jsr	(PlatformObject_SingleCharacter).l
		btst	d6,obStatus(a0)
		bne.s	.return		; landed or standing safely on top
		moveq	#0,d1
		move.b	obActWid(a0),d1
		move.l	obX(a1),d0
		sub.l	obX(a0),d0
		swap	d0
		add.w	d1,d0
		add.w	d1,d1
		cmp.w	d1,d0
		bcc.s	.return
		move.w	obY(a0),d0
		addq.w	#8,d0
		bsr.w	Springs_CheckUnderside
		bcs.s	sub_E64E
.return:	rts
sub_E64E:
		bsr.w	Player_ResetForLaunch
		move.w	#$100,obAnim(a0)
		subq.w	#8,obY(a1)
		move.w	Spring_baseVelocity(a0),obVelY(a1)
		move.b	obSubtype+1(a0),d0
		bset	#status.player.in_air,obStatus(a1)
		bclr	#status.player.on_object,obStatus(a1)
		move.b	#2,obRoutine(a1)
		moveq	#$D,d4
		and.b	d0,d4
		beq.w	Springs_PlaySound
		bra.w	Springs_LaunchSpecial

; ===========================================================================
; loc_E6F2:
Springs_DiagonallyUp:
		moveq	#27,d1
		move.w	obX(a0),d4
		lea	.actor(pc),a5
		bra.w	Springs_TestFaceBoth
.actor:
		move.l	obVelX(a1),-(sp)
		lea	Springs_SlopeData_DiagUp(pc),a2
		jsr	(SlopedPlatform_SingleCharacter).l
		btst	d6,obStatus(a0)
		beq.s	sub_E73E.return

sub_E73E:
		move.w	obX(a0),d0
		btst	#0,obStatus(a0)
		bne.s	loc_E754
		subq.w	#4,d0
		cmp.w	obX(a1),d0
		bcs.s	loc_E762
.return:
		addq.l	#4,sp
		rts
; ===========================================================================

loc_E754:
		addq.w	#4,d0
		cmp.w	obX(a1),d0
		bcs.s	sub_E73E.return
; ===========================================================================

loc_E762:
		jsr	(ReleaseObjectRider).l
		bsr.w	Player_ResetForLaunch
		move.w	obYSub(a0),obYSub(a1)
		addq.w	#6,obY(a1)
		move.b	#$10,obAnim(a1)

Springs_DiagonalLaunch:
		move.l	Spring_baseVelocity(a0),d0
		move.w	#$500,obAnim(a0)
		addq.w	#6,obX(a1)
		bset	#0,obStatus(a1)
		btst	#0,obStatus(a0)
		bne.s	.velocity
		bclr	#0,obStatus(a1)
		subi.w	#$C,obX(a1)
.velocity:	movem.w	(sp)+,d1-d2
		move.l	d0,d4
		swap	d4
		eor.w	d0,d4
		bmi.s	.opposite
		sub.l	d2,d1
		bra.s	.project

.opposite:	add.l	d2,d1
.project:	asr.l	#1,d1
		move.w	Spring_tangentLimit(a0),d2	; Precomputed signed 8.8 saturation limit.
		cmp.w	d2,d1
		ble.s	.check_min
		move.w	d2,d1
		bra.s	.apply

.check_min:	neg.w	d2
		cmp.w	d2,d1
		bge.s	.apply
		move.w	d2,d1
.apply:		swap	d0
		add.w	d1,d0
		swap	d0
		tst.w	d4
		bmi.s	.apply_y
		neg.w	d1
.apply_y:	add.w	d1,d0
		move.l	d0,obVelX(a1)
		bset	#status.player.in_air,obStatus(a1)
		bclr	#status.player.on_object,obStatus(a1)
		move.b	#2,obRoutine(a1)
		move.b	obSubtype+1(a0),d0
		moveq	#$D,d4
		and.b	d0,d4
		beq.w	Springs_PlaySound
		bra.w	Springs_LaunchSpecial
; ===========================================================================
; loc_E828:
Springs_DiagonallyDown:
		lea	.actor(pc),a5
		bra.w	Springs_TestUndersideBoth
.actor:
		bsr.w	Springs_DiagDownTop
		btst	d6,obStatus(a0)
		bne.s	.return		; standing on the passive backing plate
		moveq	#27,d1
		move.l	obX(a1),d0
		sub.l	obX(a0),d0
		swap	d0
		add.w	d1,d0
		add.w	d1,d1
		cmp.w	d1,d0
		bcc.s	.return
		btst	#0,obRender(a0)
		beq.s	.sample
		not.w	d0
		add.w	d1,d0
.sample:
		lsr.w	#1,d0
		lea	Springs_SlopeData_DiagDown(pc),a2
		move.b	(a2,d0.w),d2
		ext.w	d2
		move.w	obY(a0),d0
		addq.w	#4,d0			; ceiling surface from the slope's authored origin
		sub.w	d2,d0
		bsr.w	Springs_CheckUnderside
		bcs.s	sub_E870
.return:	rts

sub_E870:
		move.l	obVelX(a1),-(sp)
		bsr.w	Player_ResetForLaunch
		subq.w	#6,obY(a1)
		bra.w	Springs_DiagonalLaunch
; ===========================================================================
; The mirrored diagonal support sprite is 16x16 at X=-20..-5 (or
; +4..+19 when X-flipped), with its upper surface at Y=-16.
; Test only that backing plate; the protruding spring face is not a platform.
; Keep the actual object origin intact for rider ownership and movement.
Springs_DiagDownTop:
		move.w	obX(a1),d0
		sub.w	obX(a0),d0
		btst	#0,obStatus(a0)
		bne.s	.flipped
		addi.w	#20,d0
		bra.s	.range
.flipped:
		subq.w	#4,d0
.range:
		cmpi.w	#16,d0
		bhs.s	.release
		btst	d6,obStatus(a0)
		beq.s	.land
		btst	#status.player.in_air,obStatus(a1)
		bne.s	.release
		move.w	obX(a0),d2
		moveq	#16,d3
		jmp	(MvSonicOnPtfm).l
.land:
		tst.w	obVelY(a1)
		bmi.s	.return
		move.w	obY(a0),d0
		subi.w	#16,d0
		jmp	(PlatformObject_ChkYRange).l
.release:
		jmp	(ReleaseObjectRider).l
.return:	rts
; ===========================================================================
; d0.w is the ceiling surface. Mirror the platform's 4px approach allowance
; and 12px penetration allowance around it. Adjust Y only on a cap contact.
Springs_CheckUnderside:
		tst.w	obVelY(a1)
		bgt.s	.return
		moveq	#0,d1
		move.b	obHeight(a1),d1
		add.w	d1,d0
		; Cheap integer broad-phase rejection
		move.w	obY(a1),d2
		sub.w	d0,d2
		addi.w	#12,d2
		cmpi.w	#16,d2
		bhi.s	.return
		; Construct the exact 16.16 contact position
		swap	d0
		move.w	obYSub(a0),d0
		; Full-precision contact window
		move.l	obY(a1),d2
		sub.l	d0,d2
		addi.l	#$000C0000,d2
		cmpi.l	#$00100000,d2
		bhi.s	.return
		jsr	(Player_CanInteract).l
		bcc.s	.return
		move.l	d0,obY(a1)
		cmpi.l	#$00100001,d2
.return:	rts
; ===========================================================================
; Underside callbacks initialize their own geometry.
; Only the callback address must survive the primary actor.
; Face/underside entries push the shared animation continuation once;
; both early exits and the final actor's RTS reach it.
Springs_TestUndersideBoth:
		pea	Springs_AnimateAndDraw(pc)
		tst.w	(Debug_placement_mode).w
		bne.s	Springs_CheckUnderside.return
		tst.b	(f_playerctrl).w
		bmi.s	Springs_CheckUnderside.return

		lea	(v_player).w,a1
		moveq	#3,d6
		tst.l	code(a1)
		beq.s	Springs_TestBoth.secondary
		move.l	a5,-(sp)
		bsr.s	Springs_TestActor
		movea.l	(sp)+,a5
		bra.s	Springs_TestBoth.secondary
; ===========================================================================
; Face contacts bypass the full-solid wall and crushing paths.
Springs_TestFaceBoth:
		pea	Springs_AnimateAndDraw(pc)
; Other object types call this entry without installing a spring continuation.
Springs_TestBothGuarded:
		tst.w	(Debug_placement_mode).w
		bne.s	Springs_CheckUnderside.return
		tst.b	(f_playerctrl).w
		bmi.s	Springs_CheckUnderside.return
; ===========================================================================
; Input d1-d4 is shared; a5 names one direction's actor callback.
Springs_TestBoth:
		lea	(v_player).w,a1
		moveq	#3,d6
		tst.l	code(a1)
		beq.s	.secondary
		movem.w	d1-d4,-(sp)
		move.l	a5,-(sp)
		bsr.s	Springs_TestActor
		movea.l	(sp)+,a5
		movem.w	(sp)+,d1-d4
.secondary:
		lea	(v_player2).w,a1
		tst.l	code(a1)
		beq.s	Springs_CheckUnderside.return
		moveq	#4,d6
; Match the input path before any collision or launch mutates the actor.
; A rejected actor also loses stale support/pushing state owned by this spring.
Springs_TestActor:
		btst	#4,obSubtype(a0)	; ordinary unfiltered springs skip the call
		beq.s	.match
		jsr	(Object_MatchesPath).l
		beq.s	.match
		jmp	(SolidObject_IgnoreActor).l
.match:		jmp	(a5)
; ===========================================================================
; Cancel incompatible movement abilities and release any active player grip.
; Input: a1 = launched player
; Clobbers: d0, CCR
; ===========================================================================

Player_ResetForLaunch:
		moveq	#0,d0
		move.b	d0,jumping(a1)
		move.b	d0,spindash_flag(a1)
		move.w	d0,spindash_counter(a1)
		move.b	d0,double_jump_flag(a1)
		move.b	d0,player_air_follow(a1)
		bclr	#status.player.rolljumping,obStatus(a1)

		tst.b	(Tails_CarryingPlayer_flag).w
		beq.s	.return
		jsr	(Tails_ReleaseCarry).l
		move.b	#$3C,(Tails_Carry_RegrabDelay).w
.return:	rts
; ===========================================================================
; byte_E934:
Springs_SlopeData_DiagUp:
		dc.b $10,$10,$10,$10
		dc.b $10,$10,$10,$10
		dc.b $10,$10,$10,$10
		dc.b  $E, $C, $A,  8
		dc.b   6,  4,  2,  0
		dc.b $FE,$FC,$FC,$FC
		dc.b $FC,$FC,$FC,$FC
		even

; byte_E950:
Springs_SlopeData_DiagDown:
		dc.b $F4,$F0,$F0,$F0
		dc.b $F0,$F0,$F0,$F0
		dc.b $F0,$F0,$F0,$F0
		dc.b $F2,$F4,$F6,$F8
		dc.b $FA,$FC,$FE,  0
		dc.b   2,  4,  4,  4
		dc.b   4,  4,  4,  4
		even
; ----------------------------------------------------------------------------
