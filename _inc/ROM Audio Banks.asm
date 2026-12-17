; Z80 banked audio and the compressed art packed into its unused space.

	include "_definitions/Sound Bank Assets.asm"

zSoundIndexEntry macro pointer, priority
	rom_ptr_z80	pointer
	dc.b	priority
	endm

; ------------------------------------------------------------------------------
; Sound effect bank
; ------------------------------------------------------------------------------
	PackSoundBankArt (*+$7FFF)&~$7FFF
SndSFX1_Start:	startBank

	; Audio tables take precedence over optional graphics in this bank.
	include "_inc/Z80 Driver Tables.asm"

	include "sound/sfxbank.gen.asm"
	include "sound/PSG Envelopes.asm"
	include "sound/Frequency Tables.asm"

; Shared FM patches live in the same ROM bank as SFX; no Z80 RAM copy.
		smpsHeaderStartSong 2
UniversalVoiceBank:
		include "sound/UniBank.asm"
UniversalVoiceBank_End:
UniversalVoice_Count = (UniversalVoiceBank_End-UniversalVoiceBank)/25
		if UniversalVoice_Count*25<>UniversalVoiceBank_End-UniversalVoiceBank
			fatal "Universal FM voices must be 25-byte patches."
		endif
		if UniversalVoice_Count>256
			fatal "Universal voice indices are bytes."
		endif

SharedVoiceBank:
		include "sound/generated/shared-voices.gen.asm"
SharedVoiceBank_End:
SharedVoice_Count = (SharedVoiceBank_End-SharedVoiceBank)/25
		if (SharedVoice_Count>256)||(SharedVoice_Count*25<>SharedVoiceBank_End-SharedVoiceBank)
			fatal "Invalid shared FM voice table."
		endif

; DAC playlist entry: ROM bank, Z80 address, byte count, delay and flags.
; A sample can start partway through a stored file shared by other entries.
DACSample	macro	pPtr,pDelay,pFlags,pStartOffset
	if "pStartOffset"=""
dacSampleAddress	set	pPtr
	else
dacSampleAddress	set	pPtr+pStartOffset
	endif
dacSampleLength	set	pPtr_End-dacSampleAddress
	dc.b	dacSampleAddress/$8000
	dc.b	(z80_ptr(dacSampleAddress)&$FF00)>>8
	dc.b	z80_ptr(dacSampleAddress)&$FF
	dc.b	dacSampleLength&$FF
	dc.b	(dacSampleLength&$FF00)>>8

	; Lemme explain what's going on here: the Z80 is clocked at 3579545Hz.
	; 1Hz means 1 cycle per second. So, we divide the clock by the playback speed
	; we want. This gets us a kind of delta: the amount of cycles the Z80 needs to occupy
	; itself before sending the next sample, to get the correct playback speed.
	; Our way of controlling playback speed is through a 'djnz' instruction, so we need to
	; get a djnz counter from this delta. First, we subtract the number of cycles the actual
	; update loop takes - which, in the case of the PCM loop, is 70 - that will leave us
	; with the cycles that really matter: these are the 'spare' cycles, ones that won't
	; otherwise be used by the normal update loop. Instead, we artificially use them with
	; the aforementioned djnz loop. To get the djnz loop counter, we divide our remaining
	; cycles by the amount of cycles one djnz loop takes, which is 13. We also add 1,
	; because 1 to a djnz instruction technically means 0 (and 0 means 255, so we obviously
	; can't use that).
	; We use '*2' in the DPCM converter a couple of times because the DPCM loop updates
	; the sample twice (one for each nibble in a byte of sample data).
	; An extra thing we do is perform rounding, to get more-accurate conversions, hence
	; the '*10's and '+5'.
	if pFlags&1
		; PCM
		dc.b	((((((3579545*10)/pDelay)-(70*10))/13)+5)/10)+1
	else
		; DPCM
		dc.b	(((((((3579545*10)*2)/pDelay)-(176*10))/(13*2))+5)/10)+1
	endif

	dc.b	pFlags
	endm

	include "sound/dacinfo.gen.asm"

	even

	SoundBankAssets SFX,1
	finishBank

; ---------------------------------------------------------------------------
; DAC samples
; ---------------------------------------------------------------------------
	include "sound/dacbanks.gen.asm"
		even

; -------------------------------------------------------------------------------
; Sega Intro Sound
; 8-bit unsigned raw audio at 16Khz
; -------------------------------------------------------------------------------
Snd_Sega:		binclude	"sound/PCM/SEGA.bin"
Snd_Sega_End:		even

	if Snd_Sega_End - Snd_Sega > $8000
		fatal "Sega sound must fit within $8000 bytes, but you have a $\{Snd_Sega_End-Snd_Sega} byte Sega sound."
	endif
	if Snd_Sega_End - Snd_Sega > Size_of_SEGA_sound
		fatal "Size_of_SEGA_sound = $\{Size_of_SEGA_sound}, but you have a $\{Snd_Sega_End-Snd_Sega} byte Sega sound."
	endif
