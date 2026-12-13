; ---------------------------------------------------------------------------
; Sprite mappings - harpoon (LZ)
; S1 mappings converted to six-byte S2 sprite pieces.
; ---------------------------------------------------------------------------

Map_Harp:
		dc.w .h0-Map_Harp,.h1-Map_Harp,.h2-Map_Harp
		dc.w .v0-Map_Harp,.v1-Map_Harp,.v2-Map_Harp

.h0:	dc.w 1	; horizontal, retracted
		dc.b -4,4
		dc.w 0,-8

.h1:	dc.w 1	; horizontal, moving
		dc.b -4,$C
		dc.w 2,-8

.h2:	dc.w 2	; horizontal, extended
		dc.b -4,8
		dc.w 6,-8
		dc.b -4,8
		dc.w 3,$10

.v0:	dc.w 1	; vertical, retracted
		dc.b -8,1
		dc.w 9,-4

.v1:	dc.w 1	; vertical, moving
		dc.b -$18,3
		dc.w $B,-4

.v2:	dc.w 2	; vertical, extended
		dc.b -$28,2
		dc.w $B,-4
		dc.b -$10,2
		dc.w $F,-4
		even
