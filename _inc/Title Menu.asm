; Title selector stays in the live title scene. Options uses the shared menu engine.
TitleMenu_OnePlayer equ 0
TitleMenu_Options equ 1
TitleMenu_LevelSelect equ 2
Options_Difficulty equ 0
Options_BlueSpheres equ 1
Options_SoundTest equ 2
TitleMenu_TopRow equ 3
TitleMenu_FirstBox equ 3
TitleMenu_SecondBox equ 10
TitleMenu_ThirdBox equ 17
TitleMenu_LastRow equ 24
TitleMenu_Rows equ TitleMenu_LastRow-TitleMenu_TopRow+1
TitleMenu_BoxLeft equ 8
TitleMenu_BoxWidth equ 24
TitleMenu_BoxHeight equ 5
TitleMenu_Star equ make_art_tile(ArtTile_LevelSelect_MenuFont+$A,3,0)
TitleMenu_Backdrop equ Chunk_Table+40*28*2
TitleMenu_Text equ TitleMenu_Backdrop+TitleMenu_Rows*80
	if TitleMenu_Text+TitleMenu_Rows*80>Chunk_Table_End
		fatal "Options tilemaps exceed the chunk table overlay."
	endif

TitleMenu_OpenTitle:
		clr.l	(v_pressstart).w
		clr.w	(Player_option).w
		move.w	#SndID_Blip,d0
		jsr	(PlaySound_Special).l
		bsr.w	TitleMenu_DrawTitle
		jmp	(TitleScreen_Loop).l

TitleMenu_TitleControls:
		move.b	(v_jpadpress1).w,d1
		or.b	(v_jpadpress2).w,d1
		btst	#bitB,d1
		bne.w	.back
		move.w	(Player_option).w,d0
		tst.b	(f_levselcheat).w
		beq.s	.vertical
		btst	#bitR,d1
		bne.s	.debug
		btst	#bitL,d1
		bne.s	.first
.vertical:
		move.b	d1,d2
		andi.b	#btnUp+btnDn,d2
		beq.s	.confirm
		moveq	#TitleMenu_Options,d2
		tst.b	(f_levselcheat).w
		beq.s	.adjust
		moveq	#TitleMenu_LevelSelect,d2
.adjust:
		jsr	(MenuScreen_AdjustCursor).l
		bra.s	.choose
.debug:
		moveq	#TitleMenu_LevelSelect,d0
		bra.s	.choose
.first:
		moveq	#TitleMenu_OnePlayer,d0
.choose:
		move.w	d0,(Player_option).w
		move.w	#SndID_Blip,d0
		jsr	(PlaySound_Special).l
		bsr.w	TitleMenu_DrawTitle
		jmp	(TitleScreen_Loop).l
.confirm:
		andi.b	#btnStart+btnA+btnC,d1
		beq.w	.stay
		tst.w	d0
		beq.w	.play
		cmpi.w	#TitleMenu_Options,d0
		beq.w	Options_Init
		jmp	(LevelSelect_Init).l
.play:
		jmp	(PlayLevel).l
.back:
		move.w	#-1,(Player_option).w
		bsr.w	TitleMenu_ClearTitle
		move.l	#PressStartButton,(v_pressstart).w
		move.b	#-1,(v_pressstart+ob2ndRout).w
		move.w	#640,(v_generictimer).w
.stay:
		jmp	(TitleScreen_Loop).l

; Three centered, fixed-width rows; unselected labels use the same title palette.
TitleMenu_ClearTitle:
TitleMenu_DrawTitle:
		moveq	#0,d6
		lea	TitleMenu_TitleRows(pc),a3
.loop:
		move.l	(a3)+,d1
		move.l	(a3)+,d0
		cmp.w	(Player_option).w,d6
		bne.s	.normal
		move.l	d0,d1
.normal:
		tst.w	(Player_option).w
		bmi.s	.blank
		cmpi.w	#TitleMenu_LevelSelect,d6
		bne.s	.upload
		tst.b	(f_levselcheat).w
		bne.s	.upload
.blank:
		move.l	#TitleMenu_BlankRow,d1
.upload:
		move.w	d6,d2
		lsl.w	#7,d2
		addi.w	#vram_fg+22*128+12*2,d2
		moveq	#16,d3
		jsr	(QueueDMATransfer).l
		addq.w	#1,d6
		cmpi.w	#3,d6
		blo.s	.loop
		rts
TitleMenu_TitleRows:
		dc.l TitleMenu_PlayRow,TitleMenu_PlaySelected
		dc.l TitleMenu_OptionsRow,TitleMenu_OptionsSelected
		dc.l TitleMenu_DebugRow,TitleMenu_DebugSelected
TitleMenu_PlayRow:
		dc.w 0,0,0,0,$E000+ArtTile_Title_MenuFont+$11,0,$E000+ArtTile_Title_MenuFont+$30,$E000+ArtTile_Title_MenuFont+$2C,$E000+ArtTile_Title_MenuFont+$21,$E000+ArtTile_Title_MenuFont+$39,$E000+ArtTile_Title_MenuFont+$25,$E000+ArtTile_Title_MenuFont+$32,0,0,0,0
TitleMenu_PlaySelected:
		dc.w 0,0,0,$E000+ArtTile_Title_MenuFont+$A,$E000+ArtTile_Title_MenuFont+$11,0,$E000+ArtTile_Title_MenuFont+$30,$E000+ArtTile_Title_MenuFont+$2C,$E000+ArtTile_Title_MenuFont+$21,$E000+ArtTile_Title_MenuFont+$39,$E000+ArtTile_Title_MenuFont+$25,$E000+ArtTile_Title_MenuFont+$32,$E000+ArtTile_Title_MenuFont+$A,0,0,0
TitleMenu_OptionsRow:
		dc.w 0,0,0,0,$E000+ArtTile_Title_MenuFont+$2F,$E000+ArtTile_Title_MenuFont+$30,$E000+ArtTile_Title_MenuFont+$34,$E000+ArtTile_Title_MenuFont+$29,$E000+ArtTile_Title_MenuFont+$2F,$E000+ArtTile_Title_MenuFont+$2E,$E000+ArtTile_Title_MenuFont+$33,0,0,0,0,0
TitleMenu_OptionsSelected:
		dc.w 0,0,0,$E000+ArtTile_Title_MenuFont+$A,$E000+ArtTile_Title_MenuFont+$2F,$E000+ArtTile_Title_MenuFont+$30,$E000+ArtTile_Title_MenuFont+$34,$E000+ArtTile_Title_MenuFont+$29,$E000+ArtTile_Title_MenuFont+$2F,$E000+ArtTile_Title_MenuFont+$2E,$E000+ArtTile_Title_MenuFont+$33,$E000+ArtTile_Title_MenuFont+$A,0,0,0,0
TitleMenu_DebugRow:
		dc.w 0,0,$E000+ArtTile_Title_MenuFont+$2C,$E000+ArtTile_Title_MenuFont+$25,$E000+ArtTile_Title_MenuFont+$36,$E000+ArtTile_Title_MenuFont+$25,$E000+ArtTile_Title_MenuFont+$2C,0,$E000+ArtTile_Title_MenuFont+$33,$E000+ArtTile_Title_MenuFont+$25,$E000+ArtTile_Title_MenuFont+$2C,$E000+ArtTile_Title_MenuFont+$25,$E000+ArtTile_Title_MenuFont+$23,$E000+ArtTile_Title_MenuFont+$34,0,0
TitleMenu_DebugSelected:
		dc.w 0,$E000+ArtTile_Title_MenuFont+$A,$E000+ArtTile_Title_MenuFont+$2C,$E000+ArtTile_Title_MenuFont+$25,$E000+ArtTile_Title_MenuFont+$36,$E000+ArtTile_Title_MenuFont+$25,$E000+ArtTile_Title_MenuFont+$2C,0,$E000+ArtTile_Title_MenuFont+$33,$E000+ArtTile_Title_MenuFont+$25,$E000+ArtTile_Title_MenuFont+$2C,$E000+ArtTile_Title_MenuFont+$25,$E000+ArtTile_Title_MenuFont+$23,$E000+ArtTile_Title_MenuFont+$34,$E000+ArtTile_Title_MenuFont+$A,0
TitleMenu_BlankRow:
		dc.w 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0

Options_Init:
		clr.w	(Player_option).w
		clr.w	(v_levseldelay).w
		jsr	(MenuScreen_Prepare).l
		lea	TitleMenu_BoxArt(pc),a1
		locVRAM	tiles_to_bytes(ArtTile_TitleMenu_Box)
		moveq	#TitleMenu_BoxTiles*8-1,d0
.art:
		move.l	(a1)+,(vdp_data_port).l
		dbf	d0,.art
		bsr.w	Options_Draw
		move.w	#MusID_Options,d0
		jsr	(PlayMusic).l
		jsr	(MenuScreen_Show).l

Options_Loop:
		jsr	(MenuScreen_Frame).l
		btst	#bitB,d1
		bne.w	.leave
		jsr	(MenuScreen_VerticalInput).l
		beq.s	.field
		move.w	(Player_option).w,d0
		moveq	#Options_SoundTest,d2
		jsr	(MenuScreen_AdjustCursor).l
		move.w	d0,(Player_option).w
		move.w	#SndID_Blip,d0
		jsr	(PlaySound_Special).l
		bra.w	Options_Redraw
.field:
		move.b	(v_jpadpress1).w,d1
		move.w	(Player_option).w,d0
		beq.s	.difficulty
		cmpi.w	#Options_BlueSpheres,d0
		beq.s	.blue
		move.b	d1,d2
		andi.b	#btnL+btnR+btnA,d2
		beq.s	.soundPlay
		jsr	(MenuScreen_AdjustSound).l
		disable_ints
		move.w	#MenuScreen_Highlight,d3
		move.l	#vdpComm(vram_fg+(TitleMenu_ThirdBox+3)*128+18*2,VRAM,WRITE),d0
		jsr	(MenuScreen_UpdateSound).l
		enable_ints
		bra.w	Options_Loop
.soundPlay:
		andi.b	#btnC+btnStart,d1
		beq.w	Options_Loop
		jsr	(MenuScreen_PlaySound).l
		bra.w	Options_Loop
.difficulty:
		andi.b	#btnL+btnR,d1
		beq.w	Options_Loop
		move.w	(Game_difficulty).l,d0
		moveq	#Difficulty_Hard,d2
		jsr	(MenuScreen_AdjustValue).l
		jsr	(MenuScreen_SetDifficulty).l
		bra.w	Options_Redraw
.blue:
		andi.b	#btnA+btnC+btnStart,d1
		beq.w	Options_Loop
		jmp	(BlueSpheres_Menu).l
.leave:
		move.w	#TitleScreen,(v_gamemode).w
		rts
Options_Redraw:
		bsr.w	Options_Draw
		bra.w	Options_Loop

Options_Draw:
		disable_ints
		lea	(Chunk_Table+TitleMenu_TopRow*80).l,a1
		lea	(TitleMenu_Backdrop).l,a2
		lea	(TitleMenu_Text).l,a3
		move.w	#TitleMenu_Rows*20-1,d0
.clear:
		move.l	(a1)+,(a2)+
		clr.l	(a3)+
		dbf	d0,.clear
		lea	(TitleMenu_Text).l,a4
		move.w	(Player_option).w,d7
		lea	Options_Boxes(pc),a5
.box:
		move.w	(a5)+,d0
		bmi.s	.values
		moveq	#0,d3
		cmp.w	(a5)+,d7
		bne.s	.frame
		move.w	#MenuScreen_Highlight,d3
.frame:
		bsr.w	TitleMenu_DrawBox
		movea.l	a4,a2
		adda.w	(a5)+,a2
		movea.l	(a5)+,a1
		tst.w	d3
		beq.s	.caption
		move.w	#TitleMenu_Star,-2(a2)
.caption:
		jsr	(MenuScreen_WriteString).l
		tst.w	d3
		beq.s	.box
		move.w	#TitleMenu_Star,(a2)
		bra.s	.box
.values:
		moveq	#0,d3
		tst.w	d7
		bne.s	.diff
		move.w	#MenuScreen_Highlight,d3
.diff:
		move.w	(Game_difficulty).l,d0
		lsl.w	#2,d0
		lea	Options_DifficultyNames(pc),a1
		movea.l	(a1,d0.w),a1
		lea	(TitleMenu_FirstBox+3-TitleMenu_TopRow)*80+17*2(a4),a2
		jsr	(MenuScreen_WriteString).l
		moveq	#0,d3
		cmpi.w	#Options_SoundTest,d7
		bne.s	.sound
		move.w	#MenuScreen_Highlight,d3
.sound:
		lea	(TitleMenu_ThirdBox+3-TitleMenu_TopRow)*80+18*2(a4),a2
		jsr	(MenuScreen_WriteSound).l
		moveq	#0,d3
		lea	Options_BackHint(pc),a1
		lea	(TitleMenu_LastRow-TitleMenu_TopRow)*80+17*2(a4),a2
		jsr	(MenuScreen_WriteString).l
		lea	(TitleMenu_Backdrop).l,a1
		move.l	#vdpComm(vram_bg+128*TitleMenu_TopRow,VRAM,WRITE),d0
		bsr.s	.upload
		lea	(TitleMenu_Text).l,a1
		move.l	#vdpComm(vram_fg+128*TitleMenu_TopRow,VRAM,WRITE),d0
		bsr.s	.upload
		enable_ints
		rts
.upload:
		moveq	#40-1,d1
		moveq	#TitleMenu_Rows-1,d2
		jmp	(PlaneMapToVRAM_H40).l

TitleMenu_DrawBox:
		lea	(TitleMenu_Backdrop+TitleMenu_BoxLeft*2).l,a2
		adda.w	d0,a2
		lea	.top(pc),a1
		bsr.s	.row
		lea	.middle(pc),a1
		moveq	#TitleMenu_BoxHeight-3,d5
.sides:
		bsr.s	.row
		dbf	d5,.sides
		lea	.bottom(pc),a1
.row:
		movem.w	(a1),d0-d2
		or.w	d3,d0
		or.w	d3,d1
		or.w	d3,d2
		move.w	d0,(a2)+
		moveq	#TitleMenu_BoxWidth-3,d4
.fill:
		move.w	d1,(a2)+
		dbf	d4,.fill
		move.w	d2,(a2)
		lea	80-(TitleMenu_BoxWidth-1)*2(a2),a2
		rts
.top:		dc.w ArtTile_TitleMenu_Box,ArtTile_TitleMenu_Box+1,ArtTile_TitleMenu_Box+$800
.middle:	dc.w ArtTile_TitleMenu_Box+2,ArtTile_TitleMenu_Box+3,ArtTile_TitleMenu_Box+2+$800
.bottom:	dc.w ArtTile_TitleMenu_Box+$1000,ArtTile_TitleMenu_Box+1+$1000,ArtTile_TitleMenu_Box+$1800

Options_Boxes:
		dc.w (TitleMenu_FirstBox-TitleMenu_TopRow)*80,Options_Difficulty
		dc.w (TitleMenu_FirstBox+1-TitleMenu_TopRow)*80+15*2
		dc.l Options_DifficultyText
		dc.w (TitleMenu_SecondBox-TitleMenu_TopRow)*80,Options_BlueSpheres
		dc.w (TitleMenu_SecondBox+2-TitleMenu_TopRow)*80+14*2
		dc.l Options_BlueText
		dc.w (TitleMenu_ThirdBox-TitleMenu_TopRow)*80,Options_SoundTest
		dc.w (TitleMenu_ThirdBox+1-TitleMenu_TopRow)*80+15*2
		dc.l Options_SoundText
		dc.w -1
Options_DifficultyText: dc.b "DIFFICULTY",$FF
Options_BlueText: dc.b "BLUE SPHERES",$FF
Options_SoundText: dc.b "SOUND TEST",$FF
Options_BackHint: dc.b "B BACK",$FF
Options_Easy: dc.b " EASY ",$FF
Options_Normal: dc.b "NORMAL",$FF
Options_Hard: dc.b " HARD ",$FF
		even
Options_DifficultyNames: dc.l Options_Easy,Options_Normal,Options_Hard
TitleMenu_BoxArt:
		; Top-left corner
		dc.l $00111111,$01777777,$17666666,$17688888
		dc.l $17681111,$17681111,$17681111,$17681111
		; Top edge
		dc.l $11111111,$77777777,$66666666,$88888888
		dc.l $11111111,$11111111,$11111111,$11111111
		; Left edge and fill
		dc.l $17681111,$17681111,$17681111,$17681111
		dc.l $17681111,$17681111,$17681111,$17681111
		dc.l $11111111,$11111111,$11111111,$11111111
		dc.l $11111111,$11111111,$11111111,$11111111
TitleMenu_BoxArt_End:
		if TitleMenu_BoxArt_End-TitleMenu_BoxArt<>TitleMenu_BoxTiles*tile_size
			fatal "Title menu box art size does not match its VRAM bank."
		endif

; Standalone Blue Spheres: shared menu scene, original password codec, no
; campaign rewards. A code can represent either a single board or progression.
BlueSpheres_Menu:
		move.w	#TitleScreen,(v_gamemode).w
		clr.b	(v_bsph_entry).w
		clr.w	(Player_option).w
		clr.b	(BSph_CodeCursor).l
		jsr	(MenuScreen_Prepare).l
		bsr.w	BlueSpheres_MenuEncode
		bsr.w	BlueSpheres_MenuDraw
		move.w	#MusID_Options,d0
		jsr	(PlayMusic).l
		jsr	(MenuScreen_Show).l
BlueSpheres_MenuLoop:
		jsr	(MenuScreen_Frame).l
		move.w	(Player_option).w,d0
		bne.w	.edit
		btst	#bitB,d1
		bne.w	Options_Init
		btst	#bitA,d1
		bne.s	.beginEdit
		andi.b	#btnC+btnStart,d1
		beq.s	BlueSpheres_MenuLoop
		move.b	#BSph_EntryStandalone,(v_bsph_entry).w
		move.w	#BlueSpheres,(v_gamemode).w
		move.b	#3,(v_lives).w
		rts
.beginEdit:
		move.w	#1,(Player_option).w
		clr.b	(BSph_CodeCursor).l
		bra.w	.redraw
.edit:
		btst	#bitB,d1
		bne.s	.cancel
		move.b	d1,d2
		andi.b	#btnStart+btnC,d2
		bne.s	.accept
		moveq	#0,d0
		move.b	(BSph_CodeCursor).l,d0
		move.b	d1,d2
		andi.b	#btnL+btnR,d2
		beq.s	.digit
		moveq	#11,d2
		jsr	(MenuScreen_AdjustValue).l
		move.b	d0,(BSph_CodeCursor).l
		bra.s	.redraw
.digit:
		andi.b	#btnUp+btnDn,d1
		beq.w	BlueSpheres_MenuLoop
		lea	(BSph_CodeDigits).l,a0
		adda.w	d0,a0
		moveq	#0,d0
		move.b	(a0),d0
		moveq	#9,d2
		eori.b	#btnUp+btnDn,d1
		jsr	(MenuScreen_AdjustCursor).l
		move.b	d0,(a0)
		bra.s	.redraw
.accept:
		lea	(BSph_CodeDigits).l,a0
		jsr	(BlueSpheres_DigitsToCode).l
		jsr	(BlueSpheres_DecodeCode).l
		tst.l	d0
		bmi.s	.invalid
		move.l	d0,(BSph_StandaloneLevel).l
		move.b	d1,(BSph_StandaloneProgress).l
.cancel:
		clr.w	(Player_option).w
		bsr.s	BlueSpheres_MenuEncode
		bra.s	.redraw
.invalid:
		move.w	#SndID_Blip,d0
		jsr	(PlaySound_Special).l
		bra.w	BlueSpheres_MenuLoop
.redraw:
		bsr.w	BlueSpheres_MenuDraw
		bra.w	BlueSpheres_MenuLoop

BlueSpheres_MenuEncode:
		move.l	(BSph_StandaloneLevel).l,d0
		moveq	#0,d1
		move.b	(BSph_StandaloneProgress).l,d1
		jsr	(BlueSpheres_EncodeCode).l
		lea	(BSph_CodeDigits).l,a0
		jmp	(BlueSpheres_CodeToDigits).l

BlueSpheres_MenuDraw:
		disable_ints
		lea	(Chunk_Table).l,a4
		movea.l	a4,a2
		move.w	#40*28/2-1,d0
.clear:
		clr.l	(a2)+
		dbf	d0,.clear
		move.w	#MenuScreen_Highlight,d3
		lea	BSMenu_Heading(pc),a1
		lea	5*80+11*2(a4),a2
		jsr	(MenuScreen_WriteString).l
		moveq	#0,d3
		lea	BSMenu_Level(pc),a1
		lea	9*80+12*2(a4),a2
		jsr	(MenuScreen_WriteString).l
		move.l	(BSph_StandaloneLevel).l,d0
		addq.l	#1,d0
		lea	BSMenu_Powers(pc),a1
		moveq	#8,d5
.decimal:
		moveq	#0,d2
		move.l	(a1)+,d4
.divide:
		cmp.l	d4,d0
		blo.s	.digitReady
		sub.l	d4,d0
		addq.w	#1,d2
		bra.s	.divide
.digitReady:
		addi.w	#ArtTile_LevelSelect_MenuFont+$10,d2
		move.w	d2,(a2)+
		dbf	d5,.decimal
		lea	BSMenu_Code(pc),a1
		lea	12*80+10*2(a4),a2
		jsr	(MenuScreen_WriteString).l
		lea	(BSph_CodeDigits).l,a0
		moveq	#0,d5
.code:
		moveq	#0,d3
		tst.w	(Player_option).w
		beq.s	.codeDigit
		cmp.b	(BSph_CodeCursor).l,d5
		bne.s	.codeDigit
		move.w	#MenuScreen_Highlight,d3
.codeDigit:
		moveq	#0,d0
		move.b	(a0)+,d0
		jsr	(MenuScreen_WriteHex).l
		addq.w	#1,d5
		cmpi.w	#12,d5
		blo.s	.code
		moveq	#0,d3
		lea	BSMenu_Play(pc),a1
		tst.w	(Player_option).w
		beq.s	.hint
		lea	BSMenu_Edit(pc),a1
.hint:
		lea	18*80+5*2(a4),a2
		jsr	(MenuScreen_WriteString).l
		lea	BSMenu_Back(pc),a1
		lea	21*80+13*2(a4),a2
		jsr	(MenuScreen_WriteString).l
		lea	(Chunk_Table).l,a1
		move.l	#vdpComm(vram_fg,VRAM,WRITE),d0
		moveq	#39,d1
		moveq	#27,d2
		jsr	(PlaneMapToVRAM_H40).l
		enable_ints
		rts
BSMenu_Powers: dc.l 100000000,10000000,1000000,100000,10000,1000,100,10,1
BSMenu_Heading: dc.b "GET BLUE SPHERES!",$FF
BSMenu_Level: dc.b "LEVEL ",$FF
BSMenu_Code: dc.b "CODE: ",$FF
BSMenu_Play: dc.b "START PLAY   A ENTER CODE",$FF
BSMenu_Edit: dc.b "D-PAD EDIT   C ACCEPT",$FF
BSMenu_Back: dc.b "B BACK/CANCEL",$FF
		even

BlueSpheres_StandaloneFinish:
		bsr.s	BlueSpheres_AdvanceStandalone
BlueSpheres_StandaloneReturn:
		jsr	(BlueSpheres_ResetVDP).l
		bra.w	BlueSpheres_Menu

BlueSpheres_AdvanceStandalone:
		tst.b	(BSph_State+BSph_Failed).l
		bne.s	.return
		tst.b	(BSph_State+BSph_Cleared).l
		beq.s	.return
		tst.b	(BSph_StandaloneProgress).l
		beq.s	.return
		moveq	#1,d0
		tst.w	(BSph_State+BSph_RingsLeft).l
		bne.s	.advance
		moveq	#10,d0
.advance:
		add.l	d0,(BSph_StandaloneLevel).l
		andi.l	#$7FFFFFF,(BSph_StandaloneLevel).l
.return:
		rts
