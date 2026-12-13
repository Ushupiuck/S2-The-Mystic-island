; ---------------------------------------------------------------------------
; Object 91 - Sonic 2 Final title introduction, adapted from Obj0E.
; Direct code children, original movement/timing and sprite-mask behavior.
; Source: sonicretro/s2disasm, s2.asm / mappings/sprite/obj0E.asm.
; All screen Y positions are adjusted for the raised emblem.
; ---------------------------------------------------------------------------
; Routine 0 initializes each sprite. The motion and animation steps share
; the remaining even indices, so afRoutine can advance directly to the next step.
TitleIntro_Counter equ objoff_30
TitleIntro_Frame equ objoff_34
TitleIntro_Path equ objoff_36
TitleIntro_Complete equ objoff_38
TitleIntro_Music equ objoff_39

TitleSonicTails:
		tst.b	obRoutine(a0)
		bne.s	.main
		bsr.w	TitleIntro_InitSprite
		move.w	#$200,obPriority(a0)
		move.w	#$5,obFrame(a0)
		move.w	#$110,obScreenX(a0)
		move.w	#$D0,obScreenY(a0)
		move.l	#TitleIntro_FlashingStar,(v_titleflashstar).w
		move.w	#SndID_Sparkle,d0
		bra.w	TitleIntro_PlaySound
.main:
		addq.w	#1,TitleIntro_Frame(a0)
		tst.b	TitleIntro_Complete(a0)
		bne.s	.dispatch
		move.b	(v_jpadpress1).w,d0
		or.b	(v_jpadpress2).w,d0
		btst	#bitStart,d0
		bne.w	TitleIntro_Skip
.dispatch:
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	.index-2(pc,d0.w),d1
		jmp	.index(pc,d1.w)
.index:
		dc.w TitleIntro_FadeIn-.index
		dc.w TitleIntro_SonicReveal-.index
		dc.w TitleIntro_SonicMove-.index
		dc.w TitleIntro_Animate-.index
		dc.w TitleIntro_SonicFinish-.index
		dc.w TitleIntro_SpawnTails-.index
		dc.w TitleIntro_FlashBackground-.index
		dc.w TitleIntro_SpawnFalling-.index
		dc.w TitleIntro_Display-.index	; falling star animates its frames, not shared ribbon colours

TitleIntro_FadeIn:
		cmpi.w	#56,TitleIntro_Frame(a0)
		blo.s	.return
		addq.b	#2,obRoutine(a0)
		jsr	(TitlePalette_StartEmblem).l
		bra.w	TitleIntro_StartMusic
.return:
		rts

TitleIntro_SonicReveal:
		cmpi.w	#128,TitleIntro_Frame(a0)
		blo.s	.return
		addq.b	#2,obRoutine(a0)
		jsr	(TitlePalette_Reveal).l
		bsr.w	TitleIntro_RevealCopyright
		move.l	#TitleIntro_Mask,(v_titlemask).w
.return:
		rts

TitleIntro_SonicMove:
		lea	TitleIntro_SonicPath(pc),a1
		moveq	#32,d2
		bra.w	TitleIntro_Move

TitleIntro_SonicFinish:
		addq.b	#2,obRoutine(a0)
		move.w	#$D,obFrame(a0)
		move.l	#TitleIntro_SonicHand,(v_titlesonichand).w
		bra.w	TitleIntro_Display

TitleIntro_SpawnTails:
		cmpi.w	#192,TitleIntro_Frame(a0)
		blo.w	TitleIntro_Display
		addq.b	#2,obRoutine(a0)
		move.l	#TitleIntro_Tails,(v_titletails).w
		bra.w	TitleIntro_Display

TitleIntro_FlashBackground:
		cmpi.w	#288,TitleIntro_Frame(a0)
		blo.w	TitleIntro_Display
		addq.b	#2,obRoutine(a0)
		st	TitleIntro_Complete(a0)
		clr.w	TitleIntro_Path(a0)
		jsr	(TitlePalette_Flash).l
		move.l	#PressStartButton,(v_pressstart).w
		bra.w	TitleIntro_Display

TitleIntro_SpawnFalling:
		move.w	#464,d0
		btst	#6,(v_megadrive).w
		beq.s	.check
		move.w	#400,d0
.check:
		cmp.w	TitleIntro_Frame(a0),d0
		bhi.w	TitleIntro_Display
		addq.b	#2,obRoutine(a0)
		move.l	#TitleIntro_FallingStar,(v_titlefallstar).w
		lea	(v_titlemask).w,a1
		jsr	(DeleteObject2).l
		bra.w	TitleIntro_Display

TitleIntro_Tails:
		tst.b	obRoutine(a0)
		bne.s	.main
		bsr.w	TitleIntro_InitSprite
		move.w	#$180,obPriority(a0)
		move.w	#$D8,obScreenX(a0)
		move.w	#$C8,obScreenY(a0)
		move.b	#1,obAnim(a0)
		rts
.main:
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	.index-2(pc,d0.w),d1
		jmp	.index(pc,d1.w)
.index:
		dc.w .move-.index,TitleIntro_Animate-.index,.finish-.index,TitleIntro_Display-.index
.move:
		lea	TitleIntro_TailsPath(pc),a1
		moveq	#28,d2
		bra.w	TitleIntro_Move
.finish:
		addq.b	#2,obRoutine(a0)
		move.l	#TitleIntro_TailsHand,(v_titletailshand).w
		bra.w	TitleIntro_Display

TitleIntro_SonicHand:
		tst.b	obRoutine(a0)
		bne.s	.main
		bsr.w	TitleIntro_InitSprite
		move.w	#$8,obFrame(a0)
		move.w	#$100,obPriority(a0)
		move.w	#$145,obScreenX(a0)
		move.w	#$AF,obScreenY(a0)
		bra.w	TitleIntro_Display
.main:
		cmpi.b	#2,obRoutine(a0)
		bne.w	TitleIntro_Display
		lea	TitleIntro_SonicHandPath(pc),a1
		moveq	#12,d2
		bra.w	TitleIntro_Move

TitleIntro_TailsHand:
		tst.b	obRoutine(a0)
		bne.s	.main
		bsr.w	TitleIntro_InitSprite
		move.w	#$E,obFrame(a0)
		move.w	#$100,obPriority(a0)
		move.w	#$10F,obScreenX(a0)
		move.w	#$C5,obScreenY(a0)
		bra.w	TitleIntro_Display
.main:
		cmpi.b	#2,obRoutine(a0)
		bne.w	TitleIntro_Display
		lea	TitleIntro_TailsHandPath(pc),a1
		moveq	#8,d2
		bra.w	TitleIntro_Move

TitleIntro_FlashingStar:
		tst.b	obRoutine(a0)
		bne.s	.main
		bsr.w	TitleIntro_InitSprite
		ori.w	#$8000,obGfx(a0)
		move.w	#$80,obPriority(a0)
		move.w	#$100,obScreenX(a0)
		move.w	#$98,obScreenY(a0)
		move.w	#$9,obFrame(a0)
		move.b	#2,obAnim(a0)
		move.w	#4,TitleIntro_Counter(a0)
		rts
.main:
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	.index-2(pc,d0.w),d1
		jmp	.index(pc,d1.w)
.index:
		dc.w TitleIntro_Animate-.index,.wait-.index,.next-.index
.wait:
		subq.w	#1,TitleIntro_Counter(a0)
		bpl.s	.return
		addq.b	#2,obRoutine(a0)
.return:
		rts
.next:
		move.b	#2,obRoutine(a0)	; restart the flashing star
		clr.b	obAniFrame(a0)
		clr.b	obTimeFrame(a0)
		move.w	#6,TitleIntro_Counter(a0)
		move.w	TitleIntro_Path(a0),d0
		cmpi.w	#36,d0
		blo.s	.more
		jmp	(DeleteObject).l
.more:
		addq.w	#4,TitleIntro_Path(a0)
		lea	TitleIntro_StarPath(pc),a1
		move.w	(a1,d0.w),obScreenX(a0)
		move.w	2(a1,d0.w),obScreenY(a0)
		move.w	#SndID_Sparkle,d0
		bra.w	TitleIntro_PlaySound

TitleIntro_FallingStar:
		tst.b	obRoutine(a0)
		bne.s	.main
		bsr.w	TitleIntro_InitSprite
		move.w	#$F,obFrame(a0)
		move.w	#$280,obPriority(a0)
		move.w	#$170,obScreenX(a0)
		move.w	#$70,obScreenY(a0)
		move.b	#3,obAnim(a0)
		move.w	#140,TitleIntro_Counter(a0)
		bra.w	TitleIntro_Display
.main:
		subq.w	#1,TitleIntro_Counter(a0)
		bpl.s	.fall
		jmp	(DeleteObject).l
.fall:
		subq.w	#2,obScreenX(a0)
		addq.w	#1,obScreenY(a0)
		bra.w	TitleIntro_Animate

; One position every four frames, as in Final.
TitleIntro_Move:
		addq.w	#1,TitleIntro_Counter(a0)
		move.w	TitleIntro_Counter(a0),d0
		andi.w	#3,d0
		bne.s	TitleIntro_Display
		move.w	TitleIntro_Path(a0),d0
		cmp.w	d2,d0
		bhs.s	.advance
		addq.w	#4,TitleIntro_Path(a0)
		move.w	(a1,d0.w),obScreenX(a0)
		move.w	2(a1,d0.w),obScreenY(a0)
		bra.s	TitleIntro_Display
.advance:
		addq.b	#2,obRoutine(a0)
		bra.s	TitleIntro_Display	; keep the sprite queued on the transition frame

TitleIntro_Animate:
		lea	Ani_TitleIntro(pc),a1
		jsr	(AnimateSprite).l
TitleIntro_Display:
		jmp	(DisplaySprite).l

TitleIntro_InitSprite:
		move.l	#Map_TitleST,obMap(a0)
		move.w	#ArtTile_Title_Sonic_And_Tails,obGfx(a0)
		move.b	#2,obRoutine(a0)
		rts

TitleIntro_StartMusic:
		st	TitleIntro_Music(a0)
		move.w	#MusID_Title,d0
TitleIntro_PlaySound:
		movem.l	a0/d7,-(sp)
		jsr	(PlaySound_Special).l
		movem.l	(sp)+,a0/d7
		rts

TitleIntro_RevealCopyright:
		; Copyright is separate from the emblem reveal: keep its original
		; colours, but write the nine name-table words when Sonic appears.
		move.l	#TitleIntro_Copyright,d1
		move.w	#vram_fg+26*128+29*2,d2
		moveq	#9,d3
		jmp	(QueueDMATransfer).l

TitleIntro_Copyright:
		dc.w $4106,$4107,$4108,$4109,$410A,$410B,$410C,$410D,$410E

; First Start skips the animation. A fresh press begins the game.
TitleIntro_Skip:
		andi.b	#$7F,(v_jpadpress1).w
		andi.b	#$7F,(v_jpadpress2).w
		st	TitleIntro_Complete(a0)
		move.b	#$10,obRoutine(a0)	; TitleIntro_SpawnFalling
		move.w	#$D,obFrame(a0)
		move.w	#$108,obScreenX(a0)
		move.w	#$88,obScreenY(a0)
		clr.w	TitleIntro_Path(a0)
		jsr	(TitlePalette_Finish).l
		bsr.w	TitleIntro_RevealCopyright
		lea	(v_titleflashstar).w,a1
		jsr	(DeleteObject2).l
		lea	(v_titlesonichand).w,a1
		jsr	(DeleteObject2).l
		lea	(v_titletails).w,a1
		jsr	(DeleteObject2).l
		lea	(v_titletailshand).w,a1
		jsr	(DeleteObject2).l
		lea	(v_titlesonichand).w,a1
		move.l	#TitleIntro_SonicHand,code(a1)
		bsr.w	TitleIntro_FinalChild
		move.w	#$100,obPriority(a1)
		move.w	#$8,obFrame(a1)
		move.w	#$141,obScreenX(a1)
		move.w	#$B1,obScreenY(a1)
		lea	(v_titletails).w,a1
		move.l	#TitleIntro_Tails,code(a1)
		bsr.w	TitleIntro_FinalChild
		move.b	#8,obRoutine(a1)	; Tails is already at the display step
		move.w	#$180,obPriority(a1)
		move.w	#$4,obFrame(a1)
		move.w	#$C8,obScreenX(a1)
		move.w	#$90,obScreenY(a1)
		lea	(v_titletailshand).w,a1
		move.l	#TitleIntro_TailsHand,code(a1)
		bsr.w	TitleIntro_FinalChild
		move.w	#$100,obPriority(a1)
		move.w	#$E,obFrame(a1)
		move.w	#$10D,obScreenX(a1)
		move.w	#$C1,obScreenY(a1)
		move.l	#TitleIntro_Mask,(v_titlemask).w
		move.l	#PressStartButton,(v_pressstart).w
		tst.b	TitleIntro_Music(a0)
		bne.w	TitleIntro_Display
		bsr.w	TitleIntro_StartMusic
		bra.w	TitleIntro_Display

TitleIntro_FinalChild:
		move.l	#Map_TitleST,obMap(a1)
		move.w	#ArtTile_Title_Sonic_And_Tails,obGfx(a1)
		move.b	#4,obRoutine(a1)	; hands have finished moving
		rts

; SAT masking uses tile zero; it must be applied after the normal renderer,
; which deliberately prevents X=0. Only scan the active entries.
TitleIntro_Mask:
		tst.b	obRoutine(a0)
		bne.w	TitleIntro_Display
		move.b	#2,obRoutine(a0)
		move.l	#Map_TitleIntroMask,obMap(a0)
		move.w	#$100,obPriority(a0)
		move.w	#$100,obScreenX(a0)
		move.w	#$E0,obScreenY(a0)
		bra.w	TitleIntro_Display

TitleIntro_ApplyMask:
		tst.l	(v_titlemask).w
		beq.s	.return
		moveq	#0,d6
		move.b	(v_spritecount).w,d6
		beq.s	.return
		subq.w	#1,d6
		lea	(Sprite_Table+4).w,a1
		moveq	#0,d0
.loop:
		tst.w	(a1)
		bne.s	.next
		bchg	#2,d0
		move.w	d0,2(a1)
.next:
		addq.w	#8,a1
		dbf	d6,.loop
.return:
		rts

TitleIntro_SonicPath:
		dc.w $108,$C0,$100,$B0,$F8,$A0,$F6,$96
		dc.w $FA,$8E,$100,$8A,$104,$89,$108,$88
TitleIntro_TailsPath:
		dc.w $D7,$B8,$D3,$A8,$CE,$9C,$CC,$96
		dc.w $CA,$92,$C9,$91,$C8,$90
TitleIntro_SonicHandPath:
		dc.w $143,$B1,$140,$B2,$141,$B1
TitleIntro_TailsHandPath:
		dc.w $10C,$C0,$10D,$C1
TitleIntro_StarPath:
		dc.w $DA,$E2,$170,$E8,$132,$121,$19E,$92
		dc.w $C0,$D3,$180,$D0,$10D,$12B,$C0,$9B,$165,$F7

Ani_TitleIntro:
		dc.w Ani_TitleIntro_Sonic-Ani_TitleIntro,Ani_TitleIntro_Tails-Ani_TitleIntro,Ani_TitleIntro_Flash-Ani_TitleIntro,Ani_TitleIntro_Fall-Ani_TitleIntro
Ani_TitleIntro_Sonic:	dc.b 1,5,6,7,afRoutine
		even
Ani_TitleIntro_Tails:	dc.b 1,0,1,2,3,4,afRoutine
		even
Ani_TitleIntro_Flash:	dc.b 1,$9,$A,$B,$A,$9,afRoutine
		even
Ani_TitleIntro_Fall:	dc.b 3,$F,$C,$FF
		even
