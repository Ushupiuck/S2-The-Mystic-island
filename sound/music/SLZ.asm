; Star Light Zone (Sonic the Hedgehog)
; From 04 Star Light Zone.smp. FM1 and FM5 share the verse.
; The harmony parts use the same written key as the bass. FM3/PSG1
; sound a minor third above FM4/PSG2 on the shared endings.

SLZ_Header:
	smpsHeaderStartSong	1, 1
	smpsHeaderVoice	SLZ_Voices
	smpsHeaderChan	$06, $03
	smpsHeaderTempo	$02, $06

	smpsHeaderDAC	SLZ_DAC
	smpsHeaderFM	SLZ_FM1,	$E8, $00
	smpsHeaderFM	SLZ_FM2,	$E8, $06
	smpsHeaderFM	SLZ_FM3,	$FB, $1A
	smpsHeaderFM	SLZ_FM4,	$F8, $1A
	smpsHeaderFM	SLZ_FM5,	$F4, $20
	smpsHeaderPSG	SLZ_PSG1,	$E3, $06, $00, fTone_05
	smpsHeaderPSG	SLZ_PSG2,	$E0, $06, $00, fTone_05
	smpsHeaderPSG	SLZ_PSG3,	$00, $04, $00, fTone_04

; DAC - let four kicks inherit the first duration before branching.
SLZ_DAC:
	dc.b	nRst, $30
	dc.b	dKick, $0C
SLZ_Kick:
	dc.b	dKick, dKick, dKick, dKick
	smpsJump	SLZ_Kick

; FM1 - melody
SLZ_FM1:
	smpsSetvoice	$00
	dc.b	nRst, $0C, nG5, nA5, nG6
SLZ_LeadLoop:
	smpsCall	SLZ_Verse
	dc.b	nE6, $1E
SLZ_HighC:
	dc.b	nE7, $06, nC7, $3C, nRst, $1E
	smpsLoop	$00, $03, SLZ_HighC
	dc.b	nE7, $06, nC7, $18, nG5, $0C, nA5, nG6
	smpsJump	SLZ_LeadLoop

; Delay the inner call until after the long E to spread the work
; across two ticks when FM5 changes voice at the loop point.
SLZ_Verse:
	dc.b	nE6, $2A
	smpsCall	SLZ_LeadRise
	dc.b	nE6, $1E, nF6, $06, nE6, nD6, $12, nG5, $0C, nA5, nG6
	dc.b	nE6, $2A
SLZ_LeadRise:
	dc.b	nE6, $03, nF6, nG6, $09, nA6, nBb6, $06, nA6, $0C, nG6
	dc.b	nF6, $1E, nF6, $06, nE6, nF6, $1E, nD6, $0C, nE6
	dc.b	nF6, $2A, nD6, $03, nE6, nF6, $09, nG6, nAb6, $06, nG6, $0C, nF6
	smpsReturn

; FM2 - bass
SLZ_FM2:
	smpsSetvoice	$01
	smpsSetCommunication	$01
	dc.b	nRst, $30
SLZ_BassLoop:
	smpsCall	SLZ_BassVerse
	dc.b	nRst, $06, nB3, $02, nRst, $01, nB3, $02, nRst, $01
	smpsCall	SLZ_BassC
	dc.b	nD4, $06, nRst, $03, nD4, nRst, $06, nG3, $12, nD4, $06, nG3
	smpsCall	SLZ_BassVerse
	dc.b	nRst, $06, nD4, $02, nRst, $01, nB3, $02, nRst, $01

	smpsCall	SLZ_BassRise
	dc.b	nB3, $02, nRst, $01, nE4, $02, nRst, $01
	dc.b	nF4, $06, nRst, $03, nF4, nRst, $06, nF4, $12, nRst, $06
	dc.b	nG4, $02, nRst, $01, nF4, $02, nRst, $01
	smpsCall	SLZ_BassRise
	dc.b	nE4, $02, nRst, $01, nF4, $02, nRst, $01, nG4, $06, nRst, nG3, $24
	smpsSetCommunication	$01
	smpsJump	SLZ_BassLoop

SLZ_BassC:
	dc.b	nC4, $06, nRst, $03, nC4, nRst, $06, nC4, $12, nRst, $06
	dc.b	nC4, $02, nRst, $01, nC4, $02, nRst, $01
	smpsReturn

SLZ_BassVerse:
	smpsCall	SLZ_BassC
	dc.b	nBb3, $06, nRst, $03, nBb3, nRst, $06, nA3, $12, nRst, $06
	dc.b	nA3, $02, nRst, $01, nA3, $02, nRst, $01
SLZ_BassDescent:
	dc.b	nD4, $06, nRst, $03, nD4, $06, nRst, $03
	dc.b	nD4, $02, nRst, $01, nD4, $02, nRst, $01
	smpsAlterPitch	$FF
	smpsLoop	$00, $04, SLZ_BassDescent
	smpsAlterPitch	$04
	dc.b	nG3, $06, nRst, $03, nG3, nRst, $06, nG3, $12, nRst, $06
	dc.b	nG3, $02, nRst, $01, nG3, $02, nRst, $01
	dc.b	nB3, $06, nRst, $03, nB3, nRst, $06, nB3, $12
	smpsReturn

; C, D, E. Restore the bass transpose before the caller plays its fill.
SLZ_BassRise:
	dc.b	nC4, $06, nRst, $03, nC4, nRst, $06, nC4, $12, nRst, $06
	dc.b	nG3, $02, nRst, $01, nC4, $02, nRst, $01
	smpsAlterPitch	$02
	smpsLoop	$00, $02, SLZ_BassRise
	dc.b	nC4, $06, nRst, $03, nC4, nRst, $06, nC4, $12, nRst, $06
	smpsAlterPitch	$FC
	smpsReturn

; FM3 + PSG1 - upper harmony
SLZ_FM3:
	smpsSetvoice	$02
	smpsPan	panLeft, $00
SLZ_PSG1:
	dc.b	nRst, $30
SLZ_UpperLoop:
	smpsCall	SLZ_UpperVerse
	dc.b	nC4, nRst, $03, nC4, nRst, $06, nC4, $12, nRst, $06
	dc.b	nE4, $09, nRst, $03, nE4, nRst, nD4, $09, nRst, $03, nC4, nRst
	dc.b	nBb3, $0C, nRst, $06
	smpsCall	SLZ_UpperVerse
	smpsCall	SLZ_UpperStabs
	smpsNoteFill	$08
	dc.b	nRst, $06, nA4, $09, $09, $09, nG4, nF4, $06
	smpsCall	SLZ_UpperStabs
	smpsNoteFill	$00
	dc.b	nRst, $0C, nD4, $24
	smpsJump	SLZ_UpperLoop

SLZ_UpperVerse:
	dc.b	nC4, $06, nRst, $03, nC4, nRst, $06, nC4, $18, nRst, $06
	dc.b	nBb3, nRst, $03, nBb3, nRst, $06, nA3, $18, nRst, $06
	dc.b	nD4, nRst, $03, nC4, $06, nRst, $03, nBb3, nRst
	dc.b	nD4, $06, nRst, $03, nC4, $06, nRst, $03, nBb3, nRst
	dc.b	nD4, $06
	smpsJump	SLZ_HarmonyEnd

; FM4 + PSG2 - lower harmony
SLZ_FM4:
	smpsSetvoice	$02
	smpsPan	panRight, $00
SLZ_PSG2:
	dc.b	nRst, $30
SLZ_LowerLoop:
	smpsCall	SLZ_LowerVerse
	dc.b	nC4, nRst, $03, nC4, nRst, $06, nC4, $12, nRst, $06
	dc.b	nEb4, $09, nRst, $03, nEb4, nRst, nCs4, $09, nRst, $03, nC4, nRst
	dc.b	nBb3, $0C, nRst, $06
	smpsCall	SLZ_LowerVerse
	smpsCall	SLZ_LowerStabs
	smpsNoteFill	$08
	dc.b	nRst, $06, nAb4, $09, $09, $09, nG4, nF4, $06
	smpsCall	SLZ_LowerStabs
	smpsNoteFill	$00
	dc.b	nRst, $0C, nCs4, $24
	smpsJump	SLZ_LowerLoop

SLZ_LowerVerse:
	dc.b	nC4, $06, nRst, $03, nC4, nRst, $06, nC4, $18, nRst, $06
	dc.b	nBb3, nRst, $03, nBb3, nRst, $06, nA3, $18, nRst, $06
	dc.b	nCs4, nRst, $03, nC4, $06, nRst, $03, nBb3, nRst
	dc.b	nCs4, $06, nRst, $03, nC4, $06, nRst, $03, nBb3, nRst
	dc.b	nCs4, $06
SLZ_HarmonyEnd:
	dc.b	nRst, $03, nC4, $06, nRst, $03, nBb3, $18, nRst, $06
	dc.b	nBb3, nRst, $03, nBb3, nRst, $06, nBb3, $18, nRst, $06
	dc.b	nCs4, nRst, $03, nCs4, nRst, $06, nCs4, $18, nRst, $06
	smpsReturn

; The bare durations retrigger the preceding pitch on both FM and PSG.
SLZ_UpperStabs:
	smpsNoteFill	$08
	dc.b	nRst, $06, nE4, $09
	smpsJump	SLZ_StabTail

SLZ_LowerStabs:
	smpsNoteFill	$08
	dc.b	nRst, $06, nEb4, $09
SLZ_StabTail:
	dc.b	$09, $09, $09
	smpsNoteFill	$05
	dc.b	$03, $03
	smpsNoteFill	$08
	dc.b	nRst, $06, nF4, $09, $09, $09, $09
	smpsNoteFill	$05
	dc.b	$03, $03
	smpsNoteFill	$08
	dc.b	nRst, $06, nG4, $09, $09, $09, $09
	smpsNoteFill	$05
	dc.b	$03, $03
	smpsReturn

; FM5 - verse double and solo
SLZ_FM5:
	smpsSetvoice	$04
	dc.b	nRst, $0C, nG5, nA5, nG6
SLZ_SoloLoop:
	smpsSetvoice	$04
	smpsCall	SLZ_Verse
	dc.b	nE6, $06
	smpsSetvoice	$03
	smpsAlterVol	$EC
	smpsCall	SLZ_SoloPhrase
	smpsAlterNote	$14
	dc.b	nA5, $01, smpsNoAttack
	smpsAlterNote	$00
	dc.b	nA5, $05
	smpsCall	SLZ_SoloPickup
	smpsCall	SLZ_EchoReturn
	dc.b	nE6, $05, nF6, $06, nE6, nF6, nG6, nRst, nC6, nRst

	smpsCall	SLZ_SoloPhrase
	smpsNoteFill	$05
	dc.b	nA5, $03, $03
	smpsNoteFill	$00
	smpsCall	SLZ_SoloPickup
	smpsSetvoice	$03
	smpsAlterVol	$EF
	smpsAlterPitch	$CD
	dc.b	nE6, $03, nF6, nG6, nRst, $09
	smpsAlterNote	$EC
	dc.b	nC7, $01, smpsNoAttack
	smpsAlterNote	$00
	smpsModSet	$2C, $01, $04, $04
	dc.b	nC7, $23
	smpsModOff
	smpsAlterVol	$14
	smpsJump	SLZ_SoloLoop

SLZ_SoloPhrase:
	smpsCall	SLZ_SoloRun
	smpsCall	SLZ_EchoReturn
	dc.b	$05, nRst, $06
	smpsAlterNote	$14
	dc.b	nC6, $01, smpsNoAttack
	smpsAlterNote	$00
	dc.b	$05, nRst, $06
	smpsReturn

SLZ_SoloPickup:
	dc.b	nC6, $06, nA5, nRst
SLZ_SoloRun:
	smpsAlterNote	$14
	dc.b	nG5, $01, smpsNoAttack
	smpsAlterNote	$00
	dc.b	$02, nA5, $03
	smpsNoteFill	$05
	dc.b	nC6, nC6, $06, nA5, $03, nC6
	smpsNoteFill	$00
	dc.b	nC6, nRst
	smpsAlterVol	$FC
	smpsAlterPitch	$33
	smpsSetvoice	$05
	dc.b	nEb4
	smpsAlterVol	$07
	dc.b	nEb4
	smpsAlterVol	$07
	dc.b	nEb4
	smpsAlterVol	$07
	smpsReturn

; Extend the echo by two notes and return to the solo voice.
; The caller either holds the detuned note or explicitly reloads E.
SLZ_EchoReturn:
	dc.b	nEb4
	smpsAlterVol	$07
	dc.b	nEb4
	smpsSetvoice	$03
	smpsAlterVol	$E8
	smpsAlterPitch	$CD
	dc.b	nRst, $06
	smpsAlterNote	$14
	dc.b	nE6, $01, smpsNoAttack
	smpsAlterNote	$00
	smpsReturn

; PSG3 - noise
SLZ_PSG3:
	smpsPSGform	$E7
	smpsNoteFill	$02
	dc.b	nRst, $24
SLZ_Hats:
	dc.b	nMaxPSG, $03, $03
	smpsPSGAlterVol	$02
	smpsPSGvoice	fTone_08
	smpsNoteFill	$08
	dc.b	$06
	smpsPSGvoice	fTone_04
	smpsNoteFill	$03
	smpsPSGAlterVol	$FE
	smpsJump	SLZ_Hats

SLZ_Voices:

; $00 - Melody
	smpsVcAlgorithm	$04
	smpsVcFeedback	$06
	smpsVcUnusedBits	$00
	smpsVcDetune	$07, $07, $04, $03
	smpsVcCoarseFreq	$04, $0E, $01, $03
	smpsVcRateScale	$00, $01, $02, $01
	smpsVcAttackRate	$1F, $1F, $1F, $1B
	smpsVcAmpMod	$00, $00, $00, $00
	smpsVcDecayRate1	$08, $07, $07, $04
	smpsVcDecayRate2	$00, $00, $00, $00
	smpsVcDecayLevel	$0F, $0E, $0F, $0F
	smpsVcReleaseRate	$0F, $0F, $0F, $0F
	smpsVcTotalLevel	$97, $29, $90, $23

; $01 - Bass
	smpsVcAlgorithm	$02
	smpsVcFeedback	$07
	smpsVcUnusedBits	$00
	smpsVcDetune	$03, $01, $03, $06
	smpsVcCoarseFreq	$01, $04, $0C, $01
	smpsVcRateScale	$03, $02, $03, $02
	smpsVcAttackRate	$1A, $1C, $1B, $1C
	smpsVcAmpMod	$00, $00, $00, $00
	smpsVcDecayRate1	$03, $04, $09, $04
	smpsVcDecayRate2	$00, $03, $01, $03
	smpsVcDecayLevel	$0A, $00, $00, $01
	smpsVcReleaseRate	$0F, $0F, $0F, $0F
	smpsVcTotalLevel	$80, $31, $47, $21

; $02 - Stereo harmony
	smpsVcAlgorithm	$04
	smpsVcFeedback	$00
	smpsVcUnusedBits	$00
	smpsVcDetune	$03, $03, $04, $07
	smpsVcCoarseFreq	$02, $02, $02, $02
	smpsVcRateScale	$00, $00, $00, $00
	smpsVcAttackRate	$1F, $1F, $1F, $1F
	smpsVcAmpMod	$00, $00, $00, $00
	smpsVcDecayRate1	$00, $00, $00, $00
	smpsVcDecayRate2	$00, $00, $00, $00
	smpsVcDecayLevel	$00, $00, $00, $00
	smpsVcReleaseRate	$07, $00, $07, $00
	smpsVcTotalLevel	$80, $23, $80, $23

; $03 - Solo
	smpsVcAlgorithm	$02
	smpsVcFeedback	$07
	smpsVcUnusedBits	$00
	smpsVcDetune	$00, $00, $00, $00
	smpsVcCoarseFreq	$01, $01, $07, $01
	smpsVcRateScale	$01, $02, $02, $02
	smpsVcAttackRate	$13, $0D, $0E, $0E
	smpsVcAmpMod	$00, $00, $00, $00
	smpsVcDecayRate1	$03, $0E, $0E, $0E
	smpsVcDecayRate2	$00, $00, $00, $00
	smpsVcDecayLevel	$00, $01, $0F, $01
	smpsVcReleaseRate	$0F, $0F, $0F, $0F
	smpsVcTotalLevel	$80, $27, $28, $18

; $04 - Verse double
	smpsVcAlgorithm	$04
	smpsVcFeedback	$07
	smpsVcUnusedBits	$00
	smpsVcDetune	$03, $07, $07, $03
	smpsVcCoarseFreq	$03, $06, $04, $08
	smpsVcRateScale	$00, $00, $00, $00
	smpsVcAttackRate	$10, $10, $10, $10
	smpsVcAmpMod	$00, $00, $00, $00
	smpsVcDecayRate1	$07, $04, $07, $02
	smpsVcDecayRate2	$09, $03, $09, $03
	smpsVcDecayLevel	$02, $02, $02, $02
	smpsVcReleaseRate	$0F, $0F, $0F, $0F
	smpsVcTotalLevel	$80, $1E, $80, $1E

; $05 - Echo
	smpsVcAlgorithm	$04
	smpsVcFeedback	$06
	smpsVcUnusedBits	$03
	smpsVcDetune	$00, $00, $00, $00
	smpsVcCoarseFreq	$0E, $0F, $04, $06
	smpsVcRateScale	$00, $00, $00, $00
	smpsVcAttackRate	$1F, $1F, $1F, $1F
	smpsVcAmpMod	$00, $00, $00, $00
	smpsVcDecayRate1	$0B, $0B, $00, $00
	smpsVcDecayRate2	$08, $05, $00, $00
	smpsVcDecayLevel	$0F, $0F, $00, $00
	smpsVcReleaseRate	$0F, $0F, $0F, $0F
	smpsVcTotalLevel	$8A, $02, $85, $15
