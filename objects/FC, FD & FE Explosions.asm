; ---------------------------------------------------------------------------
; Object FC - explosion from a destroyed enemy or monitor
; ---------------------------------------------------------------------------

Explosion:
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	ExItem_Index(pc,d0.w),d1
		jmp	ExItem_Index(pc,d1.w)
; ===========================================================================
ExItem_Index:	dc.w ExItem_Animal-ExItem_Index
		dc.w ExItem_Main-ExItem_Index
		dc.w ExItem_Animate-ExItem_Index
; ===========================================================================

ExItem_Animal:	; Routine 0
		addq.b	#2,obRoutine(a0)
		bsr.w	FindFreeObj
		bne.s	ExItem_Main
		move.l	#Flicky,code(a1) ; load animal object
		move.w	obX(a0),obX(a1)
		move.w	obY(a0),obY(a1)
		move.w	enemy_combo(a0),enemy_combo(a1)	; Shared with Touch_KillEnemy & Animals for the chain hit bonus
		move.w	points_parent(a0),points_parent(a1)	; carry the attacking player's bank selection

ExItem_Main:	; Routine 2
		addq.b	#2,obRoutine(a0)
		move.w	#make_art_tile(ArtTile_Explosion,0,0),obGfx(a0)
		move.b	#7,obTimeFrame(a0)
ExItem_Setup:
		move.l	#Map_Explosion,obMap(a0)
		move.b	#Map_Explosion_height,height_pixels(a0)
		move.b	#4,obRender(a0)
		move.w	#$80,obPriority(a0)
		clr.b	obColType(a0)
		move.b	#sprite_bound($C,Map_Explosion_width),obActWid(a0)
		clr.b	obFrame(a0)
		move.w	#SndID_Explosion,d0
		jsr	(PlaySound_Special).l	; play breaking enemy sound

ExItem_Animate:	; Routine 4 (2 for ExplosionBomb)
		subq.b	#1,obTimeFrame(a0) ; subtract 1 from frame duration
		bpl.s	.display
		move.b	#7,obTimeFrame(a0) ; set frame duration to 7 frames
		addq.b	#1,obFrame(a0)	; next frame
		cmpi.b	#5,obFrame(a0)	; is the final frame (05) displayed?
		beq.w	DeleteObject	; if yes, branch
.display:	bra.w	DisplaySprite
; ===========================================================================
; ---------------------------------------------------------------------------
; Object FD - explosion from a destroyed boss, bomb or cannonball
; ---------------------------------------------------------------------------

FieryExplosion:
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	ExBom_Index(pc,d0.w),d1
		jmp	ExBom_Index(pc,d1.w)
; ===========================================================================
ExBom_Index:	dc.w ExBom_Main-ExBom_Index
		dc.w ExItem_Animate-ExBom_Index
; ===========================================================================

ExBom_Main:	; Routine 0
		addq.b	#2,obRoutine(a0)
		move.l	#Map_FExplosion,obMap(a0)
		move.b	#Map_FExplosion_height,height_pixels(a0)
		move.w	#make_art_tile(ArtTile_Explosion,0,0),obGfx(a0)
		move.b	#4,obRender(a0)
		move.w	#$80,obPriority(a0)
		clr.b	obColType(a0)
		move.b	#sprite_bound($C,Map_FExplosion_width),obActWid(a0)
		move.b	#7,obTimeFrame(a0)
		clr.b	obFrame(a0)
		move.w	#SndID_BossExplosion,d0
		jmp	(PlaySound_Special).l	; play exploding bomb sound
; ===========================================================================
; ---------------------------------------------------------------------------
; Object FE - BallHog's bomb explosion (From the Sonic 1 prototype)
; ---------------------------------------------------------------------------

GroundExplosion:
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	MDis_Index(pc,d0.w),d1
		jmp	MDis_Index(pc,d1.w)
; ===========================================================================
MDis_Index:	dc.w MDis_Main-MDis_Index
		dc.w MDis_Animate-MDis_Index
; ===========================================================================

MDis_Main:	; Routine 0
		addq.b	#2,obRoutine(a0)
		move.l	#Map_GExplosion,obMap(a0)
		move.b	#Map_GExplosion_height,height_pixels(a0)
		move.w	#make_art_tile(ArtTile_Ground_Explosion,0,0),obGfx(a0)
		move.b	#4,obRender(a0)
		move.w	#$80,obPriority(a0)
		clr.b	obColType(a0)
		move.b	#sprite_bound($C,Map_GExplosion_width),obActWid(a0)
		move.b	#7,obTimeFrame(a0)
		clr.b	obFrame(a0)
		move.w	#SndID_BossExplosion,d0
		jsr	(PlaySound_Special).l		 ; play sound

MDis_Animate:	; Routine 2
		subq.b	#1,obTimeFrame(a0) ; subtract 1 from frame duration
		bpl.s	.display
		move.b	#7,obTimeFrame(a0) ; set frame duration to 9 frames
		addq.b	#1,obFrame(a0)	; next frame
		cmpi.b	#4,obFrame(a0)	; has animation completed?
		beq.w	DeleteObject	; if yes, branch
.display:	bra.w	DisplaySprite
; ===========================================================================
; ---------------------------------------------------------------------------
; Shared burst controller, adapted from S3&K's Obj_CreateBossExplosion.
; The parent owns its defeat/release state. Controllers follow that state
; and handle allocation, cadence and either scattered or timed positions.
BossBurst_Started = objoff_4C	; parent only: bit 0 = controller started, bit 7 = burst created
BossBurst_Count = objoff_2E	; controller: counter; large bursts use bit 7 = continuous
BossBurst_RangeX = objoff_2F	; byte: power-of-two half-width
BossBurst_RangeY = objoff_30	; byte: power-of-two half-height
BossBurst_ParentState = objoff_31	; byte: parent's exploding phase
BossBurst_Timer = objoff_32	; byte: burst countdown
BossBurst_ParentRoutine = objoff_33	; byte: parent's main routine
BossBurst_ParentCode = objoff_34	; long: expected parent code
BossBurst_Parent = objoff_38	; long: parent SST
BossBurst_StartFrame = objoff_3C	; word: game update when the parent broke
BossBurst_Script = objoff_3E	; long: next timed burst record
BossBurst_Effect = objoff_42	; long: scripted explosion initializer
BossBurst_PhaseOffset = objoff_46	; word: boss-specific phase byte, zero for other emitters

; ---------------------------------------------------------------------------
; Boss profiles give count, X/Y half-ranges, defeat phase and its SST offset.
; Wall emitters only copy the four spread bytes and follow the main routine.
BossExplosion_Parameters:
BossExplosion_Parameters_GHZ:	dc.b $80,$20,$20,BGHZ_Explode
				dc.w BGHZ_Phase
BossExplosion_Parameters_EHZ:	dc.b $80,$20,$20,6
				dc.w EHZBoss_phase
BossExplosion_Parameters_Mecha:	dc.b $80,$20,$20,MS_Defeat
				dc.w MS_phase
BossExplosion_Parameters_WallLarge:	dc.b $80,$80,$80,0
BossExplosion_Parameters_WallSmall:	dc.b $80,$80,$80,0
BossExplosion_Parameters_End:
BossExplosion_GHZ = BossExplosion_Parameters_GHZ-BossExplosion_Parameters
BossExplosion_EHZ = BossExplosion_Parameters_EHZ-BossExplosion_Parameters
BossExplosion_Mecha = BossExplosion_Parameters_Mecha-BossExplosion_Parameters
BossExplosion_WallLarge = BossExplosion_Parameters_WallLarge-BossExplosion_Parameters
BossExplosion_WallSmall = BossExplosion_Parameters_WallSmall-BossExplosion_Parameters
; ---------------------------------------------------------------------------

BossExplosion_Start:	; a0 = boss, d0.w = parameter offset
		tst.b	BossBurst_Started(a0)
		bne.s	.return
		lea	BossExplosion_Parameters(pc,d0.w),a2
		move.l	#BossExplosion_Controller,d1
		bsr.s	BossExplosion_NewController
		bne.s	.return
		move.l	(a2)+,BossBurst_Count(a1)
		move.w	(a2),BossBurst_PhaseOffset(a1)
.return:
		rts

BossExplosion_StartCapsule:	; a0 = switch, d0.w = press frame
		tst.b	BossBurst_Started(a0)
		bne.s	.return
		move.w	d0,d2
		move.l	#BossExplosion_CapsuleController,d1
		bsr.s	BossExplosion_NewController
		bne.s	.return
		move.w	d2,BossBurst_StartFrame(a1)
		move.b	#$20,BossBurst_RangeX(a1)
		move.b	#$10,BossBurst_RangeY(a1)
.return:
		rts

; a0 = parent, d0.w = start frame, a2 = effect pointer then timed records.
; Increasing [frame, signed X, signed Y] records end with frame $FF.
BossExplosion_StartPattern:
		tst.b	BossBurst_Started(a0)
		bne.s	.return
		move.w	d0,d2
		move.l	#BossExplosion_PatternController,d1
		bsr.s	BossExplosion_NewController
		bne.s	.return
		move.w	d2,BossBurst_StartFrame(a1)
		move.l	(a2)+,BossBurst_Effect(a1)
		move.l	a2,BossBurst_Script(a1)
.return:
		rts

BossExplosion_NewController:
		jsr	(FindFreeObj).l
		bne.s	.return
		move.l	d1,code(a1)
		bsr.s	BossExplosion_BindParent
		move.b	#1,BossBurst_Started(a0)
		moveq	#0,d0
.return:
		rts

; a0 = parent, a1 = allocated wall emitter, a2 = four-byte parameters.
BossExplosion_InitController:
		move.l	(a2),BossBurst_Count(a1)
BossExplosion_BindParent:
		move.b	obRoutine(a0),BossBurst_ParentRoutine(a1)
		move.l	code(a0),BossBurst_ParentCode(a1)
		move.l	a0,BossBurst_Parent(a1)
		rts
BossExplosion_CapsuleController:
		moveq	#2,d3
		bra.s	BossExplosion_FollowParent
BossExplosion_PatternController:
		moveq	#3,d3
		bra.s	BossExplosion_FollowParent
BossExplosion_Controller:
		moveq	#0,d3			; large: bit 7 of the count means continuous
		bra.s	BossExplosion_FollowParent
BossExplosion_NormalController:
		moveq	#1,d3			; ordinary: $80 counts down to 127 bursts
BossExplosion_FollowParent:
		movea.l	BossBurst_Parent(a0),a1
		move.l	code(a1),d0
		cmp.l	BossBurst_ParentCode(a0),d0
		bne.w	BossExplosion_Delete
		move.b	obRoutine(a1),d0
		cmp.b	BossBurst_ParentRoutine(a0),d0
		bne.w	BossExplosion_ParentRoutineChanged
		move.w	BossBurst_PhaseOffset(a0),d0
		beq.s	.position		; capsule, generator and wall have no boss phase
		move.b	(a1,d0.w),d0
		cmp.b	BossBurst_ParentState(a0),d0
		bne.w	BossExplosion_Delete
.position:
		move.w	obX(a1),obX(a0)
		move.w	obY(a1),obY(a0)
		btst	#1,d3
		bne.w	BossExplosion_CustomTick
		subq.b	#1,BossBurst_Timer(a0)
		bmi.s	.emit
		rts
.emit:
		tst.b	d3
		bne.s	.finite
		tst.b	BossBurst_Count(a0)
		bmi.s	.spawn
.finite:
		subq.b	#1,BossBurst_Count(a0)
		beq.w	BossExplosion_Delete
.spawn:
		move.b	#2,BossBurst_Timer(a0)
		bsr.w	BossExplosion_AllocateBurst
		bne.s	BossExplosion_Scatter.return
		move.l	#BossExplosion,code(a1)
		move.w	#make_art_tile(ArtTile_BossExplosion,0,1),obGfx(a1)
		tst.b	d3
		beq.s	BossExplosion_Scatter
		move.l	#BossExplosion_Small,code(a1)
BossExplosion_Scatter:
		jsr	(RandomNumber).l
		moveq	#0,d1
		move.b	BossBurst_RangeX(a0),d1
		move.w	d1,d2
		add.w	d2,d2
		subq.w	#1,d2
		and.w	d2,d0
		sub.w	d1,d0
		add.w	d0,obX(a1)
		swap	d0			; independent Y bits, rather than another slice of X
		moveq	#0,d1
		move.b	BossBurst_RangeY(a0),d1
		move.w	d1,d2
		add.w	d2,d2
		subq.w	#1,d2
		and.w	d2,d0
		sub.w	d1,d0
		add.w	d0,obY(a1)
		; GHZ's foreground-plane waterfall covers the ship and its bursts.
		cmpi.l	#Obj3D,BossBurst_ParentCode(a0)
		bne.s	.return
		bclr	#7,obGfx(a1)		; low VDP priority, like the parent pod
		; Keep the earlier sprite tier: bursts still draw over Eggman.
.return:
		rts
BossExplosion_AllocateBurst:
		jsr	(FindFreeObj).l
		bne.s	.return
		movea.l	BossBurst_Parent(a0),a2
		bset	#7,BossBurst_Started(a2)
		move.w	obX(a0),obX(a1)
		move.w	obY(a0),obY(a1)
		moveq	#0,d0
.return:
		rts

BossExplosion_CustomTick:
		move.w	(Timer_frames).w,d0
		sub.w	BossBurst_StartFrame(a0),d0
		btst	#0,d3
		bne.s	BossExplosion_PatternTick
		tst.w	d0				; the press frame has no burst
		beq.s	BossExplosion_CapsuleScatter.return
BossExplosion_CapsuleScatter:
		moveq	#7,d0
		and.b	(Vint_runcount+3).w,d0
		bne.s	.return
		addi.w	#16,obY(a0)			; remain below the capsule switch
		bsr.s	BossExplosion_AllocateBurst
		bne.s	.return
		move.l	#FieryExplosion,code(a1)
		bra.w	BossExplosion_Scatter
.return:
		rts

BossExplosion_PatternTick:
		movea.l	BossBurst_Script(a0),a3
.next:
		moveq	#0,d1
		move.b	(a3)+,d1
		cmpi.b	#$FF,d1
		beq.w	BossExplosion_Delete
		cmp.w	d0,d1
		bhi.s	.return
		beq.s	.emit
		addq.w	#2,a3				; skip records missed while the pool was full
		move.l	a3,BossBurst_Script(a0)
		bra.s	.next
.emit:
		lea	2(a3),a2
		move.l	a2,BossBurst_Script(a0)
		bsr.s	BossExplosion_AllocateBurst
		bne.s	.return
		move.l	BossBurst_Effect(a0),code(a1)
		move.b	(a3)+,d0
		ext.w	d0
		add.w	d0,obX(a1)
		move.b	(a3),d0
		ext.w	d0
		add.w	d0,obY(a1)
.return:
		rts

; If the capsule ran earlier this update, its final VBlank can coincide
; with animal release. Use the switch position before the release drop.
BossExplosion_ParentRoutineChanged:
		cmpi.b	#2,d3
		bne.w	BossExplosion_Delete
		cmpi.b	#8,d0
		bne.w	BossExplosion_Delete
		move.w	(Timer_frames).w,d0
		sub.w	BossBurst_StartFrame(a0),d0
		cmpi.w	#Pri_BurstDuration,d0
		bne.w	BossExplosion_Delete
		move.w	obX(a1),obX(a0)
		move.w	obY(a1),d0
		subi.w	#Pri_ReleaseDrop,d0
		move.w	d0,obY(a0)
		pea	BossExplosion_Delete(pc)
		bra.w	BossExplosion_CapsuleScatter

; ---------------------------------------------------------------------------
; DEZ3's advancing mixed explosion wall. Load plcid_ExplosionWall and let it
; finish before creating an SST with code = BossExplosion_Wall. No act starts
; it yet. The level owns the art lifetime; the normal bank replaces ship art.
; ---------------------------------------------------------------------------

BossExplosion_Wall:
		tst.b	obRoutine(a0)
		bne.w	.move
		; Reserve all four emitters before starting; full/fragmented pools retry.
		lea	(v_lvlobjspace).w,a1
		moveq	#BossExplosion_WallEmitterCount-1,d1
.find_slot:
		cmpa.w	#v_lvlobjend,a1
		bhs.s	.return
		tst.l	code(a1)
		bne.s	.next_slot
		dbf	d1,.next_slot
		bra.s	.ready
.next_slot:
		lea	object_size(a1),a1
		bra.s	.find_slot
.ready:
		move.b	#2,obRoutine(a0)
		move.w	(Camera_X_pos).w,d0
		subi.w	#$80,d0
		move.w	d0,obX(a0)
		move.w	(Camera_Y_pos).w,d0
		addi.w	#$80,d0
		move.w	d0,obY(a0)
		lea	BossExplosion_WallEmitters(pc),a3
		moveq	#BossExplosion_WallEmitterCount-1,d6
.make_emitter:
		move.w	(a3)+,d0
		lea	BossExplosion_Parameters(pc),a2
		adda.w	d0,a2
		jsr	(FindFreeObj).l
		move.l	(a3)+,code(a1)
		bsr.w	BossExplosion_InitController
		dbf	d6,.make_emitter
.return:
		rts
.move:
		addq.w	#2,obX(a0)
		move.w	obX(a0),d0
		sub.w	(Camera_X_pos).w,d0
		cmpi.w	#$80,d0
		ble.s	.return
		bra.w	BossExplosion_Delete	; emitters stop; existing visuals finish normally
; ---------------------------------------------------------------------------
; Parameter offset, controller. Original DEZ3 profiles $16/$18, twice each.
BossExplosion_WallEmitters:
		dc.w BossExplosion_WallLarge
		dc.l BossExplosion_Controller
		dc.w BossExplosion_WallLarge
		dc.l BossExplosion_Controller
		dc.w BossExplosion_WallSmall
		dc.l BossExplosion_NormalController
		dc.w BossExplosion_WallSmall
		dc.l BossExplosion_NormalController
BossExplosion_WallEmitters_End:
BossExplosion_WallEmitterCount = (BossExplosion_WallEmitters_End-BossExplosion_WallEmitters)/6
; ---------------------------------------------------------------------------
; Normal, animal-free wall burst. Shares the ordinary explosion initializer
; and animation; S3&K's short first frame and high-priority flag are retained.
BossExplosion_Small:
		tst.b	obRoutine(a0)
		bne.w	ExItem_Animate
		move.b	#2,obRoutine(a0)
		move.w	#make_art_tile(ArtTile_ExplosionWall_Small,0,1),obGfx(a0)
		move.b	#3,obTimeFrame(a0)
		bra.w	ExItem_Setup
; ---------------------------------------------------------------------------
; Shared S2 fiery art; emitter supplies obGfx, including plane priority.
; Ordinary bombs and enemy explosions keep their own initializer.
; Fit its seven frames into S3&K's 21-tick effect lifetime: 2,2,3,3,3,4,4.
; ---------------------------------------------------------------------------

BossExplosion:
		tst.b	obRoutine(a0)
		bne.s	.animate
		move.b	#2,obRoutine(a0)
		move.l	#Map_BossExplosion,obMap(a0)
		move.b	#Map_BossExplosion_height,height_pixels(a0)
		move.b	#Map_BossExplosion_width,width_pixels(a0)
		move.b	#4,obRender(a0)
		clr.b	obColType(a0)
		move.b	BossExplosion_Delays(pc),obTimeFrame(a0)
		clr.b	obFrame(a0)
		move.w	#SndID_BossExplosion,d0
		jsr	(PlaySound).l
		jmp	(DisplaySprite).l
.animate:
		subq.b	#1,obTimeFrame(a0)
		bpl.s	.display
		addq.b	#1,obFrame(a0)
		moveq	#0,d0
		move.b	obFrame(a0),d0
		cmpi.w	#BossExplosion_Delays_End-BossExplosion_Delays,d0
		bhs.s	BossExplosion_Delete
		lea	BossExplosion_Delays(pc),a1
		move.b	(a1,d0.w),obTimeFrame(a0)
.display:
		jmp	(DisplaySprite).l

BossExplosion_Delete:
		jmp	(DeleteObject).l
; ---------------------------------------------------------------------------
BossExplosion_Delays:	dc.b 1,1,2,2,2,3,3
BossExplosion_Delays_End:
		even
