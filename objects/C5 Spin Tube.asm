; CPZ spin tubes. Each rider keeps one 16-byte packet and its own direction.
; State 1 follows a local bend, 2 follows the absolute link between mouths,
; and 3 inhibits the entrance until the actor has cleared its rectangle.
tube_state	equ 0
tube_choice	equ 1
; Bytes 2-7 are the shared autopath timer and X/Y target.
tube_steps	equ 8
tube_stride	equ 10
tube_cursor	equ 12
tube_width	equ objoff_2E

CPZTube:
		move.w	obSubtype(a0),d0
		andi.w	#3,d0
		add.w	d0,d0
		move.w	.widths(pc,d0.w),tube_width(a0)
		move.l	#CPZTube_Run,code(a0)
		bra.s	CPZTube_Run
.widths:	dc.w $A0,$100,$120,$A0

CPZTube_Run:
		lea	(v_player).w,a1
		lea	objoff_30(a0),a3
		bsr.s	.actor
		lea	(v_player2).w,a1
		lea	objoff_40(a0),a3
		bsr.s	.actor
		tst.b	objoff_30(a0)
		bne.s	.return
		tst.b	objoff_40(a0)
		bne.s	.return
		jmp	(MarkObjGone2).l
.cancel:
		clr.b	tube_state(a3)
.return:
		rts
.actor:
		tst.l	code(a1)
		beq.s	.cancel
		cmpi.b	#6,obRoutine(a1)
		bhs.s	.cancel
		tst.b	tube_state(a3)
		beq.s	.wait
		cmpi.b	#3,tube_state(a3)
		beq.s	.wait
		cmpi.b	#$81,obControl(a1)
		bne.s	.cancel
		bra.w	.travel
.wait:
		move.w	obX(a1),d0
		sub.w	obX(a0),d0
		cmp.w	tube_width(a0),d0
		bhs.s	.cancel
		move.w	obY(a1),d1
		sub.w	obY(a0),d1
		cmpi.w	#$80,d1
		bhs.s	.cancel
		tst.b	tube_state(a3)
		bne.s	.return
		tst.b	obControl(a1)
		bne.s	.return
		tst.w	(Debug_placement_mode).w
		bne.s	.return
		moveq	#0,d3
		cmpi.w	#$A0,tube_width(a0)
		beq.s	.select
		moveq	#8,d3
		cmpi.w	#$120,tube_width(a0)
		beq.s	.select
		moveq	#4,d3
		neg.w	d0
		addi.w	#$100,d0
.select:
		cmpi.w	#$80,d0
		blo.s	.side
		move.w	obSubtype(a0),d0
		lsr.w	#2,d0
		andi.w	#$F,d0
		moveq	#0,d2
		move.b	.fork(pc,d0.w),d2
		cmpi.b	#2,d2
		bne.s	.enter
		moveq	#1,d2
		and.b	(v_timesec).w,d2
		bra.s	.enter
.fork:		dc.b 2,2,2,2,2,2,2,2,2,2,0,2,0,1,2,1
.side:
		moveq	#2,d2
		cmpi.w	#$40,d1
		bhs.s	.enter
		moveq	#3,d2
.enter:
		move.b	d2,tube_choice(a3)
		add.w	d3,d2
		lea	CPZTube_Entries(pc),a2
		move.w	#4,tube_stride(a3)
		move.b	#1,tube_state(a3)
		move.b	#2,obRoutine(a1)
		move.b	#$81,obControl(a1)
		move.b	#AniIDSonAni_Roll,obAnim(a1)
		move.w	#$800,obInertia(a1)
		bclr	#status.player.pushing,obStatus(a1)
		bclr	#status.player.on_object,obStatus(a1)
		bset	#status.player.in_air,obStatus(a1)
		clr.b	jumping(a1)
		clr.b	spindash_flag(a1)
		clr.b	tails_flight_flag(a1)
		bclr	#7,obGfx(a1)
.begin:
		add.w	d2,d2
		adda.w	(a2,d2.w),a2
		move.w	(a2)+,tube_steps(a3)
		tst.w	tube_stride(a3)
		bpl.s	.first
		move.w	tube_steps(a3),d0
		lsl.w	#2,d0
		adda.w	d0,a2
.first:
		move.l	a2,tube_cursor(a3)
		bsr.w	.point
		move.w	autopath_target_x(a3),obX(a1)
		move.w	autopath_target_y(a3),obY(a1)
		bsr.w	.next
		move.w	#SndID_Roll,d0
		jmp	(PlaySound_Special).l

.travel:
		subq.b	#1,autopath_time(a3)
		bmi.s	.snap
		move.w	obVelX(a1),d0
		ext.l	d0
		asl.l	#8,d0
		add.l	d0,obX(a1)
		move.w	obVelY(a1),d0
		ext.l	d0
		asl.l	#8,d0
		add.l	d0,obY(a1)
		rts
.snap:
		move.w	autopath_target_x(a3),obX(a1)
		move.w	autopath_target_y(a3),obY(a1)
		subq.w	#1,tube_steps(a3)
		bne.w	.next
		cmpi.b	#1,tube_state(a3)
		bne.s	.exit
		move.w	obSubtype(a0),d0
		andi.w	#$3C,d0
		add.b	tube_choice(a3),d0
		moveq	#0,d2
		move.b	.links(pc,d0.w),d2
		beq.s	.exit
		bpl.s	.forward
		neg.b	d2
		move.w	#-4,tube_stride(a3)
.forward:
		move.b	#2,tube_state(a3)
		lea	CPZTube_Links(pc),a2
		bra.w	.begin
.links:
		dc.b 2,1,0,0,-1,3,0,0,4,-2,0,0,-3,-4,0,0
		dc.b -5,-5,0,0,7,6,0,0,-7,-6,0,0,8,9,0,0
		dc.b -8,-9,0,0,11,10,0,0,12,0,0,0,-11,-10,0,0
		dc.b -12,0,0,0,0,13,0,0,-13,14,0,0,0,-14,0,0
.exit:
		andi.w	#$7FF,obY(a1)
		clr.b	obControl(a1)
		move.b	#3,tube_state(a3)
		move.w	#SndID_SpindashRelease,d0
		jmp	(PlaySound_Special).l
.next:
		bsr.s	.point
		move.w	#$800,d2
		jmp	(AutoTunnel_CalcSpeed).l
.point:
		movea.l	tube_cursor(a3),a2
		move.w	(a2),d0
		move.w	2(a2),d1
		adda.w	tube_stride(a3),a2
		move.l	a2,tube_cursor(a3)
		cmpi.b	#1,tube_state(a3)
		bne.s	.absolute
		add.w	obX(a0),d0
		add.w	obY(a0),d1
.absolute:
		move.w	d0,autopath_target_x(a3)
		move.w	d1,autopath_target_y(a3)
		rts

; Word offsets relative to the bank. Each record begins with the number of
; legs followed by (legs+1) signed X,Y word pairs. Link zero aliases link 1.
CPZTube_Entries:	binclude "misc/CPZ Tube Entry.bin"
CPZTube_Links:		binclude "misc/CPZ Tube Link.bin"
		even
