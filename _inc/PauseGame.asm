; ---------------------------------------------------------------------------
; Subroutine to pause the game
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||


PauseGame:
		nop
		tst.b	(v_lives).w
		beq.s	Unpause
		tst.w	(f_pause).w
		bne.s	Pause_AlreadyPaused
		btst	#bitStart,(v_jpadpress1).w
		beq.s	Pause_DoNothing

Pause_AlreadyPaused:
		move.w	#1,(f_pause).w
		jsr	PauseSoundDriver
		tst.b	(f_slomocheat).w
		beq.s	Pause_Loop
		btst	#bitA,(v_jpadhold1).w
		beq.s	Pause_Loop
		btst	#bitStart,(v_jpadhold1).w
		bne.s	Pause_Exit		; accept A+Start together as well as paused A

Pause_Loop:
		move.w	#Vint_Pause,(v_vbla_routine).w
		bsr.w	WaitForVint
		cmpi.b	#BSph_EntryStandalone,(v_bsph_entry).w
		bne.s	.checkCheat
		btst	#bitB,(v_jpadpress1).w
		bne.s	Pause_Exit
.checkCheat:
		tst.b	(f_slomocheat).w
		beq.s	Pause_ChkStart
		btst	#bitA,(v_jpadpress1).w
		beq.s	Pause_ChkBC
Pause_Exit:
		move.w	#TitleScreen,(v_gamemode).w
		nop
		bra.s	Pause_Resume
; ===========================================================================

Pause_ChkBC:
		btst	#bitB,(v_jpadhold1).w
		bne.s	Pause_SlowMo
		btst	#bitC,(v_jpadpress1).w
		bne.s	Pause_SlowMo

Pause_ChkStart:
		btst	#bitStart,(v_jpadpress1).w
		beq.s	Pause_Loop
; loc_1464:
Pause_Resume:
		jsr	UnpauseSoundDriver

Unpause:
		move.w	#0,(f_pause).w

Pause_DoNothing:
		rts
; ===========================================================================
; loc_1472:
Pause_SlowMo:
		move.w	#1,(f_pause).w
		jmp	UnpauseSoundDriver
; End of function PauseGame
