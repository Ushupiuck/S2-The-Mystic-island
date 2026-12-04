; ---------------------------------------------------------------------------
; Object 17 - pendulums, rotating platforms and S3&K swing lifts (MD CPU).
; Word: PPRD IIII SMMM LLLL
; PP = quarter-turn orientation/phase; D = detachable; R = impulse relay;
; S = optional material sound; IIII = shared platform interaction;
; MMM = movement 0 normal, 1 half, 2 static, 3 rotate, 4 ICZ momentum,
;                5 SOZ half-circle lift, 6 DEZ quarter-circle lift, 7 S2 trap.
; 0-8 links are supported. 9-F are reserved, clamped to 8, never payloads.
; ---------------------------------------------------------------------------
swing_max_links = 8              ; declared packed capacity, including 0 links
swing_orientation = objoff_2E     ; byte: quarter-turn angle
swing_body_shape = obTimeFrame     ; byte: independently selected Obj18 art, 0-4
swing_preset = objoff_2F          ; byte: interaction 0-11; reserved values use 0
swing_helper_ptr = objoff_30      ; long: packed decorative chain
swing_mode_timer = objoff_34      ; word: endpoint pause / static release delay
swing_ang_vel = objoff_36         ; word: 8.8 angular velocity
swing_orig_y = objoff_38          ; word: pivot Y
swing_orig_x = objoff_3A          ; word: pivot X
swing_radius = objoff_3C          ; word: 16*links+8
swing_movement = objoff_3E        ; long: cached movement routine
swing_previous_x = objoff_42      ; word: preceding position / collision X
swing_last_angle = objoff_44      ; word: raw pose angle, $100 before the first pose
swing_contact = objoff_46         ; word: last relay neighbour
swing_cooldown = objoff_48        ; byte: relay feedback guard
swing_motion_type = objoff_49     ; byte: cached movement bits from the placement subtype
swing_impulse = objoff_4A         ; word: pending signed world impulse
swing_body = objoff_4C            ; word: owned Obj18 body, attached or released
swing_helper_owner = objoff_4C    ; word: back-reference in the packed helper
swing_debris_speed = swing_impulse ; word: fall velocity in the detached helper
swing_debris_life = swing_helper_owner ; word: remaining updates in the detached helper
swing_mode_started = obAnim      ; 0 idle/global, 1 active, 2 relay active, 3 relay rest
swing_dir_flag = obPrevAni
status_standing_mask = $18

swing_motion_mask = $70
swing_motion_half = $10
swing_motion_static = $20
swing_motion_momentum = $40
swing_pose_unset = $100
swing_detach_bit = 4              ; bit 12 in the subtype's high byte
swing_relay_bit = 5               ; bit 13 in the subtype's high byte
swing_debris_gravity = $18

; ---------------------------------------------------------------------------
; Keep the suspension's code pointer stable for the body, helper and relay.
; ---------------------------------------------------------------------------
SwingingPtfm:
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	SwingingPtfm_Index(pc,d0.w),d0
		jmp	SwingingPtfm_Index(pc,d0.w)
SwingingPtfm_Index:
		dc.w	SwingingPtfm_Init-SwingingPtfm_Index
		dc.w	SwingingPtfm_SetSolid-SwingingPtfm_Index
		dc.w	SwingingPtfm_PostDetach-SwingingPtfm_Index

SwingingPtfm_HelperDisplay:
		movea.w	swing_helper_owner(a0),a1
		cmpi.l	#SwingingPtfm,code(a1)
		bne.s	.orphan
		move.l	swing_helper_ptr(a1),d0
		cmpa.l	d0,a0
		bne.s	.orphan
		move.w	#$200,d0
		jmp	DisplaySprite3
.orphan:
		jmp	(DeleteObject).l

SwingingPtfm_ArtTerrain0:
		moveq	#0,d0
		bra.s	SwingingPtfm_InitArt
SwingingPtfm_ArtTerrain1:
		moveq	#1,d0
		bra.s	SwingingPtfm_InitArt
SwingingPtfm_ArtRail:
		moveq	#3,d0
		bra.s	SwingingPtfm_InitArt
SwingingPtfm_ArtBall:
		moveq	#4,d0
		bra.s	SwingingPtfm_InitArt
SwingingPtfm_ArtEnd:
SwingingPtfm_Init:
		moveq	#2,d0
SwingingPtfm_InitArt:
		move.b	d0,swing_body_shape(a0)
		move.l	#SwingingPtfm,code(a0)
		move.b	#2,obRoutine(a0)
		move.l	#Map_Obj17,obMap(a0)
		move.b	#Map_Obj17_height,height_pixels(a0)
		move.w	#make_art_tile(ArtTile_GHZ_MZ_Swing,0,0),obGfx(a0)
		move.b	#4,obRender(a0)
		move.w	#$180,obPriority(a0)
		move.b	#sprite_bound($18,Map_Obj17_width),obActWid(a0)
		move.b	#8,obHeight(a0)
		move.w	obX(a0),swing_orig_x(a0)
		move.w	obY(a0),swing_orig_y(a0)
		cmpi.b	#id_SLZ,(Current_Zone).w
		bne.s	.smz
		move.l	#Map_Obj17_SLZ,obMap(a0)
		move.b	#Map_Obj17_SLZ_height,height_pixels(a0)
		move.w	#make_art_tile(ArtTile_SLZ_Swing,2,0),obGfx(a0)
		move.b	#sprite_bound($20,Map_Obj17_SLZ_width),obActWid(a0)
		move.b	#$10,obHeight(a0)
.smz:
		cmpi.b	#id_SMZ,(Current_Zone).w
		bne.s	.settings
		move.l	#Map_SMZ_Swing,obMap(a0)
		move.b	#Map_SMZ_Swing_height,height_pixels(a0)
		move.w	#ArtTile_SMZ_Atlas,obGfx(a0)
.settings:
		move.w	obSubtype(a0),d4
		move.w	d4,d0
		lsr.w	#8,d0
		move.w	d0,d1
		andi.w	#$F,d0
		cmpi.w	#Platform_SwingPresetCount,d0
		blo.s	.profile_ready
		moveq	#platform_top,d0
.profile_ready:
		move.b	d0,swing_preset(a0)
		andi.w	#$C0,d1
		move.b	d1,swing_orientation(a0)
		moveq	#0,d0
		move.l	d0,swing_helper_ptr(a0)
		move.l	d0,swing_mode_timer(a0)
		move.w	d0,swing_contact(a0)
		move.l	d0,swing_cooldown(a0)
		move.w	d0,swing_body(a0)
		move.w	d0,swing_mode_started(a0)
		move.w	#swing_pose_unset,swing_last_angle(a0)
		move.w	d4,d0
		andi.w	#$F,d0
		cmpi.w	#swing_max_links,d0
		bls.s	.length
		moveq	#swing_max_links,d0
.length:
		lsl.w	#4,d0
		addq.w	#8,d0
		move.w	d0,swing_radius(a0)
		move.w	d4,d0
		andi.w	#swing_motion_mask,d0
		move.b	d0,swing_motion_type(a0)
		lsr.w	#2,d0			; four bytes per motion entry
		lea	SwingingPtfm_MotionIndex(pc),a1
		move.w	2(a1,d0.w),obAngle(a0)
		adda.w	(a1,d0.w),a1
		move.l	a1,swing_movement(a0)
		bsr.w	SwingingPtfm_Move
		bsr.w	SwingingPtfm_TryBody	; first free slot belongs to the physical body
		bsr.w	SwingingPtfm_TryHelper
		move.w	obX(a0),swing_previous_x(a0)
		rts

; ---------------------------------------------------------------------------
; Validate once before the motion step. Rebuild a lost or unallocated chain.
; ---------------------------------------------------------------------------
SwingingPtfm_TryHelper:
		move.l	swing_helper_ptr(a0),d0
		beq.s	.spawn
		movea.l	d0,a1
		cmpi.l	#SwingingPtfm_HelperDisplay,code(a1)
		bne.s	.lost
		move.w	a0,d0
		cmp.w	swing_helper_owner(a1),d0
		beq.s	.return
.lost:
		clr.l	swing_helper_ptr(a0)
.spawn:
		jsr	(FindFreeObj).l
		beq.s	.create
.return:
		rts
.create:
		move.l	#SwingingPtfm_HelperDisplay,code(a1)
		move.l	obMap(a0),obMap(a1)
		move.w	obGfx(a0),obGfx(a1)
		move.b	#$44,obRender(a1)
		move.w	#$180,obPriority(a1)
		move.b	#$90,mainspr_width(a1)
		move.b	#$90,mainspr_height(a1)
		move.b	#2,mainspr_mapframe(a1)
		move.w	swing_radius(a0),d0
		subq.w	#8,d0
		lsr.w	#4,d0
		move.b	d0,mainspr_childsprites(a1)
		move.w	swing_orig_x(a0),obX(a1)
		move.w	swing_orig_y(a0),obY(a1)
		lea	subspr_data(a1),a2
		subq.w	#1,d0
		bmi.s	.helperReady
.links:
		addq.w	#4,a2			; ApplyAngle immediately writes both coordinates
		move.w	#1,(a2)+
		dbf	d0,.links
.helperReady:
		move.l	a1,swing_helper_ptr(a0)
		move.w	a0,swing_helper_owner(a1)
		move.w	swing_last_angle(a0),d0
		bra.w	SwingingPtfm_ApplyAngle_Force	; populate the new helper at the current angle

; ---------------------------------------------------------------------------
; An owned body remains valid through chain allocation and the pose update.
; ---------------------------------------------------------------------------
SwingingPtfm_TryBody:
		move.w	swing_body(a0),d0
		beq.s	.spawn
		movea.w	d0,a1
		cmpi.l	#Platform_SuspendedBody,code(a1)
		bne.s	.lost
		move.w	a0,d0
		cmp.w	Plat_parent(a1),d0
		beq.s	.return
.lost:
		clr.w	swing_body(a0)
.spawn:
		jsr	(Platform_CreateSwingBody).l
		bcs.s	.return
		; Attached body dimensions come from its constructor.
		move.b	obActWid(a1),obActWid(a0)
		move.b	obHeight(a1),obHeight(a0)
.return:
		rts

SwingingPtfm_SetSolid:
		bsr.s	SwingingPtfm_TryBody
		bsr.w	SwingingPtfm_UpdateMotion
		bsr.s	SwingingPtfm_Interact
		cmpi.b	#swing_motion_momentum,swing_motion_type(a0)
		bne.s	.release
		jsr	(Platform_SwingMomentumInput).l
.release:
		bsr.w	SwingingPtfm_DetachCheck
		bsr.w	SwingingPtfm_Relay
		bra.w	SwingingPtfm_ChkDel

; TryBody has validated the body or cleared the reference. The motion path
; updates the suspension and helper without freeing or replacing the body.
SwingingPtfm_Interact:
		move.w	swing_body(a0),d0
		beq.s	.return
		move.l	a0,-(sp)
		movea.w	d0,a0
		jsr	(Platform_UpdateSuspended).l
		movea.l	(sp)+,a0
		movea.w	swing_body(a0),a1
		move.b	obStatus(a1),d0
		or.b	PlatformMount_standing(a1),d0
		andi.b	#status_standing_mask,d0
		andi.b	#$E7,obStatus(a0)
		or.b	d0,obStatus(a0)
.return:
		rts

SwingingPtfm_UpdateMotion:
		bsr.w	SwingingPtfm_TryHelper
SwingingPtfm_Move:
		move.w	obX(a0),swing_previous_x(a0)
		movea.l	swing_movement(a0),a1
		jmp	(a1)

; ---------------------------------------------------------------------------
; Movement callback and initial 8.8 angle, in placement subtype order.
; ---------------------------------------------------------------------------
SwingingPtfm_MotionIndex:
		dc.w	SwingingPtfm_Motion_Normal-SwingingPtfm_MotionIndex,0
		dc.w	SwingingPtfm_Motion_Half-SwingingPtfm_MotionIndex,0
		dc.w	SwingingPtfm_Motion_Static-SwingingPtfm_MotionIndex,0
		dc.w	SwingingPtfm_Motion_Rotate-SwingingPtfm_MotionIndex,0
		dc.w	SwingingPtfm_Motion_Momentum-SwingingPtfm_MotionIndex,0
		dc.w	SwingingPtfm_Motion_SOZ-SwingingPtfm_MotionIndex,$4000
		dc.w	SwingingPtfm_Motion_DEZ-SwingingPtfm_MotionIndex,0
		dc.w	SwingingPtfm_Motion_Trap-SwingingPtfm_MotionIndex,$8000
; ---------------------------------------------------------------------------
SwingingPtfm_Motion_Normal:
		cmpi.b	#2,swing_mode_started(a0)
		bhs.s	SwingingPtfm_Motion_Momentum
		moveq	#0,d0
		move.b	(v_oscillate+$1A).w,d0
		bra.w	SwingingPtfm_ApplyAngle
SwingingPtfm_Motion_Half:
		cmpi.b	#2,swing_mode_started(a0)
		bhs.s	SwingingPtfm_Motion_Momentum
		moveq	#0,d0
		move.b	(v_oscillate+$1A).w,d0
		btst	#0,obStatus(a0)
		beq.s	.clamp
		neg.b	d0
		addi.b	#$80,d0
.clamp:
		cmpi.b	#$40,d0
		bhi.s	.angle
		moveq	#$40,d0
		cmpi.w	#$40,swing_last_angle(a0)
		beq.s	.angle
		tst.b	swing_last_angle(a0)
		bne.s	.angle			; the first pose must not play the stop sound
		move.w	d0,-(sp)
		bsr.w	SwingingPtfm_Sound
		move.w	(sp)+,d0
.angle:
		bra.w	SwingingPtfm_ApplyAngle
SwingingPtfm_Motion_Static:
		moveq	#$40,d0
		bra.w	SwingingPtfm_ApplyAngle
SwingingPtfm_Motion_Rotate:
		moveq	#0,d0
		move.b	obAngle(a0),d0
		addi.w	#$100,obAngle(a0)
		bra.w	SwingingPtfm_ApplyAngle

; ICZ's constant angular acceleration, capped visible excursion and return.
; The angle is displacement from rest; positive displacement travels right.
SwingingPtfm_Motion_Momentum:
		move.w	obAngle(a0),-(sp)
		tst.b	swing_mode_started(a0)
		beq.s	.pose
		cmpi.b	#3,swing_mode_started(a0)
		beq.s	.pose
		move.w	obAngle(a0),d2
		move.w	d2,d3
		move.w	swing_ang_vel(a0),d1
		tst.w	d2
		bmi.s	.left
		subi.w	#$10,d1
		bra.s	.advance
.left:
		addi.w	#$10,d1
.advance:
		move.w	d1,swing_ang_vel(a0)
		add.w	d1,d2
		eor.w	d2,d3			; opposite signs mean the swing crossed its rest angle
		bpl.s	.store
.rest:
		moveq	#0,d2
		clr.w	swing_ang_vel(a0)
		cmpi.b	#2,swing_mode_started(a0)
		bne.s	.idle
		cmpi.b	#swing_motion_momentum,swing_motion_type(a0)
		beq.s	.idle
		move.b	#3,swing_mode_started(a0)
		bra.s	.store
.idle:
		clr.b	swing_mode_started(a0)
.store:
		move.w	d2,obAngle(a0)
.pose:
		move.w	obAngle(a0),d0
		cmpi.w	#$6E00,d0
		ble.s	.negativeLimit
		move.w	#$6E00,d0
.negativeLimit:
		cmpi.w	#-$6E00,d0
		bge.s	.visibleAngle
		move.w	#-$6E00,d0
.visibleAngle:
		lsr.w	#8,d0
		neg.b	d0
		addi.b	#$40,d0
		bsr.w	SwingingPtfm_ApplyAngle
		move.w	(sp)+,d3
		tst.b	swing_mode_started(a0)
		beq.s	.return
		; A wall can hold the outward swing while its momentum dissipates.
		move.w	obX(a0),d0
		sub.w	swing_previous_x(a0),d0
		beq.s	.return
		move.w	d3,-(sp)
		jsr	(Platform_BodyWall).l
		move.w	(sp)+,d3
		tst.w	d1
		bpl.s	.return
		move.w	d3,obAngle(a0)
		moveq	#$40,d0
		sub.b	obAngle(a0),d0
		bra.w	SwingingPtfm_ApplyAngle_Force
.return:
		rts

; Original SOZ/DEZ integrator: +/-8 torque, midpoint direction changes,
; 30-update endpoint pause held while either rider remains on the platform.
SwingingPtfm_Motion_SOZ:
		move.w	#$8000,d5
		moveq	#0,d6			; pose phase, added after converting the angle to a byte
		bra.s	SwingingPtfm_Lift
SwingingPtfm_Motion_DEZ:
		move.w	#$2000,d5
		move.w	#$80,d6
SwingingPtfm_Lift:
		tst.w	swing_mode_timer(a0)
		beq.s	.trigger
		move.b	obStatus(a0),d0
		andi.b	#status_standing_mask,d0
		bne.w	.pose
		subq.w	#1,swing_mode_timer(a0)
		bra.w	.pose
.trigger:
		tst.b	swing_mode_started(a0)
		bne.s	.integrate
		move.b	obStatus(a0),d0
		andi.b	#status_standing_mask,d0
		beq.s	.pose
		tst.w	(Debug_placement_mode).w
		bne.s	.pose
		move.b	#1,swing_mode_started(a0)
		bsr.w	SwingingPtfm_Sound
.integrate:
		tst.b	swing_dir_flag(a0)
		bne.s	.negative
		move.w	swing_ang_vel(a0),d0
		addq.w	#8,d0
		move.w	d0,swing_ang_vel(a0)
		add.w	d0,obAngle(a0)
		tst.w	d0
		bne.s	.positiveMoving
		clr.b	swing_mode_started(a0)
.positiveMoving:
		cmp.w	obAngle(a0),d5
		bhi.s	.pose
		move.b	#1,swing_dir_flag(a0)
		bra.s	.pose
.negative:
		move.w	swing_ang_vel(a0),d0
		subq.w	#8,d0
		move.w	d0,swing_ang_vel(a0)
		add.w	d0,obAngle(a0)
		tst.w	d0
		bne.s	.negativeMoving
		move.w	#30,swing_mode_timer(a0)
.negativeMoving:
		cmp.w	obAngle(a0),d5
		bls.s	.pose
		clr.b	swing_dir_flag(a0)
.pose:
		move.w	obAngle(a0),d0
		lsr.w	#8,d0
		add.b	d6,d0			; wrap the raw angle before testing the pose cache
		bra.w	SwingingPtfm_ApplyAngle

SwingingPtfm_Motion_Trap:
		tst.w	swing_mode_timer(a0)
		beq.s	.trigger
		subq.w	#1,swing_mode_timer(a0)
		bra.w	.pose
.trigger:
		tst.b	swing_mode_started(a0)
		bne.s	.run
		tst.w	(Debug_placement_mode).w
		bne.s	.pose
		lea	(v_player).w,a1
		bsr.s	.near
		bne.s	.activate
		lea	(v_player2).w,a1
		bsr.s	.near
		beq.s	.pose
.activate:
		move.b	#1,swing_mode_started(a0)
.run:
		move.w	swing_ang_vel(a0),d0
		move.w	#8,d1
		tst.b	swing_dir_flag(a0)
		bne.s	.accelerate
		neg.w	d1
.accelerate:
		add.w	d1,d0
		move.w	d0,swing_ang_vel(a0)
		add.w	d0,obAngle(a0)
		cmpi.w	#$200,d0
		beq.s	.right
		cmpi.w	#-$200,d0
		bne.s	.pose
		move.w	#$4000,obAngle(a0)
		move.b	#1,swing_dir_flag(a0)
		bra.s	.pause
.right:
		move.w	#$8000,obAngle(a0)
		clr.b	swing_dir_flag(a0)
.pause:
		clr.w	swing_ang_vel(a0)
		move.w	#60,swing_mode_timer(a0)
		bsr.w	SwingingPtfm_Sound
.pose:
		moveq	#0,d0
		move.b	obAngle(a0),d0
		bra.s	SwingingPtfm_ApplyAngle
.near:
		tst.l	code(a1)
		beq.s	.return
		cmpi.b	#4,obRoutine(a1)
		bhs.s	.notNear
		move.w	obX(a1),d0
		sub.w	swing_orig_x(a0),d0
		addi.w	#$20,d0
		cmpi.w	#$40,d0
		scs	d0
		tst.b	d0
.return:
		rts
.notNear:
		moveq	#0,d0
		rts

; ---------------------------------------------------------------------------
; d0.w = raw angle, 0-$FF. The helper is either owned or absent. A new
; helper and a wall rollback refresh the whole pose at the supplied angle.
; ---------------------------------------------------------------------------
SwingingPtfm_ApplyAngle:
		cmp.w	swing_last_angle(a0),d0
		bne.s	SwingingPtfm_ApplyAngle_Force
		rts
SwingingPtfm_ApplyAngle_Force:
		move.w	d0,swing_last_angle(a0)
		btst	#0,obStatus(a0)
		beq.s	.yFlip
		neg.w	d0
		addi.w	#$80,d0
.yFlip:
		btst	#1,obStatus(a0)
		beq.s	.orientation
		neg.w	d0
.orientation:
		add.b	swing_orientation(a0),d0
		jsr	(CalcSine).l
		move.l	swing_helper_ptr(a0),d6
		beq.s	.single
		movea.l	d6,a1
		moveq	#0,d6
		move.b	mainspr_childsprites(a1),d6
		subq.w	#1,d6
		bmi.s	.halfLink
		; One link is 16 pixels. Convert signed sine/cosine to 16.16 steps.
		swap	d0
		clr.w	d0
		asr.l	#4,d0
		swap	d1
		clr.w	d1
		asr.l	#4,d1
		; Seed absolute coordinates once so each link only needs a SWAP.
		move.l	swing_orig_y(a0),d4	; pivot Y in the high word, X in the low word
		moveq	#0,d5
		move.w	d4,d5
		swap	d5
		clr.w	d4
		lea	subspr_data(a1),a2
.links:
		add.l	d0,d4
		add.l	d1,d5
		move.l	d4,d2
		move.l	d5,d3
		swap	d2
		swap	d3
		move.w	d3,(a2)+
		move.w	d2,(a2)+
		addq.w	#2,a2
		dbf	d6,.links
		; Reuse the final chain position plus half a link. No per-frame
		; radius multiplications when the packed helper exists.
		asr.l	#1,d0
		asr.l	#1,d1
		add.l	d0,d4
		add.l	d1,d5
		swap	d4
		swap	d5
		move.w	d4,obY(a0)
		move.w	d5,obX(a0)
		rts
.halfLink:
		asr.w	#5,d0			; zero links puts the body eight pixels from the pivot
		asr.w	#5,d1
		bra.s	.setPosition
.single:
		move.w	swing_radius(a0),d6
		muls.w	d6,d0
		muls.w	d6,d1
		asr.l	#8,d0
		asr.l	#8,d1
.setPosition:
		add.w	swing_orig_y(a0),d0
		add.w	swing_orig_x(a0),d1
		move.w	d0,obY(a0)
		move.w	d1,obX(a0)
		rts

; Optional sound bit, with an editable zone/material table. Zero is silent.
SwingingPtfm_Sound:
		btst	#7,obSubtype+1(a0)
		beq.s	.return
		moveq	#0,d0
		move.b	(Current_Zone).w,d0
		cmpi.w	#16,d0
		bhs.s	.return
		add.w	d0,d0
		move.w	SwingingPtfm_Sounds(pc,d0.w),d0
		beq.s	.return
		jmp	PlaySound_Special
.return:
		rts
SwingingPtfm_Sounds:
		dc.w	SndID_BlockPush,0,0,0,0,0,0,0,SndID_ChainRise,0,0,0,0,0,0,0

; Release the existing Obj18 body. No allocation, copy, standing-index transfer
; or grip reparenting is needed; only this suspension owns placement state.
SwingingPtfm_DetachCheck:
		btst	#swing_detach_bit,obSubtype(a0)
		beq.w	.return
		move.b	swing_motion_type(a0),d2
		cmpi.b	#swing_motion_momentum,d2
		beq.s	.momentum
		move.b	obStatus(a0),d0
		andi.b	#status_standing_mask,d0
		bne.s	.endpoint
		tst.b	swing_mode_started(a0)
		beq.w	.return
.endpoint:
		cmpi.b	#swing_motion_static,d2
		bne.s	.moving
		addq.w	#1,swing_mode_timer(a0)
		cmpi.w	#30,swing_mode_timer(a0)
		blo.w	.return
		bra.s	.release
.moving:
		cmpi.b	#swing_motion_half,d2
		bne.s	.otherEndpoint
		tst.b	(v_oscillate+$1A).w
		beq.w	.release
.otherEndpoint:
		tst.w	swing_last_angle(a0)
		beq.s	.release
		cmpi.w	#30,swing_mode_timer(a0)
		beq.s	.release
		cmpi.w	#60,swing_mode_timer(a0)
		bne.w	.return
		bra.s	.release
.momentum:
		move.w	obAngle(a0),d0
		bpl.s	.angleAbs
		neg.w	d0
.angleAbs:
		cmpi.w	#$4800,d0
		blo.w	.return
		move.w	swing_ang_vel(a0),d0
		bpl.s	.speedAbs
		neg.w	d0
.speedAbs:
		cmpi.w	#$200,d0
		blo.w	.return
.release:
		move.w	swing_body(a0),d0
		beq.w	.return
		movea.w	d0,a1
		cmpi.l	#Platform_SuspendedBody,code(a1)
		bne.w	.return
		move.w	a0,d0
		cmp.w	Plat_parent(a1),d0
		bne.w	.return
		move.w	#$200,d0
		moveq	#0,d1
		cmpi.b	#swing_motion_momentum,d2
		bne.s	.facing
		move.w	#$400,d0
		move.w	#-$600,d1
.facing:
		btst	#0,obStatus(a0)
		beq.s	.release_body
		neg.w	d0
.release_body:
		move.l	a0,-(sp)
		movea.l	a1,a0
		jsr	(Platform_ReleaseSuspended).l
		movea.l	(sp)+,a0
		move.b	#4,obRoutine(a0)
		andi.b	#$E7,obStatus(a0)
		cmpi.b	#swing_motion_momentum,swing_motion_type(a0)
		bne.s	.return
		; ICZ releases the existing packed links as debris, not individual SSTs.
		move.b	#1,ob2ndRout(a0)
		move.l	swing_helper_ptr(a0),d0
		beq.s	.hide_chain
		movea.l	d0,a2
		move.l	#SwingingPtfm_ChainDebris,code(a2)
		clr.w	swing_debris_speed(a2)
		move.w	#60,swing_debris_life(a2)
		clr.l	swing_helper_ptr(a0)
.hide_chain:
		move.w	swing_orig_x(a0),obX(a0)
		move.w	swing_orig_y(a0),obY(a0)
.return:
		rts

SwingingPtfm_PostDetach:
		tst.b	ob2ndRout(a0)
		bne.s	SwingingPtfm_ChkDel
		bsr.w	SwingingPtfm_UpdateMotion

SwingingPtfm_ChkDel:
		move.w	swing_orig_x(a0),d0
		add.w	swing_radius(a0),d0
		addi.w	#$80,d0
		sub.w	(Camera_X_pos_coarse_back).w,d0
		move.w	swing_radius(a0),d1
		add.w	d1,d1
		addi.w	#$300,d1
		cmp.w	d1,d0
		bhi.s	.body
.return:
		rts
.body:
		tst.w	swing_body(a0)
		beq.s	SwingingPtfm_DelAll
		movea.w	swing_body(a0),a1
		cmpi.l	#Platform_SuspendedBody,code(a1)
		bne.s	SwingingPtfm_DelAll
		move.w	a0,d0
		cmp.w	Plat_parent(a1),d0
		bne.s	SwingingPtfm_DelAll
		move.w	obX(a1),d0
		sub.w	(Camera_X_pos_coarse_back).w,d0
		addi.w	#$80,d0
		cmpi.w	#$300,d0
		bls.s	.return

SwingingPtfm_DelAll:
		move.l	swing_helper_ptr(a0),d0
		beq.s	.body
		movea.l	d0,a1
		cmpi.l	#SwingingPtfm_HelperDisplay,code(a1)
		bne.s	.body
		move.w	a0,d0
		cmp.w	swing_helper_owner(a1),d0
		bne.s	.body
		jsr	(DeleteQueuedObject2).l
.body:
		tst.w	swing_body(a0)
		beq.s	.unload
		movea.w	swing_body(a0),a1
		cmpi.l	#Platform_SuspendedBody,code(a1)
		bne.s	.unload
		move.w	a0,d0
		cmp.w	Plat_parent(a1),d0
		bne.s	.unload
		move.l	a0,-(sp)
		movea.l	a1,a0
		jsr	(Platform_DeleteBody).l
		movea.l	(sp)+,a0
.unload:
		jmp	(UnloadObject).l

; ---------------------------------------------------------------------------
; The detached helper keeps its packed records. Accumulate the scaled
; velocity directly, in the former suspension impulse/owner fields.
; ---------------------------------------------------------------------------
SwingingPtfm_ChainDebris:
		subq.w	#1,swing_debris_life(a0)
		bne.s	.fall
		jmp	(DeleteObject).l
.fall:
		move.w	swing_debris_speed(a0),d2
		addi.w	#swing_debris_gravity,d2
		move.w	d2,swing_debris_speed(a0)
		moveq	#0,d6
		move.b	mainspr_childsprites(a0),d6
		subq.w	#1,d6
		bmi.s	.display
		moveq	#1,d4
		lea	subspr_data(a0),a2
.links:
		move.w	d4,d0
		lsl.w	#7,d0
		move.w	d2,d1
		sub.w	d0,d1
		asr.w	#8,d1
		add.w	d1,2(a2)
		asr.w	#8,d0
		add.w	d0,(a2)
		addq.w	#6,a2
		addq.w	#1,d4
		dbf	d6,.links
.display:
		move.w	#$200,d0
		jmp	(DisplaySprite3).l

; Relay is opt-in on both bodies. Transfer only a new physical contact or one
; received impulse, never scan-order proximity. Static members forward without
; moving. A source pointer and eight-update cooldown stop feedback through them.
SwingingPtfm_Relay:
		btst	#swing_relay_bit,obSubtype(a0)
		beq.w	.inactive
		tst.w	swing_body(a0)
		beq.w	.inactive
		move.l	d7,-(sp)
		move.w	swing_impulse(a0),d7
		clr.w	swing_impulse(a0)
		tst.b	swing_cooldown(a0)
		beq.s	.input
		subq.b	#1,swing_cooldown(a0)
.input:
		tst.w	d7
		beq.s	.ownVelocity
		bsr.w	SwingingPtfm_ReceiveImpulse
		bra.s	.scan
.ownVelocity:
		tst.b	swing_cooldown(a0)
		bne.w	.return
		move.w	obX(a0),d7
		sub.w	swing_previous_x(a0),d7
		asl.w	#8,d7
		beq.w	.clearContact
.scan:
		lea	(v_lvlobjspace).w,a1
		moveq	#dynamic_object_slots-1,d6
		moveq	#0,d5
		move.l	#SwingingPtfm,d2		; fast rejection of unrelated slots
.loop:
		cmp.l	code(a1),d2
		bne.w	.next
		cmpa.l	a0,a1
		beq.w	.next
		btst	#swing_relay_bit,obSubtype(a1)
		beq.w	.next
		cmpi.b	#4,obRoutine(a1)
		bhs.s	.next
		moveq	#0,d1
		move.b	obActWid(a0),d1
		add.b	obActWid(a1),d1
		addq.w	#4,d1
		move.w	obX(a0),d0
		sub.w	obX(a1),d0
		bpl.s	.xAbs
		neg.w	d0
.xAbs:
		cmp.w	d1,d0
		bhi.s	.next
		moveq	#0,d1
		move.b	obHeight(a0),d1
		add.b	obHeight(a1),d1
		addq.w	#4,d1
		move.w	obY(a0),d0
		sub.w	obY(a1),d0
		bpl.s	.yAbs
		neg.w	d0
.yAbs:
		cmp.w	d1,d0
		bhi.s	.next
		; Only an overlapping suspension with a live, owned body can latch.
		move.w	swing_body(a1),d0
		beq.s	.next
		movea.w	d0,a2
		cmpi.l	#Platform_SuspendedBody,code(a2)
		bne.s	.next
		move.w	a1,d0
		cmp.w	Plat_parent(a2),d0
		bne.s	.next
		move.w	a1,d5
		cmp.w	swing_contact(a0),d5
		beq.s	.next
		tst.b	swing_cooldown(a1)
		bne.s	.next
		move.w	d7,swing_impulse(a1)
		move.w	a0,swing_contact(a1)
		move.b	#8,swing_cooldown(a1)
		move.b	#8,swing_cooldown(a0)
.next:
		lea	object_size(a1),a1
		dbf	d6,.loop
		tst.w	d5
		beq.s	.clearContact
		move.w	d5,swing_contact(a0)
		move.l	(sp)+,d7
		rts
.clearContact:
		clr.w	swing_contact(a0)
.return:
		move.l	(sp)+,d7
.inactive:
		rts

; Classification uses the authored mode, even during temporary relay motion.
SwingingPtfm_ReceiveImpulse:
		move.b	swing_motion_type(a0),d0
		cmpi.b	#swing_motion_static,d0
		blo.s	.impulse		; ordinary pendulum or half-swing
		cmpi.b	#swing_motion_momentum,d0
		blo.s	.return			; static/rotating members only forward
		bhi.s	.activate		; SOZ/DEZ lift or proximity trap
.impulse:
		move.w	d7,d0
		btst	#0,obStatus(a0)
		beq.s	.local
		neg.w	d0
.local:
		asr.w	#1,d0
		cmpi.w	#$400,d0
		ble.s	.negative
		move.w	#$400,d0
.negative:
		cmpi.w	#-$400,d0
		bge.s	.velocity
		move.w	#-$400,d0
.velocity:
		move.w	d0,swing_ang_vel(a0)
		cmpi.b	#2,swing_mode_started(a0)
		bhs.s	.activateRelay
		moveq	#$40,d0
		cmpi.b	#swing_motion_momentum,swing_motion_type(a0)
		beq.s	.activateRelay
		sub.b	swing_last_angle+1(a0),d0
		lsl.w	#8,d0
		move.w	d0,obAngle(a0)
.activateRelay:
		move.b	#2,swing_mode_started(a0)
		rts
.activate:
		move.b	#1,swing_mode_started(a0)
.return:
		rts
