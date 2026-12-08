; ---------------------------------------------------------------------------
; Title selector and Options (MD CPU).
; S2 Final's boxed options and directional input use Mystic Island's shared
; menu loader, font, animated background and sound-test controls.
; ---------------------------------------------------------------------------
TitleMenu_OnePlayer	equ 0
TitleMenu_Options	equ 1
TitleMenu_LevelSelect	equ 2
TitleMenu_PlayerChoice	equ 4
TitleMenu_SoundTest	equ 5

TitleMenu_TopRow	equ 7
TitleMenu_FirstBox	equ 7
TitleMenu_SecondBox	equ 14
TitleMenu_OnlyBox	equ 11
TitleMenu_LastRow	equ 21
TitleMenu_Rows		equ TitleMenu_LastRow-TitleMenu_TopRow+1
TitleMenu_BoxLeft	equ 8
TitleMenu_BoxWidth	equ 24
TitleMenu_BoxHeight	equ 5
TitleMenu_Star		equ make_art_tile(ArtTile_LevelSelect_MenuFont+$A,3,0) ; ASCII asterisk
; The original backdrop remains in the first 40x28 cells of Chunk_Table.
TitleMenu_Backdrop	equ Chunk_Table+40*28*2
TitleMenu_Text		equ TitleMenu_Backdrop+TitleMenu_Rows*80
	if TitleMenu_Text+TitleMenu_Rows*80>Chunk_Table_End
		fatal "Title menu planes exceed the chunk table overlay."
	endif

TitleMenu_Init:
		move.w	#SndID_Blip,d0
		jsr	(PlaySound_Special).l
		clr.w	(Player_option).w
		clr.w	(v_generictimer).w
		jsr	(MenuScreen_Prepare).l
		lea	TitleMenu_BoxArt(pc),a1
		locVRAM	tiles_to_bytes(ArtTile_TitleMenu_Box)
		moveq	#TitleMenu_BoxTiles*8-1,d0
.art:
		move.l	(a1)+,(vdp_data_port).l
		dbf	d0,.art
		bsr.w	TitleMenu_Draw
		jsr	(MenuScreen_Show).l

TitleMenu_Loop:
		move.w	#Vint_Title,(v_vbla_routine).w
		jsr	(WaitForVint).l
		disable_ints
		jsr	(MenuScreen_AnimateBackground).l
		enable_ints
		move.b	(v_jpadpress1).w,d1
		or.b	(v_jpadpress2).w,d1
		beq.s	TitleMenu_Loop
		move.w	(Player_option).w,d0
		cmpi.w	#TitleMenu_PlayerChoice,d0
		bhs.w	TitleMenu_OptionControls
		btst	#bitB,d1
		bne.s	.title
		cmpi.w	#TitleMenu_LevelSelect,d0
		bne.s	.firstPage
		btst	#bitL,d1
		beq.s	.confirm
		moveq	#TitleMenu_OnePlayer,d0
		bra.w	TitleMenu_Choose
.firstPage:
		btst	#bitR,d1
		beq.s	.vertical
		tst.b	(f_levselcheat).w
		beq.s	.vertical
		moveq	#TitleMenu_LevelSelect,d0
		bra.w	TitleMenu_Choose
.vertical:
		move.b	d1,d2
		andi.b	#btnUp+btnDn,d2
		beq.s	.confirm
		eori.w	#1,d0
		bra.w	TitleMenu_Choose
.confirm:
		andi.b	#btnStart+btnA+btnC,d1
		beq.s	TitleMenu_Loop
		tst.w	d0
		bne.s	.otherEntry
		jmp	(PlayLevel).l		; launch directly until save selection exists
.otherEntry:
		cmpi.w	#TitleMenu_Options,d0
		beq.s	.options
		tst.b	(f_levselcheat).w
		beq.w	TitleMenu_Loop
		jmp	(LevelSelect_Init).l
.options:
		move.w	#TitleMenu_PlayerChoice,(Player_option).w
		move.w	#MusID_Options,d0
		jsr	(PlayMusic).l
		bra.w	TitleMenu_Redraw
.title:
		rts				; the dispatcher re-enters the title screen

TitleMenu_OptionControls:
		move.b	d1,d2
		andi.b	#btnB+btnStart,d2
		bne.s	.leave
		move.b	d1,d2
		andi.b	#btnUp+btnDn,d2
		bne.s	.toggle
		cmpi.w	#TitleMenu_SoundTest,d0
		beq.s	.sound
		andi.b	#btnL+btnR,d1
		beq.w	TitleMenu_Loop
		move.w	(Player_mode).w,d0
		btst	#bitL,d1
		beq.s	.next
		subq.w	#1,d0
		bpl.s	.store
		moveq	#PlayerMode_Tails,d0
		bra.s	.store
.next:
		addq.w	#1,d0
		cmpi.w	#PlayerMode_Tails+1,d0
		blo.s	.store
		moveq	#PlayerMode_SonicAndTails,d0
.store:
		move.w	d0,(Player_mode).w
		bra.s	TitleMenu_Redraw
.toggle:
		eori.w	#1,d0
		bra.s	TitleMenu_Choose
.sound:
		move.b	d1,d2
		andi.b	#btnL+btnR,d2
		beq.s	.play
		move.b	d2,d1
		jsr	(MenuScreen_AdjustSound).l
		bra.s	TitleMenu_Redraw
.play:
		andi.b	#btnA+btnC,d1
		beq.w	TitleMenu_Loop
		move.w	(v_levselsound).w,d0
		jsr	(PlaySound_Special).l
		bra.w	TitleMenu_Loop
.leave:
		move.w	#TitleMenu_Options,(Player_option).w
		move.w	#MusID_Title,d0
		jsr	(PlayMusic).l
		bra.s	TitleMenu_Redraw

TitleMenu_Choose:
		move.w	d0,(Player_option).w
		move.w	#SndID_Blip,d0
		jsr	(PlaySound_Special).l
TitleMenu_Redraw:
		bsr.s	TitleMenu_Draw
		bra.w	TitleMenu_Loop

; Composite only the rows the menu uses. Reuse the decoded backdrop on page
; changes so the unoccupied cells reveal the current animation frame.
TitleMenu_Draw:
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
		lea	TitleMenu_MainBoxes(pc),a5
		cmpi.w	#TitleMenu_LevelSelect,d7
		blo.s	.box
		lea	TitleMenu_DebugBoxes(pc),a5
		beq.s	.box
		lea	TitleMenu_OptionBoxes(pc),a5
.box:
		move.w	(a5)+,d0
		bmi.s	.extras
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
.extras:
		cmpi.w	#TitleMenu_PlayerChoice,d7
		bhs.s	.values
		tst.b	(f_levselcheat).w
		beq.s	.backHint
		move.w	#make_art_tile(ArtTile_LevelSelect_MenuFont+$1E,3,0),d0
		lea	(13-TitleMenu_TopRow)*80+34*2(a4),a2
		cmpi.w	#TitleMenu_LevelSelect,d7
		bne.s	.arrow
		subq.w	#2,d0
		lea	(13-TitleMenu_TopRow)*80+5*2(a4),a2
.arrow:
		move.w	d0,(a2)
		bra.s	.backHint
.values:
		moveq	#0,d3
		cmpi.w	#TitleMenu_PlayerChoice,d7
		bne.s	.character
		move.w	#MenuScreen_Highlight,d3
.character:
		lea	(TitleMenu_FirstBox+3-TitleMenu_TopRow)*80+12*2(a4),a2
		jsr	(MenuScreen_WriteCharacter).l
		eori.w	#MenuScreen_Highlight,d3
		lea	(TitleMenu_SecondBox+3-TitleMenu_TopRow)*80+12*2(a4),a2
		jsr	(MenuScreen_WriteSound).l
.backHint:
		moveq	#0,d3
		lea	TitleMenu_BackHint(pc),a1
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

; One corner, top edge, left edge and solid fill form every box. Mirror the
; outer pieces on the right and bottom, and reuse the font's palette ramps.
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

TitleMenu_MainBoxes:
		dc.w (TitleMenu_FirstBox-TitleMenu_TopRow)*80,TitleMenu_OnePlayer
		dc.w (TitleMenu_FirstBox+2-TitleMenu_TopRow)*80+16*2
		dc.l TitleMenu_OnePlayerText
		dc.w (TitleMenu_SecondBox-TitleMenu_TopRow)*80,TitleMenu_Options
		dc.w (TitleMenu_SecondBox+2-TitleMenu_TopRow)*80+16*2
		dc.l TitleMenu_OptionsText
		dc.w -1
TitleMenu_DebugBoxes:
		dc.w (TitleMenu_OnlyBox-TitleMenu_TopRow)*80,TitleMenu_LevelSelect
		dc.w (TitleMenu_OnlyBox+2-TitleMenu_TopRow)*80+14*2
		dc.l TitleMenu_LevelSelectText
		dc.w -1
TitleMenu_OptionBoxes:
		dc.w (TitleMenu_FirstBox-TitleMenu_TopRow)*80,TitleMenu_PlayerChoice
		dc.w (TitleMenu_FirstBox+1-TitleMenu_TopRow)*80+12*2
		dc.l TitleMenu_PlayerText
		dc.w (TitleMenu_SecondBox-TitleMenu_TopRow)*80,TitleMenu_SoundTest
		dc.w (TitleMenu_SecondBox+1-TitleMenu_TopRow)*80+12*2
		dc.l TitleMenu_SoundText
		dc.w -1

TitleMenu_OnePlayerText:	dc.b "1 PLAYER",$FF
TitleMenu_OptionsText:	dc.b "OPTIONS",$FF
TitleMenu_LevelSelectText:	dc.b "LEVEL SELECT",$FF
TitleMenu_PlayerText:	dc.b "PLAYER SELECT",$FF
TitleMenu_SoundText:	dc.b "SOUND TEST",$FF
TitleMenu_BackHint:	dc.b "B BACK",$FF
		even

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
