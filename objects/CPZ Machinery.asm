; Chemical Plant, Acts 1 and 2. Every moving solid keeps its spawn coordinates
; separately from its contact position. Display size comes from the mapping.
cpz_home_x	equ objoff_30
cpz_home_y	equ objoff_32

cpzSprite:	macro map,bank,line,high,queue
		move.l	#map,obMap(a0)
		move.w	#make_art_tile(bank,line,high),obGfx(a0)
		move.w	#queue,obPriority(a0)
		ori.b	#4,obRender(a0)
		endm

CPZLift:
		cpzSprite Map_Obj19,ArtTile_CPZ_Platform,3,0,$200
		move.w	#(Map_Obj19_height<<8)|Map_Obj19_width,height_pixels(a0)
		btst	#4,obSubtype+1(a0)
		beq.s	.wide
		move.b	#$18,obActWid(a0)
		move.w	#1,obFrame(a0)
.wide:
		move.w	obX(a0),cpz_home_x(a0)
		move.w	obY(a0),cpz_home_y(a0)
		andi.w	#$F,obSubtype(a0)
		cmpi.w	#7,obSubtype(a0)
		bne.s	.start
		subi.w	#$C0,obY(a0)
.start:
		move.l	#CPZLift_Move,code(a0)
CPZLift_Move:
		move.w	obX(a0),-(sp)
		move.w	obSubtype(a0),d0
		cmpi.w	#8,d0
		bhs.w	.circle
		cmpi.w	#6,d0
		bhs.s	.elevator
		cmpi.w	#2,d0
		beq.s	.vertical
		moveq	#0,d0
		move.b	(v_timingvariables+$C).w,d0
		move.w	#$60,d1
		bsr.w	.offset
		add.w	cpz_home_x(a0),d0
		move.w	d0,obX(a0)
		bra.w	.contact
.vertical:
		moveq	#0,d0
		move.b	(v_timingvariables+$1C).w,d0
		move.w	#$80,d1
		bsr.w	.offset
		add.w	cpz_home_y(a0),d0
		move.w	d0,obY(a0)
		bra.w	.contact
.elevator:
		jsr	(ObjectMove).l
		move.w	cpz_home_y(a0),d0
		subi.w	#$60,d0
		cmp.w	obY(a0),d0
		bhs.s	.slow
		subq.w	#8,obVelY(a0)
		bra.w	.contact
.slow:
		addq.w	#8,obVelY(a0)
		bra.w	.contact
.circle:
		move.b	(v_timingvariables+$38).w,d1
		subi.b	#$40,d1
		ext.w	d1
		move.b	(v_timingvariables+$3C).w,d2
		subi.b	#$40,d2
		ext.w	d2
		btst	#1,d0
		beq.s	.quarter
		neg.w	d1
		neg.w	d2
.quarter:
		btst	#0,d0
		beq.s	.direction
		neg.w	d1
		exg	d1,d2
.direction:
		btst	#2,d0
		beq.s	.position
		neg.w	d1
.position:
		add.w	cpz_home_x(a0),d1
		add.w	cpz_home_y(a0),d2
		move.w	d1,obX(a0)
		move.w	d2,obY(a0)
.contact:
		moveq	#0,d1
		move.b	obActWid(a0),d1
		moveq	#$11,d3
		move.w	(sp)+,d4
		jsr	(PlatformObject).l
		move.w	cpz_home_x(a0),d0
		jmp	(MarkObjGone3).l
.offset:
		btst	#0,obStatus(a0)
		beq.s	.negate
		sub.w	d1,d0
		rts
.negate:
		neg.w	d0
		rts

; $6B. The two sizes share a square path. Flip bits choose the initial edge.
CPZSquare:
		cpzSprite Map_Staircase,ArtTile_CPZ_Block,3,0,$180
		move.w	#(Map_Staircase_height<<8)|Map_Staircase_width,height_pixels(a0)
		move.w	obX(a0),cpz_home_x(a0)
		move.w	obY(a0),cpz_home_y(a0)
		move.b	obStatus(a0),objoff_34(a0)
		bsr.s	.oscillator
		tst.w	2(a2)
		bpl.s	.start
		bchg	#0,objoff_34(a0)
.start:
		move.l	#CPZSquare_Move,code(a0)
		bra.s	CPZSquare_Move
.oscillator:
		lea	(v_timingvariables+$28).w,a2
		btst	#0,obSubtype+1(a0)
		beq.s	.small
		addq.w	#4,a2
.small:
		rts
CPZSquare_Move:
		move.w	obX(a0),-(sp)
		bsr.s	CPZSquare.oscillator
		moveq	#0,d0
		move.b	(a2),d0
		moveq	#$30,d1
		btst	#0,obSubtype+1(a0)
		bne.s	.edge
		moveq	#$10,d1
		lsr.w	#1,d0
.edge:
		tst.w	2(a2)
		bne.s	.phase
		addq.b	#1,objoff_34(a0)
.phase:
		moveq	#3,d2
		and.b	objoff_34(a0),d2
		sub.w	d1,d0
		tst.b	d2
		beq.s	.top
		subq.b	#1,d2
		beq.s	.right
		subq.b	#1,d2
		beq.s	.bottom
		exg	d0,d1
		neg.w	d0
		bra.s	.position
.top:
		neg.w	d1
		bra.s	.position
.right:
		exg	d0,d1
		not.w	d1
		bra.s	.position
.bottom:
		not.w	d0
.position:
		add.w	cpz_home_x(a0),d0
		add.w	cpz_home_y(a0),d1
		move.w	d0,obX(a0)
		move.w	d1,obY(a0)
		move.w	(sp)+,d4
		moveq	#$1B,d1
		moveq	#$10,d2
		moveq	#$11,d3
		jsr	(SolidObject).l
		move.w	cpz_home_x(a0),d0
		jmp	(MarkObjGone3).l

; $2D. Stay open until the last actor has cleared the far edge.
CPZGate:
		cpzSprite Map_CPZGate,ArtTile_CPZ_Gate,1,0,$200
		move.w	#(Map_CPZGate_height<<8)|Map_CPZGate_width,height_pixels(a0)
		move.w	obY(a0),cpz_home_y(a0)
		move.l	#CPZGate_Move,code(a0)
CPZGate_Move:
		lea	(v_player).w,a1
		bsr.s	.check
		bcs.s	.open
		lea	(v_player2).w,a1
		bsr.s	.check
		bcs.s	.open
		clr.w	objoff_34(a0)
		move.w	obY(a0),d0
		cmp.w	cpz_home_y(a0),d0
		beq.s	.solid
		addq.w	#8,obY(a0)
		bra.s	.solid
.open:
		move.w	#$18,objoff_34(a0)
		move.w	cpz_home_y(a0),d0
		sub.w	obY(a0),d0
		cmpi.w	#$40,d0
		beq.s	.solid
		subq.w	#8,obY(a0)
.solid:
		moveq	#$13,d1
		moveq	#$20,d2
		moveq	#$21,d3
		move.w	obX(a0),d4
		jsr	(SolidObject).l
		jmp	(MarkObjGone).l
.check:
		tst.l	code(a1)
		beq.s	.return
		tst.b	obControl(a1)
		bmi.s	.return
		move.w	obY(a1),d0
		sub.w	cpz_home_y(a0),d0
		addi.w	#$20,d0
		cmpi.w	#$40,d0
		bhs.s	.return
		move.w	obX(a1),d0
		sub.w	obX(a0),d0
		btst	#0,obStatus(a0)
		beq.s	.side
		not.w	d0
.side:
		cmpi.w	#-$200,d0
		blt.s	.reject
		cmp.w	objoff_34(a0),d0
		blt.s	.accept
.reject:
		tst.w	d0
.return:
		rts
.accept:
		ori	#1,ccr
		rts

CPZBooster:
		cpzSprite Map_CPZBooster,ArtTile_CPZ_Booster,3,1,$80
		move.w	#(Map_CPZBooster_height<<8)|Map_CPZBooster_width,height_pixels(a0)
		move.l	#CPZBooster_Move,code(a0)
CPZBooster_Move:
		lea	(v_player).w,a1
		bsr.s	.actor
		lea	(v_player2).w,a1
		bsr.s	.actor
		btst	#1,(Level_frame_counter+1).w
		bne.w	MarkObjGone2
		bra.w	MarkObjGone
.actor:
		tst.l	code(a1)
		beq.s	.return
		btst	#status.player.in_air,obStatus(a1)
		bne.s	.return
		move.w	obX(a1),d0
		sub.w	obX(a0),d0
		addi.w	#$10,d0
		cmpi.w	#$20,d0
		bhs.s	.return
		move.w	obY(a1),d0
		sub.w	obY(a0),d0
		addi.w	#$10,d0
		cmpi.w	#$20,d0
		bhs.s	.return
		move.w	#$1000,d0
		btst	#0,obStatus(a0)
		beq.s	.forward
		neg.w	d0
		cmp.w	obVelX(a1),d0
		bge.s	.return
		bset	#0,obStatus(a1)
		bra.s	.go
.forward:
		cmp.w	obVelX(a1),d0
		ble.s	.return
		bclr	#0,obStatus(a1)
.go:
		move.w	d0,obVelX(a1)
		move.w	d0,obInertia(a1)
		move.b	#$F,move_lock(a1)
		bclr	#status.player.pushing,obStatus(a1)
		move.w	#SndID_Spring,d0
		jmp	(PlaySound_Special).l
.return:
		rts

; $32. SolidObject can end a roll on landing, so sample both attacks first.
CPZCap:
		cpzSprite Map_CPZCap,ArtTile_CPZ_Cap,3,0,$200
		move.w	#(Map_CPZCap_height<<8)|Map_CPZCap_width,height_pixels(a0)
		move.l	#CPZCap_Main,code(a0)
CPZCap_Main:
		moveq	#0,d0
		cmpi.b	#AniIDSonAni_Roll,(v_player+obAnim).w
		bne.s	.second
		moveq	#p1_standing,d0
.second:
		cmpi.b	#AniIDSonAni_Roll,(v_player2+obAnim).w
		bne.s	.check
		ori.b	#p2_standing,d0
.check:
		move.w	d0,-(sp)
		moveq	#$1B,d1
		moveq	#$10,d2
		moveq	#$11,d3
		move.w	obX(a0),d4
		jsr	(SolidObject).l
		move.w	(sp)+,d0
		and.b	obStatus(a0),d0
		beq.w	MarkObjGone
		move.w	d0,-(sp)
		jsr	(ReleaseObjectRiders).l
		move.w	(sp),d0
		btst	#p1_standing_bit,d0
		beq.s	.p2
		lea	(v_player).w,a1
		bsr.s	.bounce
.p2:
		move.w	(sp)+,d0
		btst	#p2_standing_bit,d0
		beq.s	.split
		lea	(v_player2).w,a1
		bsr.s	.bounce
.split:
		moveq	#10,d0
		jsr	(AddPoints).l
		move.l	#CPZCap_Piece,code(a0)
		lea	.velocity(pc),a4
		jsr	(SmashObject).l
		bra.s	CPZCap_Piece
.bounce:
		move.l	a0,-(sp)
		movea.l	a1,a0
		jsr	(Player_EnterRoll).l
		move.w	#-$300,obVelY(a0)
		bset	#status.player.in_air,obStatus(a0)
		movea.l	(sp)+,a0
		rts
.velocity:
		dc.w -$100,-$200,$100,-$200,-$C0,-$1C0,$C0,-$1C0
CPZCap_Piece:
		jsr	(ObjectMove).l
		addi.w	#$18,obVelY(a0)
		tst.b	obRender(a0)
		bpl.w	UnloadObject
		jmp	(DisplaySprite).l

; $C8. A falling player can spring off the lid. Someone travelling upwards
; through the mouth holds it open instead.
CPZExit:
		cpzSprite Map_CPZExit,ArtTile_CPZ_Exit,0,0,$80
		move.w	#(Map_CPZExit_height<<8)|Map_CPZExit_width,height_pixels(a0)
		move.l	#CPZExit_Main,code(a0)
CPZExit_Main:
		lea	(v_player).w,a1
		bsr.s	.approach
		lea	(v_player2).w,a1
		bsr.s	.approach
		cmpi.b	#2,obAnim(a0)
		beq.s	.draw
		moveq	#$1B,d1
		moveq	#8,d2
		moveq	#$10,d3
		move.w	obX(a0),d4
		jsr	(SolidObject).l
		lea	(v_player).w,a1
		bclr	#p1_standing_bit,obStatus(a0)
		beq.s	.second
		bsr.s	.launch
.second:
		lea	(v_player2).w,a1
		bclr	#p2_standing_bit,obStatus(a0)
		beq.s	.draw
		bsr.s	.launch
.draw:
		lea	.anim(pc),a1
		jsr	(AnimateSprite).l
		jmp	(MarkObjGone).l
.approach:
		tst.l	code(a1)
		beq.s	.return
		move.w	obX(a1),d0
		sub.w	obX(a0),d0
		addi.w	#$10,d0
		cmpi.w	#$20,d0
		bhs.s	.return
		move.w	obY(a1),d0
		sub.w	obY(a0),d0
		cmpi.w	#$30,d0
		bhs.s	.return
		move.b	#2,obAnim(a0)
.return:
		rts
.launch:
		move.w	#$100,obAnim(a0)
		addq.w	#4,obY(a1)
		move.w	#-$A80,obVelY(a1)
		btst	#1,obSubtype+1(a0)
		bne.s	.air
		move.w	#-$1000,obVelY(a1)
.air:
		bset	#status.player.in_air,obStatus(a1)
		bclr	#status.player.on_object,obStatus(a1)
		clr.b	jumping(a1)
		clr.b	tails_flight_flag(a1)
		move.b	#AniIDSonAni_Spring,obAnim(a1)
		move.w	#SndID_Spring,d0
		jmp	(PlaySound_Special).l
.anim:		dc.w .idle-.anim,.spring-.anim,.open-.anim
.idle:		dc.b $F,0,afEnd
.spring:	dc.b 0,3,afChange,0
.open:		dc.b 5,1,2,2,2,4,afChange,0
		even

; $C7. A pair reverses when the two decks touch. Only the root owns the
; placement. A missing child leaves a usable single deck.
CPZFloat:
		cpzSprite Map_CPZFloat,ArtTile_CPZ_Block,3,1,$200
		move.w	#(Map_CPZFloat_height<<8)|Map_CPZFloat_width,height_pixels(a0)
		move.l	#CPZFloat_Main,code(a0)
		move.w	obX(a0),cpz_home_x(a0)
		move.w	obSubtype(a0),d0
		cmpi.w	#6,d0
		beq.s	.valid
		cmpi.w	#$C,d0
		beq.s	.valid
		moveq	#0,d0			; unknown editor subtype uses the single platform
.valid:
		lea	.range(pc,d0.w),a2
		move.w	(a2)+,objoff_32(a0)
		move.w	(a2)+,d1
		add.w	d1,obX(a0)
		move.w	(a2),d1
		beq.w	CPZFloat_Main
		cmpi.w	#$C,d0
		bne.s	.pair
		st	objoff_34(a0)
.pair:
		move.w	d1,-(sp)
		jsr	(FindNextFreeObj).l
		bne.s	.noSlot
		move.w	(sp)+,d1
		move.l	#CPZFloat_Child,code(a1)
		move.l	obMap(a0),obMap(a1)
		move.l	obPriority(a0),obPriority(a1)
		move.w	height_pixels(a0),height_pixels(a1)
		move.b	#4,obRender(a1)
		move.w	cpz_home_x(a0),cpz_home_x(a1)
		move.w	objoff_32(a0),objoff_32(a1)
		add.w	cpz_home_x(a0),d1
		move.w	d1,obX(a1)
		move.w	obY(a0),obY(a1)
		move.w	a0,obParent(a1)
		bra.s	CPZFloat_Main
.noSlot:	addq.l	#2,sp
		bra.s	CPZFloat_Main
.range:		dc.w $68,-$68,0,$A8,-$B0,$40,$E8,-$80,$80
CPZFloat_Main:
		bsr.s	CPZFloat_Move
		move.w	cpz_home_x(a0),d0
		jmp	(MarkObjGone3).l
CPZFloat_Child:
		movea.w	obParent(a0),a1
		cmpi.l	#CPZFloat_Main,code(a1)
		bne.w	DeleteObject
		bsr.s	CPZFloat_Move
		movea.w	obParent(a0),a1
		move.w	obX(a0),d0
		sub.w	obX(a1),d0
		cmpi.w	#$30,d0
		bne.w	DisplaySprite
		not.b	objoff_34(a0)
		not.b	objoff_34(a1)
		jmp	(DisplaySprite).l
CPZFloat_Move:
		move.w	obX(a0),d4
		move.w	d4,d0
		sub.w	cpz_home_x(a0),d0
		move.w	objoff_32(a0),d1
		tst.b	objoff_34(a0)
		beq.s	.right
		subq.w	#1,obX(a0)
		subq.w	#1,d0
		neg.w	d1
		bra.s	.test
.right:
		addq.w	#1,obX(a0)
		addq.w	#1,d0
.test:
		cmp.w	d1,d0
		bne.s	.contact
		not.b	objoff_34(a0)
.contact:
		moveq	#$18,d1
		moveq	#8,d3
		jmp	(PlatformObject).l
