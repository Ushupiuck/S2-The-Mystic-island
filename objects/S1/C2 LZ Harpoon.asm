; Sonic 1 Labyrinth harpoon, adapted to Mystic Island's pointer SST.
; Original behavior and animation: sonicretro/s1disasm, _incObj/16 LZ Harpoon.asm.
; Subtype bit 1: vertical; bit 0: begin retracting. X/Y placement flips
; mirror the art. All six original centered harmful collision sizes exist.
harp_time: equ objoff_30

Harpoon:
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	Harp_Index(pc,d0.w),d1
		jmp	Harp_Index(pc,d1.w)
Harp_Index:
		dc.w Harp_Main-Harp_Index,Harp_Move-Harp_Index,Harp_Wait-Harp_Index

Harp_Main:
		addq.b	#2,obRoutine(a0)
		move.l	#Map_Harp,obMap(a0)
		move.w	#make_art_tile(ArtTile_LZ_Harpoon,0,0),obGfx(a0)
		ori.b	#4,obRender(a0)
		move.w	#$200,obPriority(a0)
		move.b	#40,obActWid(a0)
		move.b	#40,height_pixels(a0)
		moveq	#3,d0
		and.b	obSubtype+1(a0),d0
		move.b	d0,obAnim(a0)
		move.w	#60,harp_time(a0)
		clr.b	shield_reaction(a0)	; physical hazard, no elemental immunity

Harp_Move:
		lea	Ani_Harp(pc),a1
		bsr.w	AnimateSprite
		moveq	#0,d0
		move.b	obFrame(a0),d0
		move.b	Harp_ColTypes(pc,d0.w),obColType(a0)
		bra.w	MarkObjGone

Harp_ColTypes:
		dc.b $9B,$9C,$9D,$9E,$9F,$A0 ; 8/24/40 x 4; 4 x 8/24/40 half sizes

Harp_Wait:
		subq.w	#1,harp_time(a0)
		bpl.s	.display
		move.w	#60,harp_time(a0)
		subq.b	#2,obRoutine(a0)
		bchg	#0,obAnim(a0)
.display:
		bra.w	MarkObjGone

Ani_Harp:
		dc.w .he-Ani_Harp,.hr-Ani_Harp,.ve-Ani_Harp,.vr-Ani_Harp
.he:	dc.b 3,1,2,afRoutine
.hr:	dc.b 3,1,0,afRoutine
.ve:	dc.b 3,4,5,afRoutine
.vr:	dc.b 3,4,3,afRoutine
		even
