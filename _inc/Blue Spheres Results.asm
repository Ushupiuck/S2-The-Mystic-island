; ---------------------------------------------------------------------------
; Blue Spheres procedural congratulations screen (MD 68000).
; Original S3&K BlueSpheresResults (4DAxx-4E0A4), adapted to Mode 1.
; The original logo, text, Sonic pose animation, orbit and timing are retained.
; Emerald sprites/palette are Mystic Island's existing shared results bank.
; The second difficulty-celebration screen and standalone level-code menu are
; separate progression work. On exit, preserve the current giant-ring return.
; ---------------------------------------------------------------------------
BlueSpheres_ResultsRun:
		jsr	(ResetMusicTempo).l
		move.w	#CmdID_FadeOut,d0
		jsr	(PlayMusic).l
		jsr	(ClearPLC).l
		jsr	(Clear_Kos_Queue).l
		disable_ints
		lea	(vdp_control_port).l,a6
		move.w	(v_vdp_buffer1).w,d0
		andi.b	#$BF,d0
		move.w	d0,(a6)
		move.w	#$8004,(a6)
		move.w	#$8200+(vram_fg>>10),(a6)
		move.w	#$8400+(vram_bg>>13),(a6)
		move.w	#$9001,(a6)
		move.w	#$9200,(a6)
		move.w	#$8C81,(a6)
		move.w	#$8720,(a6)
		setHScrollMode HScroll_Line
		ResetDMAQueue
		jsr	(ClearScreen).l
		jsr	(Debug_ClearVRAM).l
		fillVRAM	0,0,tile_size	; blank tile even with VRAM CLEAR OFF
		enable_ints
		lea	(BlueSpheres_ResultPLC).l,a1
		jsr	(QuickPLC).l
		lea	(BlueSpheres_ResultNormalArt).l,a1
		move.w	#ArtTile_BSResult_Misc*tile_size,d2
		jsr	(Queue_Kos_Module).l
.loadText:
		move.w	#Do_ControllerPal,(v_vbla_routine).w
		jsr	(Process_Kos_Queue).l
		jsr	(Process_Kos_Module_Queue).l
		jsr	(WaitForVint).l
		tst.w	(Kos_modules_left).w
		bne.w	.loadText
		jsr	(MCD_RequireProgramRAM).l
		lea	(BlueSpheres_ResultBGMap).l,a0
		lea	(BSph_FloorRAM).l,a1
		move.w	#make_art_tile(ArtTile_BSResult_BG,1,0),d0
		jsr	(EniDec).l
		disable_ints
		bsr.w	BlueSpheres_ResultDrawBG
		lea	(BlueSpheres_ResultCongratulations).l,a1
		move.l	#vdpComm(vram_fg+$30A,VRAM,WRITE),d0
		moveq	#30-1,d1
		moveq	#1,d2
		jsr	(PlaneMapToVRAM_H40).l
		; Original results line 0 for Sonic/text, original logo palette on
		; line 1. Shared project emeralds need both original local lines.
		lea	(BlueSpheres_ResultPalette).l,a1
		lea	(v_palette_fading).w,a2
		moveq	#16-1,d0
.pal01:
		move.l	(a1)+,(a2)+
		dbf	d0,.pal01
		lea	(Pal_SSResult+$40).l,a1
		moveq	#16-1,d0
.pal23:
		move.l	(a1)+,(a2)+
		dbf	d0,.pal23
		move.w	#$3F,(v_pfade_start).w
		lea	(v_palette).w,a1
		moveq	#63,d0
.white:
		move.w	#cWhite,(a1)+
		dbf	d0,.white
		enable_ints
		bsr.w	BlueSpheres_ResultInit
		bsr.w	BlueSpheres_ResultRender
		move.w	#Do_ControllerPal,(v_vbla_routine).w
		jsr	(WaitForVint).l
		move.w	#MusID_EndLevel,d0
		jsr	(PlayMusic).l
		move.w	(v_vdp_buffer1).w,d0
		ori.b	#$40,d0
		move.w	d0,(vdp_control_port).l
		moveq	#21,d6
.fadeIn:
		move.w	d6,-(sp)
		move.w	#Do_ControllerPal,(v_vbla_routine).w
		jsr	(WaitForVint).l
		jsr	(Pal_WhiteToBlack).l
		move.w	(sp)+,d6
		dbf	d6,.fadeIn
.loop:
		move.w	#Do_ControllerPal,(v_vbla_routine).w
		jsr	(WaitForVint).l
		bsr.w	BlueSpheres_ResultStep
		tst.b	(BSph_State+BSph_ResultPerfect).l
		beq.w	.updateActors
		clr.b	(BSph_State+BSph_ResultPerfect).l
		disable_ints
		lea	(BlueSpheres_ResultPerfectText).l,a1
		move.l	#vdpComm(vram_fg+$49A,VRAM,WRITE),d0
		moveq	#14-1,d1
		moveq	#1,d2
		jsr	(PlaneMapToVRAM_H40).l
		enable_ints
		move.w	#SndID_ContinueJingle,d0
		jsr	(PlaySound_Special).l
.updateActors:
		bsr.w	BlueSpheres_ResultAnimate
		bsr.w	BlueSpheres_ResultOrbit
		bsr.w	BlueSpheres_ResultRender
		tst.b	(BSph_State+BSph_ResultExit).l
		beq.w	.loop
		jmp	(Pal_FadeToBlack).l

; Original sub_4DEA2 tiles the 12x8 logo map into fourteen BG regions.
BlueSpheres_ResultDrawBG:
		lea	BlueSpheres_ResultBGPositions(pc),a2
		moveq	#14-1,d5
.copy:
		lea	(BSph_FloorRAM).l,a1
		move.l	(a2)+,d0
		moveq	#12-1,d1
		moveq	#8-1,d2
		jsr	(PlaneMapToVRAM_H40).l
		dbf	d5,.copy
		move.w	#$10,(v_scrposy_vdp+2).w
		lea	(v_hscrolltablebuffer+2).w,a1
		move.w	#224-1,d1
.scroll:
		subi.w	#$10,(a1)
		addq.w	#4,a1
		dbf	d1,.scroll
		rts
BlueSpheres_ResultBGPositions:
		dc.l vdpComm(vram_bg+$0,VRAM,WRITE)
		dc.l vdpComm(vram_bg+$20,VRAM,WRITE)
		dc.l vdpComm(vram_bg+$40,VRAM,WRITE)
		dc.l vdpComm(vram_bg+$410,VRAM,WRITE)
		dc.l vdpComm(vram_bg+$430,VRAM,WRITE)
		dc.l vdpComm(vram_bg+$450,VRAM,WRITE)
		dc.l vdpComm(vram_bg+$3F0,VRAM,WRITE)
		dc.l vdpComm(vram_bg+$800,VRAM,WRITE)
		dc.l vdpComm(vram_bg+$820,VRAM,WRITE)
		dc.l vdpComm(vram_bg+$840,VRAM,WRITE)
		dc.l vdpComm(vram_bg+$C10,VRAM,WRITE)
		dc.l vdpComm(vram_bg+$C30,VRAM,WRITE)
		dc.l vdpComm(vram_bg+$C50,VRAM,WRITE)
		dc.l vdpComm(vram_bg+$BF0,VRAM,WRITE)

BlueSpheres_ResultInit:
		lea	(BSph_State+BSph_ResultWork).l,a1
		moveq	#0,d0
		move.w	#(BSph_ResultWorkEnd-BSph_ResultWork)/2-1,d1
.clear:
		move.w	d0,(a1)+
		dbf	d1,.clear
		move.w	#5*60,(BSph_State+BSph_ResultWait).l
		st	(BSph_State+BSph_ResultPoseCache).l
		lea	(BSph_State+BSph_ResultAngles).l,a1
		moveq	#0,d0
		moveq	#7-1,d1
.angles:
		move.b	d0,(a1)+
		addi.b	#$24,d0
		dbf	d1,.angles
		bsr.w	BlueSpheres_ResultNumber
		bsr.w	BlueSpheres_ResultAnimate
		bra.w	BlueSpheres_ResultOrbit

; Original result controller 4DEF8-4DF84. The perfect text/jingle request is
; separated from the state update so native fixtures can execute the logic.
BlueSpheres_ResultStep:
		tst.b	(BSph_State+BSph_ResultPhase).l
		bne.w	.later
		subq.w	#1,(BSph_State+BSph_ResultWait).l
		bpl.w	.checkNonPerfect
		tst.w	(BSph_State+BSph_RingsLeft).l
		bne.w	.phase2
		st	(BSph_State+BSph_ResultPerfect).l
		move.w	#5*60,(BSph_State+BSph_ResultWait).l
.phase2:
		move.b	#1,(BSph_State+BSph_ResultPhase).l
.checkNonPerfect:
		tst.w	(BSph_State+BSph_RingsLeft).l
		beq.w	.return
		tst.b	(v_jpadpress1).w
		beq.w	.return
		bra.w	.exit
.later:
		tst.w	(BSph_State+BSph_RingsLeft).l
		bne.w	.checkInput
		subq.w	#1,(BSph_State+BSph_ResultWait).l
		bmi.w	.exit
.checkInput:
		tst.b	(v_jpadpress1).w
		beq.w	.scroll
.exit:
		st	(BSph_State+BSph_ResultExit).l
.scroll:
		move.b	(Vint_runcount+3).w,d0
		andi.b	#$F,d0
		bne.w	.return
		lea	(v_hscrolltablebuffer+$120).w,a1
		moveq	#$10-1,d1
.toggle:
		eori.w	#$100,(a1)
		addq.w	#4,a1
		dbf	d1,.toggle
.return:
		rts

; Original Obj_Sphere_Results_4E012/4E05C/4E074. Seven independent
; angles, common sinusoidally changing radius, original SAT origins.
BlueSpheres_ResultOrbit:
		move.b	(BSph_State+BSph_ResultOrbitPhase).l,d0
		jsr	(CalcSine).l
		asl.w	#4,d0
		addi.w	#$4000,d0
		move.w	d0,(BSph_State+BSph_ResultRadius).l
		move.w	d0,d2
		addq.b	#1,(BSph_State+BSph_ResultOrbitPhase).l
		lea	(BSph_State+BSph_ResultAngles).l,a0
		lea	(BSph_State+BSph_ResultCoords).l,a1
		moveq	#7-1,d6
.orbit:
		move.b	(a0),d0
		jsr	(CalcSine).l
		muls.w	d2,d1
		muls.w	d2,d0
		swap	d1
		swap	d0
		addi.w	#$120,d1
		addi.w	#$100,d0
		move.w	d1,(a1)+
		move.w	d0,(a1)+
		addq.b	#1,(a0)+
		dbf	d6,.orbit
		rts

; Original AniSonic13, with only the mapping IDs rebased to 0..3.
BlueSpheres_ResultAnimate:
		subq.b	#1,(BSph_State+BSph_ResultPoseTimer).l
		bpl.w	.return
		move.b	#7,(BSph_State+BSph_ResultPoseTimer).l
		moveq	#0,d0
		move.b	(BSph_State+BSph_ResultPoseIndex).l,d0
		lea	BlueSpheres_ResultPoseAnim(pc),a1
		move.b	(a1,d0.w),d1
		cmpi.b	#$FE,d1
		bne.w	.frame
		sub.b	1(a1,d0.w),d0
		move.b	(a1,d0.w),d1
.frame:
		move.b	d1,(BSph_State+BSph_ResultPoseFrame).l
		addq.b	#1,d0
		move.b	d0,(BSph_State+BSph_ResultPoseIndex).l
.return:
		rts
BlueSpheres_ResultPoseAnim:
		dc.b 0,2,2,2,2,2,2,1,2,3,2,$FE,4
		even

; Original sub_4D13A: nine decimal digits, suppress leading zeros, retain
; the original bracket positions and centered variable-width number.
BlueSpheres_ResultNumber:
		move.l	(BSph_State+BSph_LevelNumber).l,d1
		addq.l	#1,d1
		andi.l	#$7FFFFFF,d1
		lea	(BSph_State+BSph_ResultDigits).l,a1
		move.b	#$A,(a1)+
		lea	BlueSpheres_ResultPrecision(pc),a2
		moveq	#8,d6
		moveq	#0,d4
.digit:
		moveq	#0,d2
		move.l	(a2)+,d3
.subtract:
		sub.l	d3,d1
		bcs.w	.restore
		addq.w	#1,d2
		bra.w	.subtract
.restore:
		add.l	d3,d1
		tst.w	d2
		beq.w	.blankCheck
		tst.w	d4
		bne.w	.blankCheck
		move.w	d6,d4
		addq.w	#1,d4
.blankCheck:
		tst.w	d4
		bne.w	.store
		moveq	#$A,d2
.store:
		move.b	d2,(a1)+
		dbf	d6,.digit
		move.b	#$B,(a1)
		move.w	#$F7,d2
		move.w	d4,d0
		subi.w	#9,d0
		neg.w	d0
		move.w	d0,d1
		lsl.w	#2,d0
		add.w	d0,d2
		lea	(BSph_State+BSph_ResultDigitX).l,a1
.left:
		move.w	d2,(a1)+
		dbf	d1,.left
.right:
		addq.w	#8,d2
		move.w	d2,(a1)+
		dbf	d4,.right
		rts
BlueSpheres_ResultPrecision:
		dc.l 100000000,10000000,1000000,100000,10000,1000,100,10,1

BlueSpheres_ResultRender:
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
		moveq	#0,d0
		move.b	(BSph_State+BSph_ResultPoseFrame).l,d0
		lea	(BSph_State+BSph_ResultPoseCache).l,a0
		lea	(BlueSpheres_ResultPoseDPLC).l,a2
		move.l	#BlueSpheres_ResultPoseArt,d6
		move.w	#ArtTile_BSResult_Pose*tile_size,d4
		bsr.w	BlueSpheres_DPLC
		moveq	#0,d0
		move.b	(BSph_State+BSph_ResultPoseFrame).l,d0
		lea	(BlueSpheres_ResultPoseMap).l,a3
		move.w	#make_art_tile(ArtTile_BSResult_Pose,0,1),d6
		move.w	#$120,d2
		move.w	#$100,d3
		bsr.w	BlueSpheres_DrawMapping
		; Original LEVEL text and its centered number.
		moveq	#0,d0
		lea	(Map_BlueSpheresText_).l,a3
		move.w	#make_art_tile(ArtTile_BSResult_Misc,0,1),d6
		move.w	#$120,d2
		move.w	#$90,d3
		bsr.w	BlueSpheres_DrawMapping
		lea	(BSph_State+BSph_ResultDigits).l,a0
		lea	(BSph_State+BSph_ResultDigitX).l,a1
		moveq	#11-1,d5
.numbers:
		moveq	#0,d0
		move.b	(a0)+,d0
		move.w	(a1)+,d2
		move.w	#$A0,d3
		lea	(Map_BlueSpheresNum_).l,a3
		move.w	#make_art_tile(ArtTile_BSResult_Misc,0,1),d6
		bsr.w	BlueSpheres_DrawMapping
		dbf	d5,.numbers
		; Original seven orbiting objects, local project's art/mapping.
		lea	(BSph_State+BSph_ResultCoords).l,a1
		moveq	#0,d4
		moveq	#7-1,d5
.emeralds:
		move.w	d4,d0
		lea	(Map_SSRE).l,a3
		move.w	#make_art_tile(ArtTile_SS_Results_Emeralds,0,0),d6
		move.w	(a1)+,d2
		move.w	(a1)+,d3
		bsr.w	BlueSpheres_DrawMapping
		addq.w	#1,d4
		dbf	d5,.emeralds
		moveq	#Sprite_Table_Max-1,d0
		sub.w	d7,d0
		move.b	d0,(v_spritecount).w
		tst.w	d7
		bmi.w	.return
		clr.w	(a6)
		clr.b	3(a6)
.return:
		rts

; The four source pose frames B0-B3, exact S3&K six-byte mappings and
; DPLC words rebased from source tile D76 into the imported pose sheet.
BlueSpheres_ResultPoseMap:
		dc.w .B0-BlueSpheres_ResultPoseMap,.B1-BlueSpheres_ResultPoseMap,.B2-BlueSpheres_ResultPoseMap,.B3-BlueSpheres_ResultPoseMap
.B0:	dc.w 2
		dc.b $EC,$D,0,0,$FF,$EA
		dc.b $FC,$A,0,8,$FF,$F2
.B1:	dc.w 3
		dc.b $EC,8,0,0,$FF,$EF
		dc.b $F4,$D,0,3,$FF,$EF
		dc.b 4,9,0,$B,$FF,$EF
.B2:	dc.w 3
		dc.b $EC,8,0,0,$FF,$EF
		dc.b $F4,$D,0,3,$FF,$EF
		dc.b 4,9,0,$B,$FF,$EF
.B3:	dc.w 3
		dc.b $EC,8,0,0,$FF,$EF
		dc.b $F4,$D,0,3,$FF,$EF
		dc.b 4,9,0,$B,$FF,$EF
BlueSpheres_ResultPoseDPLC:
		dc.w .B0-BlueSpheres_ResultPoseDPLC,.B1-BlueSpheres_ResultPoseDPLC,.B2-BlueSpheres_ResultPoseDPLC,.B3-BlueSpheres_ResultPoseDPLC
.B0:	dc.w 2,$7000,$8008
.B1:	dc.w 3,$2011,$7014,$501C
.B2:	dc.w 3,$2011,$7022,$501C
.B3:	dc.w 3,$2011,$702A,$501C

BlueSpheres_ResultPLC:
		dc.w 3-1
		dc.l BlueSpheres_ResultLogoArt
		dc.w ArtTile_BSResult_BG*tile_size
		dc.l BlueSpheres_ResultLargeArt
		dc.w ArtTile_BSResult_Title*tile_size
		dc.l Nem_ResultEm
		dc.w ArtTile_SS_Results_Emeralds*tile_size
BlueSpheres_ResultLogoArt:
		binclude "art/Bonus & Special Stage/Blue Spheres/Results/Logo.nem"
		even
BlueSpheres_ResultLargeArt:
		binclude "art/Bonus & Special Stage/Blue Spheres/Results/Large Text.nem"
		even
BlueSpheres_ResultNormalArt:
		binclude "art/Bonus & Special Stage/Blue Spheres/Results/Normal Text.kospm"
		even
BlueSpheres_ResultPoseArt:
		binclude "art/Bonus & Special Stage/Blue Spheres/Results/Sonic Pose.unc"
		even
BlueSpheres_ResultBGMap:
		binclude "tilemaps/Blue Spheres/Results BG.eni"
		even
BlueSpheres_ResultPalette:
		binclude "palette/Blue Spheres/Results.bin"
		even
		include "mappings/sprite/Blue Spheres/Results Text.asm"
		even
		include "mappings/sprite/Blue Spheres/Results Numbers.asm"
		even

BlueSpheres_ResultCongratulations:
		dc.w make_art_tile(ArtTile_BSResult_Title,0,1)+$7,make_art_tile(ArtTile_BSResult_Title,0,1)+$8,make_art_tile(ArtTile_BSResult_Title,0,1)+$7,make_art_tile(ArtTile_BSResult_Title,0,1)+$807,make_art_tile(ArtTile_BSResult_Title,0,1)+$1B,make_art_tile(ArtTile_BSResult_Title,0,1)+$811,make_art_tile(ArtTile_BSResult_Title,0,1)+$7,make_art_tile(ArtTile_BSResult_Title,0,1)+$8
		dc.w make_art_tile(ArtTile_BSResult_Title,0,1)+$20,make_art_tile(ArtTile_BSResult_Title,0,1)+$21,make_art_tile(ArtTile_BSResult_Title,0,1)+$0,make_art_tile(ArtTile_BSResult_Title,0,1)+$800,make_art_tile(ArtTile_BSResult_Title,0,1)+$28,make_art_tile(ArtTile_BSResult_Title,0,1)+$29,make_art_tile(ArtTile_BSResult_Title,0,1)+$11,make_art_tile(ArtTile_BSResult_Title,0,1)+$811
		dc.w make_art_tile(ArtTile_BSResult_Title,0,1)+$11,make_art_tile(ArtTile_BSResult_Title,0,1)+$13,make_art_tile(ArtTile_BSResult_Title,0,1)+$0,make_art_tile(ArtTile_BSResult_Title,0,1)+$800,make_art_tile(ArtTile_BSResult_Title,0,1)+$28,make_art_tile(ArtTile_BSResult_Title,0,1)+$29,make_art_tile(ArtTile_BSResult_Title,0,1)+$11,make_art_tile(ArtTile_BSResult_Title,0,1)+$7
		dc.w make_art_tile(ArtTile_BSResult_Title,0,1)+$807,make_art_tile(ArtTile_BSResult_Title,0,1)+$1B,make_art_tile(ArtTile_BSResult_Title,0,1)+$811,make_art_tile(ArtTile_BSResult_Title,0,1)+$821,make_art_tile(ArtTile_BSResult_Title,0,1)+$C,make_art_tile(ArtTile_BSResult_Title,0,1)+$812
		dc.w make_art_tile(ArtTile_BSResult_Title,0,1)+$9,make_art_tile(ArtTile_BSResult_Title,0,1)+$A,make_art_tile(ArtTile_BSResult_Title,0,1)+$9,make_art_tile(ArtTile_BSResult_Title,0,1)+$809,make_art_tile(ArtTile_BSResult_Title,0,1)+$1D,make_art_tile(ArtTile_BSResult_Title,0,1)+$1F,make_art_tile(ArtTile_BSResult_Title,0,1)+$9,make_art_tile(ArtTile_BSResult_Title,0,1)+$10
		dc.w make_art_tile(ArtTile_BSResult_Title,0,1)+$25,make_art_tile(ArtTile_BSResult_Title,0,1)+$26,make_art_tile(ArtTile_BSResult_Title,0,1)+$1,make_art_tile(ArtTile_BSResult_Title,0,1)+$2,make_art_tile(ArtTile_BSResult_Title,0,1)+$2A,make_art_tile(ArtTile_BSResult_Title,0,1)+$2B,make_art_tile(ArtTile_BSResult_Title,0,1)+$815,make_art_tile(ArtTile_BSResult_Title,0,1)+$15
		dc.w make_art_tile(ArtTile_BSResult_Title,0,1)+$B,make_art_tile(ArtTile_BSResult_Title,0,1)+$1A,make_art_tile(ArtTile_BSResult_Title,0,1)+$1,make_art_tile(ArtTile_BSResult_Title,0,1)+$2,make_art_tile(ArtTile_BSResult_Title,0,1)+$2A,make_art_tile(ArtTile_BSResult_Title,0,1)+$2B,make_art_tile(ArtTile_BSResult_Title,0,1)+$12,make_art_tile(ArtTile_BSResult_Title,0,1)+$9
		dc.w make_art_tile(ArtTile_BSResult_Title,0,1)+$809,make_art_tile(ArtTile_BSResult_Title,0,1)+$1D,make_art_tile(ArtTile_BSResult_Title,0,1)+$1F,make_art_tile(ArtTile_BSResult_Title,0,1)+$27,make_art_tile(ArtTile_BSResult_Title,0,1)+$6,make_art_tile(ArtTile_BSResult_Title,0,1)+$3D
BlueSpheres_ResultPerfectText:
		dc.w make_art_tile(ArtTile_BSResult_Title,0,1)+$20,make_art_tile(ArtTile_BSResult_Title,0,1)+$21,make_art_tile(ArtTile_BSResult_Title,0,1)+$3,make_art_tile(ArtTile_BSResult_Title,0,1)+$C,make_art_tile(ArtTile_BSResult_Title,0,1)+$20,make_art_tile(ArtTile_BSResult_Title,0,1)+$21,make_art_tile(ArtTile_BSResult_Title,0,1)+$3,make_art_tile(ArtTile_BSResult_Title,0,1)+$C
		dc.w make_art_tile(ArtTile_BSResult_Title,0,1)+$3,make_art_tile(ArtTile_BSResult_Title,0,1)+$C,make_art_tile(ArtTile_BSResult_Title,0,1)+$7,make_art_tile(ArtTile_BSResult_Title,0,1)+$8,make_art_tile(ArtTile_BSResult_Title,0,1)+$28,make_art_tile(ArtTile_BSResult_Title,0,1)+$29
		dc.w make_art_tile(ArtTile_BSResult_Title,0,1)+$22,make_art_tile(ArtTile_BSResult_Title,0,1)+$23,make_art_tile(ArtTile_BSResult_Title,0,1)+$5,make_art_tile(ArtTile_BSResult_Title,0,1)+$D,make_art_tile(ArtTile_BSResult_Title,0,1)+$25,make_art_tile(ArtTile_BSResult_Title,0,1)+$26,make_art_tile(ArtTile_BSResult_Title,0,1)+$E,make_art_tile(ArtTile_BSResult_Title,0,1)+$F
		dc.w make_art_tile(ArtTile_BSResult_Title,0,1)+$5,make_art_tile(ArtTile_BSResult_Title,0,1)+$D,make_art_tile(ArtTile_BSResult_Title,0,1)+$9,make_art_tile(ArtTile_BSResult_Title,0,1)+$A,make_art_tile(ArtTile_BSResult_Title,0,1)+$2A,make_art_tile(ArtTile_BSResult_Title,0,1)+$2B
