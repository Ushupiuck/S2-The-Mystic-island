; ---------------------------------------------------------------------------
; Title prompt: use the otherwise empty Plane A row at the former sprite
; position. Retain animation timing and the shared font; free SAT bandwidth
; for the foreground scenery sprites. Only queue a DMA on frame changes.
; ---------------------------------------------------------------------------
PressStartButton:
		lea	Ani_PSB(pc),a1
		jsr	(AnimateSprite).l
		move.b	obFrame(a0),d0
		cmp.b	ob2ndRout(a0),d0
		beq.s	.return
		move.b	d0,ob2ndRout(a0)
		move.l	#TitlePrompt_Blank,d1
		tst.b	d0
		beq.s	.upload
		move.l	#TitlePrompt_Text,d1
.upload:
		move.w	#vram_fg+23*128+11*2,d2
		moveq	#18,d3
		jmp	(QueueDMATransfer).l
.return:
		rts

Ani_PSB:
		dc.w .flash-Ani_PSB
.flash:
		dc.b $1F,0,1,$FF
		even
TitlePrompt_Text:
		dc.w $E000+ArtTile_Title_MenuFont+$30
		dc.w $E000+ArtTile_Title_MenuFont+$32
		dc.w $E000+ArtTile_Title_MenuFont+$25
		dc.w $E000+ArtTile_Title_MenuFont+$33
		dc.w $E000+ArtTile_Title_MenuFont+$33
		dc.w $E000+ArtTile_Title_MenuFont+$0
		dc.w $E000+ArtTile_Title_MenuFont+$33
		dc.w $E000+ArtTile_Title_MenuFont+$34
		dc.w $E000+ArtTile_Title_MenuFont+$21
		dc.w $E000+ArtTile_Title_MenuFont+$32
		dc.w $E000+ArtTile_Title_MenuFont+$34
		dc.w $E000+ArtTile_Title_MenuFont+$0
		dc.w $E000+ArtTile_Title_MenuFont+$22
		dc.w $E000+ArtTile_Title_MenuFont+$35
		dc.w $E000+ArtTile_Title_MenuFont+$34
		dc.w $E000+ArtTile_Title_MenuFont+$34
		dc.w $E000+ArtTile_Title_MenuFont+$2F
		dc.w $E000+ArtTile_Title_MenuFont+$2E
TitlePrompt_Blank:
		dc.w 0,0,0,0,0,0,0,0,0
		dc.w 0,0,0,0,0,0,0,0,0
		even
