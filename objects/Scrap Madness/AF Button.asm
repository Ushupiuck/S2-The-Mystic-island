; Original SBZ momentary switches, using both engine rider bits.
; ---------------------------------------------------------------------------
; Object AF - Button
; ---------------------------------------------------------------------------
SMZ_Button:
		tst.w	Mount_parent(a0)
		beq.s	SMZ_Button_Behavior
		jmp	(PlatformMount_Child).l
; ===========================================================================

SMZ_Button_Behavior:
		tst.b	obRoutine(a0)
		bne.s	.active
		move.b	#2,obRoutine(a0)
		move.l	#Map_SMZ_But,obMap(a0)
		move.b	#Map_SMZ_But_height,height_pixels(a0)
		move.b	#Map_SMZ_But_width,width_pixels(a0)
		move.w	#ArtTile_SMZ_Atlas,obGfx(a0)
		move.b	#4,obRender(a0)
		move.w	#$200,obPriority(a0)
		cmpi.b	#id_SMZ,(Current_Zone).w
		beq.s	.active
		move.l	#Map_PlatformButton,obMap(a0)
		move.w	#ArtTile_PlatformButton,obGfx(a0)
		cmpi.w	#$0F01,(Current_ZoneAndAct).w
		bne.s	.active
		move.w	#ArtTile_MMZ2_Button,obGfx(a0)
.active:
		moveq	#27,d1
		moveq	#5,d2
		moveq	#6,d3			; keep the same foot row as the initial landing
		move.w	obX(a0),d4
		jsr	(SolidObject).l
		moveq	#0,d0
		move.w	obSubtype(a0),d0
		andi.w	#15,d0
		lea	(f_switch).w,a3
		adda.w	d0,a3
		clr.b	obFrame(a0)
		move.b	obStatus(a0),d0
		andi.b	#$18,d0
		beq.s	.off
		tst.b	(a3)
		bne.s	.on
		move.w	#SndID_Blip,d0
		jsr	(PlaySound_Special).l
.on:		bset	#0,(a3)
		move.b	#1,obFrame(a0)
		tst.w	Mount_parent(a0)
		beq.s	.ordinary
		jmp	(DisplaySprite).l
; ===========================================================================

.off:		bclr	#0,(a3)
		tst.w	Mount_parent(a0)
		beq.s	.ordinary
		jmp	(DisplaySprite).l
; ---------------------------------------------------------------------------

.ordinary:
		jmp	(RememberState).l
; ===========================================================================

Map_PlatformButton:	binclude	"mappings/sprite/Platform button.bin"
Map_SMZ_But:		binclude	"mappings/sprite/SMZ But.bin"