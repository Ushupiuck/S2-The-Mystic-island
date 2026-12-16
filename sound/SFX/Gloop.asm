Sfx_Gloop_Header:
	smpsHeaderStartSong 2
	smpsHeaderVoice     Sfx_Gloop_Voices
	smpsHeaderTempoSFX  $01
	smpsHeaderChanSFX   $01

	smpsHeaderSFXChannel cFM5, Sfx_Gloop_FM5,	$00, $00

; FM5 Data
Sfx_Gloop_FM5:
	smpsSetvoice        $00
	smpsModSet          $01, $01, $7F, $F1
	; Original CPZ groups have six droplets spaced three frames apart.
	; The old alternating-request filter retriggered on droplets 1, 3, 5.
	; A single lead-object request now reproduces that rhythm in the score.
	dc.b	nF3, $06, nF3, $06, nF3, $0A
	smpsStop

Sfx_Gloop_Voices:
;	Voice $00
;	$47
;	$03, $02, $02, $04, 	$5F, $5F, $5F, $5F, 	$0E, $11, $1A, $0A
;	$09, $0A, $0A, $0A, 	$4F, $3F, $3F, $3F, 	$7F, $80, $80, $A3
	smpsVcAlgorithm     $07
	smpsVcFeedback      $00
	smpsVcUnusedBits    $01
	smpsVcDetune        $00, $00, $00, $00
	smpsVcCoarseFreq    $04, $02, $02, $03
	smpsVcRateScale     $01, $01, $01, $01
	smpsVcAttackRate    $1F, $1F, $1F, $1F
	smpsVcAmpMod        $00, $00, $00, $00
	smpsVcDecayRate1    $0A, $1A, $11, $0E
	smpsVcDecayRate2    $0A, $0A, $0A, $09
	smpsVcDecayLevel    $03, $03, $03, $04
	smpsVcReleaseRate   $0F, $0F, $0F, $0F
	smpsVcTotalLevel    $23, $00, $00, $7F

