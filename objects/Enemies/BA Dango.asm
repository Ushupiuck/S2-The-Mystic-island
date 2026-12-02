; ===========================================================================
; Object BA - Dango (Metallic Madness).
; The two shells share one state machine and use the existing Act 2
; atlas. Physics, animation and combat stay in the same SST.
; ===========================================================================

MMZ_dango_anim = objoff_30
MMZ_dango_roll_delay = objoff_34 ; byte; cooldown after uncurling
MMZ_dango_air_return = objoff_34+1 ; byte; rolling/rebound state to resume
MMZ_Dango_Rebounding = $16
MMZ_Dango_FallingWalk = $18
MMZ_Dango_FallingRoll = $1A

; ---------------------------------------------------------------------------
; Initialize fast/slow variants from subtype bit 0; suppress in Good Future.
; ---------------------------------------------------------------------------
MMZ_Dango:
		cmpi.b	#2,(Current_Timezone).w
		bne.s	.setup
		jmp	(DeleteObject).l
.setup:
		move.l	#MMZ_Dango_Run,code(a0)
		move.b	#2,obRoutine(a0)
		clr.b	MMZ_dango_roll_delay(a0)
		move.l	#Map_MMZ_Dango,obMap(a0)
		lea	Ani_MMZ_Dango(pc),a1
		btst	#0,obSubtype+1(a0)
		beq.s	.art
		move.l	#Map_MMZ_DangoSlow,obMap(a0)
		lea	Ani_MMZ_DangoSlow(pc),a1
.art:
		move.l	a1,MMZ_dango_anim(a0)
		move.w	#ArtTile_MMZ_Atlas,obGfx(a0)
		move.w	#$200,obPriority(a0)
		move.b	#sprite_bound(Map_MMZ_Dango_width,Map_MMZ_DangoSlow_width),width_pixels(a0)
		move.b	#sprite_bound(Map_MMZ_Dango_height,Map_MMZ_DangoSlow_height),height_pixels(a0)
		move.b	#14,obWidth(a0)
		move.b	#9,obHeight(a0)
		move.b	#Touch_Size_DangoBody_ID,obColType(a0)
		ori.b	#4,obRender(a0)
		st	obPrevAni(a0)

; ---------------------------------------------------------------------------
; Dispatch the even routine values; then perform normal placement culling.
; ---------------------------------------------------------------------------
MMZ_Dango_Run:
		tst.b	MMZ_dango_roll_delay(a0)
		beq.s	.dispatch
		subq.b	#1,MMZ_dango_roll_delay(a0)
.dispatch:
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	.states-2(pc,d0.w),d0
		jsr	.states(pc,d0.w)
		jmp	(MarkObjGone).l

.states:	dc.w MMZ_Dango_Fall-.states,MMZ_Dango_Patrol-.states
		dc.w MMZ_Dango_Animate-.states,MMZ_Dango_Curl-.states
		dc.w MMZ_Dango_Animate-.states,MMZ_Dango_BeginRoll-.states
		dc.w MMZ_Dango_Roll-.states,MMZ_Dango_Uncurl-.states
		dc.w MMZ_Dango_Animate-.states,MMZ_Dango_ResumeWalk-.states
		dc.w MMZ_Dango_Rebound-.states
		dc.w MMZ_Dango_FallWalk-.states,MMZ_Dango_FallRoll-.states

; ---------------------------------------------------------------------------
; Settle onto the floor, then enter walking state.
; ---------------------------------------------------------------------------
MMZ_Dango_Fall:
		bsr.w	MMZ_Dango_AirStep
		bpl.s	.return
		move.b	#4,obRoutine(a0)
		bra.w	MMZ_Dango_WalkSpeed
.return:	rts

; Lost current support (not merely a rejected forward step): retain horizontal
; momentum, use the engine gravity, and resume the appropriate body state.
MMZ_Dango_FallWalk:
		bsr.s	MMZ_Dango_AirStep
		bpl.w	MMZ_Dango_Animate
		move.b	#4,obRoutine(a0)
		bra.w	MMZ_Dango_Animate

MMZ_Dango_FallRoll:
		bsr.s	MMZ_Dango_AirStep
		bpl.w	MMZ_Dango_Animate
		move.b	MMZ_dango_air_return(a0),obRoutine(a0)
		cmpi.b	#MMZ_Dango_Rebounding,obRoutine(a0)
		beq.w	MMZ_Dango_Animate
		move.b	#3,obAnim(a0)
		bra.w	MMZ_Dango_Animate

; Return N set on landing, clear while airborne. The floor probe uses the
; current SST height, including the different standing/curled geometries.
MMZ_Dango_AirStep:
		jsr	(ObjectMoveAndFall).l
		tst.w	obVelY(a0)
		bmi.s	.airborne
		jsr	(ObjHitFloor).l
		bgt.s	.airborne
		add.w	d1,obY(a0)
		clr.w	obVelY(a0)
		moveq	#-1,d1
		rts
.airborne:
		moveq	#0,d1
		rts

; ---------------------------------------------------------------------------
; Restore standing geometry and speed after the uncurl animation.
; ---------------------------------------------------------------------------
MMZ_Dango_ResumeWalk:
		move.b	#30,MMZ_dango_roll_delay(a0)
		addq.w	#7,obY(a0)
		move.b	#9,obHeight(a0)
		move.b	#4,obRoutine(a0)
		clr.b	obAnim(a0)
MMZ_Dango_WalkSpeed:
		moveq	#$60,d0
		btst	#0,obSubtype+1(a0)
		beq.s	MMZ_Dango_SetSpeed
		moveq	#$10,d0
MMZ_Dango_SetSpeed:
		btst	#0,obStatus(a0)
		bne.s	.right
		neg.w	d0
.right:
		move.w	d0,obVelX(a0)
		bra.w	MMZ_Dango_Animate

; ---------------------------------------------------------------------------
; Check both players ahead; wind up when either is in the detection envelope.
; ---------------------------------------------------------------------------
MMZ_Dango_Patrol:
		jsr	(ObjHitFloor).l
		cmpi.w	#2,d1
		bgt.s	.fall
		bsr.w	MMZ_Dango_Step
		bmi.s	.reverse
		tst.b	MMZ_dango_roll_delay(a0)
		bne.w	MMZ_Dango_Animate
		tst.w	(Debug_placement_mode).w
		bne.w	MMZ_Dango_Animate
		lea	(v_player).w,a1
		bsr.s	.target
		bcs.s	.windup
		lea	(v_player2).w,a1
		bsr.s	.target
		bcc.w	MMZ_Dango_Animate
.windup:
		move.b	#6,obRoutine(a0)
		move.b	#1,obAnim(a0)
		bra.w	MMZ_Dango_Animate
.fall:
		move.b	#MMZ_Dango_FallingWalk,obRoutine(a0)
		clr.w	obVelY(a0)
		bra.w	MMZ_Dango_FallWalk
.reverse:
		bchg	#0,obStatus(a0)
		neg.w	obVelX(a0)
		bra.w	MMZ_Dango_Animate
.target:
		tst.l	code(a1)
		beq.s	.miss
		cmpi.b	#6,obRoutine(a1)
		bhs.s	.miss
		tst.b	obControl(a1)
		bmi.s	.miss
		move.w	obX(a1),d0
		sub.w	obX(a0),d0
		btst	#0,obStatus(a0)
		bne.s	.x
		neg.w	d0
.x:
		cmpi.w	#128,d0
		bhs.s	.miss
		move.w	obY(a1),d0
		sub.w	obY(a0),d0
		addi.w	#128,d0
		tst.w	(Camera_Min_Y_pos).w
		bpl.s	.y
		andi.w	#Level_YWrapMask,d0
.y:
		cmpi.w	#256,d0
		rts
.miss:
		moveq	#0,d0			; clear carry; caller only tests C
		rts

; ---------------------------------------------------------------------------
; Animation-driven transition into the curled body geometry.
; ---------------------------------------------------------------------------
MMZ_Dango_Curl:
		subq.w	#7,obY(a0)
		move.b	#16,obHeight(a0)
		move.b	#10,obRoutine(a0)
		move.b	#2,obAnim(a0)
		bra.w	MMZ_Dango_Animate

; ---------------------------------------------------------------------------
; Enable shell collision and select rolling speed for the variant.
; ---------------------------------------------------------------------------
MMZ_Dango_BeginRoll:
		addq.w	#3,obY(a0)
		move.b	#13,obHeight(a0)
		move.b	#Touch_Size_DangoShell_ID|$C0,obColType(a0)
		move.b	#14,obRoutine(a0)
		move.b	#3,obAnim(a0)
		move.w	#$400,d0
		btst	#0,obSubtype+1(a0)
		beq.w	MMZ_Dango_SetSpeed
		move.w	#$100,d0
		bra.w	MMZ_Dango_SetSpeed

; ---------------------------------------------------------------------------
; A shell rebound shares rolling movement until blocked or stopped.
; ---------------------------------------------------------------------------
MMZ_Dango_Rebound:
		tst.w	obVelX(a0)
		beq.s	MMZ_Dango_Uncurl
MMZ_Dango_Roll:
		jsr	(ObjHitFloor).l
		cmpi.w	#2,d1
		bgt.s	.fall
		bsr.w	MMZ_Dango_Step
		bpl.s	MMZ_Dango_Animate
		bra.s	MMZ_Dango_Uncurl
.fall:
		move.b	obRoutine(a0),MMZ_dango_air_return(a0)
		move.b	#MMZ_Dango_FallingRoll,obRoutine(a0)
		move.b	#4,obAnim(a0)	; looping shell animation, no afRoutine
		clr.w	obVelY(a0)
		bra.w	MMZ_Dango_FallRoll
; ---------------------------------------------------------------------------
; Restore ordinary enemy contact and start the uncurl sequence.
; ---------------------------------------------------------------------------
MMZ_Dango_Uncurl:
		subq.w	#3,obY(a0)
		move.b	#16,obHeight(a0)
		move.b	#Touch_Size_DangoBody_ID,obColType(a0)
		move.b	#18,obRoutine(a0)
		move.b	#5,obAnim(a0)
MMZ_Dango_Animate:
		movea.l	MMZ_dango_anim(a0),a1
		jmp	(AnimateSprite).l

; ---------------------------------------------------------------------------
; Project nominal speed along the current support angle. Both callers have
; just probed that floor. Flat floors and odd markers use the full X step.
; Wall and floor probes preserve d4, so it holds the exact 16.16 X delta
; through the leading-radius and candidate-floor checks.
; Accept floor corrections from -7 through +6 and reject steep uphill steps.
; Returns d1 = 0 (clear) or -1 (blocked); callers test N.
; ---------------------------------------------------------------------------
MMZ_Dango_Step:
		moveq	#0,d4
		move.b	(Primary_Angle).w,d4
		beq.s	.flat
		btst	#0,d4
		bne.s	.flat
		add.w	d4,d4
		lea	(Sine_Data+$40*2).l,a1	; cosine is sine a quarter turn ahead
		move.w	(a1,d4.w),d4
		bpl.s	.project
		neg.w	d4			; keep the velocity's direction
.project:
		muls.w	obVelX(a0),d4		; 8.8 * 8.8 = 16.16
		bra.s	.move
.flat:
		move.w	obVelX(a0),d4
		ext.l	d4
		lsl.l	#8,d4
.move:
		add.l	d4,obX(a0)
		moveq	#0,d3
		move.b	obWidth(a0),d3
		tst.w	obVelX(a0)
		bmi.s	.left
		jsr	(ObjHitWallRight).l
		bra.s	.floor
.left:
		neg.w	d3
		jsr	(ObjHitWallLeft).l
.floor:
		bmi.s	.blocked
		jsr	(ObjHitFloor).l
		move.w	d1,d0
		addq.w	#7,d0
		cmpi.w	#14,d0
		bhs.s	.blocked
		move.b	(Primary_Angle).w,d0
		btst	#0,d0
		bne.s	.commit
		tst.w	obVelX(a0)
		bmi.s	.uphillLeft
		cmpi.b	#$81,d0
		blo.s	.commit
		cmpi.b	#$EF,d0
		bls.s	.blocked
		bra.s	.commit
.uphillLeft:
		cmpi.b	#$10,d0
		bls.s	.commit
		cmpi.b	#$80,d0
		blo.s	.blocked
.commit:
		add.w	d1,obY(a0)
		moveq	#0,d1
		rts
.blocked:
		sub.l	d4,obX(a0)
		moveq	#-1,d1
		rts

; ---------------------------------------------------------------------------
; Shell touch: retain the engine's rolling-status attack classification.
; Mania-style momentum exchange: faster incoming movement can accelerate
; the shell (minimum redirect speed 2 px/frame), then direct it away from
; the player. Player rebound is separation / 4, in standard 8.8 velocity.
; ---------------------------------------------------------------------------
MMZ_Dango_Touch:
		btst	#status.player.rolling,obStatus(a0)
		bne.s	.bounce
		cmpi.b	#AniIDSonAni_Spindash,obAnim(a0)
		beq.s	.bounce
		jmp	(Touch_Enemy).l
.bounce:
		move.w	obVelX(a1),d2
		move.w	obVelX(a0),d0
		ble.s	.incomingLeft
		cmp.w	d2,d0
		ble.s	.separate
		move.w	d0,d2
		cmpi.w	#$200,d2
		bge.s	.separate
		move.w	#$200,d2
		bra.s	.separate
.incomingLeft:
		cmp.w	d2,d0
		bge.s	.separate
		move.w	d0,d2
		cmpi.w	#-$200,d2
		ble.s	.separate
		move.w	#-$200,d2
.separate:
		move.w	obX(a0),d0
		sub.w	obX(a1),d0
		beq.s	.shellSpeed
		bmi.s	.playerLeft
		tst.w	d2
		bmi.s	.shellSpeed
		neg.w	d2
		bra.s	.shellSpeed
.playerLeft:
		tst.w	d2
		bpl.s	.shellSpeed
		neg.w	d2
.shellSpeed:
		move.w	d2,obVelX(a1)
		beq.s	.playerBounce
		bmi.s	.faceLeft		; MOVE already set N from shell velocity
		bset	#0,obStatus(a1)
		bra.s	.playerBounce
.faceLeft:
		bclr	#0,obStatus(a1)
.playerBounce:
		asl.w	#6,d0
		move.w	d0,obVelX(a0)
		move.w	d0,obInertia(a0)
		move.w	obY(a0),d0
		sub.w	obY(a1),d0
		asl.w	#6,d0
		move.w	d0,obVelY(a0)
		ori.b	#(1<<status.player.in_air)|(1<<status.player.rolling),obStatus(a0)
		andi.b	#($FF&~((1<<status.player.on_object)|(1<<status.player.pushing))),obStatus(a0)
		clr.b	jumping(a0)
		clr.b	spindash_flag(a0)
		clr.w	spindash_counter(a0)
		move.b	#AniIDSonAni_Roll,obAnim(a0)
		cmpi.b	#MMZ_Dango_FallingRoll,obRoutine(a1)
		bne.s	.groundedRebound
		move.b	#MMZ_Dango_Rebounding,MMZ_dango_air_return(a1)
		bra.s	.anim
.groundedRebound:
		move.b	#MMZ_Dango_Rebounding,obRoutine(a1)
.anim:
		move.b	#4,obAnim(a1)
		move.w	#SndID_SmallBumpers,d0
		jmp	(PlaySound).l

; ---------------------------------------------------------------------------
; Animation scripts for the normal and slow variants.
; ---------------------------------------------------------------------------
Ani_MMZ_Dango:
		dc.w .walk-*,.wait-Ani_MMZ_Dango,.curl-Ani_MMZ_Dango,.roll-Ani_MMZ_Dango
		dc.w .bounce-Ani_MMZ_Dango,.uncurl-Ani_MMZ_Dango
.walk:		dc.b 9,0,1,afEnd
.wait:		dc.b 0,0,afRoutine
.curl:		dc.b 3,4,4,5,afRoutine
.roll:		dc.b 4,2,3,2,3,2,3,afRoutine
.bounce:	dc.b 4,2,3,afEnd
.uncurl:	dc.b 4,5,4,4,afRoutine
		even

Ani_MMZ_DangoSlow:
		dc.w .walk-*,.wait-Ani_MMZ_DangoSlow,.curl-Ani_MMZ_DangoSlow,.roll-Ani_MMZ_DangoSlow
		dc.w .bounce-Ani_MMZ_DangoSlow,.uncurl-Ani_MMZ_DangoSlow
.walk:		dc.b 29,0,1,afEnd
.wait:		dc.b 59,0,afRoutine
.curl:		dc.b 9,4,4,5,afRoutine
.roll:		dc.b 9,2,3,2,3,2,3,2,3,2,3,2,3,afRoutine
.bounce:	dc.b 9,2,3,afEnd
.uncurl:	dc.b 9,5,4,4,afRoutine
		even

Map_MMZ_Dango:	binclude "mappings/sprite/MMZ Dango 1.bin"
		even
Map_MMZ_DangoSlow:	binclude "mappings/sprite/MMZ Dango 2.bin"
		even

