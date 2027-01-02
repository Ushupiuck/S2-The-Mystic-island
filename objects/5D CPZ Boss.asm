; MD main CPU. Chemical Plant's pump and travelling tank use the prepared
; single-player weapon atlas. The pod, face, exhaust and hit flash are shared.
cpzb_phase	equ objoff_30
cpzb_side	equ objoff_31
cpzb_time	equ objoff_32
cpzb_reach	equ objoff_40
cpzb_pipe	equ objoff_41
cpzb_fill	equ objoff_46
cpzb_open	equ objoff_47
cpzb_angle	equ objoff_48
cpzb_drip	equ objoff_49
cpzb_part	equ objoff_30

; The S1 seat ends three pixels inboard of the S2 pivot. Move the whole
; mechanism together, including the spout, rails and release point.
cpzb_mount_x	equ 3
cpzb_mount_y	equ 2
cpzb_tank_y	equ $38-cpzb_mount_y
cpzb_pump_time	equ 12+12*19+12

CPZBoss:
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	.index(pc,d0.w),d1
		jmp	.index(pc,d1.w)
.index:		dc.w CPZBoss_Init-.index,CPZBoss_Ship-.index
		dc.w CPZBoss_Face-.index,CPZBoss_Exhaust-.index

CPZBoss_Init:
		move.w	#$2B80,obX(a0)
		move.w	#$4B0,obY(a0)
		bsr.w	BossPod_Init
		bne.s	.return
		move.b	#$10,cpzb_reach(a0)
		; Pump, tank, shutter, contents, spout and twelve pipe segments. The pump
		; is cosmetic and slot pressure must never prevent the exit opening.
		moveq	#0,d7
.part:
		jsr	(FindNextFreeObj).l
		bne.s	.return
		move.w	a0,obParent(a1)
		move.l	#CPZBoss_Part,code(a1)
		move.l	#Map_CPZBoss_Weapons,obMap(a1)
		move.w	#make_art_tile(ArtTile_BossWeapons,1,0),obGfx(a1)
		move.w	#$200,obPriority(a1)
		move.b	#4,obRender(a1)
		move.w	#$4850,height_pixels(a1)
		move.b	d7,cpzb_part(a1)
		addq.w	#1,d7
		cmpi.w	#17,d7
		blo.s	.part
.return:
		rts

CPZBoss_Ship:
		cmpi.b	#10,cpzb_phase(a0)
		bhs.w	.defeated
		tst.b	obStatus(a0)
		bmi.w	.break
		bsr.w	BossPod_Flash
		cmpi.b	#8,cpzb_phase(a0)
		bhs.s	.dispatch
		bclr	#status.npc.x_flip,obStatus(a0)
		move.w	(v_player+obX).w,d0
		cmp.w	obX(a0),d0
		ble.s	.dispatch
		bset	#status.npc.x_flip,obStatus(a0)
.dispatch:
		moveq	#0,d0
		move.b	cpzb_phase(a0),d0
		move.w	.index(pc,d0.w),d1
		jmp	.index(pc,d1.w)
.index:		dc.w .lower-.index,.refill-.index,.pump-.index,.aim-.index,.reset-.index
.lower:
		addq.w	#1,BossPod_BaseY(a0)
		cmpi.w	#$4C0,BossPod_BaseY(a0)
		blo.w	.hover
		addq.b	#2,cpzb_phase(a0)
.refill:
		move.w	#$2B30,d0
		tst.b	cpzb_side(a0)
		beq.s	.target
		move.w	#$2A50,d0
.target:
		move.w	d0,d1
		sub.w	obX(a0),d1
		blt.s	.left
		cmpi.w	#3,d1
		ble.s	.stop
		addq.w	#3,obX(a0)
		bra.w	.hover
.left:
		cmpi.w	#-3,d1
		bge.s	.stop
		subq.w	#3,obX(a0)
		bra.w	.hover
.stop:
		move.w	d0,obX(a0)
		not.b	cpzb_side(a0)
		move.w	#cpzb_pump_time,cpzb_time(a0)
		addq.b	#2,cpzb_phase(a0)
.pump:
		subq.w	#1,cpzb_time(a0)
		beq.s	.full
		move.w	cpzb_time(a0),d0
		cmpi.w	#12,d0
		blo.s	.retract
		cmpi.w	#cpzb_pump_time-12,d0
		blo.s	.filling
		addq.b	#1,cpzb_pipe(a0)
		bra.w	.hover
.filling:
		addq.b	#1,cpzb_drip(a0)
		cmpi.b	#19,cpzb_drip(a0)
		blo.w	.hover
		clr.b	cpzb_drip(a0)
		addq.b	#1,cpzb_fill(a0)
		bra.w	.hover
.retract:
		move.b	d0,cpzb_pipe(a0)
		bra.w	.hover
.full:
		clr.b	cpzb_pipe(a0)
		move.b	#12,cpzb_fill(a0)
		addq.b	#2,cpzb_phase(a0)
.aim:
		; Slide the tank forward while following the player at one pixel/tick.
		move.w	(v_player+obX).w,d0
		moveq	#76+cpzb_mount_x,d1
		btst	#status.npc.x_flip,obStatus(a0)
		beq.s	.follow
		neg.w	d1
.follow:
		add.w	d1,d0
		cmp.w	obX(a0),d0
		beq.s	.extend
		blo.s	.track_left
		cmpi.w	#$2B70,obX(a0)
		bhs.s	.extend
		addq.w	#1,obX(a0)
		bra.s	.extend
.track_left:
		cmpi.w	#$2A28,obX(a0)
		bls.s	.extend
		subq.w	#1,obX(a0)
.extend:
		cmpi.b	#$58,cpzb_reach(a0)
		bhs.s	.check
		addq.b	#1,cpzb_reach(a0)
.check:
		cmpi.b	#$41,cpzb_reach(a0)
		blo.w	.hover
		bsr.w	CPZBoss_TankX
		sub.w	(v_player+obX).w,d0
		addi.w	#12,d0
		cmpi.w	#24,d0
		bhs.w	.hover
		move.b	#36,cpzb_open(a0)
		addq.b	#2,cpzb_phase(a0)
.reset:
		tst.b	cpzb_open(a0)
		beq.w	.pull
		cmpi.b	#18,cpzb_open(a0)
		bne.s	.tick
		jsr	(FindNextFreeObj).l
		bne.s	.released
		bsr.w	CPZBoss_TankX
		move.w	d0,obX(a1)
		move.w	obY(a0),d0
		subi.w	#cpzb_tank_y-16,d0
		move.w	d0,obY(a1)
		move.w	a0,obParent(a1)
		move.l	#CPZBoss_Drop,code(a1)
		move.l	#Map_CPZBoss_Drop,obMap(a1)
		move.w	(Map_CPZBoss_Weapons_Frame29+4).l,d0
		addi.w	#make_art_tile(ArtTile_BossWeapons,3,0),d0
		move.w	d0,obGfx(a1)
		move.w	#$180,obPriority(a1)
		move.w	#$100C,height_pixels(a1)
		move.b	#16,obHeight(a1)
		move.b	#4,obRender(a1)
		move.b	#$89,obColType(a1)
.released:
		clr.b	cpzb_fill(a0)
.tick:
		subq.b	#1,cpzb_open(a0)
		bra.s	.hover
.pull:
		subq.b	#1,cpzb_reach(a0)
		cmpi.b	#$10,cpzb_reach(a0)
		bhi.s	.hover
		move.b	#$10,cpzb_reach(a0)
		move.b	#2,cpzb_phase(a0)
.hover:
		addq.b	#2,cpzb_angle(a0)
		move.b	cpzb_angle(a0),d0
		jsr	(CalcSine).w
		asr.w	#6,d0
		add.w	BossPod_BaseY(a0),d0
		move.w	d0,obY(a0)
.draw:
		lea	Ani_Eggman(pc),a1
		jmp	(BossChild_Animate).l
.break:
		bsr.w	BossPod_EndFlash
		clr.b	obColType(a0)
		move.b	#10,cpzb_phase(a0)
		move.w	#180,cpzb_time(a0)
		moveq	#100,d0
		jsr	(AddPoints).l
.defeated:
		tst.w	cpzb_time(a0)
		beq.s	.escape
		bsr.w	BossPod_Burst
		subq.w	#1,cpzb_time(a0)
		bne.s	.draw
		bset	#0,obStatus(a0)
		move.b	#1,(Boss_defeated_flag).w
		clr.b	(f_lockscreen).w
		move.w	#$400,obVelX(a0)
		move.w	#-$40,obVelY(a0)
		jsr	(FindNextFreeObj).l
		bne.s	.music
		move.l	#CPZBoss_Smoke,code(a1)
		move.w	#3,obFrame(a1)
		move.w	a0,obParent(a1)
		move.l	#Map_CPZBoss_Smoke,obMap(a1)
		move.w	#make_art_tile(ArtTile_CPZBossSmoke,1,0),obGfx(a1)
		move.w	#$280,obPriority(a1)
		move.b	#4,obRender(a1)
		move.w	#$0808,height_pixels(a1)
.music:
		cmpi.w	#12,(v_air).w
		blo.s	.escape
		jsr	(GetLevelMusic).l
		jsr	(PlayMusic).l
.escape:
		jsr	(ObjectMove).l
		cmpi.w	#$2C30,(Camera_Max_X_pos).w
		bhs.s	.leave
		addq.w	#2,(Camera_Max_X_pos).w
		bra.w	.draw
.leave:
		tst.b	obRender(a0)
		bmi.w	.draw
		jmp	(DeleteObject).l

CPZBoss_TankX:
		moveq	#0,d0
		move.b	cpzb_reach(a0),d0
		subi.w	#12-cpzb_mount_x,d0
		btst	#status.npc.x_flip,obStatus(a0)
		bne.s	.right
		neg.w	d0
.right:
		add.w	obX(a0),d0
		rts

CPZBoss_Face:
		movea.l	BossPod_Parent(a0),a1
		cmpi.l	#CPZBoss,code(a1)
		bne.w	CPZBoss_Delete
		moveq	#BossFace_Burnt,d1
		cmpi.b	#10,cpzb_phase(a1)
		beq.s	.display
		moveq	#BossFace_Hurt,d1
		tst.b	BossPod_FlashTimer(a1)
		bne.s	.display
		moveq	#BossFace_Normal,d1
		cmpi.b	#4,(v_player+obRoutine).w
		blo.s	.display
		moveq	#BossFace_Laugh,d1
.display:
		move.b	d1,obAnim(a0)
		jmp	(BossFace_Display).l
CPZBoss_Exhaust:
		movea.l	BossPod_Parent(a0),a1
		cmpi.l	#CPZBoss,code(a1)
		bne.w	CPZBoss_Delete
		move.b	#BossExhaust_Off,obAnim(a0)
		tst.b	(Boss_defeated_flag).w
		beq.s	.draw
		move.b	#BossExhaust_Escape,obAnim(a0)
.draw:
		jmp	(BossExhaust_Display).l

CPZBoss_Part:
		movea.w	obParent(a0),a1
		cmpi.l	#CPZBoss,code(a1)
		bne.w	CPZBoss_Delete
		cmpi.b	#10,cpzb_phase(a1)
		bhs.w	CPZBoss_BreakPart
		move.w	obX(a1),obX(a0)
		move.w	obY(a1),obY(a0)
		moveq	#0,d0
		move.b	cpzb_part(a0),d0
		cmpi.w	#5,d0
		bhs.w	.pipe
		moveq	#-cpzb_mount_x,d2
		moveq	#0,d1
		move.b	cpzb_reach(a1),d1
		tst.w	d0
		beq.s	.mount
		cmpi.w	#4,d0
		bne.s	.tank
		tst.b	cpzb_open(a1)
		beq.s	.mount
.tank:
		sub.w	d1,d2
		subi.w	#$38,obY(a0)
.mount:
		addq.w	#cpzb_mount_y,obY(a0)
		move.b	#4,obRender(a0)
		btst	#status.npc.x_flip,obStatus(a1)
		beq.s	.position
		neg.w	d2
		addq.b	#1,obRender(a0)
.position:
		add.w	d2,obX(a0)
		tst.w	d0
		bne.s	.container
		; Seat joint in front of the cockpit. The glass must in turn
		; draw ahead of the filling so the reflections stay visible.
		move.w	#$100,obPriority(a0)
		bra.w	CPZBoss_DrawPart
.container:
		subq.b	#1,d0
		bne.s	.shutter
		moveq	#10,d0
		cmpi.w	#$28,d1
		blo.s	.frame
		moveq	#28,d0
		cmpi.w	#$40,d1
		blo.s	.frame
		moveq	#30,d0
.frame:
		move.w	d0,obFrame(a0)
		jmp	(DisplaySprite).l
.shutter:
		subq.b	#1,d0
		bne.s	.contents
		moveq	#11,d0
		tst.b	cpzb_open(a1)
		beq.s	.frame
		moveq	#12,d0
		bra.s	.halves
.contents:
		subq.b	#1,d0
		bne.s	.spout
		moveq	#0,d0
		move.b	cpzb_fill(a1),d0
		beq.s	.hidden
		move.w	#make_art_tile(ArtTile_BossWeapons,3,0),obGfx(a0)
		move.w	#$280,obPriority(a0)
		addi.w	#15,d0
		bra.s	.frame
.spout:
		tst.b	cpzb_open(a1)
		beq.s	.drip
		; The second shutter half reuses the idle spout object.
		move.w	#make_art_tile(ArtTile_BossWeapons,1,0),obGfx(a0)
		moveq	#14,d0
.halves:
		cmpi.b	#8,cpzb_open(a1)
		bls.s	.frame
		cmpi.b	#28,cpzb_open(a1)
		bhi.s	.frame
		addq.w	#1,d0
		bra.s	.frame
.drip:
		moveq	#0,d0
		move.b	cpzb_drip(a1),d0
		beq.s	.hidden
		move.w	#make_art_tile(ArtTile_BossWeapons,3,0),obGfx(a0)
		subq.w	#1,d0
		cmpi.w	#15,d0
		bhs.s	.fall
		divu.w	#3,d0
		addq.w	#4,d0
		bra.w	.frame
.fall:
		subi.w	#$24,obY(a0)
		moveq	#9,d0
		bra.w	.frame
.hidden:
		rts
.pipe:
		; Twelve sections down the centreline, behind the belly of the pod.
		subq.w	#5,d0
		cmp.b	cpzb_pipe(a1),d0
		bhs.s	.hidden
		move.w	d0,d1
		lsl.w	#3,d0
		addi.w	#$18,d0
		add.w	d0,obY(a0)
		moveq	#1,d0
		tst.b	cpzb_drip(a1)
		beq.w	.frame
		add.b	cpzb_fill(a1),d1
		cmpi.b	#11,d1
		bne.w	.frame
		moveq	#2,d0
		cmpi.b	#6,cpzb_drip(a1)
		blo.w	.frame
		cmpi.b	#12,cpzb_drip(a1)
		bhs.w	.frame
		moveq	#3,d0
		bra.w	.frame

; Keep the assembled silhouette on the impact frame. Reuse the five
; attachment slots for the pump's three joints, the glass and first rail.
; The two upper hose slots double as extra rails only with the hose retracted.
CPZBoss_BreakPart:
		moveq	#0,d0
		move.b	cpzb_part(a0),d0
		move.w	#make_art_tile(ArtTile_BossWeapons,1,0),obGfx(a0)
		move.b	#4,obRender(a0)
		moveq	#-cpzb_mount_x,d2
		btst	#status.npc.x_flip,obStatus(a1)
		beq.s	.select
		neg.w	d2
		addq.b	#1,obRender(a0)
.select:
		cmpi.b	#5,d0
		blo.s	.attached
		subq.w	#5,d0
		cmp.b	cpzb_pipe(a1),d0
		blo.s	.hose
		cmpi.b	#2,d0
		bhs.w	CPZBoss_Delete
		addq.w	#1,d0
		cmpi.b	#$28,cpzb_reach(a1)
		blo.w	CPZBoss_Delete
		cmpi.b	#1,d0
		beq.s	.rail
		cmpi.b	#$40,cpzb_reach(a1)
		blo.w	CPZBoss_Delete
		bra.s	.rail
.hose:
		; The visible pipe segments already have their screen positions.
		move.b	#12,obTimeFrame(a0)
		add.b	d0,obTimeFrame(a0)
		bra.w	.detach
.attached:
		cmpi.w	#1,d0
		beq.s	.glass
		cmpi.w	#2,d0
		bne.s	.joint
		moveq	#0,d0
.rail:
		move.w	#33,obFrame(a0)
		move.b	#48,obTimeFrame(a0)
		mulu.w	#24,d0
		addi.w	#24,d0
		btst	#0,obRender(a0)
		beq.s	.shift
		neg.w	d0
.shift:
		moveq	#8-cpzb_tank_y,d1
		bra.s	.from_tank
.glass:
		move.w	#32,obFrame(a0)
		move.b	#30,obTimeFrame(a0)
		moveq	#0,d0
		moveq	#-cpzb_tank_y,d1
.from_tank:
		moveq	#0,d3
		move.b	cpzb_reach(a1),d3
		btst	#0,obRender(a0)
		bne.s	.right
		neg.w	d3
.right:
		add.w	d3,d2
		add.w	d0,d2
		bra.s	.locate
.joint:
		tst.w	d0
		beq.s	.top
		subq.w	#2,d0
.top:
		move.w	#$100,obPriority(a0)
		move.b	.delay(pc,d0.w),obTimeFrame(a0)
		addi.w	#34,d0
		move.w	d0,obFrame(a0)
		moveq	#cpzb_mount_y,d1
.locate:
		add.w	obX(a1),d2
		add.w	obY(a1),d1
		move.w	d2,obX(a0)
		move.w	d1,obY(a0)
.detach:
		move.l	#CPZBoss_Debris,code(a0)
		jsr	(RandomNumber).l
		asr.w	#6,d0
		move.w	d0,obVelX(a0)
		move.w	#-$380,obVelY(a0)
		bra.w	CPZBoss_DrawPart
.delay:		dc.b	120,94,66,0

CPZBoss_Debris:
		tst.b	obTimeFrame(a0)
		beq.s	.fall
		subq.b	#1,obTimeFrame(a0)
		bra.w	CPZBoss_DrawPart
.fall:
		jsr	(ObjectMove).l
		addi.w	#$38,obVelY(a0)
		cmpi.w	#$580,obY(a0)
		bhs.w	CPZBoss_Delete
		bra.w	CPZBoss_DrawPart

; One stationary puff cycles through four six-frame phases. Restart it at
; the moving exhaust so the trail separates from the fleeing pod.
CPZBoss_Smoke:
		movea.w	obParent(a0),a1
		cmpi.l	#CPZBoss,code(a1)
		bne.w	CPZBoss_Delete
		subq.b	#1,obTimeFrame(a0)
		bpl.w	CPZBoss_DrawPart
		move.b	#5,obTimeFrame(a0)
		addq.w	#1,obFrame(a0)
		andi.w	#3,obFrame(a0)
		bne.w	CPZBoss_DrawPart
		move.w	obX(a1),d0
		subi.w	#$28,d0
		move.w	d0,obX(a0)
		move.w	obY(a1),d0
		addq.w	#4,d0
		move.w	d0,obY(a0)
		bra.w	CPZBoss_DrawPart

; The original $1D/$1F frames use the top left of the tank. Put both
; reflection phases around the centre of the 24 by 32 damage rectangle.
Map_CPZBoss_Drop:
		dc.w	.drop-Map_CPZBoss_Drop
.drop:		dc.w	1
		dc.b	-16,$0B
		dc.w	0,-12

CPZBoss_Drop:
		movea.w	obParent(a0),a1
		cmpi.l	#CPZBoss,code(a1)
		bne.w	CPZBoss_Delete
		cmpi.b	#10,cpzb_phase(a1)
		bhs.w	CPZBoss_Delete
		addi.w	#$38,obVelY(a0)
		jsr	(ObjectMove).l
		move.b	(Timer_frames+1).w,d0
		lsr.b	#1,d0
		andi.b	#1,d0
		ori.b	#4,d0
		move.b	d0,obRender(a0)
		jsr	(ObjHitFloor).l
		tst.w	d1
		bmi.s	.impact
		cmpi.w	#$518,obY(a0)
		blo.w	CPZBoss_DrawPart
		bra.w	CPZBoss_Delete
.impact:
		add.w	d1,obY(a0)
		addi.w	#16,obY(a0)
		move.w	#SndID_MegaMackDrop,d0
		jsr	(PlaySound_Special).l
		clr.b	obColType(a0)
		move.l	#Map_CPZBoss_Weapons,obMap(a0)
		move.w	#make_art_tile(ArtTile_BossWeapons,3,0),obGfx(a0)
		move.w	#$2010,height_pixels(a0)
		move.l	#CPZBoss_Splash,code(a0)
		move.b	#12,obTimeFrame(a0)
CPZBoss_Splash:
		moveq	#0,d0
		move.b	obTimeFrame(a0),d0
		subq.b	#1,obTimeFrame(a0)
		bmi.w	CPZBoss_Delete
		lsr.w	#2,d0
		cmpi.w	#2,d0
		bls.s	.frame
		moveq	#2,d0
.frame:
		neg.w	d0
		addi.w	#39,d0
		move.w	d0,obFrame(a0)
		jmp	(DisplaySprite).l
CPZBoss_Delete:
		jmp	(DeleteObject).l
CPZBoss_DrawPart:
		jmp	(DisplaySprite).l
