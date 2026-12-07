; ---------------------------------------------------------------------------
; Object 0E - animals
; ---------------------------------------------------------------------------
animal_direction	= objoff_30	; 1 byte
animal_type		= objoff_31	; 1 byte
animal_x_vel		= objoff_32	; 2 bytes
animal_y_vel		= objoff_34	; 2 bytes
animal_prison_num	= objoff_36	; 2 bytes
enemy_combo		= objoff_42	; 2 bytes. See Touch_KillEnemy
; ---------------------------------------------------------------------------
Flicky_DisplayHeight = sprite_bound(Map_Animals1_height,sprite_bound(Map_Animals2_height,sprite_bound(Map_Animals3_height,sprite_bound(Map_Animals4_height,Map_Animals5_height))))
Flicky_DisplayWidth = sprite_bound(Map_Animals1_width,sprite_bound(Map_Animals2_width,sprite_bound(Map_Animals3_width,sprite_bound(Map_Animals4_width,Map_Animals5_width))))

Flicky:
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	Flicky_Index(pc,d0.w),d1
		jmp	Flicky_Index(pc,d1.w)
; ---------------------------------------------------------------------------
Flicky_Index:
		dc.w Flicky_Init-Flicky_Index		;   0
		dc.w Flicky_ChkFloor-Flicky_Index	;   2
		dc.w Flicky_Walk-Flicky_Index		;   4
		dc.w Flicky_Fly-Flicky_Index		;   6
		dc.w Flicky_Walk-Flicky_Index		;   8
		dc.w Flicky_Walk-Flicky_Index		;  $A
		dc.w Flicky_Walk-Flicky_Index		;  $C
		dc.w Flicky_Fly-Flicky_Index		;  $E
		dc.w Flicky_Walk-Flicky_Index		; $10
		dc.w Flicky_Fly-Flicky_Index		; $12
		dc.w Flicky_Walk-Flicky_Index		; $14
		dc.w Flicky_Walk-Flicky_Index		; $16
		dc.w Flicky_Walk-Flicky_Index		; $18
		dc.w Flicky_Walk-Flicky_Index		; $1A
		dc.w Flicky_Prison-Flicky_Index		; $1C
		; These are the S1 ending actions:
		dc.w Flicky_FlickyWait-Flicky_Index	; $1E
		dc.w Flicky_FlickyWait-Flicky_Index	; $20
		dc.w Flicky_FlickyJump-Flicky_Index	; $22
		dc.w Flicky_RabbitWait-Flicky_Index	; $24
		dc.w Flicky_LandJump-Flicky_Index	; $26
		dc.w Flicky_SingleBounce-Flicky_Index	; $28
		dc.w Flicky_LandJump-Flicky_Index	; $2A
		dc.w Flicky_SingleBounce-Flicky_Index	; $2C
		dc.w Flicky_LandJump-Flicky_Index	; $2E
		dc.w Flicky_FlyBounce-Flicky_Index	; $30
		dc.w Flicky_DoubleBounce-Flicky_Index	; $32
; ---------------------------------------------------------------------------
; Numerical defintions as for Which Flicky is which
; Otherwise this would become a nightmare to modify
; ---------------------------------------------------------------------------
Rabbit = 0
Chicken = 1
Penguin = 2
Seal = 3
Pig = 4
Bird = 5
Squirrel = 6
Eagle = 7
Mouse = 8
Monkey = 9
Turtle = $A
Bear = $B
; ---------------------------------------------------------------------------
; This table follows Mystic Island's zone IDs, with one animal per art bank.
; Keep each pair in the same order as its PLC_*Animals entries in
; _inc/Pattern Load Cues.asm: ArtTile_Animal_1, then ArtTile_Animal_2.
; The species selects both its movement and the mappings for that bank's art.
; ---------------------------------------------------------------------------
Flicky_ZoneAnimals:
		dc.b Rabbit,	Bird	; GHZ 0
		dc.b Penguin,	Seal	; LZ  1
		dc.b Squirrel,	Seal	; CPZ 2
		dc.b Pig,	Bird	; EHZ 3
		dc.b Pig,	Chicken	; HPZ 4
		dc.b Rabbit,	Chicken	; HTZ 5

		dc.b Rabbit,Bird ; remaining zone
		dc.b Rabbit,Bird ; remaining zone
		dc.b Rabbit,Bird ; remaining zone
		dc.b Rabbit,Bird ; remaining zone
		dc.b Rabbit,Bird ; remaining zone
		dc.b Rabbit,Bird ; remaining zone
		dc.b Rabbit,Bird ; remaining zone
		dc.b Rabbit,Bird ; remaining zone
		dc.b Rabbit,Bird ; remaining zone
		dc.b Rabbit,Bird ; remaining zone

Flicky_Properties:	; This table declares the speed and mappings of each animal.
		dc.w -$200, -$400 ; Rabbit
		dc.l Map_Animals5
		dc.w -$200, -$300 ; Chicken
		dc.l Map_Animals1
		dc.w -$180, -$300 ; Penguin
		dc.l Map_Animals5
		dc.w -$140, -$180 ; Seal
		dc.l Map_Animals4
		dc.w -$1C0, -$300 ; Pig
		dc.l Map_Animals2
		dc.w -$300, -$400 ; Blue Flicky
		dc.l Map_Animals1
		dc.w -$280, -$380 ; Squirrel
		dc.l Map_Animals2
		dc.w -$280, -$300 ; Eagle
		dc.l Map_Animals1
		dc.w -$200, -$380 ; Mouse
		dc.l Map_Animals2
		dc.w -$2C0, -$300 ; Monkey
		dc.l Map_Animals2
		dc.w -$140, -$200 ; Turtle
		dc.l Map_Animals3
		dc.w -$200, -$300 ; Bear
		dc.l Map_Animals2

; ---------------------------------------------------------------------------
; The following tables are used exclusively by Sonic 1's ending
; ---------------------------------------------------------------------------
Flicky_EndingProperties:
		; Art, Horizontal speed, Vertical speed, Mappings
		dc.w  ArtTile_ArtNem_S1EndFlicky	;  0	Flicky
		dc.w -$440, -$400			;  0
		dc.l Map_Animals1			;  0
		dc.w  ArtTile_ArtNem_S1EndFlicky	;  1	Flicky (unused)
		dc.w -$440, -$400			;  1
		dc.l Map_Animals1			;  1
		dc.w  ArtTile_ArtNem_S1EndFlicky	;  2	Flicky
		dc.w -$440, -$400			;  2
		dc.l Map_Animals1			;  2
		dc.w  ArtTile_ArtNem_S1EndRabbit	;  3	Rabbit
		dc.w -$300, -$400			;  3
		dc.l Map_Animals5			;  3
		dc.w  ArtTile_ArtNem_S1EndRabbit	;  4	Rabbit
		dc.w -$300, -$400			;  4
		dc.l Map_Animals5			;  4
		dc.w  ArtTile_ArtNem_S1EndPenguin	;  5	Penguin (unused)
		dc.w -$180, -$300			;  5
		dc.l Map_Animals5			;  5
		dc.w  ArtTile_ArtNem_S1EndPenguin	;  6	Penguin (unused)
		dc.w -$180, -$300			;  6
		dc.l Map_Animals5			;  6
		dc.w  ArtTile_ArtNem_S1EndSeal		;  7	Seal (unused)
		dc.w -$140, -$180			;  7
		dc.l Map_Animals4			;  7
		dc.w  ArtTile_ArtNem_S1EndPig		;  8	Pig (unused)
		dc.w -$1C0, -$300			;  8
		dc.l Map_Animals2			;  8
		dc.w  ArtTile_ArtNem_S1EndChicken	;  9	Chicken
		dc.w -$200, -$300			;  9
		dc.l Map_Animals1			;  9
		dc.w  ArtTile_ArtNem_S1EndSquirrel	;  $A	Squirrel
		dc.w -$280, -$380			;  $A
		dc.l Map_Animals2			;  $A
; ---------------------------------------------------------------------------

Flicky_Init:
		tst.w	obSubtype(a0)
		beq.s	FlickyRandom
		moveq	#0,d0
		move.w	obSubtype(a0),d0
		add.w	d0,d0
		move.b	d0,obRoutine(a0)
		subi.w	#$14,d0		; d0 = (subtype-$A)*2
		move.w	d0,d1
		add.w	d0,d0
		add.w	d0,d0
		add.w	d1,d0
		lea	Flicky_EndingProperties(pc),a1
		adda.w	d0,a1
		move.w	(a1)+,obGfx(a0)
		move.w	(a1)+,animal_x_vel(a0)
		move.w	animal_x_vel(a0),obVelX(a0)
		move.w	(a1)+,animal_y_vel(a0)
		move.w	animal_y_vel(a0),obVelY(a0)
		move.l	(a1)+,obMap(a0)
		move.b	#Flicky_DisplayHeight,height_pixels(a0)
		move.b	#$C,obHeight(a0)
		move.b	#4,obRender(a0)
		bset	#0,obRender(a0)
		move.w	#$300,obPriority(a0)
		move.b	#Flicky_DisplayWidth,obActWid(a0)
		move.b	#7,obTimeFrame(a0)
		jmp	(DisplaySprite).l
; ---------------------------------------------------------------------------

FlickyRandom:
		addq.b	#2,obRoutine(a0)
		jsr	(RandomNumber).l
		move.w	#make_art_tile(ArtTile_Animal_1,0,0),obGfx(a0)
		andi.w	#1,d0
		beq.s	+
		move.w	#make_art_tile(ArtTile_Animal_2,0,0),obGfx(a0)
+
		moveq	#0,d1
		move.b	(Current_Zone).w,d1
		add.w	d1,d1
		add.w	d0,d1
		lea	Flicky_ZoneAnimals(pc),a1
		move.b	(a1,d1.w),d0
		move.b	d0,animal_type(a0)
		lsl.w	#3,d0
		lea	Flicky_Properties(pc),a1
		adda.w	d0,a1
		move.w	(a1)+,animal_x_vel(a0)
		move.w	(a1)+,animal_y_vel(a0)
		move.l	(a1)+,obMap(a0)
		move.b	#Flicky_DisplayHeight,height_pixels(a0)
		move.b	#$C,obHeight(a0)
		move.b	#4,obRender(a0)
		bset	#0,obRender(a0)
		move.w	#$300,obPriority(a0)
		move.b	#Flicky_DisplayWidth,obActWid(a0)
		move.b	#7,obTimeFrame(a0)
		move.b	#2,obFrame(a0)
		move.w	#-$400,obVelY(a0)
	;	tst.b	objoff_3C(a0)	; From Sonic 3 & knuckles
		tst.b	(Boss_defeated_flag).w
		bne.s	++
		jsr	(FindFreeObj).l
		bne.s	+
		move.l	#Points,code(a1)	; load the points object
		move.w	points_parent(a0),points_parent(a1)
		move.w	obX(a0),obX(a1)
		move.w	obY(a0),obY(a1)
		move.w	enemy_combo(a0),d0	; Shared with Touch_KillEnemy & Explosion for the chain hit bonus
		lsr.w	#1,d0
		move.b	d0,obFrame(a1)
+		jmp	(DisplaySprite).l
; ---------------------------------------------------------------------------
+
		move.b	#$1C,obRoutine(a0)
		clr.w	obVelX(a0)
		jmp	(DisplaySprite).l
; ---------------------------------------------------------------------------

;Flicky_Delete:
	;	jmp	(DeleteObject).l
; ---------------------------------------------------------------------------

Flicky_ChkFloor:
		tst.b	obRender(a0)
		bmi.s	.onscreen
		jmp	(DeleteObject).l
.onscreen:
		jsr	(ObjectMoveAndFall).l
		tst.w	obVelY(a0)
		jmi	(DisplaySprite).l
		jsr	(ObjHitFloor).l
		jpl	(DisplaySprite).l
		add.w	d1,obY(a0)
		move.w	animal_x_vel(a0),obVelX(a0)
		move.w	animal_y_vel(a0),obVelY(a0)
		move.b	#1,obFrame(a0)
		move.b	animal_type(a0),d0
		add.b	d0,d0
		addq.b	#4,d0
		move.b	d0,obRoutine(a0)
	;	tst.b	objoff_3C(a0)	; From Sonic 3 & knuckles
	;	tst.b	(Boss_defeated_flag).w
	;	beq.w	DisplaySprite
		btst	#4,(Vint_runcount+3).w
		jeq	(DisplaySprite).l
		neg.w	obVelX(a0)
		bchg	#0,obRender(a0)
		jmp	(DisplaySprite).l
; ---------------------------------------------------------------------------

Flicky_Walk:
		jsr	(ObjectMoveAndFall).l
		move.b	#1,obFrame(a0)
		tst.w	obVelY(a0)
		bmi.s	+
		clr.b	obFrame(a0)
		jsr	(ObjHitFloor).l
		bpl.s	+
		add.w	d1,obY(a0)
		move.w	animal_y_vel(a0),obVelY(a0)
+
		tst.w	obSubtype(a0)
		bne.s	Flicky_ChkDel
		tst.b	obRender(a0)
		jmi	(DisplaySprite).l
		jmp	(DeleteObject).l
; ---------------------------------------------------------------------------

Flicky_Fly:
		jsr	(ObjectMove).l
		addi.w	#$18,obVelY(a0)
		tst.w	obVelY(a0)
		bmi.s	+
		jsr	(ObjHitFloor).l
		bpl.s	+
		add.w	d1,obY(a0)
		move.w	animal_y_vel(a0),obVelY(a0)
		tst.w	obSubtype(a0)
		beq.s	+
		cmpi.w	#$A,obSubtype(a0)
		beq.s	+
		neg.w	obVelX(a0)
		bchg	#0,obRender(a0)
+
		subq.b	#1,obTimeFrame(a0)
		bpl.s	+
		move.b	#1,obTimeFrame(a0)
		addq.b	#1,obFrame(a0)
		andi.b	#1,obFrame(a0)
+
		tst.w	obSubtype(a0)
		bne.s	Flicky_ChkDel
		tst.b	obRender(a0)
		jpl	(DeleteObject).l
		jmp	(DisplaySprite).l
; ---------------------------------------------------------------------------

Flicky_ChkDel:
		move.w	obX(a0),d0
		sub.w	(v_player+obX).w,d0
		jcs	(DisplaySprite).l
		subi.w	#384,d0
		jpl	(DisplaySprite).l
		tst.b	obRender(a0)
		jpl	(DeleteObject).l
		jmp	(DisplaySprite).l
; ---------------------------------------------------------------------------

Flicky_Prison:
		tst.b	obRender(a0)
		jpl	(DeleteObject).l
		subq.w	#1,animal_prison_num(a0)
		jne	(DisplaySprite).l
		move.b	#2,obRoutine(a0)
		move.w	#$80,obPriority(a0)
		jmp	(DisplaySprite).l
; ---------------------------------------------------------------------------

Flicky_FlickyWait:
		bsr.w	ChkAnimalInRange
		bcc.s	Flicky_ChkDel
		move.w	animal_x_vel(a0),obVelX(a0)
		move.w	animal_y_vel(a0),obVelY(a0)
		move.b	#$E,obRoutine(a0)
		bra.w	Flicky_Fly
; ---------------------------------------------------------------------------

Flicky_FlickyJump:
		bsr.w	ChkAnimalInRange
		bpl.s	Flicky_ChkDel
		clr.w	obVelX(a0)
		clr.w	animal_x_vel(a0)
		jsr	(ObjectMove).l
		addi.w	#$18,obVelY(a0)
		bsr.w	AnimalJump
		bsr.w	AnimalFaceSonic
		subq.b	#1,obTimeFrame(a0)
		bpl.w	Flicky_ChkDel
		move.b	#1,obTimeFrame(a0)
		addq.b	#1,obFrame(a0)
		andi.b	#1,obFrame(a0)
		bra.w	Flicky_ChkDel
; ---------------------------------------------------------------------------

Flicky_RabbitWait:
		bsr.w	ChkAnimalInRange
		bpl.w	Flicky_ChkDel
		move.w	animal_x_vel(a0),obVelX(a0)
		move.w	animal_y_vel(a0),obVelY(a0)
		move.b	#4,obRoutine(a0)
		bra.w	Flicky_Walk
; ---------------------------------------------------------------------------

Flicky_DoubleBounce:
		jsr	(ObjectMoveAndFall).l
		move.b	#1,obFrame(a0)
		tst.w	obVelY(a0)
		bmi.w	Flicky_ChkDel
		clr.b	obFrame(a0)
		jsr	(ObjHitFloor).l
		bpl.w	Flicky_ChkDel
		not.b	animal_direction(a0) ; used to be objoff_2D in Sonic 1/2; in sonic 3, 29 is a "convention followed by many objects", so it was changed
		bne.s	+
		neg.w	obVelX(a0)
		bchg	#0,obRender(a0)
+
		add.w	d1,obY(a0)
		move.w	animal_y_vel(a0),obVelY(a0)
		bra.w	Flicky_ChkDel
; ---------------------------------------------------------------------------

Flicky_LandJump:
		bsr.w	ChkAnimalInRange
		bpl.w	Flicky_ChkDel
		clr.w	obVelX(a0)
		clr.w	animal_x_vel(a0)
		jsr	(ObjectMoveAndFall).l
		bsr.w	AnimalJump
		bsr.w	AnimalFaceSonic
		bra.w	Flicky_ChkDel
; ---------------------------------------------------------------------------

Flicky_SingleBounce:
		bsr.w	ChkAnimalInRange
		bpl.w	Flicky_ChkDel
		jsr	(ObjectMoveAndFall).l
		move.b	#1,obFrame(a0)
		tst.w	obVelY(a0)
		bmi.w	Flicky_ChkDel
		clr.b	obFrame(a0)
		jsr	(ObjHitFloor).l
		bpl.w	Flicky_ChkDel
		neg.w	obVelX(a0)
		bchg	#0,obRender(a0)
		add.w	d1,obY(a0)
		move.w	animal_y_vel(a0),obVelY(a0)
		bra.w	Flicky_ChkDel
; ---------------------------------------------------------------------------

Flicky_FlyBounce:
		bsr.w	ChkAnimalInRange
		bpl.w	Flicky_ChkDel
		jsr	(ObjectMove).l
		addi.w	#$18,obVelY(a0)
		tst.w	obVelY(a0)
		bmi.s	++
		jsr	(ObjHitFloor).l
		bpl.s	++
		not.b	animal_direction(a0) ; used to be objoff_2D in Sonic 1/2; in sonic 3, 29 is a "convention followed by many objects", so it was changed
		bne.s	+
		neg.w	obVelX(a0)
		bchg	#0,obRender(a0)
+
		add.w	d1,obY(a0)
		move.w	animal_y_vel(a0),obVelY(a0)
+
		subq.b	#1,obTimeFrame(a0)
		bpl.w	Flicky_ChkDel
		move.b	#1,obTimeFrame(a0)
		addq.b	#1,obFrame(a0)
		andi.b	#1,obFrame(a0)
		bra.w	Flicky_ChkDel

; =============== S U B R O U T I N E =======================================


AnimalJump:
		move.b	#1,obFrame(a0)
		tst.w	obVelY(a0)
		bmi.s	+
		clr.b	obFrame(a0)
		jsr	(ObjHitFloor).l
		bpl.s	+
		add.w	d1,obY(a0)
		move.w	animal_y_vel(a0),obVelY(a0)
+		rts
; End of function AnimalJump


; =============== S U B R O U T I N E =======================================


AnimalFaceSonic:
		bset	#0,obRender(a0)
		move.w	obX(a0),d0
		sub.w	(v_player+obX).w,d0
		bcc.s	+
		bclr	#0,obRender(a0)
+		rts
; End of function AnimalFaceSonic


; =============== S U B R O U T I N E =======================================


ChkAnimalInRange:
		move.w	(v_player+obX).w,d0
		sub.w	obX(a0),d0
		subi.w	#184,d0
		rts
; End of function ChkAnimalInRange