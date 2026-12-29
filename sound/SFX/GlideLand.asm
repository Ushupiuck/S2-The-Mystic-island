; A low, falling impact under a brief scuff. Reuse the block's FM patch.
Sfx_GlideLand_Header:
	smpsHeaderStartSong 2
	smpsHeaderVoice     Sfx_BlockPush_Voices
	smpsHeaderTempoSFX  $01
	smpsHeaderChanSFX   $02
	smpsHeaderSFXChannel cFM5, Sfx_GlideLand_FM5, $00, $03
	smpsHeaderSFXChannel cPSG3, Sfx_GlideLand_PSG3, $00, $02

Sfx_GlideLand_FM5:
	smpsSetvoice        $00
	dc.b	nG1, $02, smpsNoAttack, nC1, $03
	smpsFMAlterVol      $09
	dc.b	smpsNoAttack, nF0, $06
	smpsStop

Sfx_GlideLand_PSG3:
	smpsPSGform         $E7
	dc.b	nD5, $02
	smpsPSGAlterVol     $05
	dc.b	smpsNoAttack, nB3, $03
	smpsStop
