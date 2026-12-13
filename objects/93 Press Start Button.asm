; ---------------------------------------------------------------------------
; Title prompt: use the otherwise empty Plane A row at the former sprite
; position. Retain animation timing and the shared font; free SAT bandwidth
; for the foreground scenery sprites. Only queue a DMA on frame changes.
; ---------------------------------------------------------------------------
TitlePrompt_LastFrame	equ objoff_2E	; last font row queued for DMA
TitlePrompt_Row		equ 23

PressStartButton:
		lea	Ani_PSB(pc),a1
		jsr	(AnimateSprite).l
		move.b	obFrame(a0),d0
		cmp.b	TitlePrompt_LastFrame(a0),d0
		beq.s	.return
		move.b	d0,TitlePrompt_LastFrame(a0)
		move.l	#TitlePrompt_Blank,d1
		tst.b	d0
		beq.s	.upload
		move.l	#TitlePrompt_Text,d1
.upload:
		move.w	#vram_fg+planeLocH40((40-TitlePrompt_Width)/2,TitlePrompt_Row),d2
		moveq	#TitlePrompt_Width,d3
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
TitlePrompt_Blank:
		dc.w 0,0,0,0,0,0,0,0,0,0,0
TitlePrompt_Width	equ (TitlePrompt_Blank-TitlePrompt_Text)/2
TitlePrompt_Shift	equ ((40-TitlePrompt_Width)&1)*4
		even
