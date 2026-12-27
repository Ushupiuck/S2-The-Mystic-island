; ---------------------------------------------------------------------------
; HUD DPLCs. Each byte selects one 8x8 pattern by byte offset into the
; source pointer table. $80 erases the cell, $FF is an invalid RAM tag.
; The HUD writes during the current interrupt, after the DMA queue drains.
; ---------------------------------------------------------------------------
DPLC_HUD_Glyphs:
.tile	set	0
		rept	18			; 0123456789ABCDEF:.
		dc.l	Art_HUD+.tile*tile_size
.tile	set	.tile+1
		endm
DPLC_HUD_Glyphs_End:

DPLC_HUD_Frames:
.frame	set	0
		rept	60
.value	set	.frame*100/60
		dc.b	(.value/10)*4,(.value#10)*4
.frame	set	.frame+1
		endm
DPLC_HUD_Frames_End:

		charset ' ',HUD_Cue_Blank
		charset '0',0
		charset ':',16*4
		charset '.',17*4
DPLC_HUD_Base:	dc.b "      0"		; the fixed zero completes the score
		dc.b "0:00.00"
		dc.b "  0"		; ring spill
DPLC_HUD_Base_End:
	if (DPLC_HUD_Base_End-DPLC_HUD_Base)<>(ArtTile_HUD_End-ArtTile_HUD_Numbers)
		fatal "HUD startup cues must fill the counter bank."
	endif
		charset
		even

; A pair is two consecutive one-tile cues, tens first.
DPLC_HUD_Pairs:
.value	set	0
		rept	100
		dc.b	(.value/10)*4,(.value#10)*4
.value	set	.value+1
		endm
DPLC_HUD_Pairs_End:
