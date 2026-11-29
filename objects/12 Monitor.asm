; ---------------------------------------------------------------------------
; Object 12 - monitor, broken shell and floating reward
; ---------------------------------------------------------------------------

Monitor_BrokenAnim	equ MonitorType_Count
Monitor_BrokenFrame	equ MonitorType_Count+1
Monitor_ContactWidth	equ $1A
Monitor_ContactHeight	equ $F
Monitor_TopOffset	equ $10

; Breaking the box gives its unused collision fields to a second draw header.
; The header has its own coordinates, flip and tile base. Its code long is
; only a draw-queue liveness check. $28-$2A stay zero so the shell has no
; hitbox or riders. Collector and mount data begin after the icon velocity.
Monitor_Icon		equ obColType		; $28-$3F, ordinary sprite header
Monitor_IconLive		equ Monitor_Icon+code+3
Monitor_IconStamp	equ Monitor_Icon+obXSub	; last update (icon X has no fraction)
Monitor_IconVelY	equ objoff_40
Monitor_IconHold		equ ob2ndRout		; reuse the falling flag after break

; ---------------------------------------------------------------------------
; Carriers validate the child's code pointer. A wheel runs this entry from
; the manager, while a platform positions its child before calling it.
; ---------------------------------------------------------------------------
Monitor_Carried:
		move.b	obRoutine(a0),d0
		subq.b	#2,d0			; 0 = init, 2 = intact
		beq.w	Monitor_Active
		bcs.s	Monitor_Init
		subq.b	#4,d0			; 4 = break, 6 = animate, 8 = shell
		beq.w	Monitor_Broken
		bcs.w	Monitor_Break
		bra.w	Monitor_DrawShell

; ---------------------------------------------------------------------------
; A placement or its carrying platform can restore an already-spent box.
; ---------------------------------------------------------------------------
Monitor_RestoreBroken:
		move.b	#8,obRoutine(a0)
		move.b	#Monitor_BrokenFrame,obFrame(a0)
		cmpi.l	#Monitor_Active,code(a0)
		bne.s	.return
		move.l	#Monitor_DrawShell,code(a0)
.return:	rts

; ---------------------------------------------------------------------------
; Standalone boxes use direct callbacks after initialization.
; ---------------------------------------------------------------------------
Monitor:
		move.l	#Monitor_Active,code(a0)
Monitor_Init:
		addq.b	#2,obRoutine(a0)
		move.w	#$0E0E,obHeight(a0)	; height and width
		move.l	#Map_Obj26,obMap(a0)
		move.b	#Map_Obj26_height,height_pixels(a0)
		move.w	#make_art_tile(ArtTile_Monitor,0,0),obGfx(a0)
		bsr.w	Object_PathPriority
		move.b	#4,obRender(a0)
		move.w	#v_player,obParent(a0)	; default collector for scripted/debug breaks
		move.w	#$180,obPriority(a0)
		move.b	#sprite_bound($F,Map_Obj26_width),obActWid(a0)
		move.w	respawn_addr(a0),d0
		beq.s	.mount
		jsr	(Object_RespawnRead).l
		btst	#0,d0
		bne.s	Monitor_RestoreBroken
.mount:
		tst.w	Mount_parent(a0)
		beq.s	.live
		movea.w	Mount_parent(a0),a2
		btst	#1,PlatformMount_flags(a2)
		bne.s	Monitor_RestoreBroken
.live:
		move.b	#$46,obColType(a0)
		moveq	#$F,d0
		and.b	obSubtype+1(a0),d0
		cmpi.b	#MonitorType_Count,d0
		blo.s	.type_ready
		moveq	#MonitorType_Eggman,d0
.type_ready:
		move.b	d0,obAnim(a0)

; ---------------------------------------------------------------------------
; An underside hit sets the falling flag. Resolve floor contact before
; checking the two players against the box at its new position.
; ---------------------------------------------------------------------------
Monitor_Active:
		tst.b	ob2ndRout(a0)
		beq.s	Monitor_Solid
		bsr.w	ObjectMoveAndFall
		jsr	(ObjHitFloor).l
		bpl.s	Monitor_Solid
		add.w	d1,obY(a0)
		clr.w	obVelY(a0)
		clr.b	ob2ndRout(a0)

Monitor_Solid:
		; Each contact prepares its own inputs after any primary-player response.
		lea	(v_player).w,a1
		moveq	#status.player.on_object,d6
		bsr.w	Monitor_SolidCharacter
		lea	(v_player2).w,a1
		moveq	#status.sidekick.on_object,d6
		bsr.w	Monitor_SolidCharacter

; ---------------------------------------------------------------------------
; All intact kinds blink at the same cadence, using their own icon frame.
; ---------------------------------------------------------------------------
Monitor_Animate:
		move.b	obAnim(a0),d0
		cmp.b	obPrevAni(a0),d0
		beq.s	.tick
		move.b	d0,obPrevAni(a0)
		clr.w	obTimeFrame(a0)		; timer and animation index
.tick:
		subq.b	#1,obTimeFrame(a0)
		bpl.s	Monitor_Draw
		moveq	#0,d1
		move.b	obAniFrame(a0),d1
		move.b	#1,obTimeFrame(a0)
		cmpi.b	#Monitor_BlinkFramesEnd-Monitor_BlinkFrames,d1
		blo.s	.blink
		clr.b	obAniFrame(a0)
		moveq	#0,d1
.blink:
		addq.b	#1,d0			; type + 1 is the icon's frame
		and.b	Monitor_BlinkFrames(pc,d1.w),d0
		move.b	d0,obFrame(a0)
		addq.b	#1,obAniFrame(a0)
		move.b	obStatus(a0),d0
		andi.b	#3,d0
		andi.b	#$FC,obRender(a0)
		or.b	d0,obRender(a0)

Monitor_Draw:
		out_of_range2	Monitor_Cull
		jmp	(MonitorArt_Draw).l

; Both bare and broken frames use resident tiles in every mapping table.
Monitor_DrawShell:
		out_of_range2	Monitor_Cull
		bra.w	DisplaySprite

Monitor_Cull:
		tst.b	Monitor_IconLive(a0)
		beq.w	PlatformMount_CullChild
		tst.w	Mount_parent(a0)
		bne.w	DisplaySprite
		rts				; keep the reward alive until it expires

Monitor_BlinkFrames:
		dc.b 0,$FF,$FF,0,$FF,$FF	; bare, icon, icon, repeated
Monitor_BlinkFramesEnd:
		even

; ---------------------------------------------------------------------------
; a1 is the actor and d6 selects that actor's rider bit. Initialize only the
; geometry the selected solid routine reads.
; ---------------------------------------------------------------------------
Monitor_SolidCharacter:
		tst.l	code(a1)
		beq.s	.return
		move.b	obSubtype(a0),d0
		btst	#4,d0			; Object_FilterPath, high byte
		beq.s	.matching
		bsr.w	Object_MatchesPath.filtered
		bne.w	ReleaseObjectRider
.matching:
		btst	d6,obStatus(a0)
		beq.s	.contact
		; A retained monitor must not snap a former rider back onto its top.
		; Both sides of the standing relationship must still name each other.
		btst	#status.player.on_object,obStatus(a1)
		beq.s	.stale
		; The standing handler uses the top offset and previous X for carry.
		moveq	#Monitor_ContactWidth,d1
		moveq	#Monitor_TopOffset,d3
		move.w	obX(a0),d4
		moveq	#0,d0
		move.b	standonobject(a1),d0
		mulu.w	#object_size,d0
		addi.w	#v_objspace,d0
		move.w	a0,d5
		cmp.w	d5,d0
		beq.w	SolidObject_Always_SingleCharacter
.stale:		bclr	d6,obStatus(a0)
.contact:	cmpi.b	#AniIDSonAni_Roll,obAnim(a1)
		beq.s	.return
		; Charging stays solid. A released roll breaks through TouchResponse.
		moveq	#Monitor_ContactWidth,d1
		moveq	#Monitor_ContactHeight,d2
		bra.w	SolidObject_cont
.return:	rts

; ---------------------------------------------------------------------------
; Detach riders and initialize the in-slot reward. The explosion is optional
; when the pool is full. Either kind of placement records the break.
; ---------------------------------------------------------------------------
Monitor_Break:
		cmpi.l	#Monitor_Break,code(a0)
		bne.s	.carried
		move.l	#Monitor_Broken,code(a0)
.carried:
		move.b	obStatus(a0),d0
		move.b	d0,d1
		andi.b	#$28,d0
		beq.s	.partner
		andi.b	#$D7,(v_player+obStatus).w
		bset	#status.player.in_air,(v_player+obStatus).w
.partner:
		andi.b	#$50,d1
		beq.s	.spawn
		andi.b	#$D7,(v_player2+obStatus).w
		bset	#status.player.in_air,(v_player2+obStatus).w
.spawn:
		addq.b	#2,obRoutine(a0)
		bsr.w	Monitor_InitIcon
		bsr.w	FindFreeObj
		bne.s	.consume
		move.l	#Explosion,code(a1)
		addq.b	#2,obRoutine(a1)
		move.w	obX(a0),obX(a1)
		move.w	obY(a0),obY(a1)
.consume:
		move.w	respawn_addr(a0),d0
		beq.s	.no_state
		jsr	(Object_RespawnConsume).l
.no_state:
		move.b	#Monitor_BrokenAnim,obAnim(a0)
		move.b	#6,obTimeFrame(a0)	; the next six frames show the bare box
		jsr	(MonitorArt_Draw).l
		bra.w	Monitor_UpdateIcon

; ---------------------------------------------------------------------------
; The shell can move with its carrier. The icon starts at the break position.
; ---------------------------------------------------------------------------
Monitor_InitIcon:
		move.l	#1,Monitor_Icon+code(a0)	; live display header, no box collision
		move.l	#($180<<16)|make_art_tile(ArtTile_Monitor,0,0),Monitor_Icon+obPriority(a0)
		move.w	#(Map_Obj26_height<<8)|8,Monitor_Icon+height_pixels(a0)
		move.w	obX(a0),Monitor_Icon+obX(a0)
		move.w	obY(a0),Monitor_Icon+obY(a0)
		clr.w	Monitor_Icon+obYSub(a0)
		clr.b	Monitor_IconHold(a0)
		move.b	obRender(a0),d0
		ori.b	#$24,d0			; foreground coordinates and one mapping piece
		move.b	d0,Monitor_Icon+obRender(a0)
		move.w	#-$300,d1
		btst	#obRender.y_flip,d0
		beq.s	.velocity
		moveq	#0,d1			; flipped boxes award on the break frame
.velocity:
		move.w	d1,Monitor_IconVelY(a0)
		moveq	#0,d0
		move.b	obAnim(a0),d0
		addq.b	#1,d0
		move.b	d0,Monitor_Icon+obFrame(a0)
		lea	(Map_Obj26).l,a1
		add.w	d0,d0
		adda.w	(a1,d0.w),a1
		addq.w	#2,a1
		move.l	a1,Monitor_Icon+obMap(a0)	; fallback before the cache is selected
		rts

; ---------------------------------------------------------------------------
; Show the bare box for six frames, then draw its settled shell directly.
; The icon keeps updating at the break position in both cases.
; ---------------------------------------------------------------------------
Monitor_Broken:
		tst.b	obTimeFrame(a0)
		bmi.s	Monitor_ShellAndIcon	; a carried shell has already settled
		subq.b	#1,obTimeFrame(a0)
		bmi.s	.settle
		clr.b	obFrame(a0)
		andi.b	#$FC,obRender(a0)	; the shell loses its flips at the first blank
		bra.s	Monitor_ShellAndIcon
.settle:
		move.b	#Monitor_BrokenFrame,obFrame(a0)
		cmpi.l	#Monitor_Broken,code(a0)
		bne.s	Monitor_ShellAndIcon
		move.l	#Monitor_ShellAndIcon,code(a0)

Monitor_ShellAndIcon:
		bsr.w	Monitor_DrawShell
Monitor_UpdateIcon:
		move.w	(Timer_frames).w,Monitor_IconStamp(a0)
		tst.b	Monitor_IconHold(a0)
		bne.s	.hold
		move.w	Monitor_IconVelY(a0),d0
		bpl.s	.award
		ext.l	d0			; add 8.8 velocity to a 16.16 position
		lsl.l	#8,d0
		add.l	d0,Monitor_Icon+obY(a0)
		addi.w	#$18,Monitor_IconVelY(a0)
		bra.s	.draw
.hold:
		subq.b	#1,Monitor_IconHold(a0)
		bne.s	.draw
		clr.b	Monitor_IconLive(a0)
		move.b	#8,obRoutine(a0)	; the shell has finished animating
		cmpi.l	#Monitor_ShellAndIcon,code(a0)
		bne.s	.return
		move.l	#Monitor_DrawShell,code(a0)
.return:	rts
.award:
		move.b	#30,Monitor_IconHold(a0)
		movea.w	obParent(a0),a1
		moveq	#0,d0
		move.b	Monitor_Icon+obFrame(a0),d0
		subq.w	#1,d0			; frame 0 is the bare box
		add.w	d0,d0
		move.w	Monitor_Rewards(pc,d0.w),d0
		jsr	Monitor_Rewards(pc,d0.w)
.draw:
		lea	Monitor_Icon(a0),a0	; queue the embedded draw record
		jsr	(MonitorArt_DrawContents).l
		lea	-Monitor_Icon(a0),a0	; the object manager still owns the box SST
		rts

; ---------------------------------------------------------------------------
; A carrier can leave while a reward is rising. Retire the shell and let the
; same SST finish the reward. An already queued shell reads an empty mapping.
; ---------------------------------------------------------------------------
Monitor_Retire:
		tst.b	Monitor_IconLive(a0)
		beq.w	DeleteObject
		clr.w	Mount_parent(a0)
		clr.w	respawn_addr(a0)	; the carrier releases the placement
		clr.b	obFrame(a0)
		move.l	#Map_MonitorRetired,obMap(a0)
		move.l	#Monitor_Retired,code(a0)
		rts

Monitor_Retired:
		move.w	(Timer_frames).w,d0
		cmp.w	Monitor_IconStamp(a0),d0
		beq.s	.return			; a former owner may already have updated it
		bsr.w	Monitor_UpdateIcon
		tst.b	Monitor_IconLive(a0)
		beq.w	DeleteObject
.return:	rts

Map_MonitorRetired:
		dc.w	2,0

; ---------------------------------------------------------------------------
; Select the reward once using the icon's type. The state callbacks above
; manage its ascent and hold independently of the effect.
; ---------------------------------------------------------------------------
Monitor_Rewards:
		dc.w Monitor_Eggman-Monitor_Rewards	; Eggman
		dc.w Monitor_Rings-Monitor_Rewards
		dc.w Monitor_Shield-Monitor_Rewards		; regular shield
		dc.w Monitor_ReservedElemental-Monitor_Rewards	; water: reserved
		dc.w Monitor_ReservedElemental-Monitor_Rewards	; fire: reserved
		dc.w Monitor_ReservedElemental-Monitor_Rewards	; electric: reserved
		dc.w Monitor_Shoes-Monitor_Rewards
		dc.w Monitor_Invincibility-Monitor_Rewards
		dc.w Monitor_SonicLife-Monitor_Rewards	; Sonic portrait, two lives
		dc.w Monitor_TailsLife-Monitor_Rewards	; Tails portrait, one life

; Elemental-shield art/types are prepared; their abilities are separate work.
; Reserved types have no reward until that implementation, never Eggman damage.
Monitor_ReservedElemental:
		rts

; ---------------------------------------------------------------------------

Monitor_Eggman:
		; The reward object is in a0; a1 is its collector. Keep the icon SST
		; intact while the normal damage path handles that character's rings,
		; shield, invincibility and death. The caller still draws the icon.
		tst.l	code(a1)
		beq.s	.return
		cmpi.b	#4,obRoutine(a1)
		bhs.s	.return
		move.l	a0,-(sp)
		lea	Monitor_Icon(a0),a0
		exg	a0,a1			; collector in a0, icon serves as the damage source
		jsr	(Touch_Hurt).l
		movea.l	(sp)+,a0		; restore the reward object for DisplaySprite
.return:	rts
; ---------------------------------------------------------------------------

Monitor_SonicLife:	; two lives
		addq.b	#2,(v_lives).w
		addq.b	#2,(f_lifecount).w
		move.w	#MusID_DoubleLife,d0
		jmp	(PlaySound).l
; ---------------------------------------------------------------------------

Monitor_TailsLife:	; one life
		addq.b	#1,(v_lives).w
		addq.b	#1,(f_lifecount).w
		move.w	#MusID_ExtraLife,d0
		jmp	(PlaySound).l
; ---------------------------------------------------------------------------

Monitor_Rings:
		move.w	(v_rings).w,d0
		addi.w	#10,d0
		cmpi.w	#999,d0
		bls.s	.count_ready
		move.w	#999,d0
.count_ready:
		move.w	d0,(v_rings).w	; publish only the capped value, including across VBlank
		ori.b	#1,(f_ringcount).w
		cmpi.w	#100,d0
		bcs.s	.sound
		bset	#1,(v_lifecount).w
		beq.w	Monitor_SonicLife
		cmpi.w	#200,d0
		bcs.s	.sound
		bset	#2,(v_lifecount).w
		beq.w	Monitor_SonicLife

.sound:
		move.w	#SndID_Ring,d0
		jmp	(PlaySound).l
; ---------------------------------------------------------------------------

; Give both live players speed shoes, then change the shared tempo once.
; ---------------------------------------------------------------------------
Monitor_Shoes:
		movea.l	a1,a2
		bsr.w	Monitor_GiveShoes
		bsr.w	Monitor_GetPartner
		beq.s	.sound
		bsr.w	Monitor_GiveShoes
.sound:
		moveq	#8,d0
		jmp	(ChangeMusicTempo).l

; ---------------------------------------------------------------------------
; Grant speed shoes to the player in a2 without retriggering the audio.
; ---------------------------------------------------------------------------
Monitor_GiveShoes:
		bset	#obStatusSecondary_hasSpeedShoes,obStatusSecondary(a2)
		move.w	#20*60,shoetime(a2)
		jmp	(Player_UpdateSpeed).l
; ---------------------------------------------------------------------------
; Give both live players their own shield state and effect object.
; ---------------------------------------------------------------------------
Monitor_Shield:
		movea.l	a1,a2
		bsr.w	Monitor_GiveShield
		bsr.w	Monitor_GetPartner
		beq.s	.sound
		bsr.w	Monitor_GiveShield
.sound:
		move.w	#SndID_Shield,d0
		jmp	(PlaySound).l

; ---------------------------------------------------------------------------
; Apply a shield to one player. Pickup sharing calls this once per live
; player; damage/death clear only the affected player's shield status.
; ---------------------------------------------------------------------------
Monitor_GiveShield:
		bset	#obStatusSecondary_hasShield,obStatusSecondary(a2)
		lea	(v_shieldobj2).w,a3
		cmpa.w	#v_player,a2
		bne.s	.slot_ready
		lea	(v_shieldobj).w,a3
.slot_ready:
		move.l	#Obj38,code(a3)
		clr.b	obRoutine(a3)
		clr.b	obAnim(a3)
		clr.w	obTimeFrame(a3)		; timer and animation index
		move.w	a2,obParent(a3)
		rts
; ---------------------------------------------------------------------------
; a1 is the collector; return the other player in a2, Z clear if live.
; ---------------------------------------------------------------------------
Monitor_GetPartner:
		lea	(v_player).w,a2
		cmpa.w	#v_player,a1
		bne.s	.check
		lea	(v_player2).w,a2
.check:
		tst.l	code(a2)
		beq.s	.return
		cmpi.b	#6,obRoutine(a2)
		blo.s	.return
		moveq	#0,d0
.return:	rts
; ---------------------------------------------------------------------------
; Give both live players invincibility and refresh their stars. Request the
; music once when the current scene permits it.
; ---------------------------------------------------------------------------
Monitor_Invincibility:
		tst.b	(Super_Sonic_flag).w	; is Sonic super?
		bne.s	.return			; if yes, branch
		bset	#obStatusSecondary_isInvincible,obStatusSecondary(a1)	; give invincibility status
		move.w	#20*60,invtime(a1)	; 20 seconds
		bsr.w	Monitor_GetPartner	; either player's pickup also covers the live partner
		beq.s	.shared_ready
		bset	#obStatusSecondary_isInvincible,obStatusSecondary(a2)
		move.w	#20*60,invtime(a2)
.shared_ready:
		tst.b	(f_lockscreen).w	; keep the boss track
		bne.s	.stars
		cmpi.w	#12,(v_air).w		; keep the drowning warning
		bls.s	.stars
		move.w	#MusID_Invincible,d0
		jsr	(PlayMusic).l
.stars:
		lea	(v_starsobj).w,a2
		move.l	#Obj35,code(a2)
		clr.b	invincibility_flags(a2)	; refresh primary and partner trails on a fresh pickup
.return:	rts
; ---------------------------------------------------------------------------
