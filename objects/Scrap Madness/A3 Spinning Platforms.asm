; Ported from sonicretro/s1disasm 2c51d46 (REV01).
; Six-byte mappings, full code pointers, S3&K placement ownership.
; ===========================================================================
; ---------------------------------------------------------------------------
; $A3 - wide trapdoors and synchronized fixed spinners (MD CPU)
; ---------------------------------------------------------------------------
SMZ_spin_timer:		equ objoff_30	; trapdoor countdown
SMZ_spin_timelen:	equ objoff_32	; interval between toggles
SMZ_trap_prevframe:	equ objoff_34	; previous trapdoor pose

SMZ_SpinPlatform:
		tst.b	obRoutine(a0)
		bne.s	SMZ_Spin_Trapdoor
		tst.b	obSubtype+1(a0)
		bmi.w	SpinPlatform_SyncInit	; bit 7 selects the shared MMZ flipper
		addq.b	#2,obRoutine(a0)
		move.l	#Map_SMZ_Trap,obMap(a0)
		move.b	#Map_SMZ_Trap_height,height_pixels(a0)
		move.w	#ArtTile_SMZ_Atlas,obGfx(a0)
		ori.b	#4,obRender(a0)
		move.b	#128/2,obActWid(a0)
		move.w	obSubtype(a0),d0
		andi.w	#$0F,d0
		mulu.w	#60,d0
		move.w	d0,SMZ_spin_timelen(a0)

SMZ_Spin_Trapdoor:	; Routine 2
		subq.w	#1,SMZ_spin_timer(a0)			; decrement timer
		bpl.s	.animate				; if time remains, branch

		move.w	SMZ_spin_timelen(a0),SMZ_spin_timer(a0)		; reset trapdoor timer
		bchg	#0,obAnim(a0)				; toggle between open/close trapdoor animations
		tst.b	obRender(a0)				; was trapdoor on screen as it toggled?
		bpl.s	.animate				; if not, branch
		move.w	#SndID_Trapdoor,d0				; set flapping door sound
		jsr	(PlaySound_Special).w				; play it

	.animate:
		move.b	obFrame+1(a0),SMZ_trap_prevframe(a0)
		lea	SMZ_Ani_Trap(pc),a1				; load animation scripts
		jsr	(AnimateSprite).l			; (animations stay on last trapdoor frame indefinitely)

		tst.w	obFrame(a0)				; is frame number 0 displayed? (trapdoor fully closed)
		bne.s	.notSolid				; if not, branch
		move.w	#128/2+sonic_solid_width,d1		; collision width
		move.w	#24/2,d2				; collision height (initial)
		move.w	d2,d3					; collision height (stood-on)
		addq.w	#1,d3					; +1px for stood-on height
		move.w	obX(a0),d4				; collision X-position (stood-on)
		tst.b	SMZ_trap_prevframe(a0)
		beq.s	.normalSolid
		; A closing door can materialize around feet beyond the normal
		; landing tolerance. Resolve those overlaps upwards on this frame.
		movem.l	d1-d4,-(sp)
		lea	(v_player).w,a1
		moveq	#status.npc.p1_standing,d6
		bsr.w	SMZ_Trapdoor_CloseActor
		lea	(v_player2).w,a1
		moveq	#status.npc.p2_standing,d6
		bsr.w	SMZ_Trapdoor_CloseActor
		movem.l	(sp)+,d1-d4
.normalSolid:
		; On closure, feet near the top must land before the full solid
		; resolves a shallow edge overlap as a wall. Keep underside solidity.
		movem.l	d1-d4,-(sp)
		move.w	d2,d3				; initial top; the ride offset includes the extra pixel
		bsr.w	PlatformObject
		movem.l	(sp)+,d1-d4
		jsr (SolidObject).l				; make trapdoor solid

		jmp (RememberState).l				; display trapdoor, or delete it if out of range
; ---------------------------------------------------------------------------

.notSolid:
		bsr.w	ReleaseObjectRiders
		jmp	(RememberState).l

; Only the first closed frame gets this extra overlap resolution. Ordinary
; closed sides and rising underside contacts retain full-solid behavior.
SMZ_Trapdoor_CloseActor:
		tst.l	code(a1)
		beq.s	.return
		tst.b	obControl(a1)
		bmi.s	.return
		cmpi.b	#6,obRoutine(a1)
		bhs.s	.return
		tst.w	obVelY(a1)
		bmi.s	.return
		tst.b	(f_playerctrl).w
		bmi.s	.return
		tst.w	(Debug_placement_mode).w
		bne.s	.return
		move.w	obX(a1),d0
		sub.w	obX(a0),d0
		addi.w	#64+sonic_solid_width,d0
		cmpi.w	#(64+sonic_solid_width)*2,d0
		bhs.s	.return
		moveq	#0,d2
		move.b	obHeight(a1),d2
		add.w	obY(a1),d2
		sub.w	obY(a0),d2
		addi.w	#12,d2			; feet below the closed door's top
		cmpi.w	#24,d2
		bhs.s	.return
		sub.w	d2,obY(a1)
		subq.w	#1,obY(a1)
		bra.w	RideObject_SetRide
.return:
		rts

SMZ_Ani_Trap:
		dc.w	.open-SMZ_Ani_Trap,.close-SMZ_Ani_Trap
.open:
		dc.b	3,0,1,2,afBack,1
.close:
		dc.b	3,2,1,0,afBack,1
		even
