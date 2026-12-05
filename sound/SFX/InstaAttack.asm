; S3&K 5ce792968973cdf6a5b4858a01d28af9d9f151b7; editable imported SFX.
Sfx_InstaAttack_Header:
	smpsHeaderStartSong 3
	smpsHeaderVoice     Sfx_InstaAttack_Voices
	smpsHeaderTempoSFX  $01
	smpsHeaderChanSFX   $01

	smpsHeaderSFXChannel cPSG3, Sfx_InstaAttack_PSG3,	$10, $00

; PSG3 Data
Sfx_InstaAttack_PSG3:
	smpsPSGform         $E7
	smpsPSGvoice        sTone_17
	dc.b	nCs6, $04
	smpsModSet          $02, $01, $06, $07
	dc.b	nE5, $10
	smpsStop

; Song seems to not use any FM voices
Sfx_InstaAttack_Voices:
