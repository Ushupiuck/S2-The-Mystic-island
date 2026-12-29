; Short noise stroke. The ground slide can retrigger it every eight ticks.
Sfx_GroundSlide_Header:
	smpsHeaderStartSong 2
	smpsHeaderVoiceNull
	smpsHeaderTempoSFX  $01
	smpsHeaderChanSFX   $01
	smpsHeaderSFXChannel cPSG3, Sfx_GroundSlide_PSG3, $00, $02

Sfx_GroundSlide_PSG3:
	smpsPSGform         $E7
	dc.b	nA5, $02
	smpsPSGAlterVol     $02
	dc.b	smpsNoAttack, nD5, $02
	smpsPSGAlterVol     $03
	dc.b	smpsNoAttack, nA4, $03
	smpsStop
