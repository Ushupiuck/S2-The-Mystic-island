; ---------------------------------------------------------------------------
; Optional Obj17/18 payloads (MD CPU). Placement metadata, never subtype bits.
; 0 none; 1-16 switch channels; 17-20 spring pairs RR/RY/YR/YY;
; 21 three S1 spikes; 22-31 monitor types 0-9. 32-63 reserved.
; The body owns movement/lifetime. Children retain ordinary code pointers for
; touch-response identity; their manager entry only checks ownership. The body
; invokes their behavior once after positioning, independent of SST order.
; ---------------------------------------------------------------------------
PlatformMount_settings =	obWidth		; byte: unused collision radius on Obj17/18
PlatformMount_head =		obAngle		; word: unused angle on Obj18 only
PlatformMount_count =		obAniFrame	; byte: number of mounted children
PlatformMount_standing =	obAnim		; byte: riders supported by payloads
PlatformMount_flags =		obPrevAni	; byte: bit 0 state loaded, bit 1 monitor used
; Separate child SST. The four handlers leave obAngle unused. Keep the
; two links beyond the monitor's icon/collector and the spikes' push state.
Mount_kind =			obAngle		; word: 0 spring, 1 spikes, 2 monitor, 3 button
Mount_parent =			objoff_44	; word: owning Obj18
Mount_next =			objoff_46	; word: only a right spring has a sibling
PlatformMount_FirstMonitor =	22
PlatformMount_Count =		PlatformMount_FirstMonitor+MonitorType_Count

; Mode 1 has already removed the flip bits. Only platform constructors
; interpret nonzero metadata as a mount. Preserve the reply cursor in a2.
PlatformMount_ApplyReply:
		move.l	code(a1),d2
		cmpi.l	#SwingingPtfm,d2
		beq.s	.platform
		cmpi.l	#Obj18,d2
		beq.s	.platform
		cmpi.l	#SwingingPtfm_ArtTerrain0,d2
		blo.s	.return
		cmpi.l	#SwingingPtfm_ArtEnd,d2
		bhs.s	.return
.platform:
		move.b	d1,PlatformMount_settings(a1)
.return:	rts

; Manager entry, local X and Y relative to the physical top. Allocate the
; left spring first. The right one links back to it and mirrors the X offset.
PlatformMount_Types:
		dc.l	PlatformMount_Child
		dc.w	-16,-8			; spring
		dc.l	Spikes
		dc.w	0,-16			; spikes
		dc.l	PlatformMount_Child
		dc.w	0,-15			; monitor
		dc.l	SMZ_Button
		dc.w	0,-5			; button
PlatformMount_TypeCount = (*-PlatformMount_Types)/8
PlatformMount_Behaviors:
		dc.l	Springs_MountedBehavior,Spikes_Behavior,Monitor_Carried,SMZ_Button_Behavior
	if (*-PlatformMount_Behaviors)<>PlatformMount_TypeCount*4
		fatal "Mount handlers and geometry must have the same number of entries"
	endif

; a0 body, a1 child -> Z if owned, a2 points to the validated X/Y pair.
PlatformMount_CheckChild:
		move.w	a0,d0
		cmp.w	Mount_parent(a1),d0
		bne.s	.return
		move.w	Mount_kind(a1),d0
		cmpi.w	#PlatformMount_TypeCount,d0
		bhs.s	.invalid
		lsl.w	#3,d0
		lea	PlatformMount_Types(pc,d0.w),a2
		move.l	(a2)+,d0
		cmp.l	code(a1),d0
		rts
.invalid:
		moveq	#1,d0
.return:	rts

; Child's ordinary manager entry. Real behavior is parent-driven exactly once.
PlatformMount_Child:
		movea.w	Mount_parent(a0),a1
		cmpi.l	#Plat_Top,code(a1)
		beq.s	.member
		cmpi.l	#Plat_FallingIntangible,code(a1)
		beq.s	.member
		cmpi.l	#Platform_SuspendedBody,code(a1)
		bne.w	PlatformMount_DeleteChild
.member:
		move.w	a0,d0
		cmp.w	PlatformMount_head(a1),d0
		beq.s	PlatformMount_CheckChild.return
		movea.w	PlatformMount_head(a1),a2
		move.w	a2,d1
		beq.w	PlatformMount_DeleteChild
		move.w	a1,d1
		cmp.w	Mount_parent(a2),d1
		bne.w	PlatformMount_DeleteChild
		cmp.w	Mount_next(a2),d0
		beq.s	PlatformMount_CheckChild.return
		bra.w	PlatformMount_DeleteChild

; Supported objects branch here only when their ordinary cull would unload.
PlatformMount_CullChild:
		tst.w	Mount_parent(a0)
		beq.s	.unload
		jmp	(DisplaySprite).l
.unload:
		jmp	(UnloadObject).l

; a0 body -> real placement handle in d0 (the suspension owns placed swings).
PlatformMount_Handle:
		move.w	respawn_addr(a0),d0
		bne.s	.return
		cmpi.l	#Platform_SuspendedBody,code(a0)	; ordinary SSTs store the cull width here
		bne.s	.return
		tst.w	Plat_parent(a0)
		beq.s	.return
		movea.w	Plat_parent(a0),a1
		cmpi.l	#SwingingPtfm,code(a1)
		bne.s	.return
		move.w	respawn_addr(a1),d0
.return:
		tst.w	d0
		rts

PlatformMount_Update:
		move.b	PlatformMount_settings(a0),d0
		beq.s	.inactive
		cmpi.b	#PlatformMount_Count,d0
		blo.s	.active
.inactive:
		rts
.active:
		move.l	d7,-(sp)
		btst	#1,Plat_flags(a0)
		beq.s	.live
		bsr.w	PlatformMount_Delete
		clr.b	PlatformMount_settings(a0)
		bra.w	.return
.live:
		moveq	#1,d6
		cmpi.b	#PlatformMount_FirstMonitor,d0
		blo.s	.reusable
		; Only monitors have persistent mount state on the sub-CPU.
		tst.b	PlatformMount_flags(a0)
		bne.s	.count
		bset	#0,PlatformMount_flags(a0)
		bsr.s	PlatformMount_Handle
		beq.s	.count
		jsr	(Object_RespawnRead).l
		andi.b	#2,d0
		or.b	d0,PlatformMount_flags(a0)
		bra.s	.count
.reusable:
		subi.b	#17,d0
		cmpi.b	#3,d0
		bhi.s	.count
		moveq	#2,d6
.count:
		cmp.b	PlatformMount_count(a0),d6
		bls.s	.update
		bsr.w	PlatformMount_Spawn
		bcc.s	.count
.update:
		clr.b	PlatformMount_standing(a0)
		movea.w	PlatformMount_head(a0),a1
		moveq	#1,d7
.loop:
		move.w	a1,d0
		beq.w	.return
		bsr.w	PlatformMount_CheckChild
		bne.w	.lost
		move.w	(a2)+,d0
		move.w	(a2),d1
		move.w	Mount_next(a1),-(sp)
		beq.s	.position
		neg.w	d0			; right spring
.position:
		movem.l	d7/a0,-(sp)
		movea.l	a0,a2
		movea.l	a1,a0
		move.w	obX(a0),d4
		move.w	obY(a0),d5
		move.l	obX(a2),obX(a0)
		add.w	d0,obX(a0)
		move.l	obY(a2),obY(a0)
		moveq	#0,d0
		move.b	obHeight(a2),d0
		sub.w	d0,d1
		add.w	d1,obY(a0)
		sub.w	obX(a0),d4		; shared carry takes old minus new
		sub.w	obY(a0),d5
		lea	(v_player).w,a1
		moveq	#3,d6
		bsr.w	PlatformMount_Rider
		lea	(v_player2).w,a1
		moveq	#4,d6
		bsr.w	PlatformMount_Rider
		clr.l	obVelX(a0)		; both velocities
		move.w	Mount_kind(a0),d0
		cmpi.w	#1,d0
		bne.s	.run
		move.w	obX(a0),spikes_base_x_pos(a0)
		move.w	obY(a0),spikes_base_y_pos(a0)
.run:
		lsl.w	#2,d0
		lea	PlatformMount_Behaviors(pc),a1
		movea.l	(a1,d0.w),a1
		jsr	(a1)
		movea.l	a0,a2
		movem.l	(sp)+,d7/a0
		movea.l	a2,a1
		jsr	(Touch_RegisterEarlierObject).l
		move.b	obStatus(a2),d0
		andi.b	#$18,d0
		or.b	d0,PlatformMount_standing(a0)
		cmpi.w	#2,Mount_kind(a2)
		bne.s	.next
		btst	#1,PlatformMount_flags(a0)
		bne.s	.next
		cmpi.b	#6,obRoutine(a2)
		blo.s	.next
		bset	#1,PlatformMount_flags(a0)
		bsr.w	PlatformMount_Handle
		beq.s	.next
		jsr	(Object_RespawnMountConsume).l
.next:
		movea.w	(sp)+,a1
		dbf	d7,.loop
.return:
		move.l	(sp)+,d7
		rts
.lost:
		; Do not follow a reused SST's next pointer. Its surviving sibling retires
		; through the reciprocal-membership check; allocation retries next update.
		clr.w	PlatformMount_head(a0)
		clr.b	PlatformMount_count(a0)
		move.l	(sp)+,d7
		rts

; Transport players standing on the payload, not just those on the base body.
PlatformMount_Rider:
		btst	d6,obStatus(a0)
		beq.s	.return
		jsr	(ObjectOwnsRider).l
		bne.s	.return
		sub.w	d4,obX(a1)
		move.w	d4,d2
		move.w	obY(a1),d0
		sub.w	d5,d0
		jmp	(Object_MoveRiderXY).l
.return:
		rts

PlatformMount_Spawn:
		jsr	(FindFreeObj).l
		bne.w	.full
		moveq	#0,d0
		move.b	PlatformMount_settings(a0),d0
		moveq	#3,d2			; button
		subq.w	#1,d0
		cmpi.w	#16,d0
		blo.s	.recipe
		subi.w	#16,d0
		cmpi.w	#4,d0
		bhs.s	.spikes
		moveq	#0,d2
		tst.b	PlatformMount_count(a0)
		bne.s	.colour
		lsr.w	#1,d0
.colour:
		andi.w	#1,d0
		add.w	d0,d0
		bra.s	.recipe
.spikes:
		subq.w	#4,d0
		bne.s	.monitor
		moveq	#1,d2
		move.w	#$80,d0
		bra.s	.recipe
.monitor:
		subq.w	#1,d0
		moveq	#2,d2
.recipe:
		move.w	d0,obSubtype(a1)
		move.w	d2,Mount_kind(a1)
		lsl.w	#3,d2
		lea	PlatformMount_Types(pc),a2
		move.l	(a2,d2.w),code(a1)
		move.w	a0,Mount_parent(a1)
		move.w	PlatformMount_head(a0),Mount_next(a1)
		move.w	a1,PlatformMount_head(a0)
		addq.b	#1,PlatformMount_count(a0)
.return:
		andi.b	#$FE,ccr
		rts
.full:
		ori.b	#1,ccr
		rts

PlatformMount_Delete:
		move.l	d7,-(sp)
		movea.w	PlatformMount_head(a0),a1
		clr.w	PlatformMount_head(a0)
		clr.b	PlatformMount_count(a0)
		clr.b	PlatformMount_standing(a0)
		moveq	#1,d7
.loop:
		move.w	a1,d0
		beq.s	.return
		bsr.w	PlatformMount_CheckChild
		bne.s	.return
		move.w	Mount_next(a1),-(sp)
		movem.l	d7/a0,-(sp)
		movea.l	a1,a0
		bsr.s	PlatformMount_DeleteChild
		movem.l	(sp)+,d7/a0
		movea.w	(sp)+,a1
		dbf	d7,.loop
.return:
		move.l	(sp)+,d7
		rts

; a0 child. Retiring a held momentary button must also release its channel.
PlatformMount_DeleteChild:
		cmpi.w	#3,Mount_kind(a0)
		bne.s	.release
		cmpi.l	#SMZ_Button,code(a0)
		bne.s	.release
		tst.b	obFrame(a0)
		beq.s	.release
		clr.b	obFrame(a0)
		btst	#0,obSubtype(a0)
		bne.s	.release		; toggle buttons never increment the hold count
		moveq	#$F,d0
		and.w	obSubtype(a0),d0
		lea	(f_switch_count).w,a1
		subq.b	#1,(a1,d0.w)
		bne.s	.release
		lea	(f_switch).w,a1
		btst	#Switch_latched_bit,(a1,d0.w)
		bne.s	.release
		bclr	#Switch_active_bit,(a1,d0.w)

.release:
		jsr	(ReleaseObjectRiders).l
		cmpi.w	#2,Mount_kind(a0)	; springs share the monitor's manager entry
		beq.w	Monitor_Retire
		jmp	(DeleteQueuedObject).l