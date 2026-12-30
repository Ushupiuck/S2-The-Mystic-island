; ---------------------------------------------------------------------------
; Object 02 - S3&K Tails. Uses this engine's SST, collision and power-up state.
; Flight/swimming, carry and normal CPU behaviors are adapted from skdisasm
; 73de97c6b55055bcb8089c1d55d006b02136f163. Stage-specific cutscenes stay out.
; ---------------------------------------------------------------------------

Obj02:
		clr.b	player_unfolding(a0)
		clr.b	conveyor_applied(a0)
		cmpa.w	#v_player,a0		; companion Tails never gets Debug privileges
		bne.s	Obj02_Normal
		tst.w	(Debug_placement_mode).w
		beq.s	.check_entry
		jmp	(DebugMode).l
.check_entry:
		tst.b	(Debug_mode_flag).w
		beq.s	Obj02_Normal
		tst.b	(f_lockctrl).w
		bmi.s	Obj02_Normal
		tst.b	obRoutine(a0)			; initialization still runs before Debug entry
		beq.s	Obj02_Normal
		btst	#bitB,(v_jpadpress1).w
		beq.s	Obj02_Normal
		jmp	(Debug_Begin).l		; primary Tails can enter while normal, hurt or dying
Obj02_Normal:
		cmpi.b	#2,obRoutine(a0)		; ordinary updates skip the lifecycle table
		beq.w	Obj02_Control
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	Obj02_Index(pc,d0.w),d1
		jmp	Obj02_Index(pc,d1.w)
Obj02_Index:
		dc.w Obj02_Init-Obj02_Index
		dc.w Obj02_Control-Obj02_Index
		dc.w Obj02_Hurt-Obj02_Index
		dc.w Obj02_Dead-Obj02_Index

Obj02_Init:
		move.b	#2,obRoutine(a0)
		move.b	#tails_height,obHeight(a0)
		move.b	#tails_width,obWidth(a0)
		move.b	#tails_height,default_y_radius(a0)
		move.b	#tails_width,default_x_radius(a0)
		move.b	#CharacterID_Tails,character_id(a0)
		move.l	#Map_Tails,obMap(a0)
		move.b	#Map_Tails_height,height_pixels(a0)
		move.w	#make_art_tile(ArtTile_Tails,0,0),obGfx(a0)
		cmpa.w	#v_player,a0
		bne.s	.body_ready
		cmpi.w	#PlayerMode_TailsAndTails,(Player_mode).w
		bne.s	.body_ready
		move.w	#make_art_tile(ArtTile_Sonic,0,0),obGfx(a0)
.body_ready:
		move.w	#$100,obPriority(a0)
		move.b	#sprite_bound($18,Map_Tails_width),width_pixels(a0)
		move.b	#$84,obRender(a0)
		move.b	#$C,obTopSolidBit(a0)
		move.b	#$D,obLRBSolidBit(a0)
		cmpa.w	#v_player,a0
		bne.s	.companion_path
		jsr	(TimeWarp_SetPath).l
		bra.s	.primary
.companion_path:
		move.w	(v_player+obTopSolidBit).w,obTopSolidBit(a0)
		tst.w	(v_player+obGfx).w
		bpl.s	.primary
		ori.w	#high_priority,obGfx(a0)
.primary:
		jsr	(Player_RestoreSize).l
		movea.l	a0,a2
		jsr	(Player_UpdateSpeed).l
		bsr.w	CreatePlayerDust
		clr.b	flips_remaining(a0)
		move.b	#4,flip_speed(a0)
		move.b	#30,air_left(a0)
		cmpa.w	#v_player,a0
		bne.s	.air_ready
		move.w	#30,(v_air).w		; primary Tails uses the shared air counter too
.air_ready:
		clr.b	tails_flight_flag(a0)
		cmpa.w	#v_player,a0
		bne.s	.companion_init
		cmpi.w	#PlayerMode_TailsAndTails,(Player_mode).w
		beq.s	.primary_twin
.companion_init:
		clr.w	(Tails_CPU_idle_timer).w
		clr.w	(Tails_CPU_flight_timer).w
		clr.w	(Tails_CPU_reach_state).w
		clr.w	(Tails_CPU_routine).w
		clr.b	(Tails_CPU_auto_jump_flag).w
		clr.w	(Tails_CarryingPlayer_flag).w
		clr.b	(Tails_LastLoadedDPLC).w
		clr.b	(TailsTails_LastLoadedDPLC).w	; reset body and tail caches together
		bsr.w	Tails_ResetHistory
		lea	(v_player2tails).w,a1
		bra.s	.tail_init
.primary_twin:
		st	(Sonic_LastLoadedDPLC).w
		st	(Tails_PrimaryTailCache).w
		jsr	(Sonic_ResetPositionHistory).l
		lea	(v_player1tails).w,a1
.tail_init:
		move.l	#TailsTails,code(a1)
		clr.b	obRoutine(a1)
		move.w	a0,obParent(a1)
		move.b	#-1,objoff_38(a1)
		; Run the first update now, so body art and the separate tail are ready
		; together before the first Render_Sprites, as with Sonic's initialization.

		bra.s	Obj02_Control

Obj02_Modes:
		dc.w Obj02_MdNormal-Obj02_Modes
		dc.w Obj02_MdJump-Obj02_Modes
		dc.w Obj02_MdRoll-Obj02_Modes
		dc.w Obj02_MdJump-Obj02_Modes

Obj02_Control:
.normal:
		bsr.w	Tails_SelectSpeedBank
		bsr.w	Tails_Control
		move.b	(v_jpadholdlogical2).w,d6
		jsr	(WindTunnel_Player).l
		tst.b	d0
		bne.s	.update
		btst	#0,obControl(a0)
		bne.s	.update
		cmpa.w	#v_player,a0
		bne.s	.movement
		btst	#0,(f_playerctrl).w
		bne.s	.update
.movement:
		moveq	#6,d0
		and.b	obStatus(a0),d0		; airborne and rolling state bits
		move.w	Obj02_Modes(pc,d0.w),d1
		jsr	Obj02_Modes(pc,d1.w)
.update:
		tst.w	(Camera_Min_Y_pos).w
		bpl.s	.no_wrap
		andi.w	#Level_YWrapMask,obY(a0)
.no_wrap:
		btst	#0,obControl(a0)
		beq.s	+
		clr.b	tails_flight_flag(a0)	; an object lock also cancels manual flight, as in S3&K
+
		; Resolve one grip after both actors have moved and read their pads.
		cmpa.w	#v_player2,a0
		bne.s	.display
		tst.b	tails_flight_flag(a0)
		bne.s	.carry
		tst.b	(Tails_CarryingPlayer_flag).w
		bne.s	.carry
		cmpi.w	#PlayerMode_TailsAndTails,(Player_mode).w
		bne.s	.display
.carry:
		bsr.w	Tails_UpdateCarry
.display:
		bsr.w	Tails_Display
		bsr.w	RecordTailsMoves
		bsr.w	Tails_Water
		move.b	(Primary_Angle).w,next_tilt(a0)
		move.b	(Secondary_Angle).w,tilt(a0)
		move.b	(f_wtunnelmode).w,d0
		cmpa.w	#v_player,a0
		beq.s	+
		lsr.b	#1,d0
+
		btst	#0,d0
		beq.s	+
		tst.b	obAnim(a0)
		bne.s	+
		move.b	obPrevAni(a0),obAnim(a0)
+
		btst	#1,obControl(a0)
		bne.s	.touch
		bsr.w	Tails_Animate
		bsr.w	LoadTailsDynPLC
.touch:
		move.b	obControl(a0),d0
		andi.b	#$A0,d0
		bne.s	.return
		jsr	(TouchResponse).l
.return:
		rts
Tails_Display:
		move.b	flashtime(a0),d0
		beq.s	.show
		subq.b	#1,flashtime(a0)
		lsr.b	#3,d0
		bcs.s	.show
		st	tails_hidden(a0)		; the tail still animates/uploads while hidden
		bra.w	Obj01_Display.effects	; shared power-up timers; no second flash decrement
.show:
		clr.b	tails_hidden(a0)
		bra.w	Obj01_Display		; queue the body and update its power-up timers

; Physical controller 2 remains intact. AI only writes its logical copy.
Tails_Control:
		cmpa.w	#v_player,a0
		bne.s	.partner
		tst.b	(f_lockctrl).w
		bne.s	.primary_locked
		move.w	(v_jpadhold1).w,d0
		move.w	d0,(v_jpadholdlogical2).w
		move.w	d0,(v_jpadholdlogical).w
.return:
		rts
.primary_locked:
		move.w	(v_jpadholdlogical).w,(v_jpadholdlogical2).w
		rts
.partner:
		tst.b	(f_lockctrl).w
		bne.s	.locked			; scripted exit / over-screen overrides controller 2 and AI
		move.w	(v_jpadhold2).w,d0
		move.w	d0,(v_jpadholdlogical2).w
		andi.w	#(btnUp|btnDn|btnL|btnR|btnABC)<<8,d0
		beq.s	.cpu
		move.w	#Tails_CPU_ManualTime,(Tails_CPU_idle_timer).w
.cpu:
		cmpi.b	#Tails_CarryingP2,(Tails_CarryingPlayer_flag).w
		beq.s	.return			; only physical pad 2 can jump out of the grip
		lea	(v_player).w,a1
		move.w	(Tails_CPU_routine).w,d0
		cmpi.w	#8,d0
		bhi.s	.init
		move.w	.index(pc,d0.w),d0
		jmp	.index(pc,d0.w)
.index:
		dc.w .init-.index
		dc.w Tails_Catch_Up_Flying-.index
		dc.w Tails_FlySwim_Unknown-.index
		dc.w TailS3_loc_13D4A-.index
		dc.w TailS3_loc_13F40-.index
.init:
		move.w	#6,(Tails_CPU_routine).w
		clr.b	obControl(a0)
		rts
.locked:
		move.w	(v_jpadholdlogical).w,(v_jpadholdlogical2).w
		clr.w	(Tails_CPU_idle_timer).w
		clr.w	(Tails_CPU_reach_state).w
		tst.b	(f_lockctrl).w
		bmi.s	.return			; drowning / over-screen supplies neutral input
		clr.b	tails_flight_flag(a0)
		tst.b	obControl(a0)
		bpl.s	.return
		move.w	#6,(Tails_CPU_routine).w
		clr.b	obControl(a0)		; let a catching-up companion land and run right
		rts

; Detach before changing to flight, including bridges and moving platforms.
; a1 remains the lead player; the indexed standing parent is returned in a3.
Tails_DetachStandingObject:
		bclr	#status.player.on_object,obStatus(a0)
		beq.s	.return
		jsr	(Player_GetStandingObject).l
		tst.l	code(a3)
		beq.s	.return
		cmpa.w	#v_player,a0
		beq.s	.primary
		bclr	#status.npc.p2_standing,obStatus(a3)
		rts
.primary:
		bclr	#status.npc.p1_standing,obStatus(a3)
.return:
		rts

Tails_ResetHistory:
		cmpa.w	#v_player,a0
		bne.s	.history
		cmpi.w	#PlayerMode_TailsAndTails,(Player_mode).w
		beq.w	Sonic_ResetPositionHistory
.history:
		lea	(Tails_Pos_Record_Buf).w,a1
		move.w	#bytesToLcnt(Tails_Pos_Record_Buf_End-Tails_Pos_Record_Buf),d0
.loop:
		move.w	obX(a0),(a1)+
		move.w	obY(a0),(a1)+
		dbf	d0,.loop
		clr.w	(Tails_Pos_Record_Index).w
		cmpa.w	#v_player,a0
		bne.s	.return
		jmp	(Sonic_ResetPositionHistory).l
.return:
		rts
RecordTailsMoves:
		cmpa.w	#v_player,a0
		bne.s	.history
		cmpi.w	#PlayerMode_TailsAndTails,(Player_mode).w
		beq.w	Sonic_RecordPos
.history:
		move.w	(Tails_Pos_Record_Index).w,d0
		lea	(Tails_Pos_Record_Buf).w,a1
		move.w	obX(a0),(a1,d0.w)
		move.w	obY(a0),2(a1,d0.w)
		addq.b	#4,(Tails_Pos_Record_Index+1).w
		jmp	(Sonic_RecordPos).l	; primary Tails also owns the shared camera history

; Springs, Debug and damage can interrupt either end of a grip. Preserve
; the caller's object registers and any newer control lock on the passenger.
Tails_ReleaseCarry:
		tst.b	(Tails_CarryingPlayer_flag).w
		beq.s	.return
		move.l	a1,-(sp)
		lea	(v_player).w,a1
		cmpi.b	#Tails_CarryingP2,(Tails_CarryingPlayer_flag).w
		bne.s	.release
		lea	(v_player2).w,a1
.release:
		clr.w	(Tails_CarryingPlayer_flag).w
		cmpi.b	#3,obControl(a1)
		bne.s	.restore
		clr.b	obControl(a1)
		bset	#status.player.in_air,obStatus(a1)
.restore:
		movea.l	(sp)+,a1
.return:
		rts

Obj02_MdNormal:
		bsr.w	Tails_CheckSpindash
		move.b	obHeight(a0),d0		; a spring can replace the animation
		cmp.b	default_y_radius(a0),d0
		beq.s	.jump
		move.b	(v_jpadholdlogical2).w,d0
		jsr	(Player_KeepDuckUnderRoof).l
		bmi.s	Obj02_MdNormal_Skip
.jump:
		bsr.w	Tails_Jump
		jsr	(Sonic_SlopeResist).l
		bsr.w	Tails_InputAcceleration_Path
		move.b	(v_jpadholdlogical2).w,d0
		bsr.w	Player_CheckRoll
Obj02_MdNormal_Skip:
		jsr	(Player_LevelBound).l
		jsr	(ObjectMove).l
		jsr	(AnglePos).l
		jmp	(Sonic_SlopeRepel).l
Obj02_MdRoll:
		tst.b	spindash_flag(a0)
		bne.s	.forced
		bsr.w	Tails_Jump
.forced:
		jsr	(Sonic_RollRepel).l
		bsr.w	Tails_RollSpeed
		jsr	(Player_LevelBound).l
		jsr	(ObjectMove).l
		jsr	(AnglePos).l
		jmp	(Sonic_SlopeRepel).l
Obj02_MdJump:
		tst.b	tails_flight_flag(a0)
		bne.s	Tails_FlyingSwimming
		bsr.w	Tails_JumpHeight
		bsr.w	Tails_JumpDirection
		bsr.w	Player_MoveAndFall
		bsr.w	Tails_JumpAngle
		bra.w	Tails_DoLevelCollision
Tails_FlyingSwimming:
		bsr.w	Tails_Move_FlySwim
		bsr.w	Tails_JumpDirection
		jsr	(Player_LevelBound).l
		jsr	(ObjectMove).l
		bsr.w	Tails_JumpAngle
		bra.w	Tails_DoLevelCollision

; Each character owns an air/countdown object; the companion uses air_left.
; Only the primary character controls drowning music and the shared camera.
Tails_Water:
		tst.b	(Water_flag).w
		beq.w	.return
		move.w	(v_waterpos1).w,d0
		cmp.w	obY(a0),d0
		bge.w	.out
		bset	#status.player.underwater,obStatus(a0)
		bne.s	.air
		move.b	#30,air_left(a0)
		movea.l	a0,a2
		jsr	(Player_UpdateSpeed).l
		cmpa.w	#v_player,a0
		bne.s	.bubbles
		jsr	(ResumeMusic).l
		move.l	#MouthBubbles,(v_sonicbubbles).w
		move.w	#$81,(v_sonicbubbles+obSubtype).w
		bra.s	.drag
.bubbles:
		move.l	#MouthBubbles,(v_tailsbubbles).w
		clr.b	(v_tailsbubbles+obRoutine).w
		move.w	#$81,(v_tailsbubbles+obSubtype).w
		move.w	a0,(v_tailsbubbles+obParent).w
.drag:
		tst.b	obControl(a0)
		bne.s	.air
		asr	obVelX(a0)
		asr	obVelY(a0)
		asr	obVelY(a0)
		beq.s	.air
		jsr	(SpawnPlayerSplash).l
		move.w	#SndID_Splash,d0
		jsr	(PlaySound_Special).l
.air:
		cmpa.w	#v_player,a0
		bne.s	.companion
		move.b	(v_air+1).w,air_left(a0)
.companion:
		rts
.out:
		bclr	#status.player.underwater,obStatus(a0)
		beq.s	.return
		move.b	#30,air_left(a0)
		cmpa.w	#v_player,a0
		bne.s	.speed
		jsr	(ResumeMusic).l
.speed:
		movea.l	a0,a2
		jsr	(Player_UpdateSpeed).l
		cmpi.b	#4,obRoutine(a0)
		beq.s	.splash
		tst.b	obControl(a0)
		bne.s	.splash
		cmpi.w	#-Sonic_JumpReleaseSpeed,obVelY(a0)
		blt.s	.splash
		asl	obVelY(a0)
.splash:
		cmpi.b	#AniIDSonAni_Blank,obAnim(a0)
		beq.s	.return
		tst.w	obVelY(a0)
		beq.s	.return
		cmpi.w	#-Sonic_WaterExitSpeedLimit,obVelY(a0)
		bgt.s	.sound
		move.w	#-Sonic_WaterExitSpeedLimit,obVelY(a0)
.sound:
		jsr	(SpawnPlayerSplash).l
		move.w	#SndID_Splash,d0
		jmp	(PlaySound_Special).l
.return:
		rts

Tails_Catch_Up_Flying:
		move.b	(v_jpadholdlogical2).w,d0
		andi.b	#button_A_mask|button_B_mask|button_C_mask|button_start_mask,d0
		bne.s	TailS3_loc_13B50
		move.w	(Timer_frames).w,d0
		andi.w	#$3F,d0
		bne.w	TailS3_locret_13BF6
		tst.b	obControl(a1)
		bmi.w	TailS3_locret_13BF6
		move.b	obStatus(a1),d0
		andi.b	#$80,d0
		bne.w	TailS3_locret_13BF6

TailS3_loc_13B50:
		move.w	#4,(Tails_CPU_routine).w
		clr.w	(Tails_CPU_reach_state).w
		move.w	obX(a1),d0
		move.w	d0,obX(a0)
		move.w	d0,(Tails_CPU_target_X).w
		move.w	obY(a1),d0
		move.w	d0,(Tails_CPU_target_Y).w
		subi.w	#$C0,d0
TailS3_loc_13B78:
		move.w	d0,-(sp)
		bsr.w	Tails_DetachStandingObject
		move.w	(sp)+,d0
		move.w	d0,obY(a0)
		ori.w	#high_priority,obGfx(a0)
		move.w	#$100,obPriority(a0)
		moveq	#0,d0
		move.w	d0,obVelX(a0)
		move.w	d0,obVelY(a0)
		move.w	d0,obInertia(a0)
		move.b	d0,flip_turned(a0)
		move.b	d0,tails_flight_flag(a0)
		move.b	#2,obStatus(a0)
		move.b	default_y_radius(a0),obHeight(a0)
		move.b	default_x_radius(a0),obWidth(a0)
		move.b	#30,air_left(a0)
		move.b	#$81,obControl(a0)
		move.b	d0,flips_remaining(a0)
		move.b	d0,flip_speed(a0)
		move.b	d0,move_lock(a0)
		move.b	d0,flashtime(a0)
		move.b	d0,scroll_delay_counter(a0)
		move.w	d0,next_tilt(a0)	; and tilt
		move.b	d0,stick_to_convex(a0)
		move.b	d0,spindash_flag(a0)
		move.w	d0,spindash_counter(a0)
		move.b	d0,jumping(a0)
		move.b	d0,player_unfolding(a0)
		movem.l	a1-a3,-(sp)
		; Catch-up is not death: keep shield/status and the ticking timers.
		movea.l	a0,a2
		jsr	(Player_UpdateSpeed).l	; catch-up has reset the underwater status
		movem.l	(sp)+,a1-a3
		move.b	#Tails_FlightBudget,tails_flight_energy(a0)
		bsr.w	Tails_Set_Flying_Animation

TailS3_locret_13BF6:
		rts
; ---------------------------------------------------------------------------

Tails_FlySwim_Unknown:
		cmpi.w	#Tails_CPU_CrumbleFlight,(Tails_CPU_reach_state).w
		bne.s	.catch_up
		btst	#status.player.in_air,obStatus(a1)
		beq.s	.catch_up
		tst.b	jumping(a1)
		beq.w	Tails_CPU_EndFlight	; an unintentional fall follows the ledge, not a jump's descent
.catch_up:
		tst.b	obRender(a0)
		bmi.s	TailS3_loc_13C3A
		addq.w	#1,(Tails_CPU_flight_timer).w
		cmpi.w	#Tails_CPU_RespawnTime,(Tails_CPU_flight_timer).w
		blo.s	TailS3_loc_13C50
		move.w	#0,(Tails_CPU_flight_timer).w
		move.w	#2,(Tails_CPU_routine).w
		move.b	#$81,obControl(a0)
		move.b	#1<<status.player.in_air,obStatus(a0)
		move.w	#0,obX(a0)
		move.w	#0,obY(a0)
		move.b	#Tails_FlightBudget,tails_flight_energy(a0)
		bra.w	Tails_Set_Flying_Animation
; ---------------------------------------------------------------------------

TailS3_loc_13C3A:
		move.b	#Tails_FlightBudget,tails_flight_energy(a0)
		ori.b	#1<<status.player.in_air,obStatus(a0)
		bsr.w	Tails_Set_Flying_Animation
		move.w	#0,(Tails_CPU_flight_timer).w

TailS3_loc_13C50:
		lea	(Sonic_Pos_Record_Buf).w,a2
		move.w	#$10,d2
		lsl.b	#2,d2
		addq.b	#4,d2
		move.w	(Sonic_Pos_Record_Index).w,d3
		sub.b	d2,d3
		move.w	(a2,d3.w),(Tails_CPU_target_X).w
		move.w	2(a2,d3.w),(Tails_CPU_target_Y).w
		move.w	obX(a0),d0
		sub.w	(Tails_CPU_target_X).w,d0
		beq.s	TailS3_loc_13CBE
		move.w	d0,d2
		bpl.s	TailS3_loc_13C7E
		neg.w	d2

TailS3_loc_13C7E:
		lsr.w	#4,d2
		cmpi.w	#$C,d2
		blo.s	TailS3_loc_13C88
		moveq	#$C,d2

TailS3_loc_13C88:
		move.b	obVelX(a1),d1
		bpl.s	TailS3_loc_13C90
		neg.b	d1

TailS3_loc_13C90:
		add.b	d1,d2
		addq.w	#1,d2
		cmpi.w	#Tails_CPU_CrumbleFlight,(Tails_CPU_reach_state).w
		bne.s	.speed_ready
		cmpi.w	#Tails_CPU_FlyHorizontalMax,d2
		bls.s	.speed_ready
		moveq	#Tails_CPU_FlyHorizontalMax,d2
.speed_ready:
		tst.w	d0
		bmi.s	TailS3_loc_13CAA
		bset	#status.player.x_flip,obStatus(a0)
		cmp.w	d0,d2
		blo.s	TailS3_loc_13CA6
		move.w	d0,d2
		moveq	#0,d0

TailS3_loc_13CA6:
		neg.w	d2
		bra.s	TailS3_loc_13CBA
; ---------------------------------------------------------------------------

TailS3_loc_13CAA:
		bclr	#status.player.x_flip,obStatus(a0)
		neg.w	d0
		cmp.w	d0,d2
		blo.s	TailS3_loc_13CBA
		move.b	d0,d2
		moveq	#0,d0

TailS3_loc_13CBA:
		add.w	d2,obX(a0)

TailS3_loc_13CBE:
		move.w	obY(a0),d1
		sub.w	(Tails_CPU_target_Y).w,d1
		bsr.w	Tails_CPU_WrapHeight
		beq.s	TailS3_loc_13CD2
		moveq	#1,d2
		cmpi.w	#Tails_CPU_CrumbleFlight,(Tails_CPU_reach_state).w
		bne.s	.respawn
		tst.w	d1
		bpl.s	.vertical_ready		; local rescue rises one pixel at a time
		; Already flying after a collapse. Descend one pixel only when
		; both the recorded target and the live leader are below Tails.
		bsr.w	Tails_CPU_LeaderHeight
		bmi.s	TailS3_loc_13CCE
		bra.s	TailS3_loc_13D42	; ignore a stale lower sample
.respawn:
		move.w	d1,d2
		bpl.s	.vertical_distance
		neg.w	d2
.vertical_distance:
		lsr.w	#4,d2
		addq.w	#1,d2
		cmpi.w	#Tails_CPU_CatchUpVerticalMax,d2
		bls.s	.vertical_ready
		moveq	#Tails_CPU_CatchUpVerticalMax,d2
.vertical_ready:
		tst.w	d1
		bmi.s	TailS3_loc_13CCE
		neg.w	d2

TailS3_loc_13CCE:
		add.w	d2,obY(a0)

TailS3_loc_13CD2:
		lea	(Sonic_Stat_Record_Buf).w,a2
		move.b	2(a2,d3.w),d2
		andi.b	#$80,d2
		bne.s	TailS3_loc_13D42
		or.w	d0,d1
		bne.s	TailS3_loc_13D42
		cmpi.b	#6,(v_player+obRoutine).w
		bhs.s	TailS3_loc_13D42
		cmpi.w	#Tails_CPU_CrumbleFlight,(Tails_CPU_reach_state).w
		bne.s	Tails_CPU_EndFlight
		btst	#status.player.in_air,obStatus(a1)
		beq.s	Tails_CPU_EndFlight	; entry already rejected falls; grounded targets resume following
TailS3_loc_13D42:
		move.b	#$81,obControl(a0)
		rts
Tails_CPU_EndFlight:
		clr.w	(Tails_CPU_reach_state).w
		move.w	#6,(Tails_CPU_routine).w
		move.b	#0,obControl(a0)
		move.b	#0,obAnim(a0)
		move.w	#0,obVelX(a0)
		move.w	#0,obVelY(a0)
		move.w	#0,obInertia(a0)
		andi.b	#1<<status.player.underwater,obStatus(a0)
		ori.b	#1<<status.player.in_air,obStatus(a0)
		move.b	#0,move_lock(a0)
		andi.w	#drawing_mask,obGfx(a0)
		tst.b	obGfx(a1)
		bpl.s	TailS3_loc_13D34
		ori.w	#high_priority,obGfx(a0)

TailS3_loc_13D34:
		move.b	obTopSolidBit(a1),obTopSolidBit(a0)
		move.b	obLRBSolidBit(a1),obLRBSolidBit(a0)
		rts
; ---------------------------------------------------------------------------

TailS3_loc_13D4A:
		cmpi.b	#6,(v_player+obRoutine).w
		blo.s	TailS3_loc_13D78
		move.w	#4,(Tails_CPU_routine).w
		move.b	#0,spindash_flag(a0)
		move.w	#0,spindash_counter(a0)
		move.b	#$81,obControl(a0)
		move.b	#1<<status.player.in_air,obStatus(a0)
		move.b	#$20,obAnim(a0)
		rts
; ---------------------------------------------------------------------------

TailS3_loc_13D78:
		bsr.w	TailS3_sub_13EFC
		bsr.w	Tails_CPU_CheckReach
		tst.w	d0
		bne.w	TailS3_locret_13EC8
		tst.w	(Tails_CPU_idle_timer).w
		bne.w	TailS3_loc_13EBE
		tst.b	obControl(a0)
		bmi.w	TailS3_loc_13EBE
		move.b	stick_to_convex(a0),d0
		beq.s	.slope_lock
		cmp.b	stick_to_convex(a1),d0
		bne.s	.slope_lock
		move.w	obInertia(a1),obInertia(a0)
		clr.w	(Tails_CPU_reach_state).w
		clr.b	(Tails_CPU_auto_jump_flag).w
		rts				; a shared disc supplies the route, keep Sonic's pace
.slope_lock:
		tst.b	move_lock(a0)
		beq.s	TailS3_loc_13DA6
		btst	#status.player.in_air,obStatus(a0)
		bne.s	TailS3_loc_13DA6
		move.w	obInertia(a0),d1
		beq.s	.slope_recovery
		move.b	obAngle(a0),d0
		addi.b	#$18,d0
		cmpi.b	#$30,d0
		blo.s	TailS3_loc_13DA6		; a spring's lock on flat ground is not a failed climb
		move.w	obX(a1),d0
		sub.w	obX(a0),d0
		beq.s	TailS3_loc_13DA6
		eor.w	d1,d0
		bpl.s	TailS3_loc_13DA6		; still climbing towards Sonic
.slope_recovery:
		; Slope slip can retain downhill inertia instead of producing exact zero.
		; Let the normal CPU spindash state wait for the lock and come to rest.
		move.w	#8,(Tails_CPU_routine).w

TailS3_loc_13DA6:
		lea	(Sonic_Pos_Record_Buf).w,a2
		move.w	#$10,d1
		lsl.b	#2,d1
		addq.b	#4,d1
		move.w	(Sonic_Pos_Record_Index).w,d0
		sub.b	d1,d0
		move.w	(a2,d0.w),d2
		move.w	2(a2,d0.w),d3
		moveq	#Tails_CPU_FollowWidth,d5
		tst.w	(Tails_CPU_reach_state).w
		bne.s	.reach_target
		btst	#status.player.on_object,obStatus(a1)
		bne.s	.mounted_target
		cmpi.w	#$400,obInertia(a1)
		bge.s	TailS3_loc_13DD0
		subi.w	#$20,d2
		bra.s	TailS3_loc_13DD0
.reach_target:
		moveq	#Tails_CPU_ReachStopWidth,d5
		cmpi.w	#Tails_CPU_StepApproach,(Tails_CPU_reach_state).w
		bne.s	.mounted_target
		move.w	(Tails_CPU_target_X).w,d2
		bra.s	TailS3_loc_13DD0
.mounted_target:
		move.w	obX(a1),d2		; steer at the live target, including during a ledge jump
		move.w	obY(a1),d3		; follows static, moving and depressed platforms alike
		bsr.w	Tails_CPU_MountedTargetX
		cmpi.w	#Tails_CPU_StepReturn,(Tails_CPU_reach_state).w
		bne.s	TailS3_loc_13DD0
		btst	#status.player.in_air,obStatus(a0)
		beq.s	TailS3_loc_13DD0
		move.w	obVelX(a0),d4
		asr.w	#5,d4			; look ahead eight frames at the current 8.8 speed
		sub.w	d4,d2			; brake early on the jump back to a narrow ledge

TailS3_loc_13DD0:
		lea	(Sonic_Stat_Record_Buf).w,a2
		move.w	(a2,d0.w),d1
		move.b	2(a2,d0.w),d4
		move.w d1,d0
		btst	#status.player.on_object,obStatus(a1)
		bne.s	.live_direction
		tst.w	(Tails_CPU_reach_state).w
		beq.s	TailS3_loc_13DF2
.live_direction:
		andi.w	#$F3F3,d1 ; live steering must not inherit delayed left/right
TailS3_loc_13DF2:
		sub.w	obX(a0),d2
		beq.s	TailS3_loc_13E50
		bpl.s	TailS3_loc_13E26
		neg.w	d2
		cmp.w	d5,d2
		blo.s	TailS3_loc_13E0A
		andi.w	#$F3F3,d1
		ori.w	#$404,d1

TailS3_loc_13E0A:
		tst.w	obInertia(a0)
		beq.s	TailS3_loc_13E64
		btst	#status.player.x_flip,obStatus(a0)
		beq.s	TailS3_loc_13E64
		btst	#0,obControl(a0)
		bne.s	TailS3_loc_13E64
		subq.w	#1,obX(a0)
		bra.s	TailS3_loc_13E64
; ---------------------------------------------------------------------------

TailS3_loc_13E26:
		cmp.w	d5,d2
		blo.s	TailS3_loc_13E34
		andi.w	#$F3F3,d1
		ori.w	#$808,d1

TailS3_loc_13E34:
		tst.w	obInertia(a0)
		beq.s	TailS3_loc_13E64
		btst	#status.player.x_flip,obStatus(a0)
		bne.s	TailS3_loc_13E64
		btst	#0,obControl(a0)
		bne.s	TailS3_loc_13E64
		addq.w	#1,obX(a0)
		bra.s	TailS3_loc_13E64
; ---------------------------------------------------------------------------

TailS3_loc_13E50:
		bclr	#status.player.x_flip,obStatus(a0)
		move.b	d4,d0
		andi.b	#1,d0
		beq.s	TailS3_loc_13E64
		bset	#status.player.x_flip,obStatus(a0)

TailS3_loc_13E64:
		tst.b	(Tails_CPU_auto_jump_flag).w
		beq.s	TailS3_loc_13E7C
		ori.w	#((button_A_mask|button_B_mask|button_C_mask)<<8)|0,d1
		btst	#status.player.in_air,obStatus(a0)
		bne.w	TailS3_loc_13EB8
		move.b	#0,(Tails_CPU_auto_jump_flag).w

TailS3_loc_13E7C:
		; A solid can report pushing while the companion is already close
		; enough to stand still. Only hop over a block we're trying to pass.
		btst	#status.player.pushing,obStatus(a0)
		beq.s	.reach
		btst	#status.player.pushing,d4
		bne.s	.reach
		move.b	d1,d0
		andi.b	#btnL|btnR,d0
		bne.s	TailS3_loc_13E9C
.reach:
		move.w	(Tails_CPU_reach_state).w,d0
		beq.s	.timed_jump
		cmpi.w	#Tails_CPU_StepApproach,d0
		beq.s	Tails_CPU_StepJumpApproach
		cmpi.w	#Tails_CPU_StepReturn,d0
		beq.s	Tails_CPU_StepJump
		btst	#status.player.on_object,obStatus(a1)
		beq.s	.timed_jump		; terrain climbs still allow the slope/spindash recovery
		cmpi.w	#$40,d2
		bhs.s	.timed_jump		; close the gap and gain momentum before taking off
		btst	#status.player.in_air,obStatus(a0)
		beq.s	Tails_CPU_Jump		; use the available landing surface before it moves away
.timed_jump:
		move.w	(Timer_frames).w,d0
		andi.w	#$FF,d0
		beq.s	TailS3_loc_13E8C
		cmpi.w	#$40,d2
		bhs.s	TailS3_loc_13EB8

TailS3_loc_13E8C:
		sub.w	obY(a0),d3
		beq.s	TailS3_loc_13EB8
		bpl.s	TailS3_loc_13EB8
		neg.w	d3
		cmpi.w	#$20,d3
		blo.s	TailS3_loc_13EB8

TailS3_loc_13E9C:
		move.b	(Timer_frames+1).w,d0
		andi.b	#$3F,d0
		bne.s	TailS3_loc_13EB8
		bsr.w	Tails_CPU_TryStep
		bne.s	TailS3_loc_13EB8
Tails_CPU_Jump:
		cmpi.b	#8,obAnim(a0)
		beq.s	TailS3_loc_13EB8
		ori.w	#((button_A_mask|button_B_mask|button_C_mask)<<8)|(button_A_mask|button_B_mask|button_C_mask),d1
		move.b	#1,(Tails_CPU_auto_jump_flag).w

TailS3_loc_13EB8:
		move.w	d1,(v_jpadholdlogical2).w
		rts

Tails_CPU_StepJumpApproach:
		cmpi.w	#$40,d2
		bhs.s	TailS3_loc_13EB8	; build speed before jumping at a farther step
Tails_CPU_StepJump:
		btst	#status.player.in_air,obStatus(a0)
		bne.s	TailS3_loc_13EB8
		tst.w	obVelX(a0)
		bmi.s	.moving_left
		btst	#bitL,d1
		bne.s	TailS3_loc_13EB8	; reverse ground momentum before the next jump
		bra.s	Tails_CPU_Jump
.moving_left:
		btst	#bitR,d1
		beq.s	Tails_CPU_Jump
		bra.s	TailS3_loc_13EB8
; ---------------------------------------------------------------------------

TailS3_loc_13EBE:
		tst.w	(Tails_CPU_idle_timer).w
		beq.s	TailS3_locret_13EC8
		subq.w	#1,(Tails_CPU_idle_timer).w

TailS3_locret_13EC8:
		rts

; =============== S U B R O U T I N E =======================================


TailS3_sub_13ECA:
		bsr.w	Tails_DetachStandingObject
		move.w	#0,(Tails_CPU_idle_timer).w
		move.w	#0,(Tails_CPU_flight_timer).w
		move.w	#2,(Tails_CPU_routine).w
		move.b	#$81,obControl(a0)
		move.b	#1<<status.player.in_air,obStatus(a0)
		move.w	#$7F00,obX(a0)
		move.w	#0,obY(a0)
		move.b	#0,tails_flight_flag(a0)
		rts
; End of function TailS3_sub_13ECA

; Share the shortest signed vertical distance with local ledge rescues.
; d1 = height of the live leader above Tails (positive means up).
Tails_CPU_LeaderHeight:
		move.w	obY(a0),d1
		sub.w	obY(a1),d1
Tails_CPU_WrapHeight:
		tst.w	(Camera_Min_Y_pos).w
		bpl.s	.ready
		addi.w	#(Level_YWrapMask+1)/2,d1
		andi.w	#Level_YWrapMask,d1
		subi.w	#(Level_YWrapMask+1)/2,d1
.ready:
		tst.w	d1
		rts

; Only the moves themselves offer flight. Height, airtime, spring launches
; and ordinary jumping never do. Keep collision and the normal energy budget.
Tails_CPU_FollowLeader:
		tst.b	player_air_follow(a1)
		beq.w	.stop
		btst	#status.player.in_air,obStatus(a1)
		beq.w	.stop
		cmpi.b	#2,obRoutine(a1)
		bne.w	.stop
		tst.b	obControl(a1)
		bne.w	.stop
		tst.b	(Tails_CarryingPlayer_flag).w
		bne.w	.stop
		tst.w	(Debug_placement_mode).w
		bne.w	.stop
		tst.b	stick_to_convex(a0)
		bne.w	.stop
		tst.b	spindash_flag(a0)
		bne.w	.stop
		move.b	player_air_follow(a1),d0
		andi.b	#$7F,d0
		cmpi.b	#AirFollow_Boost,d0
		beq.s	.boost
		tst.b	double_jump_flag(a1)
		beq.w	.stop
		cmpi.b	#CharacterID_Knuckles,character_id(a1)
		bne.s	.follow			; all Tails flap and swim phases count
		cmpi.b	#Knuckles_Gliding,knuckles_glide_flag(a1)
		bne.w	.stop			; stop on drop, slide or wall contact
		bra.s	.follow
.boost:
		tst.w	obVelY(a1)
		bmi.s	.rising_boost
		clr.b	player_air_follow(a1)	; an unrelated later impulse cannot reuse this boost
		bra.w	.stop
.rising_boost:
		bsr.w	Tails_CPU_LeaderHeight
		cmpi.w	#Tails_CPU_FollowFlight,(Tails_CPU_reach_state).w
		beq.s	.direction
		cmpi.w	#Tails_CPU_DirectJumpHeight,d1
		ble.w	.stop
		bra.s	.direction
.follow:
		bsr.w	Tails_CPU_LeaderHeight
.direction:
		tst.w	d1
		bmi.w	.stop			; never fly towards a lower target
		move.w	d1,d4
		cmpi.w	#Tails_CPU_FollowFlight,(Tails_CPU_reach_state).w
		beq.s	.airborne
		tst.b	player_air_follow(a1)
		bmi.w	.ordinary		; already followed this move
		tst.b	tails_flight_flag(a0)
		bne.w	.ordinary		; never commandeer manual flight
		bsr.w	Tails_StartFlight
		bmi.w	.ordinary		; stay compact until there is headroom
		bset	#AirFollow_Used,player_air_follow(a1)
		bsr.w	Tails_DetachStandingObject
		bclr	#status.player.pushing,obStatus(a0)
		bset	#status.player.in_air,obStatus(a0)
		clr.b	obAngle(a0)
		clr.b	jumping(a0)
		clr.b	move_lock(a0)
		clr.w	obInertia(a0)
		clr.b	(Tails_CPU_auto_jump_flag).w
		move.w	#Tails_CPU_FollowFlight,(Tails_CPU_reach_state).w
.airborne:
		tst.b	tails_flight_flag(a0)
		beq.w	.stop			; a landing or launch interrupted this flight
		tst.b	tails_flight_energy(a0)
		beq.s	.handled		; normal tired descent until landing
		; Close an eighth of the remaining distance, capped before shifting.
		; Leave a small gap and let gravity handle the last part of a glide.
		move.w	obX(a1),d0
		sub.w	obX(a0),d0
		bpl.s	.right
		neg.w	d0
		bset	#status.player.x_flip,obStatus(a0)
		bra.s	.distance
.right:
		bclr	#status.player.x_flip,obStatus(a0)
.distance:
		subi.w	#Tails_CPU_FlySpacing,d0
		bhs.s	.limit
		moveq	#0,d0
.limit:
		cmpi.w	#Tails_CPU_FlyHorizontalMax*8,d0
		bls.s	.speed
		moveq	#Tails_CPU_FlyHorizontalMax*8,d0
.speed:
		lsl.w	#5,d0
		btst	#status.player.x_flip,obStatus(a0)
		beq.s	.horizontal
		neg.w	d0
.horizontal:
		move.w	d0,obVelX(a0)
		subq.w	#8,d4
		bgt.s	.rising
		moveq	#0,d4
		tst.w	obVelY(a1)
		ble.s	.lift
		cmpi.w	#$100,obVelY(a0)
		blo.s	.handled		; allow gentle drift, never inherit a fast fall
		bra.s	.lift
.rising:
		cmpi.w	#Tails_CPU_FlyRiseMax*8,d4
		ble.s	.lift
		moveq	#Tails_CPU_FlyRiseMax*8,d4
.lift:
		lsl.w	#5,d4
		neg.w	d4
		subi.w	#Tails_FlightGravity,d4
		move.w	d4,obVelY(a0)
.handled:
		moveq	#1,d0
		rts
.stop:
		cmpi.w	#Tails_CPU_FollowFlight,(Tails_CPU_reach_state).w
		bne.s	.ordinary
		clr.w	(Tails_CPU_reach_state).w
		tst.b	tails_flight_flag(a0)
		beq.s	.ordinary
		clr.b	tails_flight_flag(a0)
		clr.b	obAnim(a0)
.ordinary:
		moveq	#0,d0
		rts

; d0 = 1 while flight owns the update. Controller 2 takes precedence.
; Ordinary jumps, step approaches and fragmented ledges keep their own paths.
Tails_CPU_CheckReach:
		tst.w	(Tails_CPU_idle_timer).w
		bne.w	.reset
		tst.b	obControl(a0)
		bne.w	.reset			; a scripted object owns the companion's movement
		tst.b	player_air_follow(a1)
		bgt.s	.follow
		cmpi.w	#Tails_CPU_FollowFlight,(Tails_CPU_reach_state).w
		bne.s	.ordinary
.follow:
		bsr.w	Tails_CPU_FollowLeader
		tst.w	d0
		bne.w	.done
.ordinary:
		tst.b	obControl(a1)
		bmi.w	.reset
		move.w	obX(a1),d0
		sub.w	obX(a0),d0
		move.w	d0,d1			; retain the direction of the jump towards Sonic
		bpl.s	.distance
		neg.w	d0
.distance:
		cmpi.w	#Tails_CPU_ReachWidth,d0
		bhi.w	.reset
		btst	#status.player.in_air,obStatus(a0)
		beq.s	.check_lead
		tst.b	jumping(a0)
		beq.s	.check_lead
		tst.w	d1
		beq.s	.check_lead
		move.w	obVelX(a0),d0
		beq.s	.check_lead
		eor.w	d1,d0
		bmi.s	.check_lead		; only a horizontal jump towards the lead player
		bsr.w	Tails_CPU_LeaderHeight
		cmpi.w	#Tails_CPU_ReachHeight,d1
		blt.s	.check_lead		; paired ledges still within the jump need no rescue
		bsr.w	Tails_CPU_TargetHasCollapsed
		tst.w	d0
		beq.s	.check_lead
		move.w	#Tails_CPU_CrumbleFlight,(Tails_CPU_reach_state).w
		move.w	#4,(Tails_CPU_routine).w
		move.w	obY(a0),d0		; take off here; do not teleport to Sonic
		bsr.w	TailS3_loc_13B78
		moveq	#1,d0
.done:
		rts
.check_lead:
		btst	#status.player.in_air,obStatus(a1)
		beq.s	.check_companion
		tst.b	jumping(a1)
		beq.s	.reset			; a fall does not extend the ledge approach
		tst.w	(Tails_CPU_reach_state).w
		beq.s	.return			; only carry an existing approach into Sonic's next jump
.check_companion:
		btst	#status.player.in_air,obStatus(a0)
		bne.s	.return			; preserve approach steering through the normal jump
		move.w	obY(a0),d0
		sub.w	obY(a1),d0
		cmpi.w	#Tails_CPU_ReachHeight,d0
		blt.s	.settle_step
		cmpi.w	#Tails_CPU_StepApproach,(Tails_CPU_reach_state).w
		beq.s	.step_landing
		cmpi.w	#Tails_CPU_StepReturn,(Tails_CPU_reach_state).w
		bne.s	.approach
		tst.b	(Tails_CPU_auto_jump_flag).w
		beq.s	.return			; still preparing the jump back to Sonic
.approach:
		move.w	#1,(Tails_CPU_reach_state).w
		bra.s	.return
.step_landing:
		cmpi.w	#Tails_CPU_DirectJumpHeight,d0
		bgt.s	.step_missed
		move.w	#Tails_CPU_StepReturn,(Tails_CPU_reach_state).w
		bra.s	.return
.step_missed:
		tst.b	(Tails_CPU_auto_jump_flag).w
		beq.s	.return			; still approaching the step on the ground
		bra.s	.approach		; if we landed low, reconsider on the next jump tick
.settle_step:
		cmpi.w	#-8,d0
		blt.s	.reset
		tst.w	obVelX(a1)
		bne.s	.reset
		cmpi.w	#Tails_CPU_StepReturn,(Tails_CPU_reach_state).w
		beq.s	.arrived
		cmpi.w	#Tails_CPU_StepArrived,(Tails_CPU_reach_state).w
		bne.s	.reset
.arrived:
		move.w	#Tails_CPU_StepArrived,(Tails_CPU_reach_state).w
		bra.s	.return			; keep the live X instead of trailing off the ledge
.reset:
		clr.w	(Tails_CPU_reach_state).w
.return:
		moveq	#0,d0
		rts

; When directly below a high terrain ledge, search nearby for a flat step
; that puts Sonic within the next jump. Only called on the ordinary jump tick.
; Z is set for the ordinary jump and clear for a step or a wait.
Tails_CPU_TryStep:
		cmpi.w	#1,(Tails_CPU_reach_state).w
		bne.s	.normal
		cmpi.w	#$20,d2
		bhs.s	.normal
		move.b	obStatus(a0),d0
		or.b	obStatus(a1),d0
		andi.b	#(1<<status.player.in_air)|(1<<status.player.on_object)|(1<<status.player.underwater),d0
		bne.s	.normal
		tst.b	obAngle(a0)
		bne.s	.normal
		tst.b	obAngle(a1)
		bne.s	.normal
		move.w	obY(a0),d0
		sub.w	obY(a1),d0
		cmpi.w	#Tails_CPU_DirectJumpHeight,d0
		bgt.s	.search
.normal:
		moveq	#0,d0
		rts
.search:
		cmpi.w	#Tails_CPU_DirectJumpHeight+Tails_CPU_StepProbeRise+8,d0
		bgt.w	.wait
		movem.l	d1/d4-d7/a3-a4,-(sp)
		move.l	(Collision_addr).w,-(sp)
		moveq	#0,d4
		move.b	obHeight(a0),d4
		add.w	obY(a0),d4
		subi.w	#Tails_CPU_StepProbeRise,d4
		moveq	#0,d5
		move.b	obTopSolidBit(a0),d5
		move.l	(v_colladdr1).w,(Collision_addr).w
		cmpi.b	#$C,d5
		beq.s	.path_ready
		move.l	(v_colladdr2).w,(Collision_addr).w
.path_ready:
		moveq	#0,d6
		moveq	#0,d7
		movea.w	#16,a3
		lea	(Primary_Angle).w,a4
.probe:
		move.w	.offsets(pc,d7.w),d3
		add.w	obX(a0),d3
		bmi.s	.next
		andi.w	#$FFF0,d3
		addq.w	#8,d3			; center of the sampled terrain block
		move.w	d4,d2
		st	(a4)
		jsr	(FindFloor).l
		move.b	(a4),d0
		addq.b	#1,d0
		cmpi.b	#1,d0			; $FF (default flat) or $00
		bhi.s	.next
		addq.w	#8,d1
		cmpi.w	#23,d1			; floor distance -8..15, clear of the empty result
		bhi.s	.next
		add.w	obY(a0),d1
		sub.w	obY(a1),d1
		cmpi.w	#Tails_CPU_DirectJumpHeight+Tails_CPU_StepProbeRise+8,d1
		bgt.s	.next			; the second jump must reach the lead's height
		move.w	d3,(Tails_CPU_target_X).w
		move.w	#Tails_CPU_StepApproach,(Tails_CPU_reach_state).w
		bra.s	.restore
.next:
		addq.w	#2,d7
		cmpi.w	#.offsets_end-.offsets,d7
		blo.s	.probe
.restore:
		move.l	(sp)+,(Collision_addr).w
		movem.l	(sp)+,d1/d4-d7/a3-a4
.wait:
		moveq	#1,d0
		rts
.offsets:
		dc.w	-64,64,-96,96
.offsets_end:

; On the same resting surface, keep the ordinary trailing gap and clamp it
; inside that parent's width. A lead player may balance beyond the real edge.
; d2 is the live target; preserve the position-history index in d0.
Tails_CPU_MountedTargetX:
		btst	#status.player.on_object,obStatus(a0)
		beq.s	.return
		btst	#status.player.in_air,obStatus(a0)
		bne.s	.return
		move.b	standonobject(a1),d4
		cmp.b	standonobject(a0),d4
		bne.s	.return
		move.w	obVelX(a1),d4
		bpl.s	.speed
		neg.w	d4
.speed:
		cmpi.w	#$100,d4
		bhs.s	.return
		movem.l	d0/a3,-(sp)
		jsr	(Player_GetStandingObject).l
		tst.l	code(a3)
		beq.s	.restore
		moveq	#0,d4
		move.b	obActWid(a3),d4
		cmpi.w	#8,d4
		blo.s	.restore
		subi.w	#5,d4
		subi.w	#32,d2
		btst	#status.player.x_flip,obStatus(a1)
		beq.s	.bounds
		addi.w	#64,d2
.bounds:
		move.w	obX(a3),d0
		sub.w	d4,d0
		cmp.w	d0,d2
		bge.s	.right
		move.w	d0,d2
.right:
		add.w	d4,d0
		add.w	d4,d0
		cmp.w	d0,d2
		ble.s	.restore
		move.w	d0,d2
.restore:
		movem.l	(sp)+,d0/a3
.return:
		rts

; a1 = lead player; d0 = 1 only after the last ridden ledge/floor breaks up,
; while Sonic runs or deliberately jumps away with horizontal motion.
; standonobject retains the last rider index after leaving: resolve one slot,
; never scan object RAM. Touching the ledge's initial countdown is insufficient.
Tails_CPU_TargetHasCollapsed:
		btst	#status.player.in_air,obStatus(a1)
		beq.s	.moving
		tst.b	jumping(a1)
		beq.s	.no
.moving:
		tst.w	obVelX(a1)
		beq.s	.no
		moveq	#0,d0
		move.b	standonobject(a1),d0
		cmpi.w	#object_slot_count,d0
		bhs.s	.no
		mulu.w	#object_size,d0
		lea	(v_objspace).w,a3
		adda.w	d0,a3
		cmpi.l	#Obj1A,code(a3)
		beq.s	.collapse_state
		cmpi.l	#Obj1B,code(a3)
		bne.s	.no
.collapse_state:
		cmpi.b	#ledge_fragment_routine,obRoutine(a3)
		bne.s	.no
		moveq	#1,d0
		rts
.no:
		moveq	#0,d0
		rts


; =============== S U B R O U T I N E =======================================


TailS3_sub_13EFC:
		tst.b	obRender(a0)
		bmi.s	TailS3_loc_13F28
		btst	#status.player.on_object,obStatus(a0)
		beq.s	TailS3_loc_13F18
		moveq	#0,d0
		jsr	(Player_GetStandingObject).l
		move.l	(Tails_CPU_interact).w,d0
		move.l	code(a3),d1
		cmp.l	d1,d0
		bne.s	TailS3_loc_13F24

TailS3_loc_13F18:
		addq.w	#1,(Tails_CPU_flight_timer).w
		cmpi.w	#Tails_CPU_RespawnTime,(Tails_CPU_flight_timer).w
		blo.s	TailS3_loc_13F2E

TailS3_loc_13F24:
		bra.w	TailS3_sub_13ECA
; ---------------------------------------------------------------------------

TailS3_loc_13F28:
		move.w	#0,(Tails_CPU_flight_timer).w

TailS3_loc_13F2E:
		btst	#status.player.on_object,obStatus(a0)
		beq.s	TailS3_locret_13F3E
		jsr	(Player_GetStandingObject).l
		move.l	code(a3),d0
		move.l	d0,(Tails_CPU_interact).w

TailS3_locret_13F3E:
		rts
; End of function TailS3_sub_13EFC

; ---------------------------------------------------------------------------

TailS3_loc_13F40:
		bsr.w	TailS3_sub_13EFC
		tst.w	(Tails_CPU_idle_timer).w
		bne.w	TailS3_locret_13FBE
		tst.b	move_lock(a0)
		bne.s	TailS3_locret_13FBE
		tst.b	spindash_flag(a0)
		bne.s	TailS3_loc_13F94
		tst.w	obInertia(a0)
		bne.s	TailS3_locret_13FBE
		bclr	#status.player.x_flip,obStatus(a0)
		move.w	obX(a0),d0
		sub.w	obX(a1),d0
		bcs.s	TailS3_loc_13F74
		bset	#status.player.x_flip,obStatus(a0)

TailS3_loc_13F74:
		move.w	#(button_down_mask<<8)|button_down_mask,(v_jpadholdlogical2).w
		move.b	(Timer_frames+1).w,d0
		andi.b	#$7F,d0
		beq.s	TailS3_loc_13FA4
		cmpi.b	#8,obAnim(a0)
		bne.s	TailS3_locret_13FBE
		move.w	#((button_A_mask|button_B_mask|button_C_mask|button_down_mask)<<8)|(button_A_mask|button_B_mask|button_C_mask|button_down_mask),(v_jpadholdlogical2).w
		rts
; ---------------------------------------------------------------------------

TailS3_loc_13F94:
		move.w	#(button_down_mask<<8)|button_down_mask,(v_jpadholdlogical2).w
		move.b	(Timer_frames+1).w,d0
		andi.b	#$7F,d0
		bne.s	TailS3_loc_13FB2

TailS3_loc_13FA4:
		move.w	#(0<<8)|0,(v_jpadholdlogical2).w
		move.w	#6,(Tails_CPU_routine).w
		rts
; ---------------------------------------------------------------------------

TailS3_loc_13FB2:
		andi.b	#$1F,d0
		bne.s	TailS3_locret_13FBE
		ori.w	#((button_A_mask|button_B_mask|button_C_mask)<<8)|(button_A_mask|button_B_mask|button_C_mask),(v_jpadholdlogical2).w

TailS3_locret_13FBE:
		rts
; ---------------------------------------------------------------------------


; Run from the companion slot. A live grip has priority over a new pickup.
; When both foxes are flying, only the higher one can reach the other.
Tails_UpdateCarry:
		lea	(Tails_CarryingPlayer_flag).w,a2
		lea	(v_player).w,a1
		cmpi.b	#Tails_CarryingP1,(a2)
		beq.s	.companion
		cmpi.w	#PlayerMode_TailsAndTails,(Player_mode).w
		bne.s	.companion
		tst.b	tails_flight_flag(a1)
		beq.s	.companion
		cmpi.b	#2,obRoutine(a1)
		bne.w	Tails_ReleaseCarry
		tst.b	obControl(a1)
		bne.w	Tails_ReleaseCarry
		tst.b	tails_flight_flag(a0)
		beq.s	.primary
		bsr.w	Tails_CPU_LeaderHeight
		bmi.s	.companion
.primary:
		tst.b	(f_lockctrl).w
		bne.w	Tails_ReleaseCarry
		move.w	(v_jpadhold2).w,d0	; never let the AI spend a passenger jump
		move.l	a0,-(sp)
		exg	a0,a1
		bsr.s	Tails_CarryPlayer
		movea.l	(sp)+,a0
		rts
.companion:
		tst.b	tails_flight_flag(a0)
		beq.w	Tails_ReleaseCarry
		cmpi.b	#Tails_CarryingP2,(a2)
		beq.w	Tails_ReleaseCarry
		cmpi.w	#Tails_CPU_FollowFlight,(Tails_CPU_reach_state).w
		bne.s	.pickup
		rts				; never grab the leader during CPU pursuit
.pickup:
		move.w	(v_jpadholdlogical).w,d0

; a0 carrier, a1 passenger, a2 shared grip, d0 passenger held/pressed.
Tails_CarryPlayer:
		; Preserve the normal hand/body spacing for mixed and miniature forms.
		; Compute it once for the pickup/attached paths, without form checks.
		moveq	#0,d2
		move.b	default_y_radius(a0),d2
		add.b	default_y_radius(a1),d2
		subq.w	#sonic_height+tails_height-Tails_CarriedYOffset,d2
		tst.b	(a2)
		beq.w	TailS3_loc_14534
		cmpi.b	#4,obRoutine(a1)
		bhs.w	TailS3_loc_14466
		btst	#status.player.in_air,obStatus(a1)
		beq.w	TailS3_loc_1445A
		move.w	(Tails_Carry_SavedXSpeed).w,d1
		cmp.w	obVelX(a1),d1
		bne.s	TailS3_loc_1445A
		move.w	(Tails_Carry_SavedYSpeed).w,d1
		cmp.w	obVelY(a1),d1
		bne.s	TailS3_loc_14460
		cmpi.b	#3,obControl(a1)
		bne.w	TailS3_loc_1446A
		; A gate can switch either actor while the grip is active.
		move.b	obTopSolidBit(a0),d1
		cmp.b	obTopSolidBit(a1),d1
		bne.s	TailS3_loc_14466
		andi.b	#button_A_mask|button_B_mask|button_C_mask,d0
		beq.w	TailS3_loc_14474
		clr.b	obControl(a1)
		clr.b	(a2)
		move.b	#$12,Tails_Carry_RegrabDelay-Tails_CarryingPlayer_flag(a2)
		andi.w	#(button_up_mask|button_down_mask|button_left_mask|button_right_mask)<<8,d0
		beq.w	TailS3_loc_14410
		move.b	#$3C,Tails_Carry_RegrabDelay-Tails_CarryingPlayer_flag(a2)

TailS3_loc_14410:
		btst	#button_left+8,d0
		beq.s	TailS3_loc_1441C
		move.w	#-$200,obVelX(a1)

TailS3_loc_1441C:
		btst	#button_right+8,d0
		beq.s	TailS3_loc_14428
		move.w	#$200,obVelX(a1)

TailS3_loc_14428:
		move.w	#-$380,obVelY(a1)
		bset	#status.player.in_air,obStatus(a1)
		move.b	#1,jumping(a1)
		exg	a0,a1
		jsr	(Player_EnterRoll).l
		exg	a0,a1
		bclr	#status.player.rolljumping,obStatus(a1)
		rts
; ---------------------------------------------------------------------------

TailS3_loc_1445A:
		move.w	#-$100,obVelY(a1)

TailS3_loc_14460:
		move.b	#0,jumping(a1)

TailS3_loc_14466:
		cmpi.b	#3,obControl(a1)
		bne.s	TailS3_loc_1446A
		clr.b	obControl(a1)

TailS3_loc_1446A:
		clr.b	(a2)
		move.b	#$3C,Tails_Carry_RegrabDelay-Tails_CarryingPlayer_flag(a2)
		rts
; ---------------------------------------------------------------------------

TailS3_loc_14474:
		move.w	obX(a0),obX(a1)
		move.w	obY(a0),obY(a1)
		add.w	d2,obY(a1)
TailS3_loc_14492:
		andi.b	#$FC,obRender(a1)
		andi.b	#$FE,obStatus(a1)
		move.b	obStatus(a0),d0
		andi.b	#1,d0
		or.b	d0,obRender(a1)
		or.b	d0,obStatus(a1)
TailS3_loc_144BA:
		subq.b	#1,obTimeFrame(a1)
		bpl.s	TailS3_loc_144F8
		move.b	#Sonic_CarriedFrameDelay,obTimeFrame(a1)
		moveq	#0,d1
		move.b	obAniFrame(a1),d1
		addq.b	#1,obAniFrame(a1)
		lea	AniRaw_Tails_Carry(pc),a3
		cmpi.b	#CharacterID_Tails,character_id(a1)
		bne.s	.not_fox
		lea	Tails_CarryFrames(pc),a3
		bra.s	.frame
.not_fox:
		cmpi.b	#CharacterID_Knuckles,character_id(a1)
		bne.s	.frame
		lea	Knuckles_CarryFrames(pc),a3
		cmpi.l	#Map_MiniKnuckles,obMap(a1)
		bne.s	.frame
		lea	Knuckles_MiniCarryFrames(pc),a3
.frame:
		moveq	#0,d0
		move.b	(a3,d1.w),d0
		cmpi.b	#-1,d0
		bne.s	TailS3_loc_144E4
		move.b	#0,obAniFrame(a1)
		move.b	(a3),d0

TailS3_loc_144E4:
		move.w	d0,obFrame(a1)

TailS3_loc_144F8:
		; Retry a deferred upload every frame; the shared loader skips cached art.
		move.w	obFrame(a1),d0
		bsr.w	Perform_Player_DPLC
		move.l	obVelX(a0),d0			; both signed velocities form one pair
		move.l	d0,obVelX(a1)
		move.l	d0,(Tails_Carry_SavedXSpeed).w
		; The flight update only needs its actor and the object-loop counter
		; when the passenger's collision and landing callback return.
		movem.l	d7/a0,-(sp)
		movea.l	a1,a0
		cmpi.b	#CharacterID_Tails,character_id(a0)
		bne.s	.sonic_collision
		bsr.w	Tails_DoLevelCollision
		bra.s	.collision_done
.sonic_collision:
		bsr.w	Sonic_DoLevelCollision
.collision_done:
		movem.l	(sp)+,d7/a0
		rts
; ---------------------------------------------------------------------------
Tails_CarryFrames:
		dc.b $50,afEnd	; existing Hang2 body, valid for both sizes
		even
Knuckles_CarryFrames:
		; S&K AniRaw_Tails_Carry ($91,$90,$92), in our reordered mapping IDs.
		dc.b KnucklesFrame_Carried,KnucklesFrame_Carried
		dc.b KnucklesFrame_CarrySideA,KnucklesFrame_CarrySideA,KnucklesFrame_CarrySideA
		dc.b KnucklesFrame_CarrySideA,KnucklesFrame_CarrySideA,KnucklesFrame_CarrySideA
		dc.b KnucklesFrame_CarrySideB,KnucklesFrame_CarrySideB,KnucklesFrame_CarrySideB
		dc.b KnucklesFrame_CarrySideB,KnucklesFrame_CarrySideB,KnucklesFrame_CarrySideB
		dc.b KnucklesFrame_Carried,KnucklesFrame_Carried,afEnd
Knuckles_MiniCarryFrames:
		; Miniature sheet lacks the full-size sway; retain its existing grips.
		dc.b KnucklesFrame_MiniCarried,$E9,$EA,$E9,KnucklesFrame_MiniCarried,$E9,$EA,$E9,afEnd
		even
SonAni_Carried:
		dc.b Sonic_CarriedFrameDelay	; also available through Sonic's normal animation table
AniRaw_Tails_Carry:
		; Existing prototype poses: centre, sway left, centre, sway right.
		dc.b SonicFrame_CarriedBase+2,SonicFrame_CarriedBase+1,SonicFrame_CarriedBase,SonicFrame_CarriedBase+1
		dc.b SonicFrame_CarriedBase+2,SonicFrame_CarriedBase+3,SonicFrame_CarriedBase+4,SonicFrame_CarriedBase+3,afEnd
		even
; ---------------------------------------------------------------------------

TailS3_loc_14534:
		tst.b	Tails_Carry_RegrabDelay-Tails_CarryingPlayer_flag(a2)
		beq.s	TailS3_loc_14542
		subq.b	#1,Tails_Carry_RegrabDelay-Tails_CarryingPlayer_flag(a2)
		bne.w	TailS3_locret_1459C

TailS3_loc_14542:
		move.w	obX(a1),d0
		sub.w	obX(a0),d0
		addi.w	#$10,d0
		cmpi.w	#$20,d0
		bhs.w	TailS3_locret_1459C
		move.w	obY(a1),d1
		sub.w	obY(a0),d1
		bsr.w	Tails_CPU_WrapHeight
		sub.w	d2,d1
		subq.w	#4,d1
TailS3_loc_1456C:
		cmpi.w	#$10,d1
		bhs.w	TailS3_locret_1459C
		tst.b	obControl(a1)
		bne.s	TailS3_locret_1459C
		cmpi.b	#4,obRoutine(a1)
		bhs.s	TailS3_locret_1459C
		tst.w	(Debug_placement_mode).w
		bne.s	TailS3_locret_1459C
		tst.b	spindash_flag(a1)
		bne.s	TailS3_locret_1459C
		move.b	obTopSolidBit(a0),d0
		cmp.b	obTopSolidBit(a1),d0
		bne.s	TailS3_locret_1459C	; behind the cover, beyond Tails's reach
		bsr.s	TailS3_sub_1459E
		move.b	#Tails_CarryingP1,(a2)
		cmpa.w	#v_player,a1
		beq.s	.grab
		move.b	#Tails_CarryingP2,(a2)
		clr.w	(Tails_CPU_reach_state).w
		clr.b	(Tails_CPU_auto_jump_flag).w
		move.w	#6,(Tails_CPU_routine).w
.grab:
		move.w	#SndID_TailsGrab,d0
		jmp	(PlaySound_Special).l

TailS3_locret_1459C:
		rts
; End of function Tails_CarryPlayer


; =============== S U B R O U T I N E =======================================


TailS3_sub_1459E:
		exg	a0,a1
		bsr.w	Tails_DetachStandingObject
		exg	a0,a1
		clr.w	obInertia(a1)
		clr.w	obAngle(a1)
		move.w	obX(a0),obX(a1)
		move.w	obY(a0),obY(a1)
		add.w	d2,obY(a1)
		clr.b	double_jump_flag(a1)
		clr.b	player_air_follow(a1)
		move.w	#AniIDSonAni_Carried<<8,obAnim(a1)
		move.w	#SonicFrame_CarriedFirst,obFrame(a1)
		cmpi.b	#CharacterID_Tails,character_id(a1)
		bne.s	.not_fox
		move.w	#AniIDSonAni_Hang2<<8,obAnim(a1)
		move.w	#$50,obFrame(a1)
		bra.s	.picked_up
.not_fox:
		cmpi.b	#CharacterID_Knuckles,character_id(a1)
		bne.s	.picked_up
		move.w	#AniIDSonAni_Hang2<<8,obAnim(a1)
		move.w	#KnucklesFrame_Carried,obFrame(a1)
		cmpi.l	#Map_MiniKnuckles,obMap(a1)
		bne.s	.picked_up
		move.w	#KnucklesFrame_MiniCarried,obFrame(a1)
.picked_up:
		move.b	#0,obTimeFrame(a1)
		move.b	#0,obAniFrame(a1)
		move.b	#3,obControl(a1)
		bset	#status.player.in_air,obStatus(a1)
		bclr	#status.player.rolljumping,obStatus(a1)
		move.b	#0,spindash_flag(a1)
		andi.b	#$FC,obRender(a1)
		andi.b	#$FE,obStatus(a1)
		move.b	obStatus(a0),d0
		andi.b	#1,d0
		or.b	d0,obRender(a1)
		or.b	d0,obStatus(a1)
		move.l	obVelX(a0),d0
		move.l	d0,(Tails_Carry_SavedXSpeed).w
		move.l	d0,obVelX(a1)
		; The pickup frame must upload the hanging pose before either sprite is drawn.
		move.w	obFrame(a1),d0
		move.l	a2,-(sp)
		jsr	(Perform_Player_DPLC).l
		movea.l	(sp)+,a2
TailS3_locret_14630:
		rts
; End of function TailS3_sub_1459E


; =============== S U B R O U T I N E =======================================



Tails_Move_FlySwim:
		btst	#0,(Timer_frames+1).w
		beq.s	TailS3_loc_14836
		tst.b	tails_flight_energy(a0)
		beq.s	TailS3_loc_14836
		subq.b	#1,tails_flight_energy(a0)

TailS3_loc_14836:
		cmpi.b	#1,tails_flight_flag(a0)
		beq.s	TailS3_loc_14860
		cmpi.w	#-Tails_FlapRiseLimit,obVelY(a0)
		blt.s	TailS3_loc_14858
		subi.w	#Tails_FlapAcceleration,obVelY(a0)
		addq.b	#1,tails_flight_flag(a0)
		cmpi.b	#Tails_FlapStateLimit,tails_flight_flag(a0)
		bne.s	TailS3_loc_1485E

TailS3_loc_14858:
		move.b	#1,tails_flight_flag(a0)

TailS3_loc_1485E:
		bra.s	TailS3_loc_14892
; ---------------------------------------------------------------------------

TailS3_loc_14860:
		move.b	(v_jpadpresslogical2).w,d0
		andi.b	#button_A_mask|button_B_mask|button_C_mask,d0
		beq.s	TailS3_loc_1488C
		cmpi.w	#-Tails_FlapRiseLimit,obVelY(a0)
		blt.s	TailS3_loc_1488C
		tst.b	tails_flight_energy(a0)
		beq.s	TailS3_loc_1488C
		btst	#status.player.underwater,obStatus(a0)
		beq.s	TailS3_loc_14886
		tst.b	(Tails_CarryingPlayer_flag).w
		bne.s	TailS3_loc_1488C

TailS3_loc_14886:
		move.b	#2,tails_flight_flag(a0)

TailS3_loc_1488C:
		addi.w	#Tails_FlightGravity,obVelY(a0)

TailS3_loc_14892:
		move.w	(Camera_Min_Y_pos).w,d0
		addi.w	#$10,d0
		cmp.w	obY(a0),d0
		blt.s	Tails_Set_Flying_Animation
		tst.w	obVelY(a0)
		bpl.s	Tails_Set_Flying_Animation
		move.w	#0,obVelY(a0)
; End of function Tails_Move_FlySwim


; =============== S U B R O U T I N E =======================================


Tails_Set_Flying_Animation:
		btst	#status.player.underwater,obStatus(a0)
		bne.s	TailS3_loc_14914
		moveq	#$20,d0
		tst.w	obVelY(a0)
		bpl.s	TailS3_loc_148C4
		moveq	#$21,d0

TailS3_loc_148C4:
		tst.b	(Tails_CarryingPlayer_flag).w
		beq.s	TailS3_loc_148CC
		addq.b	#2,d0

TailS3_loc_148CC:
		tst.b	tails_flight_energy(a0)
		bne.s	TailS3_loc_148F4
		moveq	#$24,d0
		move.b	d0,obAnim(a0)
		tst.b	obRender(a0)
		bpl.s	TailS3_locret_148F2
		move.b	(Timer_frames+1).w,d0
		addq.b	#8,d0
		andi.b	#$F,d0
		bne.s	TailS3_locret_148F2
		move.w	#SndID_TailsFlyingTired,d0
		jsr	(PlaySound_Special).l

TailS3_locret_148F2:
		rts
; ---------------------------------------------------------------------------

TailS3_loc_148F4:
		move.b	d0,obAnim(a0)
		tst.b	obRender(a0)
		bpl.s	TailS3_locret_14912
		move.b	(Timer_frames+1).w,d0
		addq.b	#8,d0
		andi.b	#$F,d0
		bne.s	TailS3_locret_14912
		move.w	#SndID_TailsFlying,d0
		jsr	(PlaySound_Special).l

TailS3_locret_14912:
		rts
; ---------------------------------------------------------------------------

TailS3_loc_14914:
		moveq	#$25,d0
		tst.w	obVelY(a0)
		bpl.s	TailS3_loc_1491E
		moveq	#$26,d0

TailS3_loc_1491E:
		tst.b	(Tails_CarryingPlayer_flag).w
		beq.s	TailS3_loc_14926
		moveq	#$27,d0

TailS3_loc_14926:
		tst.b	tails_flight_energy(a0)
		bne.s	TailS3_loc_1492E
		moveq	#$28,d0

TailS3_loc_1492E:
		move.b	d0,obAnim(a0)
		rts
; End of function Tails_Set_Flying_Animation

; ---------------------------------------------------------------------------


; Preserve the solo Tails bank; mode 5's lead uses the vacant Sonic bank.
Tails_SelectSpeedBank:
		lea	(Tails_top_speed).w,a4
		cmpa.w	#v_player,a0
		bne.s	.return
		cmpi.w	#PlayerMode_TailsAndTails,(Player_mode).w
		bne.s	.return
		lea	(Sonic_top_speed).w,a4
.return:
		rts

Tails_InputAcceleration_Path:
		bsr.w	Tails_SelectSpeedBank
		move.w	(a4),d6
		move.w	PlayerSpeed_AccelerationOffset(a4),d5
		move.w	PlayerSpeed_DecelerationOffset(a4),d4
		tst.b	obStatusSecondary(a0)
		bmi.w	TailS3_loc_14B5C
		tst.b	move_lock(a0)
		bne.w	Tails_ResetScr
		btst	#button_left,(v_jpadholdlogical2).w
		beq.s	TailS3_loc_14A0A
		bsr.w	TailS3_sub_14C20

TailS3_loc_14A0A:
		btst	#button_right,(v_jpadholdlogical2).w
		beq.s	TailS3_loc_14A16
		bsr.w	TailS3_sub_14CAC

TailS3_loc_14A16:
		move.b	obAngle(a0),d0
		addi.b	#$20,d0
		andi.b	#$C0,d0
		bne.w	Tails_ResetScr
		tst.w	obInertia(a0)
		bne.w	Tails_ResetScr
		bclr	#status.player.pushing,obStatus(a0)
		move.b	#5,obAnim(a0)
		btst	#status.player.on_object,obStatus(a0)
		beq.s	TailS3_loc_14A6C
		jsr	(Player_GetStandingObject).l
		movea.l	a3,a1
		tst.b	obStatus(a1)
		bmi.s	TailS3_loc_14AA0
		moveq	#0,d1
		move.b	width_pixels(a1),d1
		move.w	d1,d2
		add.w	d2,d2
		subq.w	#4,d2
		add.w	obX(a0),d1
		sub.w	obX(a1),d1
		cmpi.w	#4,d1
		blt.s	TailS3_loc_14A92
		cmp.w	d2,d1
		bge.s	TailS3_loc_14A82
		bra.s	TailS3_loc_14AA0
; ---------------------------------------------------------------------------

TailS3_loc_14A6C:
		move.w	obX(a0),d3
		bsr.w	ChkFloorEdge_Part2
		cmpi.w	#$C,d1
		blt.s	TailS3_loc_14AA0
		cmpi.b	#3,next_tilt(a0)
		bne.s	TailS3_loc_14A8A

TailS3_loc_14A82:
		bclr	#status.player.x_flip,obStatus(a0)
		bra.s	TailS3_loc_14A98
; ---------------------------------------------------------------------------

TailS3_loc_14A8A:
		cmpi.b	#3,tilt(a0)
		bne.s	TailS3_loc_14AA0

TailS3_loc_14A92:
		bset	#status.player.x_flip,obStatus(a0)

TailS3_loc_14A98:
		move.b	#6,obAnim(a0)
		bra.w	Tails_ResetScr
; ---------------------------------------------------------------------------

TailS3_loc_14AA0:
		bra.w	Tails_Duck

TailS3_loc_14B26:
TailS3_loc_14B30:
		move.b	(v_jpadholdlogical2).w,d0
		andi.b	#button_left_mask|button_right_mask,d0
		bne.s	TailS3_loc_14B5C
		move.w	obInertia(a0),d0
		beq.s	TailS3_loc_14B5C
		bmi.s	TailS3_loc_14B50
		sub.w	d5,d0
		bcc.s	TailS3_loc_14B4A
		move.w	#0,d0

TailS3_loc_14B4A:
		move.w	d0,obInertia(a0)
		bra.s	TailS3_loc_14B5C
; ---------------------------------------------------------------------------

TailS3_loc_14B50:
		add.w	d5,d0
		bcc.s	TailS3_loc_14B58
		move.w	#0,d0

TailS3_loc_14B58:
		move.w	d0,obInertia(a0)

TailS3_loc_14B5C:
		jmp	(Player_Traction).l
; End of function Tails_InputAcceleration_Path


; =============== S U B R O U T I N E =======================================


TailS3_sub_14C20:
		move.w	obInertia(a0),d0
		beq.s	TailS3_loc_14C28
		bpl.s	TailS3_loc_14C5A

TailS3_loc_14C28:
		bset	#status.player.x_flip,obStatus(a0)
		bne.s	TailS3_loc_14C3C
		bclr	#status.player.pushing,obStatus(a0)
		move.b	#1,obPrevAni(a0)

TailS3_loc_14C3C:
		sub.w	d5,d0
		move.w	d6,d1
		neg.w	d1
		cmp.w	d1,d0
		bgt.s	TailS3_loc_14C4E
		add.w	d5,d0
		cmp.w	d1,d0
		ble.s	TailS3_loc_14C4E
		move.w	d1,d0

TailS3_loc_14C4E:
		move.w	d0,obInertia(a0)
		move.b	#0,obAnim(a0)
		rts
; ---------------------------------------------------------------------------

TailS3_loc_14C5A:
		sub.w	d4,d0
		bcc.s	TailS3_loc_14C62
		move.w	#-$80,d0

TailS3_loc_14C62:
		move.w	d0,obInertia(a0)
	if FixBugs
		move.b	obAngle(a0),d1
		addi.b	#$20,d1
		andi.b	#$C0,d1
	else
		; These three instructions partially overwrite the inertia value in
		; 'd0'! This causes the character to trigger their skidding
		; animation at different speeds depending on whether they're going
		; right or left. To fix this, make these instructions use 'd1'
		; instead.
		move.b	obAngle(a0),d0
		addi.b	#$20,d0
		andi.b	#$C0,d0
	endif
		bne.s	TailS3_locret_14CAA
		cmpi.w	#$400,d0
		blt.s	TailS3_locret_14CAA
		tst.b	flip_turned(a0)
		bmi.s	TailS3_locret_14CAA
		move.w	#SndID_Skidding,d0
		jsr	(PlaySound_Special).l
		move.b	#$D,obAnim(a0)
		bclr	#status.player.x_flip,obStatus(a0)

TailS3_locret_14CAA:
		rts
; End of function TailS3_sub_14C20


; =============== S U B R O U T I N E =======================================


TailS3_sub_14CAC:
		move.w	obInertia(a0),d0
		bmi.s	TailS3_loc_14CE0
		bclr	#status.player.x_flip,obStatus(a0)
		beq.s	TailS3_loc_14CC6
		bclr	#status.player.pushing,obStatus(a0)
		move.b	#1,obPrevAni(a0)

TailS3_loc_14CC6:
		add.w	d5,d0
		cmp.w	d6,d0
		blt.s	TailS3_loc_14CD4
		sub.w	d5,d0
		cmp.w	d6,d0
		bge.s	TailS3_loc_14CD4
		move.w	d6,d0

TailS3_loc_14CD4:
		move.w	d0,obInertia(a0)
		move.b	#0,obAnim(a0)
		rts
; ---------------------------------------------------------------------------

TailS3_loc_14CE0:
		add.w	d4,d0
		bcc.s	TailS3_loc_14CE8
		move.w	#$80,d0

TailS3_loc_14CE8:
		move.w	d0,obInertia(a0)
	if FixBugs
		move.b	obAngle(a0),d1
		addi.b	#$20,d1
		andi.b	#$C0,d1
	else
		; These three instructions partially overwrite the inertia value in
		; 'd0'! This causes the character to trigger their skidding
		; animation at different speeds depending on whether they're going
		; right or left. To fix this, make these instructions use 'd1'
		; instead.
		move.b	obAngle(a0),d0
		addi.b	#$20,d0
		andi.b	#$C0,d0
	endif
		bne.s	TailS3_locret_14D30
		cmpi.w	#-$400,d0
		bgt.s	TailS3_locret_14D30
		tst.b	flip_turned(a0)
		bmi.s	TailS3_locret_14D30
		move.w	#SndID_Skidding,d0
		jsr	(PlaySound_Special).l
		move.b	#$D,obAnim(a0)
		bset	#status.player.x_flip,obStatus(a0)

TailS3_locret_14D30:
		rts
; End of function TailS3_sub_14CAC


; =============== S U B R O U T I N E =======================================



Tails_Duck:
		btst	#button_down,(v_jpadholdlogical2).w	; is down being pressed?
		beq.s	Tails_LookUp			; if not, branch
		bsr.w	Player_EnterDuck
		jsr	(Player_LookDown).l
		bra.w	TailS3_loc_14B26

Tails_LookUp:
		btst	#button_up,(v_jpadholdlogical2).w	; is up being pressed?
		beq.s	Tails_ResetScr			; if not, branch
		move.b	#AniIDSonAni_LookUp,obAnim(a0)	; use "looking up" animation
		cmpa.w	#v_player,a0			; only the camera's player can move its bias
		bne.w	TailS3_loc_14B26
		addq.b	#1,scroll_delay_counter(a0)
		cmpi.b	#Camera_LookDelay,scroll_delay_counter(a0)
		blo.s	Tails_ResetScr_Part2
		move.b	#Camera_LookDelay,scroll_delay_counter(a0)
		cmpi.w	#Camera_LookUpLimit,(Camera_Y_pos_bias).w
		beq.w	TailS3_loc_14B26
		addq.w	#Camera_LookPanSpeed,(Camera_Y_pos_bias).w
		bra.w	TailS3_loc_14B26
; ---------------------------------------------------------------------------
; loc_1C1A2:
Tails_ResetScr_Traction:
		bsr.w	Player_ResetScr
		bra.w	TailS3_loc_14B5C
Tails_ResetScr:
		bsr.w	Player_ResetScr
		bra.w	TailS3_loc_14B26
Tails_ResetScr_Part2:
		bsr.w	Player_ResetScr_Part2
		bra.w	TailS3_loc_14B26

; ---------------------------------------------------------------------------
; updates Tails's speed on the ground
; ---------------------------------------------------------------------------


Tails_RollSpeed:
		bsr.w	Player_ResetScr
		bsr.w	Tails_SelectSpeedBank
		move.w	PlayerSpeed_AccelerationOffset(a4),d5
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
		btst	#button_left,(v_jpadholdlogical2).w
		beq.s	.notleft
		bsr.w	Tails_RollLeft
.notleft:
		btst	#button_right,(v_jpadholdlogical2).w
		beq.s	.friction
		bsr.w	Tails_RollRight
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
		jsr	(Player_StopRolling).l
		bra.s	.velocity
.keeprolling:
		move.w	#Sonic_ForcedRollSpeed,obInertia(a0)
		btst	#status.player.x_flip,obStatus(a0)
		beq.s	.velocity
		neg.w	obInertia(a0)
		bra.s	.velocity
.tunnel_stop:
		clr.b	spindash_flag(a0)
		jsr	(Player_StopRolling).l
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


Tails_RollLeft:
		move.w	obInertia(a0),d0
		beq.s	TailPhysics_loc_100C8
		bpl.s	TailPhysics_loc_100D6

TailPhysics_loc_100C8:
		bset	#0,obStatus(a0)
		move.b	#AniIDSonAni_Roll,obAnim(a0)
		rts
; ---------------------------------------------------------------------------

TailPhysics_loc_100D6:
		sub.w	d4,d0
		bhs.s	TailPhysics_loc_100DE
		move.w	#-$80,d0

TailPhysics_loc_100DE:
		move.w	d0,obInertia(a0)
		rts
; End of function Tails_RollLeft


; =============== S U B R O U T I N E =======================================


Tails_RollRight:
		move.w	obInertia(a0),d0
		bmi.s	TailPhysics_loc_100F8
		bclr	#0,obStatus(a0)
		move.b	#AniIDSonAni_Roll,obAnim(a0)
		rts
; ---------------------------------------------------------------------------

TailPhysics_loc_100F8:
		add.w	d4,d0
		bhs.s	TailPhysics_loc_10100
		move.w	#$80,d0

TailPhysics_loc_10100:
		move.w	d0,obInertia(a0)
		rts
; End of function Tails_RollRight


; =============== S U B R O U T I N E =======================================


Tails_JumpDirection:
		bsr.w	Tails_SelectSpeedBank
		move.w	(a4),d6
		move.w	PlayerSpeed_AccelerationOffset(a4),d5
		asl.w	#1,d5
	;	btst	#4,obStatus(a0)
	;	bne.s	loc_10150
		move.w	obVelX(a0),d0
		btst	#bitL,(v_jpadholdlogical2).w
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
		btst	#bitR,(v_jpadholdlogical2).w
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

TailPhysics_loc_10162:
		cmpi.w	#-$400,obVelY(a0)
		blo.s	TailPhysics_locret_10190
		move.w	obVelX(a0),d0
		move.w	d0,d1
		asr.w	#5,d1
		beq.s	TailPhysics_locret_10190
		bmi.s	TailPhysics_loc_10184
		sub.w	d1,d0
		bhs.s	TailPhysics_loc_1017E
		clr.w	d0

TailPhysics_loc_1017E:
		move.w	d0,obVelX(a0)
		rts
; ---------------------------------------------------------------------------

TailPhysics_loc_10184:
		sub.w	d1,d0
		blo.s	TailPhysics_loc_1018C
		clr.w	d0

TailPhysics_loc_1018C:
		move.w	d0,obVelX(a0)

TailPhysics_locret_10190:
		rts
; End of function Tails_JumpDirection


; =============== S U B R O U T I N E =======================================

Tails_Jump:
		move.b	(v_jpadpresslogical2).w,d0
		bra.w	Player_Jump

Tails_JumpHeight:
		tst.b	jumping(a0)
		beq.s	TailS3_loc_15106
		move.w	#-Sonic_JumpReleaseSpeed,d1
		btst	#status.player.underwater,obStatus(a0)
		beq.s	TailS3_loc_150F0
		move.w	#-Sonic_WaterJumpReleaseSpeed,d1

TailS3_loc_150F0:
		cmp.w	obVelY(a0),d1
		ble.s	Tails_Test_For_Flight
		move.b	(v_jpadholdlogical2).w,d0
		andi.b	#button_A_mask|button_B_mask|button_C_mask,d0
		bne.s	TailS3_locret_15104
		move.w	d1,obVelY(a0)

TailS3_locret_15104:
		rts
; ---------------------------------------------------------------------------

TailS3_loc_15106:
		tst.b	spindash_flag(a0)
		bne.s	TailS3_locret_1511A
		cmpi.w	#-Sonic_UpwardSpeedLimit,obVelY(a0)
		bge.s	TailS3_locret_1511A
		move.w	#-Sonic_UpwardSpeedLimit,obVelY(a0)

TailS3_locret_1511A:
		rts
; ---------------------------------------------------------------------------

Tails_Test_For_Flight:
		tst.b	tails_flight_flag(a0)
		bne.s	.return
		move.b	(v_jpadpresslogical2).w,d0
		andi.b	#button_A_mask|button_B_mask|button_C_mask,d0
		beq.s	.return
		cmpa.w	#v_player,a0
		beq.s	.checkroll
		tst.w	(Tails_CPU_idle_timer).w
		beq.s	.return

.checkroll:
		bsr.s	Tails_StartFlight
		bmi.s	.return
		bra.w	Tails_Set_Flying_Animation
.return:
		rts

; Both physical and CPU takeoff need the same clearance and energy budget.
; Return N set when unfolding would overlap terrain.
Tails_StartFlight:
		move.w	default_y_radius(a0),d0
		cmp.w	obHeight(a0),d0
		beq.s	.start
		jsr	(Player_ResizeRoom).l
		bmi.s	.return
		move.w	default_y_radius(a0),d0
		jsr	(Player_Resize).l
.start:
		bclr	#status.player.rolling,obStatus(a0)
		bclr	#status.player.rolljumping,obStatus(a0)
		move.b	#1,tails_flight_flag(a0)
		move.b	#AirFollow_Sustained,player_air_follow(a0)
		move.b	#Tails_FlightBudget,tails_flight_energy(a0)
		moveq	#0,d0
.return:
		rts
; ---------------------------------------------------------------------------

Tails_CheckSpindash:
		tst.b	spindash_flag(a0)
		bne.s	Tails_UpdateSpindash
		cmpi.b	#AniIDSonAni_Duck,obAnim(a0)
		bne.s	.return
		move.b	(v_jpadpresslogical2).w,d0
		andi.b	#btnABC,d0
		beq.s	.return
		move.b	#AniIDSonAni_Spindash,obAnim(a0)
		move.w	#SndID_SpindashRev,d0
		jsr	(PlaySound_Special).l
		move.b	#1,spindash_flag(a0)
		clr.w	spindash_counter(a0)
		bra.w	Tails_SpindashGround
.return:
		rts

Tails_UpdateSpindash:
		btst	#button_down,(v_jpadholdlogical2).w
		bne.w	Tails_ChargingSpindash
		jsr	(Player_EnterRoll).l
		clr.b	spindash_flag(a0)
		moveq	#0,d0
		move.b	spindash_counter(a0),d0	; integer part of the 8.8 charge
		add.w	d0,d0
		move.w	Tails_SpindashSpeeds(pc,d0.w),obInertia(a0)
		cmpa.w	#v_player,a0
		bne.s	.nocamera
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
	.nocamera:
		btst	#status.player.x_flip,obStatus(a0)
		beq.s	.right
		neg.w	obInertia(a0)
.right:
		move.w	#SndID_SpindashRelease,d0
		jsr	(PlaySound_Special).l
		jsr	(Player_InertiaToVelocity).l
		bra.s	Tails_SpindashGround

Tails_SpindashSpeeds:
		dc.w Sonic_SpindashMinSpeed
		dc.w Sonic_SpindashMinSpeed+Sonic_SpindashSpeedStep
		dc.w Sonic_SpindashMinSpeed+2*Sonic_SpindashSpeedStep
		dc.w Sonic_SpindashMinSpeed+3*Sonic_SpindashSpeedStep
		dc.w Sonic_SpindashMinSpeed+4*Sonic_SpindashSpeedStep
		dc.w Sonic_SpindashMinSpeed+5*Sonic_SpindashSpeedStep
		dc.w Sonic_SpindashMinSpeed+6*Sonic_SpindashSpeedStep
		dc.w Sonic_SpindashMinSpeed+7*Sonic_SpindashSpeedStep
		dc.w Sonic_SpindashMinSpeed+8*Sonic_SpindashSpeedStep

Tails_ChargingSpindash:
		tst.w	spindash_counter(a0)
		beq.s	.press
		move.w	spindash_counter(a0),d0
		lsr.w	#Sonic_SpindashDecayShift,d0
		sub.w	d0,spindash_counter(a0)
		bhs.s	.press
		clr.w	spindash_counter(a0)
.press:
		move.b	(v_jpadpresslogical2).w,d0
		andi.b	#btnABC,d0
		beq.s	Tails_SpindashGround
		move.w	#AniIDSonAni_Spindash<<8,obAnim(a0)
		addi.w	#Sonic_SpindashChargeStep,spindash_counter(a0)
		cmpi.w	#Sonic_SpindashMaxCharge,spindash_counter(a0)
		blo.s	.rev
		move.w	#Sonic_SpindashMaxCharge,spindash_counter(a0)
.rev:
		jsr	(PlaySound_Spindash).l

Tails_SpindashGround:
		addq.l	#4,sp			; skip the rest of MdNormal on start, charge and release
		bsr.w	Player_ResetScr
		jsr	(Player_LevelBound).l
		bra.w	AnglePos			; follow the ground while charging


Tails_DoLevelCollision:
		pea	Player_ResetOnFloor2(pc)
		bra.w	Player_AirCollision
; End of function Tails_DoLevelCollision


; =============== S U B R O U T I N E =======================================


; ---------------------------------------------------------------------------

Obj02_Hurt:
		bsr.w	Tails_ReleaseCarry	; release the passenger before recoil
		clr.b	tails_hidden(a0)		; hurt recoil draws the body unconditionally
		bsr.w	Player_ChkInvincibility
		bsr.w	Player_ChkSpeedShoes
		movem.w	obVelX(a0),d0/d2			; load xy speed
		lsl.l	#8,d0					; shift velocity to line up with the middle 16 bits of the 32-bit position
		lsl.l	#8,d2					; shift velocity to line up with the middle 16 bits of the 32-bit position
		add.l	d0,obX(a0)				; add to x-axis position ; note this affects the subpixel position x_sub(a0) = 2+x_pos(a0)
		add.l	d2,obY(a0)				; add to y-axis position ; note this affects the subpixel position y_sub(a0) = 2+y_pos(a0)
		addi.w	#$30,obVelY(a0)
		btst	#6,obStatus(a0)
		beq.s	TailPhysics_loc_1077E
		subi.w	#$20,obVelY(a0)

TailPhysics_loc_1077E:
		tst.w	(Camera_Min_Y_pos).w
		bpl.s	.no_wrap
		andi.w	#Level_YWrapMask,obY(a0)
.no_wrap:
		bsr.w	Tails_HurtStop
		jsr	(Player_LevelBound).l
		bsr.w	RecordTailsMoves
		bsr.w	Tails_Water
		bsr.w	Tails_Animate
		bsr.w	LoadTailsDynPLC
		jmp	(DisplaySprite).l

; =============== S U B R O U T I N E =======================================


Tails_HurtStop:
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
		bsr.w	Tails_DoLevelCollision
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
; End of function Tails_HurtStop

; ---------------------------------------------------------------------------
Obj02_Dead:
		clr.b	tails_hidden(a0)
		bsr.w	Tails_ReleaseCarry
		clr.b	tails_flight_flag(a0)
		cmpa.w	#v_player,a0
		beq.w	Obj01_Dead			; only the primary can spend a life
		move.w	(Camera_Y_pos).w,d0
		addi.w	#Sonic_DeathScreenMargin,d0
		cmp.w	obY(a0),d0
		bge.w	Player_DeathFall
		jsr	(Player_ClearPowerUps).l
		move.b	#2,obRoutine(a0)
		bsr.w	TailS3_sub_13ECA		; return the companion to catch-up
		bra.w	Player_DeathFall

Tails_DeathAnimate:
		bsr.w	RecordTailsMoves
		bsr.w	Tails_Animate
		bsr.w	LoadTailsDynPLC
		jmp	(DisplaySprite).l

; =============== S U B R O U T I N E =======================================



Tails_Animate:
Animate_Tails:
		lea	(AniTails).l,a1

Animate_Tails_Part2:
		moveq	#0,d0
		move.b	obAnim(a0),d0
		cmp.b	obPrevAni(a0),d0
		beq.s	TailS3_loc_1588A
		move.b	d0,obPrevAni(a0)
		move.b	#0,obAniFrame(a0)
		move.b	#0,obTimeFrame(a0)
		bclr	#status.player.pushing,obStatus(a0)

TailS3_loc_1588A:
		; The miniature rotor is part of the body. Preserve the normal IDs
		; used by flight/carry AI, selecting its five scripts only here.
		cmpi.b	#$20,d0
		blo.s	.index
		cmpi.b	#$25,d0
		bhs.s	.index
		cmpi.l	#Map_MiniTails,obMap(a0)
		bne.s	.index
		subi.w	#$20,d0
		lea	(AniMiniTailsFlight).l,a1
.index:
		add.w	d0,d0
		adda.w	(a1,d0.w),a1
		move.b	(a1),d0
		bpl.w	PlayerAnim_Timed	; ordinary scripts use the common player decoder
TailS3_loc_158FA:
		addq.b	#1,d0
		bne.w	TailS3_loc_159C8
		moveq	#0,d0
		tst.b	flip_turned(a0)
		bmi.w	TAnim_Tumble
		move.b	flip_angle(a0),d0
		bne.w	TAnim_Tumble
		moveq	#0,d1
		move.b	obAngle(a0),d0
		bmi.s	TailS3_loc_1591E
		beq.s	TailS3_loc_1591E
		subq.b	#1,d0

TailS3_loc_1591E:
		move.b	obStatus(a0),d2
		andi.b	#1,d2
		bne.s	TailS3_loc_1592A
		not.b	d0

TailS3_loc_1592A:
		addi.b	#$10,d0
		bpl.s	TailS3_loc_15932
		moveq	#3,d1

TailS3_loc_15932:
		andi.b	#$FC,obRender(a0)
		eor.b	d1,d2
		or.b	d2,obRender(a0)
		btst	#status.player.pushing,obStatus(a0)
		bne.w	TailS3_loc_15A14
		lsr.b	#4,d0
		andi.b	#6,d0
		move.w	obInertia(a0),d2
		bpl.s	TailS3_loc_15956
		neg.w	d2

TailS3_loc_15956:
		tst.b	obStatusSecondary(a0)
		bpl.w	TailS3_loc_15960
		add.w	d2,d2

TailS3_loc_15960:
		move.b	d0,d3
		add.b	d3,d3
		add.b	d3,d3
		lea	(AniTails00).l,a1
		cmpi.w	#$600,d2
		blo.s	TailS3_loc_1598A
		lea	(AniTails01).l,a1
		move.b	d0,d3
		add.b	d3,d3
		cmpi.w	#$700,d2
		blo.s	TailS3_loc_1598A
		lea	(AniTails1F).l,a1
		move.b	d0,d3

TailS3_loc_1598A:
		moveq	#0,d0
		moveq	#0,d1
		move.b	obAniFrame(a0),d1
		move.b	1(a1,d1.w),d0
		cmpi.b	#-1,d0
		bne.s	TailS3_loc_159A4
		move.b	#0,obAniFrame(a0)
		move.b	1(a1),d0

TailS3_loc_159A4:
		add.b	d3,d0
		move.w	d0,obFrame(a0)
		subq.b	#1,obTimeFrame(a0)
		bpl.s	TailS3_locret_159C6
		neg.w	d2
		addi.w	#$800,d2
		bpl.s	TailS3_loc_159BC
		moveq	#0,d2

TailS3_loc_159BC:
		lsr.w	#8,d2
		move.b	d2,obTimeFrame(a0)
		addq.b	#1,obAniFrame(a0)

TailS3_locret_159C6:
		rts
; ---------------------------------------------------------------------------

TAnim_Tumble:
		moveq	#TailsFrame_TumbleFirst,d3	; Tails body frames
		bra.w	PlayerAnim_Tumble
; ---------------------------------------------------------------------------

TailS3_loc_159C8:
		addq.b	#1,d0
		bne.w	TailS3_loc_15A3C
		move.b	obStatus(a0),d1
		andi.b	#1,d1
		andi.b	#$FC,obRender(a0)
		or.b	d1,obRender(a0)
		subq.b	#1,obTimeFrame(a0)
		bpl.w	SAnim_Delay
		move.w	obInertia(a0),d2
		bpl.s	TailS3_loc_159EE
		neg.w	d2

TailS3_loc_159EE:
		lea	(AniTails03).l,a1
		cmpi.w	#$600,d2
		bhs.s	TailS3_loc_15A00
		lea	(AniTails02).l,a1

TailS3_loc_15A00:
		neg.w	d2
		addi.w	#$400,d2
		bpl.s	TailS3_loc_15A0A
		moveq	#0,d2

TailS3_loc_15A0A:
		lsr.w	#8,d2
		move.b	d2,obTimeFrame(a0)
		bra.w	PlayerAnim_NextFrame
; ---------------------------------------------------------------------------

TailS3_loc_15A14:
		; Pushing faces the wall on every tick, including held frames.
		move.b	obStatus(a0),d1
		andi.b	#1,d1
		andi.b	#~(1<<render_flags.x_flip|1<<render_flags.y_flip),obRender(a0)
		or.b	d1,obRender(a0)
		subq.b	#1,obTimeFrame(a0)
		bpl.w	SAnim_Delay
		move.w	obInertia(a0),d2
		bmi.s	TailS3_loc_15A24
		neg.w	d2

TailS3_loc_15A24:
		addi.w	#$800,d2
		bpl.s	TailS3_loc_15A2C
		moveq	#0,d2

TailS3_loc_15A2C:
		lsr.w	#6,d2
		move.b	d2,obTimeFrame(a0)
		lea	(AniTails04).l,a1
		bra.w	PlayerAnim_NextFrame
; ---------------------------------------------------------------------------

TailS3_loc_15A3C:
		subq.b	#1,obTimeFrame(a0)
		bpl.w	SAnim_Delay
		move.w	obVelX(a2),d1
		move.w	obVelY(a2),d2
		jsr	(CalcAngle).l

TailS3_loc_15A5E:
		moveq	#0,d1
		move.b	obStatus(a0),d2
		andi.b	#1,d2
		bne.s	TailS3_loc_15A6E
		not.b	d0
		bra.s	TailS3_loc_15A72
; ---------------------------------------------------------------------------

TailS3_loc_15A6E:
		addi.b	#$80,d0

TailS3_loc_15A72:
		addi.b	#$10,d0
		bpl.s	TailS3_loc_15A7A
		moveq	#3,d1

TailS3_loc_15A7A:
		andi.b	#$FC,obRender(a0)
		eor.b	d1,d2
		or.b	d2,obRender(a0)
TailS3_loc_15A92:
		lsr.b	#3,d0
		andi.w	#$C,d0		; four consecutive four-frame tail angle groups
		move.w	d0,d3
		lea	(AniTails_Tail03).l,a1
		move.b	#3,obTimeFrame(a0)
		bsr.w	PlayerAnim_NextFrame
		add.w	d3,obFrame(a0)
		rts
; ---------------------------------------------------------------------------
AniTails:
		include "animations/Tails.asm"
; ---------------------------------------------------------------------------


; ---------------------------------------------------------------------------
; S3&K word-count/run DPLCs, through the shared atomic queue loader.
; The tail has its own art/table; its largest upload uses nine tiles before the rings.
; ---------------------------------------------------------------------------

Tails_SelectTailArt:
		lea	(TailsTails_LastLoadedDPLC).w,a3
		move.w	#ArtTile_TailsTails*tile_size,d4
		cmpa.w	#v_player1tails,a0
		bne.s	.return
		lea	(Tails_PrimaryTailCache).w,a3
		move.w	#ArtTile_PrimaryTailsTail*tile_size,d4
.return:
		rts

LoadTailsTailsDynPLC:
		move.w	obFrame(a0),d0
		bsr.s	Tails_SelectTailArt
		cmpi.w	#$FF,d0
		bhs.s	.load
		cmp.b	(a3),d0
		beq.s	.return
.load:
		cmpi.l	#Map_MiniTailsTail,obMap(a0)
		beq.s	.mini
		lea	(TailsTailsDynPLC).l,a2
		move.l	#Art_Tails_Tails,d6
		jmp	(Load_DynamicPLC.uncached).l
.mini:
		lea	(MiniTailsTailDynPLC).l,a2
		move.l	#Art_MiniTailsTail,d6
		jmp	(Load_DynamicPLC.uncached).l
.return:
		rts

LoadTailsDynPLC:
		move.w	obFrame(a0),d0
LoadTailsDynPLC_Frame:
		lea	(Tails_LastLoadedDPLC).w,a3
		move.w	#ArtTile_Tails*tile_size,d4
		cmpa.w	#v_player,a0
		bne.s	.cache
		cmpi.w	#PlayerMode_TailsAndTails,(Player_mode).w
		bne.s	.cache
		lea	(Sonic_LastLoadedDPLC).w,a3
		move.w	#ArtTile_Sonic*tile_size,d4
.cache:
		cmpi.w	#$FF,d0
		bhs.s	.load
		cmp.b	(a3),d0
		beq.s	.return			; unchanged body frames need no source selection
.load:
		cmpi.l	#Map_MiniTails,obMap(a0)
		beq.s	.mini
		lea	(TailsDynPLC).l,a2
		move.l	#Art_Tails,d6
		cmpi.w	#Tails_ExtraFirstFrame,d0
		blo.s	.ready
		move.l	#Art_Tails_Extra,d6
.ready:
		jmp	(Load_DynamicPLC.uncached).l

.mini:
		lea	(MiniTailsDynPLC).l,a2
		move.l	#Art_MiniTails,d6
		jmp	(Load_DynamicPLC.uncached).l
.return:
		rts

; S3&K carry animation calls this for the player in a1, using d0 as frame.
Perform_Player_DPLC:
		movem.l	a0-a1,-(sp)
		movea.l	a1,a0
		cmpi.l	#Obj02,code(a0)
		beq.s	.tails
		jsr	(LoadSonicDynPLC_Frame).l
		bra.s	.return
.tails:
		bsr.s	LoadTailsDynPLC_Frame
.return:
		movem.l	(sp)+,a0-a1
		rts
