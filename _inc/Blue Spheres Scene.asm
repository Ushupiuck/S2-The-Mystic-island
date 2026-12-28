; ---------------------------------------------------------------------------
; Blue Spheres special stage (MD CPU). Separate from the S1 bonus stage.
; Original S3&K perspective, movement and VRAM layout; Mystic Island CD
; decompression, sound, joypads, DMA and scene transitions.
; ---------------------------------------------------------------------------
BlueSpheres_Run:
		jsr	(MCD_StopTerrain).l
		jsr	(ResetMusicTempo).l
		move.w	#SndID_SpecStageEntry,d0
		jsr	(PlaySound_Special).l
		jsr	(ClearPLC).l
		jsr	(Pal_MakeFlash).l
		jsr	(Clear_Kos_Queue).l
		clearRAM v_objspace,v_objend
		clearRAM v_spritequeue,v_spritequeue_end
		clearRAM v_levelvariables,v_levelvariables_end
		clearRAM v_timingvariables,v_timingvariables_end
		clr.w	(Collision_response_list).l
		clr.b	(Water_flag).w
		clr.b	(f_wtr_state).w
		clr.w	(Debug_placement_mode).w
		clr.w	(f_pause).w
		clr.w	(Level_Inactive_flag).w
		clr.b	(Level_started_flag).w
		disable_ints
		lea	(vdp_control_port).l,a6
		move.w	(v_vdp_buffer1).w,d0
		andi.b	#$BF,d0
		move.w	d0,(a6)
		move.w	#$8004,(a6)
		move.w	#$8200+(vram_fg>>10),(a6)
		move.w	#$8400+(vram_bg>>13),(a6)
		move.w	#$8700+$20,(a6)
		setHScrollMode HScroll_Plane
		move.w	#$8C81,(a6)
		move.w	#$9001,(a6)
		move.w	#$9100,(a6)
		move.w	#$9200,(a6)
		ResetDMAQueue
		jsr	(ClearScreen).l
		jsr	(Debug_ClearVRAM).l
		enable_ints
		lea	(BlueSpheres_PLC).l,a6
		jsr	(QuickKosPLC).l
		move.w	#Vint_CtrlDMA,(v_vbla_routine).w
.loadArt:
		jsr	(Process_Kos_Queue).l
		jsr	(Process_Kos_Module_Queue).l
		jsr	(WaitForVint).l
		tst.l	(Kos_module_queue).w
		bne.s	.loadArt
		jsr	(MCD_RequireProgramRAM).l
		lea	(BSph_State).l,a6
		movea.l	a6,a1
		move.w	#BSph_StateSize/2-1,d1
.clear:
		clr.w	(a1)+
		dbf	d1,.clear
		bsr.w	BlueSpheres_ChooseStage
		move.b	d0,(BSph_State+BSph_StageIndex).l
		cmpi.w	#BSph_StageCount,d0
		blo.w	.fixed
		bsr.w	BlueSpheres_ChooseRandom
		jsr	(BlueSpheres_GenerateBoard).l
		bra.w	.boardReady
.fixed:
		jsr	(BlueSpheres_LoadBoard).l
.boardReady:
		move.w	#$1000,(BSph_State+BSph_Rate).l
		move.w	#30*60,(BSph_State+BSph_RateTimer).l
		cmpi.b	#BSph_StageCount,(BSph_State+BSph_StageIndex).l
		blo.w	.rateReady
		move.w	#45*60,(BSph_State+BSph_RateTimer).l
.rateReady:
		move.w	#-1,(BSph_State+BSph_LastCell).l
		move.w	#-1,(BSph_State+BSph_LastBlue).l
		move.w	#-1,(BSph_State+BSph_LastRings).l
		st	(BSph_State+BSph_PrevFloor).l
		st	(BSph_State+BSph_SonicFrame).l
		st	(BSph_State+BSph_TailsFrame).l
		st	(BSph_State+BSph_TailFrame).l
		st	(BSph_State+BSph_PrimaryTailFrame).l
		move.w	(BSph_State+BSph_X).l,(BSph_State+BSph_PrevX).l
		move.w	(BSph_State+BSph_Y).l,(BSph_State+BSph_PrevY).l
		lea	(BlueSpheres_SpriteTypes).l,a0
		lea	(BSph_State+BSph_ExtraSprites).l,a1
		moveq	#14*2-1,d0
.copyTypes:
		move.l	(a0)+,(a1)+
		dbf	d0,.copyTypes
		bsr.w	BlueSpheres_LoadPalette
		lea	(BlueSpheres_BgMap).l,a0
		lea	(BSph_FloorRAM).l,a1
		move.w	#make_art_tile(ArtTile_BSph_BG,2,0),d0
		jsr	(EniDec).l
		disable_ints
		lea	(BSph_FloorRAM).l,a1
		move.l	#vdpComm(vram_bg,VRAM,WRITE),d0
		moveq	#63,d1
		moveq	#31,d2
		jsr	(PlaneMapToVRAM_H40).l
		enable_ints
		lea	(BlueSpheres_FloorMap).l,a0
		lea	(BSph_FloorRAM).l,a1
		moveq	#0,d0
		jsr	(EniDec).l
		disable_ints
		lea	(BSph_FloorRAM).l,a1
		move.l	#vdpComm(vram_fg,VRAM,WRITE),d0
		moveq	#39,d1
		moveq	#27,d2
		jsr	(PlaneMapToVRAM_H40).l
		lea	(BlueSpheres_HUDMap).l,a1
		move.l	#vdpComm(vram_fg+$84,VRAM,WRITE),d0
		moveq	#7,d1
		moveq	#2,d2
		jsr	(PlaneMapToVRAM_H40).l
		lea	(BlueSpheres_HUDMap).l,a1
		move.l	#vdpComm(vram_fg+$BC,VRAM,WRITE),d0
		moveq	#7,d1
		moveq	#2,d2
		jsr	(PlaneMapToVRAM_H40).l
		move.w	#$8C89,(vdp_control_port).l
		move.w	#$3F,(v_pfade_start).w
		lea	(v_palette).w,a1
		moveq	#63,d0
.white:
		move.w	#cWhite,(a1)+
		dbf	d0,.white
		st	(BSph_State+BSph_Fade).l
		enable_ints
		bsr.w	BlueSpheres_InitActors
		bsr.w	BlueSpheres_InitMessages
		bsr.w	BlueSpheres_Render
		move.w	#Vint_BlueSpheres,(v_vbla_routine).w
		jsr	(WaitForVint).l
		move.w	(v_vdp_buffer1).w,d0
		ori.b	#$40,d0
		move.w	d0,(vdp_control_port).l
		move.w	#MusID_BlueSpheres,d0
		jsr	(PlaySound).l
		moveq	#21,d6
.fadeIn:
		move.w	d6,-(sp)
		move.w	#Vint_BlueSpheres,(v_vbla_routine).w
		jsr	(WaitForVint).l
		jsr	(Pal_WhiteToBlack).l
		move.w	(sp)+,d6
		dbf	d6,.fadeIn
		clr.b	(BSph_State+BSph_Fade).l

BlueSpheres_MainLoop:
		tst.w	(BSph_State+BSph_ExitTimer).l
		bne.s	.frame
		jsr	(PauseGame).l
		cmpi.w	#BlueSpheres,(v_gamemode).w
		beq.s	.frame
		; Pause chose the title. Keep rendering the board through the white fade.
		bsr.w	BlueSpheres_BeginFade
.frame:
		move.w	#Vint_BlueSpheres,(v_vbla_routine).w
		jsr	(Process_Kos_Queue).l
		jsr	(Process_Kos_Module_Queue).l
		jsr	(WaitForVint).l
		addq.w	#1,(BSph_State+BSph_Tick).l
		bsr.w	BlueSpheres_Step
		bsr.w	BlueSpheres_Render
		bsr.w	BlueSpheres_Scroll
		bsr.w	BlueSpheres_ClearStep
		tst.w	(BSph_State+BSph_ExitTimer).l
		beq.w	.next
		subq.b	#1,(BSph_State+BSph_FadeDelay).l
		bpl.w	.fadeWait
		move.b	#9-1,(BSph_State+BSph_FadeDelay).l
		jsr	(Pal_ToWhite).l
.fadeWait:
		subq.w	#1,(BSph_State+BSph_ExitTimer).l
		beq.w	BlueSpheres_Finish
.next:
		bra.w	BlueSpheres_MainLoop

; Layout and reward are independent. Easy/Normal use the fourteen official
; boards, Hard uses generated boards. Until Hidden Palace, campaign rewards
; remain Chaos-only. Only the standalone password game has its own progression.
BlueSpheres_ChooseStage:
		clr.b	(BSph_State+BSph_Reward).l
		clr.b	(BSph_State+BSph_StandaloneRules).l
		moveq	#0,d0
		cmpi.b	#BSph_EntryStandalone,(v_bsph_entry).w
		beq.s	.standalone
		cmpi.b	#BSph_EntryLevelSelect,(v_bsph_entry).w
		bne.s	.normal
		; Consume the override here. The tally and later giant rings are ordinary campaign play.
		clr.b	(v_bsph_entry).w
		move.b	(v_bsph_select).w,d0
		moveq	#1,d1				; RANDOM starts with green on a new game
		cmpi.w	#BSph_StageCount,d0
		bhs.s	.selected
		add.b	d0,d1
		cmpi.b	#ChaosEmerald_Count,d1
		bls.s	.selected
		subq.b	#ChaosEmerald_Count,d1		; S1-S7 use the matching Chaos colour
.selected:
		move.b	d1,(BSph_State+BSph_Reward).l
.return:
		rts
.standalone:
		st	(BSph_State+BSph_StandaloneRules).l
		moveq	#BSph_StageCount,d0
		rts
.normal:
		bsr.w	BlueSpheres_FirstMissingChaos
		cmpi.w	#7,d0
		bhs.s	.noReward
		move.b	d0,d1
		addq.b	#1,d1
		move.b	d1,(BSph_State+BSph_Reward).l
		cmpi.b	#BSph_CampaignOfficial,(v_bsph_campaign_policy).w
		beq.s	.return
		bra.s	.procedural
.noReward:
		cmpi.b	#BSph_CampaignOfficial,(v_bsph_campaign_policy).w
		bne.s	.procedural
		; All seven Chaos Emeralds owned: all fourteen official layouts are
		; eligible, without granting Super Emeralds before Hidden Palace.
		jsr	(RandomNumber).l
		andi.l	#$FFFF,d0
		divu.w	#BSph_StageCount,d0
		swap	d0
		andi.l	#$FFFF,d0
		rts
.procedural:
		moveq	#BSph_StageCount,d0
		rts

; d0 = first missing Blue Spheres stage/palette index, or 7 when all owned.
; v_emldlist uses the shared S1-style color IDs, not S3&K stage order.
BlueSpheres_FirstMissingChaos:
		moveq	#0,d0
		moveq	#0,d1
		move.b	(v_emeralds).w,d1
		cmpi.w	#7,d1
		bhs.s	.all
		moveq	#0,d2
		lea	(v_emldlist).w,a1
		subq.w	#1,d1
		bmi.s	.missing
.owned:
		moveq	#0,d3
		move.b	(a1)+,d3
		bset	d3,d2
		dbf	d1,.owned
.missing:
		lea	BlueSpheres_ChaosIDs(pc),a1
.next:
		moveq	#0,d3
		move.b	(a1,d0.w),d3
		btst	d3,d2
		beq.s	.return
		addq.w	#1,d0
		cmpi.w	#7,d0
		blo.s	.next
.all:
		moveq	#7,d0
.return:
		rts

; Blue Spheres palette/layout order -> shared emerald art/inventory ID.
; Green, yellow/orange, purple, blue, white, red, cyan.
BlueSpheres_ChaosIDs:
		dc.b 3,1,2,0,5,4,6
		even

; d0.l = random canonical 27-bit ID. Only the campaign checks its history.
; Bound RNG retries; linear probing guarantees progress even for a bad seed.
BlueSpheres_ChooseRandom:
		cmpi.b	#BSph_EntryStandalone,(v_bsph_entry).w
		bne.s	.rng
		move.l	(BSph_StandaloneLevel).l,d0
		rts
.rng:
		moveq	#7,d2
.roll:
		jsr	(RandomNumber).l
		move.l	(Vint_runcount).w,d1
		eor.l	d1,d0
		andi.l	#$7FFFFFF,d0
		bsr.w	BlueSpheres_IsCompleted
		tst.w	d1
		beq.s	.return
		dbf	d2,.roll
.probe:
		addq.l	#1,d0
		andi.l	#$7FFFFFF,d0
		bsr.w	BlueSpheres_IsCompleted
		tst.w	d1
		bne.s	.probe
.return:
		rts

; d0.l preserved; d1 = 1 if retired, 0 otherwise. Clobbers a0.
BlueSpheres_IsCompleted:
		move.w	(BSph_CompletedCount).l,d1
		subq.w	#1,d1
		bmi.s	.miss
		lea	(BSph_CompletedIDs).l,a0
.scan:
		cmp.l	(a0)+,d0
		beq.s	.hit
		dbf	d1,.scan
.miss:
		moveq	#0,d1
		rts
.hit:
		moveq	#1,d1
		rts

; Called only after a successful campaign procedural clear.
BlueSpheres_RetireStage:
		move.l	(BSph_State+BSph_LevelNumber).l,d0
		andi.l	#$7FFFFFF,d0
		bsr.w	BlueSpheres_IsCompleted
		tst.w	d1
		bne.s	.return
		move.w	(BSph_CompletedCount).l,d1
		cmpi.w	#BSph_CompletedCapacity,d1
		bhs.s	.return	; defensive bound; a normal campaign cannot exceed it
		lsl.w	#2,d1
		lea	(BSph_CompletedIDs).l,a0
		move.l	d0,(a0,d1.w)
		addq.w	#1,(BSph_CompletedCount).l
.return:
		rts

; d0 = emerald to present (0..6 Chaos, 7..13 Super, 0..7 procedural
; decorative palette). d1 = 1 for Super artwork, 0 otherwise.
BlueSpheres_DisplayEmerald:
		moveq	#0,d0
		moveq	#0,d1
		move.b	(BSph_State+BSph_Reward).l,d0
		beq.s	.layout
		subq.w	#1,d0
		rts
.layout:
		move.b	(BSph_State+BSph_StageIndex).l,d0
		cmpi.w	#7,d0
		blo.s	.return
		cmpi.w	#BSph_StageCount,d0
		bhs.s	.random
		subq.w	#7,d0
		moveq	#1,d1
		rts
.random:
		move.b	(BSph_State+BSph_QuadrantIDs+2).l,d0
		andi.w	#7,d0
.return:
		rts

BlueSpheres_LoadPalette:
		lea	(BlueSpheres_MainPalette).l,a0
		lea	(v_palette_fading).w,a1
		moveq	#31,d0
.copy:
		move.l	(a0)+,(a1)+
		dbf	d0,.copy
		cmpi.w	#PlayerMode_TailsAndTails,(Player_mode).w
		beq.s	.characterPaletteReady
		cmpi.w	#PlayerMode_Knuckles,(Player_mode).w
		blo.s	.characterPaletteReady
		; Original S&K line-0 color patch; both Knuckles modes use it.
		lea	(BlueSpheres_KnucklesPalette).l,a0
		lea	(v_palette_fading+$10).w,a1
		moveq	#3,d0
.knucklesPalette:
		move.l	(a0)+,(a1)+
		dbf	d0,.knucklesPalette
.characterPaletteReady:
		moveq	#0,d0
		move.b	(BSph_State+BSph_StageIndex).l,d0
		cmpi.w	#BSph_StageCount,d0
		bhs.w	.random
		cmpi.w	#7,d0
		blo.w	.index
		addq.w	#1,d0
		bra.w	.index
.random:
		move.b	(BSph_State+BSph_QuadrantIDs+2).l,d0
		andi.w	#$F,d0
.index:
		lsl.w	#2,d0
		lea	(BlueSpheres_PaletteIndex).l,a0
		movea.l	(a0,d0.w),a0
		move.l	a0,(BSph_State+BSph_PalettePtr).l
		lea	(v_palette_fading+$70).w,a1
		moveq	#3,d0
.floor:
		move.l	(a0)+,(a1)+
		dbf	d0,.floor
		move.l	$10(a0),(v_palette_fading+$50).w
		move.w	$14(a0),(v_palette_fading+$54).w
		rts

BlueSpheres_Step:
		tst.w	(BSph_State+BSph_RateTimer).l
		beq.w	.jump
		subq.w	#1,(BSph_State+BSph_RateTimer).l
		bne.w	.jump
		cmpi.w	#$2000,(BSph_State+BSph_Rate).l
		bhs.w	.jump
		addi.w	#$400,(BSph_State+BSph_Rate).l
		move.w	#30*60,(BSph_State+BSph_RateTimer).l
		cmpi.b	#BSph_StageCount,(BSph_State+BSph_StageIndex).l
		blo.w	.tempo
		move.w	#45*60,(BSph_State+BSph_RateTimer).l
.tempo:
		moveq	#0,d0
		move.b	(BSph_State+BSph_Rate).l,d0
		subi.b	#$20,d0
		neg.b	d0
		add.b	d0,d0
		addq.b	#8,d0
		jsr	(ChangeMusicTempo).l
.jump:
		bsr.w	BlueSpheres_Move
		lea	(BSph_State+BSph_Primary).l,a0
		bsr.w	BlueSpheres_AnimatePrimary
		bsr.w	BlueSpheres_Jump
		bsr.w	BlueSpheres_UpdateActors
		bsr.w	BlueSpheres_UpdateMessages
		bsr.w	BlueSpheres_AnimateRings
		tst.w	(BSph_State+BSph_ExitTimer).l
		bne.s	.return	; the fade cannot collect rewards or restart the exit
		bsr.w	BlueSpheres_ProcessContacts
		tst.b	(BSph_State+BSph_Outcome).l
		bne.w	.return
		tst.b	(BSph_State+BSph_Cleared).l
		beq.w	.return
		move.b	#1,(BSph_State+BSph_Outcome).l
.return:
		rts

BlueSpheres_Jump:
		tst.b	(BSph_State+BSph_Outcome).l
		bne.w	BSphOrig_loc_90EE
		move.w	(v_jpadhold1).w,d0
		andi.w	#btnABC,d0
		beq.w	BSphOrig_loc_90EE
		tst.b	(BSph_State+BSph_Jumping).l
		bmi.w	BSphOrig_loc_90EE
		move.b	#1,(BSph_State+BSph_Jumping).l

BSphOrig_loc_90EE:
		move.b	(BSph_State+BSph_Angle).l,d0
		andi.b	#$3F,d0
		bne.w	BSphOrig_loc_9152
		cmpi.b	#1,(BSph_State+BSph_Jumping).l
		bne.w	BSphOrig_loc_911E
		move.l	#-$100000,(BSph_State+BSph_JumpVelocity).l
		move.b	#$80,(BSph_State+BSph_Jumping).l
		move.b	#0,(BSph_State+BSph_Turning).l
		move.w	#SndID_Jump,d0
		jsr	(PlaySound_Special).l

BSphOrig_loc_911E:
		tst.b	(BSph_State+BSph_Jumping).l
		bpl.w	BSphOrig_loc_9152
		move.l	(BSph_State+BSph_JumpHeight).l,d0
		add.l	(BSph_State+BSph_JumpVelocity).l,d0
		bmi.w	BSphOrig_loc_9138
		moveq	#0,d0
		move.l	d0,(BSph_State+BSph_JumpVelocity).l
		move.b	d0,(BSph_State+BSph_Jumping).l

BSphOrig_loc_9138:
		move.w	(BSph_State+BSph_Rate).l,d1
		ext.l	d1
		lsl.l	#4,d1
		add.l	d1,(BSph_State+BSph_JumpVelocity).l
		move.l	d0,(BSph_State+BSph_JumpHeight).l
		swap	d0
		addi.w	#-$800,d0

BSphOrig_loc_9152:
		rts

; S3&K contact scheduling, ring animation and response queue (12124-12261,
; 12759-12876 of upstream sonic3k.asm). Board core calls take a6.
BlueSpheres_Contact:
		lea	(BSph_State+BSph_Board).l,a1
		move.w	(BSph_State+BSph_X).l,d0
		addi.w	#$80,d0
		lsr.w	#8,d0
		andi.w	#$1F,d0
		move.w	(BSph_State+BSph_Y).l,d1
		addi.w	#$80,d1
		lsr.w	#8,d1
		andi.w	#$1F,d1
		lsl.w	#5,d1
		or.b	d0,d1
		lea	(a1,d1.w),a1
		move.b	(a1),d2
		beq.w	BSphOrig_locret_98AE
		cmpi.b	#1,d2
		bne.w	BSphOrig_loc_97AA
		move.w	(BSph_State+BSph_X).l,d0
		or.w	(BSph_State+BSph_Y).l,d0
		andi.w	#$E0,d0
		bne.w	BSphOrig_locret_97A8
		bra.w	BlueSpheres_Fail

BSphOrig_locret_97A8:
		rts
; ---------------------------------------------------------------------------

BSphOrig_loc_97AA:
		cmpi.b	#2,d2
		bne.w	BSphOrig_loc_97C8
		bsr.w	BlueSpheres_FindResponseSlot
		bne.w	BSphOrig_loc_97BE
		move.b	#2,(a2)
		move.l	a1,4(a2)

BSphOrig_loc_97BE:
		move.w	#SndID_BlueSphere,d0
		jmp	(PlaySound).l
; ---------------------------------------------------------------------------

BSphOrig_loc_97C8:
		cmpi.b	#3,d2
		bne.w	BSphOrig_loc_97EE
		tst.b	(BSph_State+BSph_BumperLock).l
		bne.w	BSphOrig_loc_97EE
		move.w	d1,(BSph_State+BSph_Interact).l
		move.b	#1,(BSph_State+BSph_BumperLock).l
		move.b	#0,(BSph_State+BSph_Advancing).l
		move.w	#SndID_Bumper,d0
		jmp	(PlaySound).l	; respect continue-jingle priority
; ---------------------------------------------------------------------------

BSphOrig_loc_97EE:
		cmpi.b	#5,d2
		bne.w	BSphOrig_loc_9822
		tst.b	(BSph_State+BSph_Outcome).l
		bne.w	BSphOrig_loc_9822
		tst.b	(BSph_State+BSph_Jumping).l
		bmi.w	BSphOrig_loc_9822
		move.b	(BSph_State+BSph_Angle).l,d0
		andi.b	#$3F,d0
		bne.w	BSphOrig_loc_9822
		move.l	#$FFE80000,(BSph_State+BSph_JumpVelocity).l
		move.b	#$81,(BSph_State+BSph_Jumping).l
		move.w	#SndID_Spring,d0
		jsr	(PlaySound).l

BSphOrig_loc_9822:
		cmpi.b	#4,d2
		bne.w	BSphOrig_locret_98AE
		bsr.w	BlueSpheres_FindResponseSlot
		bne.w	BSphOrig_locret_98AE
		move.b	#1,(a2)
		move.l	a1,4(a2)

BSphOrig_loc_9838:
		tst.w	(BSph_State+BSph_RingsLeft).l
		beq.w	BSphOrig_loc_984C
		subq.w	#1,(BSph_State+BSph_RingsLeft).l
		bne.w	BSphOrig_loc_984C
		move.w	#SndID_Perfect,d0
		jsr	(PlayMusic).l

BSphOrig_loc_984C:
		addi.w	#1,(BSph_State+BSph_Rings).l
		bset	#7,(BSph_State+BSph_LifeFlags).l
		move.w	#SndID_Ring,d0
		tst.b	(BSph_State+BSph_StandaloneRules).l
		bne.w	BSphOrig_loc_98A6
		cmpi.w	#50,(BSph_State+BSph_Rings).l
		blo.w	BSphOrig_loc_987E
		bset	#0,(BSph_State+BSph_LifeFlags).l
		bne.w	BSphOrig_loc_987E
		addq.b	#1,(v_continues).w
		move.w	#SndID_ContinueJingle,d0
		jmp	(PlaySound).l
; ---------------------------------------------------------------------------

BSphOrig_loc_987E:
		move.w	#SndID_Ring,d0
		cmpi.w	#100,(BSph_State+BSph_Rings).l
		blo.w	BSphOrig_loc_98A6
		bset	#1,(BSph_State+BSph_LifeFlags).l
		beq.w	BSphOrig_loc_98A0
		cmpi.w	#200,(BSph_State+BSph_Rings).l
		blo.w	BSphOrig_loc_98A6
		bset	#2,(BSph_State+BSph_LifeFlags).l
		bne.w	BSphOrig_loc_98A6

BSphOrig_loc_98A0:
		addq.b	#1,(v_lives).w
		move.w	#SndID_RingSpill,d0	; intentional Blue Spheres life-award sound

BSphOrig_loc_98A6:
		jmp	(PlaySound).l
; ---------------------------------------------------------------------------

BSphOrig_locret_98AE:
		rts
BlueSpheres_AnimateRings:
		lea	(BSph_State+BSph_ExtraSprites+7).l,a1
		subq.b	#1,(BSph_State+BSph_RingAnimTimer).l
		bpl.w	BSphOrig_loc_9DC2
		move.b	#7,(BSph_State+BSph_RingAnimTimer).l
		addi.b	#$10,(BSph_State+BSph_RingAnimFrame).l
		cmpi.b	#$30,(BSph_State+BSph_RingAnimFrame).l
		blo.w	BSphOrig_loc_9DC2
		move.b	#0,(BSph_State+BSph_RingAnimFrame).l

BSphOrig_loc_9DC2:
		move.b	(BSph_State+BSph_RingAnimFrame).l,$20(a1)
		rts
; End of function BlueSpheres_AnimateRings


; =============== S U B R O U T I N E =======================================


BlueSpheres_FindResponseSlot:
		lea	(BSph_State+BSph_Response).l,a2
		move.w	#$20-1,d0

BSphOrig_loc_9DD2:
		tst.b	(a2)
		beq.w	BSphOrig_locret_9DDC
		addq.w	#8,a2
		dbf	d0,BSphOrig_loc_9DD2

BSphOrig_locret_9DDC:
		rts
; End of function BlueSpheres_FindResponseSlot


; =============== S U B R O U T I N E =======================================


BlueSpheres_ProcessContacts:
		lea	(BSph_State+BSph_Response).l,a0
		move.w	#$20-1,d7

BSphOrig_loc_9DE6:
		moveq	#0,d0
		move.b	(a0),d0
		beq.w	BSphOrig_loc_9DF4
		lsl.w	#2,d0
		movea.l	BSphOrig_off_9DFC-4(pc,d0.w),a1
		jsr	(a1)

BSphOrig_loc_9DF4:
		addq.w	#8,a0
		dbf	d7,BSphOrig_loc_9DE6
		rts
; End of function BlueSpheres_ProcessContacts

; ---------------------------------------------------------------------------
BSphOrig_off_9DFC:
		dc.l BSphOrig_Touch_SSSprites_Ring
		dc.l BSphOrig_Touch_SSSprites_BlueSphere
; ---------------------------------------------------------------------------

BSphOrig_Touch_SSSprites_Ring:
		subq.b	#1,2(a0)
		bpl.w	BSphOrig_locret_9E2C
		move.b	#5,2(a0)
		moveq	#0,d0
		move.b	3(a0),d0
		addq.b	#1,3(a0)
		movea.l	4(a0),a1
		move.b	BSphOrig_byte_9E2E(pc,d0.w),d0
		move.b	d0,(a1)
		bne.w	BSphOrig_locret_9E2C
		clr.l	(a0)
		clr.l	4(a0)

BSphOrig_locret_9E2C:
		rts
; ---------------------------------------------------------------------------
BSphOrig_byte_9E2E:
		dc.b    6,   7,   8,   9,   0
		even
; ---------------------------------------------------------------------------

BSphOrig_Touch_SSSprites_BlueSphere:
		subq.b	#1,2(a0)
		bpl.w	BSphOrig_locret_9E86
		move.b	#9,2(a0)
		movea.l	4(a0),a1
		cmpi.b	#2,(a1)
		bne.w	BSphOrig_loc_9E62
		lea	(BSph_State).l,a6
		jsr	(BlueSpheres_Decrement).l
		move.b	#$A,(a1)
		jsr	(BlueSpheres_ConvertLoop).l
		tst.w	d1
		beq.w	BSphOrig_locret_9E60
		move.b	#4,(a1)
		clr.l	(a0)
		clr.l	4(a0)
		move.w	#SndID_RingSpill,d0
		jsr	(PlaySound).l

BSphOrig_locret_9E60:
		rts
; ---------------------------------------------------------------------------

BSphOrig_loc_9E62:
		move.b	#0,2(a0)
		move.w	(BSph_State+BSph_X).l,d0
		or.w	(BSph_State+BSph_Y).l,d0
		andi.w	#$E0,d0
		beq.w	BSphOrig_locret_9E86
		cmpi.b	#$A,(a1)
		bne.w	BSphOrig_loc_9E80
		move.b	#1,(a1)

BSphOrig_loc_9E80:
		clr.l	(a0)
		clr.l	4(a0)

BSphOrig_locret_9E86:
		rts
BlueSpheres_CellIndex:
		move.w	(BSph_State+BSph_X).l,d0
		addi.w	#$80,d0
		lsr.w	#8,d0
		andi.w	#$1F,d0
		move.w	(BSph_State+BSph_Y).l,d1
		addi.w	#$80,d1
		lsr.w	#8,d1
		andi.w	#$1F,d1
		lsl.w	#5,d1
		or.w	d1,d0
		rts

BlueSpheres_Scroll:
		move.w	(BSph_State+BSph_X).l,d0
		sub.w	(BSph_State+BSph_PrevX).l,d0
		btst	#6,(BSph_State+BSph_Angle).l
		bne.w	.axis
		move.w	(BSph_State+BSph_Y).l,d0
		sub.w	(BSph_State+BSph_PrevY).l,d0
.axis:
		tst.b	(BSph_State+BSph_Angle).l
		bmi.w	.signed
		neg.w	d0
.signed:
		asr.w	#2,d0
		add.w	d0,(v_scrposy_vdp+2).w
		moveq	#0,d1
		move.b	(BSph_State+BSph_Angle).l,d1
		lsl.w	#2,d1
		move.w	d1,(v_hscrolltablebuffer+2).w
		move.w	(BSph_State+BSph_X).l,(BSph_State+BSph_PrevX).l
		move.w	(BSph_State+BSph_Y).l,(BSph_State+BSph_PrevY).l
		rts

BlueSpheres_Fail:
		st	(BSph_State+BSph_Failed).l
BlueSpheres_BeginExit:
		move.b	#1,(BSph_State+BSph_FadeTimer).l	; spin on natural exits
		bsr.s	BlueSpheres_BeginFade
		move.w	#SndID_Goal,d0
		jmp	(PlaySound_Special).l

BlueSpheres_BeginFade:
		move.b	#4,(BSph_State+BSph_Outcome).l
		st	(BSph_State+BSph_Fade).l
		; Seven simultaneous RGB steps on frames 4,13,...,58. The last one
		; reaches CRAM before the 60-frame S3&K exit hands over to the next scene.
		move.b	#4-1,(BSph_State+BSph_FadeDelay).l
		move.w	#60,(BSph_State+BSph_ExitTimer).l
		rts

; Original S3&K clear sequence: fly away, queue emerald graphics, wait for
; the emerald's approach, then exit at grid-centre contact. Only reward and
; stage-mode boundaries differ from the lock-on game's.
BlueSpheres_ClearStep:
		move.b	(BSph_State+BSph_Outcome).l,d1
		beq.w	BSphClear_locret_9D1C
		subq.b	#1,d1
		bne.w	BSphClear_loc_9C5C
		cmpi.w	#$100,(BSph_State+BSph_ClearTimer).l
		bhs.w	BSphClear_loc_9BA6
		addq.w	#2,(BSph_State+BSph_ClearTimer).l
		cmpi.w	#2,(BSph_State+BSph_ClearTimer).l
		bne.w	BSphClear_loc_9B8C
		move.w	#SndID_AllSpheres,d0
		jsr	(PlayMusic).l

BSphClear_loc_9B8C:
		cmpi.w	#$40,(BSph_State+BSph_ClearTimer).l
		blo.w	BSphClear_locret_9BA4
		addq.w	#1,(BSph_State+BSph_ClearTimer).l
		cmpi.w	#$80,(BSph_State+BSph_ClearTimer).l
		blo.w	BSphClear_locret_9BA4
		addq.w	#1,(BSph_State+BSph_ClearTimer).l

BSphClear_locret_9BA4:
		rts
; ---------------------------------------------------------------------------

BSphClear_loc_9BA6:
		addq.b	#1,(BSph_State+BSph_Outcome).l
		lea	(BSph_State+BSph_Response).l,a1
		moveq	#$100/4-1,d0
.clearResponse:
		clr.l	(a1)+
		dbf	d0,.clearResponse
		lea	(BSph_State+BSph_Board).l,a1
		move.w	#bytesToLcnt($400),d0

BSphClear_loc_9BB2:
		move.l	#0,(a1)+
		dbf	d0,BSphClear_loc_9BB2
		move.b	(BSph_State+BSph_Angle).l,d0
		jsr	(CalcSine).l
		move.w	(BSph_State+BSph_X).l,d2
		move.w	(BSph_State+BSph_Y).l,d3
		asl.w	#3,d0
		asl.w	#3,d1
		sub.w	d0,d2
		sub.w	d1,d3
		lea	(BSph_State+BSph_Board).l,a1
		move.w	d2,d0
		addi.w	#$80,d0
		lsr.w	#8,d0
		andi.w	#$1F,d0
		move.w	d3,d1
		addi.w	#$80,d1
		lsr.w	#8,d1
		andi.w	#$1F,d1
		lsl.w	#5,d1
		or.b	d0,d1
		move.w	d1,(BSph_State+BSph_Interact).l
		move.w	#$800,(BSph_State+BSph_Velocity).l
		move.b	#120,(BSph_State+BSph_EmeraldTimer).l
		bsr.w	BlueSpheres_DisplayEmerald
		move.w	(BSph_State+BSph_Interact).l,d2
		move.b	#$B,(a1,d2.w)
		tst.w	d1
		beq.s	.palette
		move.b	#$D,(a1,d2.w)
.palette:
		lea	(BlueSpheres_EmeraldPalette).l,a1
		lsl.w	#3,d0
		lea	(a1,d0.w),a1
		lea	(v_palette+$64).w,a2
		move.l	(a1)+,(a2)+
		move.l	(a1)+,(a2)+
		lea	(BlueSpheres_ChaosArt).l,a1
		tst.w	d1
		beq.s	BSphClear_loc_9C52
		lea	(BlueSpheres_SuperArt).l,a1

BSphClear_loc_9C52:
		move.w	#ArtTile_BSph_Emerald*tile_size,d2
		jmp	(Queue_Kos_Module).l
; ---------------------------------------------------------------------------

BSphClear_loc_9C5C:
		subq.b	#1,d1
		bne.w	BSphClear_loc_9C80
		tst.w	(Kos_modules_left).w
		bne.w	BSphClear_locret_9C7E
		move.w	#0,(BSph_State+BSph_ClearTimer).l
		subq.b	#1,(BSph_State+BSph_EmeraldTimer).l
		bne.w	BSphClear_locret_9C7E
		addq.b	#1,(BSph_State+BSph_Outcome).l
		move.w	#MusID_Emerald,d0
		jsr	(PlaySound).l

BSphClear_locret_9C7E:
		rts
; ---------------------------------------------------------------------------

BSphClear_loc_9C80:
		subq.b	#1,d1
		bne.w	BSphClear_locret_9D1C
		move.w	(BSph_State+BSph_X).l,d0
		addi.w	#$80,d0
		lsr.w	#8,d0
		andi.w	#$1F,d0
		move.w	(BSph_State+BSph_Y).l,d1
		addi.w	#$80,d1
		lsr.w	#8,d1
		andi.w	#$1F,d1
		lsl.w	#5,d1
		or.b	d0,d1
		cmp.w	(BSph_State+BSph_Interact).l,d1
		bne.w	BSphClear_locret_9D1C
		move.w	(BSph_State+BSph_X).l,d0
		or.w	(BSph_State+BSph_Y).l,d0
		andi.w	#$E0,d0
		bne.w	BSphClear_locret_9D1C
		bra.w	BlueSpheres_BeginExit

BSphClear_locret_9D1C:
		rts

BlueSpheres_Finish:
		cmpi.w	#BlueSpheres,(v_gamemode).w
		bne.s	BlueSpheres_Abort
		cmpi.b	#BSph_EntryStandalone,(v_bsph_entry).w
		bne.s	.campaign
		tst.b	(BSph_State+BSph_Failed).l
		bne.s	.standalone
		tst.b	(BSph_State+BSph_Cleared).l
		beq.s	.standalone
		bsr.w	BlueSpheres_ResultsRun
.standalone:
		jmp	(BlueSpheres_StandaloneFinish).l
.campaign:
		bsr.w	BlueSpheres_Award
		bra.w	BlueSpheres_CampaignTally

BlueSpheres_Abort:
		cmpi.b	#BSph_EntryStandalone,(v_bsph_entry).w
		bne.s	.clearEntry
		jmp	(BlueSpheres_StandaloneReturn).l
.clearEntry:
		clr.b	(v_bsph_entry).w
		; fall through to restore the VDP and return directly

BlueSpheres_ResetVDP:
		jsr	(ResetMusicTempo).l
		disable_ints
		move.w	(v_vdp_buffer1).w,d0
		andi.b	#$BF,d0
		move.w	d0,(vdp_control_port).l
		setHScrollMode HScroll_Line	; shared results/level routines expect line scroll
		move.w	#$8C81,(vdp_control_port).l
		move.w	#$8700,(vdp_control_port).l
		jsr	(ClearScreen).l
		move.w	(v_vdp_buffer1).w,d0
		ori.b	#$40,d0
		move.w	d0,(vdp_control_port).l
		enable_ints
		rts

BlueSpheres_Award:
		clr.b	(v_ss_emerald_collected).w
		tst.b	(v_bsph_entry).w
		bne.s	.return
		tst.b	(BSph_State+BSph_Failed).l
		bne.s	.return
		tst.b	(BSph_State+BSph_Cleared).l
		beq.s	.return
		cmpi.b	#BSph_StageCount,(BSph_State+BSph_StageIndex).l
		blo.s	.reward
		bsr.w	BlueSpheres_RetireStage
.reward:
		moveq	#0,d0
		move.b	(BSph_State+BSph_Reward).l,d0
		beq.s	.return
		subq.w	#1,d0
		cmpi.w	#7,d0
		bhs.s	.return
		lea	BlueSpheres_ChaosIDs(pc),a1
		move.b	(a1,d0.w),d0	; convert stage palette index to shared color ID
		moveq	#0,d1
		move.b	(v_emeralds).w,d1
		cmpi.w	#7,d1
		bhs.s	.return
		lea	(v_emldlist).w,a1
		move.w	d1,d2
		beq.s	.award
		subq.w	#1,d2
.check:
		cmp.b	(a1,d2.w),d0
		beq.s	.return
		dbf	d2,.check
.award:
		move.b	d0,(a1,d1.w)
		addq.b	#1,(v_emeralds).w
		st	(v_ss_emerald_collected).w
.return:
		rts

; S3&K V-int order: palette rotation, controller/palette/SAT DMA, then
; perspective map updates. Inline four-byte plane H-scroll DMA leaves the
; digit/shadow banks intact without mode dispatch during V-int.
BlueSpheres_VBlank:
		tst.b	(BSph_State+BSph_Fade).l
		bne.w	.paletteReady
		bsr.w	BlueSpheres_RotatePalette
.paletteReady:
		stopZ80
		waitZ80
		jsr	(ReadJoypads).l
		writeCRAM	v_palette,0
		writeVRAM	Sprite_Table,vram_sprites
.hscroll:
		writeHScroll HScroll_Plane
.hscrollEnd:
		jsr	(ProcessDMAQueue).l
		startZ80
		bra.w	BlueSpheres_UpdateMap

BlueSpheres_RotatePalette:
		move.w	(BSph_State+BSph_AnimFrame).l,d0
		cmpi.w	#$10,d0
		blo.w	.frame
		tst.b	(BSph_State+BSph_Turning).l
		bpl.w	.return
		moveq	#0,d0
		move.b	(BSph_State+BSph_PaletteFrame).l,d0
.frame:
		andi.w	#$E,d0
		neg.w	d0
		addi.w	#$10,d0
		movea.l	(BSph_State+BSph_PalettePtr).l,a1
		adda.w	d0,a1
		lea	(v_palette+$70).w,a2
		moveq	#3,d0
.loop:
		move.l	(a1)+,(a2)+
		dbf	d0,.loop
.return:
		rts

BlueSpheres_UpdateMap:
		move.w	(BSph_State+BSph_AnimFrame).l,d0
		cmp.b	(BSph_State+BSph_PrevFloor).l,d0
		beq.w	.hud
		move.b	d0,(BSph_State+BSph_PrevFloor).l
		add.w	d0,d0
		lea	BlueSpheres_FloorOffsets(pc),a1
		move.w	(a1,d0.w),d0
		lea	(BSph_FloorRAM).l,a3
		adda.w	d0,a3
		lea	(vdp_data_port).l,a6
		lea	$10E(a3),a1
		move.l	#vdpComm(vram_fg+$19E,VRAM,WRITE),(vdp_control_port).l
		moveq	#9,d1
.top:
		move.w	(a1)+,(a6)
		dbf	d1,.top
		lea	$140(a3),a1
		move.l	#vdpComm(vram_fg+$200,VRAM,WRITE),d0
		moveq	#39,d1
		moveq	#23,d2
		jsr	(PlaneMapToVRAM_H40).l
.hud:
		move.w	(BSph_State+BSph_BlueLeft).l,d1
		cmp.w	(BSph_State+BSph_LastBlue).l,d1
		beq.w	.rings
		move.w	d1,(BSph_State+BSph_LastBlue).l
		move.l	#vdpComm(vram_fg+$86,VRAM,WRITE),d0
		bsr.w	BlueSpheres_DrawNumber
.rings:
		move.w	(BSph_State+BSph_Rings).l,d1
		tst.b	(BSph_State+BSph_StandaloneRules).l
		beq.w	.number
		move.w	(BSph_State+BSph_RingsLeft).l,d1
.number:
		cmp.w	(BSph_State+BSph_LastRings).l,d1
		beq.w	.return
		move.w	d1,(BSph_State+BSph_LastRings).l
		move.l	#vdpComm(vram_fg+$BE,VRAM,WRITE),d0
		bra.w	BlueSpheres_DrawNumber
.return:
		rts

BlueSpheres_DrawNumber:
		lea	(vdp_data_port).l,a6
		lea	BlueSpheres_Decimal(pc),a2
		lea	(BlueSpheres_NumberMap).l,a1
		moveq	#2,d6
.digit:
		moveq	#0,d2
		move.w	(a2)+,d3
.divide:
		sub.w	d3,d1
		bcs.w	.remainder
		addq.w	#1,d2
		bra.w	.divide
.remainder:
		add.w	d3,d1
		lsl.w	#2,d2
		lea	(a1,d2.w),a3
		move.l	d0,(vdp_control_port).l
		move.l	(a3),(a6)
		addi.l	#$800000,d0
		move.l	d0,(vdp_control_port).l
		move.l	$28(a3),(a6)
		addi.l	#$800000,d0
		move.l	d0,(vdp_control_port).l
		move.l	$50(a3),(a6)
		subi.l	#$FC0000,d0
		dbf	d6,.digit
		rts
BlueSpheres_Decimal:
		dc.w 100,10,1
BlueSpheres_FloorOffsets:
		dc.w 0,$8C0,0,$8C0,0,$8C0,0,$8C0
		dc.w 0,$8C0,0,$8C0,0,$8C0,0,$8C0
		dc.w 8*$8C0,7*$8C0,6*$8C0,5*$8C0,4*$8C0,3*$8C0,2*$8C0

; Stage-local player mappings retain their original six-byte pieces.
; Reserve SAT entries for the character(s) before the original sphere pass.
BlueSpheres_Render:
		lea	(Sprite_Table).w,a6
		moveq	#0,d0
		move.b	(v_spritecount).w,d0
		cmpi.w	#Sprite_Table_Max-1,d0
		bhs.w	.links
		move.w	d0,d1
		lsl.w	#3,d0
		addq.b	#1,d1
		move.b	d1,3(a6,d0.w)
.links:
		moveq	#Sprite_Table_Max-1,d7
		bsr.w	BlueSpheres_DrawHUDIcons
		; Earlier SAT links win sprite overlap; tile priority is unchanged.
		; Match Sonic & Tails ordering, inserting the primary tail before the primary body.
		cmpi.w	#PlayerMode_TailsAndTails,(Player_mode).w
		bne.s	.normalActors
		bsr.w	BlueSpheres_DrawTail
		bsr.w	BlueSpheres_DrawTails
		bsr.w	BlueSpheres_DrawPrimaryTail
		bsr.w	BlueSpheres_DrawPrimaryTails
		bra.s	.charactersDone
.normalActors:
		; Preserve the original S3&K ordering for other character modes.
		bsr.w	BlueSpheres_HasCompanion
		beq.w	.drawTails
		cmpi.w	#PlayerMode_Tails,(Player_mode).w
		bne.w	.drawPrimary
.drawTails:
		bsr.w	BlueSpheres_DrawTail
		bsr.w	BlueSpheres_DrawTails
		cmpi.w	#PlayerMode_Tails,(Player_mode).w
		beq.w	.charactersDone
.drawPrimary:
		bsr.w	BlueSpheres_DrawPrimary
.charactersDone:
		moveq	#Sprite_Table_Max-1,d0
		sub.w	d7,d0
		move.b	d0,(v_spritecount).w
		jsr	(BlueSpheres_DrawBoard).l
		tst.w	d7
		bmi.w	.finish
		; S3&K omits fixed shadows during the exit. These sprites darken even white.
		tst.w	(BSph_State+BSph_ExitTimer).l
		bne.s	.finish
		move.w	#$116,(a6)+
		move.b	#$F,(a6)+
		addq.w	#1,a6
		move.w	#make_art_tile(ArtTile_BSph_Shadow,3,1),(a6)+
		move.w	#$110,(a6)+
		subq.w	#1,d7
		bmi.w	.finish
		bsr.w	BlueSpheres_HasCompanion
		bne.w	.finish
		move.w	#$127,(a6)+
		move.b	#$F,(a6)+
		addq.w	#1,a6
		move.w	#make_art_tile(ArtTile_BSph_Shadow,3,1),(a6)+
		move.w	#$110,(a6)+
		subq.w	#1,d7
.finish:
		moveq	#Sprite_Table_Max-1,d0
		sub.w	d7,d0
		move.b	d0,(v_spritecount).w
		tst.w	d7
		bmi.w	.return
		clr.w	(a6)
		clr.b	3(a6)
.return:
		rts

; The original two message objects (S3&K Obj_SStage_8E40).
; Private scene slots replace AllocateObjectAfterCurrent_SpecialStage.
; Draw_Sprite marks the object for the later SAT pass instead of drawing here.
; Timing, independent object states and all four original mappings are retained.
BlueSpheres_InitMessages:
		lea	(BSph_State+BSph_MessageLeft).l,a0
		move.l	#BlueSpheres_MessageInit,(a0)
		lea	(BSph_State+BSph_MessageRight).l,a0
		move.l	#BlueSpheres_MessageInit,(a0)
		bset	#0,$23(a0)
		move.b	#1,$22(a0)
		; The original entry processes its objects once before the first fade.
BlueSpheres_UpdateMessages:
		lea	(BSph_State+BSph_MessageLeft).l,a0
		clr.b	$28(a0)
		movea.l	(a0),a1
		jsr	(a1)
		lea	(BSph_State+BSph_MessageRight).l,a0
		clr.b	$28(a0)
		movea.l	(a0),a1
		jmp	(a1)

BSphMsg_MarkVisible:
		st	$28(a0)
		rts

BlueSpheres_MessageInit:
		move.w	#$120,$24(a0)
		move.w	#$E8,$26(a0)
		move.w	#3*60,$32(a0)
		move.l	#BSphMsg_HoldIntro,(a0)

BSphMsg_HoldIntro:
		tst.w	$32(a0)
		beq.w	BSphMsg_SlideIntro
		subq.w	#1,$32(a0)
		bra.w	BSphMsg_MarkVisible
; ---------------------------------------------------------------------------

BSphMsg_SlideIntro:
		cmpi.w	#$C0,$30(a0)
		blo.w	BSphMsg_loc_8ECA
		move.l	#BSphMsg_WaitPerfect,(a0)
		addq.b	#2,$22(a0)
		tst.w	(BSph_State+BSph_Velocity).l
		bne.w	BSphMsg_loc_8ED0
		move.b	#1,(BSph_State+BSph_Advancing).l
		move.b	#1,(BSph_State+BSph_Started).l
		bra.w	BSphMsg_loc_8ED0
; ---------------------------------------------------------------------------

BSphMsg_loc_8ECA:
		addi.w	#$10,$30(a0)

BSphMsg_loc_8ED0:
		move.w	$30(a0),d0
		btst	#0,$23(a0)
		bne.w	BSphMsg_loc_8EDE
		neg.w	d0

BSphMsg_loc_8EDE:
		addi.w	#$120,d0
		move.w	d0,$24(a0)
		bra.w	BSphMsg_MarkVisible
; ---------------------------------------------------------------------------

BSphMsg_WaitPerfect:
		tst.w	(BSph_State+BSph_RingsLeft).l
		beq.w	BSphMsg_SlidePerfectIn
		rts
; ---------------------------------------------------------------------------

BSphMsg_SlidePerfectIn:
		subi.w	#$10,$30(a0)
		bne.w	BSphMsg_loc_8F08
		move.l	#BSphMsg_HoldPerfect,(a0)
		move.w	#180,$32(a0)

BSphMsg_loc_8F08:
		move.w	$30(a0),d0
		btst	#0,$23(a0)
		bne.w	BSphMsg_loc_8F16
		neg.w	d0

BSphMsg_loc_8F16:
		addi.w	#$120,d0
		move.w	d0,$24(a0)
		bra.w	BSphMsg_MarkVisible
; ---------------------------------------------------------------------------

BSphMsg_HoldPerfect:
		tst.w	$32(a0)
		beq.w	BSphMsg_SlidePerfectOut
		subq.w	#1,$32(a0)
		bra.w	BSphMsg_MarkVisible
; ---------------------------------------------------------------------------

BSphMsg_SlidePerfectOut:
		cmpi.w	#$C0,$30(a0)
		bhs.w	BSphMsg_loc_8F42
		addi.w	#$10,$30(a0)

BSphMsg_loc_8F42:
		move.w	$30(a0),d0
		btst	#0,$23(a0)
		bne.w	BSphMsg_loc_8F50
		neg.w	d0

BSphMsg_loc_8F50:
		addi.w	#$120,d0
		move.w	d0,$24(a0)
		bra.w	BSphMsg_MarkVisible
; ---------------------------------------------------------------------------

; Original HUD icons, followed by the two message objects. Rendering never
; advances their state (including during fade-in or pause).
BlueSpheres_DrawHUDIcons:
		moveq	#0,d0
		lea	(Map_SSIcons_).l,a3
		move.w	#make_art_tile(ArtTile_BSph_Icons,2,1),d6
		move.w	#$120,d2
		move.w	#$94,d3
		bsr.w	BlueSpheres_DrawMapping
BlueSpheres_DrawMessages:
		lea	(BSph_State+BSph_MessageLeft).l,a0
		bsr.w	BlueSpheres_DrawMessage
		lea	(BSph_State+BSph_MessageRight).l,a0
BlueSpheres_DrawMessage:
		tst.b	$28(a0)
		beq.w	.return
		moveq	#0,d0
		move.b	$22(a0),d0
		lea	(Map_GetBlueSpheres_).l,a3
		move.w	#make_art_tile(ArtTile_BSph_Intro,1,1),d6
		move.w	$24(a0),d2
		move.w	$26(a0),d3
		bra.w	BlueSpheres_DrawMapping
.return:
		rts

; Original S3&K actor-local scratch layout is preserved in private records.
; Only projected X/Y and animation frame are handed to Mystic Island's SAT/DPLC.
BlueSpheres_InitActors:
		lea	(BSph_State+BSph_Primary).l,a0
		move.w	#$A0,$30(a0)
		move.w	#$70,$32(a0)
		move.w	#-$800,$36(a0)
		move.b	#1,$22(a0)
		lea	(BSph_State+BSph_Companion).l,a0
		move.w	#$A0,$30(a0)
		move.w	#$70,$32(a0)
		move.w	#-$800,$36(a0)
		move.w	#-$20,$38(a0)
		move.b	#1,$22(a0)
		move.b	#1,(BSph_State+BSph_Tail+$22).l
		move.b	#1,(BSph_State+BSph_PrimaryTail+$22).l
		bsr.w	BlueSpheres_ProjectActors
		bra.w	BlueSpheres_TickTails

; The primary player's movement and jump are performed in BlueSpheres_Step.
; Companion input/auto-jump and tail animation are the upstream routines.
BlueSpheres_HasCompanion:
		tst.w	(Player_mode).w
		beq.s	.return
		cmpi.w	#PlayerMode_KnucklesAndTails,(Player_mode).w
		beq.s	.return
		cmpi.w	#PlayerMode_TailsAndTails,(Player_mode).w
.return:	rts

BlueSpheres_UpdateActors:
		bsr.w	BlueSpheres_ProjectActors
		bsr.s	BlueSpheres_HasCompanion
		bne.w	.single
		lea	(BSph_State+BSph_Companion).l,a0
		bsr.w	BlueSpheres_CompanionTick
		bra.s	.tail
.single:
		cmpi.w	#PlayerMode_Tails,(Player_mode).w
		bne.s	.return
.tail:
		bra.s	BlueSpheres_TickTails
.return:
		rts
BlueSpheres_TickTails:
		lea	(BSph_State+BSph_Tail).l,a0
		bsr.w	BlueSpheres_TailTick
		cmpi.w	#PlayerMode_TailsAndTails,(Player_mode).w
		bne.s	.return
		lea	(BSph_State+BSph_PrimaryTail).l,a0
		bra.w	BlueSpheres_TailTick
.return:
		rts

BlueSpheres_ProjectActors:
		bsr.w	BlueSpheres_LoadScalars
		lea	(BSph_State+BSph_Primary).l,a0
		move.w	(BSph_State+BSph_JumpHeight).l,d0
		addi.w	#-$800,d0
		move.w	d0,$36(a0)
		bsr.w	BlueSpheres_ProjectActor
		lea	(BSph_State+BSph_Companion).l,a0
		bra.w	BlueSpheres_ProjectActor

BlueSpheres_AnimatePrimary:
		moveq	#$C,d0
		move.w	(BSph_State+BSph_Velocity).l,d1
		beq.w	BSphPlayer_loc_90A8
		asr.w	#5,d1
		add.w	d1,$20(a0)
		moveq	#0,d0
		move.b	$20(a0),d0
		bpl.w	BSphPlayer_loc_909E
		addi.b	#$C,d0
		bra.w	BSphPlayer_loc_90A8
; ---------------------------------------------------------------------------

BSphPlayer_loc_909E:
		cmpi.b	#$C,d0
		blo.w	BSphPlayer_loc_90A8
		subi.b	#$C,d0

BSphPlayer_loc_90A8:
		move.b	d0,$20(a0)
		lea	(BSphPlayer_byte_91E8).l,a1
		tst.b	(BSph_State+BSph_Jumping).l
		bpl.w	BSphPlayer_loc_90CC
		lea	(BSphPlayer_byte_91F6).l,a1
		move.w	(BSph_State+BSph_Velocity).l,d1
		bne.w	BSphPlayer_loc_90CC
		move.b	(BSph_State+BSph_Tick+1).l,d0
		andi.w	#3,d0

BSphPlayer_loc_90CC:
		move.b	(a1,d0.w),$22(a0)
		rts
BlueSpheres_CompanionTick:
		moveq	#$C,d0
		move.w	(BSph_State+BSph_Velocity).l,d1
		beq.w	BSphPlayer_loc_92A0
		asr.w	#5,d1
		add.w	d1,$20(a0)
		moveq	#0,d0
		move.b	$20(a0),d0
		bpl.w	BSphPlayer_loc_9296
		addi.b	#$C,d0
		bra.w	BSphPlayer_loc_92A0
; ---------------------------------------------------------------------------

BSphPlayer_loc_9296:
		cmpi.b	#$C,d0
		blo.w	BSphPlayer_loc_92A0
		subi.b	#$C,d0

BSphPlayer_loc_92A0:
		move.b	d0,$20(a0)
		lea	(BSphPlayer_byte_91E8).l,a1
		tst.b	(BSph_State+BSph_JumpingP2).l
		beq.w	BSphPlayer_loc_92C4
		lea	(BSphPlayer_byte_9204).l,a1
		move.w	(BSph_State+BSph_Velocity).l,d1
		bne.w	BSphPlayer_loc_92C4
		move.b	(BSph_State+BSph_Tick+1).l,d0
		andi.w	#3,d0

BSphPlayer_loc_92C4:
		move.b	(a1,d0.w),$22(a0)
		bsr.w	BSphPlayer_sub_9402
		cmpi.b	#5,$44(a0)
		bne.w	BSphPlayer_loc_9304
		tst.b	(BSph_State+BSph_Outcome).l
		bne.w	BSphPlayer_loc_9304
		tst.b	(BSph_State+BSph_JumpingP2).l
		bmi.w	BSphPlayer_loc_9304
		move.b	(BSph_State+BSph_Angle).l,d0
		andi.b	#$3F,d0
		bne.w	BSphPlayer_loc_9304
		move.l	#$FFE80000,$40(a0)
		move.b	#$81,(BSph_State+BSph_JumpingP2).l
		move.w	#SndID_Spring,d0
		jsr	(PlaySound).l

BSphPlayer_loc_9304:
		bsr.w	BSphPlayer_sub_937C
		andi.w	#btnABC,d0
		beq.w	BSphPlayer_loc_932A
		tst.b	(BSph_State+BSph_JumpingP2).l
		bne.w	BSphPlayer_loc_932A
		move.l	#$FFF00000,$40(a0)
		move.b	#$80,(BSph_State+BSph_JumpingP2).l
		move.w	#SndID_Jump,d0
		jsr	(PlaySound_Special).l

BSphPlayer_loc_932A:
		tst.b	(BSph_State+BSph_JumpingP2).l
		bpl.w	BSphPlayer_loc_935E
		move.l	$3C(a0),d0
		add.l	$40(a0),d0
		bmi.w	BSphPlayer_loc_9344
		moveq	#0,d0
		move.l	d0,$40(a0)
		move.b	d0,(BSph_State+BSph_JumpingP2).l

BSphPlayer_loc_9344:
		move.w	(BSph_State+BSph_Rate).l,d1
		ext.l	d1
		lsl.l	#4,d1
		add.l	d1,$40(a0)
		move.l	d0,$3C(a0)
		swap	d0
		addi.w	#-$800,d0
		move.w	d0,$36(a0)

BSphPlayer_loc_935E:
		bra.w	BlueSpheres_ProjectActor
BSphPlayer_sub_937C:
		move.w	(BSph_State+BSph_HistoryIndex).l,d0
		lea	(BSph_State+BSph_History).l,a1
		lea	(a1,d0.w),a1
		move.w	(v_jpadhold1).w,(a1)
		move.b	(BSph_State+BSph_Jumping).l,2(a1)
		addq.b	#4,(BSph_State+BSph_HistoryIndex+1).l
		move.b	(v_jpadhold2).w,d0
		andi.b	#$7F,d0
		beq.w	BSphPlayer_loc_93A6
		move.w	#600,(BSph_State+BSph_TailsIdle).l

BSphPlayer_loc_93A6:
		tst.w	(BSph_State+BSph_TailsIdle).l
		beq.w	BSphPlayer_loc_93B6
		subq.w	#1,(BSph_State+BSph_TailsIdle).l
		move.w	(v_jpadhold2).w,d0
		rts
; ---------------------------------------------------------------------------

BSphPlayer_loc_93B6:
		lea	(BSph_State+BSph_History).l,a1
		move.w	#4,d1
		lsl.b	#2,d1
		move.w	(BSph_State+BSph_HistoryIndex).l,d0
		sub.b	d1,d0
		move.b	2(a1,d0.w),d2
		subq.b	#4,d0
		move.b	2(a1,d0.w),d1
		moveq	#0,d0
		cmpi.b	#-$7F,d2
		beq.w	BSphPlayer_locret_93E0
		tst.b	d1
		bpl.w	BSphPlayer_locret_93E0
		move.w	#$70,d0

BSphPlayer_locret_93E0:
		rts
BSphPlayer_sub_9402:
		lea	(BSph_State+BSph_Board).l,a1
		move.w	(BSph_State+BSph_X).l,d0
		addi.w	#$80,d0
		lsr.w	#8,d0
		andi.w	#$1F,d0
		move.w	(BSph_State+BSph_Y).l,d1
		addi.w	#$80,d1
		lsr.w	#8,d1
		andi.w	#$1F,d1
		lsl.w	#5,d1
		or.b	d0,d1
		lea	(a1,d1.w),a1
		lea	$44(a0),a2
		move.b	1(a2),(a2)
		move.b	2(a2),1(a2)
		move.b	3(a2),2(a2)
		move.b	(a1),3(a2)
		rts
BlueSpheres_TailTick:
		lea	(BSph_State+BSph_Primary).l,a1
		cmpa.l	#BSph_State+BSph_PrimaryTail,a0
		beq.w	.parent
		cmpi.w	#PlayerMode_Tails,(Player_mode).w
		beq.w	.parent
		lea	(BSph_State+BSph_Companion).l,a1
.parent:
		move.w	$24(a1),$24(a0)
		move.w	$26(a1),$26(a0)
		move.w	#$2AAA,d0
		move.w	(BSph_State+BSph_Velocity).l,d1
		bmi.w	BSphPlayer_loc_94A4
		add.w	d1,d0

BSphPlayer_loc_94A4:
		add.w	d0,$20(a0)
		bcc.w	BSphPlayer_loc_94BC
		move.b	$22(a0),d0
		addq.b	#1,d0
		cmpi.b	#$F,d0
		blo.w	BSphPlayer_loc_94B8
		moveq	#1,d0

BSphPlayer_loc_94B8:
		move.b	d0,$22(a0)

BSphPlayer_loc_94BC:
		rts
BlueSpheres_LoadScalars:
		move.w	(BSph_State+BSph_ScalarIndex2).l,d0
		lea	(BSph_State+BSph_ScalarResult2).l,a1
		bsr.w	BSphPlayer_GetScalars2
		move.w	(BSph_State+BSph_ScalarIndex1).l,d0
		lea	(BSph_State+BSph_ScalarResult1).l,a1
		bsr.w	BSphPlayer_GetScalars2
		move.w	(BSph_State+BSph_ScalarIndex0).l,d0
		lea	(BSph_State+BSph_ScalarResult0).l,a1
		bsr.w	BSphPlayer_GetScalars2
		move.w	#$E0,d0
		lea	(BSph_State+BSph_ScalarResult3).l,a1
		bra.w	BSphPlayer_GetScalars2
; End of function BlueSpheres_LoadScalars


; =============== S U B R O U T I N E =======================================


BlueSpheres_ProjectActor:
		move.w	$34(a0),d1
		move.w	$36(a0),d2
		move.w	$38(a0),d0
		bsr.w	BSphPlayer_sub_A1DC
		bsr.w	BSphPlayer_sub_A1B2
		bsr.w	BSphPlayer_sub_A188
		addi.w	#$100,d0
		addi.w	#$980,d2
		bsr.w	BSphPlayer_sub_A206
		ext.l	d1
		lsl.l	#8,d1
		divs.w	d0,d1
		ext.l	d2
		lsl.l	#8,d2
		divs.w	d0,d2
		add.w	$30(a0),d1
		move.w	d1,$24(a0)
		add.w	$32(a0),d2
		move.w	d2,$26(a0)
		rts
BSphPlayer_sub_A188:
		swap	d0
		move.w	d1,d3
		move.w	d2,d4
		move.w	(BSph_State+BSph_ScalarResult2).l,d0
		muls.w	d0,d3
		muls.w	d0,d4
		move.w	(BSph_State+BSph_ScalarResult2+2).l,d0
		muls.w	d0,d1
		muls.w	d0,d2
		sub.l	d4,d1
		add.l	d1,d1
		add.l	d1,d1
		swap	d1
		add.l	d3,d2
		add.l	d2,d2
		add.l	d2,d2
		swap	d2
		swap	d0
		rts
; End of function BSphPlayer_sub_A188


; =============== S U B R O U T I N E =======================================


BSphPlayer_sub_A1B2:
		swap	d2
		move.w	d0,d3
		move.w	d1,d4
		move.w	(BSph_State+BSph_ScalarResult1).l,d2
		muls.w	d2,d3
		muls.w	d2,d4
		move.w	(BSph_State+BSph_ScalarResult1+2).l,d2
		muls.w	d2,d0
		muls.w	d2,d1
		sub.l	d4,d0
		add.l	d0,d0
		add.l	d0,d0
		swap	d0
		add.l	d3,d1
		add.l	d1,d1
		add.l	d1,d1
		swap	d1
		swap	d2
		rts
; End of function BSphPlayer_sub_A1B2


; =============== S U B R O U T I N E =======================================


BSphPlayer_sub_A1DC:
		swap	d1
		move.w	d0,d3
		move.w	d2,d4
		move.w	(BSph_State+BSph_ScalarResult0).l,d1
		muls.w	d1,d3
		muls.w	d1,d4
		move.w	(BSph_State+BSph_ScalarResult0+2).l,d1
		muls.w	d1,d0
		muls.w	d1,d2
		sub.l	d4,d0
		add.l	d0,d0
		add.l	d0,d0
		swap	d0
		add.l	d3,d2
		add.l	d2,d2
		add.l	d2,d2
		swap	d2
		swap	d1
		rts
; End of function BSphPlayer_sub_A1DC


; =============== S U B R O U T I N E =======================================


BSphPlayer_sub_A206:
		swap	d1
		move.w	d0,d3
		move.w	d2,d4
		move.w	(BSph_State+BSph_ScalarResult3).l,d1
		muls.w	d1,d3
		muls.w	d1,d4
		move.w	(BSph_State+BSph_ScalarResult3+2).l,d1
		muls.w	d1,d0
		muls.w	d1,d2
		sub.l	d4,d0
		add.l	d0,d0
		add.l	d0,d0
		swap	d0
		add.l	d3,d2
		add.l	d2,d2
		add.l	d2,d2
		swap	d2
		swap	d1
		rts
; End of function BSphPlayer_sub_A206


; =============== S U B R O U T I N E =======================================


BSphPlayer_sub_A230:
		add.w	d0,d0
		addi.w	#$80,d0
		andi.w	#$1FE,d0
		move.w	BSphPlayer_ScalarTable2(pc,d0.w),d1
		subi.w	#$80,d0
		andi.w	#$1FE,d0
		move.w	BSphPlayer_ScalarTable2(pc,d0.w),d0
		rts
; End of function BSphPlayer_sub_A230


; =============== S U B R O U T I N E =======================================


BSphPlayer_GetScalars2:
		add.w	d0,d0
		andi.w	#$1FE,d0
		move.w	BSphPlayer_ScalarTable2(pc,d0.w),(a1)+
		addi.w	#$80,d0
		andi.w	#$1FE,d0
		move.w	BSphPlayer_ScalarTable2(pc,d0.w),(a1)+
		rts
BSphPlayer_ScalarTable2:
		binclude "Bonus & Special Stages/Blue Spheres/Scalars.bin"
		even
BSphPlayer_byte_91E8:
		dc.b    2,   6,   7,   8,   7,   6,   2,   3,   4,   5,   4,   3,   1,   0
BSphPlayer_byte_91F6:
		dc.b    9,  $B,  $A,  $B,   9,  $B,  $A,  $B,   9,  $B,  $A,  $B,  $B,   0
BSphPlayer_byte_9204:
		dc.b    9,  $A,  $B,   9,  $A,  $B,   9,  $A,  $B,   9,  $A,  $B,  $B,   0
		even
BlueSpheres_DrawPrimary:
		cmpi.w	#PlayerMode_TailsAndTails,(Player_mode).w
		beq.w	BlueSpheres_DrawPrimaryTails
		cmpi.w	#PlayerMode_Knuckles,(Player_mode).w
		bhs.w	BlueSpheres_DrawKnuckles
BlueSpheres_DrawSonic:
		lea	(BSph_State+BSph_Primary).l,a4
		moveq	#0,d0
		move.b	$22(a4),d0
		lea	(BSph_State+BSph_SonicFrame).l,a0
		lea	(PLC_SStageSonic).l,a2
		move.l	#BlueSpheres_SonicArt,d6
		move.w	#ArtTile_BSph_Sonic*tile_size,d4
		bsr.w	BlueSpheres_DPLC
		lea	(BSph_State+BSph_Primary).l,a4
		moveq	#0,d0
		move.b	$22(a4),d0
		lea	(Map_SStageSonic_).l,a3
		move.w	#make_art_tile(ArtTile_BSph_Sonic,0,1),d6
		bra.w	BlueSpheres_DrawActorMapping

BlueSpheres_DrawKnuckles:
		lea	(BSph_State+BSph_Primary).l,a4
		moveq	#0,d0
		move.b	$22(a4),d0
		lea	(BSph_State+BSph_SonicFrame).l,a0	; shared primary DPLC cache
		lea	(PLC_SStageKnuckles).l,a2
		move.l	#BlueSpheres_KnucklesArt,d6
		move.w	#ArtTile_BSph_Knuckles*tile_size,d4
		bsr.w	BlueSpheres_DPLC
		lea	(BSph_State+BSph_Primary).l,a4
		moveq	#0,d0
		move.b	$22(a4),d0
		lea	(Map_SStageKnuckles_).l,a3
		move.w	#make_art_tile(ArtTile_BSph_Knuckles,0,1),d6
		bra.w	BlueSpheres_DrawActorMapping

BlueSpheres_DrawPrimaryTails:
		lea	(BSph_State+BSph_Primary).l,a4
		lea	(BSph_State+BSph_SonicFrame).l,a0
		move.w	#ArtTile_BSph_Sonic*tile_size,d4
		bra.s	BlueSpheres_DrawTailsBody
BlueSpheres_DrawTails:
		lea	(BSph_State+BSph_Primary).l,a4
		cmpi.w	#PlayerMode_Tails,(Player_mode).w
		beq.s	.primary
		lea	(BSph_State+BSph_Companion).l,a4
.primary:
		lea	(BSph_State+BSph_TailsFrame).l,a0
		move.w	#ArtTile_BSph_Tails*tile_size,d4
BlueSpheres_DrawTailsBody:
		lea	(PLC_SStageTails).l,a2
		move.l	#BlueSpheres_TailsArt,d6
		lea	(Map_SStageTails_).l,a3
		bra.s	BlueSpheres_DrawFoxPart

BlueSpheres_DrawPrimaryTail:
		lea	(BSph_State+BSph_PrimaryTail).l,a4
		lea	(BSph_State+BSph_PrimaryTailFrame).l,a0
		move.w	#ArtTile_BSph_PrimaryTail*tile_size,d4
		bra.s	BlueSpheres_DrawTailPart
BlueSpheres_DrawTail:
		lea	(BSph_State+BSph_Tail).l,a4
		lea	(BSph_State+BSph_TailFrame).l,a0
		move.w	#ArtTile_BSph_TailsTail*tile_size,d4
BlueSpheres_DrawTailPart:
		lea	(PLC_SStageTailstails).l,a2
		move.l	#BlueSpheres_TailArt,d6
		lea	(Map_SStageTailstails_).l,a3
BlueSpheres_DrawFoxPart:
		; Preserve the selected record, mapping and base while the DPLC
		; advances its destination. Both tails use independent cache bytes.
		movem.l	d4/a3-a4,-(sp)
		moveq	#0,d0
		move.b	$22(a4),d0
		bsr.w	BlueSpheres_DPLC
		movem.l	(sp)+,d4/a3-a4
		moveq	#0,d0
		move.b	$22(a4),d0
		move.w	d4,d6
		lsr.w	#5,d6
		ori.w	#$A000,d6
BlueSpheres_DrawActorMapping:
		move.w	$24(a4),d2
		addi.w	#$80,d2
		move.w	$26(a4),d3
		addi.w	#$80,d3
		bra.w	BlueSpheres_DrawMapping


BlueSpheres_DPLC:
		cmp.b	(a0),d0
		beq.w	.return
		move.b	d0,(a0)
		add.w	d0,d0
		adda.w	(a2,d0.w),a2
		move.w	(a2)+,d5
		subq.w	#1,d5
		bmi.w	.return
.next:
		moveq	#0,d1
		move.w	(a2)+,d1
		move.w	d1,d3
		lsr.w	#8,d3
		andi.w	#$F0,d3
		addi.w	#$10,d3
		andi.w	#$FFF,d1
		lsl.l	#5,d1
		add.l	d6,d1
		move.w	d4,d2
		add.w	d3,d4
		add.w	d3,d4
		jsr	(QueueDMATransfer).l
		dbf	d5,.next
.return:
		rts

BlueSpheres_DrawMapping:
		tst.w	d7
		bmi.w	.return
		add.w	d0,d0
		adda.w	(a3,d0.w),a3
		move.w	(a3)+,d1
		subq.w	#1,d1
		bmi.w	.return
.piece:
		move.b	(a3)+,d0
		ext.w	d0
		add.w	d3,d0
		move.w	d0,(a6)+
		move.b	(a3)+,(a6)+
		addq.w	#1,a6
		move.w	(a3)+,d0
		add.w	d6,d0
		move.w	d0,(a6)+
		move.w	(a3)+,d0
		add.w	d2,d0
		andi.w	#$1FF,d0
		bne.w	.x
		moveq	#1,d0
.x:
		move.w	d0,(a6)+
		subq.w	#1,d7
		dbmi	d1,.piece
.return:
		rts

; Original grid-aligned movement and bumper handling, with Mystic Island input.
BlueSpheres_Move:
		tst.b	(BSph_State+BSph_FadeTimer).l
		beq.w	BSph_Move_Normal
		cmpi.b	#$61,(BSph_State+BSph_FadeTimer).l
		bhs.w	BSphClear_loc_959A
		moveq	#8,d1
		add.b	d1,(BSph_State+BSph_Angle).l
		addq.b	#1,(BSph_State+BSph_FadeTimer).l
		rts
; ---------------------------------------------------------------------------

BSphClear_loc_959A:
		move.w	(BSph_State+BSph_X).l,d0
		or.w	(BSph_State+BSph_Y).l,d0
		andi.w	#$E0,d0
		beq.w	BSph_Move_Normal
		move.b	#0,(BSph_State+BSph_FadeTimer).l

BSph_Move_Normal:
		move.w	(BSph_State+BSph_X).l,d3
		btst	#6,(BSph_State+BSph_Angle).l
		bne.w	BSph_Move_loc_95BE
		move.w	(BSph_State+BSph_Y).l,d3

BSph_Move_loc_95BE:
		moveq	#0,d2
		move.b	(BSph_State+BSph_Turning).l,d1
		beq.w	BSph_Move_loc_95F4
		andi.w	#$E0,d3
		bne.w	BSph_Move_loc_95F4
		tst.b	(BSph_State+BSph_Jumping).l
		bmi.w	BSph_Move_loc_9600
		add.b	d1,(BSph_State+BSph_Angle).l
		move.b	(BSph_State+BSph_Angle).l,d0
		andi.b	#$3F,d0
		bne.w	BSph_Move_locret_972C
		move.b	#0,(BSph_State+BSph_Turning).l
		tst.w	(BSph_State+BSph_Velocity).l
		beq.w	BSph_Move_loc_95F4
		move.b	#1,(BSph_State+BSph_TurnLock).l

BSph_Move_loc_95F4:
		andi.w	#$E0,d3
		beq.w	BSph_Move_loc_9600
		move.b	#0,(BSph_State+BSph_TurnLock).l

BSph_Move_loc_9600:
		move.b	(v_jpadhold1).w,d1
		move.w	(BSph_State+BSph_Velocity).l,d2
		tst.b	(BSph_State+BSph_Outcome).l
		bne.w	BSph_Move_loc_96FA
		tst.b	(BSph_State+BSph_BumperLock).l
		bne.w	BSph_Move_loc_9658
		btst	#bitUp,d1
		beq.w	BSph_Move_loc_9628
		move.b	#1,(BSph_State+BSph_Advancing).l
		move.b	#1,(BSph_State+BSph_Started).l

BSph_Move_loc_9628:
		tst.b	(BSph_State+BSph_Advancing).l
		bne.w	BSph_Move_loc_964A
		tst.b	(BSph_State+BSph_Started).l
		beq.w	BSph_Move_loc_9658
		tst.w	d2
		bpl.w	BSph_Move_loc_964A
		move.w	(BSph_State+BSph_Rate).l,d3
		neg.w	d3
		subi.w	#$200,d2
		cmp.w	d3,d2
		bgt.w	BSph_Move_loc_9658
		move.w	d3,d2
		bra.w	BSph_Move_loc_9658
; ---------------------------------------------------------------------------

BSph_Move_loc_964A:
		move.w	(BSph_State+BSph_Rate).l,d3
		addi.w	#$200,d2
		cmp.w	d3,d2
		blt.w	BSph_Move_loc_9658
		move.w	d3,d2

BSph_Move_loc_9658:
		tst.b	(BSph_State+BSph_TurnLock).l
		bne.w	BSph_Move_loc_9676
		btst	#bitL,d1
		beq.w	BSph_Move_loc_966A
		move.b	#4,(BSph_State+BSph_Turning).l

BSph_Move_loc_966A:
		btst	#bitR,d1
		beq.w	BSph_Move_loc_9676
		move.b	#-4,(BSph_State+BSph_Turning).l

BSph_Move_loc_9676:
		move.w	d2,(BSph_State+BSph_Velocity).l
		tst.b	(BSph_State+BSph_BumperLock).l
		beq.w	BSph_Move_loc_96FA
		move.w	(BSph_State+BSph_X).l,d0
		btst	#6,(BSph_State+BSph_Angle).l
		bne.w	BSph_Move_loc_9690
		move.w	(BSph_State+BSph_Y).l,d0

BSph_Move_loc_9690:
		andi.w	#$E0,d0
		bne.w	BSph_Move_loc_96D4
		move.w	(BSph_State+BSph_X).l,d0
		addi.w	#$80,d0
		lsr.w	#8,d0
		andi.w	#$1F,d0
		move.w	(BSph_State+BSph_Y).l,d1
		addi.w	#$80,d1
		lsr.w	#8,d1
		andi.w	#$1F,d1
		lsl.w	#5,d1
		or.b	d0,d1
		cmp.w	(BSph_State+BSph_Interact).l,d1
		beq.w	BSph_Move_loc_96D4
		move.b	#0,(BSph_State+BSph_BumperLock).l
		move.w	(BSph_State+BSph_Rate).l,d2
		tst.w	(BSph_State+BSph_Velocity).l
		bmi.w	BSph_Move_loc_96CE
		neg.w	d2

BSph_Move_loc_96CE:
		move.w	d2,(BSph_State+BSph_Velocity).l
		rts
; ---------------------------------------------------------------------------

BSph_Move_loc_96D4:
		move.w	(BSph_State+BSph_Velocity).l,d2
		bne.w	BSph_Move_loc_96F8
		move.b	#0,(BSph_State+BSph_BumperLock).l
		move.b	#1,(BSph_State+BSph_Advancing).l
		move.w	(BSph_State+BSph_Rate).l,d2
		tst.w	(BSph_State+BSph_Velocity).l
		bmi.w	BSph_Move_loc_96F2
		neg.w	d2

BSph_Move_loc_96F2:
		move.w	d2,(BSph_State+BSph_Velocity).l
		bra.w	BSph_Move_loc_96FA
; ---------------------------------------------------------------------------

BSph_Move_loc_96F8:
		neg.w	d2

BSph_Move_loc_96FA:
		cmpi.b	#$81,(BSph_State+BSph_Jumping).l
		bne.w	BSph_Move_loc_9704
		add.w	d2,d2

BSph_Move_loc_9704:
		move.b	(BSph_State+BSph_Angle).l,d0
		jsr	(CalcSine).l
		muls.w	d2,d0
		muls.w	d2,d1
		swap	d0
		sub.w	d0,(BSph_State+BSph_X).l
		swap	d1
		sub.w	d1,(BSph_State+BSph_Y).l
		tst.b	(BSph_State+BSph_Jumping).l
		bmi.w	BSph_Move_locret_972C
		tst.b	(BSph_State+BSph_Outcome).l
		bne.w	BSph_Move_locret_972C
		bsr.w	BlueSpheres_Contact

BSph_Move_locret_972C:
		rts

BlueSpheres_SpriteTypes:
		dc.l Map_SStageSphere_
		dc.w make_art_tile(ArtTile_BSph_Sphere,0,1),$0
		dc.l Map_SStageSphere_
		dc.w make_art_tile(ArtTile_BSph_Sphere,0,1),$0
		dc.l Map_SStageSphere_
		dc.w make_art_tile(ArtTile_BSph_Sphere,2,1),$0
		dc.l Map_SStageSphere_
		dc.w make_art_tile(ArtTile_BSph_Sphere,1,1),$0
		dc.l Map_SStageRing_
		dc.w make_art_tile(ArtTile_BSph_Ring,2,1),$0
		dc.l Map_SStageSphere_
		dc.w make_art_tile(ArtTile_BSph_Sphere,3,1),$0
		dc.l Map_SStageRing_
		dc.w make_art_tile(ArtTile_BSph_Ring,2,1),$8030
		dc.l Map_SStageRing_
		dc.w make_art_tile(ArtTile_BSph_Ring,2,1),$8031
		dc.l Map_SStageRing_
		dc.w make_art_tile(ArtTile_BSph_Ring,2,1),$8032
		dc.l Map_SStageRing_
		dc.w make_art_tile(ArtTile_BSph_Ring,2,1),$8033
		dc.l Map_SStageSphere_
		dc.w make_art_tile(ArtTile_BSph_Sphere,2,1),$0
		dc.l Map_SStageChaosEmerald_
		dc.w make_art_tile(ArtTile_BSph_Emerald,3,1),$0
		dc.l Map_SStageSphere_
		dc.w make_art_tile(ArtTile_BSph_Sphere,2,1),$0
		dc.l Map_SStageSuperEmerald_
		dc.w make_art_tile(ArtTile_BSph_Emerald,3,1),$0

BlueSpheres_PaletteIndex:
		dc.l BlueSpheres_Pal0
		dc.l BlueSpheres_Pal1
		dc.l BlueSpheres_Pal2
		dc.l BlueSpheres_Pal3
		dc.l BlueSpheres_Pal4
		dc.l BlueSpheres_Pal5
		dc.l BlueSpheres_Pal6
		dc.l BlueSpheres_Pal7
		dc.l BlueSpheres_Pal8
		dc.l BlueSpheres_Pal9
		dc.l BlueSpheres_Pal10
		dc.l BlueSpheres_Pal11
		dc.l BlueSpheres_Pal12
		dc.l BlueSpheres_Pal13
		dc.l BlueSpheres_Pal14
		dc.l BlueSpheres_Pal15
BlueSpheres_PLC:
		dc.w 9-1
		dc.l BlueSpheres_KosMLayout
		dc.w ArtTile_BSph_Layout*tile_size
		dc.l BlueSpheres_KosMIntro
		dc.w ArtTile_BSph_Intro*tile_size
		dc.l BlueSpheres_KosMIcons
		dc.w ArtTile_BSph_Icons*tile_size
		dc.l BlueSpheres_KosMBG
		dc.w ArtTile_BSph_BG*tile_size
		dc.l BlueSpheres_KosMRing
		dc.w ArtTile_BSph_Ring*tile_size
		dc.l BlueSpheres_KosMSphere
		dc.w ArtTile_BSph_Sphere*tile_size
		dc.l BlueSpheres_KosMArrow
		dc.w ArtTile_BSph_Arrow*tile_size
		dc.l BlueSpheres_KosMDigits
		dc.w ArtTile_BSph_Digits*tile_size
		dc.l BlueSpheres_KosMShadow
		dc.w ArtTile_BSph_Shadow*tile_size

		include "_inc/Blue Spheres Results.asm"
		include "_inc/Blue Spheres Tally.asm"
		include "_inc/Blue Spheres Renderer.asm"
		include "_inc/Blue Spheres.asm"
BlueSpheres_KosMLayout:
		binclude "art/Bonus & Special Stage/Blue Spheres/Layout.kospm"
		even
BlueSpheres_KosMIntro:
		binclude "art/Bonus & Special Stage/Blue Spheres/Get Blue Spheres.kospm"
		even
BlueSpheres_KosMIcons:
		binclude "art/Bonus & Special Stage/Blue Spheres/Icons.kospm"
		even
BlueSpheres_KosMBG:
		binclude "art/Bonus & Special Stage/Blue Spheres/BG.kospm"
		even
BlueSpheres_KosMRing:
		binclude "art/Bonus & Special Stage/Blue Spheres/Ring.kospm"
		even
BlueSpheres_KosMSphere:
		binclude "art/Bonus & Special Stage/Blue Spheres/Sphere.kospm"
		even
BlueSpheres_KosMArrow:
		binclude "art/Bonus & Special Stage/Blue Spheres/Get Blue Spheres Arrow.kospm"
		even
BlueSpheres_KosMDigits:
		binclude "art/Bonus & Special Stage/Blue Spheres/Digits.kospm"
		even
BlueSpheres_KosMShadow:
		binclude "art/Bonus & Special Stage/Blue Spheres/Shadow.kospm"
		even
BlueSpheres_BgMap:
		binclude "tilemaps/Blue Spheres/BG.eni"
		even
BlueSpheres_FloorMap:
		binclude "tilemaps/Blue Spheres/Layout.eni"
		even
BlueSpheres_HUDMap:
		binclude "tilemaps/Blue Spheres/HUD.bin"
		even
BlueSpheres_NumberMap:
		binclude "tilemaps/Blue Spheres/HUD Numbers.bin"
		even
BlueSpheres_MainPalette:
		binclude "palette/Blue Spheres/Main.bin"
		even
BlueSpheres_KnucklesPalette:
		binclude "palette/Blue Spheres/Knuckles Patch.bin"
		even
BlueSpheres_EmeraldPalette:
		binclude "palette/Blue Spheres/Emeralds.bin"
		even
BlueSpheres_ChaosArt:
		binclude "art/Bonus & Special Stage/Blue Spheres/Chaos Emerald.kospm"
		even
BlueSpheres_SuperArt:
		binclude "art/Bonus & Special Stage/Blue Spheres/Super Emerald.kospm"
		even
BlueSpheres_SonicArt:
		binclude "art/Bonus & Special Stage/Blue Spheres/Sonic.unc"
		even
; S&K's stage-specific art, not the normal level sprite sheet.
BlueSpheres_KnucklesArt:
		binclude "art/Bonus & Special Stage/Blue Spheres/Knuckles.unc"
		even
BlueSpheres_TailsArt:
		binclude "art/Bonus & Special Stage/Blue Spheres/Tails.unc"
		even
BlueSpheres_TailArt:
		binclude "art/Bonus & Special Stage/Blue Spheres/Tails tails.unc"
		even
BlueSpheres_PerspectiveFrames:
		binclude "Bonus & Special Stages/Blue Spheres/Perspective Frames.bin"
		even
BlueSpheres_Pal0:
		binclude "palette/Blue Spheres/Stage 1.bin"
		even
BlueSpheres_Pal1:
		binclude "palette/Blue Spheres/Stage 2.bin"
		even
BlueSpheres_Pal2:
		binclude "palette/Blue Spheres/Stage 3.bin"
		even
BlueSpheres_Pal3:
		binclude "palette/Blue Spheres/Stage 4.bin"
		even
BlueSpheres_Pal4:
		binclude "palette/Blue Spheres/Stage 5.bin"
		even
BlueSpheres_Pal5:
		binclude "palette/Blue Spheres/Stage 6.bin"
		even
BlueSpheres_Pal6:
		binclude "palette/Blue Spheres/Stage 7.bin"
		even
BlueSpheres_Pal7:
		binclude "palette/Blue Spheres/Stage 8.bin"
		even
BlueSpheres_Pal8:
		binclude "palette/Blue Spheres/Super 1.bin"
		even
BlueSpheres_Pal9:
		binclude "palette/Blue Spheres/Super 2.bin"
		even
BlueSpheres_Pal10:
		binclude "palette/Blue Spheres/Super 3.bin"
		even
BlueSpheres_Pal11:
		binclude "palette/Blue Spheres/Super 4.bin"
		even
BlueSpheres_Pal12:
		binclude "palette/Blue Spheres/Super 5.bin"
		even
BlueSpheres_Pal13:
		binclude "palette/Blue Spheres/Super 6.bin"
		even
BlueSpheres_Pal14:
		binclude "palette/Blue Spheres/Super 7.bin"
		even
BlueSpheres_Pal15:
		binclude "palette/Blue Spheres/Super 8.bin"
		even
