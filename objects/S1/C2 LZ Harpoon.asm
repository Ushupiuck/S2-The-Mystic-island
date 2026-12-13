; ===========================================================================
; ---------------------------------------------------------------------------
; Object C2 - harpoon (LZ), ported from Sonic 1's Object 16.
; Original behavior and animation: sonicretro/s1disasm, _incObj/16 LZ Harpoon.asm.
; Low subtype: bit 1 = vertical; bit 0 = begin retracting.
; Bits 2-7 encode the delay directly in multiples of 4 frames ($04-$FC).
; A zero delay field selects the original timer value of 60 frames.
; The timer expires on underflow, so the wait lasts delay + 1 updates.
; X/Y placement flips mirror the art; the upper subtype byte is untouched.
; All six original centered harmful collision sizes exist.
; ---------------------------------------------------------------------------

harp_delay:	equ objoff_30		; configured delay between extending/retracting
harp_time:	equ objoff_31		; remaining unsigned wait timer

Harpoon:
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	Harp_Index(pc,d0.w),d1
		jmp	Harp_Index(pc,d1.w)
; ===========================================================================
Harp_Index:	dc.w Harp_Main-Harp_Index
		dc.w Harp_Move-Harp_Index
		dc.w Harp_Wait-Harp_Index
; ===========================================================================

Harp_Main:	; Routine 0
		addq.b	#2,obRoutine(a0)		; advance to Harp_Move
		move.l	#Map_Harp,obMap(a0)		; set mappings
		move.w	#make_art_tile(ArtTile_LZ_Harpoon,0,0),obGfx(a0)		; set art tile
		ori.b	#4,obRender(a0)		; set to playfield-positioned mode
		move.w	#$200,obPriority(a0)		; set sprite priority
		move.w	#$2828,height_pixels(a0)	; set display half-height and half-width to 40
		moveq	#3,d0
		and.b	obSubtype+1(a0),d0		; get harpoon type (0 = sideways; 2 = upright)
		move.b	d0,obAnim(a0)		; select initial extension/retraction animation
		move.b	obSubtype+1(a0),d0		; get configured delay
		andi.b	#$FC,d0				; discard orientation and initial motion
		bne.s	.set_delay			; nonzero: use custom delay
		moveq	#60,d0				; zero: original delay
.set_delay:
		move.b	d0,harp_delay(a0)		; save delay for subsequent cycles
		move.b	d0,harp_time(a0)		; initialize waiting timer
; ---------------------------------------------------------------------------

Harp_Move:	; Routine 2
		lea	Ani_Harp(pc),a1		; load animation scripts
		bsr.w	AnimateSprite		; advances obRoutine to Harp_Wait on animation finish
		moveq	#0,d0
		move.b	obFrame(a0),d0		; get current frame number after animation
		move.b	Harp_ColTypes(pc,d0.w),obColType(a0)		; get collision type for the current harpoon frame
		bra.w	MarkObjGone			; display harpoon or delete if out of range

; ===========================================================================
Harp_ColTypes:	dc.b $9B	; frame 0, sideways, retracted (8 x 4 half-size)
		dc.b $9C	; frame 1, sideways, moving (24 x 4)
		dc.b $9D	; frame 2, sideways, extended (40 x 4)
		dc.b $9E	; frame 3, upright, retracted (4 x 8)
		dc.b $9F	; frame 4, upright, moving (4 x 24)
		dc.b $A0	; frame 5, upright, extended (4 x 40)
; ===========================================================================

Harp_Wait:	; Routine 4
		subq.b	#1,harp_time(a0)		; decrement unsigned waiting timer
		bcc.s	.display			; branch until timer underflows
		move.b	harp_delay(a0),harp_time(a0)	; reload configured delay
		subq.b	#2,obRoutine(a0)		; go back to Harp_Move
		bchg	#0,obAnim(a0)		; toggle between extending/retracting animation
.display:
		bra.w	MarkObjGone			; display harpoon or delete if out of range
; ===========================================================================
; ---------------------------------------------------------------------------
; Animation script - harpoon (LZ)
; ---------------------------------------------------------------------------

Ani_Harp:	dc.w .he-Ani_Harp
		dc.w .hr-Ani_Harp
		dc.w .ve-Ani_Harp
		dc.w .vr-Ani_Harp

.he:	dc.b 3,1,2,afRoutine	; horizontal extension

.hr:	dc.b 3,1,0,afRoutine	; horizontal retraction

.ve:	dc.b 3,4,5,afRoutine	; vertical extension

.vr:	dc.b 3,4,3,afRoutine	; vertical retraction
		even
; ===========================================================================
