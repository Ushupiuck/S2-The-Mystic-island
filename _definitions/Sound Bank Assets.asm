; Emit each archive once. A zero limit places the remaining art in ordinary ROM.
PackBankArtFile macro asset,filename,length,placed,{GLOBALSYMBOLS}
	if (placed=0)&&((SoundBankArtLimit=0)||(((*+1)&~1)+((length+1)&~1)<=SoundBankArtLimit))
		even
asset:		binclude filename
		if *-asset<>length
			fatal "Banked art changed size. Rebuild with build.lua or build.bat."
		endif
		even
placed		set 1
	endif
	endm

	include "_definitions/Sound Bank Art.asm"

; The last DAC bank flows into the Sega sample, with no alignment gap to fill.
SoundBankAssets macro kind,bank,{GLOBALSYMBOLS}
	if ("kind"="SFX")||(bank<SoundBankDACCount)
		PackSoundBankArt soundBankStart+$8000
	endif
	endm
