; S3&K option-screen art/text, two pages of eight four-act zones.
; v_levselitem: bit 8 = page; low byte = 32 acts, NEXT/PREV, bonus, sound, VRAM clear, Blue Spheres.
LevelSelect_PageItem = 32
LevelSelect_BonusItem = 33
LevelSelect_SoundItem = 34
LevelSelect_VRAMItem = 35
LevelSelect_BlueItem = 36
; Normal text uses the grayscale ramp on line 1; selection uses the
; same white/gold ramp as the title prompt on line 4.
MenuScreen_Highlight = $6000

; Shared compressed font: caller selects its scene-local VRAM destination.
; Flush before Chunk_Table is reused for tilemaps (also on Mega CD).
MenuFont_Load:
		lea	(Kosp_MenuFont).l,a0
MenuFont_LoadBank:
		lea	(Chunk_Table).l,a1
		jsr	(KosPlusArt_To_VDP).l
		jmp	(MCD_FlushDecodeDMA).l

MenuScreen_Prepare:
		bsr.w	Pal_FadeToBlack
		bsr.w	ClearPLC
		disable_ints
		move.w	(v_vdp_buffer1).w,d0
		andi.b	#$BF,d0
		move.w	d0,(vdp_control_port).l
		bsr.w	ClearScreen
		clearRAM	v_spritequeue,v_spritequeue_end
		clearRAM	v_objspace,v_objend
		clearRAM	v_hscrolltablebuffer,v_hscrolltablebuffer_end
		ResetDMAQueue
		lea	(vdp_control_port).l,a6
		move.w	#$8230,(a6)
		move.w	#$8407,(a6)
		move.w	#$8700,(a6)
		move.w	#$8C81,(a6)
		move.w	#$9001,(a6)
		setHScrollMode HScroll_Plane
		clr.l	(v_scrposy_vdp).w
		; No dependence on title-screen or gameplay VRAM. The background
		; animation below supplies tiles 1-10; tile 0 must be transparent.
		locVRAM	0
		moveq	#0,d0
		moveq	#7,d1
.clearBlank:
		move.l	d0,(vdp_data_port).l
		dbf	d1,.clearBlank
		move.w	#tiles_to_bytes(ArtTile_LevelSelect_MenuFont),a2
		bsr.w	MenuFont_Load
		disable_ints
		lea	(Eni_S3LevelSelect).l,a0
		lea	(Chunk_Table).l,a1
		move.w	#$6000,d0
		bsr.w	EniDec
		copyTilemap	Chunk_Table,vram_bg,40,28
		clr.w	(v_title_dcount).w
		clr.w	(v_title_ccount).w
		bsr.w	MenuScreen_AnimateBackground
		moveq	#palid_LevelSel,d0
		jmp	(PalLoad1).l

MenuScreen_Show:
		move.w	#Vint_Title,(v_vbla_routine).w
		bsr.w	WaitForVint
		move.w	(v_vdp_buffer1).w,d0
		ori.b	#$40,d0
		move.w	d0,(vdp_control_port).l
		bra.w	Pal_FadeFromBlack

LevelSelect_Init:
		bsr.w	MenuScreen_Prepare
		clr.w	(v_levseldelay).w
		clr.b	(v_debugcheat_count).w
		clr.b	(v_twintailscheat_count).l
		bsr.w	LevelSelect_TextLoad
		bsr.w	MenuScreen_Show
LevelSelect_Loop:
		bsr.w	MenuScreen_Frame
		disable_ints
		bsr.w	LevelSelect_Controls
		enable_ints
		move.b	(v_jpadpress1).w,d1
		move.w	(v_levselitem).w,d0
		andi.w	#$FF,d0
		cmpi.w	#LevelSelect_SoundItem,d0
		beq.w	.sound
		cmpi.w	#LevelSelect_VRAMItem,d0
		beq.w	LevelSelect_Loop
		cmpi.w	#LevelSelect_PageItem,d0
		beq.w	.page
		btst	#bitC,d1
		beq.w	.launch
		moveq	#btnR,d1
		move.w	(Player_mode).w,d0
		moveq	#PlayerMode_KnucklesAndTails,d2
		tst.b	(f_twintailscheat).l
		beq.s	+
		moveq	#PlayerMode_TailsAndTails,d2
+
		bsr.w	MenuScreen_AdjustValue
		move.w	d0,(Player_mode).w
		disable_ints
		bsr.w	LevelSelect_TextLoad
		enable_ints
		bra.w	LevelSelect_Loop
.launch:
		andi.b	#btnA+btnB+btnStart,d1
		beq.w	LevelSelect_Loop
		cmpi.w	#LevelSelect_BlueItem,d0
		beq.w	.blue
		cmpi.w	#LevelSelect_BonusItem,d0
		beq.w	.bonus
		move.w	d0,d2
		andi.w	#3,d2
		andi.w	#$1C,d0
		lsl.w	#6,d0
		or.w	d2,d0
		btst	#0,(v_levselitem).w
		beq.w	.firstPage
		ori.w	#$800,d0
.firstPage:
		move.w	d0,(Current_ZoneAndAct).w
		bra.w	PlayLevel
.page:
		andi.b	#btnABC+btnStart,d1
		beq.w	LevelSelect_Loop
		eori.w	#$100,(v_levselitem).w
		disable_ints
		bsr.w	LevelSelect_TextLoad
		enable_ints
		bra.w	LevelSelect_Loop
.sound:
		andi.b	#btnB+btnC+btnStart,d1
		beq.w	LevelSelect_Loop
		move.w	(Player_mode).w,-(sp)
		bsr.w	LevelSelect_PlaySound
		move.w	(sp)+,d0
		cmp.w	(Player_mode).w,d0
		beq.w	LevelSelect_Loop
		disable_ints
		bsr.w	LevelSelect_TextLoad
		enable_ints
		bra.w	LevelSelect_Loop
.blue:
		bsr.w	NewGame_ResetProgress
		move.w	#id_GHZ<<8,(Current_ZoneAndAct).w	; tally returns directly to Act 1
		move.b	#BSph_EntryLevelSelect,(v_bsph_entry).w
		move.w	#BlueSpheres,(v_gamemode).w
		rts
.bonus:
		move.w	#BonusStage,(v_gamemode).w
		moveq	#0,d0
		move.w	d0,(Current_ZoneAndAct).w
		move.b	#3,(v_lives).w
		move.w	d0,(v_rings).w
		move.l	d0,(v_time).w
		move.l	d0,(v_score).w
		move.l	#5000,(v_scorelife).w
		rts

; Play requests, rather than cursor changes, advance the Debug unlock code.
LevelSelect_PlaySound:
		bsr.w	MenuScreen_PlaySound
		bsr.w	LevelSelect_DebugCheck
		bra.w	LevelSelect_TwinTailsCheck
LevelSelect_DebugCheck:
		moveq	#0,d0
		move.b	(v_debugcheat_count).w,d0
		move.w	(v_levselsound).w,d1
		lea	LevelSelect_DebugCode(pc),a0
		add.w	d0,d0
		cmp.w	(a0,d0.w),d1
		bne.w	.restart
		addq.b	#1,(v_debugcheat_count).w
		cmpi.b	#(LevelSelect_DebugCode_End-LevelSelect_DebugCode)/2,(v_debugcheat_count).w
		bne.w	.return
		clr.b	(v_debugcheat_count).w
		move.b	#1,(f_slomocheat).w	; Debug also unlocks the pause controls
		move.b	#1,(f_debugcheat).w
		move.w	#SndID_Ring,d0
		jmp	(PlaySound_Special).l
.restart:
		clr.b	(v_debugcheat_count).w
		cmp.w	LevelSelect_DebugCode(pc),d1	; the first sound starts another attempt
		bne.w	.return
		addq.b	#1,(v_debugcheat_count).w
.return:
		rts
LevelSelect_DebugCode:
		dc.w	1,3,5,7
LevelSelect_DebugCode_End:
		even

; Sound-test glyphs spell TAILS THE FOX: 7 A 11 5 7 6 E F0 8.
; Track this code independently from the Debug code, on playback edges only.
LevelSelect_TwinTailsCheck:
		moveq	#0,d0
		move.b	(v_twintailscheat_count).l,d0
		move.w	(v_levselsound).w,d1
		lea	LevelSelect_TwinTailsCode(pc),a0
		add.w	d0,d0
		cmp.w	(a0,d0.w),d1
		bne.s	.restart
		addq.b	#1,(v_twintailscheat_count).l
		cmpi.b	#(LevelSelect_TwinTailsCode_End-LevelSelect_TwinTailsCode)/2,(v_twintailscheat_count).l
		bne.s	.return
		clr.b	(v_twintailscheat_count).l
		st	(f_twintailscheat).l
		move.w	#PlayerMode_TailsAndTails,(Player_mode).w
		move.w	#SndID_Ring,d0
		jmp	(PlaySound_Special).l
.restart:
		; The only nontrivial overlapping prefix is 7,A after the second 7.
		cmpi.w	#10,d0
		bne.s	.first
		cmpi.w	#$A,d1
		bne.s	.first
		move.b	#2,(v_twintailscheat_count).l
		rts
.first:
		clr.b	(v_twintailscheat_count).l
		cmpi.w	#7,d1
		bne.s	.return
		addq.b	#1,(v_twintailscheat_count).l
.return:
		rts
LevelSelect_TwinTailsCode:
		dc.w $7,$A,$11,$5,$7,$6,$E,$F0,$8
LevelSelect_TwinTailsCode_End:
		even

LevelSelect_Controls:
		bsr.w	MenuScreen_VerticalInput
		beq.w	.horizontal
		moveq	#0,d0
		move.b	(v_levselitem+1).w,d0
		moveq	#LevelSelect_BlueItem,d2
		bsr.w	MenuScreen_AdjustCursor
.store:
		move.b	d0,(v_levselitem+1).w
		bra.w	LevelSelect_TextLoad
.horizontal:
		move.b	(v_jpadpress1).w,d1
		moveq	#0,d0
		move.b	(v_levselitem+1).w,d0
		cmpi.w	#LevelSelect_SoundItem,d0
		beq.w	.sound
		andi.b	#btnL+btnR,d1
		beq.w	.return
		cmpi.w	#LevelSelect_BlueItem,d0
		beq.w	.blueStage
		cmpi.w	#LevelSelect_VRAMItem,d0
		beq.w	.vram
		cmpi.w	#LevelSelect_PageItem,d0
		bhs.w	.return
		eori.b	#16,(v_levselitem+1).w
		bra.w	LevelSelect_TextLoad
.blueStage:
		moveq	#0,d0
		move.b	(v_bsph_select).w,d0
		moveq	#BSph_StageCount,d2
		bsr.w	MenuScreen_AdjustValue
.blueStore:
		move.b	d0,(v_bsph_select).w
		bra.w	LevelSelect_TextLoad
.vram:
		eori.b	#1,(f_vramclear).w
		bra.w	LevelSelect_TextLoad
.sound:
		andi.b	#btnL+btnR+btnA,d1
		beq.s	.return
		bsr.w	MenuScreen_AdjustSound
		move.w	#MenuScreen_Highlight,d3
		move.l	#vdpComm(vram_fg+24*128+13*2,VRAM,WRITE),d0
		bra.w	MenuScreen_UpdateSound
.return:
		rts

; Shared menu frame, repeat handling, bounded selectors, playback and settings.
MenuScreen_Frame:
		move.w	#Vint_Title,(v_vbla_routine).w
		bsr.w	WaitForVint
		disable_ints
		bsr.w	MenuScreen_AnimateBackground
		enable_ints
		move.b	(v_jpadpress1).w,d1
		rts

MenuScreen_VerticalInput:
		move.b	(v_jpadpress1).w,d1
		andi.b	#btnUp+btnDn,d1
		bne.s	.repeat
		subq.w	#1,(v_levseldelay).w
		bmi.s	.repeat
		moveq	#0,d1
		rts
.repeat:
		move.w	#11,(v_levseldelay).w
		move.b	(v_jpadhold1).w,d1
		andi.b	#btnUp+btnDn,d1
		rts

; d0=current, d2=inclusive upper bound, d1=direction; return wrapped value.
MenuScreen_AdjustCursor:
		btst	#bitUp,d1
		bra.s	MenuScreen_AdjustValue_Direction
MenuScreen_AdjustValue:
		btst	#bitL,d1
MenuScreen_AdjustValue_Direction:
		beq.s	.forward
		subq.w	#1,d0
		bpl.s	.return
		move.w	d2,d0
		rts
.forward:
		addq.w	#1,d0
		cmp.w	d2,d0
		bls.s	.return
		moveq	#0,d0
.return:
		rts

MenuScreen_SetDifficulty:
		move.w	d0,(Game_difficulty).l
		move.b	#BSph_CampaignOfficial,(v_bsph_campaign_policy).w
		cmpi.w	#Difficulty_Hard,d0
		bne.s	.return
		move.b	#BSph_CampaignRandom,(v_bsph_campaign_policy).w
.return:
		rts

MenuScreen_PlaySound:
		move.w	(v_levselsound).w,d0
		jmp	(PlaySound_Special).l

; d1.b carries Left/Right and the optional A shortcut for a $10 step.
MenuScreen_AdjustSound:
		move.w	(v_levselsound).w,d0
		btst	#bitA,d1
		beq.w	.left
		addi.w	#$10,d0
.left:
		btst	#bitL,d1
		beq.w	.right
		subq.w	#1,d0
.right:
		btst	#bitR,d1
		beq.w	.soundStore
		addq.w	#1,d0
.soundStore:
		tst.w	d0
		bpl.w	.soundUpper
		move.w	#SoundTest_MaxID,d0
		bra.w	.soundWrite
.soundUpper:
		; Wrap the inclusive range: $17A+$10-$181 = $009.
		cmpi.w	#SoundTest_IDCount,d0
		blo.w	.soundWrite
		subi.w	#SoundTest_IDCount,d0
.soundWrite:
		move.w	d0,(v_levselsound).w
		rts
LevelSelect_TextLoad:
		lea	(Chunk_Table).l,a1
		move.w	#40*28/2-1,d1
.clear:
		clr.l	(a1)+
		dbf	d1,.clear
		lea	(Chunk_Table).l,a4
		lea	LevelSelect_Heading(pc),a1
		lea	(a4),a2
		moveq	#0,d3
		bsr.w	MenuScreen_WriteString
		moveq	#0,d6
		move.b	(v_levselitem).w,d6
		lsl.w	#5,d6
		lea	LevelSelect_Names(pc),a5
		adda.w	d6,a5
		moveq	#0,d7
.zone:
		move.w	d7,d0
		lsl.w	#2,d0
		lea	(LevelSelect_Positions).l,a3
		adda.w	d0,a3
		moveq	#0,d0
		move.b	(a3),d0
		mulu.w	#80,d0
		moveq	#0,d1
		move.b	1(a3),d1
		add.w	d1,d1
		add.w	d1,d0
		lea	(a4,d0.w),a2
		moveq	#0,d3
		moveq	#0,d0
		move.b	(v_levselitem+1).w,d0
		lsr.w	#2,d0
		cmp.w	d7,d0
		bne.w	.normal
		move.w	#MenuScreen_Highlight,d3
.normal:
		movea.l	(a5)+,a1
		bsr.w	MenuScreen_WriteString
		moveq	#0,d0
		move.b	(a3),d0
		mulu.w	#80,d0
		moveq	#0,d1
		move.b	3(a3),d1
		add.w	d1,d1
		add.w	d1,d0
		lea	(a4,d0.w),a2
		moveq	#0,d2
.acts:
		moveq	#0,d3
		move.w	d7,d0
		lsl.w	#2,d0
		add.w	d2,d0
		cmp.b	(v_levselitem+1).w,d0
		bne.w	.actNormal
		move.w	#MenuScreen_Highlight,d3
.actNormal:
		move.w	d2,d0
		addi.w	#ArtTile_LevelSelect_MenuFont+$11,d0
		or.w	d3,d0
		move.w	d0,(a2)
		lea	80(a2),a2
		addq.w	#1,d2
		cmpi.w	#4,d2
		blo.w	.acts
		addq.w	#1,d7
		cmpi.w	#8,d7
		blo.w	.zone
		lea	LevelSelect_Next(pc),a1
		tst.b	(v_levselitem).w
		beq.w	.next
		lea	LevelSelect_Previous(pc),a1
.next:
		lea	22*80+2(a4),a2
		moveq	#LevelSelect_PageItem,d2
		bsr.w	.option
		lea	LevelSelect_Bonus(pc),a1
		lea	23*80+2(a4),a2
		moveq	#LevelSelect_BonusItem,d2
		bsr.w	.option
		lea	LevelSelect_Sound(pc),a1
		lea	24*80+2(a4),a2
		moveq	#LevelSelect_SoundItem,d2
		bsr.w	.option
		bsr.w	MenuScreen_WriteSound
		lea	LevelSelect_VRAMOff(pc),a1
		tst.b	(f_vramclear).w
		beq.w	.vram_status
		lea	LevelSelect_VRAMOn(pc),a1
.vram_status:
		lea	26*80+2(a4),a2
		moveq	#LevelSelect_VRAMItem,d2
		bsr.w	.option
		lea	25*80+2(a4),a2
		moveq	#0,d3
		moveq	#0,d0
		bsr.w	MenuScreen_WriteHex
		move.w	(Player_mode).w,d0
		bsr.w	MenuScreen_WriteHex
		move.w	#ArtTile_LevelSelect_MenuFont,(a2)+
		bsr.w	MenuScreen_WriteCharacter
		lea	LevelSelect_Blue(pc),a1
		lea	27*80+2(a4),a2
		moveq	#LevelSelect_BlueItem,d2
		bsr.w	.option
		moveq	#0,d0
		move.b	(v_bsph_select).w,d0
		cmpi.w	#BSph_StageCount,d0
		bhs.w	.blueRandom
		move.w	#ArtTile_LevelSelect_MenuFont+$23,d1	; C = Chaos
		cmpi.w	#7,d0
		blo.w	.blueFixed
		move.w	#ArtTile_LevelSelect_MenuFont+$33,d1	; S = Super
		subq.w	#7,d0
.blueFixed:
		or.w	d3,d1
		move.w	d1,(a2)+
		addi.w	#ArtTile_LevelSelect_MenuFont+$11,d0
		or.w	d3,d0
		move.w	d0,(a2)+
		bra.w	.blueDone
.blueRandom:
		lea	LevelSelect_BlueRandom(pc),a1
		bsr.w	MenuScreen_WriteString
.blueDone:
		copyTilemap	Chunk_Table,vram_fg,40,28
		rts
.option:
		moveq	#0,d3
		cmp.b	(v_levselitem+1).w,d2
		bne.w	.optionNormal
		move.w	#MenuScreen_Highlight,d3
.optionNormal:
		; Fall through.
MenuScreen_WriteString:
		moveq	#0,d0
		move.b	(a1)+,d0
		cmpi.b	#$FF,d0
		beq.w	.return
		subi.w	#$20,d0
		addi.w	#ArtTile_LevelSelect_MenuFont,d0
		or.w	d3,d0
		move.w	d0,(a2)+
		bra.w	MenuScreen_WriteString
.return:
		rts
MenuScreen_WriteCharacter:
		move.w	(Player_mode).w,d0
		cmpi.w	#PlayerMode_TailsAndTails,d0
		bls.s	.valid
		moveq	#PlayerMode_SonicAndTails,d0
.valid:
		lsl.w	#2,d0
		lea	MenuScreen_Characters(pc),a1
		movea.l	(a1,d0.w),a1
		bra.s	MenuScreen_WriteString

; d0 = VDP destination command, d3 = palette. Caller masks interrupts.
; Reuse the ordinary number formatter, writing only its three tile words.
MenuScreen_UpdateSound:
		move.l	d0,-(sp)
		subq.l	#6,sp
		movea.l	sp,a2
		bsr.w	MenuScreen_WriteSound
		move.l	6(sp),(vdp_control_port).l
		move.l	(sp)+,(vdp_data_port).l
		move.w	(sp)+,(vdp_data_port).l
		addq.l	#4,sp
		rts

MenuScreen_WriteSound:
		move.w	(v_levselsound).w,d1
		move.w	d1,d0
		lsr.w	#8,d0
		bsr.s	MenuScreen_WriteHex
		move.w	d1,d0
		lsr.w	#4,d0
		bsr.s	MenuScreen_WriteHex
		move.w	d1,d0
MenuScreen_WriteHex:
		andi.w	#15,d0
		cmpi.w	#10,d0
		blo.w	.digit
		addq.w	#7,d0	; ASCII gap between 9 and A
.digit:
		addi.w	#ArtTile_LevelSelect_MenuFont+$10,d0
		or.w	d3,d0
		move.w	d0,(a2)+
		rts
LevelSelect_Positions:
		dc.b	1,1,0,19, 6,1,0,19, 11,1,0,19, 16,1,0,19
		dc.b	1,21,0,39, 6,21,0,39, 11,21,0,39, 16,21,0,39
MenuScreen_AnimateBackground:
		subq.w	#1,(v_title_ccount).w
		bpl.w	.return
		move.w	(v_title_dcount).w,d0
		addq.w	#1,(v_title_dcount).w
		cmpi.w	#6,(v_title_dcount).w
		blo.w	.frame
		clr.w	(v_title_dcount).w
.frame:
		add.w	d0,d0
		lea	MenuScreen_BackgroundFrames(pc),a1
		moveq	#0,d1
		move.b	(a1,d0.w),d1
		moveq	#0,d2
		move.b	1(a1,d0.w),d2
		move.w	d2,(v_title_ccount).w
		lsl.w	#5,d1
		lea	(Art_S3LevelSelectBackground).l,a1
		adda.w	d1,a1
		locVRAM	$20
		move.w	#10*8-1,d2
.copy:
		move.l	(a1)+,(vdp_data_port).l
		dbf	d2,.copy
.return:
		rts
MenuScreen_BackgroundFrames:
		dc.b	0,199,10,5,20,5,30,199,20,5,10,5
LevelSelect_Names: dc.l LevelSelect_Name0,LevelSelect_Name1,LevelSelect_Name2,LevelSelect_Name3,LevelSelect_Name4,LevelSelect_Name5,LevelSelect_Name6,LevelSelect_Name7,LevelSelect_Name8,LevelSelect_Name9,LevelSelect_Name10,LevelSelect_Name11,LevelSelect_Name12,LevelSelect_Name13,LevelSelect_Name14,LevelSelect_Name15
LevelSelect_Name0: dc.b "TWILIGHT HILL",$FF
LevelSelect_Name1: dc.b "RUSTIC RUINS",$FF
LevelSelect_Name2: dc.b "ANCIENT WORKBENCH",$FF
LevelSelect_Name3: dc.b "EMERALD HILL",$FF
LevelSelect_Name4: dc.b "CRYSTAL VALLEY",$FF
LevelSelect_Name5: dc.b "EGG MOUNTAIN",$FF
LevelSelect_Name6: dc.b "METROPOLIS",$FF
LevelSelect_Name7: dc.b "SHOCKING BLIZZARD",$FF
LevelSelect_Name8: dc.b "SCRAP MADNESS",$FF
LevelSelect_Name9: dc.b "DEATH EGG",$FF
LevelSelect_Name10: dc.b "LEVEL 0A",$FF
LevelSelect_Name11: dc.b "LEVEL 0B",$FF
LevelSelect_Name12: dc.b "LEVEL 0C",$FF
LevelSelect_Name13: dc.b "LEVEL 0D",$FF
LevelSelect_Name14: dc.b "LEVEL 0E",$FF
LevelSelect_Name15: dc.b "LEVEL 0F",$FF
LevelSelect_Heading: dc.b "LEVEL SELECT",$FF
LevelSelect_Next: dc.b "NEXT",$FF
LevelSelect_Previous: dc.b "PREVIOUS",$FF
LevelSelect_Sound: dc.b "SOUND TEST  ",$FF
LevelSelect_Bonus: dc.b "BONUS STAGE",$FF
LevelSelect_Blue: dc.b "BLUE SPHERES ",$FF
LevelSelect_BlueRandom: dc.b "RANDOM",$FF
MenuScreen_Both: dc.b "SONIC AND TAILS",$FF
MenuScreen_Sonic: dc.b "SONIC",$FF
MenuScreen_Tails: dc.b "TAILS",$FF
MenuScreen_Knuckles:	dc.b "KNUCKLES",$FF
MenuScreen_KnucklesTails: dc.b "KNUCKLES AND TAILS",$FF
MenuScreen_TwinTails: dc.b "TAILS AND TAILS",$FF
LevelSelect_VRAMOff: dc.b "VRAM CLEAR OFF",$FF
LevelSelect_VRAMOn: dc.b "VRAM CLEAR ON ",$FF
	even
MenuScreen_Characters: dc.l MenuScreen_Both,MenuScreen_Sonic,MenuScreen_Tails
		dc.l MenuScreen_Knuckles,MenuScreen_KnucklesTails,MenuScreen_TwinTails
