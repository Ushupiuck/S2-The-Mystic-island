; ---------------------------------------------------------------------------
; Object 90 - "SONIC TEAM PRESENTS" screen and credits
; ---------------------------------------------------------------------------

Credits:
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	Cred_Index(pc,d0.w),d1
		jmp	Cred_Index(pc,d1.w)
; ===========================================================================
Cred_Index:	dc.w Credits_Init-Cred_Index
		dc.w Credits_Display-Cred_Index
; ===========================================================================

Credits_Init:
		addq.b	#2,obRoutine(a0)
		move.w	#$120,obX(a0)
		move.w	#$F0,obScreenY(a0)
		move.l	#Map_Credits,obMap(a0)
		move.b	#Map_Credits_height,height_pixels(a0)
		move.w	#make_art_tile(ArtTile_Credits_Font,0,0),obGfx(a0)
		move.w	(v_creditsnum).w,d0		; load credits index number
		move.b	d0,obFrame(a0)			; display appropriate credits
		sf	obRender(a0)

		cmpi.w	#TitleScreen,(v_gamemode).w	; but if this is the title screen...
		bne.s	Credits_Display
		move.w	#make_art_tile(ArtTile_SonicTeamPresents,0,0),obGfx(a0)	; we change the VRAM adress
		move.b	#$A,obFrame(a0)			; & manually display "SONIC TEAM PRESENTS"
; ===========================================================================
; loc_18660:
Credits_Display:
		jmp	(DisplaySprite).l
; ===========================================================================
