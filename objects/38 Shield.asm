; ---------------------------------------------------------------------------
; Object 38 - Regular shield, elemental shields and Insta-Shield (MD CPU)
;
; Handles shield animation, VRAM uploads and the visual effects of Sonic's
; shield abilities. Sonic and Tails can have different shields at once.
; Invincibility stars are handled separately by Object 35.
;
; The two reserved shield object slots also store the art loaded in each
; VRAM bank. Do not clear the entire slot when removing a shield.
; ---------------------------------------------------------------------------
shield_kind = objoff_30		; 0 blue, 1 fire, 2 lightning, 3 bubble, 4 insta
shield_data = objoff_38		; descriptor; the physical cache at $34 is independent
shield_art = objoff_3C		; source chosen once; stage exit keeps its own palette
shield_flash_time = objoff_31
ShieldData_Size = 28

; ===========================================================================
; Create or recreate the shield effect for the player in a2.
; Used when collecting a shield, activating an ability or returning from a
; bonus stage. The shield type is read from the player's status at init.
; Do not clear the whole reserved SST: it also holds VRAM cache information
; and is shared with the points and Game Over effects.
; Returns a3 = shield effect SST.
; ---------------------------------------------------------------------------
Shield_CreateEffect:
		lea	(v_shieldobj2).w,a3
		cmpa.w	#v_player,a2
		bne.s	.slot
		lea	(v_shieldobj).w,a3
.slot:
		cmpi.l	#Shield_WaterFlash,code(a3)
		bne.s	.ready
		movem.l	d0/a0-a2,-(sp)	; a pickup may replace a still-flashing effect
		bsr.w	Shield_RestoreWaterPalette
		movem.l	(sp)+,d0/a0-a2
.ready:
		move.l	#Obj38,code(a3)
		move.b	#0,obRoutine(a3)
		clr.b	obAnim(a3)
		move.b	#-1,obPrevAni(a3)
		clr.w	obTimeFrame(a3)
		clr.b	obFrame(a3)
		move.w	a2,obParent(a3)
		rts

; ===========================================================================
; Initialize the effect from the player's current shield type.
; Select the special-stage art instead of the level art when appropriate.
; ---------------------------------------------------------------------------
Obj38:
Obj38_Init:
		movea.w	obParent(a0),a2
		moveq	#0,d0
		btst	#obStatusSecondary_hasShield,obStatusSecondary(a2)
		beq.s	.insta
		btst	#obStatusSecondary_hasFireShield,obStatusSecondary(a2)
		bne.s	.fire
		btst	#obStatusSecondary_hasLightningShield,obStatusSecondary(a2)
		bne.s	.lightning
		btst	#obStatusSecondary_hasBubbleShield,obStatusSecondary(a2)
		beq.s	.selected
		moveq	#3,d0
		bra.s	.selected
.fire:		moveq	#1,d0
		bra.s	.selected
.lightning:
		moveq	#2,d0
		bra.s	.selected
.insta:		moveq	#4,d0
.selected:
		move.b	d0,shield_kind(a0)
		mulu.w	#ShieldData_Size,d0
		lea	Shield_Data(pc),a1
		adda.w	d0,a1
		move.l	a1,shield_data(a0)
		move.l	(a1),code(a0)
		move.l	4(a1),obMap(a0)
		move.l	12(a1),shield_art(a0)
		cmpi.w	#BonusStage,(v_gamemode).w
		bne.s	.source
		move.l	24(a1),shield_art(a0)
.source:
		move.b	#2,obRoutine(a0)
		move.b	#4,obRender(a0)
		move.w	#$80,obPriority(a0)
		move.w	22(a1),height_pixels(a0)
		cmpi.b	#3,shield_kind(a0)
		bne.s	.update
		cmpi.w	#BonusStage,(v_gamemode).w
		beq.s	.update
		bsr.w	Shield_RefillAir
.update:
		movea.l	code(a0),a1
		jmp	(a1)

; ===========================================================================
; Shield descriptors (ShieldData_Size bytes per entry):
;   +0  update routine       +4  sprite mappings
;   +8  DPLC table          +12  level art
;  +16  animation table    +20  VRAM cache tag bias (word)
;  +22  height and width   +24  special-stage art
; ---------------------------------------------------------------------------
Shield_Data:
		dc.l Shield_Update,Map_obj38,DPLC_Shield,Art_Shield,Ani_obj38
		dc.w PlayerEffects_ShieldFrameBias
		dc.b Map_obj38_height,Map_obj38_width
		dc.l Art_S1SS_Shield
		dc.l Shield_Update,Map_FireShield,DPLC_FireShield,Art_FireShield,Ani_FireShield
		dc.w $10
		dc.b Map_FireShield_height,Map_FireShield_width
		dc.l Art_S1SS_FireShield
		dc.l Shield_Update,Map_LightningShield,DPLC_LightningShield,Art_LightningShield,Ani_LightningShield
		dc.w $30
		dc.b Map_LightningShield_height,Map_LightningShield_width
		dc.l Art_S1SS_LightningShield
		dc.l Shield_Update,Map_BubbleShield,DPLC_BubbleShield,Art_BubbleShield,Ani_BubbleShield
		dc.w $50
		dc.b Map_BubbleShield_height,Map_BubbleShield_width
		dc.l Art_S1SS_BubbleShield
		dc.l Shield_Insta,Map_InstaShield,DPLC_InstaShield,Art_InstaShield,Ani_InstaShield
		dc.w $60
		dc.b Map_InstaShield_height,Map_InstaShield_width
		dc.l Art_S1SS_InstaShield

; ===========================================================================
; Follow the owner and animate the shield. Delete it if the owner dies or
; loses the shield; hide it temporarily while the owner is invincible.
; Fire and lightning shields are destroyed when their owner enters water.
; ---------------------------------------------------------------------------
Obj38_Shield:
Shield_Update:
		movea.w	obParent(a0),a2
		tst.l	code(a2)
		beq.w	Obj38_Delete
		cmpi.b	#6,obRoutine(a2)
		bhs.w	Obj38_Delete
		btst	#obStatusSecondary_hasShield,obStatusSecondary(a2)
		beq.w	Obj38_Delete
		btst	#obStatusSecondary_isInvincible,obStatusSecondary(a2)
		bne.w	Obj38_Delete.return		; hide the shield, but keep the effect alive
		move.b	shield_kind(a0),d0
		subq.b	#1,d0
		cmpi.b	#1,d0			; only fire/lightning dissolve underwater
		bhi.s	.follow
		btst	#status.player.underwater,obStatus(a2)
		bne.w	Shield_Dissolve
.follow:
		bsr.w	Shield_Follow
		cmpi.b	#2,shield_kind(a0)
		bne.s	.animate
		tst.b	obAnim(a0)
		beq.s	.animate
		bsr.w	Shield_CreateSparks
		clr.b	obAnim(a0)
.animate:
		movea.l	shield_data(a0),a1
		movea.l	16(a1),a1
		jsr	(AnimateSprite).l
		move.w	#$80,obPriority(a0)
		cmpi.b	#1,shield_kind(a0)
		bne.s	.lightning
		cmpi.b	#$F,obFrame(a0)
		blo.s	.draw
		bra.s	.behind
.lightning:
		cmpi.b	#2,shield_kind(a0)
		bne.s	.draw
		cmpi.b	#$E,obFrame(a0)
		blo.s	.draw
.behind:
		move.w	#$200,obPriority(a0)
.draw:
		bsr.w	Shield_LoadArt
		bcs.s	Obj38_Delete.return		; retry a full DMA queue before drawing
		jmp	(DisplaySprite).l

; ===========================================================================
; Animate Sonic's Insta-Shield until its last frame, then mark the ability
; as used. It cannot be used again until Sonic lands.
; ---------------------------------------------------------------------------
Shield_Insta:
		movea.w	obParent(a0),a2
		tst.l	code(a2)
		beq.s	Obj38_Delete
		cmpi.b	#4,obRoutine(a2)
		bhs.s	Obj38_Delete
		cmpi.b	#1,double_jump_flag(a2)
		bne.s	Obj38_Delete
		move.b	obStatusSecondary(a2),d0
		andi.b	#PlayerShield_AllMask|obStatusSecondary_isInvincible_mask,d0
		bne.s	Obj38_Delete
		bsr.s	Shield_Follow
		lea	(Ani_InstaShield).l,a1
		jsr	(AnimateSprite).l
		cmpi.b	#7,obFrame(a0)
		blo.s	.draw
		move.b	#2,double_jump_flag(a2)	; one use until the next landing
		bra.s	Obj38_Delete
.draw:
		bsr.w	Shield_LoadArt
		bcs.s	Obj38_Delete.return
		jmp	(DisplaySprite).l

; ===========================================================================
; Remove this player's shield effect; the other player's effect is separate.
; Only clear the code pointer. These reserved SSTs must retain the VRAM
; bank cache, including any Game Over art reservation stored there.
; ---------------------------------------------------------------------------
Obj38_Delete:
		clr.l	code(a0)
.return:	rts

; ===========================================================================
; Follow the player's current position and facing direction.
; Moving platforms and other transport objects have already moved the player
; in ExecuteObjects, so the shield uses the final position for this frame.
; ---------------------------------------------------------------------------
Shield_Follow:
		move.w	obX(a2),obX(a0)
		move.w	obY(a2),obY(a0)
		cmpi.b	#1,shield_kind(a0)
		bne.s	.facing
		tst.b	obAnim(a0)
		bne.s	Shield_SelectBank		; fire dash keeps its launch orientation
.facing:
		move.b	obStatus(a2),obStatus(a0)
		andi.b	#1,obStatus(a0)
; ---------------------------------------------------------------------------
; Select a VRAM bank for this player's shield. Tails uses the auxiliary
; bank. Sonic also uses it while Tails is invincible, leaving the primary
; bank available for the shared invincibility star art.
; ---------------------------------------------------------------------------
Shield_SelectBank:
		move.w	#make_art_tile(ArtTile_Shield_2,0,0),obGfx(a0)
		cmpa.w	#v_player,a2
		bne.s	.priority
		btst	#obStatusSecondary_isInvincible,(v_player2+obStatusSecondary).w
		bne.s	.priority
		move.w	#make_art_tile(ArtTile_Shield,0,0),obGfx(a0)
.priority:
		tst.w	obGfx(a2)
		bpl.s	.return
		ori.w	#high_priority,obGfx(a0)
.return:	rts

; ===========================================================================
; Stream the current shield frame using the common S3&K DPLC loader.
; The cache tag identifies both the shield type and animation frame. It is
; stored for each physical VRAM bank, not for the player wearing the shield.
; If invincibility stars or another shield replaced the art, upload it again
; even if the animation frame has not changed. Reserve enough DMA entries
; for the lightning sparks and frame together when changing shield types.
; ---------------------------------------------------------------------------
Shield_LoadArt:
		movea.l	shield_data(a0),a1
		moveq	#0,d0
		move.b	obFrame(a0),d0
		move.w	d0,d2
		add.w	20(a1),d2
		move.w	obGfx(a0),d4
		lsl.w	#5,d4				; convert tile index to byte address; discard attribute bits
		lea	(v_shieldobj+effect_loaded_frame).w,a3
		cmpi.w	#ArtTile_Shield*tile_size,d4
		beq.s	.cache
		lea	(v_shieldobj2+effect_loaded_frame).w,a3
.cache:
		cmpi.b	#PlayerEffects_GameOverLoaded,(a3)
		beq.w	Load_DynamicPLC.full_return	; no frame has been pushed onto the stack yet
		cmp.b	(a3),d2
		beq.s	.return
		movea.l	8(a1),a2
		move.l	shield_art(a0),d6
		tst.b	shield_kind(a0)
		bne.s	.elemental
		addq.w	#PlayerEffects_ShieldFrameBias,d0
.elemental:
		move.w	d2,-(sp)
		cmpi.b	#2,shield_kind(a0)
		bne.s	.load
		cmpi.b	#$30,(a3)
		blo.s	.sparks
		cmpi.b	#$47,(a3)
		bls.s	.load			; sparks survive all ordinary lightning poses
.sparks:
		move.w	d0,-(sp)
		add.w	d0,d0
		movea.l	a2,a1
		adda.w	(a2,d0.w),a1
		move.w	(a1),d1
		addq.w	#1,d1
		mulu.w	#DMAEntry.len*2,d1
		add.w	(VDP_Command_Buffer_Slot).w,d1
		cmpi.w	#VDP_Command_Buffer_Slot,d1
		bhi.s	.full
		move.l	d6,d1
		addi.l	#Art_LightningShield_Sparks-Art_LightningShield,d1
		move.w	d4,d2
		addi.w	#27*tile_size,d2
		moveq	#5*tile_size/2,d3
		jsr	(QueueDMATransfer).l
		move.w	(sp)+,d0
.load:
		jsr	(Load_DynamicPLC.uncached).l
		move.w	(sp)+,d0
		bcs.s	.return
		move.b	d0,(a3)
.return:	rts
.full:
		addq.w	#4,sp
		bra.w	Load_DynamicPLC.full_return

; ===========================================================================
; Refill the air supply and reset the drowning countdown of the player in a2.
; Sonic also needs the normal music restored if the drowning theme is playing.
; ---------------------------------------------------------------------------
Shield_RefillAir:
		cmpa.w	#v_player,a2
		beq.w	ResumeMusic
		move.b	#30,air_left(a2)
		clr.b	(v_tailsbubbles+objoff_36).w
		rts

; ===========================================================================
; Destroy a fire or lightning shield when its owner enters water.
; Fire becomes an explosion effect; lightning briefly flashes the water palette.
; ---------------------------------------------------------------------------
Shield_Dissolve:
		andi.b	#~PlayerShield_AllMask&$FF,obStatusSecondary(a2)
		cmpi.b	#2,shield_kind(a0)
		beq.s	.flash
		move.w	obX(a2),obX(a0)
		move.w	obY(a2),obY(a0)
		move.l	#Map_Explosion,obMap(a0)
		move.w	#make_art_tile(ArtTile_Explosion,0,0),obGfx(a0)
		move.w	#$280,obPriority(a0)
		move.b	#1,obFrame(a0)
		move.b	#3,obTimeFrame(a0)
		move.l	#Shield_FireDissipate,code(a0)
		rts
.flash:
		; Save the current underwater palette before replacing it with white.
		; If either shield is already flashing, leave that effect in charge of
		; restoring the original colors instead of saving the white palette.
		cmpi.l	#Shield_WaterFlash,(v_shieldobj+code).w
		beq.w	Obj38_Delete
		cmpi.l	#Shield_WaterFlash,(v_shieldobj2+code).w
		beq.w	Obj38_Delete
		lea	(v_palette_water).w,a1
		lea	(v_palette_water_fading).w,a2
		moveq	#palette_size/4-1,d0
.copy:
		move.l	(a1),(a2)+
		move.l	#$0EEE0EEE,(a1)+
		dbf	d0,.copy
		clr.w	(v_palette_water_line_3).w
		move.b	#3,shield_flash_time(a0)
		move.l	#Shield_WaterFlash,code(a0)
		rts
Shield_WaterFlash:
		subq.b	#1,shield_flash_time(a0)
		bpl.w	Obj38_Delete.return
		bsr.s	Shield_RestoreWaterPalette
		bra.w	Obj38_Delete
Shield_RestoreWaterPalette:
		lea	(v_palette_water_fading).w,a1
		lea	(v_palette_water).w,a2
		moveq	#palette_size/4-1,d0
.copy:
		move.l	(a1)+,(a2)+
		dbf	d0,.copy
		rts

Shield_FireDissipate:
		subq.b	#1,obTimeFrame(a0)
		bpl.s	.draw
		move.b	#3,obTimeFrame(a0)
		addq.b	#1,obFrame(a0)
		cmpi.b	#5,obFrame(a0)
		beq.w	Obj38_Delete
.draw:
		jmp	(DisplaySprite).l

; Sparks use the last five tiles of the owner's current 32-tile bank. They
; vanish when that bank is borrowed by invincibility or another shield kind.
Shield_CreateSparks:
		lea	.velocities(pc),a4
		moveq	#3,d5
.loop:
		jsr	(FindFreeObj).l
		bne.s	.return
		move.l	#Shield_Spark,code(a1)
		move.l	#Map_LightningShield,obMap(a1)
		move.w	obX(a0),obX(a1)
		move.w	obY(a0),obY(a1)
		move.l	obX(a1),S1SS_ring_x(a1)
		move.l	obY(a1),S1SS_ring_y(a1)
		move.w	obParent(a0),obParent(a1)
		move.b	#4,obRender(a1)
		move.w	#$80,obPriority(a1)
		move.b	#8,obActWid(a1)
		move.b	#8,height_pixels(a1)
		move.b	#1,obAnim(a1)
		move.b	#-1,obPrevAni(a1)
		move.l	(a4)+,obVelX(a1)
		dbf	d5,.loop
.return:	rts
.velocities:
		dc.w -$200,-$200,$200,-$200,-$200,$200,$200,$200
Shield_Spark:
		movea.w	obParent(a0),a2
		tst.l	code(a2)
		jeq	DeleteObject
		move.b	obStatusSecondary(a2),d0
		andi.b	#$23,d0
		cmpi.b	#$21,d0
		jne	DeleteObject
		cmpi.b	#4,obRoutine(a2)
		jhs	DeleteObject
		bsr.w	Shield_SelectBank
		move.w	obGfx(a0),d0
		andi.w	#$7FF,d0
		lea	(v_shieldobj+effect_loaded_frame).w,a3
		cmpi.w	#ArtTile_Shield,d0
		beq.s	.bank
		lea	(v_shieldobj2+effect_loaded_frame).w,a3
.bank:
		cmpi.b	#$30,(a3)
		blo.s	.return
		cmpi.b	#$47,(a3)
		bhi.s	.return			; a deferred upload must not draw another kind's pixels
		cmpi.l	#BonusPlayer,code(a2)
		bne.s	.level
		move.l	S1SS_ring_x(a0),obX(a0)
		move.l	S1SS_ring_y(a0),obY(a0)
		jsr	(ObjectMove).l
		move.l	obX(a0),S1SS_ring_x(a0)
		move.l	obY(a0),S1SS_ring_y(a0)
		jsr	(S1SS_ProjectRing).l
		move.b	(v_ssangle).l,d0
		jsr	(CalcSine).l
		muls.w	#$18,d0
		muls.w	#$18,d1
		asr.l	#8,d0
		asr.l	#8,d1
		add.w	d0,obVelX(a0)
		add.w	d1,obVelY(a0)
		bra.s	.animate
.level:
		jsr	(ObjectMove).l
		addi.w	#$18,obVelY(a0)
.animate:
		lea	(Ani_LightningShield).l,a1
		jsr	(AnimateSprite).l
		tst.b	obRoutine(a0)
		jne	DeleteObject
		jmp	(DisplaySprite).l
.return:	rts

; ===========================================================================
; Regular shield animation: delay, frame sequence and end command.
; ---------------------------------------------------------------------------
Ani_obj38:
		dc.w .shield-Ani_obj38
.shield:	dc.b 1, 1, 0, 2, 0, 3, 0, afEnd	; delay, six frame indices, end command
		even

; ===========================================================================
; Test whether Sonic's Insta-Shield is currently active.
; Returns carry set if Sonic is unshielded and the Insta-Shield is active.
; Does not grant timed invincibility or modify either player's status.
; Direct-contact hazards use this same check.
; ---------------------------------------------------------------------------
Player_InstaShieldActive:
		tst.b	character_id(a0)
		bne.s	.no
		cmpi.b	#1,double_jump_flag(a0)
		bne.s	.no
		move.b	obStatusSecondary(a0),d0
		andi.b	#PlayerShield_AllMask|obStatusSecondary_isInvincible_mask,d0
		bne.s	.no
		ori.b	#1,ccr
		rts
.no:
		andi.b	#$FE,ccr
		rts

; ===========================================================================
; Deflect harmful projectiles marked as shield-reactive within the 48x48
; shield area. Ordinary enemies and unmarked hazards use normal collision.
; Scan the collision response list, or the object pool if the list overflowed,
; just as Touch_Dense does.
; ---------------------------------------------------------------------------
Shield_TouchProjectiles:
		btst	#obStatusSecondary_hasShield,obStatusSecondary(a0)
		beq.w	.return
		lea	(Collision_response_list).l,a4
		move.w	(a4)+,d6
		beq.w	.return
		bpl.s	.list
		lea	(v_lvlobjspace).w,a4
		move.w	#Collision_response_capacity-1,d6
.dense:
		movea.l	a4,a1
		lea	object_size(a4),a4
		bsr.s	.test
		dbf	d6,.dense
		rts
.list:
		movea.w	(a4)+,a1
		bsr.s	.test
		subq.w	#2,d6
		bne.s	.list
.return:	rts
.test:
		tst.l	code(a1)
		beq.s	.return
		btst	#3,shield_reaction(a1)
		beq.s	.return
		btst	#obRender.multi_sprite,obRender(a1)
		beq.s	.hitbox
		btst	#obRender.static_mappings,obRender(a1)
		beq.s	.return			; full composites overlay the collision bytes
.hitbox:
		moveq	#0,d0
		move.b	obColType(a1),d0
		move.w	d0,d1
		andi.b	#$C0,d1
		cmpi.b	#$80,d1
		bne.s	.return
		andi.w	#$3F,d0
		beq.s	.return
		add.w	d0,d0
		lea	(Touch_Sizes-2).l,a2
		adda.w	d0,a2
		moveq	#0,d0
		move.b	(a2)+,d0
		addi.w	#24,d0
		move.w	obX(a1),d1
		add.w	d0,d1
		sub.w	obX(a0),d1
		add.w	d0,d0
		cmp.w	d0,d1
		bhs.s	.return
		moveq	#0,d0
		move.b	(a2),d0
		addi.w	#24,d0
		move.w	obY(a1),d1
		add.w	d0,d1
		sub.w	obY(a0),d1
		add.w	d0,d0
		cmp.w	d0,d1
		bhs.s	.return
Shield_DeflectProjectile:
		movem.l	d6/a4,-(sp)
		move.w	obX(a1),d1
		sub.w	obX(a0),d1
		move.w	obY(a1),d2
		sub.w	obY(a0),d2
		jsr	(CalcAngle).l
		jsr	(CalcSine).l
		; (signed sine * $800) >> 8 is exactly sine * 8.
		; Only the low word is stored; no multiply or sign-extension needed.
		lsl.w	#3,d1
		move.w	d1,obVelX(a1)
		lsl.w	#3,d0
		move.w	d0,obVelY(a1)
		clr.b	obColType(a1)
		movem.l	(sp)+,d6/a4
		rts

		include "mappings/sprite/Insta-Shield animation.asm"
		include "mappings/sprite/Fire Shield animation.asm"
		include "mappings/sprite/Lightning Shield animation.asm"
		include "mappings/sprite/Bubble Shield animation.asm"
