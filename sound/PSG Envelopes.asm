; Read-only KeH PSG envelopes in the shared SFX ROM bank.
; zVInt selects this bank before either music or SFX track updates.
PSG_EnvelopeIndex:
	; Each nonzero tone selects an attenuation curve.
	; $0 is loudest, $F is silent. Control bytes: $80 hold, $81 reset,
	; $82,index jump, $83 silent rest. Existing envelope IDs stay unchanged.

	rom_ptr_z80 PSG_Envelope01
	rom_ptr_z80 PSG_Envelope02
	rom_ptr_z80 PSG_Envelope03
	rom_ptr_z80 PSG_Envelope04
	rom_ptr_z80 PSG_Envelope05
	rom_ptr_z80 PSG_Envelope06
	rom_ptr_z80 PSG_Envelope07
	rom_ptr_z80 PSG_Envelope08
	rom_ptr_z80 PSG_Envelope09
	rom_ptr_z80 PSG_Envelope10
	rom_ptr_z80 PSG_Envelope11
	rom_ptr_z80 PSG_Envelope12
	rom_ptr_z80 PSG_Envelope13
	rom_ptr_z80 PSG_EnvelopeShadowDancer
	rom_ptr_z80 PSG_EnvelopeShadowDancer03
	rom_ptr_z80 PSG_EnvelopeShadowDancer06
	rom_ptr_z80 PSG_EnvelopeShadowDancer08
	rom_ptr_z80 PSG_EnvelopePulseLoop
	rom_ptr_z80 PSG_EnvelopeIndexedLoop
	rom_ptr_z80 PSG_EnvelopeDecayRest
PSG_Envelope01:
	dc.b	0,0,0,1,1,1,2,2,2,3,3,3,4,4,4,5
	dc.b	5,5,6,6,6,7,$80
PSG_Envelope02:
	dc.b	0,2,4,6,8,$10,$80
PSG_Envelope03:
	dc.b	0,0,1,1,2,2,3,3,4,4,5,5,6,6,7,$80
PSG_Envelope04:
	dc.b	0,0,2,3,4,4,5,5,5,6,$80
PSG_Envelope06:
	dc.b	3,3,3,2,2,2,2,1,1,1,0,$80
PSG_Envelope05:
	dc.b	0,0,0,0,0,0,0,0,0,0,1,1
	dc.b	1,1,1,1,1,1,1,1,1,1,1,1,2,2,2,2
	dc.b	2,2,2,2,3,3,3,3,3,3,3,3,4,$80
PSG_Envelope07:
	dc.b	0,0,0,0,0,0,1,1,1,1,1,2,2,2,2,2
	dc.b	3,3,3,4,4,4,5,5,5,6,7,$80
PSG_Envelope08:
	dc.b	0,0,0,0,0,1,1,1,1,1,2,2,2,2,2,2
	dc.b	3,3,3,3,3,4,4,4,4,4,5,5,5,5,5,6
	dc.b	6,6,6,6,7,$80
PSG_Envelope09:
	dc.b	0,1,2,3,4,5,6,7,8,9,$0A,$0B,$0C,$0D,$0E,$0F,$80
PSG_Envelope10:
	dc.b	0,0,0,0,0,0,0,0,0,0,1,1,1,1,1,1
	dc.b	1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1
	dc.b	1,1,1,1,1,1,1,1,2,2,2,2,2,2,2,2
	dc.b	2,2,3,3,3,3,3,3,3,3,3,3,4,$80
PSG_Envelope11:
	dc.b	4,4,4,3,3,3,2,2,2,1,1,1,1,1,1,1
	dc.b	2,2,2,2,2,3,3,3,3,3,4,$80
PSG_Envelope12:
	dc.b	4,4,3,3,2,2,1,1,1,1,1,1,1,1,1,1
	dc.b	1,1,1,1,1,1,1,1,1,1,2,2,2,2,2,2
	dc.b	2,2,2,2,2,2,2,2,2,2,2,2,2,2,3,3
	dc.b	3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3
	dc.b	3,3,4,4,4,4,4,4,4,4,4,4,4,4,4,4
	dc.b	4,4,4,4,4,4,5,5,5,5,5,5,5,5,5,5
	dc.b	5,5,5,5,5,5,5,5,5,5,6,6,6,6,6,6
	dc.b	6,6,6,6,6,6,6,6,6,6,6,6,6,6,7,$80
PSG_Envelope13:
	dc.b	$0E,$0D,$0C,$0B,$0A,9,8,7,6,5,4,3,2,1,0,$80

PSG_EnvelopeShadowDancer:
	; Shadow Dancer envelope 7 (byte_62AE0). KeH uses $80 to hold.
	dc.b	0,0,7,1,1,7,2,2,4,4,6,7,8,$80

PSG_EnvelopeShadowDancer03:
	; byte_62A8E
	dc.b	0,0,1,1,3,3,4,5,$80
PSG_EnvelopeShadowDancer06:
	; byte_62AA2
	dc.b	8,8,8,7,6,5,4,3,2,0,0,0,0,0,0,0,0,0,0,$80
PSG_EnvelopeShadowDancer08:
	; byte_62AEE
	dc.b	0,0,8,8,$80

PSG_EnvelopePulseLoop:
	; Flamedriver VolEnv_06 curve, with KeH-compatible reset encoding.
	dc.b	1,12,3,15,2,7,3,15,$81
PSG_EnvelopeIndexedLoop:
	; Attack once, then loop the four-step sustain section.
	dc.b	0,1,2,3,2,1,$82,2
PSG_EnvelopeDecayRest:
	; Decay and mute the remainder of the note.
	dc.b	0,2,4,6,8,$10,$83

;	END of PSG_EnvelopeIndex ---------------------------

; Phase 3 articulation tables. All share KeH's envelope VM.
FM_EnvelopeIndex:
	rom_ptr_z80 FM_EnvelopeAttack
	rom_ptr_z80 FM_EnvelopeDecay
	rom_ptr_z80 FM_EnvelopePulse
FM_EnvelopeAttack:
	dc.b 48,32,16,8,4,0,$80
FM_EnvelopeDecay:
	dc.b 0,4,8,16,24,32,48,64,$80
FM_EnvelopePulse:
	dc.b 0,12,24,12,$81
Mod_EnvelopeIndex:
	rom_ptr_z80 Mod_EnvelopeVibrato
	rom_ptr_z80 Mod_EnvelopeRise
	rom_ptr_z80 Mod_EnvelopeDelayed
; Modulation offsets are signed around $40; $80..$83 are control bytes.
Mod_EnvelopeVibrato:
	dc.b $40,$42,$44,$42,$40,$3E,$3C,$3E,$81
Mod_EnvelopeRise:
	dc.b $40,$44,$48,$4C,$50,$54,$80
Mod_EnvelopeDelayed:
	dc.b $40,$40,$40,$40,$44,$40,$3C,$40,$82,4
Pan_EnvelopeIndex:
	rom_ptr_z80 Pan_EnvelopeAlternate
	rom_ptr_z80 Pan_EnvelopeSweep
	rom_ptr_z80 Pan_EnvelopeOneShot
; 0=mute, 1=right, 2=left, 3=both; preserve AMS/FMS.
Pan_EnvelopeAlternate:
	dc.b 2,2,2,2,1,1,1,1,$81
Pan_EnvelopeSweep:
	dc.b 2,2,3,3,1,1,3,3,$81
Pan_EnvelopeOneShot:
	dc.b 2,2,3,3,1,1,3,$80

; Phase 4 synthesis profiles. Each entry is four SSG-EG values in YM
; register order ($90, $94, $98, $9C). Zero disables SSG-EG. Instruments
; using these shapes should have suitable attack rates (typically $1F).
; IDs 16..31 also select FM3 special mode; other channels ignore that bit.
SSGEG_SynthesisProfiles:
	dc.b 0,0,0,0	; profile 0
	dc.b 8,8,8,8	; profile 1
	dc.b 9,9,9,9	; profile 2
	dc.b 10,10,10,10	; profile 3
	dc.b 11,11,11,11	; profile 4
	dc.b 12,12,12,12	; profile 5
	dc.b 13,13,13,13	; profile 6
	dc.b 14,14,14,14	; profile 7
	dc.b 15,15,15,15	; profile 8
	dc.b 8,0,0,0	; profile 9
	dc.b 0,8,0,0	; profile 10
	dc.b 0,0,8,0	; profile 11
	dc.b 0,0,0,8	; profile 12
	dc.b 8,10,12,14	; profile 13
	dc.b 15,13,11,9	; profile 14
	dc.b 8,0,12,0	; profile 15
	dc.b 0,0,0,0	; profile 16
	dc.b 8,8,8,8	; profile 17
	dc.b 9,9,9,9	; profile 18
	dc.b 10,10,10,10	; profile 19
	dc.b 11,11,11,11	; profile 20
	dc.b 12,12,12,12	; profile 21
	dc.b 13,13,13,13	; profile 22
	dc.b 14,14,14,14	; profile 23
	dc.b 15,15,15,15	; profile 24
	dc.b 8,0,0,0	; profile 25
	dc.b 0,8,0,0	; profile 26
	dc.b 0,0,8,0	; profile 27
	dc.b 0,0,0,8	; profile 28
	dc.b 8,10,12,14	; profile 29
	dc.b 15,13,11,9	; profile 30
	dc.b 8,0,12,0	; profile 31
SSGEG_SynthesisProfiles_End:
; Three little-endian signed frequency offsets in hardware register order
; $AC/$A8, $AD/$A9, $AE/$AA, then two spare bytes per eight-byte record.
; Operator 4 uses the unshifted, normally modulated base frequency.
FM3_SynthesisOffsets:
	dc.b $00,$00,$00,$00,$00,$00,$00,$00	; profile 16
	dc.b $00,$00,$00,$00,$00,$00,$00,$00	; profile 17
	dc.b $00,$00,$00,$00,$00,$00,$00,$00	; profile 18
	dc.b $00,$00,$00,$00,$00,$00,$00,$00	; profile 19
	dc.b $00,$00,$00,$00,$00,$00,$00,$00	; profile 20
	dc.b $00,$00,$00,$00,$00,$00,$00,$00	; profile 21
	dc.b $00,$00,$00,$00,$00,$00,$00,$00	; profile 22
	dc.b $00,$00,$00,$00,$00,$00,$00,$00	; profile 23
	dc.b $00,$00,$00,$00,$00,$00,$00,$00	; profile 24
	dc.b $20,$00,$E0,$FF,$00,$00,$00,$00	; profile 25
	dc.b $40,$00,$00,$00,$C0,$FF,$00,$00	; profile 26
	dc.b $32,$01,$8E,$01,$00,$00,$00,$00	; profile 27
	dc.b $8E,$01,$34,$02,$00,$00,$00,$00	; profile 28
	dc.b $32,$01,$34,$02,$CE,$FE,$00,$00	; profile 29
	dc.b $34,$02,$CE,$FE,$8E,$01,$00,$00	; profile 30
	dc.b $F0,$02,$32,$01,$8E,$01,$00,$00	; profile 31
FM3_SynthesisOffsets_End:
