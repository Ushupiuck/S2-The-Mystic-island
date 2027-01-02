; ===========================================================================
; Shared pod for Green Hill, Labyrinth and Chemical Plant. The callers provide the ship's
; code pointer and coordinates. Z clear means both child slots must be retried.
BossPod_FlashColor = objoff_2E
BossPod_BaseX = objoff_34		; ObjectMove_Reserved2 uses this pair of longs
BossPod_Parent = objoff_38
BossPod_BaseY = objoff_3C
BossPod_FlashTimer = objoff_42
BossPod_WaterColor = objoff_44

BossPod_ObjData:	dc.b 2,0		; routine, animation
		dc.b 4,BossFace_Normal
		dc.b 6,BossExhaust_Off
BossPod_ObjData_End:
; ===========================================================================

BossPod_Init:
		; Reserve the face and exhaust together. A full pool retries next frame.
		lea	object_size(a0),a1
		moveq	#(BossPod_ObjData_End-BossPod_ObjData)/2-2,d1
.find_slot:
		cmpa.w	#v_lvlobjend,a1
		bhs.s	.return
		tst.l	code(a1)
		bne.s	.next_slot
		dbf	d1,.next_slot
		bra.s	.slots_ready
.next_slot:
		lea	object_size(a1),a1
		bra.s	.find_slot
.return:
		moveq	#-1,d0
		rts
.slots_ready:
		lea	BossPod_ObjData(pc),a2
		movea.l	a0,a1
		moveq	#(BossPod_ObjData_End-BossPod_ObjData)/2-1,d1
		bra.s	BossPod_LoadBoss

BossPod_Loop:
		jsr	(FindNextFreeObj).l
BossPod_LoadBoss:
		move.b	(a2)+,obRoutine(a1)
		move.l	code(a0),code(a1)
		move.l	obX(a0),obX(a1)
		move.l	obY(a0),obY(a1)
		move.l	#Map_Eggman,obMap(a1)
		move.b	#Map_Eggman_height,height_pixels(a1)
		move.w	#make_art_tile(ArtTile_Eggman,0,0),obGfx(a1)
		move.b	#4,obRender(a1)
		move.b	#sprite_bound($20,Map_Eggman_width),obActWid(a1)
		move.w	#$180,obPriority(a1)
		move.b	(a2)+,obAnim(a1)
		move.l	a0,BossPod_Parent(a1)
		cmpi.b	#4,obRoutine(a1)
		bne.s	.check_exhaust
		move.l	#Map_GHZBoss_Cockpit,obMap(a1)
		move.b	#Map_GHZBoss_Cockpit_height,height_pixels(a1)
		move.b	#Map_GHZBoss_Cockpit_width,width_pixels(a1)
		bsr.w	BossFace_Init
		move.w	#make_art_tile(ArtTile_Eggman,0,0),obGfx(a1)
		bra.s	.child_ready
.check_exhaust:
		cmpi.b	#6,obRoutine(a1)
		bne.s	.child_ready
		move.l	#Map_BossExhaust,obMap(a1)
		move.b	#Map_BossExhaust_height,height_pixels(a1)
		move.b	#Map_BossExhaust_width,width_pixels(a1)
		move.w	#make_art_tile(ArtTile_Eggman_Exhaust,0,0),obGfx(a1)
		move.w	#$22,BossChild_OffsetX(a1)
.child_ready:
		dbf	d1,BossPod_Loop
		move.l	obX(a0),BossPod_BaseX(a0)
		move.l	obY(a0),BossPod_BaseY(a0)
		move.b	#$F,obColType(a0)
		move.b	#8,obColProp(a0)
		moveq	#0,d0
		rts
; ---------------------------------------------------------------------------
; The last of the 32 invulnerable frames restores both original colors.
BossPod_Burst:
		; S1's eight-frame cadence, using the already resident fiery explosion.
		move.w	(Timer_frames).w,d0
		andi.w	#7,d0
		bne.s	.return
		jsr	(FindFreeObj).l
		bne.s	.return
		move.l	#FieryExplosion,code(a1)
		jsr	(RandomNumber).l
		andi.w	#$3F3F,d0
		moveq	#0,d1
		move.b	d0,d1
		subi.w	#$20,d1
		add.w	obX(a0),d1
		move.w	d1,obX(a1)
		lsr.w	#8,d0
		subi.w	#$20,d0
		add.w	obY(a0),d0
		move.w	d0,obY(a1)
.return:
		rts

BossPod_Flash:
		tst.b	obColType(a0)
		bne.s	.return
		tst.b	BossPod_FlashTimer(a0)
		bne.s	.flash
		move.w	(v_palette+$22).w,BossPod_FlashColor(a0)
		move.w	(v_palette_water+$22).w,BossPod_WaterColor(a0)
		move.b	#$20,BossPod_FlashTimer(a0)
		move.w	#SndID_BossHit,d0
		jsr	(PlaySound_Special).l
.flash:
		move.w	BossPod_FlashColor(a0),d0
		move.w	BossPod_WaterColor(a0),d1
		btst	#0,BossPod_FlashTimer(a0)
		bne.s	.set_color
		move.w	#cWhite,d0
		move.w	d0,d1
.set_color:
		move.w	d0,(v_palette+$22).w
		tst.b	(Water_flag).w
		beq.s	.next
		move.w	d1,(v_palette_water+$22).w
.next:
		subq.b	#1,BossPod_FlashTimer(a0)
		bne.s	.return
		move.b	#$F,obColType(a0)	; final flash frame restored the saved color
.return:
		rts

BossPod_EndFlash:
		tst.b	BossPod_FlashTimer(a0)
		beq.s	.return
		clr.b	BossPod_FlashTimer(a0)
		move.w	BossPod_FlashColor(a0),(v_palette+$22).w
		tst.b	(Water_flag).w
		beq.s	.return
		move.w	BossPod_WaterColor(a0),(v_palette_water+$22).w
.return:
		rts

; ===========================================================================
; Shared S1 pilot and exhaust. Callers validate a1's parent before following.
; Offsets belong to the child, so hulls keep their own nozzle/cockpit anchors.
; a0 = parent, a1 = new face child. Placement bit 0 selects EggRobo.
; Cache source/script pointers in the existing child SST, so normal drawing
; needs no character dispatch. Independent RAM banks survive all queued DMAs.
; ===========================================================================
BossFace_Init:
		pea	(a2)
		moveq	#1,d0
		and.b	obSubtype+1(a0),d0
		move.w	d0,obSubtype(a1)
		lea	BossFace_Assets(pc),a2
		beq.s	.assets
		lea	12(a2),a2
.assets:
		move.l	(a2)+,BossFace_Source(a1)
		move.l	(a2)+,BossFace_Animation(a1)
		st	BossFace_LoadedFrame(a1)
		btst	d0,(BossFace_ArtReady).l
		bne.s	.return
		movem.l	a0-a1,-(sp)
		movea.l	(a2),a0
		movea.l	BossFace_Source(a1),a1
		jsr	(KosPlusDec).l
		movea.l	(sp)+,a0
		movea.l	(sp)+,a1
		bset	d0,(BossFace_ArtReady).l
.return:
		movea.l	(sp)+,a2
		rts
; ===========================================================================
BossFace_Assets:
		dc.l Art_EggmanFace,Ani_EggmanFace,Kospm_EggmanFace+2
		dc.l Art_EggRoboHead,Ani_EggRoboHead,Kospm_EggRoboHead+2
; ===========================================================================

BossFace_Display:
		bsr.w	BossChild_Follow
		moveq	#0,d0
		move.b	BossFace_DesiredFrame(a0),d0
		move.w	d0,obFrame(a0)
		movea.l	BossFace_Animation(a0),a1
		jsr	(AnimateSprite).l
BossFace_Draw:
		move.w	obFrame(a0),d0
		move.b	d0,BossFace_DesiredFrame(a0)
		lea	(DPLC_BossHeads).l,a2
		lea	BossFace_LoadedFrame(a0),a3
		move.w	#ArtTile_EggmanFace*tile_size,d4
		move.l	BossFace_Source(a0),d6
		jsr	(Load_DynamicPLC).l
		bcc.s	BossChild_Draw
		; Keep the complete previous pose when the queue cannot accept all
		; runs. DisplaySprite queues an SST pointer, so the displayed frame
		; must remain valid until Render_Sprites consumes that pointer.
		moveq	#0,d0
		move.b	BossFace_LoadedFrame(a0),d0
		bmi.s	BossChild_Follow.return
		move.w	d0,obFrame(a0)
BossChild_Draw:
		move.b	obStatus(a0),d0
		andi.b	#3,d0
		andi.b	#$FC,obRender(a0)
		or.b	d0,obRender(a0)
		jmp	(DisplaySprite).l
; ---------------------------------------------------------------------------

BossExhaust_Display:
		bsr.s	BossChild_Follow
		lea	Ani_BossExhaust(pc),a1
BossChild_Animate:
		jsr	(AnimateSprite).l
		move.b	obStatus(a0),d0
		andi.b	#3,d0
		andi.b	#$FC,obRender(a0)
		or.b	d0,obRender(a0)
		jmp	(DisplaySprite).l
; ---------------------------------------------------------------------------

BossChild_Follow:
		move.w	BossChild_OffsetX(a0),d0
		btst	#status.npc.x_flip,obStatus(a1)
		beq.s	.x_ready
		neg.w	d0
.x_ready:
		add.w	obX(a1),d0
		move.w	d0,obX(a0)
		move.w	BossChild_OffsetY(a0),d0
		add.w	obY(a1),d0
		move.w	d0,obY(a0)
		move.b	obStatus(a1),obStatus(a0)
.return:	rts
; ===========================================================================

Ani_Eggman:	dc.w .body-Ani_Eggman
.body:		dc.b $F,0,afEnd
		even
Ani_EggmanFace:
		dc.w .normal-Ani_EggmanFace
		dc.w .laugh-Ani_EggmanFace
		dc.w .hurt-Ani_EggmanFace
		dc.w .panic-Ani_EggmanFace
		dc.w .burnt-Ani_EggmanFace
.normal:	dc.b 5,0,1,afEnd
.laugh:		dc.b 4,2,3,afEnd
.hurt:		dc.b $1F,4,0,afEnd
.panic:		dc.b 3,5,0,afEnd
.burnt:		dc.b $F,6,afEnd
		even
; S3&K provides idle, hurt and defeated EggRobo poses. Laugh shares idle;
; the defeated head remains broken through escape. Expression IDs stay shared.
Ani_EggRoboHead:
		dc.w .normal-Ani_EggRoboHead
		dc.w .normal-Ani_EggRoboHead
		dc.w .hurt-Ani_EggRoboHead
		dc.w .defeated-Ani_EggRoboHead
		dc.w .defeated-Ani_EggRoboHead
.normal:	dc.b $F,7,8,afEnd
.hurt:		dc.b $1F,9,afEnd
.defeated:	dc.b $F,10,afEnd
		even
Ani_BossExhaust:
		dc.w .off-Ani_BossExhaust
		dc.w .cruise-Ani_BossExhaust
		dc.w .escape-Ani_BossExhaust
.off:		dc.b $F,4,afEnd
.cruise:	dc.b 3,0,1,afEnd
.escape:	dc.b 2,1,0,2,3,2,3,1,0,afBack,2
		even
