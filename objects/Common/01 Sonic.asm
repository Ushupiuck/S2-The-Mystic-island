; ===========================================================================
; ---------------------------------------------------------------------------
; Object 01 - Sonic and Knuckles
; Normal-player behavior follows S3&K, adapted to this engine's SST and art.
; Knuckles movement from the consolidated S3&K / KiS2 reference.
; Both retain unrestricted rolling-jump air control.
; ---------------------------------------------------------------------------

Obj01:
		clr.b	player_unfolding(a0)
		clr.b	conveyor_applied(a0)
		tst.w	(Debug_placement_mode).w	; is debug mode being used?
		beq.s	.check_entry
		jmp	(DebugMode).l
.check_entry:
		tst.b	(Debug_mode_flag).w
		beq.s	Obj01_Normal
		tst.b	(f_lockctrl).w
		bmi.s	Obj01_Normal			; drowning / Game/Time Over owns input; other deaths allow Debug
		tst.b	obRoutine(a0)			; initialize the character before allowing Debug
		beq.s	Obj01_Normal
		btst	#bitB,(v_jpadpress1).w
		beq.s	Obj01_Normal
		jmp	(Debug_Begin).l		; available while normal, hurt or dying
; ===========================================================================

Obj01_Normal:
		cmpi.b	#2,obRoutine(a0)		; ordinary updates skip the lifecycle table
		beq.w	Obj01_Control
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	Obj01_Index(pc,d0.w),d1
		jmp	Obj01_Index(pc,d1.w)
; ===========================================================================
Obj01_Index:
		dc.w Obj01_Init-Obj01_Index		; 0
		dc.w Obj01_Control-Obj01_Index		; 2
		dc.w Obj01_Hurt-Obj01_Index		; 4
		dc.w Obj01_Dead-Obj01_Index		; 6
; ===========================================================================
; The rotating stage shares these mappings and bounds but owns its art.
Obj01_SetCharacter:
		cmpi.w	#PlayerMode_TailsAndTails,(Player_mode).w
		beq.s	.sonic
		cmpi.w	#PlayerMode_Knuckles,(Player_mode).w
		bhs.s	.knuckles
.sonic:
		clr.b	character_id(a0)
		move.l	#Map_Sonic,obMap(a0)
		move.b	#Map_Sonic_height,height_pixels(a0)
		move.b	#sprite_bound($18,Map_Sonic_width),obActWid(a0)
		rts
.knuckles:
		move.b	#CharacterID_Knuckles,character_id(a0)
		move.l	#Map_Knuckles,obMap(a0)
		move.b	#Map_Knuckles_height,height_pixels(a0)
		move.b	#sprite_bound($18,Map_Knuckles_width),obActWid(a0)
		rts

Obj01_Init:
		addq.b	#2,obRoutine(a0)		; => Obj01_Control
		move.w	#sonic_height<<8|sonic_width,obHeight(a0)
		move.w	obHeight(a0),default_y_radius(a0)
		bsr.s	Obj01_SetCharacter
		move.w	#$100,obPriority(a0)
		move.b	#4,obRender(a0)
		move.w	#Player_DefaultTopSpeed,(Sonic_top_speed).w
		move.w	#Player_DefaultAcceleration,(Sonic_acceleration).w
		move.w	#Player_DefaultDeceleration,(Sonic_deceleration).w
		tst.b	(v_lastlamp).w
		bne.s	Obj01_Init_Continued
		; only happens when not starting at a checkpoint:
		move.w	#make_art_tile(ArtTile_Sonic,0,0),obGfx(a0)
		move.b	#$C,obTopSolidBit(a0)
		move.b	#$D,obLRBSolidBit(a0)
		jsr	(TimeWarp_SetPath).l
		move.w	obX(a0),(v_lamp_xpos).w
		move.w	obY(a0),(v_lamp_ypos).w
		move.w	obGfx(a0),(v_lamp_mainchar).w
		move.w	obTopSolidBit(a0),(v_lamp_solid).w

Obj01_Init_Continued:
		jsr	(Player_RestoreSize).l
		bsr.w	CreatePlayerDust
		clr.b	flips_remaining(a0)
		move.b	#4,flip_speed(a0)		; flip_speed
		clr.b	(Super_Sonic_flag).w
		move.w	#30,(v_air).w			; v_air(a0)
		subi.w	#$20,obX(a0)
		addq.w	#4,obY(a0)
		bsr.w	Sonic_ResetPositionHistory
		addi.w	#$20,obX(a0)
		subq.w	#4,obY(a0)

; ---------------------------------------------------------------------------
; Normal state for Sonic and Knuckles
; ---------------------------------------------------------------------------

Obj01_Control:
loc_FAB0:
		tst.b	(f_lockctrl).w			; are controls locked?
		bne.s	loc_FABC			; if yes, branch
		move.w	(v_jpadhold1).w,(v_jpadholdlogical).w	; copy new held buttons, to enable joypad

loc_FABC:
		move.b	(v_jpadholdlogical).w,d6
		jsr	(WindTunnel_Player).l
		tst.b	d0
		bne.s	Obj01_ControlsLock
		btst	#0,obControl(a0)
		bne.s	Obj01_ControlsLock
		btst	#0,(f_playerctrl).w		; is Sonic interacting with another object that holds him in place or controls his movement somehow?
		bne.s	Obj01_ControlsLock		; if yes, branch to skip Sonic's control
		moveq	#6,d0
		and.b	obStatus(a0),d0		; airborne and rolling state bits
		move.w	Obj01_Modes(pc,d0.w),d1
		jsr	Obj01_Modes(pc,d1.w)
		bra.s	Obj01_AfterMovement

; secondary states under state Obj01_Control
Obj01_Modes:	dc.w Obj01_MdNormal_Checks-Obj01_Modes
		dc.w Obj01_MdAir-Obj01_Modes
		dc.w Obj01_MdRoll-Obj01_Modes
		dc.w Obj01_MdJump-Obj01_Modes

Obj01_ControlsLock:
		; A tunnel, lift or other controller may take over in mid-climb.
		tst.b	character_id(a0)
		beq.s	Obj01_AfterMovement
		tst.b	knuckles_glide_flag(a0)
		beq.s	Obj01_AfterMovement
		clr.b	knuckles_glide_flag(a0)
		cmpi.b	#KnucklesAni_Glide,obAnim(a0)
		bne.s	Obj01_AfterMovement
		move.b	#AniIDSonAni_Walk,obAnim(a0)
Obj01_AfterMovement:
		tst.w	(Camera_Min_Y_pos).w
		bpl.s	.no_wrap
		andi.w	#Level_YWrapMask,obY(a0)
.no_wrap:
		bsr.s	Sonic_Display
		bsr.w	Sonic_RecordPos
		bsr.w	Sonic_Water
		move.b	(Primary_Angle).w,next_tilt(a0)
		move.b	(Secondary_Angle).w,tilt(a0)
		btst	#0,(f_wtunnelmode).w
		beq.s	loc_FAFE
		tst.b	obAnim(a0)
		bne.s	loc_FAFE
		move.b	obPrevAni(a0),obAnim(a0)

loc_FAFE:
		btst	#1,obControl(a0)
		bne.s	.carried
		bsr.w	Sonic_Animate
		tst.b	(f_playerctrl).w
		bmi.w	LoadSonicDynPLC
		jsr	(TouchResponse).l
		bra.w	LoadSonicDynPLC
.carried:
		jmp	(TouchResponse).l

; ===========================================================================
; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||


Sonic_Display:
		move.b	flashtime(a0),d0
		beq.s	Obj01_Display
		subq.b	#1,flashtime(a0)
		lsr.b	#3,d0
		bhs.s	Obj01_Display.effects
; loc_FB2E:
Obj01_Display:
		jsr	(DisplaySprite).l
.effects:				; flashing skips drawing, but both timers still tick
		moveq	#obStatusSecondary_isInvincible_mask|obStatusSecondary_hasSpeedShoes_mask,d0
		and.b	obStatusSecondary(a0),d0
		beq.s	.return
		bsr.s	Player_ChkInvincibility
		bra.w	Player_ChkSpeedShoes
.return:
		rts
; ---------------------------------------------------------------------------
; End of function Sonic_Display


; ---------------------------------------------------------------------------
; Shared per-player invincibility timer. Keep the music while either player
; remains invincible. Each player owns their status bits and timers.
; ---------------------------------------------------------------------------
Player_ChkInvincibility:
		btst	#obStatusSecondary_isInvincible,obStatusSecondary(a0)
		beq.w	Player_ChkSpeedShoes.return
		tst.b	invtime(a0)
		beq.w	Player_ChkSpeedShoes.return
		moveq	#7,d0			; tick once every 8 level frames
		and.b	(Timer_frames+1).w,d0
		bne.w	Player_ChkSpeedShoes.return
		subq.b	#1,invtime(a0)
		bne.w	Player_ChkSpeedShoes.return
		bclr	#obStatusSecondary_isInvincible,obStatusSecondary(a0)
		move.b	(v_player+obStatusSecondary).w,d0
		or.b	(v_player2+obStatusSecondary).w,d0
		btst	#obStatusSecondary_isInvincible,d0
		bne.s	Player_ChkSpeedShoes.return
		tst.b	(Super_Sonic_flag).w
		bne.s	Player_ChkSpeedShoes.return
		tst.b	(f_lockscreen).w
		bne.s	Player_ChkSpeedShoes.return
		cmpi.w	#12,(v_air).w
		bls.s	Player_ChkSpeedShoes.return
		jsr	(GetLevelMusic).l
		jmp	(PlayMusic).l

; ---------------------------------------------------------------------------
; Per-player speed-shoe timer. Restore this player's movement stats first;
; slow the shared music only after neither player has speed shoes left.
; ---------------------------------------------------------------------------
Player_ChkSpeedShoes:
		btst	#obStatusSecondary_hasSpeedShoes,obStatusSecondary(a0)
		beq.s	.return
		tst.b	shoetime(a0)
		beq.s	.return
		moveq	#7,d0			; tick once every 8 level frames
		and.b	(Timer_frames+1).w,d0
		bne.s	.return
		subq.b	#1,shoetime(a0)
		bne.s	.return
		bclr	#obStatusSecondary_hasSpeedShoes,obStatusSecondary(a0)
		beq.s	.return
		clr.b	shoetime(a0)
		movem.l	a2-a3,-(sp)
		movea.l	a0,a2
		bsr.w	Player_UpdateSpeed
		movem.l	(sp)+,a2-a3
		move.b	(v_player+obStatusSecondary).w,d0
		or.b	(v_player2+obStatusSecondary).w,d0
		btst	#obStatusSecondary_hasSpeedShoes,d0
		bne.s	.return
		moveq	#0,d0
		jmp	(ChangeMusicTempo).l
.return:
		rts

; ---------------------------------------------------------------------------
; Clear only this player's effects on death or when leaving the level.
; Clear the adjacent invtime/shoetime bytes, then end speed shoes below.
; ---------------------------------------------------------------------------
Player_ClearPowerUps:
		clr.b	double_jump_flag(a0)
		andi.b	#~(PlayerShield_AllMask|obStatusSecondary_isInvincible_mask)&$FF,obStatusSecondary(a0)
		clr.w	invtime(a0)
; ---------------------------------------------------------------------------
; End this player's speed shoes and restore their movement stats. Retain
; the faster shared music while their partner still has speed shoes.
; ---------------------------------------------------------------------------
		bclr	#obStatusSecondary_hasSpeedShoes,obStatusSecondary(a0)
		beq.s	Player_ChkSpeedShoes.return
		clr.b	shoetime(a0)
		movem.l	a2-a3,-(sp)
		movea.l	a0,a2
		bsr.w	Player_UpdateSpeed
		movem.l	(sp)+,a2-a3
		move.b	(v_player+obStatusSecondary).w,d0
		or.b	(v_player2+obStatusSecondary).w,d0
		btst	#obStatusSecondary_hasSpeedShoes,d0
		bne.s	Player_ChkSpeedShoes.return
		moveq	#0,d0
		jmp	(ChangeMusicTempo).l

; ---------------------------------------------------------------------------
; a2 is the player. Select the movement bank actually used by that
; character, including Tails in the main slot, and respect water status.
; ---------------------------------------------------------------------------
Player_UpdateSpeed:
		lea	(Sonic_top_speed).w,a3
		cmpa.w	#v_player,a2
		bne.s	.tails
		cmpi.w	#PlayerMode_Tails,(Player_mode).w
		bne.s	.stats_ready
.tails:
		lea	(Tails_top_speed).w,a3
.stats_ready:
		move.w	#Player_DefaultTopSpeed,(a3)
		move.w	#Player_DefaultAcceleration,PlayerSpeed_AccelerationOffset(a3)
		move.w	#Player_DefaultDeceleration,PlayerSpeed_DecelerationOffset(a3)
		btst	#obStatusSecondary_hasSpeedShoes,obStatusSecondary(a2)
		beq.s	.water
		move.w	#Player_ShoesTopSpeed,(a3)
		move.w	#Player_ShoesAcceleration,PlayerSpeed_AccelerationOffset(a3)
.water:
		btst	#status.player.underwater,obStatus(a2)
		beq.s	.return
		lsr.w	(a3)
		lsr.w	PlayerSpeed_AccelerationOffset(a3)
		lsr.w	PlayerSpeed_DecelerationOffset(a3)
.return:
		rts

; ---------------------------------------------------------------------------
; Subroutine to record Sonic's previous positions for invincibility stars
; and input/status flags for Tails' AI to follow
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; loc_FBB2: CopySonicMovesForTails:
; S3&K initializes the complete position and input history directly.
; Keep writes inside the two buffers; RecordPos advances a1 and the index.
Sonic_ResetPositionHistory:
		lea	(Sonic_Pos_Record_Buf).w,a1
		lea	(Sonic_Stat_Record_Buf).w,a2
		move.w	#bytesToLcnt(Sonic_Pos_Record_Buf_End-Sonic_Pos_Record_Buf),d0
.loop:
		move.w	obX(a0),(a1)+
		move.w	obY(a0),(a1)+
		clr.l	(a2)+
		dbf	d0,.loop
		clr.w	(Sonic_Pos_Record_Index).w
		rts

Sonic_RecordPos:
		cmpa.w	#v_player,a0
		bne.s	.return
		move.w	(Sonic_Pos_Record_Index).w,d0
		lea	(Sonic_Pos_Record_Buf).w,a1
		lea	(a1,d0.w),a1
		move.w	obX(a0),(a1)+
		move.w	obY(a0),(a1)+
		addq.b	#4,(Sonic_Pos_Record_Index+1).w
		lea	Sonic_Stat_Record_Buf-Sonic_Pos_Record_Buf-4(a1),a1	; same history slot
		move.w	(v_jpadholdlogical).w,(a1)+
		move.b	obStatus(a0),(a1)+
		move.b	obGfx(a0),(a1)+
.return:	rts
; End of function Sonic_RecordPos

; ===========================================================================
; ---------------------------------------------------------------------------
; Subroutine for Sonic when he's underwater
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; loc_FC06:
Sonic_Water:
		tst.b	(Water_flag).w
		beq.s	Sonic_RecordPos.return
		move.w	(v_waterpos1).w,d0
		cmp.w	obY(a0),d0			; is Sonic above water?
		bge.s	Obj01_OutWater			; if yes, branch

		bset	#status.player.underwater,obStatus(a0)
		bne.s	Sonic_RecordPos.return		; if already underwater, branch

		bsr.w	ResumeMusic
		move.l	#MouthBubbles,(v_sonicbubbles).w		; load Sonic's breathing bubbles
		move.w	#$81,(v_sonicbubbles+obSubtype).w
		movea.l	a0,a2
		bsr.w	Player_UpdateSpeed
		tst.b	obControl(a0)
		bne.s	Sonic_RecordPos.return
		tst.b	(f_playerctrl).w		; leave externally controlled velocity alone
		bne.s	Sonic_RecordPos.return
		asr	obVelX(a0)
		asr	obVelY(a0)			; memory oprands can only be shifted one at a time
		asr	obVelY(a0)
		beq.s	Sonic_RecordPos.return
		jsr	(SpawnPlayerSplash).l		; separate splash owned by this player
		move.w	#SndID_Splash,d0			; splash sound
		jmp	(PlaySound_Special).l
; ---------------------------------------------------------------------------
; Obj01_NotInWater:
Obj01_OutWater:
		bclr	#status.player.underwater,obStatus(a0)
		beq.s	Sonic_RecordPos.return		; if already unset, branch

		bsr.w	ResumeMusic
		movea.l	a0,a2
		bsr.w	Player_UpdateSpeed
		cmpi.b	#4,obRoutine(a0)		; hurt recoil does not receive the exit boost
		beq.s	.checksplash
		tst.b	obControl(a0)
		bne.s	.checksplash
		tst.b	(f_playerctrl).w
		bne.s	.checksplash
		cmpi.w	#-Sonic_JumpReleaseSpeed,obVelY(a0)
		blt.s	.checksplash		; preserve faster springs and launches
		asl	obVelY(a0)
.checksplash:
		cmpi.b	#AniIDSonAni_Blank,obAnim(a0)
		beq.w	Sonic_RecordPos.return
		tst.w	obVelY(a0)
		beq.w	Sonic_RecordPos.return
		jsr	(SpawnPlayerSplash).l		; separate splash owned by this player
		cmpi.w	#-Sonic_WaterExitSpeedLimit,obVelY(a0)
		bgt.s	loc_FC98
		move.w	#-Sonic_WaterExitSpeedLimit,obVelY(a0)

loc_FC98:
		move.w	#SndID_Splash,d0			; splash sound
		jmp	(PlaySound_Special).l
; End of function Sonic_Water

; ===========================================================================
; ---------------------------------------------------------------------------
; Start of subroutine Obj01_MdNormal
; Called if Sonic is neither airborne nor rolling this frame
; ---------------------------------------------------------------------------
; loc_1A26E:
Obj01_MdNormal_Checks:
		tst.b	character_id(a0)
		bne.s	Obj01_MdNormal		; Knuckles can move directly out of his wait
		; If Sonic has been waiting for a while, and is tapping his foot
		; impatiently, then make him blink once the player starts moving
		; again. Likewise, if he's been waiting for so long that he's laying
		; down, then make him play an animation of standing up.
		move.b	(v_jpadpresslogical).w,d0
		andi.b	#button_B_mask|button_C_mask|button_A_mask,d0
		bne.s	Obj01_MdNormal
		move.b	obAnim(a0),d0
		cmpi.b	#AniIDSonAni_Blink,d0
		beq.s	Obj01_MdNormal_Skip
		cmpi.b	#AniIDSonAni_GetUp,d0
		beq.s	Obj01_MdNormal_Skip
		cmpi.b	#AniIDSonAni_Wait,d0
		bne.s	Obj01_MdNormal
		cmpi.b	#$1E,obAniFrame(a0)
		blo.s	Obj01_MdNormal
		move.b	(v_jpadholdlogical).w,d0
		andi.b	#button_up_mask|button_down_mask|button_left_mask|button_right_mask|button_B_mask|button_C_mask|button_A_mask,d0
		beq.s	Obj01_MdNormal_Skip
		move.b	#AniIDSonAni_Blink,obAnim(a0)
		cmpi.b	#$AC,obAniFrame(a0)
		blo.s	Obj01_MdNormal_Skip
		move.b	#AniIDSonAni_GetUp,obAnim(a0)
		bra.s	Obj01_MdNormal_Skip
; ---------------------------------------------------------------------------

Obj01_MdNormal:
		bsr.w	Sonic_CheckSpindash
		move.b	obHeight(a0),d0		; a spring can replace the animation
		cmp.b	default_y_radius(a0),d0
		beq.s	.jump
		move.b	(v_jpadholdlogical).w,d0
		bsr.w	Player_KeepDuckUnderRoof
		bmi.s	Obj01_MdNormal_Skip
.jump:
		bsr.w	Sonic_Jump
		bsr.w	Sonic_SlopeResist
		bsr.w	Sonic_Move
		move.b	(v_jpadholdlogical).w,d0
		bsr.w	Player_CheckRoll
Obj01_MdNormal_Skip:
		bsr.w	Player_LevelBound
		movem.w	obVelX(a0),d0/d2			; load xy speed
		lsl.l	#8,d0					; shift velocity to line up with the middle 16 bits of the 32-bit position
		lsl.l	#8,d2					; shift velocity to line up with the middle 16 bits of the 32-bit position
		add.l	d0,obX(a0)				; add to x-axis position ; note this affects the subpixel position x_sub(a0) = 2+x_pos(a0)
		add.l	d2,obY(a0)				; add to y-axis position ; note this affects the subpixel position y_sub(a0) = 2+y_pos(a0)
		bsr.w	AnglePos
		bra.w	Sonic_SlopeRepel
; End of subroutine Obj01_MdNormal

; ===========================================================================
; A held jump alone cannot start a glide. Falling from a ledge or spring
; still goes through ordinary air control until the next player jump.
Obj01_MdJump:
		bsr.w	Player_JumpAbility
Obj01_MdAir:
		tst.b	knuckles_glide_flag(a0)
		beq.s	.normal
		tst.b	character_id(a0)
		bne.w	Knuckles_AirMove
.normal:
		bsr.w	Sonic_JumpHeight
		bsr.w	Sonic_JumpDirection
		bsr.w	Player_MoveAndFall
		bsr.w	Sonic_JumpAngle
		bra.w	Sonic_DoLevelCollision
; End of subroutine Obj01_MdAir

; Air steering and the landing callback belong to the character.
Player_MoveAndFall:
		bsr.w	Player_LevelBound
		jsr	(ObjectMoveAndFall).l
		btst	#status.player.underwater,obStatus(a0)
		beq.s	.return
		subi.w	#Player_AirGravity-Player_WaterGravity,obVelY(a0)
.return:	rts

; ===========================================================================
; Start of subroutine Obj01_MdRoll
; Called if Sonic is in a ball, but not airborne (thus, probably rolling)

Obj01_MdRoll:
		tst.b	spindash_flag(a0)		; forced rolls stay under their controller
		bne.s	.forcedroll
		bsr.w	Sonic_Jump
.forcedroll:
		bsr.w	Sonic_RollRepel
		bsr.w	Sonic_RollSpeed
		bsr.w	Player_LevelBound
		movem.w	obVelX(a0),d0/d2			; load xy speed
		lsl.l	#8,d0					; shift velocity to line up with the middle 16 bits of the 32-bit position
		lsl.l	#8,d2					; shift velocity to line up with the middle 16 bits of the 32-bit position
		add.l	d0,obX(a0)				; add to x-axis position ; note this affects the subpixel position x_sub(a0) = 2+x_pos(a0)
		add.l	d2,obY(a0)				; add to y-axis position ; note this affects the subpixel position y_sub(a0) = 2+y_pos(a0)
		bsr.w	AnglePos
		bra.w	Sonic_SlopeRepel
; End of subroutine Obj01_MdRoll



; ---------------------------------------------------------------------------
; Subroutine to make Sonic walk/run
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||


Sonic_Move:
		move.w	(Sonic_top_speed).w,d6
		move.w	(Sonic_acceleration).w,d5
		move.w	(Sonic_deceleration).w,d4
		tst.b	(f_slidemode).w
		bne.w	Sonic_ResetScr_Traction
		btst	#status_secondary.sliding,obStatusSecondary(a0)
		bne.w	Sonic_ResetScr_Traction
		tst.b	move_lock(a0)
		bne.w	Sonic_ResetScr
		btst	#button_left,(v_jpadholdlogical).w
		beq.s	.notleft
		bsr.w	Sonic_MoveLeft
.notleft:
		btst	#button_right,(v_jpadholdlogical).w
		beq.s	.notright
		bsr.w	Sonic_MoveRight
.notright:
		move.b	obAngle(a0),d0
		addi.b	#$20,d0
		andi.b	#$C0,d0
		bne.w	Sonic_ResetScr
		tst.w	obInertia(a0)
		bne.w	Sonic_ResetScr
		bclr	#status.player.pushing,obStatus(a0)
		move.b	#AniIDSonAni_Wait,obAnim(a0)
		btst	#status.player.on_object,obStatus(a0)
		beq.w	Sonic_Balance
		moveq	#0,d0
		move.b	standonobject(a0),d0
		mulu.w	#object_size,d0
		lea	(v_player).w,a1
		lea	(a1,d0.w),a1
		tst.b	obStatus(a1)
		bmi.w	Sonic_LookUp
		moveq	#0,d1
		move.b	obActWid(a1),d1
		move.w	d1,d2
		add.w	d2,d2
		subq.w	#2,d2			; S3&K's two-pixel edge margin
		add.w	obX(a0),d1
		sub.w	obX(a1),d1
		cmpi.w	#2,d1
		blt.s	Sonic_BalanceOnObjLeft
		cmp.w	d2,d1
		bge.s	Sonic_BalanceOnObjRight
		bra.w	Sonic_LookUp

; Face the edge; use the second balance animation farther out.
Sonic_BalanceOnObjRight:
		bclr	#status.player.x_flip,obStatus(a0)
		move.b	#AniIDSonAni_Balance,obAnim(a0)
		addq.w	#6,d2
		cmp.w	d2,d1
		blt.w	Sonic_ResetScr
		move.b	#AniIDSonAni_Balance2,obAnim(a0)
		bra.w	Sonic_ResetScr
Sonic_BalanceOnObjLeft:
		bset	#status.player.x_flip,obStatus(a0)
		move.b	#AniIDSonAni_Balance,obAnim(a0)
		cmpi.w	#-4,d1
		bge.w	Sonic_ResetScr
		move.b	#AniIDSonAni_Balance2,obAnim(a0)
		bra.w	Sonic_ResetScr

Sonic_Balance:
		jsr	(ChkFloorEdge).l
		cmpi.w	#$C,d1
		blt.w	Sonic_LookUp
		cmpi.b	#3,next_tilt(a0)
		bne.s	.leftedge
		bclr	#status.player.x_flip,obStatus(a0)
		move.b	#AniIDSonAni_Balance,obAnim(a0)
		move.w	obX(a0),d3
		subq.w	#6,d3
		bra.s	.probe
.leftedge:
		cmpi.b	#3,tilt(a0)
		bne.s	Sonic_LookUp
		bset	#status.player.x_flip,obStatus(a0)
		move.b	#AniIDSonAni_Balance,obAnim(a0)
		move.w	obX(a0),d3
		addq.w	#6,d3
.probe:
		jsr	(ChkFloorEdge_Part2).l
		cmpi.w	#$C,d1
		blt.w	Sonic_ResetScr
		move.b	#AniIDSonAni_Balance2,obAnim(a0)
		bra.w	Sonic_ResetScr

; S3&K checks Down before Up when both buttons are held.
Sonic_LookUp:
Sonic_Duck:
		btst	#button_down,(v_jpadholdlogical).w
		beq.s	.lookup
		bsr.w	Player_EnterDuck
		bsr.s	Player_LookDown
		bra.w	Obj01_UpdateSpeedOnGround
.lookup:
		btst	#button_up,(v_jpadholdlogical).w
		beq.s	Sonic_ResetScr
		move.b	#AniIDSonAni_LookUp,obAnim(a0)
		cmpa.w	#v_player,a0
		bne.s	Obj01_UpdateSpeedOnGround
		addq.b	#1,scroll_delay_counter(a0)
		cmpi.b	#Camera_LookDelay,scroll_delay_counter(a0)
		blo.s	Sonic_ResetScr_Part2
		move.b	#Camera_LookDelay,scroll_delay_counter(a0)
		cmpi.w	#Camera_LookUpLimit,(Camera_Y_pos_bias).w
		beq.s	Obj01_UpdateSpeedOnGround
		addq.w	#Camera_LookPanSpeed,(Camera_Y_pos_bias).w
		bra.s	Obj01_UpdateSpeedOnGround

; Move the screen back to its normal position after looking up or down.
Sonic_ResetScr_Traction:
		bsr.s	Player_ResetScr
		bra.s	Player_Traction
Sonic_ResetScr:
		bsr.s	Player_ResetScr
		bra.s	Obj01_UpdateSpeedOnGround
Sonic_ResetScr_Part2:
		bsr.s	Player_ResetScr_Part2
		bra.s	Obj01_UpdateSpeedOnGround

; Both characters use the same look-down timing while holding a duck.
Player_LookDown:
		cmpa.w	#v_player,a0
		bne.s	.return
		addq.b	#1,scroll_delay_counter(a0)
		cmpi.b	#Camera_LookDelay,scroll_delay_counter(a0)
		blo.s	Player_ResetScr_Part2
		move.b	#Camera_LookDelay,scroll_delay_counter(a0)
		cmpi.w	#Camera_LookDownLimit,(Camera_Y_pos_bias).w
		beq.s	.return
		subq.w	#Camera_LookPanSpeed,(Camera_Y_pos_bias).w
.return:		rts

; Shared by both characters; keep the delay while waiting to start looking.
; No data/address registers are changed. Secondary players cannot change the camera.
Player_ResetScr:
		clr.b	scroll_delay_counter(a0)
; loc_1A5E6:
Player_ResetScr_Part2:
		cmpa.w	#v_player,a0
		bne.s	.return
		cmpi.w	#Camera_LookCenter,(Camera_Y_pos_bias).w
		beq.s	.return					; if yes, branch
		bhs.s	+
		addq.w	#Camera_LookReturnSpeed*2,(Camera_Y_pos_bias).w
+		subq.w	#Camera_LookReturnSpeed,(Camera_Y_pos_bias).w	; net step toward the default
.return:	rts

; ---------------------------------------------------------------------------
; updates Sonic's speed on the ground
; ---------------------------------------------------------------------------
; loc_FE2C:
Obj01_UpdateSpeedOnGround:
		move.b	(v_jpadholdlogical).w,d0
		andi.b	#btnL|btnR,d0	; is left/right being pressed?
		bne.s	Player_Traction			; if yes, branch
		move.w	obInertia(a0),d0
		beq.s	Player_Traction
		bmi.s	Player_SettleLeft

; slow down when facing right and not pressing a direction
; Obj01_SettleRight:
		sub.w	d5,d0
		bhs.s	loc_FE46
		clr.w	d0

loc_FE46:
		move.w	d0,obInertia(a0)
		bra.s	Player_Traction
; ---------------------------------------------------------------------------
; slow down when facing left and not pressing a direction
; loc_FE4C:
Player_SettleLeft:
		add.w	d5,d0
		bhs.s	+
		clr.w	d0
+
		move.w	d0,obInertia(a0)

; increase or decrease speed on the ground
; loc_FE58:
Player_Traction:
		pea	Player_CheckWallsOnGround(pc)
; Project signed ground inertia without running the ordinary movement logic.
Player_InertiaToVelocity:
		move.b	obAngle(a0),d0
		bne.s	.slope
		; At angle zero, cos is one and sin is zero in 8.8 fixed point.
		move.w	obInertia(a0),obVelX(a0)
		clr.w	obVelY(a0)
		rts
.slope:
		jsr	(CalcSine).l
		muls.w	obInertia(a0),d1
		asr.l	#8,d1
		move.w	d1,obVelX(a0)
		muls.w	obInertia(a0),d0
		asr.l	#8,d0
		move.w	d0,obVelY(a0)
		rts

; stops Sonic from running through walls that meet the ground
; loc_FE76:
Player_CheckWallsOnGround:
		btst	#PlayerControl_SkipWallCollision,obControl(a0)
		bne.s	.return
		btst	#PlayerControl_SkipWallCollision,(f_playerctrl).w
		bne.s	.return
		move.b	obAngle(a0),d0
		andi.b	#$3F,d0
		beq.s	.probe			; S3&K also checks the four cardinal surfaces
		move.b	obAngle(a0),d0
		addi.b	#$40,d0
		bmi.s	.return
.probe:
		moveq	#$40,d1			; rotate a quarter turn toward travel
		tst.w	obInertia(a0)			; check if Sonic's moving
		beq.s	.return			; If not moving, don't do anything
		bmi.s	+			; if negative, branch
		neg.w	d1				; rotate counterclockwise
+
		move.b	obAngle(a0),d0
		add.b	d1,d0
		bsr.w	CalcRoomInFront		; distance flags, d2.b = actual probe normal
		bpl.s	.return
		; A forward sensor can meet the supporting curve at a quadrant seam.
		; Let AnglePos follow that surface instead of treating it as a wall.
		move.b	d3,d0
		sub.b	obAngle(a0),d0
		addi.b	#$20,d0
		cmpi.b	#$40,d0
		blo.s	.return
		asl.w	#8,d1
		tst.b	d2
		beq.s	loc_FEF2
		cmpi.b	#$40,d2
		beq.s	loc_FED8
		cmpi.b	#$80,d2
		beq.s	loc_FED2
		add.w	d1,obVelX(a0)
		clr.w	obInertia(a0)
		btst	#status.player.x_flip,obStatus(a0)
		bne.s	.away			; sliding backward into the right wall
.push:		bset	#status.player.pushing,obStatus(a0)
.return:	rts
.away:		bclr	#status.player.pushing,obStatus(a0)
		rts
; ---------------------------------------------------------------------------

loc_FED2:
		sub.w	d1,obVelY(a0)
		rts
; ---------------------------------------------------------------------------

loc_FED8:
		sub.w	d1,obVelX(a0)
		clr.w	obInertia(a0)
		btst	#status.player.x_flip,obStatus(a0)
		bne.s	Player_CheckWallsOnGround.push
		bra.s	Player_CheckWallsOnGround.away
; ---------------------------------------------------------------------------

loc_FEF2:
		add.w	d1,obVelY(a0)
		rts
; End of function Sonic_Move


; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||


Sonic_MoveLeft:
		move.w	obInertia(a0),d0
		beq.s	+
		bpl.s	Sonic_TurnLeft ; if Sonic is already moving to the right, branch
+
		bset	#0,obStatus(a0)
		bne.s	+
		bclr	#5,obStatus(a0)
		move.b	#1,obPrevAni(a0)	; force walking animation to restart if it's already in-progress
+
		sub.w	d5,d0	; add acceleration to the left
		move.w	d6,d1
		neg.w	d1
		cmp.w	d1,d0	; compare new speed with top speed
		bgt.s	+	; if new speed is less than the maximum, branch
		add.w	d5,d0	; remove this frame's acceleration change
		cmp.w	d1,d0	; compare speed with top speed
		ble.s	+	; if speed was already greater than the maximum, branch
		move.w	d1,d0	; limit speed on ground going left
+
		move.w	d0,obInertia(a0)
		move.b	#AniIDSonAni_Walk,obAnim(a0)
.return:	rts
; ---------------------------------------------------------------------------
; loc_FF70:
Sonic_TurnLeft:
		sub.w	d4,d0
		bhs.s	+
		move.w	#-$80,d0
+
		move.w	d0,obInertia(a0)
		move.b	obAngle(a0),d1
		addi.b	#$20,d1
		andi.b	#$C0,d1
		bne.s	Sonic_MoveLeft.return
		cmpi.w	#$400,d0
		blt.s	Sonic_MoveLeft.return
		move.b	#AniIDSonAni_Stop,obAnim(a0)
		bclr	#0,obStatus(a0)
		move.w	#SndID_Skidding,d0
		jmp	(PlaySound_Special).l
; End of function Sonic_MoveLeft


; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||


Sonic_MoveRight:
		move.w	obInertia(a0),d0
		bmi.s	Sonic_TurnRight
		bclr	#0,obStatus(a0)
		beq.s	+
		bclr	#5,obStatus(a0)
		move.b	#1,obPrevAni(a0)
+
		add.w	d5,d0	; add acceleration to the right
		cmp.w	d6,d0	; compare new speed with top speed
		blt.s	+	; if new speed is less than the maximum, branch
		sub.w	d5,d0	; remove this frame's acceleration change
		cmp.w	d6,d0	; compare speed with top speed
		bge.s	+	; if speed was already greater than the maximum, branch
		move.w	d6,d0	; limit speed on ground going right
+
		move.w	d0,obInertia(a0)
		move.b	#AniIDSonAni_Walk,obAnim(a0)
.return:	rts
; ---------------------------------------------------------------------------
; loc_FFD6:
Sonic_TurnRight:
		add.w	d4,d0
		bhs.s	loc_FFDE
		move.w	#$80,d0

loc_FFDE:
		move.w	d0,obInertia(a0)
		move.b	obAngle(a0),d1
		addi.b	#$20,d1
		andi.b	#$C0,d1
		bne.s	Sonic_MoveRight.return
		cmpi.w	#-$400,d0
		bgt.s	Sonic_MoveRight.return
		move.b	#AniIDSonAni_Stop,obAnim(a0)
		bset	#0,obStatus(a0)
		move.w	#SndID_Skidding,d0
		jmp	(PlaySound_Special).l
; End of function Sonic_MoveRight


; =============== S U B R O U T I N E =======================================


Sonic_RollSpeed:
		bsr.w	Player_ResetScr
		move.w	(Sonic_acceleration).w,d5
		asr.w	#1,d5
		move.w	#Sonic_RollBraking,d4
		tst.b	spindash_flag(a0)
		bpl.s	.input
		cmpi.b	#Player_TunnelRollFlag,spindash_flag(a0)
		bne.w	.velocity
.input:
		tst.b	(f_slidemode).w
		bne.w	.velocity
		btst	#status_secondary.sliding,obStatusSecondary(a0)
		bne.w	.velocity
		tst.b	move_lock(a0)
		bne.s	.friction
		btst	#button_left,(v_jpadholdlogical).w
		beq.s	.notleft
		bsr.w	Sonic_RollLeft
.notleft:
		btst	#button_right,(v_jpadholdlogical).w
		beq.s	.friction
		bsr.w	Sonic_RollRight
.friction:
		cmpi.b	#Player_TunnelRollFlag,spindash_flag(a0)
		bne.s	.slowdown
		; Keep ordinary braking/reversal input. Friction alone must not
		; strand a slow walk-in, but an actual stop uses normal clearance.
		tst.w	obInertia(a0)
		beq.s	.tunnel_stop
		move.w	d5,d0
		addi.w	#Sonic_RollStopSpeed,d0
		mvabs.w	obInertia(a0),d1
		cmp.w	d0,d1
		bls.w	.velocity
.slowdown:
		move.w	obInertia(a0),d0
		beq.s	.checkstop
		bmi.s	.left
		sub.w	d5,d0
		bhs.s	.setspeed
		clr.w	d0
.setspeed:
		move.w	d0,obInertia(a0)
		bra.s	.checkstop
.left:
		add.w	d5,d0
		bhs.s	.setleft
		clr.w	d0
.setleft:
		move.w	d0,obInertia(a0)
.checkstop:
		mvabs.w	obInertia(a0),d0
		cmpi.w	#Sonic_RollStopSpeed,d0
		bhs.s	.velocity
		tst.b	spindash_flag(a0)
		bne.s	.keeprolling
		bsr.w	Player_StopRolling
		bra.s	.velocity
.keeprolling:
		move.w	#Sonic_ForcedRollSpeed,obInertia(a0)
		btst	#status.player.x_flip,obStatus(a0)
		beq.s	.velocity
		neg.w	obInertia(a0)
		bra.s	.velocity
.tunnel_stop:
		clr.b	spindash_flag(a0)
		bsr.w	Player_StopRolling
.velocity:
		move.b	obAngle(a0),d0
		jsr	(CalcSine).l
		muls.w	obInertia(a0),d0
		asr.l	#8,d0
		move.w	d0,obVelY(a0)
		muls.w	obInertia(a0),d1
		asr.l	#8,d1
		cmpi.w	#Sonic_RollMaxXSpeed,d1
		ble.s	.checkleftcap
		move.w	#Sonic_RollMaxXSpeed,d1
.checkleftcap:
		cmpi.w	#-Sonic_RollMaxXSpeed,d1
		bge.s	.setx
		move.w	#-Sonic_RollMaxXSpeed,d1
.setx:
		move.w	d1,obVelX(a0)
		bra.w	Player_CheckWallsOnGround


Sonic_RollLeft:
		move.w	obInertia(a0),d0
		beq.s	loc_100C8
		bpl.s	loc_100D6

loc_100C8:
		bset	#0,obStatus(a0)
		move.b	#AniIDSonAni_Roll,obAnim(a0)
		rts
; ---------------------------------------------------------------------------

loc_100D6:
		sub.w	d4,d0
		bhs.s	loc_100DE
		move.w	#-$80,d0

loc_100DE:
		move.w	d0,obInertia(a0)
		rts
; End of function Sonic_RollLeft


; =============== S U B R O U T I N E =======================================


Sonic_RollRight:
		move.w	obInertia(a0),d0
		bmi.s	loc_100F8
		bclr	#0,obStatus(a0)
		move.b	#AniIDSonAni_Roll,obAnim(a0)
		rts
; ---------------------------------------------------------------------------

loc_100F8:
		add.w	d4,d0
		bhs.s	loc_10100
		move.w	#$80,d0

loc_10100:
		move.w	d0,obInertia(a0)
		rts
; End of function Sonic_RollRight


; =============== S U B R O U T I N E =======================================


Sonic_JumpDirection:
		move.w	(Sonic_top_speed).w,d6
		move.w	(Sonic_acceleration).w,d5
		asl.w	#1,d5
	;	btst	#4,obStatus(a0)
	;	bne.s	loc_10150
		move.w	obVelX(a0),d0
		btst	#bitL,(v_jpadholdlogical).w
		beq.s	+
		bset	#0,obStatus(a0)
		sub.w	d5,d0	; add acceleration to the left
		move.w	d6,d1
		neg.w	d1
		cmp.w	d1,d0	; compare new speed with top speed
		bgt.s	+	; if new speed is less than the maximum, branch
		add.w	d5,d0	; remove this frame's acceleration change
		cmp.w	d1,d0	; compare speed with top speed
		ble.s	+	; if speed was already greater than the maximum, branch
		move.w	d1,d0	; limit speed on ground going left
+
		btst	#bitR,(v_jpadholdlogical).w
		beq.s	+
		bclr	#0,obStatus(a0)
		add.w	d5,d0	; add acceleration to the right
		cmp.w	d6,d0	; compare new speed with top speed
		blt.s	+	; if new speed is less than the maximum, branch
		sub.w	d5,d0	; remove this frame's acceleration change
		cmp.w	d6,d0	; compare speed with top speed
		bge.s	+	; if speed was already greater than the maximum, branch
		move.w	d6,d0	; limit speed on ground going right
+
		move.w	d0,obVelX(a0)

; loc_10150:
		bsr.w	Player_ResetScr

loc_10162:
		cmpi.w	#-$400,obVelY(a0)
		blo.s	locret_10190
		move.w	obVelX(a0),d0
		move.w	d0,d1
		asr.w	#5,d1
		beq.s	locret_10190
		bmi.s	loc_10184
		sub.w	d1,d0
		bhs.s	loc_1017E
		clr.w	d0

loc_1017E:
		move.w	d0,obVelX(a0)
		rts
; ---------------------------------------------------------------------------

loc_10184:
		sub.w	d1,d0
		blo.s	loc_1018C
		clr.w	d0

loc_1018C:
		move.w	d0,obVelX(a0)

locret_10190:
		rts
; End of function Sonic_JumpDirection


; =============== S U B R O U T I N E =======================================

; Shared boundary check; the special level transition belongs to player 1.
Player_LevelBound:
		move.l	obX(a0),d1
		move.w	obVelX(a0),d0
		ext.l	d0
		asl.l	#8,d0
		add.l	d0,d1
		swap	d1
		move.w	(Camera_Min_X_pos).w,d0
		addi.w	#$10,d0
		cmp.w	d1,d0
		bhi.s	.clip_x
		move.w	(Camera_Max_X_pos).w,d0
		addi.w	#$128,d0
		tst.b	(f_lockscreen).w
		bne.s	.right_edge
		addi.w	#$40,d0

.right_edge:
		cmp.w	d1,d0
		bls.s	.clip_x
.check_y:
		tst.b	(Pit_death_disabled).w
		bne.s	.return
		; Use the larger of the current and target limits while the camera pans.
		move.w	(Camera_Max_Y_pos).w,d0
		cmp.w	(Camera_Max_Y_pos_target).w,d0
		bhs.s	.bottom
		move.w	(Camera_Max_Y_pos_target).w,d0
.bottom:
		addi.w	#224,d0
		cmp.w	obY(a0),d0
		blt.s	.below_level
.return:	rts

.clip_x:
		move.w	d0,obX(a0)
		clr.w	obXSub(a0)
		clr.w	obVelX(a0)
		clr.w	obInertia(a0)
		bra.s	.check_y

.below_level:
		movea.l	a0,a2			; damage routines use the actor in a2
		cmpa.w	#v_player,a0
		bne.w	KillCharacter
		cmpi.w	#(id_SBZ<<8)+1,(Current_ZoneAndAct).w
		bne.w	KillCharacter
		cmpi.w	#$2000,obX(a0)
		blo.w	KillCharacter
		clr.b	(v_lastlamp).w
		move.w	#1,(Level_Inactive_flag).w
		move.w	#(id_LZ<<8)+3,(Current_ZoneAndAct).w
		rts
; ---------------------------------------------------------------------------

; End of function Player_LevelBound


; =============== S U B R O U T I N E =======================================


; d0.w = new normal/tangent radii. Keep the support point on every
; surface, including wall/ceiling rolls and their jump/landing transitions.
Player_Resize:
		bsr.s	Player_ResizePosition
		move.w	d0,obHeight(a0)
		move.w	d2,obY(a0)
		move.w	d3,obX(a0)
		rts

; Calculate the proposed center without changing the actor. d0 keeps the new
; radii; d1.b returns the direction away from the support, for the room query.
Player_ResizePosition:
		move.w	obY(a0),d2
		move.w	obX(a0),d3
		move.w	d0,-(sp)
		lsr.w	#8,d0
		moveq	#0,d1
		move.b	obHeight(a0),d1
		sub.w	d0,d1
		; Ground probes round exact 45-degree ties to the even quadrant:
		; (angle + 31 + bit 6) & $C0. Keep that same anchor when resizing.
		move.b	obAngle(a0),d0
		rol.b	#2,d0
		andi.b	#1,d0
		add.b	obAngle(a0),d0
		addi.b	#$1F,d0
		andi.b	#$C0,d0
		beq.s	.floor
		cmpi.b	#$40,d0
		beq.s	.left
		cmpi.b	#$80,d0
		beq.s	.ceiling
		add.w	d1,d3
		bra.s	.direction
.left:
		sub.w	d1,d3
		bra.s	.direction
.ceiling:
		sub.w	d1,d2
		bra.s	.direction
.floor:
		add.w	d1,d2
.direction:
		addi.b	#$80,d0
		move.b	d0,d1
		move.w	(sp)+,d0
		rts

Player_EnterRoll:
		cmpi.b	#CharacterID_Knuckles,character_id(a0)
		bne.s	.roll
		clr.b	knuckles_glide_flag(a0)	; a forced roll can interrupt a glide
.roll:
		bset	#status.player.rolling,obStatus(a0)
		move.b	#AniIDSonAni_Roll,obAnim(a0)
		bra.s	Player_ApplyCompactShape

; Duck and charge have the ball's footprint without its attack or movement.
Player_EnterDuck:
		move.b	#AniIDSonAni_Duck,obAnim(a0)
Player_ApplyCompactShape:
		clr.b	player_unfolding(a0)
		bsr.s	Player_RollSize
		cmp.w	obHeight(a0),d0
		bne.w	Player_Resize
		rts

Player_RollSize:
		move.w	#(sonic_roll_height<<8)|sonic_roll_width,d0
		cmpi.b	#Player_MiniHeight,default_y_radius(a0)
		bne.s	.return
		move.w	#(Player_MiniRollHeight<<8)|Player_MiniWidth,d0
.return:	rts

; Proposed shape at the same support point, using L/R/B solidity on this
; actor's path. A wall or ceiling roll expands away from that surface too.
Player_ResizeRoom:
		tst.b	(MCD_TerrainReady).l
		beq.s	Player_ResizeRoomReady.clear
Player_ResizeRoomReady:
		bsr.w	Player_ResizePosition
		jmp	(Player_ProbeShapeRoom).l
.clear:
		moveq	#0,d1
		rts

Player_StandingRoom:
		move.w	default_y_radius(a0),d0
		bsr.s	Player_ResizeRoom
		bpl.s	.clear
		bsr.w	Player_StandingWallRoom
		bmi.s	.return
.clear:
		; Objects move later. An upward carry can still keep the player tucked
		; at the actual support point on the frame they tried to unfold.
		st	player_unfolding(a0)
		moveq	#0,d1
.return:
		rts

; A ball can stop closer to a side wall than the wider standing body fits.
; Clear only that small waist overlap, then repeat the full headroom check.
; Genuine roofs and narrow shafts still block; failed trials restore X/width.
Player_StandingWallRoom:
		btst	#status.player.in_air,obStatus(a0)
		bne.w	.blocked
		move.b	obAngle(a0),d0
		rol.b	#2,d0
		andi.b	#1,d0
		add.b	obAngle(a0),d0
		addi.b	#$1F,d0
		andi.b	#$C0,d0
		bne.w	.blocked		; wall/ceiling support retains its own anchor
		movem.l	d4-d6,-(sp)
		move.w	obX(a0),d4
		moveq	#0,d5
		move.b	obWidth(a0),d5
		bsr.w	Player_RollSize
		moveq	#0,d6
		move.b	default_x_radius(a0),d6
		andi.w	#$FF,d0
		sub.w	d0,d6
		bhs.s	.width
		clr.w	d6
.width:
		addq.w	#1,d6			; width growth plus the side contact pixel
		neg.w	d6
		move.b	default_x_radius(a0),obWidth(a0)
		bsr.w	sub_132EE			; proposed standing waist, right side
		tst.w	d1
		bpl.s	.left
		cmp.w	d6,d1
		blt.s	.restore
		move.b	d3,d0
		sub.b	d2,d0
		addi.b	#$20,d0
		cmpi.b	#$40,d0
		bhs.s	.restore
		add.w	d1,obX(a0)
		bra.s	.room
.left:
		bsr.w	Sonic_HitWall
		tst.w	d1
		bpl.s	.restore
		cmp.w	d6,d1
		blt.s	.restore
		move.b	d3,d0
		sub.b	d2,d0
		addi.b	#$20,d0
		cmpi.b	#$40,d0
		bhs.s	.restore
		sub.w	d1,obX(a0)
.room:
		move.b	d5,obWidth(a0)
		move.w	default_y_radius(a0),d0
		bsr.w	Player_ResizeRoom
		bpl.s	.done
.restore:
		move.b	d5,obWidth(a0)
		move.w	d4,obX(a0)
		moveq	#-1,d1
.done:
		movem.l	(sp)+,d4-d6
		tst.w	d1
		rts
.blocked:
		moveq	#-1,d1
		rts

; Called after the normal spindash input check. A blocked duck remains
; compact and can aim or charge again using the actual controller state.
Player_KeepDuckUnderRoof:
		move.b	d0,d5			; logical held buttons
		cmpi.b	#AniIDSonAni_Duck,obAnim(a0)
		bne.s	.unfold
		andi.b	#btnDn|btnL|btnR,d0
		cmpi.b	#btnDn,d0
		bne.s	.unfold
		; Holding still needs neither a growth probe nor a sideways correction.
		; Keep slope motion and slow rolls eligible for the normal ground pass.
		tst.w	obInertia(a0)
		bne.s	.moving
		tst.b	obAngle(a0)
		beq.s	.look
.moving:
		move.w	default_y_radius(a0),d0
		bsr.w	Player_ResizeRoom
		bpl.s	.return			; retain the compact shape while moving
.look:
		bsr.s	Player_ClearDuckMotion
		bsr.w	Player_LookDown
		bra.s	.keep
.unfold:
		bsr.w	Player_StandingRoom
		bpl.s	.stand
		; Allow aiming a spindash under a roof, without walking into it.
		btst	#button_left,d5
		beq.s	.right
		bset	#status.player.x_flip,obStatus(a0)
.right:
		btst	#button_right,d5
		beq.s	.stop
		bclr	#status.player.x_flip,obStatus(a0)
.stop:
		move.b	#AniIDSonAni_Duck,obAnim(a0)
		bsr.s	Player_StopForDuck
.keep:
		moveq	#-1,d1
		rts
.stand:
		move.b	#AniIDSonAni_Walk,obAnim(a0)
		move.w	default_y_radius(a0),d0
		bsr.w	Player_Resize
		moveq	#0,d1			; allow normal ground input this update
.return:
		rts

Player_StopForDuck:
		bsr.s	Player_ClearDuckMotion
		bra.w	Player_ResetScr

Player_ClearDuckMotion:
		clr.w	obInertia(a0)
		clr.l	obVelX(a0)
		bclr	#status.player.pushing,obStatus(a0)
		rts

Player_StopRolling:
		bclr	#status.player.rolling,obStatus(a0)
		bsr.w	Player_StandingRoom
		bmi.w	Player_EnterDuck
		move.b	#AniIDSonAni_Wait,obAnim(a0)
		move.w	default_y_radius(a0),d0
		bra.w	Player_Resize

; Roll-jumps can land back inside a low tunnel. Defer expansion until
; the normal roll stops. Recoil, death and scripted resets use ordinary bounds.
Player_RollLandingRoom:
		cmpi.b	#2,obRoutine(a0)
		bne.s	.clear
		tst.b	obControl(a0)
		bne.s	.clear
		btst	#status.player.rolling,obStatus(a0)
		bne.s	.roll
		; A duck can lose its support and land without ever rolling.
		move.b	obHeight(a0),d0
		cmp.b	default_y_radius(a0),d0
		blo.w	Player_StandingRoom
		bra.s	.clear
.roll:
		tst.b	jumping(a0)
		bne.w	Player_StandingRoom
		; An ongoing roll can briefly leave the wall of a tight curve.
		; Keep the ball when it reattaches to the wall or ceiling.
		move.b	obAngle(a0),d0
		addi.b	#$20,d0
		cmpi.b	#$40,d0
		blo.w	Player_StandingRoom
		moveq	#-1,d1
		rts
.clear:
		moveq	#0,d1
		rts

; d0.b = this player's held buttons. A stationary rider already selected
; Duck or a balance pose in the look handler. Slow terrain movement can
; enter Duck here as well, before the boundary and floor checks.
Player_CheckRoll:
		andi.b	#button_down_mask|button_left_mask|button_right_mask,d0
		cmpi.b	#button_down_mask,d0
		bne.s	Obj01_NoRoll
		tst.b	(f_slidemode).w
		bne.s	Obj01_NoRoll
		btst	#status_secondary.sliding,obStatusSecondary(a0)
		bne.s	Obj01_NoRoll
		mvabs.w	obInertia(a0),d0
		cmpi.w	#Sonic_RollStartSpeed,d0
		bhs.s	.doroll
		btst	#status.player.on_object,obStatus(a0)
		bne.s	Obj01_NoRoll
		cmpi.b	#AniIDSonAni_Duck,obAnim(a0)
		bne.w	Player_EnterDuck
		rts
.doroll:
		bsr.w	Player_EnterRoll
		move.w	#SndID_Roll,d0
		jmp	(PlaySound_Special).l
Obj01_NoRoll:
		rts


Sonic_Jump:
		move.b	(v_jpadpresslogical).w,d0
; Tails branches here with his own pressed buttons. A successful jump
; discards the caller's ground update and resumes in the object loop.
Player_Jump:
		andi.b	#btnABC,d0
		beq.s	Obj01_NoRoll
		moveq	#0,d0
		move.b	obAngle(a0),d0
		addi.b	#$80,d0
		bsr.w	sub_13102
		cmpi.w	#6,d1
		blt.s	Obj01_NoRoll
		lea	.speeds(pc),a1
		cmpi.b	#CharacterID_Knuckles,character_id(a0)
		bne.s	.water
		addq.w	#4,a1
.water:
		move.w	(a1)+,d2
		btst	#status.player.underwater,obStatus(a0)
		beq.s	.launch
		move.w	(a1),d2
.launch:
		moveq	#0,d0
		move.b	obAngle(a0),d0
		subi.b	#$40,d0
		jsr	(CalcSine).l
		muls.w	d2,d1
		asr.l	#8,d1
		add.w	d1,obVelX(a0)
		muls.w	d2,d0
		asr.l	#8,d0
		add.w	d0,obVelY(a0)
		bset	#1,obStatus(a0)
		bclr	#5,obStatus(a0)
		addq.l	#4,sp
		move.b	#1,jumping(a0)
		clr.b	player_air_follow(a0)
		clr.b	double_jump_flag(a0)
		clr.b	stick_to_convex(a0)
		move.w	#SndID_Jump,d0
		jsr	(PlaySound_Special).l
		btst	#2,obStatus(a0)
		bne.s	.return
		bra.w	Player_EnterRoll
.return:	rts
; ---------------------------------------------------------------------------

.speeds:
		dc.w Sonic_JumpSpeed,Sonic_WaterJumpSpeed
		dc.w Knuckles_JumpSpeed,Knuckles_WaterJumpSpeed
; End of function Sonic_Jump


; =============== S U B R O U T I N E =======================================


Sonic_JumpHeight:
		tst.b	jumping(a0)
		beq.s	loc_10352
		move.w	#-Sonic_JumpReleaseSpeed,d1
		btst	#status.player.underwater,obStatus(a0)
		beq.s	loc_1033C
		move.w	#-Sonic_WaterJumpReleaseSpeed,d1

loc_1033C:
		cmp.w	obVelY(a0),d1
		ble.s	.return
		move.b	(v_jpadholdlogical).w,d0
		andi.b	#btnABC,d0
		bne.s	.return
		move.w	d1,obVelY(a0)
.return:	rts
; ---------------------------------------------------------------------------

loc_10352:
		tst.b	spindash_flag(a0)		; forced rolls retain their launch velocity
		bne.s	.return
		cmpi.w	#-Sonic_UpwardSpeedLimit,obVelY(a0)
		bge.s	.return
		move.w	#-Sonic_UpwardSpeedLimit,obVelY(a0)
.return:	rts
; End of function Sonic_JumpHeight

; ---------------------------------------------------------------------------
; Sonic's shield action and Knuckles's glide share the one-use flag.
; Only dispatch on a fresh A/B/C press. The rotating stage checks its
; own input and enters Sonic_ShieldMoves for all three characters.
Player_JumpAbility:
		tst.b	double_jump_flag(a0)
		bne.s	Sonic_ShieldMoves.return
		move.b	(v_jpadpresslogical).w,d0
		andi.b	#btnABC,d0
		beq.s	Sonic_ShieldMoves.return
		tst.b	character_id(a0)
		bne.w	Knuckles_TryGlide

Sonic_ShieldMoves:
		tst.b	jumping(a0)			; require a jump, not a fall from a ledge
		beq.s	.return
		move.b	obStatusSecondary(a0),d0
		btst	#obStatusSecondary_isInvincible,d0
		bne.s	.return
		tst.b	(Super_Sonic_flag).w
		bne.s	.return
		btst	#obStatusSecondary_hasShield,d0
		beq.s	.insta
		btst	#obStatusSecondary_hasFireShield,d0
		beq.s	.lightning
		; The rotating stage supplies its own axes and camera.
		cmpi.w	#BonusStage,(v_gamemode).w
		beq.s	.fire
		; S3&K ignores a second press during the fast rise of a jump.
		bsr.w	Player_CheckJumpRise
		bgt.s	.return
		; Lag the camera from the last pre-dash sample. Keep Tails's history.
		move.w	#Sonic_FireDashCameraDelay<<8,d0
	if FixBugs
		move.b	(Sonic_Pos_Record_Index+1).w,d0
		subq.b	#4,d0			; index points to the next X/Y pair
	endif
		move.w	d0,(Horiz_scroll_delay_val).w
.fire:
		move.w	#$800,d0
		btst	#status.player.x_flip,obStatus(a0)
		beq.s	.fire_right
		neg.w	d0
.fire_right:
		move.w	d0,obVelX(a0)
		move.w	d0,obInertia(a0)
		clr.w	obVelY(a0)
		move.w	#SndID_FireAttack,d4
		bra.s	.ability
.return:	rts
.insta:
		move.w	#SndID_InstaAttack,d4
		bra.s	.ability
.lightning:
		btst	#obStatusSecondary_hasLightningShield,d0
		beq.s	.bubble
		; Lightning shield: give Sonic a second upward impulse.
		move.w	#-$580,obVelY(a0)
		move.b	#AirFollow_Boost,player_air_follow(a0)
		clr.b	jumping(a0)
		move.w	#SndID_LightningAttack,d4
		bra.s	.ability
.bubble:
		btst	#obStatusSecondary_hasBubbleShield,d0
		beq.s	.return
		; Bubble shield: dive straight down; the landing routine rebounds.
		clr.w	obVelX(a0)
		clr.w	obInertia(a0)
		move.w	#$800,obVelY(a0)
		clr.b	player_air_follow(a0)	; a new dive ends the previous rebound
		move.w	#SndID_BubbleAttack,d4
.ability:
		move.b	#1,double_jump_flag(a0)	; activate the ability; landing allows another use
		movea.l	a0,a2
		jsr	(Shield_CreateEffect).l
		move.b	#1,obAnim(a3)
		move.w	d4,d0
		jmp	(PlaySound_Special).l
; End of function Sonic_ShieldMoves

; BGT while rising faster than the jump release speed. Only called on a press.
Player_CheckJumpRise:
		move.w	#-Sonic_JumpReleaseSpeed,d1
		btst	#status.player.underwater,obStatus(a0)
		beq.s	.check
		move.w	#-Sonic_WaterJumpReleaseSpeed,d1
.check:
		cmp.w	obVelY(a0),d1
		rts

; ---------------------------------------------------------------------------
; Knuckles in Object 01. The glide state overlays Sonic's shield-use byte.
; The signed turn angle, climbing counter and ledge index never coexist.
; ---------------------------------------------------------------------------
Knuckles_TryGlide:
		tst.b	jumping(a0)
		beq.s	.return
		tst.b	spindash_flag(a0)	; a forced tunnel roll owns the ball
		bne.s	.return
		bsr.s	Player_CheckJumpRise
		bgt.s	.return
		andi.b	#~((1<<status.player.rolling)|(1<<status.player.rolljumping)|(1<<status.player.pushing))&$FF,obStatus(a0)
		clr.b	jumping(a0)
		move.b	#Knuckles_Gliding,knuckles_glide_flag(a0)
		move.b	#AirFollow_Sustained,player_air_follow(a0)
		addi.w	#$200,obVelY(a0)
		bpl.s	.fall
		clr.w	obVelY(a0)
.fall:
		move.w	#Knuckles_GlideSpeed,obInertia(a0)
		moveq	#0,d0
		btst	#status.player.x_flip,obStatus(a0)
		beq.s	.right
		moveq	#-$80,d0
.right:
		move.b	d0,knuckles_glide_turn(a0)
		clr.w	obAngle(a0)
.return:	rts

; The compact shape is private to the terrain pass. External objects always
; see the configured standing size, including the frame that starts a climb.
Knuckles_AirMove:
		move.b	knuckles_glide_flag(a0),d0
		cmpi.b	#Knuckles_Dropping,d0
		beq.w	Knuckles_Drop
		bsr.w	Player_ResetScr
		cmpi.b	#Knuckles_Mantling,d0
		beq.w	Knuckles_Ledge
		move.w	#Knuckles_GlideRadius<<8|Knuckles_GlideRadius,obHeight(a0)
		cmpi.b	#Player_MiniHeight,default_y_radius(a0)
		bne.s	.full
		move.w	#Player_MiniWidth<<8|Player_MiniWidth,obHeight(a0)
.full:
		cmpi.b	#Knuckles_Climbing,d0
		beq.w	Knuckles_Climb
		cmpi.b	#Knuckles_Sliding,d0
		beq.w	Knuckles_Slide
		bsr.w	Knuckles_Steer
		bsr.w	Player_LevelBound
		tst.b	knuckles_glide_flag(a0)
		beq.w	Knuckles_RestoreShape	; death plane
		jsr	(ObjectMove).l
		bsr.w	Player_AirContacts
		btst	#MCD_ServiceWall,d0
		bne.w	Knuckles_TryGrab
		btst	#MCD_ServiceLanded,d0
		bne.w	Knuckles_GlideLand
		move.b	(v_jpadholdlogical).w,d0
		andi.b	#btnABC,d0
		beq.w	Knuckles_Release
		moveq	#0,d0
		move.b	knuckles_glide_turn(a0),d0
		addi.b	#$10,d0
		lsr.w	#5,d0
		bclr	#status.player.x_flip,obStatus(a0)
		cmpi.b	#4,d0
		bne.s	.pose
		bset	#status.player.x_flip,obStatus(a0)
.pose:
		moveq	#0,d1
		move.b	.frames(pc,d0.w),d1
		move.w	d1,obFrame(a0)
		bra.w	Knuckles_HoldPose
.frames:
		dc.b	KnucklesFrame_Glide,KnucklesFrame_Glide+1,KnucklesFrame_Glide+2,KnucklesFrame_Glide+3
		dc.b	KnucklesFrame_Glide,KnucklesFrame_Glide+3,KnucklesFrame_Glide+2,KnucklesFrame_Glide+1

; The stored speed is a magnitude. Rotate its horizontal component through
; the shared sine table, and let a partially completed turn finish on its own.
Knuckles_Steer:
		move.w	obInertia(a0),d0
		cmpi.w	#Knuckles_GlideSpeed,d0
		bhs.s	.cruise
		addq.w	#8,d0
		bra.s	.speed
.cruise:
		cmpi.w	#Knuckles_GlideMaxSpeed,d0
		bhs.s	.speed
		moveq	#$7F,d1
		and.b	knuckles_glide_turn(a0),d1
		bne.s	.speed
		addq.w	#4,d0
.speed:
		move.w	d0,obInertia(a0)
		moveq	#0,d0
		move.b	knuckles_glide_turn(a0),d0
		btst	#button_left,(v_jpadholdlogical).w
		beq.s	.right
		cmpi.b	#$80,d0
		beq.s	.right
		tst.b	d0
		bpl.s	.turn
		neg.b	d0
		bra.s	.turn
.right:
		btst	#button_right,(v_jpadholdlogical).w
		beq.s	.coast
		tst.b	d0
		beq.s	.velocity
		bmi.s	.turn
		neg.b	d0
		bra.s	.turn
.coast:
		moveq	#$7F,d1
		and.b	d0,d1
		beq.s	.velocity
.turn:
		addq.b	#2,d0
		move.b	d0,knuckles_glide_turn(a0)
.velocity:
		jsr	(CalcSine).l
		muls.w	obInertia(a0),d1
		asr.l	#8,d1
		move.w	d1,obVelX(a0)
		moveq	#$20,d0
		cmpi.w	#$80,obVelY(a0)
		blt.s	.sink
		neg.w	d0
.sink:
		add.w	d0,obVelY(a0)
		move.w	(Camera_Min_Y_pos).w,d0
		bmi.s	.return
		addi.w	#$10,d0
		cmp.w	obY(a0),d0
		ble.s	.return
		move.w	obVelX(a0),d0
		asr.w	#1,d0
		move.w	d0,obVelX(a0)
		lsr.w	obInertia(a0)
.return:	rts

Knuckles_Release:
		bsr.s	Knuckles_FaceMotion
		move.w	obVelX(a0),d0
		asr.w	#2,d0
		move.w	d0,obVelX(a0)

		; Unfolding can put both feet past the next air check's landing
		; tolerance. Probe from the glide height at the new foot positions.
		; Only catch a floor crossed by the change in radius.
		tst.w	obVelY(a0)
		bmi.s	Knuckles_LetGo		; keep an upward enemy rebound
		move.b	default_x_radius(a0),obWidth(a0)
		bsr.w	loc_13146
		moveq	#0,d0
		move.b	default_y_radius(a0),d0
		sub.b	obHeight(a0),d0
		cmp.w	d0,d1
		bhs.s	Knuckles_LetGo		; negative distance or clear of the floor
		add.w	d1,obY(a0)
		move.b	d3,obAngle(a0)
		bsr.w	Player_StandingRoom
		bmi.s	Knuckles_GlideLand.slide	; stay compact under a low roof
		move.w	default_y_radius(a0),d0
		bsr.w	Player_Resize
		bra.s	Knuckles_Drop.landed

Knuckles_LetGo:
		move.b	#Knuckles_Dropping,knuckles_glide_flag(a0)
		move.b	#KnucklesAni_Drop,obAnim(a0)
		bra.w	Knuckles_RestoreShape

Knuckles_FaceMotion:
		bclr	#status.player.x_flip,obStatus(a0)
		tst.w	obVelX(a0)
		bpl.s	.return
		bset	#status.player.x_flip,obStatus(a0)
.return:	rts

Knuckles_Drop:
		bsr.w	Sonic_JumpDirection
		bsr.w	Player_MoveAndFall
		pea	.landed(pc)
		bra.w	Player_AirCollision
.landed:
		cmpi.b	#2,obRoutine(a0)
		bne.s	.return
		clr.l	obVelX(a0)
		clr.w	obInertia(a0)
		move.b	#15,move_lock(a0)	; the landing pose owns the standing shape
		bsr.w	Player_ResetOnFloor2
		move.b	#KnucklesAni_Land,obAnim(a0)
		move.w	#SndID_GlideLand,d0
		jmp	(PlaySound_Special).l
.return:	rts

Knuckles_GlideLand:
		bsr.s	Knuckles_FaceMotion
		move.b	obAngle(a0),d0
		addi.b	#$20,d0
		andi.b	#$C0,d0
		bne.w	Knuckles_Land
.slide:
		move.b	#Knuckles_Sliding,knuckles_glide_flag(a0)
		move.w	#KnucklesFrame_Slide,obFrame(a0)
		clr.w	obVelY(a0)
		bra.w	Knuckles_HoldPose

; Stay in the airborne controller during the skid. Probe both feet even
; on release so the last pixel of a ledge cannot become an invisible floor.
Knuckles_Slide:
		bsr.w	Player_LevelBound
		tst.b	knuckles_glide_flag(a0)
		beq.w	Knuckles_RestoreShape
		jsr	(ObjectMove).l
		bsr.w	Player_AirContacts
		bsr.w	loc_13146
		cmpi.w	#14,d1
		bge.w	Knuckles_LetGo
		add.w	d1,obY(a0)
		move.b	d3,obAngle(a0)
		move.b	(v_jpadholdlogical).w,d0
		andi.b	#btnABC,d0
		beq.s	.stop
		move.w	obVelX(a0),d0
		bmi.s	.left
		subi.w	#$20,d0
		ble.s	.stop
		bra.s	.moving
.left:
		addi.w	#$20,d0
		bge.s	.stop
.moving:
		move.w	d0,obVelX(a0)
		move.w	d0,obInertia(a0)
		move.b	(Level_frame_counter+1).w,d0
		andi.b	#7,d0
		bne.w	Knuckles_HoldPose
		move.w	#SndID_GroundSlide,d0
		jsr	(PlaySound_Special).l
		bra.w	Knuckles_HoldPose
.stop:
		clr.l	obVelX(a0)
		clr.w	obInertia(a0)
		bsr.w	Player_StandingRoom
		bmi.w	Knuckles_HoldPose
		move.b	#15,move_lock(a0)
		bsr.s	Knuckles_Land
		move.b	#KnucklesAni_GetUp,obAnim(a0)
		rts

Knuckles_Land:
		move.w	default_y_radius(a0),d0
		bsr.w	Player_Resize
		bra.w	Player_ResetOnFloor2

; ---------------------------------------------------------------------------
; Both hand and foot must see the same wall. The airborne waist sensor
; reaches width+1, so use exactly that normal distance for the side pair.
Knuckles_TryGrab:
		bclr	#status.player.x_flip,obStatus(a0)
		move.b	knuckles_glide_turn(a0),d0
		addi.b	#$40,d0
		bpl.s	.right
		bset	#status.player.x_flip,obStatus(a0)
		moveq	#$40,d0
		bra.s	.pair
.right:
		moveq	#-$40,d0
.pair:
		addq.b	#1,obHeight(a0)
		bsr.w	sub_13102
		subq.b	#1,obHeight(a0)
		or.w	d0,d1
		beq.s	.grab
		; A partial upper contact can still be the lip of a solid ledge.
		bsr.w	Knuckles_FindLip
		tst.w	d1
		bmi.w	Knuckles_LetGo
		add.w	d1,obY(a0)
.grab:
		clr.l	obVelX(a0)
		clr.w	obInertia(a0)
		clr.b	obAngle(a0)
		move.w	obX(a0),knuckles_wall_x(a0)
		move.b	#Knuckles_Climbing,knuckles_glide_flag(a0)
		move.w	#SndID_TailsGrab,d0
		jsr	(PlaySound_Special).l
		moveq	#0,d0
		bra.w	Knuckles_Climb.pose

; Sample at the first pixel inside the wall, just above the hands.
; d1.w = distance to its top, negative if no usable lip. d4.w = its X.
Knuckles_FindLip:
		moveq	#0,d3
		move.b	obWidth(a0),d3
		addq.w	#2,d3
		btst	#status.player.x_flip,obStatus(a0)
		beq.s	.right
		neg.w	d3
.right:
		add.w	obX(a0),d3
		move.w	d3,d4
		move.w	obY(a0),-(sp)
		move.w	obHeight(a0),-(sp)
		moveq	#0,d0
		move.b	obHeight(a0),d0
		addq.w	#1,d0
		sub.w	d0,obY(a0)
		clr.b	obHeight(a0)
		bsr.w	ChkFloorEdge_Part2
		move.w	(sp)+,obHeight(a0)
		move.w	(sp)+,obY(a0)
		moveq	#1,d0
		add.b	obHeight(a0),d0
		cmp.w	d0,d1
		bls.s	.return
		moveq	#-1,d1
.return:	rts

Knuckles_Climb:
		move.w	obX(a0),d0
		cmp.w	knuckles_wall_x(a0),d0
		bne.w	Knuckles_LetGo
		btst	#status.player.on_object,obStatus(a0)
		bne.w	Knuckles_LetGo
		move.b	(v_jpadpresslogical).w,d0
		andi.b	#btnABC,d0
		bne.w	Knuckles_WallJump
		move.b	(v_jpadholdlogical).w,d0
		btst	#button_up,d0
		bne.s	.up
		; Check a rising floor even while idle. Keep the actual distance
		; in d1 until after the landing decision, separate from the animation.
		bsr.w	ChkFloorEdge
		tst.w	d1
		bmi.s	.floor
		btst	#button_down,(v_jpadholdlogical).w
		beq.s	.idle
		tst.w	d1
		beq.s	.floor
		moveq	#1,d4
		add.b	obHeight(a0),d4
		bsr.w	Knuckles_WallAtOffset
		tst.w	d1
		bne.w	Knuckles_LetGo
		addq.w	#1,obY(a0)
		moveq	#-1,d1
		bra.s	.animate
.floor:
		add.w	d1,obY(a0)
		move.b	d3,obAngle(a0)
		bra.w	Knuckles_Land
.idle:
		moveq	#0,d4
		bsr.w	Knuckles_WallAtOffset
		tst.w	d1
		bne.w	Knuckles_LetGo
		bra.w	Knuckles_LockPose
.up:
		move.w	(Camera_Min_Y_pos).w,d0
		bmi.s	.probe
		addi.w	#16,d0
		cmp.w	obY(a0),d0
		bge.w	Knuckles_LockPose
.probe:
		moveq	#1,d4
		add.b	obHeight(a0),d4
		neg.w	d4
		bsr.s	Knuckles_WallAtOffset
		cmpi.w	#4,d1
		bge.w	Knuckles_TryLedge
		tst.w	d1
		bne.w	Knuckles_LockPose
		move.w	default_y_radius(a0),d0
		move.w	obY(a0),d2
		subq.w	#1,d2
		bsr.w	Player_ProbeHeadroom
		bmi.w	Knuckles_LockPose
		subq.w	#1,obY(a0)
		moveq	#1,d1
.animate:
		subq.b	#1,knuckles_glide_turn(a0)
		bpl.w	Knuckles_LockPose
		moveq	#0,d0
		move.b	obAniFrame(a0),d0
		add.b	d1,d0
		bpl.s	.last
		moveq	#Knuckles_ClimbCount-1,d0
.last:
		cmpi.b	#Knuckles_ClimbCount,d0
		blo.s	.pose
		moveq	#0,d0
.pose:
		move.b	#3,knuckles_glide_turn(a0)
		move.b	d0,obAniFrame(a0)
		lea	.right(pc),a1
		btst	#status.player.x_flip,obStatus(a0)
		beq.s	.select
		lea	.left(pc),a1
.select:
		moveq	#0,d1
		move.b	(a1,d0.w),d1
		move.w	d1,obFrame(a0)
		bra.w	Knuckles_LockPose

; Direct frame IDs, outside the animation command decoder. Both hands
; meet the wall without shifting the player, camera or terrain probes.
.right:		dc.b	$89,$A1,$FB,$FC,$FD,$FE
.left:		dc.b	$78,$79,$7A,$7B,$7C,$7D
.end:
Knuckles_ClimbCount =	Knuckles_Climb.end-Knuckles_Climb.left

; One waist query shifted to the leading hand or foot, on the current path.
Knuckles_WallAtOffset:
		add.w	d4,obY(a0)
		btst	#status.player.x_flip,obStatus(a0)
		bne.s	.left
		bsr.w	sub_132EE
		bra.s	.done
.left:
		bsr.w	Sonic_HitWall
.done:
		sub.w	d4,obY(a0)
		rts

Knuckles_WallJump:
		move.w	#-$380,obVelY(a0)
		move.w	#$400,obVelX(a0)
		bchg	#status.player.x_flip,obStatus(a0)
		bne.s	.right
		neg.w	obVelX(a0)
.right:
		move.b	#1,jumping(a0)
		clr.b	knuckles_glide_flag(a0)
		bset	#status.player.rolling,obStatus(a0)
		move.b	#AniIDSonAni_Roll,obAnim(a0)
		bsr.w	Player_RollSize
		move.w	d0,obHeight(a0)
		move.w	#SndID_Jump,d0
		jmp	(PlaySound_Special).l

Knuckles_TryLedge:
		bsr.w	Knuckles_FindLip
		tst.w	d1
		bmi.w	Knuckles_LetGo
		move.w	obY(a0),d2
		add.w	d1,d2
		move.w	d2,d5		; align the first step even on a partial lip
		moveq	#1,d0
		add.b	obHeight(a0),d0
		add.b	default_y_radius(a0),d0
		sub.w	d0,d2
		move.w	d4,d3
		move.w	default_y_radius(a0),d0
		move.b	#$80,d1
		bsr.w	Player_ProbeShapeRoom
		bmi.w	Knuckles_LockPose
		move.w	d5,obY(a0)
		move.b	#Knuckles_Mantling,knuckles_glide_flag(a0)
		clr.b	knuckles_glide_turn(a0)
		bsr.w	Knuckles_RestoreShape
		clr.b	obTimeFrame(a0)
Knuckles_Ledge:
		tst.b	obTimeFrame(a0)
		bne.s	.return
		moveq	#0,d0
		move.b	knuckles_glide_turn(a0),d0
		lea	.steps(pc),a1
		cmpi.b	#Player_MiniHeight,default_y_radius(a0)
		bne.s	.pose
		lea	.mini(pc),a1
.pose:
		adda.w	d0,a1
		moveq	#0,d0
		move.b	(a1)+,d0
		move.w	d0,obFrame(a0)
		move.b	(a1)+,d1
		ext.w	d1
		btst	#status.player.x_flip,obStatus(a0)
		beq.s	.right
		neg.w	d1
.right:
		add.w	d1,obX(a0)
		move.b	(a1),d1
		ext.w	d1
		add.w	d1,obY(a0)
		move.b	#6,obTimeFrame(a0)
		addq.b	#3,knuckles_glide_turn(a0)
		cmpi.b	#.mini-.steps,knuckles_glide_turn(a0)
		bne.s	.return
		bra.w	Player_ResetOnFloor2	; honor Down at the top of the ledge
.return:	rts
; Frame, horizontal step toward the wall, vertical step. End at the lip
; plus the actual waist clearance, feet exactly one pixel above the top.
.steps:	dc.b	$7E,3,-3, $7F,8,-10, $80,-8,-12, $02,9,-5
.mini:	dc.b	$7E,2,-2, $7F,4,-5,  $80,-4,-6,  $02,5,-3

Knuckles_HoldPose:
		clr.b	obAniFrame(a0)
Knuckles_LockPose:
		move.w	#KnucklesAni_Glide<<8|KnucklesAni_Glide,obAnim(a0)
		move.b	#$20,obTimeFrame(a0)
Knuckles_RestoreShape:
		move.w	default_y_radius(a0),obHeight(a0)
		rts

; ---------------------------------------------------------------------------
; Subroutine to check for starting to charge a spindash
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; Sonic_Spindash:
Sonic_CheckSpindash:
		tst.b	spindash_flag(a0)
		bne.s	Sonic_UpdateSpindash
		cmpi.b	#AniIDSonAni_Duck,obAnim(a0)
		bne.s	.return
		move.b	(v_jpadpresslogical).w,d0
		andi.b	#btnABC,d0
		beq.s	.return
		move.b	#AniIDSonAni_Spindash,obAnim(a0)
		move.w	#SndID_SpindashRev,d0
		jsr	(PlaySound_Special).l
		move.b	#1,spindash_flag(a0)
		clr.w	spindash_counter(a0)
		bra.w	Sonic_SpindashGround
.return:
		rts

Sonic_UpdateSpindash:
		btst	#button_down,(v_jpadholdlogical).w
		bne.w	Sonic_ChargingSpindash
		bsr.w	Player_EnterRoll
		clr.b	spindash_flag(a0)
		moveq	#0,d0
		move.b	spindash_counter(a0),d0	; integer part of the 8.8 charge
		add.w	d0,d0
		move.w	Sonic_SpindashSpeeds(pc,d0.w),obInertia(a0)
		move.w	obInertia(a0),d0
		subi.w	#Sonic_SpindashMinSpeed,d0
		add.w	d0,d0
		neg.w	d0
		addi.w	#Sonic_SpindashCameraDelayMax<<8,d0
	if FixBugs
		lsr.w	#8,d0
		move.b	d0,(Horiz_scroll_delay_val).w
		move.b	(Sonic_Pos_Record_Index+1).w,(Horiz_scroll_delay_val+1).w
	else
		move.w	d0,(Horiz_scroll_delay_val).w
	endif
		btst	#status.player.x_flip,obStatus(a0)
		beq.s	.right
		neg.w	obInertia(a0)
.right:
		move.w	#SndID_SpindashRelease,d0
		jsr	(PlaySound_Special).l
		bsr.w	Player_InertiaToVelocity
		bra.s	Sonic_SpindashGround

Sonic_SpindashSpeeds:
		dc.w Sonic_SpindashMinSpeed
		dc.w Sonic_SpindashMinSpeed+Sonic_SpindashSpeedStep
		dc.w Sonic_SpindashMinSpeed+2*Sonic_SpindashSpeedStep
		dc.w Sonic_SpindashMinSpeed+3*Sonic_SpindashSpeedStep
		dc.w Sonic_SpindashMinSpeed+4*Sonic_SpindashSpeedStep
		dc.w Sonic_SpindashMinSpeed+5*Sonic_SpindashSpeedStep
		dc.w Sonic_SpindashMinSpeed+6*Sonic_SpindashSpeedStep
		dc.w Sonic_SpindashMinSpeed+7*Sonic_SpindashSpeedStep
		dc.w Sonic_SpindashMinSpeed+8*Sonic_SpindashSpeedStep

Sonic_ChargingSpindash:
		tst.w	spindash_counter(a0)
		beq.s	.press
		move.w	spindash_counter(a0),d0
		lsr.w	#Sonic_SpindashDecayShift,d0
		sub.w	d0,spindash_counter(a0)
		bhs.s	.press
		clr.w	spindash_counter(a0)
.press:
		move.b	(v_jpadpresslogical).w,d0
		andi.b	#btnABC,d0
		beq.s	Sonic_SpindashGround
		move.w	#AniIDSonAni_Spindash<<8,obAnim(a0)
		addi.w	#Sonic_SpindashChargeStep,spindash_counter(a0)
		cmpi.w	#Sonic_SpindashMaxCharge,spindash_counter(a0)
		blo.s	.rev
		move.w	#Sonic_SpindashMaxCharge,spindash_counter(a0)
.rev:
		jsr	(PlaySound_Spindash).l

Sonic_SpindashGround:
		addq.l	#4,sp			; skip the rest of MdNormal on start, charge and release
		bsr.w	Player_ResetScr
		bsr.w	Player_LevelBound
		bra.w	AnglePos			; follow the ground while charging


Sonic_SlopeResist:
		move.b	obAngle(a0),d0
		addi.b	#$60,d0
		cmpi.b	#$C0,d0
		bhs.s	.return
		move.b	obAngle(a0),d0
		jsr	(CalcSine).l
		muls.w	#$20,d0
		asr.l	#8,d0
		tst.w	obInertia(a0)
		beq.s	.standing
		bmi.s	.add
		tst.w	d0
		beq.s	.return
.add:
		add.w	d0,obInertia(a0)
.return:
		rts
.standing:
		mvabs.w	d0,d1
		cmpi.w	#Sonic_SlopeStandingThreshold,d1
		blo.s	.return
		add.w	d0,obInertia(a0)
		rts


Sonic_RollRepel:
		move.b	obAngle(a0),d0
		addi.b	#$60,d0
		cmpi.b	#$C0,d0
		bhs.s	locret_1045E
		move.b	obAngle(a0),d0
		jsr	(CalcSine).l
		muls.w	#$50,d0
		asr.l	#8,d0
		tst.w	obInertia(a0)
		bmi.s	loc_10454
		tst.w	d0
		bpl.s	loc_1044E
		asr.l	#2,d0

loc_1044E:
		add.w	d0,obInertia(a0)
		rts
; ---------------------------------------------------------------------------

loc_10454:
		tst.w	d0
		bmi.s	loc_1045A
		asr.l	#2,d0

loc_1045A:
		add.w	d0,obInertia(a0)

locret_1045E:
		rts
; End of function Sonic_RollRepel


; =============== S U B R O U T I N E =======================================


Sonic_SlopeRepel:
		tst.b	stick_to_convex(a0)
		bne.s	.return
		tst.b	move_lock(a0)
		bne.s	.locked
		move.b	obAngle(a0),d0
		addi.b	#$18,d0
		cmpi.b	#$30,d0
		blo.s	.return
		mvabs.w	obInertia(a0),d0
		cmpi.w	#Sonic_SlopeDetachSpeed,d0
		bhs.s	.return
		move.b	#Sonic_SlopeLockTime,move_lock(a0)
		move.b	obAngle(a0),d0
		addi.b	#$30,d0
		cmpi.b	#$60,d0
		blo.s	.slide
		bset	#status.player.in_air,obStatus(a0)
.return:
		rts
.slide:
		cmpi.b	#$30,d0
		blo.s	.left
		addi.w	#Sonic_SlopeSlipStep,obInertia(a0)
		rts
.left:
		subi.w	#Sonic_SlopeSlipStep,obInertia(a0)
		rts
.locked:
		subq.b	#1,move_lock(a0)
		rts


Tails_JumpAngle:
Sonic_JumpAngle:
		move.b	obAngle(a0),d0	; get Sonic's angle
		beq.s	loc_104BC	; if already 0, branch
		bpl.s	loc_104B2	; if higher than 0, branch
		addq.b	#2,d0		; increase angle
		bhs.s	loc_104B8
		moveq	#0,d0
		bra.s	loc_104B8
; ---------------------------------------------------------------------------

loc_104B2:
		subq.b	#2,d0		; decrease angle
		bhs.s	loc_104B8
		moveq	#0,d0

loc_104B8:
		move.b	d0,obAngle(a0)

loc_104BC:
		move.b	flip_angle(a0),d0
		beq.s	.return
		tst.w	obInertia(a0)
		bmi.s	loc_104E0
		move.b	flip_speed(a0),d1
		add.b	d1,d0
		bhs.s	+
		subq.b	#1,flips_remaining(a0)
		bhs.s	+
		moveq	#0,d0
		move.b	d0,flips_remaining(a0)
+
		move.b	d0,flip_angle(a0)
.return:	rts
; ---------------------------------------------------------------------------

loc_104E0:
		move.b	flip_speed(a0),d1
		sub.b	d1,d0
		bhs.s	loc_104F6
		subq.b	#1,flips_remaining(a0)
		bhs.s	loc_104F6
		moveq	#0,d0
		move.b	d0,flips_remaining(a0)

loc_104F6:
		move.b	d0,flip_angle(a0)
		rts
; End of function Sonic_JumpAngle


; =============== S U B R O U T I N E =======================================

; Sonic_Floor:
Sonic_DoLevelCollision:
		pea	Player_ResetOnFloor(pc)
		bra.w	Player_AirCollision
; End of function Sonic_DoLevelCollision


; =============== S U B R O U T I N E =======================================


; Let Sonic rebound from an active bubble dive before resetting the player.
Player_ResetOnFloor:
		cmpi.b	#4,obRoutine(a0)
		bhs.s	Player_ResetOnFloor2
		tst.b	character_id(a0)
		bne.s	Player_ResetOnFloor2
		tst.b	double_jump_flag(a0)
		beq.s	Player_ResetOnFloor2
		btst	#obStatusSecondary_hasBubbleShield,obStatusSecondary(a0)
		beq.s	Player_ResetOnFloor2
		btst	#obStatusSecondary_hasShield,obStatusSecondary(a0)
		bne.w	Sonic_BubbleBounce

; Reset on landing without triggering a shield ability.
Player_ResetOnFloor2:
		clr.b	player_air_follow(a0)
		clr.b	double_jump_flag(a0)
		tst.b	spindash_flag(a0)
		bne.s	.reset			; forced rolls retain their ball and animation
		bsr.s	Player_LandingPose
.reset:
		; Clear airborne and pushing flags together, preserving all other status bits.
		andi.b	#$FF-((1<<status.player.in_air)|(1<<status.player.pushing)),obStatus(a0)
		; Roll-jump locking stays removed; rolling jumps retain air control.
		clr.b	jumping(a0)
		cmpa.w	#v_player,a0
		bne.s	.keep_combo		; a sidekick landing cannot end the leader's chain
		clr.w	(v_itembonus).w
.keep_combo:
		clr.b	flip_angle(a0)
		clr.b	flip_turned(a0)
		clr.b	flips_remaining(a0)
		clr.b	scroll_delay_counter(a0)
		rts

; Choose the landing pose before expanding the player's collision shape.
; Use the landing player's logical input, including companion AI.
; Do not repeat the roll sound when continuing an existing airborne roll.
Player_LandingPose:
		cmpi.b	#2,obRoutine(a0)
		bne.s	.normal
		tst.b	obControl(a0)
		bne.s	.normal
		tst.b	(f_slidemode).w
		bne.s	.normal
		btst	#status_secondary.sliding,obStatusSecondary(a0)
		bne.s	.normal
		; Inertia alone is not enough: slope/vertical contacts can retain
		; velocity. Select a stationary pose only at genuine rest.
		move.w	obInertia(a0),d0
		ext.l	d0
		or.l	obVelX(a0),d0
		beq.s	Player_LandingStandstill
		bsr.s	Player_LandingInput
		andi.b	#button_down_mask|button_left_mask|button_right_mask,d0
		cmpi.b	#button_down_mask,d0
		bne.s	.normal
		mvabs.w	obInertia(a0),d0
		cmpi.w	#Sonic_RollStartSpeed,d0
		blo.s	.normal
		btst	#status.player.rolling,obStatus(a0)
		beq.s	.enter
		move.b	#AniIDSonAni_Roll,obAnim(a0)
		rts
.enter:
		bsr.w	Player_EnterRoll
		move.w	#SndID_Roll,d0
		jmp	(PlaySound_Special).l
.normal:
		bsr.w	Player_RollLandingRoom
		bmi.s	Player_ApplyStandingShape.return
		; Room is clear: fall straight into the normal unroll.
Player_UnrollOnLanding:
		move.b	#AniIDSonAni_Walk,obAnim(a0)
Player_ApplyStandingShape:
		bclr	#status.player.rolling,obStatus(a0)
		move.w	default_y_radius(a0),d0
		cmp.w	obHeight(a0),d0		; a duck can also land without the roll bit
		bne.w	Player_Resize
.return:
		rts

Player_LandingInput:
		move.b	(v_jpadholdlogical).w,d0
		cmpa.w	#v_player2,a0
		bne.s	.return
		move.b	(v_jpadholdlogical2).w,d0
.return:
		rts

; Match the ordinary grounded look/duck rules, without running traction,
; camera scrolling or the ground ability handlers inside the landing callback.
; Keep the ball if expanding its current shape is unsafe.
Player_LandingStandstill:
		tst.b	move_lock(a0)
		bne.s	Player_LandingPose.normal
		move.b	obAngle(a0),d0
		addi.b	#$20,d0
		andi.b	#$C0,d0
		bne.s	Player_LandingPose.normal
		; A stationary roll can settle straight into a duck under a low roof.
		bsr.s	Player_LandingInput
		moveq	#AniIDSonAni_Wait,d1
		moveq	#button_left_mask|button_right_mask,d2
		and.b	d0,d2
		bne.s	.pose
		btst	#button_down,d0
		beq.s	.lookup
		bclr	#status.player.rolling,obStatus(a0)
		bra.w	Player_EnterDuck
.lookup:
		btst	#button_up,d0
		beq.s	.pose
		moveq	#AniIDSonAni_LookUp,d1
.pose:
		move.w	d1,-(sp)		; only standing poses need room to expand
		bsr.w	Player_RollLandingRoom
		move.w	(sp)+,d0
		tst.w	d1
		bmi.s	Player_ApplyStandingShape.return
		move.b	d0,obAnim(a0)
		bra.s	Player_ApplyStandingShape

; S3&K slope-directed bubble bounce. Keep the rolling radius; no stand/unroll
; cycle, and do not inherit an object's on-top latch after bouncing away.
Sonic_BubbleBounce:
		movem.l	d6/a1,-(sp)		; only this landing variant needs the sine/audio scratch
		clr.b	double_jump_flag(a0)
		move.b	#AirFollow_Boost,player_air_follow(a0)
		move.w	#$780,d2
		btst	#status.player.underwater,obStatus(a0)
		beq.s	.speed
		move.w	#$400,d2
.speed:
		moveq	#0,d0
		move.b	obAngle(a0),d0
		subi.b	#$40,d0
		jsr	(CalcSine).l
		muls.w	d2,d1
		asr.l	#8,d1
		add.w	d1,obVelX(a0)
		muls.w	d2,d0
		asr.l	#8,d0
		add.w	d0,obVelY(a0)
		bset	#status.player.in_air,obStatus(a0)
		bclr	#status.player.pushing,obStatus(a0)
		bclr	#status.player.on_object,obStatus(a0)
		move.b	#1,jumping(a0)
		clr.b	stick_to_convex(a0)
		move.b	#AniIDSonAni_Roll,obAnim(a0)
		clr.w	(v_itembonus).w
		move.b	#2,(v_shieldobj+obAnim).w
		move.w	#SndID_BubbleAttack,d0
		jsr	(PlaySound_Special).l
		movem.l	(sp)+,d6/a1
		rts

; ---------------------------------------------------------------------------

Obj01_Hurt:
		bsr.w	Player_ChkInvincibility
		bsr.w	Player_ChkSpeedShoes
		movem.w	obVelX(a0),d0/d2			; load xy speed
		lsl.l	#8,d0					; shift velocity to line up with the middle 16 bits of the 32-bit position
		lsl.l	#8,d2					; shift velocity to line up with the middle 16 bits of the 32-bit position
		add.l	d0,obX(a0)				; add to x-axis position ; note this affects the subpixel position x_sub(a0) = 2+x_pos(a0)
		add.l	d2,obY(a0)				; add to y-axis position ; note this affects the subpixel position y_sub(a0) = 2+y_pos(a0)
		addi.w	#$30,obVelY(a0)
		btst	#6,obStatus(a0)
		beq.s	loc_1077E
		subi.w	#$20,obVelY(a0)

loc_1077E:
		tst.w	(Camera_Min_Y_pos).w
		bpl.s	.no_wrap
		andi.w	#Level_YWrapMask,obY(a0)
.no_wrap:
		bsr.w	Sonic_HurtStop
		bsr.w	Player_LevelBound
		bsr.w	Sonic_RecordPos
		bsr.w	Sonic_Water
		bsr.w	Sonic_Animate
		bsr.w	LoadSonicDynPLC
		jmp	(DisplaySprite).l

; =============== S U B R O U T I N E =======================================


Sonic_HurtStop:
		tst.b	(Pit_death_disabled).w
		bne.s	.collision
		; a2 needs to be set here, otherwise KillCharacter
		; will access a dangling pointer!
		movea.l	a0,a2
		move.w	(Camera_Max_Y_pos).w,d0
		; The original code does not consider that the camera boundary
		; may be in the middle of lowering itself, which is why going
		; down the S-tunnel in Green Hill Zone Act 1 fast enough can
		; kill Sonic.
		move.w	(Camera_Max_Y_pos_target).w,d1
		cmp.w	d0,d1
		blo.s	.skip
		move.w	d1,d0
.skip:
		addi.w	#224,d0
		cmp.w	obY(a0),d0
		blo.w	KillCharacter
.collision:
		bsr.w	Sonic_DoLevelCollision
		btst	#1,obStatus(a0)	; in_air
		bne.s	.return
		moveq	#0,d0
		move.w	d0,obVelY(a0)
		move.w	d0,obVelX(a0)
		move.w	d0,obInertia(a0)
		move.b	d0,obControl(a0)
		move.b	#AniIDSonAni_Walk,obAnim(a0)
		move.w	#$100,obPriority(a0)
		subq.b	#2,obRoutine(a0)
		move.b	#Player_HurtFlashTime,flashtime(a0)
		move.b	d0,spindash_flag(a0)
.return:	rts
; End of function Sonic_HurtStop

; ---------------------------------------------------------------------------
Obj01_Dead:
		move.b	#1,(Deform_lock).w		; hold the camera during the death fall
		clr.b	spindash_flag(a0)
		move.w	(Camera_Y_pos).w,d0
		addi.w	#Sonic_DeathScreenMargin,d0
		cmp.w	obY(a0),d0
		blt.s	Player_GameOver

Player_DeathFall:
		jsr	(ObjectMoveAndFall).l
		cmpi.b	#CharacterID_Tails,character_id(a0)
		beq.w	Tails_DeathAnimate
		bsr.w	Sonic_RecordPos
		bsr.w	Sonic_Animate
		bsr.w	LoadSonicDynPLC
		jmp	(DisplaySprite).l

; Below the screen, retire the primary exactly as Flash_End does. Keep
; the dead state for the camera and other objects, with no player dispatch.
Player_GameOver:
		clr.l	code(a0)
		addq.b	#2,obRoutine(a0)
		clr.b	(f_timecount).w
		addq.b	#1,(f_lifecount).w
		tst.b	(v_lives).w
		beq.s	.game_over		; never wrap an empty life counter to $FF
		subq.b	#1,(v_lives).w
		beq.s	.game_over
		tst.b	(f_timeover).w
		bne.s	.time_over
		move.l	#Player_RestartCountdown,(v_restarttimer+code).w
		move.b	#60+1,(v_restarttimer+obTimeFrame).w	; slot 2 also runs this tick
		rts

.game_over:
		clr.b	(f_timeover).w			; last life takes priority over a timeout
		moveq	#0,d0				; GAME / OVER
		bra.s	.load_card
.time_over:
		moveq	#2,d0				; TIME / OVER
.load_card:
		move.b	#PlayerInputLock_Over,(f_lockctrl).w
		move.l	#GameOver,(v_gameovertext1).w
		move.l	#GameOver,(v_gameovertext2).w
		move.w	d0,(v_gameovertext1+obFrame).w
		addq.w	#1,d0
		move.w	d0,(v_gameovertext2+obFrame).w
		clr.w	(v_jpadholdlogical).w
		clr.w	(v_jpadholdlogical2).w
		move.w	#MusID_GameOver,d0
		jsr	(PlaySound).l
		move.b	#PlayerEffects_GameOverLoaded,(v_shieldobj+effect_loaded_frame).w
		moveq	#plcid_GameOver,d0
		jmp	(LoadPLC).l
; End of function Player_GameOver

; ---------------------------------------------------------------------------
; =============== S U B R O U T I N E =======================================


Sonic_Animate:
		lea	SonicAniData(pc),a1
		tst.b	character_id(a0)
		beq.s	.selected
		lea	AniKnuckles_(pc),a1
.selected:
		moveq	#0,d0			; Get current animation
		move.b	obAnim(a0),d0
		cmp.b	obPrevAni(a0),d0	; has animation changed?
		beq.s	SAnim_Do		; if not, branch
		move.b	d0,obPrevAni(a0)	; set previous animation
		clr.b	obAniFrame(a0)		; reset animation frame
		clr.b	obTimeFrame(a0)		; reset frame duration
		bclr	#5,obStatus(a0)		; clear pushing flag

SAnim_Do:
		add.w	d0,d0
		move.w	(a1,d0.w),d1
		move.b	(a1,d1.w),d0
		bmi.s	SAnim_WalkRun		; keep the character table for speed selection
		adda.w	d1,a1
PlayerAnim_Timed:
		move.b	obStatus(a0),d1
		andi.b	#1,d1
		andi.b	#$FC,obRender(a0)
		or.b	d1,obRender(a0)
		subq.b	#1,obTimeFrame(a0)	; subtract 1 from frame duration
		bpl.s	SAnim_Delay		; if time remains, branch
		move.b	d0,obTimeFrame(a0)	; load frame duration
		; fall through
; -------------------------------------------------------------------------
PlayerAnim_NextFrame:
		moveq	#0,d0
		moveq	#0,d1
		move.b	obAniFrame(a0),d1
		move.b	1(a1,d1.w),d0
		cmpi.b	#$FC,d0			; high-numbered poses below $FC are still frames
		bhs.s	SAnim_End_FF
SAnim_Next:
		move.w	d0,obFrame(a0)		; load sprite number
		addq.b	#1,obAniFrame(a0)	; next frame number
SAnim_Delay:	rts
; ---------------------------------------------------------------------------
SAnim_End_FF:
		addq.b	#1,d0			; is the end flag = $FF?
		bne.s	SAnim_End_FE		; if not, branch
		clr.b	obAniFrame(a0)		; restart the animation
		move.b	1(a1),d0		; read sprite number
		bra.s	SAnim_Next
; ---------------------------------------------------------------------------
SAnim_End_FE:
		addq.b	#1,d0			; is the end flag = $FE?
		bne.s	SAnim_End_FD		; if not, branch
		move.b	2(a1,d1.w),d0		; read the next byte in the script
		sub.b	d0,obAniFrame(a0)	; jump back d0 bytes in the script
		sub.b	d0,d1
		move.b	1(a1,d1.w),d0		; read sprite number
		bra.s	SAnim_Next
; ---------------------------------------------------------------------------
SAnim_End_FD:
		addq.b	#1,d0			; is the end flag = $FD?
		bne.s	SAnim_End		; if not, branch
		move.b	2(a1,d1.w),obAnim(a0)	; read next byte, run that animation
SAnim_End:	rts
; ---------------------------------------------------------------------------

SAnim_WalkRun:
		addq.b	#1,d0		; is the start flag = $FF?
		bne.w	SAnim_Roll	; if not, branch
		moveq	#0,d0		; is animation walking/running?
		move.b	flip_angle(a0),d0; if not, branch
		bne.w	SAnim_Tumble
		moveq	#0,d1
		move.b	obAngle(a0),d0	; get Sonic's angle
		ble.s	.notoffbyone
		subq.b	#1,d0
.notoffbyone:	move.b	obStatus(a0),d2
		andi.b	#1<<status.player.x_flip,d2	; is Sonic mirrored horizontally?
		bne.s	.flip				; if yes, branch
		not.b	d0				; reverse angle
.flip:
		addi.b	#$10,d0		; add $10 to angle
		bpl.s	.noinvert	; if angle is $0-$7F, branch
		moveq	#1<<render_flags.x_flip|1<<render_flags.y_flip,d1
.noinvert:
		andi.b	#~(1<<render_flags.x_flip|1<<render_flags.y_flip),obRender(a0)
		eor.b	d1,d2
		or.b	d2,obRender(a0)
		btst	#status.player.pushing,obStatus(a0)
		bne.w	SAnim_Push
		lsr.b	#4,d0
		andi.b	#6,d0
		mvabs.w	obInertia(a0),d2
		btst	#status_secondary.sliding,obStatusSecondary(a0)
		beq.s	+
		add.w	d2,d2
+
		cmpi.w	#$600,d2
		blo.s	.walk
		adda.w	AniIDSonAni_Run*2(a1),a1
		bra.s	+
.walk:
		adda.w	AniIDSonAni_Walk*2(a1),a1
		add.b	d0,d0
+
		add.b	d0,d0
		move.b	d0,d3
		moveq	#0,d1
		move.b	obAniFrame(a0),d1
		move.b	1(a1,d1.w),d0
		cmpi.b	#-1,d0
		bne.s	+
		clr.b	obAniFrame(a0)
		move.b	1(a1),d0
+
		add.b	d3,d0
		move.w	d0,obFrame(a0)
		subq.b	#1,obTimeFrame(a0)
		bpl.s	.return
		neg.w	d2
		addi.w	#$800,d2
		bpl.s	+
		moveq	#0,d2
+
		lsr.w	#8,d2
		move.b	d2,obTimeFrame(a0)
		addq.b	#1,obAniFrame(a0)
.return:	rts
; ---------------------------------------------------------------------------

SAnim_Tumble:
		moveq	#$5F,d3		; Sonic 2 body frames
		tst.b	character_id(a0)
		beq.s	PlayerAnim_Tumble
		move.w	#KnucklesFrame_TumbleFirst,d3
PlayerAnim_Tumble:
		move.b	flip_angle(a0),d0
		moveq	#0,d1
		move.b	obStatus(a0),d2
		andi.b	#1,d2
		bne.s	SAnim_Tumble_Left
		andi.b	#~(1<<render_flags.x_flip|1<<render_flags.y_flip),obRender(a0)
		addi.b	#$B,d0
		divu.w	#$16,d0
		add.b	d3,d0
		move.w	d0,obFrame(a0)
		clr.b	obTimeFrame(a0)
		rts
; ---------------------------------------------------------------------------

SAnim_Tumble_Left:
		andi.b	#$FC,obRender(a0)
		tst.b	flip_turned(a0)
		beq.s	+
		ori.b	#1<<render_flags.x_flip,obRender(a0)
		addi.b	#$B,d0
		bra.s	++
; ===========================================================================

+
		ori.b	#1<<render_flags.x_flip|1<<render_flags.y_flip,obRender(a0)
		neg.b	d0
		addi.b	#$8F,d0

+
		divu.w	#$16,d0
		add.b	d3,d0
		move.w	d0,obFrame(a0)
		clr.b	obTimeFrame(a0)
		rts
; ---------------------------------------------------------------------------

SAnim_Roll:
		subq.b	#1,obTimeFrame(a0)	; subtract 1 from frame duration
		bpl.w	SAnim_End		; if time remains, branch
		addq.b	#1,d0			; is the start flag = $FE?
		bne.s	SAnim_Push		; if not, branch
		mvabs.w	obInertia(a0),d2
		cmpi.w	#$600,d2
		blo.s	.slow
		adda.w	AniIDSonAni_Roll2*2(a1),a1
		bra.s	+
.slow:
		adda.w	AniIDSonAni_Roll*2(a1),a1
+
		neg.w	d2
		addi.w	#$400,d2
		bpl.s	+
		moveq	#0,d2
+
		lsr.w	#8,d2
		move.b	d2,obTimeFrame(a0)
		move.b	obStatus(a0),d1
		andi.b	#1,d1
		andi.b	#~(1<<render_flags.x_flip|1<<render_flags.y_flip),obRender(a0)
		or.b	d1,obRender(a0)
		bra.w	PlayerAnim_NextFrame
; ---------------------------------------------------------------------------

SAnim_Push:
		; Ground-angle flips must not survive an animation-delay return.
		move.b	obStatus(a0),d1
		andi.b	#1,d1
		andi.b	#~(1<<render_flags.x_flip|1<<render_flags.y_flip),obRender(a0)
		or.b	d1,obRender(a0)
		subq.b	#1,obTimeFrame(a0)	; subtract 1 from frame duration
		bpl.w	SAnim_End		; if time remains, branch
		move.w	obInertia(a0),d2
		bmi.s	+
		neg.w	d2
+
		addi.w	#$800,d2
		bpl.s	+
		moveq	#0,d2
+
		lsr.w	#6,d2
		move.b	d2,obTimeFrame(a0)
		adda.w	AniIDSonAni_Push*2(a1),a1
		bra.w	PlayerAnim_NextFrame
; End of function Sonic_Animate
; ===========================================================================
; ---------------------------------------------------------------------------
; Animation script - Sonic
; ---------------------------------------------------------------------------
		include "animations/Knuckles.asm"

; off_1B618:
SonicAniData:			offsetTable
SonAni_Walk_ptr:		offsetTableEntry.w SonAni_Walk		;  0 ;   0
SonAni_Run_ptr:			offsetTableEntry.w SonAni_Run		;  1 ;   1
SonAni_Roll_ptr:		offsetTableEntry.w SonAni_Roll		;  2 ;   2
SonAni_Roll2_ptr:		offsetTableEntry.w SonAni_Roll2		;  3 ;   3
SonAni_Push_ptr:		offsetTableEntry.w SonAni_Push		;  4 ;   4
SonAni_Wait_ptr:		offsetTableEntry.w SonAni_Wait		;  5 ;   5
SonAni_Balance_ptr:		offsetTableEntry.w SonAni_Balance	;  6 ;   6
SonAni_LookUp_ptr:		offsetTableEntry.w SonAni_LookUp	;  7 ;   7
SonAni_Duck_ptr:		offsetTableEntry.w SonAni_Duck		;  8 ;   8
SonAni_Spindash_ptr:		offsetTableEntry.w SonAni_Spindash	;  9 ;   9
SonAni_Blink_ptr:		offsetTableEntry.w SonAni_Blink		; 10 ;  $A
SonAni_GetUp_ptr:		offsetTableEntry.w SonAni_GetUp		; 11 ;  $B
SonAni_Balance2_ptr:		offsetTableEntry.w SonAni_Balance2	; 12 ;  $C
SonAni_Stop_ptr:		offsetTableEntry.w SonAni_Stop		; 13 ;  $D
SonAni_Float_ptr:		offsetTableEntry.w SonAni_Float		; 14 ;  $E
SonAni_Float2_ptr:		offsetTableEntry.w SonAni_Float2	; 15 ;  $F
SonAni_Spring_ptr:		offsetTableEntry.w SonAni_Spring	; 16 ; $10
SonAni_Hang_ptr:		offsetTableEntry.w SonAni_Hang		; 17 ; $11
SonAni_Dash2_ptr:		offsetTableEntry.w SonAni_Dash2		; 18 ; $12
SonAni_Dash3_ptr:		offsetTableEntry.w SonAni_Dash3		; 19 ; $13
SonAni_Hang2_ptr:		offsetTableEntry.w SonAni_Hang2		; 20 ; $14
SonAni_Bubble_ptr:		offsetTableEntry.w SonAni_Bubble	; 21 ; $15
SonAni_DeathBW_ptr:		offsetTableEntry.w SonAni_DeathBW	; 22 ; $16
SonAni_Drown_ptr:		offsetTableEntry.w SonAni_Drown		; 23 ; $17
SonAni_Death_ptr:		offsetTableEntry.w SonAni_Death		; 24 ; $18
SonAni_Hurt_ptr:		offsetTableEntry.w SonAni_Hurt		; 25 ; $19
SonAni_Hurt2_ptr:		offsetTableEntry.w SonAni_Hurt		; 26 ; $1A
SonAni_Slide_ptr:		offsetTableEntry.w SonAni_Slide		; 27 ; $1B
SonAni_Blank_ptr:		offsetTableEntry.w SonAni_Blank		; 28 ; $1C
SonAni_Balance3_ptr:		offsetTableEntry.w SonAni_Balance3	; 29 ; $1D
SonAni_Balance4_ptr:		offsetTableEntry.w SonAni_Balance4	; 30 ; $1E
SupSonAni_Transform_ptr:	offsetTableEntry.w SupSonAni_Transform	; 31 ; $1F
SonAni_Lying_ptr:		offsetTableEntry.w SonAni_Lying		; 32 ; $20
SonAni_LieDown_ptr:		offsetTableEntry.w SonAni_LieDown	; 33 ; $21
SonAni_Peelout_ptr:		offsetTableEntry.w SonAni_Peelout	; 34 ; $22
SonAni_Carried_ptr:		offsetTableEntry.w SonAni_Carried	; 35 ; $23
; ---------------------------------------------------------------------------
; --- Special animations (walk/run/roll/push) ---
; Sonic handles animations with a start value of $80 or greater separately.
; All special animations need to have EXACTLY 6 frames (plus one afEnd),
; animations that are too short have extra afEnd to pad to the same length.
; This is because the special animation handler switches between these
; animations without resetting the animation positon.
; ---------------------------------------------------------------------------
SonAni_Walk:	dc.b $FF, $F,$10,$11,$12,$13,$14, $D, $E,afEnd
	even
SonAni_Run:	dc.b $FF,$2D,$2E,$2F,$30,afEnd,afEnd,afEnd,afEnd,afEnd
	even
SonAni_Roll:	dc.b $FE,$3D,$41,$3E,$41,$3F,$41,$40,$41,afEnd
	even
SonAni_Roll2:	dc.b $FE,$3D,$41,$3E,$41,$3F,$41,$40,$41,afEnd
	even
SonAni_Push:	dc.b $FD,$48,$49,$4A,$4B,afEnd,afEnd,afEnd,afEnd,afEnd
	even
; ---------------------------------------------------------------------------
; --- Normal animations ---
; First byte denotes number of frames between each animation.
; Overview of animation flags (examples):
; 	dc.b afEnd  		; return to beginning of animation
; 	dc.b afBack, 5		; go back specified number of frames
; 	dc.b afChange, id_Surf	; switch to a different animation
; ---------------------------------------------------------------------------
SonAni_Wait:
	dc.b   5,  1,  1,  1,  1,  1,  1,  1,  1,  1,  1,  1,  1,  1,  1,  1
	dc.b   1,  1,  1,  1,  1,  1,  1,  1,  1,  1,  1,  1,  1,  1,  1,  2
	dc.b   3,  3,  3,  3,  3,  4,  4,  4,  5,  5,  5,  4,  4,  4,  5,  5
	dc.b   5,  4,  4,  4,  5,  5,  5,  4,  4,  4,  5,  5,  5,  6,  6,  6
	dc.b   6,  6,  6,  6,  6,  6,  6,  4,  4,  4,  5,  5,  5,  4,  4,  4
	dc.b   5,  5,  5,  4,  4,  4,  5,  5,  5,  4,  4,  4,  5,  5,  5,  6
	dc.b   6,  6,  6,  6,  6,  6,  6,  6,  6,  4,  4,  4,  5,  5,  5,  4
	dc.b   4,  4,  5,  5,  5,  4,  4,  4,  5,  5,  5,  4,  4,  4,  5,  5
	dc.b   5,  6,  6,  6,  6,  6,  6,  6,  6,  6,  6,  4,  4,  4,  5,  5
	dc.b   5,  4,  4,  4,  5,  5,  5,  4,  4,  4,  5,  5,  5,  4,  4,  4
	dc.b   5,  5,  5,  6,  6,  6,  6,  6,  6,  6,  6,  6,  6,  7,  8,  8
	dc.b   8,  9,  9,  9,afBack,  6
	even
SonAni_Balance:	dc.b   9,$CC,$CD,$CE,$CD,afEnd
	even
SonAni_LookUp:	dc.b   5, $B, $C,afBack,  1
	even
SonAni_Duck:	dc.b   5,$4C,$4D,afBack,  1
	even
SonAni_Spindash:dc.b   0,$42,$43,$42,$44,$42,$45,$42,$46,$42,$47,afEnd
	even
SonAni_Blink:	dc.b   1,  2,afChange,  0
	even
SonAni_GetUp:	dc.b   3, $A,afChange,  0
	even
SonAni_Balance2:dc.b   3,$C8,$C9,$CA,$CB,afEnd
	even
SonAni_Stop:	dc.b   5,$D1,$D2,$D3,$D4,afChange,  0	; halt/skidding animation
	even
SonAni_Float:	dc.b   7,$54,$59,afEnd
	even
SonAni_Float2:	dc.b   7,$54,$55,$56,$57,$58,afEnd
	even
SonAni_Spring:	dc.b   3,$DA,$DB,$DC,$DD,$DE
		dc.b   $DA,$DB,$DC,$DD,$DE
		dc.b   $DA,$DB,$DC,$DD,$DE
		dc.b   afChange,  0
	even
SonAni_Hang:	dc.b   1,$50,$51,afEnd
	even
SonAni_Dash2:	dc.b  $F,$43,$43,$43,afBack,  1
	even
SonAni_Dash3:	dc.b  $F,$43,$44,afBack,  1
	even
SonAni_Hang2:	dc.b $13,$6B,$6C,afEnd
	even
SonAni_Bubble:	dc.b  $B,$5A,$5A,$11,$12,afChange,  0	; breathe
	even
SonAni_DeathBW:	dc.b $20,$5E,afEnd			; (Now victory pose, frame 2) CHANGE ME
	even
SonAni_Drown:	dc.b $20,$5D,afEnd
	even
SonAni_Death:	dc.b $20,$5C,afEnd
	even
; These frames are airborne-aligned; the renderer offsets grounded Sonic
; slides without duplicating the mappings, cues or art.
SonAni_Hurt:	dc.b $40,$4E,afEnd
	even
SonAni_Slide:	dc.b   9,$4E,$4F,afEnd
	even
SonAni_Blank:	dc.b $77,  0,afChange,  0
	even
SonAni_Balance3:dc.b $13,$CF,$D0,afEnd
	even
SonAni_Balance4:dc.b   3,$C8,$C9,$CA,$CB,afBack,  4
	even
SonAni_Lying:	dc.b   9,  8,  9,afEnd
	even
SonAni_LieDown:	dc.b   3,  7,afChange,  0
	even
SonAni_Peelout:	dc.b $FF,$E2,$E3,$E4,$E5,afEnd,afEnd,afEnd,afEnd,afEnd	; TODO Implement
	even
; ---------------------------------------------------------------------------
; Animation script - Super Sonic
; (many of these point to the data above this)
; ---------------------------------------------------------------------------
SuperSonicAniData: offsetTable
	offsetTableEntry.w SupSonAni_Walk	;  0 ;   0
	offsetTableEntry.w SupSonAni_Run	;  1 ;   1
	offsetTableEntry.w SonAni_Roll		;  2 ;   2
	offsetTableEntry.w SonAni_Roll2		;  3 ;   3
	offsetTableEntry.w SupSonAni_Push	;  4 ;   4
	offsetTableEntry.w SupSonAni_Stand	;  5 ;   5
	offsetTableEntry.w SupSonAni_Balance	;  6 ;   6
	offsetTableEntry.w SonAni_LookUp	;  7 ;   7
	offsetTableEntry.w SupSonAni_Duck	;  8 ;   8
	offsetTableEntry.w SonAni_Spindash	;  9 ;   9
	offsetTableEntry.w SonAni_Blink		; 10 ;  $A
	offsetTableEntry.w SonAni_GetUp		; 11 ;  $B
	offsetTableEntry.w SonAni_Balance2	; 12 ;  $C
	offsetTableEntry.w SonAni_Stop		; 13 ;  $D
	offsetTableEntry.w SonAni_Float		; 14 ;  $E
	offsetTableEntry.w SonAni_Float2	; 15 ;  $F
	offsetTableEntry.w SonAni_Spring	; 16 ; $10
	offsetTableEntry.w SonAni_Hang		; 17 ; $11
	offsetTableEntry.w SonAni_Dash2		; 18 ; $12
	offsetTableEntry.w SonAni_Dash3		; 19 ; $13
	offsetTableEntry.w SonAni_Hang2		; 20 ; $14
	offsetTableEntry.w SonAni_Bubble	; 21 ; $15
	offsetTableEntry.w SonAni_DeathBW	; 22 ; $16
	offsetTableEntry.w SonAni_Drown		; 23 ; $17
	offsetTableEntry.w SonAni_Death		; 24 ; $18
	offsetTableEntry.w SonAni_Hurt		; 25 ; $19
	offsetTableEntry.w SonAni_Hurt		; 26 ; $1A
	offsetTableEntry.w SonAni_Slide		; 27 ; $1B
	offsetTableEntry.w SonAni_Blank		; 28 ; $1C
	offsetTableEntry.w SonAni_Balance3	; 29 ; $1D
	offsetTableEntry.w SonAni_Balance4	; 30 ; $1E
	offsetTableEntry.w SupSonAni_Transform	; 31 ; $1F
	offsetTableEntry.w SonAni_Peelout	; 32 ; $20

SupSonAni_Walk:		dc.b $FF,$77,$78,$79,$7A,$7B,$7C,$75,$76,afEnd
SupSonAni_Run:		dc.b $FF,$B5,$B9,afEnd,afEnd,afEnd,afEnd,afEnd,afEnd,afEnd
SupSonAni_Push:		dc.b $FD,$BD,$BE,$BF,$C0,afEnd,afEnd,afEnd,afEnd,afEnd
SupSonAni_Stand:	dc.b   7,$72,$73,$74,$73,afEnd
SupSonAni_Balance:	dc.b   9,$C2,$C3,$C4,$C3,$C5,$C6,$C7,$C6,afEnd
SupSonAni_Duck:		dc.b   5,$C1,afEnd
SupSonAni_Transform:	dc.b   2,$6D,$6D,$6E,$6E,$6F,$70,$71,$70,$71,$70,$71,$70,$71,afChange,  0
	even
; ---------------------------------------------------------------------------
; Sonic pattern loading subroutine
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||


LoadSonicDynPLC:
		move.w	obFrame(a0),d0
LoadSonicDynPLC_Frame:
		lea	(Sonic_LastLoadedDPLC).w,a3
		cmpi.w	#$FF,d0
		bhs.s	.load
		cmp.b	(a3),d0
		beq.s	.return			; stable pose needs no art or mapping setup
.load:
		move.w	#ArtTile_Sonic*tile_size,d4
		tst.b	character_id(a0)
		bne.s	.knuckles
		cmpi.l	#Map_MiniSonic,obMap(a0)
		beq.s	.mini
		lea	(SonicDynPLC).l,a2
		move.l	#Art_Sonic,d6
		jmp	(Load_DynamicPLC.uncached).l
.mini:
		lea	(MiniSonicDynPLC).l,a2
		move.l	#Art_MiniSonic,d6
		jmp	(Load_DynamicPLC.uncached).l
.knuckles:
		cmpi.l	#Map_MiniKnuckles,obMap(a0)
		bne.s	.full
		lea	(MiniKnucklesDynPLC).l,a2
		move.l	#Art_MiniKnuckles,d6
		jmp	(Load_DynamicPLC.uncached).l
.full:
		lea	(KnucklesDynPLC).l,a2
		move.l	#Art_Knuckles,d6
		jmp	(Load_DynamicPLC.uncached).l
.return:
		rts
; End of function LoadSonicDynPLC

