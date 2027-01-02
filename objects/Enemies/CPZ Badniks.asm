; Spiny and Grabber share the CPZ secondary palette, including underwater.
; Return the nearer active actor and signed distance from the badnik.
CPZBadnik_Target:
		lea	(v_player).w,a1
		tst.l	(v_player2+code).w
		beq.s	.target
		tst.b	(v_player2+obRender).w
		bpl.s	.target
		move.w	obX(a1),d0
		sub.w	obX(a0),d0
		bpl.s	.p2
		neg.w	d0
.p2:
		move.w	(v_player2+obX).w,d1
		sub.w	obX(a0),d1
		bpl.s	.compare
		neg.w	d1
.compare:
		cmp.w	d0,d1
		bhs.s	.target
		lea	(v_player2).w,a1
.target:
		move.w	obX(a1),d0
		sub.w	obX(a0),d0
		move.w	obY(a1),d1
		sub.w	obY(a0),d1
		rts

; $C9/$CA. Wall variants use the second walking cycle and fire horizontally.
SpinyWall:
		move.w	#-$40,obVelY(a0)
		move.b	#1,obAnim(a0)
		bra.s	Spiny_Init
Spiny:
		move.w	#-$40,obVelX(a0)
Spiny_Init:
		cpzSprite Map_Spiny,ArtTile_Spiny,1,0,$200
		move.w	#(Map_Spiny_height<<8)|Map_Spiny_width,height_pixels(a0)
		move.b	#$B,obColType(a0)
		; S2 starts with a 128-tick cooldown and a full byte of travel.
		move.b	#$80,objoff_32(a0)
		move.l	#Spiny_Move,code(a0)
Spiny_Move:
		tst.b	objoff_32(a0)
		beq.s	.target
		subq.b	#1,objoff_32(a0)
		bra.s	.patrol
.target:
		bsr.w	CPZBadnik_Target
		addi.w	#$60,d0
		cmpi.w	#$C0,d0
		bhs.s	.patrol
		move.w	a1,objoff_34(a0)
		move.b	#$28,objoff_32(a0)
		move.w	#2,obFrame(a0)
		tst.b	obAnim(a0)
		beq.s	.aim
		move.w	#5,obFrame(a0)
.aim:
		move.l	#Spiny_Aim,code(a0)
		jmp	(MarkObjGone).l
.patrol:
		subq.b	#1,objoff_30(a0)
		bne.s	.walk
		move.b	#$80,objoff_32(a0)
		neg.w	obVelX(a0)
		neg.w	obVelY(a0)
.walk:
		jsr	(ObjectMove).l
		lea	.anim(pc),a1
		jsr	(AnimateSprite).l
		jmp	(MarkObjGone).l
.anim:		dc.w .ground-.anim,.wall-.anim
.ground:	dc.b 9,0,1,afEnd
.wall:		dc.b 9,3,4,afEnd

Spiny_Aim:
		subq.b	#1,objoff_32(a0)
		bmi.s	.resume
		cmpi.b	#$14,objoff_32(a0)
		bne.w	MarkObjGone
		jsr	(FindNextFreeObj).l
		bne.w	MarkObjGone
		move.l	#Spiny_Shot,code(a1)
		move.l	obMap(a0),obMap(a1)
		move.l	obPriority(a0),obPriority(a1)
		move.b	#4,obRender(a1)
		move.w	#$0404,height_pixels(a1)
		move.b	#$87,obColType(a1)
		move.w	obX(a0),obX(a1)
		move.w	obY(a0),obY(a1)
		tst.b	obAnim(a0)
		bne.s	.wall
		move.w	#-$300,obVelY(a1)
		move.w	#$100,d1
		movea.w	objoff_34(a0),a2
		move.w	obX(a0),d0
		cmp.w	obX(a2),d0
		blo.s	.fire
		bra.s	.left
.wall:
		move.w	#$300,d1
		btst	#0,obStatus(a0)
		beq.s	.fire
.left:
		neg.w	d1
.fire:
		move.w	d1,obVelX(a1)
		jmp	(MarkObjGone).l
.resume:
		move.b	#$40,objoff_32(a0)
		move.l	#Spiny_Move,code(a0)
		clr.b	obTimeFrame(a0)
		jmp	(MarkObjGone).l

Spiny_Shot:
		addi.w	#$20,obVelY(a0)
		jsr	(ObjectMove).l
		moveq	#6,d0
		btst	#2,(Level_frame_counter+1).w
		beq.s	.frame
		addq.w	#1,d0
.frame:
		move.w	d0,obFrame(a0)
		move.w	obY(a0),d0
		sub.w	(Camera_Y_pos).w,d0
		addi.w	#$40,d0
		cmpi.w	#$160,d0
		bhs.w	DeleteObject
		jmp	(MarkObjGone).l

; $CB. The claw owns the captive reference so destroying or unloading the
; body frees the character on the next claw update, even during the ascent.
grab_origin	equ objoff_30
grab_patrol	equ objoff_32
grab_delay	equ objoff_34
grab_motion	equ objoff_35
grab_fuse	equ objoff_36
grab_flash	equ objoff_37
grab_claw	equ objoff_38
grab_passenger	equ objoff_3A
grab_escape	equ objoff_3C
grab_last	equ objoff_3D
grab_changes	equ objoff_3E

Grabber:
		cpzSprite Map_Grabber,ArtTile_Grabber,1,1,$200
		move.w	#(Map_Grabber_height<<8)|Map_Grabber_width,height_pixels(a0)
		move.b	#$B,obColType(a0)
		move.w	obY(a0),grab_origin(a0)
		move.w	#$FF,grab_patrol(a0)
		move.w	#-$40,obVelX(a0)
		btst	#0,obStatus(a0)
		beq.s	.spawn
		neg.w	obVelX(a0)
.spawn:
		bsr.s	.part
		bne.w	UnloadObject
		move.w	a1,grab_claw(a0)
		move.l	#Grabber_Claw,code(a1)
		move.w	#$80,obPriority(a1)
		bsr.s	.part
		bne.s	.start
		move.l	#Grabber_Cable,code(a1)
		move.l	#Map_GrabberCable,obMap(a1)
		move.w	#(Map_GrabberCable_height<<8)|Map_GrabberCable_width,height_pixels(a1)
		move.w	#$280,obPriority(a1)
		bsr.s	.part
		bne.s	.start
		move.l	#Grabber_Anchor,code(a1)
		move.w	#2,obFrame(a1)
.start:
		move.l	#Grabber_Main,code(a0)
		bra.s	Grabber_Main
.part:
		jsr	(FindNextFreeObj).l
		bne.w	.return
		move.w	a0,obParent(a1)
		move.l	obMap(a0),obMap(a1)
		move.l	obPriority(a0),obPriority(a1)
		move.w	height_pixels(a0),height_pixels(a1)
		move.b	#4,obRender(a1)
		moveq	#0,d0
.return:
		rts

Grabber_Main:
		tst.b	grab_fuse(a0)
		bne.w	.fusing
		tst.b	grab_motion(a0)
		bne.s	.drop
		tst.b	grab_delay(a0)
		bne.s	.delay
		bsr.w	CPZBadnik_Target
		addi.w	#$40,d0
		cmpi.w	#$80,d0
		bhs.s	.patrol
		cmpi.w	#$80,d1
		bhs.s	.patrol
		move.b	#$10,grab_delay(a0)
		bra.s	.draw
.patrol:
		subq.w	#1,grab_patrol(a0)
		bpl.s	.move
		move.w	#$FF,grab_patrol(a0)
		neg.w	obVelX(a0)
		bchg	#0,obRender(a0)
		bchg	#0,obStatus(a0)
.move:
		jsr	(ObjectMove).l
		bra.s	.draw
.delay:
		subq.b	#1,grab_delay(a0)
		bne.s	.draw
		move.b	#$40,grab_motion(a0)
.drop:
		subq.b	#1,grab_motion(a0)
		cmpi.b	#$20,grab_motion(a0)
		blo.s	.raise
		addq.w	#2,obY(a0)
		bra.s	.claws
.raise:
		subq.w	#2,obY(a0)
.claws:
		moveq	#1,d0
		and.b	grab_motion(a0),d0
		move.w	d0,obFrame(a0)
.draw:
		jmp	(MarkObjGone).l
.fusing:
		move.w	grab_origin(a0),d0
		cmp.w	obY(a0),d0
		bhs.s	.tick
		subq.w	#2,obY(a0)
.tick:
		subq.b	#1,grab_flash(a0)
		bne.s	.draw
		move.b	grab_fuse(a0),grab_flash(a0)
		bchg	#5,obGfx(a0)
		subq.b	#1,grab_fuse(a0)
		bne.s	.draw
		movea.w	grab_claw(a0),a2
		move.w	grab_passenger(a2),d0
		beq.s	.explode
		clr.w	grab_passenger(a2)
		movea.w	d0,a1
		cmpi.b	#$81,obControl(a1)
		bne.s	.explode
		clr.b	obControl(a1)
		bset	#status.player.in_air,obStatus(a1)
		exg	a0,a1
		move.l	a1,-(sp)
		jsr	(Touch_ChkHurt).l
		movea.l	(sp)+,a0
.explode:
		move.l	#Explosion,code(a0)
		move.b	#2,obRoutine(a0)
		jmp	(Explosion).l

Grabber_Anchor:
		movea.w	obParent(a0),a1
		cmpi.l	#Grabber_Main,code(a1)
		bne.w	DeleteObject
		move.w	obX(a1),obX(a0)
		move.w	grab_origin(a1),obY(a0)
		subi.w	#$C,obY(a0)
		jmp	(DisplaySprite).l
Grabber_Cable:
		movea.w	obParent(a0),a1
		cmpi.l	#Grabber_Main,code(a1)
		bne.w	DeleteObject
		move.w	obX(a1),obX(a0)
		move.w	grab_origin(a1),obY(a0)
		move.w	obY(a1),d0
		sub.w	obY(a0),d0
		lsr.w	#4,d0
		move.w	d0,obFrame(a0)
		subi.w	#$C,obY(a0)
		jmp	(DisplaySprite).l
Grabber_Claw:
		movea.w	obParent(a0),a2
		cmpi.l	#Grabber_Main,code(a2)
		bne.w	.orphan
		move.b	obStatus(a2),d0
		andi.b	#1,d0
		ori.b	#4,d0
		move.b	d0,obRender(a0)
		move.w	obGfx(a2),obGfx(a0)
		move.w	obX(a2),obX(a0)
		move.w	obY(a2),obY(a0)
		addi.w	#$10,obY(a0)
		move.w	obFrame(a2),d0
		addq.w	#3,d0
		move.w	d0,obFrame(a0)
		tst.w	grab_passenger(a0)
		bne.s	.hold
		tst.b	grab_fuse(a2)
		bne.w	DisplaySprite
		tst.b	grab_motion(a2)
		beq.w	DisplaySprite
		lea	(v_player).w,a1
		bsr.w	.catch
		tst.w	grab_passenger(a0)
		bne.s	.hold
		lea	(v_player2).w,a1
		bsr.w	.catch
		tst.w	grab_passenger(a0)
		beq.w	DisplaySprite
.hold:
		movea.w	grab_passenger(a0),a1
		cmpi.b	#$81,obControl(a1)
		bne.w	.free
		move.w	obX(a0),obX(a1)
		move.w	obY(a0),obY(a1)
		move.b	(v_jpadholdlogical).w,d0
		cmpa.w	#v_player,a1
		beq.s	.input
		move.b	(v_jpadholdlogical2).w,d0
.input:
		andi.b	#$C,d0
		beq.s	.window
		tst.b	grab_escape(a0)
		bne.s	.direction
		move.b	#$20,grab_escape(a0)
		bra.s	.remember
.direction:
		cmp.b	grab_last(a0),d0
		beq.s	.window
		addq.b	#1,grab_changes(a0)
.remember:
		move.b	d0,grab_last(a0)
.window:
		tst.b	grab_escape(a0)
		beq.w	DisplaySprite
		subq.b	#1,grab_escape(a0)
		bne.w	DisplaySprite
		move.b	grab_changes(a0),d0
		clr.b	grab_changes(a0)
		cmpi.b	#4,d0
		blo.w	DisplaySprite
		clr.b	obControl(a1)
		move.b	#AniIDSonAni_Walk,obAnim(a1)
		bset	#status.player.in_air,obStatus(a1)
.free:
		clr.w	grab_passenger(a0)
		clr.b	obColType(a2)
		jmp	(DisplaySprite).l
.orphan:
		move.w	grab_passenger(a0),d0
		beq.w	DeleteObject
		movea.w	d0,a1
		cmpi.b	#$81,obControl(a1)
		bne.w	DeleteObject
		clr.b	obControl(a1)
		bset	#status.player.in_air,obStatus(a1)
		jmp	(DeleteObject).l
.catch:
		tst.l	code(a1)
		beq.w	.return
		tst.b	obControl(a1)
		bne.w	.return
		cmpi.b	#2,obRoutine(a1)
		bne.w	.return
		tst.b	flashtime(a1)
		bne.w	.return
		btst	#obStatusSecondary_isInvincible,obStatusSecondary(a1)
		bne.w	.return
		move.w	obX(a1),d0
		sub.w	obX(a0),d0
		addi.w	#$10,d0
		cmpi.w	#$20,d0
		bhs.s	.return
		move.w	obY(a1),d0
		sub.w	obY(a0),d0
		addi.w	#$18,d0
		cmpi.w	#$30,d0
		bhs.s	.return
		move.w	a1,grab_passenger(a0)
		move.b	#$81,obControl(a1)
		clr.w	obVelX(a1)
		clr.w	obVelY(a1)
		clr.b	spindash_flag(a1)
		clr.b	tails_flight_flag(a1)
		move.b	#AniIDSonAni_Float,obAnim(a1)
		move.w	#1,obFrame(a2)
		move.w	#$1001,grab_fuse(a2)
.return:
		rts
