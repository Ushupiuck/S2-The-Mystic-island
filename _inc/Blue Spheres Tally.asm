; ---------------------------------------------------------------------------
; Campaign Blue Spheres tally (MD CPU).
; S3&K's ring/perfect scoring and result timing with the project's card font,
; menu font and shared results emeralds. The destination act is already selected.
; ---------------------------------------------------------------------------
BSphTally_Intro	equ 0
BSphTally_Count	equ 1
BSphTally_Hold	equ 2
BSphTally_Continue	equ 3
BSphTally_Super	equ 4
BSphTally_Done	equ 5

; Equal side margins. Keep a spare tile row above the taller Continue pose.
BSphTally_LabelColumn	equ 8
BSphTally_ValueDigits	equ 7
BSphTally_ValueColumn	equ 40-BSphTally_LabelColumn-BSphTally_ValueDigits
BSphTally_ScoreRow	equ 16
BSphTally_RingRow	equ BSphTally_ScoreRow+2
BSphTally_PerfectRow	equ BSphTally_RingRow+2
BSphTally_ContinueRow	equ BSphTally_PerfectRow+3
; Center the 16x24 pose on the last digit and the CONTINUE line (SAT coordinates).
BSphTally_ContinueIconX	equ $80+(BSphTally_ValueColumn+BSphTally_ValueDigits-1)*8+4-8
BSphTally_ContinueIconY	equ $80+BSphTally_ContinueRow*8+4-12
BSphTally_Ink		equ make_art_tile(ArtTile_BSTally_Font,1,0)
BSphTally_Backdrop	equ $0CCC	; S3&K results palette, entry 0

BlueSpheres_CampaignTally:
		jsr	(ResetMusicTempo).l
		move.w	#CmdID_FadeOut,d0
		jsr	(PlayMusic).l
		jsr	(ClearPLC).l
		jsr	(Clear_Kos_Queue).l
		disable_ints
		move.w	(v_vdp_buffer1).w,d0
		andi.b	#$BF,d0
		move.w	d0,(vdp_control_port).l
		move.w	#$8C81,(vdp_control_port).l
		move.w	#$8700,(vdp_control_port).l
		setHScrollMode HScroll_Line
		ResetDMAQueue
		jsr	(ClearScreen).l
		jsr	(Debug_ClearVRAM).l
		fillVRAM	0,0,tile_size
		enable_ints
		move.w	#tiles_to_bytes(ArtTile_BSTally_Font),a2
		lea	(Kosp_BSTallyFont).l,a0	; gold captions and gray counters
		jsr	(MenuFont_LoadBank).l
		lea	(Kospm_ResultEm).l,a1
		move.w	#tiles_to_bytes(ArtTile_SS_Results_Emeralds),d2
		jsr	(Queue_Kos_Module).l
		cmpi.w	#50,(BSph_State+BSph_Rings).l
		blo.s	.load
		jsr	(Load_ResultsContinueArt).l
.load:
		move.w	#Vint_CtrlDMA,(v_vbla_routine).w
		jsr	(Process_Kos_Queue).l
		jsr	(Process_Kos_Module_Queue).l
		jsr	(WaitForVint).l
		tst.w	(Kos_modules_left).w
		bne.s	.load
		jsr	(MCD_RequireProgramRAM).l
		; Use the shared card heading and character Continue poses.
		clr.l	(v_bsrescard+card_dplc_ptr).w
.headingArt:
		jsr	(Get_SpecialCardScene).l
		move.l	a3,(BSph_State+BSph_TallyMap).l
		lea	(v_bsrescard).w,a0
		move.w	#tiles_to_bytes(ArtTile_Results_Card),d4
		jsr	(Load_CardDPLC).l
		bcc.s	.artReady
		move.w	#Vint_CtrlDMA,(v_vbla_routine).w
		jsr	(WaitForVint).l
		bra.s	.headingArt
.artReady:
		bsr.w	BlueSpheres_TallyInit
		moveq	#palid_SSResult,d0
		jsr	(PalLoad1).l
		; Keep the shared sprite palette, but match the S3&K results backdrop.
		move.w	#BSphTally_Backdrop,(v_palette_fading).w
		bsr.w	BlueSpheres_TallyRender
		move.w	(v_vdp_buffer1).w,d0
		ori.b	#$40,d0
		move.w	d0,(vdp_control_port).l
		jsr	(Pal_MakeWhite).l
.loop:
		move.w	#Do_ControllerPal,(v_vbla_routine).w
		jsr	(WaitForVint).l
		bsr.w	BlueSpheres_TallyStep
		cmpi.w	#BSphTally_Done,(BSph_State+BSph_TallyPhase).l
		beq.s	.exit
		bsr.w	BlueSpheres_TallyRender
		tst.b	(f_scorecount).w
		beq.s	.loop
		bsr.w	BlueSpheres_TallyValues
		bra.s	.loop
.exit:
		tst.b	(f_vramclear).w
		bne.s	.resumeLevel
		; The next act retains the shared HUD and sparkles with Clear VRAM off.
		lea	(PLC_Main).l,a1
		jsr	(QuickPLC).l
.resumeLevel:
		move.w	#Level,(v_gamemode).w
		rts

BlueSpheres_TallyInit:
		move.w	(BSph_State+BSph_Rings).l,d0
		move.w	d0,(v_rings).w
		mulu.w	#10,d0			; 100 displayed points per ring
		move.w	d0,(v_ringbonus).w
		clr.w	(v_timebonus).w
		tst.w	(BSph_State+BSph_RingsLeft).l
		bne.s	.prepare
		move.w	#5000,(v_timebonus).w	; 50,000 displayed points for a Perfect
.prepare:
		move.w	#6*60,(BSph_State+BSph_TallyTimer).l
		move.w	#$110,(BSph_State+BSph_TallySlide).l
		clr.w	(BSph_State+BSph_TallyPhase).l
		move.b	#3,(BSph_State+BSph_TallyBlink).l
		disable_ints
		lea	(vdp_data_port).l,a6
		lea	.score(pc),a1
		move.l	#vdpComm(vram_fg+planeLocH40(BSphTally_LabelColumn,BSphTally_ScoreRow),VRAM,WRITE),d0
		bsr.s	BlueSpheres_TallyWriteLabel
		lea	.rings(pc),a1
		move.l	#vdpComm(vram_fg+planeLocH40(BSphTally_LabelColumn,BSphTally_RingRow),VRAM,WRITE),d0
		bsr.s	BlueSpheres_TallyWriteLabel
		lea	.perfect(pc),a1
		move.l	#vdpComm(vram_fg+planeLocH40(BSphTally_LabelColumn,BSphTally_PerfectRow),VRAM,WRITE),d0
		bsr.s	BlueSpheres_TallyWriteLabel
		cmpi.w	#50,(v_rings).w
		blo.s	.noContinueLabel
		lea	.continueLabel(pc),a1
		move.l	#vdpComm(vram_fg+planeLocH40(BSphTally_LabelColumn,BSphTally_ContinueRow),VRAM,WRITE),d0
		bsr.s	BlueSpheres_TallyWriteLabel
.noContinueLabel:
		bra.s	BlueSpheres_TallyValues
.score:		dc.b "SCORE",0
.rings:		dc.b "RING    BONUS",0
.perfect:	dc.b "PERFECT BONUS",0
.continueLabel:	dc.b "CONTINUE",0
		even

BlueSpheres_TallyWriteLabel:
		move.l	d0,vdp_control_port-vdp_data_port(a6)
		moveq	#0,d0
.next:
		move.b	(a1)+,d0
		beq.s	.return
		move.w	d0,d1
		addi.w	#BSphTally_Ink-$20,d1
		move.w	d1,(a6)
		bra.s	.next
.return:
		rts

BlueSpheres_TallyValues:
		disable_ints
		lea	(vdp_data_port).l,a6
		move.l	#vdpComm(vram_fg+planeLocH40(BSphTally_ValueColumn,BSphTally_ScoreRow),VRAM,WRITE),vdp_control_port-vdp_data_port(a6)
		move.l	(v_score).w,d0
		bsr.s	BlueSpheres_TallyWriteValue
		move.l	#vdpComm(vram_fg+planeLocH40(BSphTally_ValueColumn,BSphTally_RingRow),VRAM,WRITE),vdp_control_port-vdp_data_port(a6)
		moveq	#0,d0
		move.w	(v_ringbonus).w,d0
		bsr.s	BlueSpheres_TallyWriteValue
		move.l	#vdpComm(vram_fg+planeLocH40(BSphTally_ValueColumn,BSphTally_PerfectRow),VRAM,WRITE),vdp_control_port-vdp_data_port(a6)
		moveq	#0,d0
		move.w	(v_timebonus).w,d0
		bsr.s	BlueSpheres_TallyWriteValue
		clr.b	(f_scorecount).w
		enable_ints
		rts

; The engine stores score and bonuses in ten-point units. Display the final
; zero and overwrite the previous digits with spaces as the bonus shrinks.
BlueSpheres_TallyWriteValue:
		add.l	d0,d0
		move.l	d0,d1
		lsl.l	#2,d0
		add.l	d1,d0
		lea	BlueSpheres_ResultPrecision+8(pc),a1
		moveq	#BSphTally_ValueDigits-1,d6
		moveq	#0,d5
.next:
		move.l	(a1)+,d2
		moveq	#0,d1
.divide:
		sub.l	d2,d0
		bcs.s	.digit
		addq.w	#1,d1
		bra.s	.divide
.digit:
		add.l	d2,d0
		or.w	d1,d5
		bne.s	.visible
		tst.w	d6
		bne.s	.blank
.visible:
		addi.w	#BSphTally_Ink+$10,d1
.blank:
		move.w	d1,(a6)
		dbf	d6,.next
		rts

BlueSpheres_TallyStep:
		move.w	(BSph_State+BSph_TallyPhase).l,d1
		cmpi.w	#BSphTally_Count,d1
		beq.s	.count
		subq.w	#1,(BSph_State+BSph_TallyTimer).l
		beq.s	.advance
		cmpi.w	#289,(BSph_State+BSph_TallyTimer).l
		bne.s	.return
		move.w	#MusID_EndLevel,d0
		jmp	(PlayMusic).l
.advance:
		addq.w	#1,(BSph_State+BSph_TallyPhase).l
		tst.w	d1
		beq.s	.return
		cmpi.w	#BSphTally_Super,d1
		beq.s	.return
		cmpi.w	#BSphTally_Hold,d1
		bne.s	.checkSuper
		cmpi.w	#50,(v_rings).w
		blo.s	.checkSuper
		move.w	#270,(BSph_State+BSph_TallyTimer).l
		move.w	#SndID_ContinueJingle,d0
		jmp	(PlaySound_Special).l
.checkSuper:
		cmpi.b	#ChaosEmerald_Count,(v_emeralds).w
		bne.s	.done
		tst.b	(v_ss_emerald_collected).w
		beq.s	.done
		move.w	#BSphTally_Super,(BSph_State+BSph_TallyPhase).l
		move.w	#4*60,(BSph_State+BSph_TallyTimer).l
.return:
		rts
.done:
		move.w	#BSphTally_Done,(BSph_State+BSph_TallyPhase).l
		rts
.count:
		moveq	#0,d0
		tst.w	(v_ringbonus).w
		beq.s	.perfect
		subi.w	#10,(v_ringbonus).w
		moveq	#10,d0
.perfect:
		tst.w	(v_timebonus).w
		beq.s	.pay
		subi.w	#10,(v_timebonus).w
		addi.w	#10,d0
.pay:
		tst.w	d0
		beq.s	.tallied
		jsr	(AddPoints).l
		move.b	(Vint_runcount+3).w,d0
		andi.b	#3,d0
		bne.s	.return
		move.w	#SndID_Blip,d0
		jmp	(PlaySound_Special).l
.tallied:
		move.w	#BSphTally_Hold,(BSph_State+BSph_TallyPhase).l
		move.w	#2*60,(BSph_State+BSph_TallyTimer).l
		move.w	#SndID_TallyEnd,d0
		jmp	(PlaySound_Special).l

BlueSpheres_TallyRender:
		move.w	(BSph_State+BSph_TallySlide).l,d4
		beq.s	.sprites
		move.w	d4,d0
		lsr.w	#3,d0
		addq.w	#1,d0
		sub.w	d0,d4
		move.w	d4,(BSph_State+BSph_TallySlide).l
		lea	(v_hscrolltablebuffer+BSphTally_ScoreRow*8*4).w,a1
		moveq	#(BSphTally_ContinueRow-BSphTally_ScoreRow+1)*8-1,d0
.scroll:
		move.w	d4,(a1)
		addq.w	#4,a1
		dbf	d0,.scroll
.sprites:
		lea	(Sprite_Table).w,a6
		moveq	#0,d0
		move.b	(v_spritecount).w,d0
		move.w	d0,d1
		lsl.w	#3,d0
		addq.b	#1,d1
		move.b	d1,3(a6,d0.w)
		moveq	#Sprite_Table_Max-1,d7
		moveq	#0,d0
		move.w	#$120,d2
		add.w	d4,d2
		move.w	#$B8,d3
		move.w	#make_art_tile(ArtTile_Results_Card,0,1),d6
		movea.l	(BSph_State+BSph_TallyMap).l,a3
		cmpi.w	#BSphTally_Super,(BSph_State+BSph_TallyPhase).l
		bne.s	.heading
		moveq	#7,d0			; SUPER announcement's first row
.heading:
		bsr.w	BlueSpheres_DrawMapping
		cmpi.b	#ChaosEmerald_Count,(v_emeralds).w
		bne.s	.continue
		tst.b	(v_ss_emerald_collected).w
		beq.s	.continue
		moveq	#8,d0			; remaining half of the seventh-emerald heading
		cmpi.w	#BSphTally_Super,(BSph_State+BSph_TallyPhase).l
		bne.s	.right
		moveq	#9,d0
.right:
		movea.l	(BSph_State+BSph_TallyMap).l,a3
		bsr.w	BlueSpheres_DrawMapping
.continue:
		cmpi.w	#50,(v_rings).w
		blo.s	.gems
		cmpi.w	#BSphTally_Continue,(BSph_State+BSph_TallyPhase).l
		blo.s	.gems
		tst.w	d7
		bmi.s	.gems
		moveq	#4*2,d0
		btst	#3,(Vint_runcount+3).w
		beq.s	.pose
		addq.w	#2,d0
.pose:
		; Frames 4/5 contain three legacy text pieces and one player pose.
		; Only copy the pose's tile attributes; the label is now a plane row.
		movea.l	(BSph_State+BSph_TallyMap).l,a3
		adda.w	(a3,d0.w),a3
		move.w	2+3*6+2(a3),d0
		add.w	d6,d0
		move.w	#BSphTally_ContinueIconY,d1
		; Both Knuckles poses have three blank lines below and none above.
		cmpi.w	#PlayerMode_Knuckles,(Player_mode).w
		blo.s	.iconY
		cmpi.w	#PlayerMode_KnucklesAndTails,(Player_mode).w
		bhi.s	.iconY
		addq.w	#2,d1
.iconY:
		move.w	d1,(a6)+
		move.b	#6,(a6)+		; 2x3 tiles, as in the shared pose mapping
		addq.w	#1,a6
		move.w	d0,(a6)+
		; The celebration starts after both the slide and count have finished.
		move.w	#BSphTally_ContinueIconX,(a6)+
		subq.w	#1,d7
.gems:
		subq.b	#1,(BSph_State+BSph_TallyBlink).l
		bne.s	.drawGems
		move.b	#3,(BSph_State+BSph_TallyBlink).l
		bra.s	.done
.drawGems:
		moveq	#0,d5
		moveq	#0,d1
		move.b	(v_emeralds).w,d1
		beq.s	.done
		subq.w	#1,d1
		lea	(v_emldlist).w,a1
.owned:
		moveq	#0,d0
		move.b	(a1)+,d0
		bset	d0,d5
		dbf	d1,.owned
		lea	BlueSpheres_TallyGemPositions(pc),a1
		moveq	#0,d4
		move.w	#ArtTile_SS_Results_Emeralds,d6
.gem:
		move.w	(a1)+,d2
		move.w	(a1)+,d3
		btst	d4,d5
		beq.s	.nextGem
		move.w	d4,d0
		lea	(Map_SSRE).l,a3
		bsr.w	BlueSpheres_DrawMapping
.nextGem:
		addq.w	#1,d4
		cmpi.w	#ChaosEmerald_Count,d4
		blo.s	.gem
.done:
		moveq	#Sprite_Table_Max-1,d0
		sub.w	d7,d0
		move.b	d0,(v_spritecount).w
		clr.w	(a6)
		clr.b	3(a6)
		rts

; Stagger the seven fixed color slots across two rows beneath the heading.
BlueSpheres_TallyGemPositions:
		dc.w $120,$D4, $110,$EC, $130,$EC, $100,$D4, $140,$D4, $F0,$EC, $150,$EC
