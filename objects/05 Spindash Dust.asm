; ---------------------------------------------------------------------------
; Object 05 - spindash and skid dust. Water splash remains object 08.
; Each player owns one controller and one 16-tile bank; skid particles share
; their owner's bank only while it still contains the four skid frames.
; ---------------------------------------------------------------------------
dust_emit_timer = objoff_36
dust_vram_address = objoff_40
dust_controller = objoff_44
Dust_SkidBankFrame = 12
Dust_MinAir = 12
Dust_SkidInterval = 4
Dust_SkidYOffset = 16
Dust_SlideYOffset = 6

; Called at player initialization; a full object pool simply omits the effect.
CreatePlayerDust:
		move.w	player_dust_ptr(a0),d0
		beq.s	.allocate
		cmpi.w	#v_lvlobjspace,d0
		blo.s	.allocate
		cmpi.w	#v_lvlobjend,d0
		bhs.s	.allocate
		btst	#0,d0
		bne.s	.allocate
		movea.w	d0,a1
		cmpi.l	#SpindashDust,code(a1)
		bne.s	.allocate
		cmpa.w	obParent(a1),a0
		beq.s	.return
.allocate:
		clr.w	player_dust_ptr(a0)
		jsr	(FindFreeObj).l
		bne.s	.return
		move.l	#SpindashDust,code(a1)
		move.w	a0,obParent(a1)
		move.w	a1,player_dust_ptr(a0)
.return:
		rts

SpindashDust:
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	.index(pc,d0.w),d1
		jmp	.index(pc,d1.w)
.index:
		dc.w Dust_Init-.index
		dc.w Dust_Main-.index
		dc.w Dust_Particle-.index
		dc.w Dust_Delete-.index

Dust_Init:
		move.b	#2,obRoutine(a0)
		move.l	#Map_SpindashDust,obMap(a0)
		move.b	#Map_SpindashDust_height,height_pixels(a0)
		move.b	#4,obRender(a0)
		move.w	#$80,obPriority(a0)
		move.b	#sprite_bound(32,Map_SpindashDust_width),obActWid(a0)
		move.w	#make_art_tile(ArtTile_Sonic_Dust,0,0),obGfx(a0)
		move.w	#ArtTile_Sonic_Dust*tile_size,dust_vram_address(a0)
		cmpi.w	#v_player,obParent(a0)
		beq.s	Dust_Main
		move.w	#make_art_tile(ArtTile_Tails_Dust,0,0),obGfx(a0)
		move.w	#ArtTile_Tails_Dust*tile_size,dust_vram_address(a0)

Dust_Main:
		movea.w	obParent(a0),a2
		cmpi.l	#Obj01,code(a2)
		beq.s	.owner
		cmpi.l	#Obj02,code(a2)
		bne.w	Dust_Delete
.owner:
		cmpa.w	player_dust_ptr(a2),a0
		bne.w	Dust_Delete
		cmpi.b	#Player_MiniHeight,default_y_radius(a2)
		beq.w	.idle
		; A live splash owns this player's bank until its animation ends.
		lea	(v_splash).w,a1
		cmpa.w	#v_player,a2
		beq.s	.splash
		lea	(v_tsplash).w,a1
.splash:
		tst.l	code(a1)
		bne.w	.idle
		cmpi.b	#4,obRoutine(a2)
		bhs.w	.idle
		tst.w	(Debug_placement_mode).w
		bne.w	.idle
		btst	#status.player.in_air,obStatus(a2)
		beq.s	.ground
		; Only Knuckles keeps the airborne controller for a ground slide.
		cmpi.b	#CharacterID_Knuckles,character_id(a2)
		bne.w	.idle
		cmpi.b	#Knuckles_Sliding,knuckles_glide_flag(a2)
		beq.w	.skid
		bra.w	.idle
.ground:
		cmpi.b	#AniIDSonAni_Spindash,obAnim(a2)
		bne.s	.checkskid
		cmpi.b	#1,spindash_flag(a2)
		bne.w	.idle
		bsr.w	Dust_CheckAir
		blo.w	.idle
		cmpi.b	#1,obAnim(a0)
		beq.s	.follow
		move.b	#1,obAnim(a0)
		move.b	#-1,obPrevAni(a0)
.follow:
		move.w	obX(a2),obX(a0)
		moveq	#0,d0
		move.b	default_y_radius(a2),d0
		add.w	obY(a2),d0
		subi.w	#sonic_height,d0
		move.w	d0,obY(a0)
		move.b	obStatus(a2),d0
		andi.b	#1,d0
		move.b	d0,obStatus(a0)
		bsr.w	Dust_CopyPriority
		lea	(Ani_SpindashDust).l,a1
		jsr	(AnimateSprite).l
		bsr.w	Dust_LoadArt
		bcs.s	.return
		jmp	(DisplaySprite).l
.checkskid:
		cmpi.b	#AniIDSonAni_Stop,obAnim(a2)
		beq.s	.skid
.idle:
		clr.b	obAnim(a0)
		clr.b	dust_emit_timer(a0)
.return:
		rts
.skid:
		btst	#status.player.underwater,obStatus(a2)
		bne.w	.idle
		bsr.w	Dust_CheckAir
		blo.w	.idle
		move.b	#Dust_SkidBankFrame,obFrame(a0)
		bsr.w	Dust_LoadArt
		bcs.s	.return
		subq.b	#1,dust_emit_timer(a0)
		bpl.s	.return
		move.b	#Dust_SkidInterval-1,dust_emit_timer(a0)
		jsr	(FindFreeObj).l
		bne.s	.return
		movea.w	obParent(a0),a2
		move.l	#SpindashDust,code(a1)
		move.b	#4,obRoutine(a1)
		move.w	a0,dust_controller(a1)
		move.w	obX(a2),obX(a1)
		moveq	#0,d0
		move.b	default_y_radius(a2),d0
		addi.w	#Dust_SkidYOffset-sonic_height,d0
		btst	#status.player.in_air,obStatus(a2)
		beq.s	.place
		moveq	#Dust_SlideYOffset,d0
.place:		add.w	obY(a2),d0
		move.w	d0,obY(a1)
		move.l	obMap(a0),obMap(a1)
		move.b	height_pixels(a0),height_pixels(a1)
		move.b	#4,obRender(a1)
		move.w	#$80,obPriority(a1)
		move.b	#8,obActWid(a1)
		move.b	#2,obAnim(a1)
		move.w	obGfx(a0),obGfx(a1)
		andi.w	#drawing_mask,obGfx(a1)
		tst.w	obGfx(a2)
		bpl.w	.return
		ori.w	#high_priority,obGfx(a1)
		rts

Dust_Particle:
		movea.w	dust_controller(a0),a1
		cmpi.l	#SpindashDust,code(a1)
		bne.s	.delete
		movea.w	obParent(a1),a2
		lea	(v_splash+water_loaded_kind).w,a3
		cmpa.w	#v_player,a2
		beq.s	.bank
		lea	(v_tsplash+water_loaded_kind).w,a3
.bank:
		cmpi.b	#WaterArt_Dust,(a3)
		bne.s	.delete
		cmpi.b	#Dust_SkidBankFrame,1(a3)
		bne.s	.delete
		cmpi.l	#Obj01,code(a2)
		beq.s	.owner
		cmpi.l	#Obj02,code(a2)
		bne.s	.delete
.owner:
		cmpa.w	player_dust_ptr(a2),a1
		bne.s	.delete
		cmpi.b	#Player_MiniHeight,default_y_radius(a2)
		beq.s	.delete
		cmpi.b	#4,obRoutine(a2)
		bhs.s	.delete
		; Check the owner's mode too: a particle may execute before its
		; controller after a freed earlier SST has been reused.
		cmpi.b	#AniIDSonAni_Spindash,obAnim(a2)
		beq.s	.delete
		lea	(Ani_SpindashDust).l,a1
		jsr	(AnimateSprite).l
		cmpi.b	#6,obRoutine(a0)
		beq.s	.delete
		jmp	(DisplaySprite).l
.delete:
		jmp	(DeleteObject).l

Dust_Delete:
		movea.w	obParent(a0),a2
		cmpi.l	#Obj01,code(a2)
		beq.s	.owner
		cmpi.l	#Obj02,code(a2)
		bne.s	Dust_Particle.delete
.owner:
		cmpa.w	player_dust_ptr(a2),a0
		bne.s	Dust_Particle.delete
		clr.w	player_dust_ptr(a2)
		bra.s	Dust_Particle.delete

Dust_CheckAir:
		cmpa.w	#v_player,a2		; primary Tails uses v_air too
		beq.s	.primary
		cmpi.b	#Dust_MinAir,air_left(a2)
		rts
.primary:
		cmpi.w	#Dust_MinAir,(v_air).w
		rts

Dust_CopyPriority:
		andi.w	#drawing_mask,obGfx(a0)
		tst.w	obGfx(a2)
		bpl.s	.return
		ori.w	#high_priority,obGfx(a0)
.return:
		rts

Dust_LoadArt:
		moveq	#0,d0
		move.b	obFrame(a0),d0
		lea	(DPLC_SpindashDust).l,a2
		move.w	dust_vram_address(a0),d4
		move.l	#Art_SpindashDust,d6
		moveq	#WaterArt_Dust,d5
		bra.w	PlayerWaterArt_LoadDPLC

Ani_SpindashDust:
		dc.w .idle-Ani_SpindashDust
		dc.w .charge-Ani_SpindashDust
		dc.w .skid-Ani_SpindashDust
.idle:
		dc.b $1F,0,afEnd
.charge:
		dc.b 1,1,2,3,4,5,6,7,afEnd
.skid:
		dc.b 3,8,9,10,11,afRoutine
		even
