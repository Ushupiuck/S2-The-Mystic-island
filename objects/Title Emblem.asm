; ---------------------------------------------------------------------------
; Sonic 2 Final title emblem upper rim and numeral 2, separate from the foreground tilemap.
; Numeral uses Sonic palette; backing reconstructed from Sonic 1 title emblem.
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

Map_TitleEmblem:
		dc.w .jp-Map_TitleEmblem,.export-Map_TitleEmblem
.jp:		dc.w 11
		dc.w $000C,$E0F6,$FFB0
		dc.w $0008,$E0FA,$FFD0
		dc.w $0008,$E0FD,$0018
		dc.w $000C,$E100,$0030
		dc.w $2F0B,$C0DE,$FFEC	; numeral 2
		dc.w $2F07,$C0EA,$0004	; numeral 2
		dc.w $4F08,$C0F2,$FFEC	; numeral 2
		dc.w $4F00,$C0F3,$0004	; numeral 2
		dc.w $4F00,$C0F5,$000C	; numeral 2
		dc.w $000C,$4000+ArtTile_Title_Sonic_And_Tails+$10,$FFE8	; low-priority mask, Sonic palette (line 3)
		dc.w $0004,$4000+ArtTile_Title_Sonic_And_Tails+$10,$0008
.export:	dc.w 12
		dc.w $000C,$E0F6,$FFB0
		dc.w $0008,$E0FA,$FFD0
		dc.w $0008,$E0FD,$0018
		dc.w $000C,$E100,$0030
		dc.w $2F0B,$C0DE,$FFEC	; numeral 2
		dc.w $2F07,$C0EA,$0004	; numeral 2
		dc.w $4F08,$C0F2,$FFEC	; numeral 2
		dc.w $4F00,$C0F3,$0004	; numeral 2
		dc.w $4F00,$C0F5,$000C	; numeral 2
		dc.w $000C,$4000+ArtTile_Title_Sonic_And_Tails+$10,$FFE8	; low-priority mask, Sonic palette (line 3)
		dc.w $0004,$4000+ArtTile_Title_Sonic_And_Tails+$10,$0008
		dc.w $0804,$E104,$0058
		even
