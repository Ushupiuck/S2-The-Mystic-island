; ---------------------------------------------------------------------------
; Title palette controller: fixed title-only SST, direct code pointer.
; All title palette writes after the initial fade are owned here.
; Phases: idle, emblem fade, background flash recovery, SS4 cycles.
; No sprite, no placement ID, no dynamic allocation or shared fade timers.
; ---------------------------------------------------------------------------
TitlePal_Phase     equ objoff_30
TitlePal_Timer     equ objoff_32
TitlePal_Steps     equ objoff_34
TitlePal_WaterTime equ objoff_36
TitlePal_WaterOff  equ objoff_38
TitlePal_FallsTime equ objoff_3A
TitlePal_FallsOff  equ objoff_3C

; Before initial blocking fade, expose only the opening sparkle colors.
TitlePalette_Prepare:
		clearRAM v_palette_fading,v_palette_fading_end
		lea	(Pal_TitleBackground+$20).l,a1
		lea	(v_palette_fading_line_4).w,a2
		move.l	6(a1),6(a2)
		move.l	10(a1),10(a2)
		move.w	22(a1),22(a2)
		lea	(v_titlepalette).w,a1
		clr.b	TitlePal_Phase(a1)
		move.l	#TitlePalette_Update,code(a1)
		rts

; Called at the original intro milestones; preserve Sonic's a0 and d7.
TitlePalette_StartEmblem:
		lea	(v_titlepalette).w,a1
		move.b	#1,TitlePal_Phase(a1)
		move.w	#3,TitlePal_Timer(a1)
		move.w	#21,TitlePal_Steps(a1)
		rts

TitlePalette_Reveal:
		clr.b	(v_titlepalette+TitlePal_Phase).w
		lea	(Pal_TitleBackground+$20).l,a1
		lea	(v_palette_line_2).w,a2
		moveq	#16-1,d0
.copy:
		move.l	(a1)+,(a2)+
		dbf	d0,.copy
		rts

TitlePalette_Flash:
		; Restore font and water targets before whitening only scenery.
		lea	(Pal_TitleForeground+$20).l,a1
		lea	(v_palette_line_4).w,a2
		moveq	#8-1,d0
.copy:
		move.l	(a1)+,(a2)+
		dbf	d0,.copy
		; Line 4 slots 2/C/D/E/F are scenery, not font.
		move.w	#$EEE,(v_palette_line_4+4).w
		move.l	#$0EEE0EEE,(v_palette_line_4+24).w
		move.l	#$0EEE0EEE,(v_palette_line_4+28).w
		lea	(v_palette).w,a1
		moveq	#16-1,d0
.white:
		move.w	#$EEE,(a1)+
		dbf	d0,.white
		lea	(v_titlepalette).w,a1
		move.b	#2,TitlePal_Phase(a1)
		move.w	#2,TitlePal_Timer(a1)
		move.w	#21,TitlePal_Steps(a1)
		move.w	#3,TitlePal_WaterTime(a1)	; flash cadence: 2,2,1 frames
		rts

; Skip: cancel any phase, restore all 64 final colors and start cycles.
TitlePalette_Finish:
		lea	(Pal_TitleBackground).l,a1
		lea	(v_palette).w,a2
		moveq	#32-1,d0
.copy:
		move.l	(a1)+,(a2)+
		dbf	d0,.copy
		lea	(v_titlepalette).w,a1
TitlePalette_StartCycles:
		move.b	#3,TitlePal_Phase(a1)
		move.w	#12,TitlePal_WaterTime(a1)
		clr.w	TitlePal_WaterOff(a1)
		move.w	#9,TitlePal_FallsTime(a1)
		clr.w	TitlePal_FallsOff(a1)
		rts

TitlePalette_Update:
		move.b	TitlePal_Phase(a0),d0
		beq.w	.return
		cmpi.b	#3,d0
		beq.w	.cycles
		subq.w	#1,TitlePal_Timer(a0)
		bne.w	.return
		cmpi.b	#1,d0
		bne.w	.flash
		move.w	#3,TitlePal_Timer(a0)
		bsr.w	TitlePalette_ScaleRow
		move.l	a0,-(sp)
		; Numeral shares Sonic's palette; Sonic is not queued until reveal.
		; Fade both lines together, with a uniform RGB intensity fraction.
		lea	(v_palette_line_2).w,a0
		lea	(Pal_TitleBackground+$20).l,a1
		lea	TitlePalette_ScaleBlack(pc),a2
		moveq	#32-1,d0
		bsr.w	TitlePalette_StepRange
		movea.l	(sp)+,a0
		subq.w	#1,TitlePal_Steps(a0)
		bne.w	.return
		clr.b	TitlePal_Phase(a0)
		rts
.flash:
		; Three updates per five frames: preserve the 35-frame recovery.
		move.w	#2,TitlePal_Timer(a0)
		subq.w	#1,TitlePal_WaterTime(a0)
		beq.s	.flash_reset
		cmpi.w	#1,TitlePal_WaterTime(a0)
		bne.s	.flash_scale
		move.w	#1,TitlePal_Timer(a0)
		bra.s	.flash_scale
.flash_reset:
		move.w	#3,TitlePal_WaterTime(a0)
.flash_scale:
		bsr.w	TitlePalette_ScaleRow
		move.l	a0,-(sp)
		lea	(v_palette).w,a0
		lea	(Pal_TitleBackground).l,a1
		lea	TitlePalette_ScaleWhite(pc),a2
		moveq	#16-1,d0
		bsr.w	TitlePalette_StepRange
		lea	(v_palette_line_4+4).w,a0
		lea	(Pal_TitleForeground+$20+4).l,a1
		moveq	#0,d0
		bsr.w	TitlePalette_StepRange
		lea	(v_palette_line_4+24).w,a0
		lea	(Pal_TitleForeground+$20+24).l,a1
		moveq	#4-1,d0
		bsr.w	TitlePalette_StepRange
		movea.l	(sp)+,a0
		subq.w	#1,TitlePal_Steps(a0)
		bne.w	.return
		movea.l	a0,a1
		bra.w	TitlePalette_StartCycles
.cycles:
		; Independent counters; write only on a color change, no division.
		subq.w	#1,TitlePal_WaterTime(a0)
		bne.s	.falls
		move.w	#12,TitlePal_WaterTime(a0)
		move.w	TitlePal_WaterOff(a0),d0
		addq.w	#8,d0
		andi.w	#$18,d0
		move.w	d0,TitlePal_WaterOff(a0)
		lea	(v_palette_line_4).w,a1
		move.l	.waterColors(pc,d0.w),24(a1)
		move.l	.waterColors+4(pc,d0.w),28(a1)
.falls:
		subq.w	#1,TitlePal_FallsTime(a0)
		bne.s	.return
		move.w	#9,TitlePal_FallsTime(a0)
		move.w	TitlePal_FallsOff(a0),d0
		addq.w	#2,d0
		andi.w	#$E,d0
		move.w	d0,TitlePal_FallsOff(a0)
		move.w	.fallsColors(pc,d0.w),(v_palette+16).w
.return:
		rts
.waterColors:
		dc.w	$E20,$E42,$E84,$EC4
		dc.w	$EC4,$E20,$E42,$E84
		dc.w	$E84,$EC4,$E20,$E42
		dc.w	$E42,$E84,$EC4,$E20
.fallsColors:
		dc.w	$EC6,$EE8,$EEA,$EEC,$EEE,$EEC,$EEA,$EE8

; 23x8 table of round(component * phase / 21). Stagger R/G/B by
; one phase each: adjacent components differ by at most one DAC step
; for neutral colors. No whole-channel ramps or temporal flicker.
; a3 selects phase-1 (R); G and B use the next two rows.
TitlePalette_ScaleRow:
		moveq	#21,d1
		sub.w	TitlePal_Steps(a0),d1
		lsl.w	#3,d1
		lea	TitlePalette_ScaleTable(pc),a3
		adda.w	d1,a3
		rts

TitlePalette_ScaleBlack:
		move.w	(a1)+,d1
		bsr.s	TitlePalette_ScaleColor
		move.w	d2,(a0)+
		rts
TitlePalette_ScaleWhite:
		move.w	(a1)+,d1
		eori.w	#$EEE,d1
		bsr.s	TitlePalette_ScaleColor
		eori.w	#$EEE,d2
		move.w	d2,(a0)+
		rts
TitlePalette_ScaleColor:
		moveq	#0,d2
		move.w	d1,d3
		lsr.w	#1,d3
		andi.w	#7,d3
		move.b	(a3,d3.w),d2
		add.w	d2,d2
		move.w	d1,d3
		lsr.w	#5,d3
		andi.w	#7,d3
		moveq	#0,d4
		move.b	8(a3,d3.w),d4
		lsl.w	#5,d4
		or.w	d4,d2
		lsr.w	#8,d1
		lsr.w	#1,d1
		andi.w	#7,d1
		moveq	#0,d4
		move.b	16(a3,d1.w),d4
		lsl.w	#8,d4
		add.w	d4,d4
		or.w	d4,d2
		rts
TitlePalette_ScaleTable:
		dc.b 0,0,0,0,0,0,0,0
		dc.b 0,0,0,0,0,0,0,0
		dc.b 0,0,0,0,0,0,1,1
		dc.b 0,0,0,0,1,1,1,1
		dc.b 0,0,0,1,1,1,1,1
		dc.b 0,0,0,1,1,1,1,2
		dc.b 0,0,1,1,1,1,2,2
		dc.b 0,0,1,1,1,2,2,2
		dc.b 0,0,1,1,2,2,2,3
		dc.b 0,0,1,1,2,2,3,3
		dc.b 0,0,1,1,2,2,3,3
		dc.b 0,1,1,2,2,3,3,4
		dc.b 0,1,1,2,2,3,3,4
		dc.b 0,1,1,2,2,3,4,4
		dc.b 0,1,1,2,3,3,4,5
		dc.b 0,1,1,2,3,4,4,5
		dc.b 0,1,2,2,3,4,5,5
		dc.b 0,1,2,2,3,4,5,6
		dc.b 0,1,2,3,3,4,5,6
		dc.b 0,1,2,3,4,5,5,6
		dc.b 0,1,2,3,4,5,6,7
		dc.b 0,1,2,3,4,5,6,7
		dc.b 0,1,2,3,4,5,6,7
		even

; Same callback ABI as the general-purpose transition tasks below.
TitlePalette_StepRange:
		jsr	(a2)
		dbf	d0,TitlePalette_StepRange
		rts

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
