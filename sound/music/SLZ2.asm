; Star Light Zone, Act 2 - Night Shift
; A new variation on Star Light Zone and Twilight Fields (Robotic Emergence).
; Two-bar intro, then four eight-bar sections. A quarter note is $0C.
; The whistle and brass trade the A-B-D-E figure over a D pedal.

SLZ2_Header:
	smpsHeaderStartSong	2, 1
	smpsHeaderVoiceUVB
	smpsHeaderChan	$06, $03
	smpsHeaderTempo	$02, $C0

	smpsHeaderDAC	SLZ2_DAC
	smpsHeaderFM	SLZ2_FM1,	$00, $09
	smpsHeaderFM	SLZ2_FM2,	$0C, $0B
	smpsHeaderFM	SLZ2_FM3,	$00, $12
	smpsHeaderFM	SLZ2_FM4,	$00, $12
	smpsHeaderFM	SLZ2_FM5,	$F4, $17
	smpsHeaderPSG	SLZ2_PSG1,	$E8, $06, $00, fTone_04
	smpsHeaderPSG	SLZ2_PSG2,	$DC, $06, $00, fTone_09
	smpsHeaderPSG	SLZ2_PSG3,	$00, $04, $00, fTone_04

; FM1 - brighter variant of the Act 1 bell. Brass takes the refrain.
SLZ2_FM1:
	smpsSetvoice	$05
	dc.b	nRst, $3C
	dc.b	nA3, $0C, nB3, nA4
SLZ2_Lead:
	smpsCall	SLZ2_Lights
	dc.b	nG4, $15, nFs4, $03, nG4, $06, nE4, $09, nFs4, $03, nA4, $06
	dc.b	nG4, $09, nA4, nBb4, $06, nA4, $0C, nG4
	dc.b	nFs4, $15, nRst, $03, nFs4, $06, nG4, $03, nFs4, nE4, $0C
	dc.b	nE4, $09, nRst, $03, nA3, $06, nB3, nD4, nE4, $09, nRst, $03, nA4, $06

; Turn the four-note pickup into a new refrain.
	smpsSetvoice	$06
	smpsAlterVol	$FF
	smpsModSet	$12, $02, $01, $04
	smpsCall	SLZ2_Neon
	dc.b	nA4, $03, nB4, nD5, nE5, $09, nFs5, $03, nE5, nD5, $09, nA4, $03, nB4, $06, nD5
	dc.b	nCs5, $0F, nB4, $03, nA4, $06, nE5, $09, nCs5, $03, nA4, $06, nFs4
	dc.b	nB4, $09, nA4, $03, nG4, $06, nFs4, $09, nG4, $03, nA4, $06, nB4, nD5
	dc.b	nE5, $0F, nD5, $03, nCs5, $06, nB4, $03, nA4, nG4, $06, nE4, nRst
	smpsModOff
	smpsAlterVol	$01
	smpsSetvoice	$05

; The falling bell calls leave space for FM5 to reply.
	dc.b	nFs5, $06, nD5, $1E, nRst, $0C
	dc.b	nE5, $06, nC5, $18, nRst, $12
	dc.b	nFs5, $06, nD5, $1E, nRst, $0C
	dc.b	nA4, $06, nB4, nD5, nE5, $0C, nRst, $12
	dc.b	nB4, nA4, $06, nG4, $09, nFs4, $03, nG4, $0C
	dc.b	nBb4, $12, nA4, $06, nG4, $09, nE4, $03, nD4, $06, nE4
	dc.b	nFs4, $09, nA4, $03, nCs5, $06, nE5, nD5, $0C, nB4, $06, nA4
	dc.b	nG4, $09, nB4, $03, nD5, $06, nE5, nCs5, $09, nA4, $03, nB4, $06, nA4

; Reprise with the pickup folded into the turnaround.
	smpsCall	SLZ2_Lights
	dc.b	nG4, $0F, nRst, $03, nE4, $06, nA4, $03, nB4, nD5, nE5, $09, nD5, $06
	dc.b	nCs5, $09, nB4, $03, nA4, $06, nG4, $09, nE4, $03, nFs4, $06, nG4, nA4
	dc.b	nB4, $09, nA4, $03, nG4, $06, nD5, $09, nB4, $03, nA4, $06, nG4, nE4
	dc.b	nCs4, $09, nRst, $03, nA3, $0C, nB3, nA4
	smpsJump	SLZ2_Lead

SLZ2_Lights:
	dc.b	nFs4, $1E, nRst, $06, nA4, $03, nB4, nFs4, nG4
	dc.b	nA4, $09, nB4, nC5, $06, nB4, $0C, nA4
	dc.b	nG4, $15, nRst, $03, nD4, $06, nG4, nFs4, nG4
	dc.b	nG4, $0C, nE4, $06, nD4, nE4, $0C, nFs4
	smpsReturn

SLZ2_Neon:
	dc.b	nA4, $03, nB4, nD5, nE5, $09, nFs5, $06, nE5, $03, nD5, nB4, $06, nA4, nD5
	dc.b	nB4, $0F, nA4, $03, nG4, $06, nA4, $03, nB4, nD5, $06, nG4, nA4
	dc.b	nB4, nD5, $09, nE5, $03, nFs5, $0C, nA5, $06, nFs5, $03, nE5, nD5, $06
	dc.b	nCs5, $0C, nA4, $09, nB4, $03, nCs5, $06, nE5, $09, nRst, $03, nFs5, $06
	smpsReturn

; FM2 - offbeat bass, then a D pedal under the refrain and bell calls.
SLZ2_FM2:
	smpsSetvoice	$00
	dc.b	nRst, $30
; The last bar doubles as the pickup.
SLZ2_Bass:
	dc.b	nA1, $09, nRst, $03, nA2, $06, nE2, nA1, $09, nA2, $03, nB2, $06, nCs3
	smpsCall	SLZ2_BassVerse
	dc.b	nFs2, $06, nRst, $03, nFs2, nA2, $06, nCs3, nB1, $09, nRst, $03, nB2, $06, nFs2
	dc.b	nE2, nRst, $03, nE2, nB2, $06, nG2, nA1, $09, nA2, $03, nB2, nCs3, nE3, nCs3
SLZ2_Pedal:
	smpsCall	SLZ2_BassD
	dc.b	nD2, $06, nRst, $03, nD2, nA2, $06, nD3, nD2, nA1, $03, nA2, nC3, $06, nA2
	smpsLoop	$00, $02, SLZ2_Pedal
	dc.b	nB1, $09, nFs2, $03, nB2, $06, nRst, $03, nA2, nB1, $06, nB2, $09, nA2, $03, nFs2, $06
	dc.b	nCs2, nRst, $03, nCs2, nE2, $06, nA2, nCs3, $09, nB2, $03, nA2, $06, nE2
	dc.b	nG1, $09, nD2, $03, nG2, $06, nRst, $03, nA2, nB2, $06, nD3, $09, nB2, $03, nA2, $06
	dc.b	nA1, nRst, $03, nA1, nE2, $06, nA2, nCs3, nE3, $03, nCs3, nA2, $06, nE2
SLZ2_HalfTimeBass:
	dc.b	nD2, $12, nA2, $06, nD3, $09, nRst, $03, nA2, $06, nC3
	smpsLoop	$00, $03, SLZ2_HalfTimeBass
	dc.b	nD2, $0C, nA2, $06, nD3, nA2, nA1, $03, nB1, nC2, nCs2, nD2, nFs2
	dc.b	nG1, $09, nRst, $03, nD2, $06, nG2, nB2, $09, nA2, $03, nG2, $06, nD2
	dc.b	nG1, $09, nRst, $03, nD2, $06, nG2, nBb2, $09, nA2, $03, nG2, $06, nE2
	dc.b	nFs2, nRst, $03, nFs2, nA2, $06, nCs3, nB1, $09, nRst, $03, nB2, $06, nFs2
	dc.b	nE2, nRst, $03, nE2, nG2, $06, nB2, nA1, nA2, $03, nG2, nFs2, nE2, nD2, nCs2
	smpsCall	SLZ2_BassVerse
	dc.b	nG1, $09, nD2, $03, nG2, $06, nRst, $03, nA2, nB2, $06, nD3, $09, nB2, $03, nA2, $06
	smpsJump	SLZ2_Bass

SLZ2_BassVerse:
	smpsCall	SLZ2_BassD
	dc.b	nC2, $06, nRst, $03, nC2, nG2, $06, nC3, nC2, $09, nRst, $03, nC3, $06, nG2
	dc.b	nB1, nRst, $03, nB1, nD2, $06, nG2, nB2, $09, nRst, $03, nA2, $06, nG2
	dc.b	nBb1, nRst, $03, nBb1, nD2, $06, nG2, nA1, $09, nE2, $03, nA2, $06, nCs3
	dc.b	nE2, nRst, $03, nE2, nB2, $06, nE3, nE2, $09, nRst, $03, nD3, $06, nB2
	dc.b	nA1, nRst, $03, nA1, nE2, $06, nA2, nA1, $09, nE2, $03, nG2, $06, nE2
	smpsReturn

SLZ2_BassD:
	dc.b	nD2, $06, nRst, $03, nD2, nA2, $06, nD3, nD2, $09, nRst, $03, nD3, $06, nA2
	smpsReturn

; FM3 - left electric piano
SLZ2_FM3:
	smpsPan	panLeft, $00
	smpsSetvoice	$0E
	dc.b	nD3, $06, nA3, nD4, nFs4, nA4, nD5, nE5, nFs5
	dc.b	nE4, $0C, nCs4, nA3, nE4
SLZ2_LeftKeys:
	smpsCall	SLZ2_LeftVerse
	dc.b	nA3, $09, nRst, $03, nA3, $06, nRst, nFs3, $09, nRst, $03, nFs3, $06, nRst
	dc.b	nRst, nG3, nRst, $03, nG3, $06, nRst, $09, nE3, $0C, nRst, $06

	dc.b	nFs3, $15, nRst, $03, nFs3, $12, nRst, $06
	dc.b	nRst, nG3, $09, nRst, $03, nG3, $06, nB3, $0F, nRst, $03, nG3, $06
	dc.b	nFs3, $15, nRst, $03, nFs3, $12, nRst, $06
	dc.b	nRst, nE3, $09, nRst, $03, nE3, $06, nG3, $0F, nRst, $03, nE3, $06
	dc.b	nFs3, $15, nRst, $03, nFs3, $12, nRst, $06
	dc.b	nRst, nA3, $09, nRst, $03, nA3, $06, nCs4, $0F, nRst, $03, nA3, $06
	dc.b	nG3, $15, nRst, $03, nG3, $12, nRst, $06
	dc.b	nRst, nE3, $09, nRst, $03, nE3, $06, nG3, $0F, nRst, $03, nE3, $06

	dc.b	nFs3, $24, nRst, $0C
	dc.b	nE3, $24, nRst, $0C
	dc.b	nG3, $24, nRst, $0C
	dc.b	nFs3, $24, nRst, $0C
	dc.b	nRst, $06, nB3, nRst, $03, nB3, $06, nRst, $09, nA3, $0C, nRst, $06
	dc.b	nRst, nBb3, nRst, $03, nBb3, $06, nRst, $09, nG3, $0C, nRst, $06
	dc.b	nA3, $09, nRst, $03, nA3, $06, nRst, nFs3, $09, nRst, $03, nFs3, $06, nRst
	smpsCall	SLZ2_LeftAnswer

	smpsCall	SLZ2_LeftVerse
	smpsCall	SLZ2_LeftTurn
	smpsJump	SLZ2_LeftKeys

SLZ2_LeftPush:
	dc.b	nRst, $06, nG3, nRst, $03, nG3, $06, nRst, $09, nB3, $0C, nRst, $06
	smpsReturn

SLZ2_LeftTurn:
	smpsCall	SLZ2_LeftPush
SLZ2_LeftAnswer:
	dc.b	nG3, $09, nRst, $03, nG3, $06, nRst, nE3, $09, nRst, $03, nE3, $06, nRst
	smpsReturn

SLZ2_LeftVerse:
	dc.b	nRst, $06, nFs3, nRst, $03, nFs3, $06, nRst, $09, nA3, $0C, nRst, $06
	dc.b	nE3, $09, nRst, $03, nE3, $06, nRst, nG3, $09, nRst, $03, nG3, $06, nRst
	smpsCall	SLZ2_LeftTurn
	smpsCall	SLZ2_LeftPush
	dc.b	nE3, $09, nRst, $03, nE3, $06, nRst, nG3, $09, nRst, $03, nG3, $06, nRst
	smpsReturn

; FM4 - right electric piano
SLZ2_FM4:
	smpsPan	panRight, $00
	smpsSetvoice	$0E
	dc.b	nRst, $03, nFs3, $06, nD4, nFs4, nA4, nD5, nE5, nFs5, nA5, $03
	dc.b	nA3, $0C, nE4, nG4, nCs4
SLZ2_RightKeys:
	smpsCall	SLZ2_RightVerse
	dc.b	nD4, $09, nRst, $03, nD4, $06, nRst, nD4, $09, nRst, $03, nD4, $06, nRst
	dc.b	nRst, nB3, nRst, $03, nB3, $06, nRst, $09, nCs4, $0C, nRst, $06

	dc.b	nCs4, $15, nRst, $03, nCs4, $12, nRst, $06
	dc.b	nRst, nB3, $09, nRst, $03, nB3, $06, nD4, $0F, nRst, $03, nB3, $06
	dc.b	nD4, $15, nRst, $03, nD4, $12, nRst, $06
	dc.b	nRst, nCs4, $09, nRst, $03, nCs4, $06, nE4, $0F, nRst, $03, nCs4, $06
	dc.b	nD4, $15, nRst, $03, nD4, $12, nRst, $06
	dc.b	nRst, nE4, $09, nRst, $03, nE4, $06, nA4, $0F, nRst, $03, nE4, $06
	dc.b	nD4, $15, nRst, $03, nD4, $12, nRst, $06
	dc.b	nRst, nCs4, $09, nRst, $03, nCs4, $06, nE4, $0F, nRst, $03, nCs4, $06

	dc.b	nRst, $03, nA3, $24, nRst, $09
	dc.b	nRst, $03, nG3, $24, nRst, $09
	dc.b	nRst, $03, nB3, $24, nRst, $09
	dc.b	nRst, $03, nA3, $24, nRst, $09
	smpsCall	SLZ2_RightPush
	dc.b	nRst, $06, nD4, nRst, $03, nD4, $06, nRst, $09, nE4, $0C, nRst, $06
	dc.b	nCs4, $09, nRst, $03, nCs4, $06, nRst, nD4, $09, nRst, $03, nD4, $06, nRst
	dc.b	nB3, $09, nRst, $03, nB3, $06, nRst, nCs4, $09, nRst, $03, nCs4, $06, nRst

	smpsCall	SLZ2_RightVerse
	smpsCall	SLZ2_RightTurn
	smpsJump	SLZ2_RightKeys

SLZ2_RightPush:
	dc.b	nRst, $06, nD4, nRst, $03, nD4, $06, nRst, $09, nFs4, $0C, nRst, $06
	smpsReturn

SLZ2_RightTurn:
	smpsCall	SLZ2_RightPush
SLZ2_RightAnswer:
	dc.b	nD4, $09, nRst, $03, nD4, $06, nRst, nCs4, $09, nRst, $03, nCs4, $06, nRst
	smpsReturn

SLZ2_RightVerse:
	dc.b	nRst, $06, nA3, nRst, $03, nA3, $06, nRst, $09, nD4, $0C, nRst, $06
	dc.b	nB3, $09, nRst, $03, nB3, $06, nRst, nD4, $09, nRst, $03, nD4, $06, nRst
	smpsCall	SLZ2_RightTurn
	dc.b	nRst, $06, nB3, nRst, $03, nB3, $06, nRst, $09, nD4, $0C, nRst, $06
	smpsCall	SLZ2_RightAnswer
	smpsReturn

; FM5 - bell piano and whistled ostinato.
SLZ2_FM5:
	smpsSetvoice	$12
	dc.b	nRst, $18
	dc.b	nD5, $03, nE5, nFs5, nA5, nB5, nD6, nE6, nFs6
	dc.b	nE6, $06, nCs6, nA5, $0C, nRst, $18
SLZ2_Chimes:
	smpsSetvoice	$17
	smpsAlterPitch	$0C
	smpsAlterVol	$FB
	smpsCall	SLZ2_Whistle
	dc.b	nA4, $03, nB4, nD5, $06, nA4, $03, nB4, $06, nD5, nA4
	smpsCall	SLZ2_ChimeAnswer
	smpsAlterVol	$05
	smpsAlterPitch	$F4
	smpsSetvoice	$12
	dc.b	nRst, $06, nA4, $03, nB4, nD5, nE5, $06, nFs5, $03, nE5, $06, nD5, nB4, nA4
	dc.b	nG4, nB4, $03, nD5, nE5, $06, nD5, nCs5, $09, nRst, $03, nA4, $06, nRst

; Give the brass the pickup and answer in the gaps.
	dc.b	nRst, $12, nA4, $03, nB4, nD5, $06, nFs5, $09, nE5, $03, nD5, $06
	dc.b	nG4, nA4, $03, nB4, nD5, $0C, nRst, $06, nB4, $03, nA4, nG4, $06, nE4
	dc.b	nA4, $03, nB4, nD5, nE5, $06, nA4, $03, nB4, nD5, $06, nRst, $09, nA4, $06, nB4
	dc.b	nE5, nCs5, nA4, $09, nRst, $03, nA4, nB4, nCs5, nE5, $09, nRst, $06
	dc.b	nRst, $12, nFs4, $03, nA4, nB4, $06, nD5, $09, nCs5, $03, nB4, $06
	dc.b	nE4, nA4, $03, nB4, nCs5, $0C, nRst, $06, nE5, $03, nCs5, nB4, $06, nA4
	dc.b	nG4, $03, nA4, nB4, nD5, $06, nG4, $03, nA4, nB4, $06, nRst, $09, nD5, $06, nG5
	dc.b	nE5, nCs5, nA4, $09, nRst, $03, nG4, nA4, nB4, nCs5, $09, nE5, $06

; A flute answers the bells, then passes the figure back to the piano.
	smpsSetvoice	$17
	smpsAlterPitch	$0C
	smpsAlterVol	$F9
	smpsModSet	$12, $02, $01, $04
	dc.b	nRst, $12, nA4, $03, nB4, nD5, nE5, $09, nD5, $06, nB4
	dc.b	nRst, $0C, nG4, $03, nA4, nC5, nD5, $09, nB4, $06, nA4, nG4
	smpsModOff
	dc.b	nRst, $12
	smpsCall	SLZ2_Whistle
	dc.b	nFs5, $06, nE5, $03, nD5, $06
	dc.b	nRst, $12
	smpsAlterPitch	$0C
	smpsAlterVol	$04
	smpsCall	SLZ2_Whistle
	smpsAlterPitch	$F4
	smpsAlterVol	$FC
	dc.b	nA5, $03, nFs5, $06, nD5
	smpsSetvoice	$12
	smpsAlterPitch	$F4
	smpsAlterVol	$07
	dc.b	nD4, $03, nG4, nA4, nB4, $06, nD5, $03, nB4, nA4, $06, nG4, $03, nA4, nB4, nD5, $06, nB4
	dc.b	nD4, $03, nG4, nA4, nBb4, $06, nD5, $03, nBb4, nA4, $06, nG4, $03, nA4, nBb4, nD5, $06, nE5
	dc.b	nFs4, $03, nA4, nCs5, nE5, $06, nFs4, $03, nA4, nCs5, nB4, nD5, nFs5, nA5, $06, nFs5, $03, nD5, nB4
	dc.b	nG4, nB4, nD5, nE5, $06, nB4, $03, nG4, nE4, nA4, nB4, nCs5, nE5, $06, nD5, $03, nCs5, nA4

	smpsCall	SLZ2_ChimeVerse
	dc.b	nG4, $03, nA4, nB4, nD5, $06, nG4, $03, nA4, nB4, $06, nD5, $03, nE5, nFs5, nG5, $06, nD5
	dc.b	nE5, nCs5, nA4, $09, nRst, $03, nE5, nCs5, nB4, nA4, $09, nRst, $06
	smpsJump	SLZ2_Chimes

SLZ2_ChimeVerse:
	smpsCall	SLZ2_Fields
SLZ2_ChimeAnswer:
	dc.b	nG4, $03, nA4, nC5, nD5, $06, nG4, $03, nA4, nC5, $06, nG4, $03, nA4, $06, nC5, nG4
	dc.b	nG4, $03, nA4, nB4, nD5, $06, nG4, $03, nA4, nB4, $06, nG4, $03, nA4, $06, nD5, nG4
	dc.b	nG4, $03, nA4, nBb4, nD5, $06, nG4, $03, nA4, nBb4, nE5, $06, nCs5, nB4, nA4
	dc.b	nG4, $03, nB4, nD5, nE5, $06, nG4, $03, nB4, nD5, $06, nG4, $03, nB4, $06, nD5, nG4
	dc.b	nA4, $03, nB4, nD5, nE5, $06, nA4, $03, nB4, nCs5, $06, nA4, $03, nB4, $06, nCs5, nE5
	smpsReturn

SLZ2_Fields:
	dc.b	nA4, $03, nB4, nD5, nE5, $06, nA4, $03, nB4, nD5, $06, nA4, $03, nB4, $06, nD5, nA4
	smpsReturn

; B to D to E on one breath. Six ticks each, +19 then +15 F-number units per tick.
SLZ2_Whistle:
	dc.b	nA4, $03
	smpsPitchSlide	$13
	dc.b	nB4
	smpsPitchSlide	$0F
	dc.b	smpsNoAttack, nD5
	smpsModOff
	dc.b	smpsNoAttack, nE5, $06
	smpsReturn

; PSG1 - an octave echo, one sixteenth behind the bells and brass.
SLZ2_PSG1:
	dc.b	nRst, $0F
	dc.b	nD3, $03, nA3, nD4, nE4, nFs4, nA4, nD5, nE5, nFs5, nA5, nD6, nE6
	dc.b	nRst, $30
SLZ2_Shimmer:
	smpsCall	SLZ2_Lights
	dc.b	nRst, $60
	dc.b	nRst
	smpsPSGvoice	fTone_03
	smpsNoteFill	$08
	smpsCall	SLZ2_Neon
	dc.b	nRst, $60
	dc.b	nRst

	smpsPSGvoice	fTone_04
	smpsNoteFill	$00
	dc.b	nRst, $60
	dc.b	nRst
	dc.b	nD5, $06, nB4, nG4, nD4, nG4, nA4, nB4, nD5
	dc.b	nD5, nBb4, nG4, nD4, nG4, nA4, nBb4, nD5
	dc.b	nCs5, nA4, nFs4, nA4, nD5, nB4, nFs4, nB4
	dc.b	nE5, nD5, nB4, nG4, nE5, nCs5, nA4, nE4
	smpsCall	SLZ2_ChimeVerse
	dc.b	nRst, $60
	smpsJump	SLZ2_Shimmer

; PSG2 - a soft second line. The ending recalls the opening sweep.
SLZ2_PSG2:
	dc.b	nRst, $0C
	dc.b	nD4, $03, nE4, nFs4, nA4, nB4, nD5, nE5, nFs5, nA5, nB5, nD6, nE6
	dc.b	nRst, $30
SLZ2_Counter:
	smpsPSGvoice	fTone_0C
	smpsCall	SLZ2_VersePad
	dc.b	nA4, $15, nRst, $03, nD4, $12, nRst, $06
	dc.b	nB3, $15, nRst, $03, nCs4, $12, nRst, $06

	dc.b	nRst, nFs4, $24, nRst, $06
	dc.b	nRst, nG4, $24, nRst, $06
	dc.b	nRst, nFs4, $24, nRst, $06
	dc.b	nRst, nE4, $24, nRst, $06
	dc.b	nRst, nD4, $24, nRst, $06
	dc.b	nRst, nE4, $24, nRst, $06
	dc.b	nRst, nD4, $24, nRst, $06
	dc.b	nRst, nCs4, $24, nRst, $06

	smpsPSGvoice	fTone_09
	dc.b	nRst, $30
	smpsCall	SLZ2_Fields
	dc.b	nRst, $30
	smpsCall	SLZ2_Fields
	smpsPSGvoice	fTone_0C
	dc.b	nG4, $24, nRst, $0C
	dc.b	nG4, $24, nRst, $0C
	dc.b	nA4, $15, nRst, $03, nB4, $12, nRst, $06
	dc.b	nB4, $15, nRst, $03, nA4, $12, nRst, $06
	smpsCall	SLZ2_VersePad
	smpsPSGvoice	fTone_09
	dc.b	nD4, $03, nE4, nG4, nA4, nB4, nD5, nE5, nG5, nA5, $06, nG5, nE5, nD5
	dc.b	nCs5, nA4, nE4, $09, nRst, $03, nE4, $06, nFs4, nA4, nCs5
	smpsJump	SLZ2_Counter

SLZ2_VersePad:
	dc.b	nRst, $06, nA4, $24, nRst, $06
	dc.b	nRst, nG4, $24, nRst, $06
	dc.b	nRst, nFs4, $24, nRst, $06
	dc.b	nD4, $15, nRst, $03, nCs4, $12, nRst, $06
	dc.b	nRst, nB4, $24, nRst, $06
	dc.b	nD4, $15, nRst, $03, nCs4, $12, nRst, $06
	smpsReturn

; PSG3 - closed hats with a longer offbeat. Thin out for the bell calls.
SLZ2_PSG3:
	smpsPSGform	$E7
	dc.b	nRst, $30
	smpsCall	SLZ2_Hats
SLZ2_VerseHats:
	smpsCall	SLZ2_Hats
	smpsLoop	$00, $08, SLZ2_VerseHats
SLZ2_RefrainHats:
	smpsCall	SLZ2_Hats
	smpsCall	SLZ2_OpenHats
	smpsLoop	$00, $04, SLZ2_RefrainHats
	smpsNoteFill	$04
	smpsPSGAlterVol	$02
SLZ2_QuietHats:
	dc.b	nRst, $06, nMaxPSG, nRst, nMaxPSG, nRst, nMaxPSG, nRst, nMaxPSG
	smpsLoop	$00, $04, SLZ2_QuietHats
	smpsPSGAlterVol	$FE
SLZ2_ClimbHats:
	smpsCall	SLZ2_OpenHats
	smpsLoop	$00, $04, SLZ2_ClimbHats
SLZ2_FinalHats:
	smpsCall	SLZ2_OpenHats
	smpsCall	SLZ2_Hats
	smpsLoop	$00, $04, SLZ2_FinalHats
	smpsJump	SLZ2_VerseHats

SLZ2_Hats:
	smpsNoteFill	$02
	dc.b	nMaxPSG, $03, nMaxPSG
	smpsNoteFill	$07
	dc.b	nMaxPSG, $06
	smpsLoop	$01, $04, SLZ2_Hats
	smpsReturn

SLZ2_OpenHats:
	smpsNoteFill	$03
	dc.b	nMaxPSG, $06, nMaxPSG, nMaxPSG, $03, nMaxPSG
	smpsNoteFill	$09
	dc.b	nMaxPSG, $06
	smpsNoteFill	$03
	dc.b	nMaxPSG, $03, nMaxPSG, nMaxPSG, $06, nMaxPSG, $03, nMaxPSG
	smpsNoteFill	$09
	dc.b	nMaxPSG, $06
	smpsReturn

; DAC - syncopated kick and snare, handclaps on the half-time break.
SLZ2_DAC:
	dc.b	nRst, $30
	dc.b	dKick, $0C, dClap, $09, dKick, $03, dHiTom, $06, dMidTom, dLowTom, $09, dKick, $03
SLZ2_Drums:
	smpsCall	SLZ2_VerseBeat
	smpsCall	SLZ2_DrivingBeat
	dc.b	dKick, $0C, dSnare, $06, dKick, $03, dKick, dHiTom, $06, dMidTom, dLowTom, $09, dHiTom, $03
SLZ2_RefrainBeat:
	smpsCall	SLZ2_DrivingBeat
	dc.b	dKick, $06, dKick, dSnare, $09, dKick, $03, dKick, $06, nRst, dSnare, dKick, $03, dKick
	smpsLoop	$00, $03, SLZ2_RefrainBeat
	smpsCall	SLZ2_DrivingBeat
	dc.b	dKick, $09, dKick, $03, dSnare, $06, dKick, dHiTom, $03, dMidTom, dLowTom, $06, dSnare, $03, dMidTom, dLowTom, $06
SLZ2_QuietBeat:
	dc.b	dKick, $12, dKick, $06, dClap, $0C, nRst, $06, dKick
	smpsLoop	$00, $03, SLZ2_QuietBeat
	dc.b	dKick, $12, dKick, $06, dClap, $09, dHiTom, $03, dMidTom, $06, dLowTom
	smpsCall	SLZ2_Backbeat
	smpsCall	SLZ2_Backbeat
	dc.b	dKick, $06, dKick, dSnare, $09, dKick, $03, dKick, $06, dKick, dSnare, $09, dKick, $03
	dc.b	dKick, $09, dKick, $03, dSnare, $06, dKick, dHiTom, $03, dMidTom, dLowTom, dHiTom, dMidTom, $06, dLowTom
	smpsCall	SLZ2_VerseBeat
	smpsCall	SLZ2_DrivingBeat
	dc.b	dKick, $09, dKick, $03, dSnare, $06, dKick, dSnare, $03, dMidTom, dLowTom, $06, dSnare, nRst
	smpsJump	SLZ2_Drums

SLZ2_VerseBeat:
	smpsCall	SLZ2_Backbeat
	dc.b	dKick, $0C, dSnare, $06, dKick, $03, dKick, nRst, $06, dKick, dSnare, $09, dKick, $03
	smpsCall	SLZ2_Backbeat
	dc.b	dKick, $0C, dSnare, $06, dKick, dKick, dHiTom, dSnare, dLowTom
	smpsCall	SLZ2_Backbeat
	dc.b	dKick, $06, dKick, dSnare, $09, dKick, $03, dKick, $06, nRst, dSnare, dKick
	smpsReturn

SLZ2_Backbeat:
	dc.b	dKick, $0C, dSnare, $09, dKick, $03, dKick, $09, dKick, $03, dSnare, $0C
	smpsReturn

SLZ2_DrivingBeat:
	dc.b	dKick, $09, dKick, $03, dSnare, $06, dKick, dKick, $09, dKick, $03, dSnare, $06, dKick
	smpsReturn
