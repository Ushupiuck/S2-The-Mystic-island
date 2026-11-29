; ---------------------------------------------------------------------------
; Running disc ($A1), shared by Scrap Madness and Metallic Madness.
; Based on sonicretro/s1disasm 2c51d46; the gear itself is level terrain.
;
; Subtype: SSSS ---H XXXX YYYY
; X/Y: full capture width/height in 16px units, minus one (16..256px).
; S: signed spot speed in $80 angular units; its sign selects ride direction.
; H: hide the spot when the terrain supplies all of the art.
; ---------------------------------------------------------------------------

SMZ_disc_owner:			equ objoff_2E	; byte: slot + 1, shared with the actor's convex flag
SMZ_disc_origY:			equ objoff_30	; words: fixed gear center, independent of moving spot
SMZ_disc_origX:			equ objoff_32
SMZ_disc_spot_radius_x:	equ objoff_34	; bytes: independent spot orbit radii, 0..52px
SMZ_disc_spot_radius_y:	equ objoff_35
SMZ_disc_spot_speed:		equ objoff_36	; signed word: 8.8 angular step
SMZ_disc_radius_x:		equ objoff_38	; bytes: capture ellipse radii, 8..128px
SMZ_disc_radius_y:		equ objoff_39
SMZ_disc_sonic_attached:	equ objoff_3A	; two bytes: independent primary/secondary attachment
SMZ_disc_capture_limit:	equ objoff_3C	; long: rX^2 for circles, (rX*rY)^2 for ellipses

; Constructor runs once. The object manager calls the selected live pointer
; directly thereafter; hidden controllers need no sprite or orbit work.
SMZ_RunningDisc:
SMZ_Disc_Main:
		move.l	#SMZ_Disc_Action,code(a0)
		btst	#0,obSubtype(a0)
		beq.s	.visible
		move.l	#SMZ_Disc_Hidden,code(a0)
		bra.s	.center
.visible:
		move.l	#Map_SMZ_Disc,obMap(a0)
		move.b	#Map_SMZ_Disc_height,height_pixels(a0)
		move.w	#ArtTile_SMZ_Atlas,obGfx(a0)
		move.w	#$200,obPriority(a0)
		move.b	#16/2,obActWid(a0)
.center:
		move.b	#4,obRender(a0)		; hidden controllers still occupy level coordinates
		move.w	obX(a0),SMZ_disc_origX(a0)
		move.w	obY(a0),SMZ_disc_origY(a0)
		moveq	#0,d0
		move.w	a0,d0
		subi.w	#v_objspace,d0
		divu.w	#object_size,d0
		addq.b	#1,d0
		move.b	d0,SMZ_disc_owner(a0)

		; Decode X/Y exactly like the invisible solid. Circles avoid the two
		; extra per-actor multiplies needed to scale an unequal-axis ellipse.
		move.w	obSubtype(a0),d0
		move.w	d0,d1
		andi.w	#$F0,d1
		addi.w	#$10,d1
		lsr.w	#1,d1
		move.b	d1,SMZ_disc_radius_x(a0)
		andi.w	#$F,d0
		addq.w	#1,d0
		lsl.w	#3,d0
		move.b	d0,SMZ_disc_radius_y(a0)
		move.w	d1,d2
		cmp.w	d0,d1
		beq.s	.limit
		mulu.w	d0,d2
.limit:
		muls.w	d2,d2			; maximum (128*128)^2 fits a signed long
		move.l	d2,SMZ_disc_capture_limit(a0)

		; Each marker orbit follows its axis. The original 144/112px gears
		; retain their 24/16px orbits; very small controllers keep it centered.
		lsr.w	#1,d1
		subi.w	#12,d1
		bpl.s	.spot_x
		moveq	#0,d1
.spot_x:
		move.b	d1,SMZ_disc_spot_radius_x(a0)
		lsr.w	#1,d0
		subi.w	#12,d0
		bpl.s	.spot_y
		moveq	#0,d0
.spot_y:
		move.b	d0,SMZ_disc_spot_radius_y(a0)
		move.w	obSubtype(a0),d1
		andi.w	#$F000,d1
		asr.w	#5,d1
		move.w	d1,SMZ_disc_spot_speed(a0)
		move.b	obStatus(a0),d0
		ror.b	#2,d0
		andi.b	#$C0,d0
		move.b	d0,obAngle(a0)	; placement flips select the initial marker phase
		movea.l	code(a0),a1
		jmp	(a1)			; run the first update with the chosen visibility

; Two small rider passes keep the hot paths direct. This deliberate 24-byte
; duplication avoids a shared-helper call and all per-update visibility tests.
SMZ_Disc_Action:
		lea	(v_player).w,a1
		lea	SMZ_disc_sonic_attached(a0),a3
		bsr.w	SMZ_Disc_MoveSonic
		lea	(v_player2).w,a1
		lea	SMZ_disc_sonic_attached+1(a0),a3
		bsr.w	SMZ_Disc_MoveSonic
SMZ_Disc_Display:
		out_of_range2	SMZ_Disc_Delete,SMZ_disc_origX(a0)
		bsr.w	SMZ_Disc_MoveSpot
		jmp	(DisplaySprite).l

SMZ_Disc_Hidden:
		lea	(v_player).w,a1
		lea	SMZ_disc_sonic_attached(a0),a3
		bsr.w	SMZ_Disc_MoveSonic
		lea	(v_player2).w,a1
		lea	SMZ_disc_sonic_attached+1(a0),a3
		bsr.w	SMZ_Disc_MoveSonic
		out_of_range2	SMZ_Disc_Delete,SMZ_disc_origX(a0)
		rts

; Shared unload keeps either actor's newer owner intact if controllers overlap.
SMZ_Disc_Delete:
		lea	(v_player).w,a1
		lea	SMZ_disc_sonic_attached(a0),a3
		bsr.w	SMZ_Disc_DetachSonic
		lea	(v_player2).w,a1
		lea	SMZ_disc_sonic_attached+1(a0),a3
		bsr.w	SMZ_Disc_DetachSonic
		jmp	(UnloadObject).l

; A1 is the actor; A3 is that actor's attachment byte. Reject missing/hurt
; actors and another controller's ownership before doing any shape arithmetic.
SMZ_Disc_MoveSonic:
		tst.l	code(a1)
		beq.w	SMZ_Disc_DetachSonic
		cmpi.b	#4,obRoutine(a1)
		bhs.w	SMZ_Disc_DetachSonic
		move.b	stick_to_convex(a1),d0
		beq.s	.range
		cmp.b	SMZ_disc_owner(a0),d0
		bne.w	SMZ_Disc_DetachSonic
.range:
		moveq	#0,d2
		move.b	SMZ_disc_radius_x(a0),d2
		move.w	d2,d3
		add.w	d3,d3
		move.w	obX(a1),d0
		sub.w	SMZ_disc_origX(a0),d0
		add.w	d2,d0
		cmp.w	d3,d0
		bhs.s	SMZ_Disc_DetachSonic
		sub.w	d2,d0

		moveq	#0,d3
		move.b	SMZ_disc_radius_y(a0),d3
		move.w	obY(a1),d1
		sub.w	SMZ_disc_origY(a0),d1
		add.w	d3,d1
		move.w	d3,d4
		add.w	d4,d4
		cmp.w	d4,d1
		bhs.s	SMZ_Disc_DetachSonic
		sub.w	d3,d1

		; The rectangle bounds all products. Only the ellipse's interior may
		; acquire the minimum ride speed; its square corners remain ordinary terrain.
		cmp.w	d2,d3
		beq.s	.circle
		muls.w	d3,d0
		muls.w	d2,d1
.circle:
		muls.w	d0,d0
		muls.w	d1,d1
		add.l	d1,d0
		cmp.l	SMZ_disc_capture_limit(a0),d0
		bhs.s	SMZ_Disc_DetachSonic
		btst	#status.player.in_air,obStatus(a1)
		beq.s	SMZ_Disc_AttachSonic

SMZ_Disc_DetachSonic:
		tst.b	(a3)
		beq.s	.return
		move.b	SMZ_disc_owner(a0),d0
		cmp.b	stick_to_convex(a1),d0
		bne.s	.forget
		clr.b	stick_to_convex(a1)
.forget:
		clr.b	(a3)
.return:
		rts

SMZ_Disc_AttachSonic:
		tst.b	(a3)
		bne.s	.speed
		move.b	#1,(a3)
		btst	#status.player.rolling,obStatus(a1)
		bne.s	.stick
		clr.b	obAnim(a1)		; a walking landing restarts its walk animation
.stick:
		bclr	#status.player.pushing,obStatus(a1)
		move.b	#1,obPrevAni(a1)
		move.b	SMZ_disc_owner(a0),stick_to_convex(a1)

		; Clamp surface speed to 4..15px/update in the selected direction.
		; Keep explicit clockwise and counterclockwise paths for both actors.
.speed:
		move.w	obInertia(a1),d0
		tst.w	SMZ_disc_spot_speed(a0)
		bpl.s	.clockwiseMinSpeed
.counterclockwiseMinSpeed:
		cmpi.w	#-$400,d0
		ble.s	.counterclockwiseMaxSpeed
		move.w	#-$400,obInertia(a1)
		rts
.counterclockwiseMaxSpeed:
		cmpi.w	#-$F00,d0
		bge.s	.return
		move.w	#-$F00,obInertia(a1)
.return:
		rts
.clockwiseMinSpeed:
		cmpi.w	#$400,d0
		bge.s	.clockwiseMaxSpeed
		move.w	#$400,obInertia(a1)
		rts
.clockwiseMaxSpeed:
		cmpi.w	#$F00,d0
		ble.s	.return2
		move.w	#$F00,obInertia(a1)
.return2:
		rts

; The 0..52px radii keep sine products within a signed word. ASR.W gives
; exactly the old shifted-radius/SWAP result, including negative rounding.
SMZ_Disc_MoveSpot:
		move.w	SMZ_disc_spot_speed(a0),d0
		add.w	d0,obAngle(a0)
		move.b	obAngle(a0),d0
		jsr	(CalcSine).l
		moveq	#0,d4
		move.b	SMZ_disc_spot_radius_y(a0),d4
		moveq	#0,d5
		move.b	SMZ_disc_spot_radius_x(a0),d5
		muls.w	d0,d4
		asr.w	#8,d4
		muls.w	d1,d5
		asr.w	#8,d5
		add.w	SMZ_disc_origY(a0),d4
		add.w	SMZ_disc_origX(a0),d5
		move.w	d4,obY(a0)
		move.w	d5,obX(a0)
		rts

Map_SMZ_Disc: binclude "mappings/sprite/SMZ Disc.bin"
