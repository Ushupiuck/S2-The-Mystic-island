; ===========================================================================
; ---------------------------------------------------------------------------
; Object $C6 - Pressure spring (CPZ, ARZ, MCZ)
; ---------------------------------------------------------------------------

PressureSpring_Strength = objoff_30

CPZLever:
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	CPZLever_Index(pc,d0.w),d1
		jsr	CPZLever_Index(pc,d1.w)
		jmp	(MarkObjGone).l
; ===========================================================================
CPZLever_Index:	dc.w	CPZLever_Init-CPZLever_Index	; 0
		dc.w	CPZLever_Main-CPZLever_Index	; 2
; ---------------------------------------------------------------------------
CPZLever_Strengths:
		dc.w -$400	; Weak
		dc.w -$600	; Medium
		dc.w -$800	; Strong
		dc.w -$A00	; Very strong
; ---------------------------------------------------------------------------
; Animation scripts
; ---------------------------------------------------------------------------

Ani_CPZLever:	dc.w	.idle-Ani_CPZLever
		dc.w	.compress-Ani_CPZLever
.idle:		dc.b	$F,0,afEnd
.compress:	dc.b	3,1,0,afChange,0
		even
; ===========================================================================
CPZLever_Init:
		addq.b	#2,obRoutine(a0)
		move.l	#Map_CPZLever,obMap(a0)
		ori.b	#4,obRender(a0)
		move.w	#(Map_CPZLever_height<<8)|Map_CPZLever_width,height_pixels(a0)
		move.l	#($200<<16)|make_art_tile(ArtTile_CPZ_Lever,0,0),obPriority(a0)
		bset	#status.npc.no_balancing,obStatus(a0)
		moveq	#3,d0
		and.b	obSubtype+1(a0),d0	; settings are the low byte of the subtype word
		add.w	d0,d0
		move.w	CPZLever_Strengths(pc,d0.w),PressureSpring_Strength(a0)
; ===========================================================================
CPZLever_Main:
		lea	Ani_CPZLever(pc),a1
		jsr	(AnimateSprite).l
		moveq	#$27,d1
		move.w	obX(a0),d4
		lea	.actor(pc),a5
		jmp	(Springs_TestBothGuarded).l	; keep CPZLever's own animation and culling
; ---------------------------------------------------------------------------
; Process contact with an individual player.
; ---------------------------------------------------------------------------

.actor:
		lea	CPZLever_SlopeData_Extended(pc),a2
		tst.w	obFrame(a0)
		beq.s	.checkContact
		lea	CPZLever_SlopeData_Compressed(pc),a2
.checkContact:	jsr	(SlopedPlatform_SingleCharacter).l
		btst	d6,obStatus(a0)
		beq.s	.return
		; Check whether the player is far enough along the springboard.
		move.w	obX(a0),d0
		sub.w	obX(a1),d0
		btst	#status.npc.x_flip,obStatus(a0)
		beq.s	.checkDistance
		not.w	d0
.checkDistance:	cmpi.w	#$10,d0
		bge.s	.return
		; Begin compression if the springboard is idle.
		cmpi.b	#1,obAnim(a0)
		beq.s	.checkRelease
		move.w	#$100,obAnim(a0)
.return:	rts
; ---------------------------------------------------------------------------
; Launch only once the springboard has returned to its extended frame.
; ---------------------------------------------------------------------------

.checkRelease:
		tst.w	obFrame(a0)
		bne.s	.return
		; Calculate the position-dependent launch bonus.
		moveq	#$1C,d1
		sub.w	d0,d1
		btst	#status.npc.x_flip,obStatus(a0)
		beq.s	.releaseRider
		subq.w	#1,d1
.releaseRider:	jsr	(ReleaseObjectRider).l
		bne.s	.return
		; Apply the launch velocity.
		lea	CPZLever_LaunchBonus(pc),a3
		move.b	(a3,d1.w),d0
		move.w	PressureSpring_Strength(a0),obVelY(a1)
		sub.b	d0,obVelY(a1)
		bset	#status.player.x_flip,obStatus(a1)
		btst	#status.npc.x_flip,obStatus(a0)
		bne.s	.applyHorizontalVelocity
		bclr	#status.player.x_flip,obStatus(a1)
		neg.b	d0

.applyHorizontalVelocity:
		mvabs.w	obVelX(a1),d1
		cmpi.w	#$400,d1
		blo.s	.setPlayerState
		sub.b	d0,obVelX(a1)
		; Initialize the player's airborne state.
.setPlayerState:
		clr.b	jumping(a1)
		clr.b	spindash_flag(a1)
		clr.b	tails_flight_flag(a1)
		bclr	#status.player.rolljumping,obStatus(a1)
		bset	#status.player.in_air,obStatus(a1)
		bclr	#status.player.on_object,obStatus(a1)
		move.b	#AniIDSonAni_Spring,obAnim(a1)
		move.b	#2,obRoutine(a1)
		; Optional somersault.
		move.w	obSubtype(a0),d0
		btst	#0,d0
		beq.s	.switchCollisionPlane
		move.w	#1,obInertia(a1)
		move.b	#1,flip_angle(a1)
		move.b	#AniIDSonAni_Walk,obAnim(a1)
		move.b	#1,flips_remaining(a1)
		move.b	#8,flip_speed(a1)
		btst	#1,d0
		bne.s	.orientSomersault
		move.b	#3,flips_remaining(a1)

.orientSomersault:
		btst	#status.player.x_flip,obStatus(a1)
		beq.s	.switchCollisionPlane
		neg.b	flip_angle(a1)
		neg.w	obInertia(a1)
		; Optional collision-plane switching.
.switchCollisionPlane:
		andi.b	#$C,d0
		cmpi.b	#4,d0
		bne.s	.checkPlane2
		move.w	#$0C0D,obTopSolidBit(a1)
.checkPlane2:	cmpi.b	#8,d0
		bne.s	.playSound
		move.w	#$0E0F,obTopSolidBit(a1)
.playSound:	move.w	#SndID_Spring,d0
		jmp	(PlaySound_Special).l
; ===========================================================================
; Additional launch velocity according to the player's horizontal position.
; ---------------------------------------------------------------------------
CPZLever_LaunchBonus:
		dc.b   0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0
		dc.b   0,  0,  0,  0,  0,  0,  0,  0,  1,  1,  1,  1,  1,  1,  1,  1
		dc.b   1,  1,  1,  1,  1,  1,  1,  1,  2,  2,  2,  2,  2,  2,  2,  2
		dc.b   3,  3,  3,  3,  3,  3,  4,  4,  0,  0,  0,  0,  0,  0,  0,  0
		dc.b   0,  0,  0,  0,  0,  0,  0,  0
; ---------------------------------------------------------------------------
; Collision profile - extended springboard.
; ---------------------------------------------------------------------------

CPZLever_SlopeData_Extended:
		dc.b   8,  8,  8,  8,  8,  8,  8,  9, $A, $B, $C, $D, $E, $F,$10,$10
		dc.b $11,$12,$13,$14,$14,$15,$15,$16,$17,$18,$18,$18,$18,$18,$18,$18
		dc.b $18,$18,$18,$18,$18,$18,$18,$18

; ---------------------------------------------------------------------------
; Collision profile - compressed springboard.
; ---------------------------------------------------------------------------

CPZLever_SlopeData_Compressed:
		dc.b   8,  8,  8,  8,  8,  8,  8,  9, $A, $B, $C, $C, $C, $C, $D, $D
		dc.b  $D, $D, $D, $D, $E, $E, $F, $F,$10,$10,$10,$10, $F, $F, $E, $E
		dc.b  $D, $D, $D, $D, $D, $D, $D, $D
		even
