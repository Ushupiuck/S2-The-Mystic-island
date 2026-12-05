; S3&K 5ce792968973cdf6a5b4858a01d28af9d9f151b7; editable imported SFX.
Sfx_FireAttack_Header:
	smpsHeaderStartSong 3
	smpsHeaderVoice     Sfx_FireAttack_Voices
	smpsHeaderTempoSFX  $01
	smpsHeaderChanSFX   $01

	smpsHeaderSFXChannel cPSG3, Sfx_FireAttack_PSG3,	$00, $00

; PSG3 Data
Sfx_FireAttack_PSG3:
	smpsPSGform         $E7
	dc.b	nD3, $15, smpsNoAttack

Sfx_FireAttack_Loop00:
	dc.b	$02
	smpsPSGAlterVol     $01
	dc.b	smpsNoAttack
	smpsLoop            $00, $10, Sfx_FireAttack_Loop00
	smpsStop

; Song seems to not use any FM voices
Sfx_FireAttack_Voices:
