; Read-only KeH driver data, stored in the same mapped ROM bank as SFX,
; voices and envelopes. Words are emitted LITTLE endian for the Z80.
; Must be the first data in SndSFX1_Start: the two track tables use
; low-byte-only self-modification and must fit entirely inside one page.
Z80TableWord macro value
	dc.b (value)&$FF,((value)>>8)&$FF
	endm
RomMusicTrackOffs:
	Z80TableWord zSongFM3
	Z80TableWord zSongFM6
	Z80TableWord zSongFM4
	Z80TableWord zSongFM5
	Z80TableWord zSongPSG1
	Z80TableWord zSongPSG2
	Z80TableWord zSongPSG3
	Z80TableWord zSongPSG3
RomSFXTrackOffs:
	Z80TableWord zSFX_FM3
	Z80TableWord zSFX_FM6
	Z80TableWord zSFX_FM4
	Z80TableWord zSFX_FM5
	Z80TableWord zSFX_PSG1
	Z80TableWord zSFX_PSG2
	Z80TableWord zSFX_PSG3
	Z80TableWord zSFX_PSG3
RomSFXTrackOffs_End:
RomSpecialTrackOffs:
	Z80TableWord 0
	Z80TableWord 0
	Z80TableWord zSpecial_FM4
	Z80TableWord zSpecial_FM5
	Z80TableWord 0
	Z80TableWord 0
	Z80TableWord zSpecial_PSG3
	Z80TableWord zSpecial_PSG3
RomSpecialTrackOffs_End:
RomCommandIndex:
CmdPtr_Distortion:	Z80TableWord zToggleDistortion
CmdPtr_StopSFX:	Z80TableWord zStopSoundEffects
CmdPtr_FadeOut:	Z80TableWord zFadeOutMusic
CmdPtr_SegaSound:	Z80TableWord zPlaySegaSound
CmdPtr_SpeedUp:	Z80TableWord zSpeedUpMusic
CmdPtr_SlowDown:	Z80TableWord zSlowDownMusic
CmdPtr_Stop:	Z80TableWord zStopSoundAndMusic
CmdPtr__End:
RomFMDACInitBytes:
	dc.b 6,0,1,2,4,5,6
RomPSGInitBytes:
	dc.b $80,$A0,$C0
RomPSGInitBytes_End:
RomDistortionNotes:
	dc.b -1,5,4,2,6,-2,3,-1,4,1,3
RomDistortionNotes_End:
RomCoordflagLookup:
	Z80TableWord cfPanningAMSFMS ; E0
	Z80TableWord cfDetune ; E1
	Z80TableWord cfSetCommunication ; E2
	Z80TableWord cfJumpReturn ; E3
	Z80TableWord cfFadeInToPrevious ; E4
	Z80TableWord cfSetTempoDivider ; E5
	Z80TableWord cfChangeFMVolume ; E6
	Z80TableWord cfPreventAttack ; E7
	Z80TableWord cfNoteFill ; E8
	Z80TableWord cfChangeTransposition ; E9
	Z80TableWord cfSetTempo ; EA
	Z80TableWord cfSetTempoMod ; EB
	Z80TableWord cfChangePSGVolume ; EC
	Z80TableWord cfFMHardware ; ED, selector and data
	Z80TableWord cfStopTrack ; EE, SFX stop/restoration
	Z80TableWord cfSetVoice ; EF
	Z80TableWord cfModulation ; F0
	Z80TableWord cfEnableModulation ; F1
	Z80TableWord cfStopTrack ; F2
	Z80TableWord cfSetPSGNoise ; F3
	Z80TableWord cfDisableModulation ; F4
	Z80TableWord cfSetPSGTone ; F5
	Z80TableWord cfJumpTo ; F6
	Z80TableWord cfRepeatAtPos ; F7
	Z80TableWord cfJumpToGosub ; F8
	Z80TableWord cfOpF9 ; F9
	Z80TableWord cfNoteFillS3K ; FA
	Z80TableWord cfSetVolume ; FB, absolute loudness
RomCoordflagLookup_End:
	if (RomCoordflagLookup&$FF)+RomCoordflagLookup_End-RomCoordflagLookup>$100
		fatal "Coordination pointers must fit one page."
	endif
