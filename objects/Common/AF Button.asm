; Original SBZ momentary switches and optional CD-style toggle switches.
; Subtype $0100 = toggle on new press; low nibble = channel 0-15.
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
		move.l	#Map_PlatformButton,obMap(a0)
		move.b	#Map_PlatformButton_height,height_pixels(a0)
		move.b	#Map_PlatformButton_width,width_pixels(a0)
		move.w	#ArtTile_SMZ_Button,obGfx(a0)
		move.b	#4,obRender(a0)
		move.w	#$200,obPriority(a0)
		cmpi.b	#id_SMZ,(Current_Zone).w
		beq.s	.active
		move.w	#ArtTile_PlatformButton,obGfx(a0)
		cmpi.w	#$0F01,(Current_ZoneAndAct).w
		bne.s	.active
		move.w	#ArtTile_MMZ2_Button,obGfx(a0)
.active:
		moveq	#27,d1
		moveq	#5,d2
		moveq	#6,d3
		move.w	obX(a0),d4
		jsr	(SolidObject).l

		move.b	obStatus(a0),d0
		andi.b	#standing_mask,d0
		beq.s	.off

		tst.b	obFrame(a0)
		bne.s	.on_display

		; Newly pressed button
		move.b	#1,obFrame(a0)
		moveq	#$F,d0
		and.w	obSubtype(a0),d0

		btst	#0,obSubtype(a0)	; bit 8 of the word subtype
		bne.s	.toggle
		lea	(f_switch_count).w,a1
		addq.b	#1,(a1,d0.w)
		lea	(f_switch).w,a1
		bset	#Switch_active_bit,(a1,d0.w)
		bra.s	.sound

.toggle:
		lea	(f_switch).w,a1
		bchg	#Switch_latched_bit,(a1,d0.w)
		beq.s	.set_active		; previously clear, now latched
		lea	(f_switch_count).w,a2
		tst.b	(a2,d0.w)
		bne.s	.sound			; momentary holders still own the channel
		bclr	#Switch_active_bit,(a1,d0.w)
		bra.s	.sound
.set_active:
		bset	#Switch_active_bit,(a1,d0.w)
.sound:
		move.w	#SndID_Blip,d0
		jsr	(PlaySound_Special).w

.on_display:
		tst.w	Mount_parent(a0)
		beq.s	.ordinary
		jmp	(DisplaySprite).l
; ===========================================================================

.off:
		tst.b	obFrame(a0)
		beq.s	.off_display
		clr.b	obFrame(a0)
		btst	#0,obSubtype(a0)
		bne.s	.off_display		; release only rearms the toggle's press edge
		moveq	#$F,d0
		and.w	obSubtype(a0),d0
		lea	(f_switch_count).w,a1
		subq.b	#1,(a1,d0.w)
		bne.s	.off_display
		lea	(f_switch).w,a1
		btst	#Switch_latched_bit,(a1,d0.w)
		bne.s	.off_display
		bclr	#Switch_active_bit,(a1,d0.w)

.off_display:
		tst.w	Mount_parent(a0)
		beq.s	.ordinary
		jmp	(DisplaySprite).l
; ===========================================================================

.ordinary:
		jmp	(RememberState).l
; ===========================================================================
