; ---------------------------------------------------------------------------
; Sonic 2 Final title emblem upper rim and numeral 2, separate from the foreground tilemap.
; Numeral uses Sonic palette, with the original full blue ramp.
; The complete emblem and rim use Tails palette (line 2); numeral uses Sonic's line 3.
; Both the plane and sprite art share ArtTile_Title_Foreground, tile zero blank.
; Includes Final's two low-priority masking pieces for the character intro.
; Reuse the four matching character tiles rather than duplicate their art.
; ---------------------------------------------------------------------------
TitleEmblem:
		tst.b	obRoutine(a0)
		bne.s	.display
		addq.b	#2,obRoutine(a0)
		move.w	#$120,obScreenX(a0)
		move.w	#$D8,obScreenY(a0)
		move.l	#Map_TitleEmblem,obMap(a0)
		move.w	#ArtTile_Title_Foreground,obGfx(a0)
		move.b	#8,height_pixels(a0)
		move.w	#$100,obPriority(a0)	; Final priority 2
		move.b	#0,obFrame(a0)
		tst.b	(v_megadrive).w
		bpl.s	.display	; Japanese consoles omit TM
		move.b	#1,obFrame(a0)
.display:
		jmp	(DisplaySprite).l
