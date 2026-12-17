; ===========================================================================
; MD CPU. Metallic Madness flippers and spinning conveyors ($A3 / $A9).
; $A3 bit 7 selects the synchronized single. Wide trapdoors stay in $A3.
; $A9 in MMZ or with bit 8 set selects fixed, paired or curved platforms.
; Other $A9 placements select a rectangular loop or one of its eight phases.
; ===========================================================================
; Fixed groups use at most one link. The rectangle needs all seven and keeps
; its spin accumulator in the animation bytes, outside the link array.
spin_syncmask:		equ platgroup_sequence		; fixed only, zero for the local timer
spin_delay:		equ platgroup_sequence+2	; fixed only, phase in level updates
spin_accum:		equ obTimeFrame			; moving only, 8.8 frame index
SMZ_spinc_nextX:	equ platgroup_script		; rectangle only, next corner
SMZ_spinc_nextY:	equ platgroup_script+2
SMZ_spinc_posindex:	equ obAngle			; corner byte offset (0,4,8,12)
SMZ_spinc_increment:	equ obAngle+1			; signed corner step
SpinPlatform_Radii:	equ (6<<8)|16			; first opaque row Y-5, last foot pixel Y-6

; $A3 uses the level clock to stagger adjacent flippers, even after a reload.
SpinPlatform_SyncInit:
		move.w	obSubtype(a0),d0
		move.w	d0,d1
		andi.w	#$F,d1
		mulu.w	#6,d1
		move.w	d1,spin_delay(a0)
		andi.w	#$70,d0
		addi.w	#$10,d0
		lsl.w	#2,d0
		subq.w	#1,d0
		move.w	d0,spin_syncmask(a0)
		move.w	#$100,d0		; same constructor as an MMZ single
		bra.s	SpinPlatform_Init

SMZ_SpinConvey:
		move.w	obSubtype(a0),d0
SpinPlatform_Init:
		; The level owns the VRAM bank, independently of the selected path.
		lea	Spin_SMZProfile(pc),a5
		cmpi.b	#id_MMZ,(v_zone).w
		beq.s	.mmz
		btst	#8,d0
		beq.w	SMZ_SpinC_Rectangle
		bra.s	.group
.mmz:
		lea	Spin_MMZProfile(pc),a5
.group:
		lea	MMZ_SpinC_FixedOne(pc),a2
		lea	SpinPlatform_Fixed(pc),a4
		moveq	#0,d6
		btst	#0,d0
		bne.s	.loop
		btst	#1,d0
		beq.s	.fixed
		lea	MMZ_SpinC_FixedTwo(pc),a2
		moveq	#1,d6
.fixed:
		bsr.w	PlatformGroup_Create
		bne.s	.return
		; A synchronized row can enter the loaded area during its turn.
		tst.w	spin_syncmask(a0)
		beq.s	.draw
		bsr.w	SpinPlatform_Elapsed
		cmpi.w	#SpinPlatform_Frames_End-SpinPlatform_Frames-1,d0
		bhs.s	.draw
		bsr.w	SpinPlatform_BeginTurn
		; Resume the script at the same pose and dwell as adjacent members.
		move.w	d0,d2
		bra.s	.catchUp
.advance:
		bsr.w	PlatformGroup_Animate
.catchUp:
		dbf	d2,.advance
.draw:
		bra.w	PlatformGroup_Draw
.return:
		rts
.loop:
		lea	MMZ_SpinC_Loop(pc),a2
		lea	MMZ_SpinC_MoveSolid(pc),a4
		moveq	#4,d6
		bsr.w	PlatformGroup_Create
		bne.s	.return
		; Draw each member at its own point without a birth velocity.
		movea.l	a0,a5
		lea	platgroup_members(a0),a3
		moveq	#4,d5
.position:
		bsr.w	MMZ_SpinC_Move
		subq.w	#1,platgroup_phase(a0)
		clr.w	obVelX(a0)
		dbf	d5,.next
		movea.l	a5,a0
		bra.s	.draw
.next:
		movea.w	(a3)+,a0
		bra.s	.position

Spin_SMZProfile:
		dc.l	Map_MMZ_Spin
		dc.w	ArtTile_SMZ_Spin,$200
		dc.b	Map_MMZ_Spin_height,Map_MMZ_Spin_width
		dc.w	SpinPlatform_Radii
Spin_MMZProfile:
		dc.l	Map_MMZ_Spin
		dc.w	ArtTile_MMZ_Atlas,$180
		dc.b	Map_MMZ_Spin_height,Map_MMZ_Spin_width
		dc.w	SpinPlatform_Radii

; Records are timer, relative X/Y and curve phase.
MMZ_SpinC_FixedTwo:	dc.w 120,0,0,0,120,32,0,0
MMZ_SpinC_FixedOne:	dc.w 120,0,0,0
MMZ_SpinC_Loop:
		dc.w 0,0,0,0,0,0,0,89,0,0,0,178,0,0,0,267,0,0,0,356

; ---------------------------------------------------------------------------
; Fixed platforms share one MMZ turn. Frame 6 looks flat halfway through
; the turn, but only the return to frame 0 restores the supporting state.
SpinPlatform_Fixed:
		move.w	obX(a0),d4
		bsr.w	PlatformGroup_TopSupport
		tst.w	spin_syncmask(a0)
		beq.s	.timed
		bsr.s	SpinPlatform_Elapsed
		bne.s	.return
		bra.s	.start
.timed:
		subq.w	#1,platgroup_timer(a0)
		bne.s	.return
.start:
		bsr.s	SpinPlatform_BeginTurn
		jmp	(ReleaseObjectRiders).l
.return:
		rts

SpinPlatform_Elapsed:
		move.w	(v_framecount).w,d0
		sub.w	spin_delay(a0),d0
		and.w	spin_syncmask(a0),d0
		rts

SpinPlatform_BeginTurn:
		move.l	#SpinPlatform_Turn,platgroup_state(a0)
		move.l	#SpinPlatform_Frames,platgroup_script(a0)
		clr.b	platgroup_dwell(a0)
		rts

SpinPlatform_Turn:
		bsr.w	PlatformGroup_Animate
		bne.s	.return
		move.w	#120,platgroup_timer(a0)
		move.l	#SpinPlatform_Fixed,platgroup_state(a0)
.return:
		rts

; Two updates per two-byte pose. The final zero restores support.
SpinPlatform_Frames:
		dc.b	1,1,1,2,1,3,1,4,1,5,1,6,1,1,1,2,1,3,1,4,1,5,1,0
SpinPlatform_Frames_End:

; ---------------------------------------------------------------------------
; ---------------------------------------------------------------------------
; Curved conveyor. The 446-update route keeps its original 344/216 trigger.
MMZ_SpinC_MoveSolid:
		bsr.s	MMZ_SpinC_Move
		bsr.w	PlatformGroup_TopSupport
		cmpi.w	#344,platgroup_phase(a0)
		bne.s	.return
		move.w	#216,platgroup_timer(a0)
		move.l	#MMZ_SpinC_MoveSpin,platgroup_state(a0)
		clr.w	spin_accum(a0)
		jmp	(ReleaseObjectRiders).l
.return:
		rts

MMZ_SpinC_MoveSpin:
		bsr.s	MMZ_SpinC_Move
		subq.w	#1,platgroup_timer(a0)
		bpl.s	SpinPlatform_Rotate
		clr.w	obFrame(a0)
		move.l	#MMZ_SpinC_MoveSolid,platgroup_state(a0)
		rts

; Both return paths advance by half a mapping frame per update. The
; accumulator wraps after pose 5. Passing pose 0 never enables contact.
SpinPlatform_Rotate:
		move.w	spin_accum(a0),d0
		addi.w	#$80,d0
		cmpi.w	#$500,d0
		bls.s	.frame
		moveq	#0,d0
.frame:
		move.w	d0,spin_accum(a0)
		lsr.w	#8,d0
		move.w	d0,obFrame(a0)
		rts

; Sample the second half by negating the first. d4 retains the previous X.
MMZ_SpinC_Move:
		move.w	obX(a0),d4
		move.w	platgroup_phase(a0),d0
		moveq	#0,d3
		cmpi.w	#223,d0		; second half mirrors the first
		blo.s	.index
		subi.w	#223,d0
		moveq	#-1,d3
.index:
		add.w	d0,d0
		lea	MMZ_SpinC_Path(pc),a1
		move.b	(a1,d0.w),d1
		ext.w	d1
		move.b	1(a1,d0.w),d2
		ext.w	d2
		tst.w	d3
		beq.s	.position
		neg.w	d1
		neg.w	d2
.position:
		move.b	obStatus(a0),d0
		bsr.w	PlatformGroup_Mirror
		add.w	platgroup_x(a0),d1
		add.w	platgroup_y(a0),d2
		move.w	d1,obX(a0)
		move.w	d2,obY(a0)
		sub.w	d4,d1
		lsl.w	#8,d1
		move.w	d1,obVelX(a0)
		addq.w	#1,platgroup_phase(a0)
		cmpi.w	#446,platgroup_phase(a0)
		blo.s	.return
		clr.w	platgroup_phase(a0)
.return:
		rts

; ---------------------------------------------------------------------------
; Rectangular conveyor. Bit 7 spawns eight members, otherwise bits 0-2
; choose one phase. Direction and placement mirrors are independent.
SMZ_SpinC_Rectangle:
		out_of_range2	UnloadObject
		moveq	#0,d6		; no children for a single-platform placement
		move.w	obSubtype(a0),d0
		btst	#7,d0
		beq.s	.prepare
		moveq	#7,d6		; root plus seven children for a complete loop
.prepare:
		bsr.w	PlatformGroup_Preflight
		bne.w	.return
		lea	SMZ_SpinC_Placements(pc),a2
		lea	SMZ_SpinC_InitialMotion(pc),a4
		moveq	#4,d5		; advance one corner per turn
		tst.b	(f_conveyrev).w
		beq.s	.phase
		lea	8*8(a4),a4
		neg.w	d5
.phase:
		; Single platforms pick one of eight phase records; full loops start at 0.
		tst.w	d6
		bne.s	.first
		move.w	obSubtype(a0),d0
		andi.w	#7,d0
		move.w	d0,d1
		lsl.w	#3,d0
		adda.w	d0,a4
		add.w	d1,d1
		sub.w	d1,d0		; phase*6 offset into the position table
		adda.w	d0,a2
.first:
		movea.l	a0,a1		; root is the first member of either configuration
.make_platform:
		move.b	obStatus(a0),obStatus(a1)
		move.w	(a2)+,d1
		move.w	(a2)+,d2
		move.b	obStatus(a1),d0
		bsr.w	PlatformGroup_Mirror
		move.w	platgroup_x(a0),d0
		move.w	d0,platgroup_x(a1)
		add.w	d1,d0
		move.w	d0,obX(a1)
		move.w	platgroup_y(a0),d0
		move.w	d0,platgroup_y(a1)
		add.w	d2,d0
		move.w	d0,obY(a1)
		move.w	(a2)+,d1
		move.w	d1,obSubtype(a1)
		lsl.w	#2,d1
		tst.w	d5
		bpl.s	.target
		subq.w	#4,d1
		andi.w	#$F,d1
.target:
		; d1 is a byte offset into four X/Y corner pairs (modulo 16).
		move.b	d1,SMZ_spinc_posindex(a1)
		move.b	d5,SMZ_spinc_increment(a1)
		bsr.s	SMZ_SpinC_Segment
		move.b	#1,obAnim(a1)
		cmpi.b	#8,d1
		blo.s	.art
		clr.b	obAnim(a1)
.art:
		move.l	a4,-(sp)
		lea	SMZ_SpinC_Move(pc),a4
		bsr.w	PlatformGroup_InitMember
		movea.l	(sp)+,a4
		dbf	d6,.allocate
.return:
		rts
.allocate:
		bsr.w	PlatformGroup_Allocate
		bra.w	.make_platform

; a1 = member, d1 = corner offset, a4 = next precomputed motion record.
; Complement the fractional word on mirrored axes. This reflects each
; displayed pixel exactly, including the tick that reaches the next corner.
SMZ_SpinC_Segment:
		lea	SMZ_SpinC_Corners(pc),a6
		move.w	(a6,d1.w),d0
		move.w	2(a6,d1.w),d2
		move.l	(a4)+,obVelX(a1)
		move.w	(a4)+,obX+2(a1)
		move.w	(a4)+,obY+2(a1)
		btst	#status.npc.x_flip,obStatus(a1)
		beq.s	.y
		neg.w	d0
		neg.w	obVelX(a1)
		not.w	obX+2(a1)
.y:
		btst	#status.npc.y_flip,obStatus(a1)
		beq.s	.target
		neg.w	d2
		neg.w	obVelY(a1)
		not.w	obY+2(a1)
.target:
		add.w	platgroup_x(a1),d0
		add.w	platgroup_y(a1),d2
		move.w	d0,SMZ_spinc_nextX(a1)
		move.w	d2,SMZ_spinc_nextY(a1)
		rts

; Contact follows the active run, never the orientation of a single pose.
SMZ_SpinC_Move:
		move.w	obX(a0),d4
		cmp.w	SMZ_spinc_nextX(a0),d4
		bne.s	.move
		move.w	obY(a0),d0
		cmp.w	SMZ_spinc_nextY(a0),d0
		bne.s	.move
		moveq	#0,d1
		move.b	SMZ_spinc_posindex(a0),d1
		add.b	SMZ_spinc_increment(a0),d1
		andi.w	#$F,d1
		move.b	d1,SMZ_spinc_posindex(a0)
		lea	SMZ_SpinC_CornerMotion(pc),a4
		tst.b	SMZ_spinc_increment(a0)
		bpl.s	.forward
		lea	4*8(a4),a4
.forward:
		move.w	d1,d0
		add.w	d0,d0
		adda.w	d0,a4
		movea.l	a0,a1
		bsr.w	SMZ_SpinC_Segment
		tst.w	d1
		bne.s	.checkSpin
		move.b	#1,obAnim(a0)
		clr.w	obFrame(a0)
		bra.s	.move
.checkSpin:
		cmpi.w	#8,d1
		bne.s	.move
		bclr	#0,obAnim(a0)
		beq.s	.move			; a reversed start can already be spinning
		clr.w	spin_accum(a0)
		jsr	(ReleaseObjectRiders).l
.move:
		jsr	(SpeedToPos).l
		tst.b	obAnim(a0)
		beq.w	SpinPlatform_Rotate
		bra.w	PlatformGroup_TopSupport

; ---------------------------------------------------------------------------
; SBZ - phase/placement records
; One set of offsets serves all six original loops and arbitrary placements.
; Each record is relative X, relative Y, initial target corner.
; SonLVL also reads this table.
SMZ_SpinC_Placements:
		dc.w	-108,24,0
		dc.w	-38,-11,1
		dc.w	32,-46,1
		dc.w	103,-81,1
		dc.w	111,-24,2
		dc.w	41,11,3
		dc.w	-29,46,3
		dc.w	-100,81,3
; ---------------------------------------------------------------------------
; SBZ - four rectangle corners as X/Y pairs
; ---------------------------------------------------------------------------
SMZ_SpinC_Corners:
		dc.w	-108,24,111,-86,111,-24,-108,86

; ---------------------------------------------------------------------------
; SBZ - initial motion for eight phases in both travel directions
; Each 8-byte record stores X/Y velocity and X/Y fractional position.
; Exact original DIVS results include signed remainders; zeroing them changes
; the loop's movement and timing.
SMZ_SpinC_InitialMotion:
		dc.w	$0000,$FF00,$0000,$0000
		dc.w	$0100,$FF80,$0000,$0080
		dc.w	$0100,$FF7F,$0000,$0031
		dc.w	$0100,$FF60,$0000,$0000
		dc.w	$0000,$FF00,$0000,$0000
		dc.w	$FF00,$0080,$0000,$FF80
		dc.w	$FF00,$0081,$0000,$FFCF
		dc.w	$FF00,$00A0,$0000,$0000
		dc.w	$0000,$0100,$0000,$0000
		dc.w	$FF00,$0080,$0000,$0000
		dc.w	$FF00,$0080,$0000,$0000
		dc.w	$FF00,$007F,$0000,$FFAD
		dc.w	$0000,$FF00,$0000,$0000
		dc.w	$0100,$FF80,$0000,$0000
		dc.w	$0100,$FF80,$0000,$0000
		dc.w	$0100,$FF81,$0000,$0053
; ---------------------------------------------------------------------------
; SBZ - corner motion: forward four entries, reverse four entries
; ---------------------------------------------------------------------------
SMZ_SpinC_CornerMotion:
		dc.w	$0000,$FF00,$0000,$0000
		dc.w	$0100,$FF80,$0000,$0080
		dc.w	$0000,$0100,$0000,$0000
		dc.w	$FF00,$0080,$0000,$FF80
		dc.w	$FF00,$0080,$0000,$FF80
		dc.w	$0000,$FF00,$0000,$0000
		dc.w	$0100,$FF80,$0000,$0080
		dc.w	$0000,$0100,$0000,$0000

; ---------------------------------------------------------------------------
; MMZ - 223 signed X/Y byte pairs for the mirrored curve
; ---------------------------------------------------------------------------
MMZ_SpinC_Path:
		dc.b $00,$1A,$FF,$19,$FE,$19,$FD,$18,$FC,$18,$FB,$17,$FA,$17,$F9,$16
		dc.b $F8,$16,$F7,$15,$F6,$15,$F5,$14,$F4,$14,$F3,$13,$F2,$13,$F1,$12
		dc.b $F0,$12,$EF,$11,$EE,$11,$ED,$10,$EC,$10,$EB,$0F,$EA,$0F,$E9,$0E
		dc.b $E8,$0E,$E7,$0D,$E6,$0D,$E5,$0C,$E4,$0C,$E3,$0B,$E2,$0B,$E1,$0A
		dc.b $E0,$0A,$DF,$09,$DE,$09,$DD,$08,$DC,$08,$DB,$07,$DA,$07,$D9,$06
		dc.b $D8,$06,$D7,$05,$D6,$05,$D5,$04,$D4,$04,$D3,$03,$D2,$03,$D1,$02
		dc.b $D0,$02,$CF,$01,$CE,$01,$CD,$00,$CC,$00,$CB,$FF,$CA,$FF,$C9,$FE
		dc.b $C8,$FE,$C7,$FD,$C6,$FD,$C5,$FC,$C4,$FC,$C3,$FB,$C2,$FB,$C1,$FA
		dc.b $C0,$FA,$BF,$F9,$BE,$F9,$BD,$F8,$BC,$F8,$BB,$F7,$BA,$F7,$B9,$F6
		dc.b $B8,$F6,$B7,$F5,$B6,$F5,$B5,$F4,$B4,$F4,$B3,$F3,$B2,$F3,$B1,$F2
		dc.b $B0,$F2,$AF,$F1,$AE,$F1,$AD,$F0,$AC,$F0,$AB,$EF,$AA,$EF,$A9,$EE
		dc.b $A8,$EE,$A7,$ED,$A6,$ED,$A5,$EC,$A4,$EB,$A3,$EA,$A2,$E9,$A1,$E8
		dc.b $A0,$E7,$9F,$E6,$9E,$E5,$9D,$E4,$9D,$E3,$9C,$E2,$9C,$E1,$9C,$E0
		dc.b $9B,$DF,$9B,$DE,$9B,$DD,$9A,$DC,$9A,$DB,$9A,$DA,$9A,$D9,$9A,$D8
		dc.b $9A,$D7,$9A,$D6,$9A,$D5,$9A,$D4,$9A,$D3,$9B,$D2,$9B,$D1,$9B,$D0
		dc.b $9C,$CF,$9C,$CE,$9C,$CD,$9D,$CC,$9E,$CB,$9E,$CA,$9F,$C9,$A0,$C8
		dc.b $A1,$C7,$A2,$C6,$A3,$C5,$A4,$C4,$A5,$C4,$A6,$C3,$A7,$C3,$A8,$C3
		dc.b $A9,$C2,$AA,$C2,$AB,$C2,$AC,$C1,$AD,$C1,$AE,$C1,$AF,$C1,$B0,$C1
		dc.b $B1,$C1,$B2,$C1,$B3,$C1,$B4,$C1,$B5,$C1,$B6,$C1,$B7,$C1,$B8,$C2
		dc.b $B9,$C2,$BA,$C2,$BB,$C3,$BC,$C3,$BD,$C4,$BE,$C4,$BF,$C5,$C0,$C5
		dc.b $C1,$C6,$C2,$C6,$C3,$C7,$C4,$C7,$C5,$C8,$C6,$C8,$C7,$C9,$C8,$C9
		dc.b $C9,$CA,$CA,$CA,$CB,$CB,$CC,$CB,$CD,$CC,$CE,$CC,$CF,$CD,$D0,$CD
		dc.b $D1,$CE,$D2,$CE,$D3,$CF,$D4,$CF,$D5,$D0,$D6,$D0,$D7,$D1,$D8,$D1
		dc.b $D9,$D2,$DA,$D2,$DB,$D3,$DC,$D3,$DD,$D4,$DE,$D4,$DF,$D5,$E0,$D5
		dc.b $E1,$D6,$E2,$D6,$E3,$D7,$E4,$D7,$E5,$D8,$E6,$D8,$E7,$D9,$E8,$D9
		dc.b $E9,$DA,$EA,$DA,$EB,$DB,$EC,$DB,$ED,$DC,$EE,$DC,$EF,$DD,$F0,$DD
		dc.b $F1,$DE,$F2,$DE,$F3,$DF,$F4,$DF,$F5,$E0,$F6,$E0,$F7,$E1,$F8,$E1
		dc.b $F9,$E2,$FA,$E2,$FB,$E3,$FC,$E3,$FD,$E4,$FE,$E4,$FF,$E5
		even
MMZ_SpinC_Path_End:
; ===========================================================================
