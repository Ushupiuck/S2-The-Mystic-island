; Original S3&K sphere perspective renderer, adapted to Mystic Island's SAT.
; The original projected records are stored as ROM-relative frame data.
BSph_word_98B0:
		dc.w    $18
		dc.w      6
		dc.w      1
		dc.w    $1F
		dc.w  $FFFF
		dc.w    $1F
		dc.w      0
		dc.w      0
		dc.w      8
		dc.w      6
		dc.w  $FFFF
		dc.w    $1F
		dc.w  $FFFF
		dc.w    $1F
		dc.w      0
		dc.w      0
		dc.w      8
		dc.w    $1A
		dc.w  $FFFF
		dc.w    $1F
		dc.w      1
		dc.w    $1F
		dc.w      0
		dc.w      0
		dc.w    $18
		dc.w    $1A
		dc.w      1
		dc.w    $1F
		dc.w      1
		dc.w    $1F
		dc.w      0
		dc.w      0

; =============== S U B R O U T I N E =======================================


BlueSpheres_DrawBoard:
		move.b	(BSph_State+BSph_Angle).l,d0
		andi.w	#$C0,d0
		lsr.w	#2,d0
		lea	BSph_word_98B0(pc,d0.w),a5
		moveq	#0,d1
		move.b	(BSph_State+BSph_X).l,d1
		move.w	(BSph_State+BSph_X).l,d0
		addi.w	#$100,d0
		move.w	(BSph_State+BSph_Y).l,d2
		andi.w	#$100,d2
		add.w	d2,d0
		btst	#6,(BSph_State+BSph_Angle).l
		bne.w	BSph_loc_9930
		move.b	(BSph_State+BSph_Y).l,d1
		move.w	(BSph_State+BSph_Y).l,d0
		move.w	(BSph_State+BSph_X).l,d2
		andi.w	#$100,d2
		add.w	d2,d0

BSph_loc_9930:
		tst.b	(BSph_State+BSph_Angle).l
		bmi.w	BSph_loc_9946
		neg.w	d0
		addi.w	#$1F,d0
		move.w	d0,d2
		andi.w	#$E0,d2
		beq.w	BSph_loc_9946
		addq.b	#1,d1

BSph_loc_9946:
		andi.w	#$1E0,d0
		lsr.w	#5,d0
		move.w	d0,(BSph_State+BSph_AnimFrame).l
		move.b	d0,(BSph_State+BSph_PaletteFrame).l
		move.b	(BSph_State+BSph_Angle).l,d0
		andi.w	#$38,d0
		beq.w	BSph_loc_9968
		lsr.w	#3,d0
		addi.w	#$F,d0
		move.w	d0,(BSph_State+BSph_AnimFrame).l

BSph_loc_9968:
		lea	(BSph_Draw_SSSprite_Normal).l,a0
		tst.w	(BSph_State+BSph_ClearTimer).l
		beq.w	BSph_loc_997A
		lea	(BSph_Draw_SSSprite_FlyAway).l,a0

BSph_loc_997A:
		btst	#6,(BSph_State+BSph_Angle).l
		bne.w	BSph_loc_9A3C
		move.w	2(a5),d5
		add.w	d1,d5
		and.w	$A(a5),d5
		move.w	(BSph_State+BSph_AnimFrame).l,d0
		add.w	d0,d0
		add.w	d0,d0
		lea	(BlueSpheres_PerspectiveIndex).l,a1
		movea.l	(a1,d0.w),a1
		lea	(BSph_State+BSph_Board).l,a2
		lea	(BSph_State+BSph_ExtraSprites).l,a4
		lea	(Sprite_Table).w,a6
		moveq	#$50-1,d7
		moveq	#0,d6
		move.b	(v_spritecount).w,d6
		sub.b	d6,d7
		lsl.w	#3,d6
		adda.w	d6,a6
		moveq	#$10-1,d2

BSph_loc_99BC:
		move.w	(a5),d4
		moveq	#0,d0
		move.b	(BSph_State+BSph_X).l,d0
		add.w	d0,d4
		and.w	6(a5),d4
		moveq	#$F-1,d3

BSph_loc_99CC:
		move.w	d5,d0
		lsl.w	#5,d0
		or.b	d4,d0
		move.b	(a2,d0.w),d0
		beq.w	BSph_loc_9A20
		move.w	(a1),d1
		andi.w	#$7C,d1
		beq.w	BSph_loc_9A20
		lsr.w	#2,d1
		subq.w	#6,d1
		cmpi.w	#$10,d1
		bhs.w	BSph_loc_9A20
		add.w	d1,d1
		andi.w	#$FF,d0
		lsl.w	#3,d0
		movea.l	(a4,d0.w),a3
		move.w	4(a4,d0.w),d6
		cmpi.w	#$54,(a1)
		blo.w	BSph_loc_9A04
		andi.w	#$7FFF,d6

BSph_loc_9A04:
		move.w	6(a4,d0.w),d0
		add.w	d0,d0
		bcc.w	BSph_loc_9A0E
		moveq	#0,d1

BSph_loc_9A0E:
		add.w	d0,d1
		adda.w	(a3,d1.w),a3
		move.w	(a3)+,d1
		subq.w	#1,d1
		bmi.w	BSph_loc_9A20
		jsr	(a0)
		tst.w	d7
		bmi.w	BSph_locret_9A3A

BSph_loc_9A20:
		addq.w	#6,a1
		add.w	4(a5),d4
		and.w	6(a5),d4
		dbf	d3,BSph_loc_99CC
		add.w	8(a5),d5
		and.w	$A(a5),d5
		dbf	d2,BSph_loc_99BC

BSph_locret_9A3A:
		rts
; ---------------------------------------------------------------------------

BSph_loc_9A3C:
		move.w	2(a5),d5
		add.w	d1,d5
		and.w	$A(a5),d5
		move.w	(BSph_State+BSph_AnimFrame).l,d0
		add.w	d0,d0
		add.w	d0,d0
		lea	(BlueSpheres_PerspectiveIndex).l,a1
		movea.l	(a1,d0.w),a1
		lea	(BSph_State+BSph_Board).l,a2
		lea	(BSph_State+BSph_ExtraSprites).l,a4
		lea	(Sprite_Table).w,a6
		moveq	#$50-1,d7
		moveq	#0,d6
		move.b	(v_spritecount).w,d6
		sub.b	d6,d7
		lsl.w	#3,d6
		adda.w	d6,a6
		moveq	#$10-1,d2

BSph_loc_9A74:
		move.w	(a5),d4
		moveq	#0,d0
		move.b	(BSph_State+BSph_Y).l,d0
		add.w	d0,d4
		and.w	6(a5),d4
		moveq	#$F-1,d3

BSph_loc_9A84:
		move.w	d4,d0
		lsl.w	#5,d0
		or.b	d5,d0
		move.b	(a2,d0.w),d0
		beq.w	BSph_loc_9AD8
		move.w	(a1),d1
		andi.w	#$7C,d1
		beq.w	BSph_loc_9AD8
		lsr.w	#2,d1
		subq.w	#6,d1
		cmpi.w	#$10,d1
		bhs.w	BSph_loc_9AD8
		add.w	d1,d1
		andi.w	#$FF,d0
		lsl.w	#3,d0
		movea.l	(a4,d0.w),a3
		move.w	4(a4,d0.w),d6
		cmpi.w	#$54,(a1)
		blo.w	BSph_loc_9ABC
		andi.w	#$7FFF,d6

BSph_loc_9ABC:
		move.w	6(a4,d0.w),d0
		add.w	d0,d0
		bcc.w	BSph_loc_9AC6
		moveq	#0,d1

BSph_loc_9AC6:
		add.w	d0,d1
		adda.w	(a3,d1.w),a3
		move.w	(a3)+,d1
		subq.w	#1,d1
		bmi.w	BSph_loc_9AD8
		jsr	(a0)
		tst.w	d7
		bmi.w	BSph_locret_9AF2

BSph_loc_9AD8:
		addq.w	#6,a1
		add.w	4(a5),d4
		and.w	6(a5),d4
		dbf	d3,BSph_loc_9A84
		add.w	8(a5),d5
		and.w	$A(a5),d5
		dbf	d2,BSph_loc_9A74

BSph_locret_9AF2:
		rts
; End of function BlueSpheres_DrawBoard

; ---------------------------------------------------------------------------

BSph_Draw_SSSprite_Normal:
		move.b	(a3)+,d0
		ext.w	d0
		add.w	4(a1),d0
		move.w	d0,(a6)+
		move.b	(a3)+,(a6)+
		addq.w	#1,a6
		move.w	(a3)+,d0
		add.w	d6,d0
		move.w	d0,(a6)+
		move.w	(a3)+,d0
		add.w	2(a1),d0
		andi.w	#$1FF,d0
		bne.s	+
		moveq	#1,d0
+		move.w	d0,(a6)+
		subq.w	#1,d7
		dbmi	d1,BSph_Draw_SSSprite_Normal
		rts
; ---------------------------------------------------------------------------

BSph_Draw_SSSprite_FlyAway:
		move.b	(a3)+,d0
		ext.w	d0
		add.w	4(a1),d0
		sub.w	(BSph_State+BSph_ClearTimer).l,d0
		move.w	d0,(a6)+
		move.b	(a3)+,(a6)+
		addq.w	#1,a6
		move.w	(a3)+,d0
		add.w	d6,d0
		move.w	d0,(a6)+
		move.w	(a3)+,d0
		add.w	2(a1),d0
		move.w	d1,-(sp)
		subi.w	#$120,d0
		move.w	(BSph_State+BSph_ClearTimer).l,d1
		addi.w	#$100,d1
		muls.w	d1,d0
		asr.l	#8,d0
		addi.w	#$120,d0
		cmpi.w	#$1D0,d0
		blo.w	BSph_loc_9B56
		move.w	#1,d0

BSph_loc_9B56:
		move.w	(sp)+,d1
		andi.w	#$1FF,d0
		bne.s	+
		moveq	#1,d0
+		move.w	d0,(a6)+
		subq.w	#1,d7
		dbmi	d1,BSph_Draw_SSSprite_FlyAway
		rts
		even
BlueSpheres_PerspectiveIndex:
		dc.l BlueSpheres_PerspectiveFrames+$0
		dc.l BlueSpheres_PerspectiveFrames+$5A0
		dc.l BlueSpheres_PerspectiveFrames+$B40
		dc.l BlueSpheres_PerspectiveFrames+$10E0
		dc.l BlueSpheres_PerspectiveFrames+$1680
		dc.l BlueSpheres_PerspectiveFrames+$1C20
		dc.l BlueSpheres_PerspectiveFrames+$21C0
		dc.l BlueSpheres_PerspectiveFrames+$2760
		dc.l BlueSpheres_PerspectiveFrames+$0
		dc.l BlueSpheres_PerspectiveFrames+$5A0
		dc.l BlueSpheres_PerspectiveFrames+$B40
		dc.l BlueSpheres_PerspectiveFrames+$10E0
		dc.l BlueSpheres_PerspectiveFrames+$1680
		dc.l BlueSpheres_PerspectiveFrames+$1C20
		dc.l BlueSpheres_PerspectiveFrames+$21C0
		dc.l BlueSpheres_PerspectiveFrames+$2760
		dc.l BlueSpheres_PerspectiveFrames+$2D00
		dc.l BlueSpheres_PerspectiveFrames+$32A0
		dc.l BlueSpheres_PerspectiveFrames+$3840
		dc.l BlueSpheres_PerspectiveFrames+$3DE0
		dc.l BlueSpheres_PerspectiveFrames+$4380
		dc.l BlueSpheres_PerspectiveFrames+$4920
		dc.l BlueSpheres_PerspectiveFrames+$4EC0
