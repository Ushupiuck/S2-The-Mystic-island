; ---------------------------------------------------------------------------
; Object 12 - monitor
; ---------------------------------------------------------------------------

Monitor_BrokenAnim	equ MonitorType_Count
Monitor_BrokenFrame	equ MonitorType_Count+1
Monitor_ContactWidth	equ $1A
Monitor_ContactHeight	equ $F
Monitor_TopOffset	equ $10

Monitor:
		tst.w	Mount_parent(a0)
		beq.s	Monitor_Behavior
		jmp	(PlatformMount_Child).l

; A mounted box reaches the same state handler from its platform's update.
Monitor_Behavior:
		cmpi.b	#2,obRoutine(a0)
		beq.w	Monitor_Active		; intact boxes are the usual update
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	Monitor_Index(pc,d0.w),d1
		jmp	Monitor_Index(pc,d1.w)

; ---------------------------------------------------------------------------
Monitor_Index:	dc.w Monitor_Init-Monitor_Index		; 0
		dc.w Monitor_Active-Monitor_Index		; 2
		dc.w Monitor_Break-Monitor_Index		; 4
		dc.w Monitor_Animate-Monitor_Index		; 6
		dc.w Monitor_Draw-Monitor_Index		; 8

; ---------------------------------------------------------------------------
; A placement or its carrying platform can restore an already-spent box.
; ---------------------------------------------------------------------------
Monitor_RestoreBroken:
		move.b	#8,obRoutine(a0)
		move.b	#Monitor_BrokenFrame,obFrame(a0)
		rts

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
; The broken animation holds two bare-box frames before repeating the base.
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
		cmpi.b	#Monitor_BrokenAnim,d0
		beq.s	.broken
		move.b	#1,obTimeFrame(a0)
		cmpi.b	#Monitor_BlinkFramesEnd-Monitor_BlinkFrames,d1
		blo.s	.blink
		clr.b	obAniFrame(a0)
		moveq	#0,d1
.blink:
		addq.b	#1,d0			; type + 1 is the icon's frame
		and.b	Monitor_BlinkFrames(pc,d1.w),d0
		bra.s	.set_frame
.broken:
		move.b	#2,obTimeFrame(a0)
		moveq	#0,d0
		cmpi.b	#2,d1
		blo.s	.set_frame
		moveq	#Monitor_BrokenFrame,d0
		move.b	#2,obAniFrame(a0)	; hold on the final pose after the two blanks
.set_frame:
		move.b	d0,obFrame(a0)
		addq.b	#1,obAniFrame(a0)
		move.b	obStatus(a0),d0
		andi.b	#3,d0
		andi.b	#$FC,obRender(a0)
		or.b	d0,obRender(a0)

Monitor_Draw:
		out_of_range2	PlatformMount_CullChild
		jmp	(MonitorArt_Draw).l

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
; Detach riders and create the reward before the explosion. A full pool
; still consumes the placement, as does breaking a mounted monitor.
; ---------------------------------------------------------------------------
Monitor_Break:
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
		clr.b	obStatus(a0)
		addq.b	#2,obRoutine(a0)
		clr.b	obColType(a0)
		bsr.w	FindFreeObj
		bne.s	.consume		; no room for either child
		move.l	#MonitorContents,code(a1)
		move.w	obX(a0),obX(a1)
		move.w	obY(a0),obY(a1)
		move.b	obAnim(a0),obAnim(a1)
		move.b	obRender(a0),obRender(a1)
		move.w	obParent(a0),obParent(a1)	; preserve the player who broke the box
		; The first scan proved that every earlier slot is occupied.
		; a1 and d0 still hold its slot and remaining DBF count.
		bsr.w	FindFreeObj.loop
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
		jmp	(MonitorArt_Draw).l
; ---------------------------------------------------------------------------
