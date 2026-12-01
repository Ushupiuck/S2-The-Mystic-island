; ===========================================================================
; ---------------------------------------------------------------------------
; Object 11 - Goddess ring spill (Wacky Workbench)
; ---------------------------------------------------------------------------
; Invisible controller that releases 50 ordinary lost rings when approached.
; ---------------------------------------------------------------------------

goddess_timer		= objoff_2E
goddess_remaining	= objoff_2F

; ===========================================================================
GoddessRings:
		move.l	#GoddessRings_Wait,code(a0)
		move.b	#50,goddess_remaining(a0)

; ---------------------------------------------------------------------------
; Wait for Sonic to enter the 32x64 trigger area.
; ---------------------------------------------------------------------------

GoddessRings_Wait:
		moveq	#16,d0
		add.w	(v_player+obX).w,d0
		sub.w	obX(a0),d0
		cmpi.w	#32,d0
		bhs.s	GoddessRings_Cull
		moveq	#32,d0
		add.w	(v_player+obY).w,d0
		sub.w	obY(a0),d0
		cmpi.w	#64,d0
		bhs.s	GoddessRings_Cull
		move.l	#GoddessRings_Emit,code(a0)

GoddessRings_Cull:
		jmp	(MarkObjGone2).l	; Invisible controller: never queue a sprite.

; ===========================================================================
; Attempt to emit a ring every 11 updates.
; Failed allocations preserve the remaining count.
; ---------------------------------------------------------------------------

GoddessRings_Emit:
		subq.b	#1,goddess_timer(a0)
		bpl.s	GoddessRings_Cull
		move.b	#10,goddess_timer(a0)
		jsr	(FindFreeObj).l
		bne.s	GoddessRings_Cull

; ---------------------------------------------------------------------------
; Initialize the lost ring and its launch position.
; ---------------------------------------------------------------------------

		bsr.w	LostRing_Init
		st.b	(v_ani3_time).w		; Animate through the newest ring's lifetime.
		moveq	#24,d0
		add.w	obX(a0),d0
		move.w	d0,obX(a1)
		moveq	#-16,d0
		add.w	obY(a0),d0
		move.w	d0,obY(a1)

; ---------------------------------------------------------------------------
; Select the horizontal launch velocity and register the new ring.
; ---------------------------------------------------------------------------

		move.w	#-$200,obVelY(a1)
		jsr	(RandomNumber).l
		andi.w	#7,d0
		add.w	d0,d0
		move.w	.velocities(pc,d0.w),obVelX(a1)
		jsr	(Touch_RegisterEarlierObject).l

; ---------------------------------------------------------------------------
; Stop emitting after the fiftieth successful allocation.
; ---------------------------------------------------------------------------

		subq.b	#1,goddess_remaining(a0)
		bne.s	+
		move.l	#MarkObjGone2,code(a0)
+		jmp	(MarkObjGone2).l	; Invisible controller: never queue a sprite

; ===========================================================================
; Horizontal launch velocities (8.8 fixed point).
; ---------------------------------------------------------------------------

.velocities:
		dc.w -$100,-$80,0,$80,$100,$180,$200,$280
