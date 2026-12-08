Map_TitleEmblem:
		dc.w .jp-Map_TitleEmblem,.export-Map_TitleEmblem
.jp:		dc.w 10
		dc.w $000C,$A0F6,$FFB0
		dc.w $0008,$A0FA,$FFD0
		dc.w $0008,$A0FD,$0018
		dc.w $000C,$A100,$0030
		dc.w $2F0F,$C0DD,$FFEC	; numeral 2
		dc.w $2F03,$C0ED,$000C	; numeral 2
		dc.w $4F0C,$C0F1,$FFEC	; numeral 2
		dc.w $4F00,$C0F5,$000C	; numeral 2
		dc.w $000C,$4000+ArtTile_Title_Sonic_And_Tails+$10,$FFE8	; low-priority mask, Sonic palette (line 3)
		dc.w $0004,$4000+ArtTile_Title_Sonic_And_Tails+$10,$0008
.export:	dc.w 11
		dc.w $000C,$A0F6,$FFB0
		dc.w $0008,$A0FA,$FFD0
		dc.w $0008,$A0FD,$0018
		dc.w $000C,$A100,$0030
		dc.w $2F0F,$C0DD,$FFEC	; numeral 2
		dc.w $2F03,$C0ED,$000C	; numeral 2
		dc.w $4F0C,$C0F1,$FFEC	; numeral 2
		dc.w $4F00,$C0F5,$000C	; numeral 2
		dc.w $000C,$4000+ArtTile_Title_Sonic_And_Tails+$10,$FFE8	; low-priority mask, Sonic palette (line 3)
		dc.w $0004,$4000+ArtTile_Title_Sonic_And_Tails+$10,$0008
		dc.w $0804,$A104,$0058
		even
