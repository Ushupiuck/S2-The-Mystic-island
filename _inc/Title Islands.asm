; ---------------------------------------------------------------------------
; Append the front islands behind existing title sprites. Screen-space
; positions wrap every 512 px. Cull each piece before spending a SAT entry
; (off-screen sprites can still consume scanline slots on real hardware).
; No object allocation or duplicate rendering pipeline for the scenery.
; ---------------------------------------------------------------------------
TitleIslands_Append:
		tst.b	(v_titlesonic+TitleIntro_Complete).w
		beq.w	.return	; invisible during the intro: spend no SAT slots
		moveq	#0,d3
		move.b	(v_spritecount).w,d3
		cmpi.w	#Sprite_Table_Max,d3
		bhs.w	.return
		lea	(Sprite_Table).w,a2
		move.w	d3,d1
		lsl.w	#3,d1
		adda.w	d1,a2
		move.w	(Camera_RAM).w,d0
		lea	TitleIsland_Pieces(pc),a1
		moveq	#TitleIsland_PieceCount-1,d4
.loop:
		move.w	(a1),d1
		sub.w	d0,d1
		andi.w	#$1FF,d1
		cmpi.w	#320,d1
		blo.s	.visible
		move.w	d1,d2
		add.w	8(a1),d2
		cmpi.w	#512,d2
		bls.s	.next
.visible:
		addi.w	#128,d1
		andi.w	#$1FF,d1
		move.w	2(a1),(a2)+
		move.w	4(a1),d5
		addq.w	#1,d3
		or.w	d3,d5
		move.w	d5,(a2)+
		move.w	6(a1),(a2)+
		move.w	d1,(a2)+
		cmpi.w	#Sprite_Table_Max,d3
		bhs.s	.full
.next:
		lea	10(a1),a1
		dbf	d4,.loop
		clr.l	(a2)
		bra.s	.done
.full:
		clr.b	-5(a2)
.done:
		move.b	d3,(v_spritecount).w
.return:
		rts
		include "mappings/sprite/Title Islands.asm"
