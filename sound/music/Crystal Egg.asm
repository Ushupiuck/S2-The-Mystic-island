; Crystal Egg Zone (Sonic the Hedgehog 2, 8-bit)
; Naofumi Hataya, arranged by nineko for soniNeko.
; Based on crystal.smp from the Nineko Pack. The HD VGZ cuts through the loop.
; 512 frames of intro, then 3584 frames per loop at 60 Hz.
; One duration unit is four frames on all nine channels.

CrystalEgg_Header:
	smpsHeaderStartSong	1, 1
	smpsHeaderVoice	CrystalEgg_Voices
	smpsHeaderChan	$07, $03
	smpsHeaderTempo	$02, $02

	smpsHeaderDAC	CrystalEgg_DAC
	smpsHeaderFM	CrystalEgg_FM1,	$0C, $0E
	smpsHeaderFM	CrystalEgg_FM2,	$00, $10
	smpsHeaderFM	CrystalEgg_FM3,	$00, $10
	smpsHeaderFM	CrystalEgg_FM4,	$00, $18
	smpsHeaderFM	CrystalEgg_FM5,	$00, $10
	smpsHeaderFM	CrystalEgg_FM6,	$00, $0D
	smpsHeaderPSG	CrystalEgg_PSG1,	$DC, $04, $00, $00
	smpsHeaderPSG	CrystalEgg_PSG2,	$DC, $04, $00, $00
	smpsHeaderPSG	CrystalEgg_PSG3,	$DC, $04, $00, $00

; All percussion plays on FM6.
CrystalEgg_DAC:
	smpsStop

; FM1 - bass
CrystalEgg_FM1:
	dc.b	nRst, $40, $40
	smpsSetvoice	$04
CrystalEgg_BassLoop:
	smpsCall	CrystalEgg_BassG
	smpsCall	CrystalEgg_BassG
	smpsCall	CrystalEgg_BassF
	dc.b	nC1, $04
	smpsCall	CrystalEgg_BassF
	dc.b	nC1, $02, nD1
	smpsLoop	$00, $05, CrystalEgg_BassLoop

CrystalEgg_BassRise:
	dc.b	nG1, $02, nG1, nG1, nRst, nG1, nRst, nG1, nA1
	dc.b	nRst, nA1, nRst, nA1, nRst, nA1, nA1, nA1
	dc.b	nB1, nB1, nB1, nRst, nB1, nRst, nB1, nC2
	dc.b	nRst, nC2, nRst, nC2, nRst, nG1, nG1, nG1
	smpsLoop	$00, $03, CrystalEgg_BassRise

	smpsCall	CrystalEgg_BassD
	dc.b	nD1, nD1, nD1
	smpsCall	CrystalEgg_BassD
	dc.b	nD2, nD2, nD2
	smpsJump	CrystalEgg_BassLoop

CrystalEgg_BassG:
	dc.b	nG1, $02, nG1, nG1, nRst, nG1, nRst, nG1, nG1
	dc.b	nRst, nG1, nG1, nRst, nG1, $04, nD1
	smpsReturn

CrystalEgg_BassF:
	dc.b	nF1, $02, nF1, nF1, nRst, nF1, nRst, nF1, nF1
	dc.b	nRst, nF1, nF1, nRst, nF1, $04
	smpsReturn

CrystalEgg_BassD:
	dc.b	nD2, $02, nD2, nD2, nRst, nD2, nRst, nD1, nD2
	dc.b	nRst, nD2, nRst, nD2, nRst
	smpsReturn

; FM2 - high arpeggio and syncopated duet
CrystalEgg_FM2:
	smpsSetvoice	$00
	smpsCall	CrystalEgg_Arpeggios
CrystalEgg_FM2Loop:
	smpsCall	CrystalEgg_Arpeggios
CrystalEgg_FM2Verse:
	smpsCall	CrystalEgg_FM2Chords
	dc.b	nC5, $02, nRst
	smpsCall	CrystalEgg_FM2AnswerC
	dc.b	nRst, $02, nC4, nRst
	smpsCall	CrystalEgg_FM2AnswerC
	dc.b	nRst, $06

	smpsCall	CrystalEgg_FM2Chords
	dc.b	nE5, $02, nRst
	smpsCall	CrystalEgg_FM2AnswerE
	dc.b	nRst, $02, nE5, nRst
	smpsCall	CrystalEgg_FM2AnswerE
	dc.b	nRst, $06
	smpsLoop	$00, $02, CrystalEgg_FM2Verse

	smpsSetvoice	$00
	smpsCall	CrystalEgg_FM2RiseD
	smpsCall	CrystalEgg_FM2RiseB
	smpsCall	CrystalEgg_FM2RiseD
	smpsCall	CrystalEgg_FM2Rise
	dc.b	nD6, nRst, nD6, nRst, nD6
	smpsCall	CrystalEgg_FM2RiseD
	smpsCall	CrystalEgg_FM2RiseB
	smpsCall	CrystalEgg_FM2RiseB
	dc.b	nD6, $02, nRst, nD6, nRst, nD6, nRst, nD6, nD6
	dc.b	nRst, nD6, nD6, nRst, nD6, nRst, nD6, nRst
	smpsJump	CrystalEgg_FM2Loop

CrystalEgg_Arpeggios:
	smpsCall	CrystalEgg_ArpeggiosG
	smpsAlterPitch	$FE
	smpsCall	CrystalEgg_ArpeggiosG
	smpsAlterPitch	$02
	smpsReturn

CrystalEgg_ArpeggiosG:
	dc.b	nG5, $01, nD6, nB5, nC6, nD6, $04, nD6, $01, nC6, nA5, nB5, nG5, $04
	smpsLoop	$00, $04, CrystalEgg_ArpeggiosG
	smpsReturn

CrystalEgg_FM2Chords:
	dc.b	nRst, $04
	smpsSetvoice	$03
	smpsCall	CrystalEgg_FM2Chord
	dc.b	nRst, $0A
	smpsCall	CrystalEgg_FM2Chord
	dc.b	nRst, $02
	smpsReturn

CrystalEgg_FM2Chord:
	dc.b	nD4, $02, nRst, nB4, nRst, nD4, nB4, nRst, nB4, nD4, nRst, nB4
	smpsReturn

CrystalEgg_FM2AnswerC:
	dc.b	nC5, $02, nRst, nB4, nRst, nA4, nRst, $04, nA4, $02, nRst, nA4, nD4, nRst, nA4
	smpsReturn

CrystalEgg_FM2AnswerE:
	dc.b	nE5, $02, nRst, nD4, nRst, nA4, nRst, $04, nA4, $02, nRst, nA4, nD5, nRst, nA4
	smpsReturn

CrystalEgg_FM2RiseD:
	smpsCall	CrystalEgg_FM2Rise
	dc.b	nD5, nRst, nD5, nRst, nD5
	smpsReturn

CrystalEgg_FM2RiseB:
	smpsCall	CrystalEgg_FM2Rise
	dc.b	nB5, nRst, nB5, nRst, nB5
	smpsReturn

CrystalEgg_FM2Rise:
	dc.b	nG5, $02, nA5, nG5, nA5, nRst, nA5, nRst, nA5, nG5, nA5, nG5
	smpsReturn

; FM3 - lead
CrystalEgg_FM3:
	smpsSetvoice	$01
	smpsCall	CrystalEgg_LeadIntro
CrystalEgg_FM3Loop:
	smpsCall	CrystalEgg_LeadIntro
CrystalEgg_FM3Verse:
	smpsCall	CrystalEgg_FM3Chords
CrystalEgg_FM3AnswerA:
	dc.b	nA4, $02, nRst, nA4, nRst, nG4, nRst
	smpsCall	CrystalEgg_FM3Answer
	dc.b	nRst, $02
	smpsLoop	$00, $02, CrystalEgg_FM3AnswerA
	dc.b	nRst, $04

	smpsCall	CrystalEgg_FM3Chords
CrystalEgg_FM3AnswerC:
	dc.b	nC5, $02, nRst, nC5, nRst, nB4, nRst
	smpsCall	CrystalEgg_FM3Answer
	dc.b	nRst, $02
	smpsLoop	$00, $02, CrystalEgg_FM3AnswerC
	dc.b	nRst, $04
	smpsLoop	$01, $02, CrystalEgg_FM3Verse

	smpsSetvoice	$01
	smpsCall	CrystalEgg_LeadEnding
	smpsJump	CrystalEgg_FM3Loop

CrystalEgg_FM3Chords:
	dc.b	nRst, $08
	smpsSetvoice	$03
	smpsCall	CrystalEgg_FM3Chord
	dc.b	nRst, $0E
	smpsCall	CrystalEgg_FM3Chord
	dc.b	nRst, $02
	smpsReturn

CrystalEgg_FM3Chord:
	dc.b	nG4, $02, nRst, $04, nG4, $02, nRst, nG4, nRst, $04, nG4, $02
	smpsReturn

CrystalEgg_FM3Answer:
	dc.b	nF4, $02, nRst, $04, nF4, $02, nRst, nF4, nRst, $04, nF4, $02
	smpsReturn

; FM4 - lead echo, delayed 12 frames and attenuated by 8.
; The final low D falls four frames into the next pass of the other tracks.
CrystalEgg_FM4:
	dc.b	nRst, $03
	smpsSetvoice	$01
	smpsCall	CrystalEgg_LeadIntro
CrystalEgg_FM4Loop:
	smpsCall	CrystalEgg_LeadIntro
	smpsCall	CrystalEgg_RestEightBars
	smpsCall	CrystalEgg_RestEightBars
	smpsCall	CrystalEgg_LeadEnding
	smpsJump	CrystalEgg_FM4Loop

CrystalEgg_LeadIntro:
	smpsCall	CrystalEgg_LeadPhrase
	smpsCall	CrystalEgg_LeadPhrase
	smpsAlterPitch	$FE
	smpsCall	CrystalEgg_LeadPhrase
	smpsCall	CrystalEgg_LeadPhrase
	smpsAlterPitch	$02
	smpsReturn

CrystalEgg_LeadPhrase:
	dc.b	nD4, $02, nB4, nG4, nA4, nD5, $08, nD5, $02, nC5, nB4, nC5, nG4, $08
	smpsReturn

CrystalEgg_LeadEnding:
	smpsCall	CrystalEgg_LeadRise
	dc.b	nE4, $02, nD4, $12
	smpsCall	CrystalEgg_LeadRise
	dc.b	nE5, $02, nD5, $10, nRst, $02
	smpsCall	CrystalEgg_LeadRise
	dc.b	nE4, $02, nD4, $12
CrystalEgg_LeadFall:
	dc.b	nD5, $04, nC5, $02, nB4
	smpsLoop	$00, $04, CrystalEgg_LeadFall
	dc.b	nD5, $04, nD4, nD5, nD4, nD5, $02, nD4, nD5, nD4, nD5, nD4, nD5, nD4
	smpsReturn

CrystalEgg_LeadRise:
	dc.b	nD5, $04, nC5, $02, nB4, nG4, $18
	dc.b	nD5, $04, nC5, $02, nB4, nG4, $04
	smpsReturn

; FM5 - high accents and sustained counter-melody
CrystalEgg_FM5:
	smpsSetvoice	$00
	smpsCall	CrystalEgg_Accents
CrystalEgg_FM5Loop:
	smpsSetvoice	$00
	smpsCall	CrystalEgg_Accents
	smpsCall	CrystalEgg_RestEightBars

	smpsSetvoice	$02
	smpsCall	CrystalEgg_Countermelody
	dc.b	nC4, $10
	smpsCall	CrystalEgg_Countermelody
	dc.b	nC5, $10
	smpsCall	CrystalEgg_RestEightBars
	smpsJump	CrystalEgg_FM5Loop

CrystalEgg_Accents:
	dc.b	nE6, $02, nF6, nRst, nA6, nRst, $04, nG6, $02, nRst, $04
	dc.b	nG6, $02, nRst, $04, nG6, $02, nRst, nG6, nRst
	smpsLoop	$00, $04, CrystalEgg_Accents
	smpsReturn

CrystalEgg_Countermelody:
	dc.b	nD4, $10, nB4, nG4, nD5, nC5, nA4, nF4
	smpsReturn

CrystalEgg_RestEightBars:
	dc.b	nRst, $40, $40, $40, $40
	smpsReturn

; FM6 - kick (C0), hi-hat (Ab2) and snare (D2)
CrystalEgg_FM6:
	dc.b	nRst, $40, $40
CrystalEgg_DrumLoop:
	smpsCall	CrystalEgg_KickHats
	smpsLoop	$00, $0C, CrystalEgg_DrumLoop
	dc.b	nAb2, $02, nAb2, nAb2, nAb2, nAb2, nAb2, nAb2, nAb2, nRst
	smpsSetvoice	$07
	dc.b	nD2, nD2, nRst, nD2, nRst, nD2, nD2

CrystalEgg_DrumVerse:
	smpsCall	CrystalEgg_ThreeBars
	smpsCall	CrystalEgg_Beat
	smpsCall	CrystalEgg_KickHats
	smpsSetvoice	$07
	dc.b	nD2, nD2
	smpsSetvoice	$05
	dc.b	nAb2
	smpsSetvoice	$07
	dc.b	nD2

	smpsCall	CrystalEgg_ThreeBars
	smpsCall	CrystalEgg_Beat
	smpsSetvoice	$07
	dc.b	nD2, nD2
	smpsSetvoice	$05
	dc.b	nAb2
	smpsSetvoice	$07
	dc.b	nD2, nD2, nD2, nD2, nD2
	smpsLoop	$01, $03, CrystalEgg_DrumVerse
	smpsJump	CrystalEgg_DrumLoop

CrystalEgg_ThreeBars:
	smpsCall	CrystalEgg_Beat
	smpsCall	CrystalEgg_KickHats
	smpsSetvoice	$07
	dc.b	nD2
	smpsSetvoice	$05
	dc.b	nAb2, nAb2
	smpsSetvoice	$07
	dc.b	nD2
	smpsLoop	$00, $03, CrystalEgg_ThreeBars
	smpsReturn

CrystalEgg_Beat:
	smpsCall	CrystalEgg_KickHats
	smpsSetvoice	$07
	dc.b	nD2
	smpsSetvoice	$05
	dc.b	nAb2, nAb2, nAb2
	smpsReturn

CrystalEgg_KickHats:
	smpsSetvoice	$06
	dc.b	nC0, $02
	smpsSetvoice	$05
	dc.b	nAb2, nAb2, nAb2
	smpsReturn

; PSG - sustained three-part harmony
CrystalEgg_PSG1:
	dc.b	nRst, $40, $40
CrystalEgg_PSG1Loop:
	dc.b	nD4, $40, nC4, nB3, nA3, nG3, nF3, nB3, nA3, nG3, nF3
CrystalEgg_PSG1Rise:
	dc.b	nB3, $0E, nC4, $12, nD4, $0E, nE4, $12
	smpsLoop	$00, $03, CrystalEgg_PSG1Rise
	dc.b	nA3, $40
	smpsJump	CrystalEgg_PSG1Loop

CrystalEgg_PSG2:
	dc.b	nRst, $40, $40
CrystalEgg_PSG2Loop:
	dc.b	nC4, $20, nB3, nBb3, nA3
	dc.b	nD3, $40, nC3, nD3, nC3, nD3, nC3, nD3, nC3
CrystalEgg_PSG2Rise:
	dc.b	nD3, $0E, nE3, $12, nFs3, $0E, nG3, $12
	smpsLoop	$00, $03, CrystalEgg_PSG2Rise
	dc.b	nG3, $20, nFs3
	smpsJump	CrystalEgg_PSG2Loop

CrystalEgg_PSG3:
	dc.b	nRst, $40, $40
CrystalEgg_PSG3Loop:
	dc.b	nG3, $40, nF3, nG3, nF3, nB3, nA3, nG3, nF3, nB3, nA3
CrystalEgg_PSG3Rise:
	dc.b	nG3, $0E, nA3, $12, nB3, $0E, nC4, $12
	smpsLoop	$00, $03, CrystalEgg_PSG3Rise
	dc.b	nD4, $40
	smpsJump	CrystalEgg_PSG3Loop

CrystalEgg_Voices:
; $00 - Arpeggio and accents
	smpsVcAlgorithm	$04
	smpsVcFeedback	$07
	smpsVcUnusedBits	$00
	smpsVcDetune	$03, $03, $07, $07
	smpsVcCoarseFreq	$04, $0F, $02, $01
	smpsVcRateScale	$00, $02, $01, $02
	smpsVcAttackRate	$1F, $1F, $12, $0D
	smpsVcAmpMod	$00, $00, $00, $00
	smpsVcDecayRate1	$0D, $00, $00, $09
	smpsVcDecayRate2	$00, $00, $00, $00
	smpsVcDecayLevel	$0F, $00, $00, $02
	smpsVcReleaseRate	$07, $02, $08, $03
	smpsVcTotalLevel	$8A, $1D, $85, $15

; $01 - Lead and echo
	smpsVcAlgorithm	$03
	smpsVcFeedback	$07
	smpsVcUnusedBits	$00
	smpsVcDetune	$04, $04, $04, $04
	smpsVcCoarseFreq	$03, $02, $02, $06
	smpsVcRateScale	$01, $00, $00, $00
	smpsVcAttackRate	$0F, $19, $12, $10
	smpsVcAmpMod	$00, $00, $00, $00
	smpsVcDecayRate1	$01, $01, $05, $08
	smpsVcDecayRate2	$01, $01, $01, $01
	smpsVcDecayLevel	$0F, $0F, $0F, $07
	smpsVcReleaseRate	$09, $07, $01, $06
	smpsVcTotalLevel	$7F, $2B, $23, $41

; $02 - Countermelody
	smpsVcAlgorithm	$02
	smpsVcFeedback	$05
	smpsVcUnusedBits	$00
	smpsVcDetune	$00, $00, $00, $00
	smpsVcCoarseFreq	$04, $06, $08, $01
	smpsVcRateScale	$01, $00, $00, $01
	smpsVcAttackRate	$10, $1F, $1F, $13
	smpsVcAmpMod	$00, $00, $00, $00
	smpsVcDecayRate1	$1F, $11, $14, $12
	smpsVcDecayRate2	$00, $00, $00, $00
	smpsVcDecayLevel	$00, $03, $01, $02
	smpsVcReleaseRate	$0B, $06, $05, $09
	smpsVcTotalLevel	$00, $1C, $33, $17

; $03 - Duet
	smpsVcAlgorithm	$03
	smpsVcFeedback	$07
	smpsVcUnusedBits	$00
	smpsVcDetune	$00, $07, $07, $00
	smpsVcCoarseFreq	$01, $01, $01, $00
	smpsVcRateScale	$00, $00, $00, $00
	smpsVcAttackRate	$12, $0F, $16, $1F
	smpsVcAmpMod	$00, $00, $00, $00
	smpsVcDecayRate1	$00, $00, $00, $00
	smpsVcDecayRate2	$00, $00, $00, $00
	smpsVcDecayLevel	$00, $00, $00, $00
	smpsVcReleaseRate	$06, $01, $01, $00
	smpsVcTotalLevel	$00, $19, $17, $19

; $04 - Bass
	smpsVcAlgorithm	$03
	smpsVcFeedback	$07
	smpsVcUnusedBits	$00
	smpsVcDetune	$04, $04, $04, $04
	smpsVcCoarseFreq	$00, $00, $01, $0E
	smpsVcRateScale	$00, $00, $00, $02
	smpsVcAttackRate	$1F, $1F, $1F, $1F
	smpsVcAmpMod	$00, $00, $00, $00
	smpsVcDecayRate1	$09, $09, $0E, $0F
	smpsVcDecayRate2	$00, $00, $00, $00
	smpsVcDecayLevel	$0E, $0E, $0E, $0E
	smpsVcReleaseRate	$0F, $0F, $0F, $0F
	smpsVcTotalLevel	$7F, $18, $18, $27

; $05 - Hi-hat
	smpsVcAlgorithm	$02
	smpsVcFeedback	$07
	smpsVcUnusedBits	$00
	smpsVcDetune	$04, $04, $05, $07
	smpsVcCoarseFreq	$00, $00, $0B, $0B
	smpsVcRateScale	$00, $00, $00, $02
	smpsVcAttackRate	$1F, $1F, $1F, $1F
	smpsVcAmpMod	$00, $00, $00, $00
	smpsVcDecayRate1	$0C, $05, $0B, $0F
	smpsVcDecayRate2	$13, $0C, $19, $0F
	smpsVcDecayLevel	$00, $0F, $0F, $0F
	smpsVcReleaseRate	$0F, $0F, $0F, $0F
	smpsVcTotalLevel	$7F, $01, $01, $21

; $06 - Kick
	smpsVcAlgorithm	$04
	smpsVcFeedback	$03
	smpsVcUnusedBits	$00
	smpsVcDetune	$00, $00, $00, $00
	smpsVcCoarseFreq	$00, $02, $01, $03
	smpsVcRateScale	$00, $00, $00, $00
	smpsVcAttackRate	$1F, $1F, $1F, $1F
	smpsVcAmpMod	$00, $00, $00, $00
	smpsVcDecayRate1	$1F, $1F, $1F, $1F
	smpsVcDecayRate2	$0C, $0F, $0A, $10
	smpsVcDecayLevel	$00, $00, $00, $04
	smpsVcReleaseRate	$06, $08, $06, $07
	smpsVcTotalLevel	$00, $0C, $00, $00

; $07 - Snare
	smpsVcAlgorithm	$04
	smpsVcFeedback	$07
	smpsVcUnusedBits	$00
	smpsVcDetune	$04, $04, $07, $00
	smpsVcCoarseFreq	$00, $05, $0F, $0F
	smpsVcRateScale	$00, $00, $00, $00
	smpsVcAttackRate	$1F, $1F, $1F, $1F
	smpsVcAmpMod	$00, $00, $00, $00
	smpsVcDecayRate1	$0F, $13, $0F, $0C
	smpsVcDecayRate2	$0B, $17, $13, $00
	smpsVcDecayLevel	$02, $01, $02, $0F
	smpsVcReleaseRate	$09, $0F, $09, $07
	smpsVcTotalLevel	$7F, $0D, $7F, $00
