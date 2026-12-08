; ---------------------------------------------------------------------------
; Asynchronous palette transitions (direct-code tasks, not placement objects).
; No sprite, collision, subtype dispatch or shared fade-info scratch.
; ---------------------------------------------------------------------------
PalTask_Timer    equ objoff_30 ; word, frames remaining until next update
PalTask_Interval equ objoff_32 ; word, frames per update (1..$7FFF)
PalTask_Steps    equ objoff_34 ; word, number of updates remaining
PalTask_Count    equ objoff_36 ; word, colour count minus one
PalTask_Dest     equ objoff_38 ; long, first live palette colour
PalTask_Target   equ objoff_3C ; long, stable target colour data
PalTask_Callback equ objoff_40 ; long, per-colour update routine

; PaletteTransition_Start
; in: d0.w = number of colours (1..64), d1.w = frame interval (1..$7FFF),
;     d2.w = number of steps (1..$7FFF)
;     a2 = even destination inside v_palette or v_palette_water
;     a3 = even target pointer (stable ROM/RAM until completion;
;          may be zero for Pal_DecColor, which ignores it)
;     a4 = per-colour callback: Pal_AddColor (from black), Pal_DecColor
;          (to black), Pal_DecColor2 (from white), or Pal_TransitionRGB
; out: Z / d0=0 on success, a1=new task; NZ / d0=-1 on failure.
; preserves a0, a2-a4, d7; clobbers d0-d5, a1.
; Caller owns the selected palette range for the task's lifetime: suspend
; conflicting palette cycles/fades, and use separate tasks for water colours.
; Disjoint tasks can run concurrently. Cancel with DeleteObject2 (a1=task).
; The first update occurs on the interval-th execution, even if the new slot
; is visited in the allocation frame. The last update retires the slot.
PaletteTransition_Start:
		tst.w	d0
		ble.w	.invalid
		cmpi.w	#64,d0
		bhi.w	.invalid
		tst.w	d1
		ble.w	.invalid
		tst.w	d2
		ble.w	.invalid
		move.l	a4,d5
		beq.w	.invalid
		btst	#0,d5
		bne.w	.invalid
		move.l	a3,d5
		bne.s	.target
		cmpa.l	#Pal_DecColor,a4
		bne.w	.invalid
.target:
		btst	#0,d5
		bne.w	.invalid

		; Normalize the 24-bit MD bus address for both RAM aliases.
		move.l	a2,d3
		andi.l	#$FFFFFF,d3
		btst	#0,d3
		bne.s	.invalid
		moveq	#0,d5
		move.w	d0,d5
		add.l	d5,d5
		move.l	d3,d4
		add.l	d5,d4
		cmpi.l	#(v_palette&$FFFFFF),d3
		blo.s	.water
		cmpi.l	#(v_palette_end&$FFFFFF),d4
		bls.s	.allocate
.water:
		cmpi.l	#(v_palette_water&$FFFFFF),d3
		blo.s	.invalid
		cmpi.l	#(v_palette_water_end&$FFFFFF),d4
		bhi.s	.invalid

.allocate:
		movem.w	d0-d2,-(sp)
		jsr	(FindFreeObj).l
		movem.w	(sp)+,d0-d2	; MOVEM preserves allocation result flags
		bne.s	.invalid
		move.w	d1,PalTask_Timer(a1)
		move.w	d1,PalTask_Interval(a1)
		move.w	d2,PalTask_Steps(a1)
		subq.w	#1,d0
		move.w	d0,PalTask_Count(a1)
		move.l	a2,PalTask_Dest(a1)
		move.l	a3,PalTask_Target(a1)
		move.l	a4,PalTask_Callback(a1)
		move.l	#PaletteTransition_Update,code(a1)
		moveq	#0,d0
		rts
.invalid:
		moveq	#-1,d0
		rts

; Ordinary object manager calls this pointer directly. It is not registered
; in Obj_Index. Callback ABI: a0=destination, a1=target; advance destination
; by one word, advance target if used, preserve d0/d7/a2.
PaletteTransition_Update:
		subq.w	#1,PalTask_Timer(a0)
		bne.s	.return
		move.w	PalTask_Interval(a0),PalTask_Timer(a0)
		move.w	PalTask_Count(a0),d0
		movea.l	PalTask_Callback(a0),a2
		movea.l	PalTask_Target(a0),a1
		move.l	a0,-(sp)
		movea.l	PalTask_Dest(a0),a0
.loop:
		jsr	(a2)
		dbf	d0,.loop
		movea.l	(sp)+,a0
		subq.w	#1,PalTask_Steps(a0)
		beq.w	DeleteObject
.return:
		rts

; Move all three MD RGB components independently by one hardware step toward
; an arbitrary target. Unlike the legacy sequential black/white routines,
; this also handles mixed increases/decreases in a single transition.
; Reaches any valid MD colour in at most seven updates.
Pal_TransitionRGB:
		move.w	(a1)+,d1
		move.w	(a0),d2

		move.w	d2,d3
		andi.w	#$E,d3
		move.w	d1,d4
		andi.w	#$E,d4
		cmp.w	d4,d3
		beq.s	.green
		bhi.s	.red_down
		addq.w	#2,d2
		bra.s	.green
.red_down:
		subq.w	#2,d2
.green:
		move.w	d2,d3
		andi.w	#$E0,d3
		move.w	d1,d4
		andi.w	#$E0,d4
		cmp.w	d4,d3
		beq.s	.blue
		bhi.s	.green_down
		addi.w	#$20,d2
		bra.s	.blue
.green_down:
		subi.w	#$20,d2
.blue:
		move.w	d2,d3
		andi.w	#$E00,d3
		move.w	d1,d4
		andi.w	#$E00,d4
		cmp.w	d4,d3
		beq.s	.store
		bhi.s	.blue_down
		addi.w	#$200,d2
		bra.s	.store
.blue_down:
		subi.w	#$200,d2
.store:
		move.w	d2,(a0)+
		rts
