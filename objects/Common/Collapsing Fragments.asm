; ---------------------------------------------------------------------------
; Shared across objects $1A and $1B.
; Expects time remaining in objoff_3C
; ---------------------------------------------------------------------------
Ledge_Fragment:
		lea	byte_8EF2(pc),a4
		cmpi.b	#id_HPZ,(Current_Zone).w
		bne.s	+
		lea	byte_8F0B(pc),a4
+		addq.b	#2,obFrame(a0)

CollapseToPieces:
		moveq	#0,d0
		move.b	obFrame(a0),d0
		add.w	d0,d0
		movea.l	obMap(a0),a3
		adda.w	(a3,d0.w),a3
		move.w	(a3)+,d1
		subq.w	#1,d1
		bset	#5,obRender(a0)
		move.l	code(a0),d4
		move.b	obRender(a0),d5
		movea.l	a0,a1
		bra.s	+
; ---------------------------------------------------------------------------
.loop		jsr	(FindFreeObj).l
		bne.s	+++
		addq.w	#6,a3		; S3&K sprite-piece stride

+		move.b	#4,obRoutine(a1)
		bsr.s	CollapsePiece_Init
		move.b	(a4)+,objoff_3C(a1)
		cmpa.l	a0,a1
		bhs.s	+
		bsr.w	DisplaySprite2
+		dbf	d1,.loop

+		bsr.w	DisplaySprite
		move.w	#SndID_Smash,d0
		jmp	(PlaySound_Special).l
; ---------------------------------------------------------------------------
; a0: intact body, a1: destination, a3: single piece mapping.
; d4: piece update, d5.b: render flags.
CollapsePiece_Init:
		move.l	d4,code(a1)
		move.l	a3,obMap(a1)
		move.b	height_pixels(a0),height_pixels(a1)
		move.b	d5,obRender(a1)
		move.w	obX(a0),obX(a1)
		move.w	obY(a0),obY(a1)
		move.w	obGfx(a0),obGfx(a1)
		move.w	obPriority(a0),obPriority(a1)
		move.b	obActWid(a0),obActWid(a1)
		move.b	obHeight(a0),obHeight(a1)
		rts

byte_8EF2:	dc.b $1C,$18,$14,$10
		dc.b $1A,$16,$12, $E
		dc.b  $A,  6,$18,$14
		dc.b $10, $C,  8,  4
		dc.b $16,$12, $E, $A
		dc.b   6,  2,$14,$10
		dc.b  $C,  0
byte_8F0B:	dc.b $18,$1C,$20,$1E
		dc.b $1A,$16,  6, $E
		dc.b $14,$12, $A,  2
FloorPieceDelaysForward:	dc.b $1E,$16, $E,  6
		dc.b $1A,$12, $A,  2
FloorPieceDelaysReverse:	dc.b $16,$1E,$1A,$12
		dc.b   6, $E, $A,  2
		even
; ---------------------------------------------------------------------------
Obj1A_Conf:	binclude	"misc/GHZ Collapsing Ledge Heightmap.bin"
		even
Obj1A_Conf_HPZ:
		dc.b $10,$10,$10,$10
		dc.b $10,$10,$10,$10
		dc.b $10,$10,$10,$10
		dc.b $10,$10,$10,$10
		dc.b $10,$10,$10,$10
		dc.b $10,$10,$10,$10
		dc.b $10,$10,$10,$10
		dc.b $10,$10,$10,$10
		dc.b $10,$10,$10,$10
		dc.b $10,$10,$10,$10
		dc.b $10,$10,$10,$10
		dc.b $10,$10,$10,$10
		even
; ---------------------------------------------------------------------------
