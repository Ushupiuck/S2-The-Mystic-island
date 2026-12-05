; Subroutine to launch a homing attack -- TODO
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

Sonic_HomingAttack:
		moveq	#btnABC,d0		; is any of the buttons ABC...
		and.b	(v_jpadpresslogical).w,d0	; ...pressed?
		beq.s	.homeend		; if not, branch

		move.w	#SndID_SpindashRelease,d0	; play dash sound as a test
		jmp	(PlaySound_Special).l

.homeend:
		rts
; End of function Sonic_HomingAttack

; ---------------------------------------------------------------------------
