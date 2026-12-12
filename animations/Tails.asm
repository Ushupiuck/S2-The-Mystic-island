; Tails body animations in standing-first frame order; animation IDs unchanged.
AniTails_:
		dc.w AniTails00-AniTails_
		dc.w AniTails01-AniTails_
		dc.w AniTails02-AniTails_
		dc.w AniTails03-AniTails_
		dc.w AniTails04-AniTails_
		dc.w AniTails05-AniTails_
		dc.w AniTails06-AniTails_
		dc.w AniTails07-AniTails_
		dc.w AniTails08-AniTails_
		dc.w AniTails09-AniTails_
		dc.w AniTails0A-AniTails_
		dc.w AniTails0B-AniTails_
		dc.w AniTails0C-AniTails_
		dc.w AniTails0D-AniTails_
		dc.w AniTails0E-AniTails_
		dc.w AniTails0F-AniTails_
		dc.w AniTails10-AniTails_
		dc.w AniTails11-AniTails_
		dc.w AniTails12-AniTails_
		dc.w AniTails13-AniTails_
		dc.w AniTails14-AniTails_
		dc.w AniTails15-AniTails_
		dc.w AniTails16-AniTails_
		dc.w AniTails17-AniTails_
		dc.w AniTails18-AniTails_
		dc.w AniTails19-AniTails_
		dc.w AniTails1A-AniTails_
		dc.w AniTails1B-AniTails_
		dc.w AniTails1C-AniTails_
		dc.w AniTails1D-AniTails_
		dc.w AniTails1E-AniTails_
		dc.w AniTails1F-AniTails_
		dc.w AniTails20-AniTails_
		dc.w AniTails21-AniTails_
		dc.w AniTails22-AniTails_
		dc.w AniTails23-AniTails_
		dc.w AniTails24-AniTails_
		dc.w AniTails25-AniTails_
		dc.w AniTails26-AniTails_
		dc.w AniTails27-AniTails_
		dc.w AniTails28-AniTails_
		dc.w AniTails29-AniTails_
AniTails00:	dc.b  $FF,   $13,   $14,   $0D,   $0E,   $0F,   $10,   $11,   $12, $FF
AniTails01:	dc.b  $FF, $2D, $2E, $2F, $30, $FF, $FF, $FF, $FF, $FF
AniTails02:	dc.b    1, $3D, $3E, $3F, $FF
AniTails03:	dc.b    0, $3D, $3E, $3F, $FF
AniTails04:	dc.b  $FD, $43, $44, $45, $46, $FF, $FF, $FF, $FF, $FF
AniTails05:	dc.b    7, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $03, $02, $01, $01, $01
		dc.b  $01, $01, $01, $01, $01, $03, $02, $01, $01, $01, $01, $01, $01, $01, $01, $01
		dc.b  $04, $04, $04, $04, $04, $04, $04, $04, $04, $04, $04, $04, $04, $04, $04, $04
		dc.b  $05, $06, $07, $06, $07, $06, $07, $06, $07, $06, $07, $05, $FE, $1C
AniTails06:	dc.b    9, $0A, $0A, $0B, $0B, $0A, $0A, $0B, $0B, $0A, $0A, $0B, $0B, $0A, $0A, $0B
		dc.b  $0B, $0A, $0A, $0B, $0B, $0A, $0B, $FF
AniTails07:	dc.b  $3F, $0C, $FF
AniTails08:	dc.b  $3F, $47, $FF
AniTails09:	dc.b    0, $40, $41, $42, $FF
AniTails0A:	dc.b  $3F, $08, $FF
AniTails0B:	dc.b   $F, $09, $FF
AniTails0C:	dc.b    9, $57, $0B, $FF
AniTails0D:	dc.b    3, $4A, $4B, $4A, $4B, $FD,   0
AniTails0E:	dc.b    9, $C7, $FF
AniTails0F:	dc.b    9, $C7, $C8, $C9, $CA, $CB, $CC, $CD, $CE, $FF
AniTails10:	dc.b    3, $4C, $4D, $4C, $4D, $4C, $4D, $4C, $4D, $4C, $4D, $4C, $4D, $FD,   0
AniTails11:	dc.b    1, $4E, $4F, $FF
AniTails12:	dc.b   $F,   $0D,   $0E,   $0F, $FE,   1
AniTails13:	dc.b   $F, $C3, $C4, $FE,   1
AniTails14:	dc.b  $13, $50, $FF
AniTails15:	dc.b   $B, $51, $51,   $0F,   $10, $FD,   0
AniTails16:	dc.b  $20, $52, $FF
AniTails17:	dc.b  $2F, $52, $FF
AniTails18:	dc.b    3, $52, $FF
; Hurt and ground slide share the airborne-aligned body art. The renderer
; supplies the ground-only Y displacement for the two player slots.
AniTails19:
AniTails1A:	dc.b  $40, $49, $FF
AniTails1B:	dc.b    9, $48, $49, $FF
AniTails1C:	dc.b  $77,   $00, $FF
AniTails1D:	dc.b    3,   $0D,   $0E,   $0F,   $10,   $11,   $12,   $13,   $14, $FF
AniTails1E:	dc.b    3,   $0D,   $0E,   $0F,   $10,   $11,   $12,   $13,   $14, $FF
AniTails1F:	dc.b  $FF, $6E, $6F, $FF, $FF, $FF, $FF, $FF, $FF, $FF
AniTails20:	dc.b  $1F, $53, $FF
AniTails21:	dc.b  $1F, $53, $FF
AniTails22:	dc.b  $1F, $55, $FF
AniTails23:	dc.b  $1F, $54, $FF
AniTails24:	dc.b   $B, $56, $57, $FF
AniTails25:	dc.b    7, $58, $59, $5A, $5B, $5C, $FF
AniTails26:	dc.b    3, $58, $59, $5A, $5B, $5C, $FF
AniTails27:	dc.b    4, $60, $61, $FF
AniTails28:	dc.b   $B, $5D, $5E, $5F, $FF
AniTails29:	dc.b    2, $E9, $E9, $EA, $EB, $EA, $EB, $EA, $EB, $EA, $EB, $EA, $EB, $FD,   0
		even

; Miniature flight rotates in the complete body; its separate rotor frames
; remain blank. Animation IDs $20-$24 still serve the ordinary flight logic.
AniMiniTailsFlight:
		dc.w .fly-AniMiniTailsFlight,.ascend-AniMiniTailsFlight
		dc.w .carry-AniMiniTailsFlight,.carry-AniMiniTailsFlight
		dc.w .tired-AniMiniTailsFlight
.fly:		dc.b 1,$EC,$ED,$FF
.ascend:	dc.b 0,$EC,$ED,$FF
.carry:	dc.b 1,$EE,$EF,$FF
.tired:	dc.b 7,$F0,$F1,$F2,$F3,$FF
		even
