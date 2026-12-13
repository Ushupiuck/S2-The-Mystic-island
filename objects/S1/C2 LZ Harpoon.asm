; ===========================================================================
; ---------------------------------------------------------------------------
; Object C2 - harpoon (LZ), ported from Sonic 1's Object 16.
; Original behavior and animation: sonicretro/s1disasm, _incObj/16 LZ Harpoon.asm.
; Subtype bit 1: vertical; bit 0: begin retracting. X/Y placement flips
; mirror the art. All six original centered harmful collision sizes exist.
; ---------------------------------------------------------------------------

harp_time: equ objoff_30		; time to wait between extending/retracting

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
		move.b	#40,obActWid(a0)		; set sprite display half-width
		move.b	#40,height_pixels(a0)		; set sprite display half-height
		moveq	#3,d0
		and.b	obSubtype+1(a0),d0		; get harpoon type (0 = sideways; 2 = upright)
		move.b	d0,obAnim(a0)		; select initial extension/retraction animation
		move.w	#60,harp_time(a0)		; set extending/retracting delay (60 frames)
		clr.b	shield_reaction(a0)	; physical hazard, no elemental immunity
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
		subq.w	#1,harp_time(a0)		; decrement waiting timer
		bpl.s	.display		; branch if time remains
		move.w	#60,harp_time(a0)		; reset waiting timer (60 frames)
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
