; ---------------------------------------------------------------------------
; Object $C3 - MMZ2 approach marker. Only the upper exit crosses this line.
; The separate $7E finish sign still owns the timer, spin and results.
; ---------------------------------------------------------------------------
MMZ_Goal:
		move.l	#MMZ_Goal_Wait,code(a0)
		move.l	#Map_MMZ_Goal,obMap(a0)
		move.w	#Map_MMZ_Goal_height<<8|Map_MMZ_Goal_width,height_pixels(a0)
		move.w	#make_art_tile(ArtTile_MMZ2_Goal,0,1),obGfx(a0)
		move.w	#$200,obPriority(a0)
		move.b	#4,obRender(a0)

MMZ_Goal_Wait:
		move.w	(v_player+obX).w,d0
		cmp.w	obX(a0),d0
		blo.s	MMZ_Goal_Draw
		move.w	(v_player+obY).w,d0
		sub.w	obY(a0),d0
		addi.w	#$80,d0
		cmpi.w	#$100,d0
		bhs.s	MMZ_Goal_Draw
		clr.w	(TimeWarp_Direction).w	; disarm the pole and reset its charge
		move.l	#MMZ_Goal_Draw,code(a0)
		move.w	(Camera_X_pos).w,d0
		cmp.w	(Camera_Min_X_pos).w,d0
		bls.s	MMZ_Goal_Draw			; never undo a later lock
		move.w	d0,(Camera_Min_X_pos).w
		move.w	d0,(Camera_Min_X_pos_target).w
MMZ_Goal_Draw:
		jmp	(MarkObjGone).l

; ---------------------------------------------------------------------------
; Object 7E - End of level signpost
; Subtype bit 0: 0 = placed / run past, 1 = drop from above the camera.
; Airborne physics/hits/landing adapted from skdisasm
; 73de97c6b55055bcb8089c1d55d006b02136f163, Obj_EndSign.
; Both entry modes share the same airborne state after a fast crossing.
; Subtype bit 1 selects the SMZ2 Mecha trap instead of the usual finish.
; Bit 2 guards against unfinished paths below a single exit (MMZ).
; Bit 3 groups alternate placed exits. The closest route wins at its own X.
; ---------------------------------------------------------------------------

Signpost_Index:	dc.w Signpost_Init-Signpost_Index
		dc.w Signpost_Main-Signpost_Index
		dc.w Signpost_Spin-Signpost_Index
		dc.w Signpost_EndLevel-Signpost_Index
		dc.w Signpost_RunRight-Signpost_Index
		dc.w Signpost_Fall-Signpost_Index
		dc.w Signpost_Landed-Signpost_Index
		dc.w Signpost_EndLevel-Signpost_Index
		dc.w Signpost_TrapSpin-Signpost_Index
		dc.w Signpost_Sparkle.return-Signpost_Index
; ===========================================================================
Signpost:
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	Signpost_Index(pc,d0.w),d1
		jsr	Signpost_Index(pc,d1.w)
		tst.l	code(a0)		; a late alternate can retire in its constructor
		beq.w	.return
		lea	Ani_Signpost(pc),a1
		jsr	(AnimateSprite).l
		; Scratch art belongs to the finish only while a sign is nearby.
		cmpi.b	#2,obRoutine(a0)
		bne.w	.acquire
		move.w	obX(a0),d0
		sub.w	(Camera_X_pos).w,d0
		addi.w	#$80,d0
		cmpi.w	#$200+$80,d0
		blo.w	.acquire
		tst.b	signpost_art_owned(a0)
		beq.s	.unload_check
		bsr.w	Signpost_OtherArtOwner
		bne.s	.release
		; Only the last waiting sign restores art. Start with both queues idle.
		tst.l	(v_plc_buffer).w
		bne.w	.return
		tst.w	(Kos_modules_left).w
		bne.w	.return
		st.b	(TwinWalker_ArtFrame).w	; the bonus bank displaced this on-demand DPLC
		cmpi.b	#1,(v_gfxbigring).w
		bne.s	.restore		; leave an active entry flash alone
		clr.b	(v_gfxbigring).w	; stop the departed ring's repeating DMA
		st.b	(v_ani2_prev).w		; force a fresh frame on re-entry
.restore:
		; Restore the full act lists through their usual queues. Main,
		; timezone supplements and Extra use LoadPLC. The act's separate
		; KosM list goes directly to the module queue as on level entry.
		movem.l	d1-d3/d6/a1-a2/a6,-(sp)
		jsr	(LoadLevelPrimaryPLC).l
		jsr	(GetLevelArtHeader).l
		moveq	#0,d0
		move.b	4(a2),d0
		beq.s	.modules
		jsr	(LoadPLC).l
.modules:
		jsr	(LoadKosPLC).l
		movem.l	(sp)+,d1-d3/d6/a1-a2/a6
.release:
		clr.b	signpost_art_owned(a0)
		st.b	signpost_loaded(a0)
.unload_check:
		out_of_range2	UnloadObject
		rts
.acquire:
		out_of_range2	UnloadObject
		tst.b	signpost_art_owned(a0)
		bne.s	.art_ready
		bsr.w	Signpost_OtherArtOwner
		bne.s	.claim
		; Do not race a queued restoration or other level art requests.
		tst.l	(v_plc_buffer).w
		bne.w	.return
		tst.w	(Kos_modules_left).w
		bne.w	.return
		moveq	#plcid_Signpost,d0
		jsr	(LoadPLC).l
		tst.w	d0
		bmi.w	.return
.claim:
		st.b	signpost_art_owned(a0)
.art_ready:
		tst.l	(v_plc_buffer).w
		bne.w	.return
		tst.b	signpost_loaded(a0)
		bpl.s	.stream
		; The placement manager can spawn the post well offscreen. Allow
		; one scroll frame of margin before uploading its first portrait.
		move.w	obX(a0),d0
		sub.w	(Camera_X_pos).w,d0
		addi.w	#Map_Signpost_width+32,d0
		cmpi.w	#320+(Map_Signpost_width+32)*2,d0
		bhs.s	.return
		move.w	obY(a0),d0
		sub.w	(Camera_Y_pos).w,d0
		addi.w	#Map_Signpost_height+16,d0
		andi.w	#Level_YWrapMask,d0
		cmpi.w	#224+(Map_Signpost_height+16)*2,d0
		bhs.s	.return
.stream:
		move.w	obFrame(a0),d0
		lea	(DPLC_Signpost).l,a2
		lea	signpost_loaded(a0),a3
		move.w	#ArtTile_Signpost*tile_size,d4
		move.l	#Art_Signpost,d6
		jsr	(Load_DynamicPLC).l
		bcs.s	.return
		jmp	(DisplaySprite).l
.return:
		rts

Signpost_OtherArtOwner:
		lea	(v_lvlobjspace).w,a1
.loop:
		cmpa.w	#v_lvlobjend,a1
		bhs.s	.none
		cmpa.w	a0,a1
		beq.s	.next
		cmpi.l	#Signpost,code(a1)
		bne.s	.next
		tst.b	signpost_art_owned(a1)
		bne.s	.found
.next:
		lea	object_size(a1),a1
		bra.s	.loop
.none:
		moveq	#0,d0
		rts
.found:
		moveq	#1,d0
		rts

signpost_loaded = objoff_3A	; byte: DPLC cache
signpost_art_owned = objoff_3B	; byte: shared scratch art claim
signpost_hit_delay = objoff_30	; byte: shared 32-update hit cooldown
signpost_sky_pending = objoff_31	; ignore overhead terrain during initial sky entry
signpost_winner = objoff_32	; byte: this exit won, including after a fast launch
signpost_origin_x = objoff_40	; authored boss arena anchor, not the moving sign
signpost_origin_y = objoff_42
signpost_previous_x = objoff_3C	; word: detect a crossing that skips the 32px window
Signpost_MultipleExitsBit = 3
Signpost_LaunchSpeed = $800	; 8px/update, above ordinary running speed
Signpost_LaunchY = -$400		; upward launch in place; later hits may move it sideways
Signpost_FootOffset = $1F	; last opaque row of the post in every frame
Signpost_Ani_MechaSpin = 6
Signpost_Ani_TailsSpin1 = 7
Signpost_Ani_TailsSpin2 = 8
; ===========================================================================

; loc_EFD6:
Signpost_Init:
		btst	#Signpost_MultipleExitsBit,obSubtype+1(a0)
		beq.s	.load
		btst	#0,obSubtype+1(a0)
		bne.s	.load			; sky drops are independent of placed exits
		lea	(v_lvlobjspace).w,a1
.peer:
		bsr.w	Signpost_FindAlternate
		beq.s	.load
		tst.b	obRoutine(a1)
		bne.s	.shared
		lea	object_size(a1),a1
		bra.s	.peer
.shared:
		tst.b	signpost_winner(a1)
		beq.s	.ready			; the other exit is still eligible
		jmp	(DeleteObject).l		; slot retry after another exit already won
.load:
		; Art is requested by the proximity check, not the constructor.
.ready:
		st	signpost_loaded(a0)
		addq.b	#2,obRoutine(a0)
		move.l	#Map_Signpost,obMap(a0)
		move.b	#Map_Signpost_height,height_pixels(a0)
		move.w	#make_art_tile(ArtTile_Signpost,0,0),obGfx(a0)
		cmpi.w	#(id_SMZ<<8)+1,(Current_ZoneAndAct).w
		bne.s	.priority_ready
		bset	#7,obGfx(a0)
.priority_ready:
		move.b	#4,obRender(a0)
		move.b	#sprite_bound($18,Map_Signpost_width),obActWid(a0)
		move.w	#$200,obPriority(a0)
		move.b	#Signpost_FootOffset,obHeight(a0)
		move.b	#$18,obWidth(a0)
		move.w	(v_player+obX).w,signpost_previous_x(a0)
		move.w	obX(a0),signpost_origin_x(a0)
		move.w	obY(a0),signpost_origin_y(a0)
		move.w	obSubtype(a0),d0
		btst	#0,d0
		beq.s	Signpost_Main
		st	signpost_sky_pending(a0)
		move.w	(Camera_Y_pos).w,d0
		subi.w	#$20,d0
		move.w	d0,obY(a0)
		; A boss/event may spawn this anywhere, not only at the act's end.
		move.w	(Camera_X_pos).w,(Camera_Max_X_pos).w
		bsr.w	Signpost_Activate
		bra.w	Signpost_StartFall
; loc_EFFE:
Signpost_Main:
		move.w	(v_player+obX).w,d0
		move.w	signpost_previous_x(a0),d1
		move.w	d0,signpost_previous_x(a0)
		tst.w	(Debug_placement_mode).w
		bne.w	Signpost_Sparkle.return
		sub.w	obX(a0),d0
		blo.w	Signpost_Sparkle.return
		cmpi.w	#32,d0
		blo.s	.crossed
		cmp.w	obX(a0),d1
		bhs.w	Signpost_Sparkle.return
.crossed:
		move.w	obSubtype(a0),d0
		btst	#Signpost_MultipleExitsBit,d0
		beq.s	.single
		bsr.w	Signpost_SelectExit
		bne.w	Signpost_Sparkle.return
		bra.s	.crossing_ready
.single:
		btst	#2,d0
		beq.s	.crossing_ready
		; MMZ has unfinished passages below the finish. Flying over it
		; must still start the spin before a descent into the giant ring.
		move.w	(v_player+obY).w,d1
		sub.w	obY(a0),d1
		cmpi.w	#$80,d1
		bge.w	Signpost_Sparkle.return
.crossing_ready:
		; Fake and genuine signs use the same movement and clock/camera lock.
		; Only the final settled state selects the trap.
		bsr.s	Signpost_Activate
		btst	#status.player.in_air,(v_player+obStatus).w
		bne.s	.classic
		cmpi.w	#Signpost_LaunchSpeed,(v_player+obInertia).w
		blt.s	.classic
		move.w	#Signpost_LaunchY,obVelY(a0)
		ori.w	#1,obSubtype(a0)		; enter the falling mode without respawning
		bra.s	Signpost_StartFall
.classic:
		move.b	#4,obRoutine(a0)
		rts

Signpost_Activate:
		clr.b	(f_timecount).w
		move.w	(Camera_Max_X_pos).w,(Camera_Min_X_pos).w
		move.w	#SndID_Signpost,d0
		jmp	(PlaySound).l

Signpost_StartFall:
		move.b	#10,obRoutine(a0)
		move.b	#1,obAnim(a0)
		cmpi.w	#PlayerMode_TailsAndTails,(Player_mode).w
		beq.s	+
		cmpi.w	#PlayerMode_Tails,(Player_mode).w
		bne.s	.return
+
		move.b	#Signpost_Ani_TailsSpin1,obAnim(a0)
.return:
		rts
; ===========================================================================
; a1 = first slot to examine. Return the next other marked exit in a1,
; Z set if none remain. Include new slots that have not run their init yet.
Signpost_FindAlternate:
		cmpa.w	#v_lvlobjend,a1
		bhs.s	.none
		cmpi.l	#Signpost,code(a1)
		bne.s	.next
		cmpa.w	a0,a1
		beq.s	.next
		btst	#Signpost_MultipleExitsBit,obSubtype+1(a1)
		beq.s	.next
		; A fast winner sets the falling bit too. Keep it identifiable
		; when a late placement arrives after the launch.
		tst.b	signpost_winner(a1)
		bne.s	.return
		btst	#0,obSubtype+1(a1)
		beq.s	.found
.next:
		lea	object_size(a1),a1
		bra.s	Signpost_FindAlternate
.none:
		moveq	#0,d0
		rts
.found:
		moveq	#1,d0
.return:
		rts

; Only called on a crossing. Each sign owns its X test, so a closer route
; farther ahead cannot finish early. No height cutoff or slot-order priority.
Signpost_SelectExit:
		move.w	(v_player+obY).w,d2
		movea.l	a0,a1
		bsr.s	.distance
		move.w	d0,d3
		lea	(v_lvlobjspace).w,a1
.compare:
		bsr.s	Signpost_FindAlternate
		beq.s	.won
		bsr.s	.distance
		cmp.w	d3,d0
		blo.s	.wait
		bhi.s	.next
		move.w	obY(a1),d0
		cmp.w	obY(a0),d0
		blo.s	.wait			; exact midpoint belongs to the upper route
.next:
		lea	object_size(a1),a1
		bra.s	.compare
.wait:
		moveq	#1,d0
		rts
.won:
		st	signpost_winner(a0)
		lea	(v_lvlobjspace).w,a1
.retire:
		bsr.w	Signpost_FindAlternate
		beq.s	.return
		; Keep the placement consumed. Remove any sprite queued earlier
		; this frame. DeleteQueuedObject2 advances a1 to the next slot.
		jsr	(DeleteQueuedObject2).l
		bra.s	.retire
.return:
		rts
.distance:
		move.w	d2,d0
		sub.w	obY(a1),d0
		tst.w	(Camera_Min_Y_pos).w
		bpl.s	.absolute
		addi.w	#(Level_YWrapMask+1)/2,d0
		andi.w	#Level_YWrapMask,d0
		subi.w	#(Level_YWrapMask+1)/2,d0
.absolute:
		tst.w	d0
		bpl.s	.return
		neg.w	d0
		rts
; ===========================================================================
Signpost_RingSparklePositions:
		dc.b -$18,-$10		; x-position, y-position
		dc.b	8,   8
		dc.b -$10,   0
		dc.b  $18,  -8
		dc.b	0,  -8
		dc.b  $10,   0
		dc.b -$18,   8
		dc.b  $18, $10
; ===========================================================================
; loc_F028:
Signpost_Spin:
		; A placed sign remains anchored throughout its ordinary spin.
		subq.w	#1,objoff_34(a0)
		bpl.s	Signpost_Sparkle
		move.w	#60,objoff_34(a0)
		cmpi.w	#PlayerMode_TailsAndTails,(Player_mode).w
		beq.s	+
		cmpi.w	#PlayerMode_Tails,(Player_mode).w
		bne.s	.sonic
+
		cmpi.b	#Signpost_Ani_TailsSpin1,obAnim(a0)
		blo.s	.tails_first
		beq.s	.tails_second
		move.b	#6,obRoutine(a0)
		move.b	#4,obAnim(a0)
		bra.s	Signpost_Sparkle
.tails_first:
		move.b	#Signpost_Ani_TailsSpin1,obAnim(a0)
		bra.s	Signpost_Sparkle
.tails_second:
		move.b	#Signpost_Ani_TailsSpin2,obAnim(a0)
		bra.s	Signpost_Sparkle
.sonic:
		addq.b	#1,obAnim(a0)
		cmpi.b	#3,obAnim(a0)
		bne.s	Signpost_Sparkle
		addq.b	#2,obRoutine(a0)
; loc_F044:
Signpost_Sparkle:
		subq.w	#1,objoff_36(a0)
		bpl.s	.return
		move.w	#12-1,objoff_36(a0)
		moveq	#0,d0
		move.b	objoff_38(a0),d0
		addq.b	#2,objoff_38(a0)
		andi.b	#$E,objoff_38(a0)
		lea	Signpost_RingSparklePositions(pc),a2
		adda.w	d0,a2
		jsr	(FindFreeObj).l
		bne.s	.return
		move.l	#Ring_Sparkle,code(a1)
		move.w	#1,obFrame(a1)
		move.b	#5,obTimeFrame(a1)
		move.b	(a2)+,d0
		ext.w	d0
		add.w	obX(a0),d0
		move.w	d0,obX(a1)
		move.b	(a2)+,d0
		ext.w	d0
		add.w	obY(a0),d0
		move.w	d0,obY(a1)
		move.l	#Map_Ring,obMap(a1)
		move.b	#Map_Ring_height,height_pixels(a1)
		move.w	#make_art_tile(ArtTile_Ring,0,0),obGfx(a1)
		move.b	#4,obRender(a1)
		move.w	#$100,obPriority(a1)
		move.b	#sprite_bound(8,Map_Ring_width),obActWid(a1)
.return:	rts
; ===========================================================================
; loc_F0C4:
Signpost_EndLevel:
		; Only a completed spin can trigger the SMZ2 ambush. Full pool
		; retries this state instead of consuming the trap or loading results.
		btst	#1,obSubtype+1(a0)
		beq.s	.normal
		cmpi.w	#(id_SMZ<<8)+1,(Current_ZoneAndAct).w
		beq.w	Signpost_TrapTrigger
.normal:
		; Both spins finish here. Player position/existence never gates results.
		move.b	#8,obRoutine(a0)
		bsr.s	Signpost_RunRight
		jmp	(Load_EndOfAct).l

Signpost_RunRight:
		tst.b	(f_lockctrl).w
		bmi.s	.return			; drowning / Game/Time Over retains ownership
		move.b	#PlayerInputLock_Automatic,(f_lockctrl).w
		move.w	#btnR<<8,(v_jpadholdlogical).w
		move.w	#btnR<<8,(v_jpadholdlogical2).w
.return:
		rts

; ---------------------------------------------------------------------------
; Subroutine to load the end of act results screen
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; GotThroughAct:
Load_EndOfAct:
		tst.l	(v_endcard+code).w
		bne.s	Signpost_Sparkle.return
		move.w	(Camera_Max_X_pos).w,(Camera_Min_X_pos).w
		bclr	#obStatusSecondary_isInvincible,(v_player+obStatusSecondary).w
		bclr	#obStatusSecondary_isInvincible,(v_player2+obStatusSecondary).w
		clr.b	(v_player+invtime).w
		clr.b	(v_player2+invtime).w
		clr.b	(f_timecount).w
		move.l	#GotThrough,(v_endcard).w
		moveq	#plcid_TitleCard,d0
		jsr	(NewPLC).l
		move.b	#1,(f_endactbonus).w
		moveq	#0,d0
		move.b	(v_timemin).w,d0
		add.w	d0,d0			; multiply by 60 frames (1 second)
		add.w	d0,d0
		move.w	d0,d1
		lsl.w	#4,d0
		sub.w	d1,d0
		moveq	#0,d1
		move.b	(v_timesec).w,d1
		add.w	d1,d0
		cmpi.w	#9*60+59,d0		; S3&K secret time bonus
		beq.s	.secret_bonus
		divu.w	#15,d0
		moveq	#$14,d1
		cmp.w	d1,d0
		blo.s	+
		move.w	d1,d0
+
		add.w	d0,d0
		move.w	TimeBonuses(pc,d0.w),(v_timebonus).w
		bra.s	.ring_bonus
.secret_bonus:
		move.w	#10000,(v_timebonus).w	; score/bonus units are ten points
.ring_bonus:
		move.w	(v_rings).w,d0
		move.w	d0,d1			; multiply rings by 10
		lsl.w	#3,d0
		add.w	d1,d0
		add.w	d1,d0
		move.w	d0,(v_ringbonus).w
		move.w	#MusID_EndLevel,d0
		jmp	(PlaySound_Special).l
; End of function Load_EndOfAct

; ===========================================================================
TimeBonuses:	dc.w  5000, 5000, 1000,	 500
		dc.w   400,  400,  300,	 300
		dc.w   200,  200,  200,	 200
		dc.w   100,  100,  100,	 100
		dc.w	50,   50,   50,	  50
		dc.w	0
; ===========================================================================
Ani_Signpost:	dc.w	.eggman-Ani_Signpost
		dc.w	.spin1-Ani_Signpost
		dc.w	.spin2-Ani_Signpost
		dc.w	.sonic-Ani_Signpost
		dc.w	.tails-Ani_Signpost
		dc.w	.mecha-Ani_Signpost
		dc.w	.mecha_spin-Ani_Signpost
		dc.w	.tails_spin1-Ani_Signpost
		dc.w	.tails_spin2-Ani_Signpost
.eggman:	dc.b	$F,2,afEnd
.spin1:	dc.b	1,2,3,4,5,0,3,4,5,0,3,4,5,afEnd
.spin2:	dc.b	1,2,3,4,5,0,3,4,5,0,3,4,5,afEnd
.sonic:		dc.b	$F,0,afEnd
.tails:		dc.b	$F,1,afEnd
.mecha:		dc.b	$F,6,afEnd	; event-selected portrait; load palid_MechaSonic first
.mecha_spin:	dc.b 1,2,9,4,10,6,9,4,10,6,9,4,10,afEnd
.tails_spin1:	dc.b 1,2,7,4,8,1,7,4,8,1,7,4,8,afEnd
.tails_spin2:	dc.b 1,2,7,4,8,1,7,4,8,1,7,4,8,afEnd
		even

; ===========================================================================
; Airborne states use the existing art (its post is already in every frame).
; Unlike the S3&K event controller, normal placement owns no boss cleanup.
Signpost_Fall:
		move.b	(Vint_runcount+3).w,d0
		andi.b	#3,d0
		bne.s	.physics
		bsr.w	Signpost_SpawnAirSparkle
.physics:
		bsr.w	Signpost_CheckPlayerHit
		addi.w	#$C,obVelY(a0)
		jsr	(ObjectMove).l
		bsr.w	Signpost_CheckWall
		tst.b	signpost_sky_pending(a0)
		beq.s	.vertical
		move.w	(Camera_Y_pos).w,d0
		addi.w	#$50,d0
		cmp.w	obY(a0),d0
		bhi.s	.return
		sf	signpost_sky_pending(a0)
.vertical:
		tst.w	obVelY(a0)
		bmi.w	Signpost_CheckCeiling
		jsr	(ObjHitFloor).l
		tst.w	d1
		bgt.s	.return
		add.w	d1,obY(a0)
		clr.w	obY+2(a0)
		clr.l	obVelX(a0)
		move.b	#12,obRoutine(a0)
		move.w	#$40,objoff_34(a0)
.return:
		rts

Signpost_Landed:
		; Floor contact ends juggling permanently for this sign.
		subq.w	#1,objoff_34(a0)
		bpl.s	.return
		move.b	#14,obRoutine(a0)
		move.b	#3,obAnim(a0)
		cmpi.w	#PlayerMode_TailsAndTails,(Player_mode).w
		beq.s	+
		cmpi.w	#PlayerMode_Tails,(Player_mode).w
		bne.s	.return
+
		addq.b	#1,obAnim(a0)
.return:
		rts

; Check both actors independently. The S3&K FixBugs version preserves the
; second address across the first award; here each player is explicit instead.
Signpost_CheckPlayerHit:
		cmpi.b	#10,obRoutine(a0)	; only the airborne state accepts hits
		beq.s	.airborne
		rts
.airborne:
		tst.b	signpost_hit_delay(a0)
		beq.s	.players
		subq.b	#1,signpost_hit_delay(a0)
		rts
.players:
		lea	(v_player).w,a2
		bsr.s	Signpost_HitCharacter
		lea	(v_player2).w,a2
Signpost_HitCharacter:
		tst.l	code(a2)
		beq.s	.return
		cmpi.b	#4,obRoutine(a2)
		bhs.s	.return
		cmpi.b	#AniIDSonAni_Roll,obAnim(a2)
		bne.s	.return
		tst.w	obVelY(a2)
		bpl.s	.return
		move.w	obX(a2),d0
		sub.w	obX(a0),d0
		addi.w	#$20,d0
		cmpi.w	#$40,d0
		bhs.s	.return
		move.w	obY(a2),d0
		sub.w	obY(a0),d0
		addi.w	#$18,d0
		cmpi.w	#$30,d0
		blo.s	.hit
.return:
		rts
.hit:
		move.b	#$20,signpost_hit_delay(a0)
		move.w	obX(a0),d0
		sub.w	obX(a2),d0
		bne.s	.offset
		moveq	#8,d0
.offset:
		lsl.w	#4,d0
		move.w	d0,obVelX(a0)
		move.w	#-$200,obVelY(a0)
		; Allocation and sound/score services may clobber a1-a3 and d0-d3.
		move.l	a2,-(sp)
		jsr	(FindFreeObj).l
		bne.s	.score
		move.l	#Points,code(a1)
		move.w	obX(a0),obX(a1)
		move.w	obY(a0),obY(a1)
		move.w	2(sp),points_parent(a1)	; low word of saved player address
.score:
		move.w	#SndID_Signpost,d0
		jsr	(PlaySound).l
		moveq	#10,d0			; score counter stores tens: 100 points
		jsr	(AddPoints).l
		movea.l	(sp)+,a2
		rts

Signpost_CheckWall:
		tst.w	obVelX(a0)
		beq.s	.return
		bmi.s	.left
		move.w	(Camera_X_pos).w,d0
		addi.w	#$128,d0
		cmp.w	obX(a0),d0
		blo.s	.edge
		bsr.w	Signpost_ProbeRight
		tst.w	d1
		bpl.s	.return
		add.w	d1,obX(a0)
		bra.s	.bounce
.left:
		move.w	(Camera_X_pos).w,d0
		addi.w	#$18,d0
		cmp.w	obX(a0),d0
		bhi.s	.edge
		bsr.w	Signpost_ProbeLeft
		tst.w	d1
		bpl.s	.return
		sub.w	d1,obX(a0)
		bra.s	.bounce
.edge:
		move.w	d0,obX(a0)
.bounce:
		clr.w	obX+2(a0)
		neg.w	obVelX(a0)
.return:
		rts

; Probe the leading side at center and both vertical extremes. The
; terrain service preserves d4-d6. Only d4 is relied upon here.
; Restore Y before returning; take the deepest penetration.
Signpost_ProbeRight:
		moveq	#$18,d3
		jsr	(ObjHitWallRight).l
		move.w	d1,d4
		subi.w	#$18,obY(a0)
		moveq	#$18,d3
		jsr	(ObjHitWallRight).l
		cmp.w	d4,d1
		bge.s	.lower
		move.w	d1,d4
.lower:
		addi.w	#$30,obY(a0)
		moveq	#$18,d3
		jsr	(ObjHitWallRight).l
		subi.w	#$18,obY(a0)
		cmp.w	d4,d1
		ble.s	.return
		move.w	d4,d1
.return:
		rts

Signpost_ProbeLeft:
		moveq	#-$18,d3
		jsr	(ObjHitWallLeft).l
		move.w	d1,d4
		subi.w	#$18,obY(a0)
		moveq	#-$18,d3
		jsr	(ObjHitWallLeft).l
		cmp.w	d4,d1
		bge.s	.lower
		move.w	d1,d4
.lower:
		addi.w	#$30,obY(a0)
		moveq	#-$18,d3
		jsr	(ObjHitWallLeft).l
		subi.w	#$18,obY(a0)
		cmp.w	d4,d1
		ble.s	.return
		move.w	d4,d1
.return:
		rts

; Upward motion needs its own roof collision. Sample the top center and
; both shoulders, including the wall/ceiling corner. Resolve penetration
; before reversing Y so the next update cannot remain embedded.
Signpost_CheckCeiling:
		jsr	(ObjHitCeiling).l
		move.w	d1,d4
		subi.w	#$10,obX(a0)
		jsr	(ObjHitCeiling).l
		cmp.w	d4,d1
		bge.s	.right
		move.w	d1,d4
.right:
		addi.w	#$20,obX(a0)
		jsr	(ObjHitCeiling).l
		subi.w	#$10,obX(a0)
		cmp.w	d4,d1
		ble.s	.distance
		move.w	d4,d1
.distance:
		tst.w	d1
		bpl.s	.return
		sub.w	d1,obY(a0)
		clr.w	obY+2(a0)
		neg.w	obVelY(a0)
.return:
		rts

Signpost_SpawnAirSparkle:
		jsr	(FindFreeObj).l
		bne.s	.return
		move.l	#Signpost_AirSparkle,code(a1)
		move.w	obX(a0),obX(a1)
		move.w	obX(a0),objoff_34(a1)
		move.w	obY(a0),obY(a1)
		jsr	(RandomNumber).l
		andi.w	#$1F,d0
		subi.w	#$10,d0
		add.w	d0,obY(a1)
		move.l	#Map_Ring,obMap(a1)
		move.b	#Map_Ring_height,height_pixels(a1)
		move.b	#sprite_bound(8,Map_Ring_width),obActWid(a1)
		move.w	#make_art_tile(ArtTile_Ring,0,0),obGfx(a1)
		move.b	#4,obRender(a1)
		move.w	#$1000,obVelX(a1)
		move.w	#$20,objoff_36(a1)
.return:
		rts

Signpost_AirSparkle:
		move.w	#$400,d0
		move.w	obX(a0),d1
		cmp.w	objoff_34(a0),d1
		blo.s	.accelerate
		neg.w	d0
.accelerate:
		move.w	#$280,d1
		add.w	d0,obVelX(a0)
		bpl.s	.move
		move.w	#$380,d1
.move:
		move.w	d1,obPriority(a0)
		jsr	(ObjectMove).l
		lea	Ani_SignpostAirSparkle(pc),a1
		jsr	(AnimateSprite).l
		subq.w	#1,objoff_36(a0)
		jmi	(DeleteObject).l
		jmp	(DisplaySprite).l

Ani_SignpostAirSparkle:
		dc.w	.frames-Ani_SignpostAirSparkle
.frames:
		dc.b	1,1,2,3,4,afEnd
		even
; ===========================================================================
