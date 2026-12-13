; ---------------------------------------------------------------------------
; Object 62 - Basaran enemy (MZ)
; ---------------------------------------------------------------------------
Basaran_phase	= objoff_2E	; hanging, dropping, flying or returning
player_distance	= objoff_34	; Sonic Y pos for the Basaran
; ---------------------------------------------------------------------------
Basaran:
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	Bas_Index(pc,d0.w),d1
		jmp	Bas_Index(pc,d1.w)
; ===========================================================================
Bas_Index:	dc.w Bas_Main-Bas_Index
		dc.w Bas_Action-Bas_Index
; ===========================================================================

Bas_Main:	; Routine 0
		addq.b	#2,obRoutine(a0)
		move.l	#Map_Bas,obMap(a0)
		move.b	#Map_Bas_height,height_pixels(a0)
		move.w	#make_art_tile(ArtTile_Basaran,0,1),obGfx(a0)
		move.b	#4,obRender(a0)
		move.b	#$C,obHeight(a0)
		move.w	#$100,obPriority(a0)
		move.b	#$B,obColType(a0)
		move.b	#sprite_bound($10,Map_Bas_width),obActWid(a0)

Bas_Action:	; Routine 2
		moveq	#0,d0
		move.b	Basaran_phase(a0),d0
		move.w	.index(pc,d0.w),d1
		jsr	.index(pc,d1.w)
		lea	Ani_Bas(pc),a1
		bsr.w	AnimateSprite
		bra.w	MarkObjGone
; ===========================================================================
.index:		dc.w .dropcheck-.index
		dc.w .dropfly-.index
		dc.w .flapsound-.index
		dc.w .flyup-.index
; ===========================================================================

.dropcheck:
		move.w	#$100,d1
		move.w	#$80,d2
		bsr.w	.chkdistance	; is Sonic < $80 pixels from basaran?
		bcc.s	.nodrop		; if not, branch
		move.w	(v_player+obY).w,d0
		move.w	d0,player_distance(a0)
		sub.w	obY(a0),d0
		bcs.s	.nodrop
		cmpi.w	#$80,d0		; is Sonic < $80 pixels from basaran?
		bcc.s	.nodrop		; if not, branch
		tst.w	(Debug_placement_mode).w	; is debug mode	on?
		bne.s	.nodrop		; if yes, branch

		move.b	(Vint_runcount+3).w,d0
		add.b	d7,d0
		andi.b	#7,d0
		bne.s	.nodrop
		move.b	#1,obAnim(a0)
		addq.b	#2,Basaran_phase(a0)
.nodrop:	rts
; ===========================================================================

.dropfly:
		bsr.w	ObjectMove
		addi.w	#$18,obVelY(a0)	; make basaran fall
		move.w	#$100,d1
		move.w	#$80,d2
		bsr.w	.chkdistance
		move.w	player_distance(a0),d0
		sub.w	obY(a0),d0
		bcs.s	.chkdel
		cmpi.w	#$10,d0		; is basaran close to Sonic vertically?
		bcc.s	.dropmore	; if not, branch
		move.w	d1,obVelX(a0)	; make basaran fly horizontally
		clr.w	obVelY(a0)	; stop basaran falling
		move.b	#2,obAnim(a0)
		addq.b	#2,Basaran_phase(a0)
.dropmore:	rts

.chkdel:
		tst.b	obRender(a0)
		; Objects shouldn't call DisplaySprite and DeleteObject on
		; the same frame or else cause a null-pointer dereference.
		bmi.s	.dropmore
		addq.l	#4,sp
		bra.w	DeleteObject
; ===========================================================================

.flapsound:
		move.b	(Vint_runcount+3).w,d0
		andi.b	#$F,d0
		bne.s	.nosound
		move.w	#SndID_SpindashRelease,d0
		jsr	(PlaySound_Special).l	; play flapping sound every 16th frame

.nosound:
		bsr.w	ObjectMove
		move.w	(v_player+obX).w,d0
		sub.w	obX(a0),d0
		bcc.s	.isright	; if Sonic is right of basaran, branch
		neg.w	d0

.isright:
		cmpi.w	#$80,d0		; is Sonic within $80 pixels of basaran?
		bcs.s	.dontflyup	; if yes, branch
		move.b	(Vint_runcount+3).w,d0
		add.b	d7,d0
		andi.b	#7,d0
		bne.s	.dontflyup
		addq.b	#2,Basaran_phase(a0)
.dontflyup:	rts
; ===========================================================================

.flyup:
		bsr.w	ObjectMove
		subi.w	#$18,obVelY(a0)	; make basaran fly upwards
		jsr	(ObjHitCeiling).l		; beyond BSR's word displacement after the player port
		bpl.s	.noceiling	; if not, branch
		sub.w	d1,obY(a0)
		andi.w	#$FFF8,obX(a0)
		clr.w	obVelX(a0)	; stop basaran moving
		clr.w	obVelY(a0)
		clr.b	obAnim(a0)
		clr.b	Basaran_phase(a0)
.noceiling:	rts
; ===========================================================================
; Subroutine to check Sonic's distance from the basaran
; input:
;	d2 = distance to compare
; output:
;	d0 = distance between Sonic and basaran
;	d1 = speed/direction for basaran to fly

.chkdistance:
		bset	#0,obStatus(a0)
		move.w	(v_player+obX).w,d0
		sub.w	obX(a0),d0
		bcc.s	.right		; if Sonic is right of basaran, branch
		neg.w	d0
		neg.w	d1
		bclr	#0,obStatus(a0)
.right:		cmp.w	d2,d0
		rts
; ---------------------------------------------------------------------------
; Animation script - Basaran enemy
; ---------------------------------------------------------------------------
Ani_Bas:
		dc.w .still-Ani_Bas
		dc.w .fall-Ani_Bas
		dc.w .fly-Ani_Bas
Ani_Bas.still:	dc.b $F, 0, afEnd
		even
Ani_Bas.fall:	dc.b $F, 1, afEnd
		even
Ani_Bas.fly:	dc.b 3,	1, 2, 3, 2, afEnd
		even
