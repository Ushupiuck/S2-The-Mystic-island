; ===========================================================================
; Shared S1 pilot and exhaust. Callers validate a1's parent before following.
; Offsets belong to the child, so hulls keep their own nozzle/cockpit anchors.
; a0 = parent, a1 = new face child. Placement bit 0 selects EggRobo.
; Cache source/script pointers in the existing child SST, so normal drawing
; needs no character dispatch. Independent RAM banks survive all queued DMAs.
; ===========================================================================
BossFace_Init:
		pea	(a2)
		moveq	#1,d0
		and.b	obSubtype+1(a0),d0
		move.w	d0,obSubtype(a1)
		lea	BossFace_Assets(pc),a2
		beq.s	.assets
		lea	12(a2),a2
.assets:
		move.l	(a2)+,BossFace_Source(a1)
		move.l	(a2)+,BossFace_Animation(a1)
		st	BossFace_LoadedFrame(a1)
		btst	d0,(BossFace_ArtReady).l
		bne.s	.return
		movem.l	a0-a1,-(sp)
		movea.l	(a2),a0
		movea.l	BossFace_Source(a1),a1
		jsr	(KosPlusDec).l
		movea.l	(sp)+,a0
		movea.l	(sp)+,a1
		bset	d0,(BossFace_ArtReady).l
.return:
		movea.l	(sp)+,a2
		rts
; ===========================================================================
BossFace_Assets:
		dc.l Art_EggmanFace,Ani_EggmanFace,Kospm_EggmanFace+2
		dc.l Art_EggRoboHead,Ani_EggRoboHead,Kospm_EggRoboHead+2
; ===========================================================================

BossFace_Display:
		bsr.w	BossChild_Follow
		move.b	BossFace_DesiredFrame(a0),obFrame(a0)
		movea.l	BossFace_Animation(a0),a1
		jsr	(AnimateSprite).l
BossFace_Draw:
		moveq	#0,d0
		move.b	obFrame(a0),d0
		move.b	d0,BossFace_DesiredFrame(a0)
		lea	DPLC_BossHeads(pc),a2
		lea	BossFace_LoadedFrame(a0),a3
		move.w	#ArtTile_EggmanFace*tile_size,d4
		move.l	BossFace_Source(a0),d6
		jsr	(Load_DynamicPLC).l
		bcc.s	BossChild_Draw
		; Keep the complete previous pose when the queue cannot accept all
		; runs. DisplaySprite queues an SST pointer, so the displayed frame
		; must remain valid until Render_Sprites consumes that pointer.
		move.b	BossFace_LoadedFrame(a0),d0
		bmi.s	BossChild_Follow.return
		move.b	d0,obFrame(a0)
BossChild_Draw:
		move.b	obStatus(a0),d0
		andi.b	#3,d0
		andi.b	#$FC,obRender(a0)
		or.b	d0,obRender(a0)
		jmp	(DisplaySprite).l
; ---------------------------------------------------------------------------

BossExhaust_Display:
		bsr.s	BossChild_Follow
		lea	Ani_BossExhaust(pc),a1
BossChild_Animate:
		jsr	(AnimateSprite).l
		move.b	obStatus(a0),d0
		andi.b	#3,d0
		andi.b	#$FC,obRender(a0)
		or.b	d0,obRender(a0)
		jmp	(DisplaySprite).l
; ---------------------------------------------------------------------------

BossChild_Follow:
		move.w	BossChild_OffsetX(a0),d0
		btst	#status.npc.x_flip,obStatus(a1)
		beq.s	.x_ready
		neg.w	d0
.x_ready:
		add.w	obX(a1),d0
		move.w	d0,obX(a0)
		move.w	BossChild_OffsetY(a0),d0
		add.w	obY(a1),d0
		move.w	d0,obY(a0)
		move.b	obStatus(a1),obStatus(a0)
.return:	rts
; ===========================================================================

Ani_Eggman:	dc.w .body-Ani_Eggman
.body:		dc.b $F,0,afEnd
		even
Ani_EggmanFace:
		dc.w .normal-Ani_EggmanFace
		dc.w .laugh-Ani_EggmanFace
		dc.w .hurt-Ani_EggmanFace
		dc.w .panic-Ani_EggmanFace
		dc.w .burnt-Ani_EggmanFace
.normal:	dc.b 5,0,1,afEnd
.laugh:		dc.b 4,2,3,afEnd
.hurt:		dc.b $1F,4,0,afEnd
.panic:		dc.b 3,5,0,afEnd
.burnt:		dc.b $F,6,afEnd
		even
; S3&K provides idle, hurt and defeated EggRobo poses. Laugh shares idle;
; the defeated head remains broken through escape. Expression IDs stay shared.
Ani_EggRoboHead:
		dc.w .normal-Ani_EggRoboHead
		dc.w .normal-Ani_EggRoboHead
		dc.w .hurt-Ani_EggRoboHead
		dc.w .defeated-Ani_EggRoboHead
		dc.w .defeated-Ani_EggRoboHead
.normal:	dc.b $F,7,8,afEnd
.hurt:		dc.b $1F,9,afEnd
.defeated:	dc.b $F,10,afEnd
		even
Ani_BossExhaust:
		dc.w .off-Ani_BossExhaust
		dc.w .cruise-Ani_BossExhaust
		dc.w .escape-Ani_BossExhaust
.off:		dc.b $F,4,afEnd
.cruise:	dc.b 3,0,1,afEnd
.escape:	dc.b 2,1,0,2,3,2,3,1,0,afBack,2
		even
		include "mappings/spriteDPLC/Boss heads.asm"
		include "mappings/sprite/GHZ Boss Cockpit.asm"
		include "mappings/sprite/EHZ Boss Cockpit.asm"
		include "mappings/sprite/Boss exhaust.asm"

; GHZ vehicle body; pilot and exhaust use their shared mapping families.
Map_Eggman:
	dc.w Map_Eggman_Frame0-Map_Eggman
Map_Eggman_Frame0:	dc.w 6
	dc.b -20,$01
	dc.w $0000,-28
	dc.b -20,$05
	dc.w $0002,12
	dc.b -4,$0E
	dc.w $2006,-28
	dc.b -4,$0E
	dc.w $2012,4
	dc.b 20,$0C
	dc.w $201E,-20
	dc.b 20,$00
	dc.w $2022,12
	even
Map_BossItems:	dc.w word_19458-Map_BossItems
		dc.w word_19462-Map_BossItems
		dc.w word_19474-Map_BossItems
		dc.w word_1947E-Map_BossItems
		dc.w word_19488-Map_BossItems
		dc.w word_19492-Map_BossItems
		dc.w word_194B4-Map_BossItems
		dc.w word_194C6-Map_BossItems
word_19458:	dc.w 1
		dc.w $F805, 0, $FFF8
word_19462:	dc.w 2
		dc.w $FC04, 4, $FFF8
		dc.w $F805, 0, $FFF8
word_19474:	dc.w 1
		dc.w $FC00, 6, $FFFC
word_1947E:	dc.w 1
		dc.w $1409, 7, $FFF4
word_19488:	dc.w 1
		dc.w $1405, $D, $FFF8
word_19492:	dc.w 4
		dc.w $F004, $11, $FFF8
		dc.w $F801, $13, $FFF8
		dc.w $F801, $813, 0
		dc.w  $804, $15, $FFF8
word_194B4:	dc.w 2
		dc.w	 5, $17, 0
		dc.w	 0, $1B, $10
word_194C6:	dc.w 2
		dc.w $1804, $201C, 0	; yellow claws use palette line 2
		dc.w	$B, $201E, $10

; ---------------------------------------------------------------------------
