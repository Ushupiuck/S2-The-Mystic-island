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

; All audio banks may hold whole compressed archives after their audio.
; The generated largest-first catalog and placement flags choose the
; allocation from the actual remaining byte count on every assembly.
; Last DAC bank has no forced padding: art there simply precedes SEGA.
SoundBankAssets macro kind,bank,{GLOBALSYMBOLS}
	PackSoundBankArt soundBankStart+$8000
	endm
