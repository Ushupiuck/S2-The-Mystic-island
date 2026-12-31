; ===========================================================================
; Rings: ordinary placements, scattered rings and their shared pickup sparkle.
; code holds the current state; item touch installs the collection entry once.
; ===========================================================================
Ring:
		move.l	#Ring_Animate,code(a0)
		move.l	#Map_Ring,obMap(a0)
		move.b	#Map_Ring_height,height_pixels(a0)
		move.w	#make_art_tile(ArtTile_Ring,0,0),obGfx(a0)
		cmpi.w	#BonusStage,(v_gamemode).w
		bne.s	.level
		move.w	#make_art_tile(ArtTile_SS_Rings,1,0),obGfx(a0)
		move.l	#Map_S1SSMagneticRing,obMap(a0)	; stage sparkles follow the four ring tiles
.level:
		move.b	#4,obRender(a0)
		move.w	#$100,obPriority(a0)
		move.b	#$47,obColType(a0)
		move.b	#sprite_bound(8,Map_Ring_width),obActWid(a0)
Ring_Animate:
		jmp	(MarkObjGone).l
; ---------------------------------------------------------------------------
LostRing_Collect:
		; The moving body uses the single-mapping fast path; its pickup
		; restores the ordinary four sparkle frames before changing state.
		move.l	#Map_Ring,obMap(a0)
		bclr	#obRender.static_mappings,obRender(a0)
		move.w	#make_art_tile(ArtTile_Ring,0,0),obGfx(a0)
		jsr	(Object_PathPriority).l
Ring_Collect:
		move.w	attracted_ring_record(a0),d0
		beq.s	.ready
		movea.w	d0,a2
		move.w	#-1,(a2)			; reservation becomes permanent consumption
		clr.w	attracted_ring_record(a0)
.ready:
		move.l	#Ring_Sparkle,code(a0)
		clr.b	obColType(a0)
		move.w	#$80,obPriority(a0)
		move.w	#1,obFrame(a0)
		move.b	#5,obTimeFrame(a0)
		bsr.s	CollectRing
		jmp	(DisplaySprite).l
; Four frames, six updates each, followed by the original terminal display.
; A dedicated timer avoids interpreting an animation script for every pickup.
Ring_Sparkle:
		subq.b	#1,obTimeFrame(a0)
		jpl	(DisplaySprite).l
		move.b	#5,obTimeFrame(a0)
		cmpi.w	#4,obFrame(a0)
		beq.s	.finish
		addq.w	#1,obFrame(a0)
		jmp	(DisplaySprite).l
.finish:
		move.l	#DeleteObject,code(a0)
		jmp	(DisplaySprite).l
; ---------------------------------------------------------------------------
CollectRing:
		move.w	#SndID_Ring,d0
		cmpi.w	#999,(v_rings).w
		bhs.s	.playsound
		addq.w	#1,(v_rings).w
		ori.b	#1,(f_ringcount).w
		cmpi.w	#100,(v_rings).w
		bcs.s	.playsound
		bset	#1,(v_lifecount).w
		beq.s	+
		cmpi.w	#200,(v_rings).w
		bcs.s	.playsound
		bset	#2,(v_lifecount).w
		bne.s	.playsound
+
		addq.b	#1,(v_lives).w
		addq.b	#1,(f_lifecount).w
		move.w	#MusID_ExtraLife,d0

.playsound:
		jmp	(PlaySound_Special).l
; End of function CollectRing

; ---------------------------------------------------------------------------
; Lost rings have independent lifetimes; neither timer aliases subpixel motion.
obDelayAni	= objoff_2E
lost_ring_floor_distance = objoff_30
lost_ring_floor_frame = objoff_32

lost_ring_priority = $180
LostRings:
		move.w	(v_rings).w,d5
		jeq	(DeleteObject).l	; no phantom spill when the count is zero
		cmpi.w	#32,d5
		blo.s	.count
		moveq	#32,d5
.count:
		movea.l	a0,a1
		bsr.w	LostRing_Init
		lea	LostRing_Velocities(pc),a2
		move.l	(a2)+,obVelX(a0)
		subq.w	#1,d5
		beq.s	.done
		subq.w	#1,d5
		; Reuse the initialized owner's display header for the rest of
		; the spill. Copy only the integer coordinates into free slots.
		movem.l	(a0),d0-d3
		move.w	obX(a0),d4
		move.w	obY(a0),d6
		movea.w	lost_ring_floor_frame(a0),a4
		lea	(v_lvlobjspace).w,a3
.next:
		; Keep the original lowest-free-slot order, scanning each slot once.
		; LEA preserves the flags from TST, including for the last free slot.
		cmpa.w	#v_lvlobjend,a3
		bhs.s	.done
		tst.l	code(a3)
		lea	object_size(a3),a3
		bne.s	.next
		lea	-object_size(a3),a1
		movem.l	d0-d3,(a1)
		move.w	d4,obX(a1)
		move.w	d6,obY(a1)
		move.l	(a2)+,obVelX(a1)
		move.w	#$0808,obHeight(a1)
		move.b	#$47,obColType(a1)
		st.b	obDelayAni(a1)
		move.w	a4,lost_ring_floor_frame(a1)
		clr.w	attracted_ring_record(a1)
		cmpa.w	a0,a1
		bhs.s	.allocated
		jsr	(Touch_RegisterEarlierObject).l
.allocated:
		dbf	d5,.next
.done:
		clr.w	(v_rings).w
		move.b	#$80,(f_ringcount).w
		clr.b	(v_lifecount).w
		move.b	#-1,(v_ani3_time).w
		move.w	#SndID_RingSpill,d0
		jsr	(PlaySound_Special).l
		bra.s	LostRing_Move

; Initialize a loose ring in the SST pointed to by a1. Also used by the ring
; statue and by attracted rings that fall back into the loose-ring state.
; Each ring has its own lifetime; initializing one does not reset the others.
LostRing_Init:
		clr.w	attracted_ring_record(a1)
		move.l	#LostRing_Move,code(a1)
		move.l	#($24<<24)|(Map_Ring_height<<8)|sprite_bound(8,Map_Ring_width),obRender(a1)
		move.l	#(lost_ring_priority<<16)|make_art_tile(ArtTile_RingLoss,0,0),obPriority(a1)
		; Resolve the existing first piece once, rather than for every draw.
		lea	(Map_Ring).l,a4
		adda.w	(a4),a4
		addq.w	#2,a4
		move.l	a4,obMap(a1)
		move.w	#$0808,obHeight(a1)
		move.b	#$47,obColType(a1)
		move.b	#255,obDelayAni(a1)
		move.w	(Timer_frames).w,d0
		subq.w	#1,d0
		move.w	d0,lost_ring_floor_frame(a1)
		rts

LostRing_Move:
		; Most spills have no magnet: avoid both owner/range queries then.
		move.b	(v_player+obStatusSecondary).w,d0
		or.b	(v_player2+obStatusSecondary).w,d0
		btst	#obStatusSecondary_hasLightningShield,d0
		beq.s	LostRing_Fall
		lea	(v_player).w,a2
		bsr.w	LostRing_TestMagnet
		beq.s	.attract
		lea	(v_player2).w,a2
		bsr.w	LostRing_TestMagnet
		bne.s	LostRing_Fall
.attract:
		move.w	a2,obParent(a0)
		; Free rings are shared until claimed; then follow the owner's plane.
		move.b	obTopSolidBit(a2),d0
		lsl.b	#2,d0
		andi.b	#8,d0
		ori.b	#$10,d0
		move.b	d0,obSubtype(a0)
		bra.w	AttractedRing
LostRing_Fall:
		movem.w	obVelX(a0),d0/d2
		lsl.l	#8,d0
		lsl.l	#8,d2
		add.l	d0,obX(a0)
		add.l	d2,obY(a0)
		tst.w	(Camera_Min_Y_pos).w
		bpl.s	.no_wrap
		andi.w	#Level_YWrapMask,obY(a0)
.no_wrap:
		addi.w	#$18,obVelY(a0)
		bmi.s	.lifetime
		move.b	(Vint_runcount+3).w,d0
		add.b	d7,d0
		andi.b	#3,d0
		bne.s	.lifetime
		tst.b	obRender(a0)
		bpl.s	.lifetime
		bsr.w	LostRing_Floor
		bpl.s	.lifetime
		add.w	d1,obY(a0)
		tst.w	(Camera_Min_Y_pos).w
		bpl.s	.bounce
		andi.w	#Level_YWrapMask,obY(a0)
.bounce:
		move.w	obVelY(a0),d0
		asr.w	#2,d0
		sub.w	d0,obVelY(a0)
		neg.w	obVelY(a0)
.lifetime:
		subq.b	#1,obDelayAni(a0)
		jeq	AttractedRing_Delete
		tst.w	(v_limittop2).w
		bmi.s	.blink
		move.w	(Camera_Max_Y_pos).w,d0
		addi.w	#224,d0
		cmp.w	obY(a0),d0
		jcs	AttractedRing_Delete
.blink:
		cmpi.b	#80,obDelayAni(a0)
		bhi.s	.display
		btst	#0,obDelayAni(a0)
		bne.s	.return
.display:
		; All moving rings use the same priority until collected.
		lea	(v_spritequeue+lost_ring_priority).w,a1
		move.w	(a1),d0
		addq.b	#2,d0
		bmi.s	.return
		move.w	d0,(a1)
		move.w	a0,(a1,d0.w)
.return:
		rts

; a0 = loose ring, a2 = candidate. Z accepts; d0/d1/a1 are scratch.
; Same capture bounds as layout attraction, including its six-pixel ring edge.
LostRing_TestMagnet:
		tst.l	code(a2)
		beq.s	.reject
		cmpi.b	#4,obRoutine(a2)
		bhs.s	.reject
		move.b	obStatusSecondary(a2),d0
		andi.b	#$21,d0
		cmpi.b	#$21,d0
		bne.s	.reject
		cmpa.w	#v_player,a2
		bne.s	.bounds
		tst.w	(Debug_placement_mode).w
		bne.s	.reject
.bounds:
		move.w	obX(a2),d0
		sub.w	obX(a0),d0
		addi.w	#$46,d0
		cmpi.w	#$8C,d0
		bhi.s	.reject
		move.w	obY(a2),d0
		sub.w	obY(a0),d0
		addi.w	#$46,d0
		andi.w	#Level_YWrapMask,d0
		cmpi.w	#$8C,d0
		bhi.s	.reject
		movea.l	a2,a1
		jmp	(Object_MatchesPath).l
.reject:
		moveq	#1,d0
		rts

; The next same-phase slots are four records apart. Prefetch up to two
; falling, visible rings whose inputs cannot change before their object turn.
; Cache only this update's answer; isolated rings retain the ordinary query.
LostRing_Floor:
		move.w	(Timer_frames).w,d0
		cmp.w	lost_ring_floor_frame(a0),d0
		beq.w	.cached
		movea.l	a0,a1
		bsr.w	.next
		bcs.w	.single
		move.w	sr,-(sp)
		disable_ints
		move.w	obX(a0),(MCD_MainArgument).l
		move.w	obY(a0),(MCD_MainArgument+2).l
		lea	(MCD_MainArgument+4).l,a4
		bsr.w	.predict
		moveq	#1,d4
		move.l	a1,-(sp)
		bsr.s	.next
		bcs.s	.two_points
		movea.l	a1,a2
		bsr.w	.predict
		moveq	#2,d4
.two_points:
		movea.l	(sp)+,a1
		moveq	#0,d0
		move.b	obHeight(a0),d0
		lsl.w	#8,d0
		ori.b	#MCD_TerrainFloorBatch,d0
		move.b	d4,(MCD_MainFlags).l
		jsr	(MCD_TerrainRequest).l
		move.w	(MCD_SubResult+6).l,lost_ring_floor_distance(a1)
		move.w	(Timer_frames).w,lost_ring_floor_frame(a1)
		cmpi.b	#2,d4
		bne.s	.result
		move.w	(MCD_SubResult+8).l,lost_ring_floor_distance(a2)
		move.w	(Timer_frames).w,lost_ring_floor_frame(a2)
.result:
		move.w	(MCD_SubResult+4).l,d1
		move.w	(sp)+,sr
		tst.w	d1
		rts
.cached:
		move.w	lost_ring_floor_distance(a0),d1
		rts
.single:
		jmp	(ObjHitFloor).l

; Skip rising/offscreen candidates without ending the run. Intervening slots
; must all be moving rings: their floor queries do not change the terrain path
; or layout, even if an interrupt changes which phase gets its turn.
.next:
		move.l	#LostRing_Move,d1
.scan:
		lea	4*object_size(a1),a1
		cmpa.w	#v_lvlobjend,a1
		bhs.s	.unavailable
		cmp.l	code-3*object_size(a1),d1
		bne.s	.unavailable
		cmp.l	code-2*object_size(a1),d1
		bne.s	.unavailable
		cmp.l	code-object_size(a1),d1
		bne.s	.unavailable
		cmp.l	code(a1),d1
		bne.s	.unavailable
		tst.b	obRender(a1)
		bpl.s	.scan
		move.w	obVelY(a1),d0
		addi.w	#$18,d0
		bmi.s	.scan
		move.b	obHeight(a0),d0
		cmp.b	obHeight(a1),d0
		bne.s	.scan
		rts				; equal radii already leave carry clear
.unavailable:
		ori	#1,ccr
		rts

; Predict the same signed 16.16 movement and optional seam normalization as
; LostRing_Move. The low velocity byte adds to the high fractional byte;
; ADDX carries into the integer coordinate. No full long shift is needed.
; The SST and both fractional coordinates remain untouched.
.predict:
		move.w	obX(a1),d3
		moveq	#0,d0
		move.b	obVelX(a1),d0
		ext.w	d0
		move.b	obVelX+1(a1),d1
		add.b	obXSub(a1),d1
		addx.w	d0,d3
		move.w	d3,(a4)+
		move.w	obY(a1),d3
		move.b	obVelY(a1),d0
		ext.w	d0
		move.b	obVelY+1(a1),d1
		add.b	obYSub(a1),d1
		addx.w	d0,d3
		tst.w	(Camera_Min_Y_pos).w
		bpl.s	.y_ready
		andi.w	#Level_YWrapMask,d3
.y_ready:
		move.w	d3,(a4)+
		rts

; Exact original CalcSine($88+$10*n) pairs: 16 at 4x, then 16 at 2x.
; Interleaved signed X/Y words preserve slot order, rounding and both rings
; of each mirrored pair without recalculating trigonometry during a hit.
LostRing_Velocities:
		dc.w	$FF3C,$FC14
		dc.w	$00C4,$FC14
		dc.w	$FDC8,$FCB0
		dc.w	$0238,$FCB0
		dc.w	$FCB0,$FDC8
		dc.w	$0350,$FDC8
		dc.w	$FC14,$FF3C
		dc.w	$03EC,$FF3C
		dc.w	$FC14,$00C4
		dc.w	$03EC,$00C4
		dc.w	$FCB0,$0238
		dc.w	$0350,$0238
		dc.w	$FDC8,$0350
		dc.w	$0238,$0350
		dc.w	$FF3C,$03EC
		dc.w	$00C4,$03EC
		dc.w	$FF9E,$FE0A
		dc.w	$0062,$FE0A
		dc.w	$FEE4,$FE58
		dc.w	$011C,$FE58
		dc.w	$FE58,$FEE4
		dc.w	$01A8,$FEE4
		dc.w	$FE0A,$FF9E
		dc.w	$01F6,$FF9E
		dc.w	$FE0A,$0062
		dc.w	$01F6,$0062
		dc.w	$FE58,$011C
		dc.w	$01A8,$011C
		dc.w	$FEE4,$01A8
		dc.w	$011C,$01A8
		dc.w	$FF9E,$01F6
		dc.w	$0062,$01F6

; ---------------------------------------------------------------------------
; Lightning shield attraction (S3&K).
; A layout ring becomes a moving object when attracted. Its record points to
; the ring table, not the normal object placement table. RingStatus_Attracted
; reserves that entry until the ring is collected or the reservation is
; released (for example, when unloading or suspending the level for a stage).
; A loose ring can also be attracted; it may have no layout record.
; Sonic and Tails can attract rings independently.
attracted_ring_record = objoff_44
AttractedRing:
		move.l	#AttractedRing_Move,code(a0)
		move.l	#Map_Ring,obMap(a0)
		move.w	#make_art_tile(ArtTile_Ring,0,0),obGfx(a0)
		jsr	(Object_PathPriority).l
		move.b	#4,obRender(a0)
		move.w	#$100,obPriority(a0)
		move.b	#8,obActWid(a0)
		move.b	#Map_Ring_height,height_pixels(a0)
		move.b	#$47,obColType(a0)
		move.w	#$0808,obHeight(a0)
AttractedRing_Move:
		movea.w	obParent(a0),a2
		tst.l	code(a2)
		beq.w	.fall
		cmpi.b	#4,obRoutine(a2)
		bhs.w	.fall
		move.b	obStatusSecondary(a2),d0
		andi.b	#$21,d0
		cmpi.b	#$21,d0
		bne.w	.fall
		movea.l	a2,a1
		jsr	(Object_MatchesPath).l
		beq.s	.pursue
		bchg	#3,obSubtype(a0)			; a claimed ring follows its owner through a switcher
		bchg	#7,obGfx(a0)
.pursue:
		move.w	obX(a2),d0
		sub.w	obX(a0),d0
		lea	obVelX(a0),a1
		bsr.w	AttractedRing_Accelerate
		move.w	obY(a2),d0
		sub.w	obY(a0),d0
		andi.w	#Level_YWrapMask,d0
		cmpi.w	#(Level_YWrapMask+1)/2,d0
		blo.s	.y
		subi.w	#Level_YWrapMask+1,d0
.y:
		lea	obVelY(a0),a1
		bsr.w	AttractedRing_Accelerate
		out_of_range2	.fall
		jsr	(ObjectMove).l
		andi.w	#Level_YWrapMask,obY(a0)
		; Revolving doors disable the player's normal collision response.
		; Test this already-attracted ring against its owner directly, so it can
		; still be collected during the plane change. Do not re-enable contact
		; with other objects or hazards.
		btst	#1,obControl(a2)
		beq.s	.display
		cmpi.b	#90,flashtime(a2)
		bhs.s	.display
		movea.l	a0,a1
		movea.l	a2,a0
		jsr	(Player_TouchBounds).l
		movea.l	a1,a0
		move.w	obX(a0),d0
		addq.w	#6,d0
		sub.w	d2,d0
		bmi.s	.display
		addi.w	#12,d4
		cmp.w	d4,d0
		bhi.s	.display
		move.w	obY(a0),d0
		addq.w	#6,d0
		sub.w	d3,d0
		bmi.s	.display
		addi.w	#12,d5
		cmp.w	d5,d0
		bhi.s	.display
		move.b	#4,obRoutine(a0)
		bra.w	Ring_Collect
.display:
		jmp	(DisplaySprite).l
.fall:
		; The owner disappeared, is dying, lost the lightning shield, or this ring
		; has moved beyond the object's active range.
		; Become a loose ring, retaining velocity, any layout reservation and
		; the remaining lifetime if this ring was already loose before attraction.
		move.w	obDelayAni(a0),-(sp)		; keep a loose ring's remaining lifetime
		move.w	attracted_ring_record(a0),-(sp)
		move.w	obVelX(a0),-(sp)
		move.w	obVelY(a0),-(sp)
		movea.l	a0,a1
		bsr.w	LostRing_Init
		move.w	(sp)+,obVelY(a0)
		move.w	(sp)+,obVelX(a0)
		move.w	(sp)+,attracted_ring_record(a0)
		move.w	(sp)+,d0
		lsr.w	#8,d0
		beq.s	.fall_ready
		move.b	d0,obDelayAni(a0)
.fall_ready:
		st.b	(v_ani3_time).w			; restart lost-ring art even after a long pursuit
		jsr	(Object_PathPriority).l		; keep the ring's current foreground/background priority
		bra.w	LostRing_Fall			; don't immediately recapture after losing pursuit
; ---------------------------------------------------------------------------
; Accelerate along one axis towards the owner. d0 = signed distance,
; a1 = velocity word. Accelerate faster when reversing direction.
AttractedRing_Accelerate:
		move.w	#$30,d1
		tst.w	d0
		bpl.s	.right
		neg.w	d1
		tst.w	(a1)
		bmi.s	.apply
		lsl.w	#2,d1
		bra.s	.apply
.right:
		tst.w	(a1)
		bpl.s	.apply
		lsl.w	#2,d1
.apply:
		add.w	d1,(a1)
		rts

AttractedRing_Delete:
		bsr.s	AttractedRing_Release
		jmp	(DeleteObject).l
; The stage suspender also uses this for in-flight magnets or their lost-ring
; fallback. Collected sparkles have already cleared the pointer and stay spent.
AttractedRing_Release:
		move.w	attracted_ring_record(a0),d0
		beq.s	.return
		movea.w	d0,a2
		clr.w	(a2)
		clr.w	attracted_ring_record(a0)
.return:	rts
