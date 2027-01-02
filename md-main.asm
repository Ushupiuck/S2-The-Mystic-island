; ===========================================================================
; Sonic the Mystic Island Project -- Mega Drive main-68000 program
; ===========================================================================

FixBugs			= 1	; change to 1 to enable bugfixes
AdvancedHandler		= 1	; 0 for Sonic 1's Error handler, 1 for the Advanced Error handler
zeroOffsetOptimization	= 1	; if 1, makes a handful of zero-offset instructions smaller
BackupSRAM		= 1
AddressSRAM		= 3	; 0 = odd+even; 2 = even only; 3 = odd only
LiveObjectTraversal	= 1	; experimental live unrolled SST dispatch; 0 = original loop
TimeTravel		= 1	; enable era-specific data and player time travel


	CPU 68000
	include	"_definitions/s2.macrosetup.asm"
	include	"_definitions/s2.macros.asm"
	include	"_definitions/Mega CD Constants.asm"
	include	"_definitions/s2.constants.asm"
	include	"_definitions/Blue Spheres.asm"
	include	"_definitions/Sprite Bounds.asm"
	include	"_definitions/_smps2asm_inc.asm"
	if	AdvancedHandler
	include	"_definitions/Debugger.asm"
	endif

StartOfRom:
	if	* <> 0
	fatal "StartOfRom was $\{*} but it should be 0"
	endif
Vectors:
		dc.l v_systemstack,	EntryPoint,	BusError,	AddressError
		dc.l IllegalInstr,	ZeroDivide,	ChkInstr,	TrapvInstr
		dc.l PrivilegeViol,	Trace,		Line1010Emu,	Line1111Emu
		dc.l ErrorExcept,	ErrorExcept,	ErrorExcept,	ErrorExcept
		dc.l ErrorExcept,	ErrorExcept,	ErrorExcept,	ErrorExcept
		dc.l ErrorExcept,	ErrorExcept,	ErrorExcept,	ErrorExcept
		dc.l ErrorExcept,	ErrorTrap,	ErrorTrap,	ErrorTrap
		dc.l H_Int,		ErrorTrap,	V_Int,		ErrorTrap
		dc.l ErrorTrap,		ErrorTrap,	ErrorTrap,	ErrorTrap
		dc.l ErrorTrap,		ErrorTrap,	ErrorTrap,	ErrorTrap
		dc.l ErrorTrap,		ErrorTrap,	ErrorTrap,	ErrorTrap
		dc.l ErrorTrap,		ErrorTrap,	ErrorTrap,	ErrorTrap
		dc.l ErrorTrap,		ErrorTrap,	ErrorTrap,	ErrorTrap
		dc.l ErrorTrap,		ErrorTrap,	ErrorTrap,	ErrorTrap
		dc.l ErrorTrap,		ErrorTrap,	ErrorTrap,	ErrorTrap
		dc.l ErrorTrap,		ErrorTrap,	ErrorTrap,	ErrorTrap
		dc.b "SEGA MEGA DRIVE "			; Console name
		dc.b "(C)SEGA 2025.OCT"			; Copyright holder and release year
		dc.b "SONIC THE HEDGEHOG: EGGMAN ATTACKS              " ; Domestic name
		dc.b "SONIC THE HEDGEHOG: EGGMAN ATTACKS              " ; International name
		dc.b "GM 00004049-01"			; Version (leftover from Sonic 1)
Checksum:	dc.w $0000				; Checksum (patched later if incorrect)
		dc.b "JC              "	; joypad and Mega-CD cartridge support
		dc.l StartOfRom				; Start address of ROM
ROMEndLoc:	dc.l EndOfRom-1				; End address of ROM
		dc.l v_start&$FFFFFF			; Start address of RAM
		dc.l (v_end-1)&$FFFFFF			; End address of RAM
		dc.b $52, $41, $A0+(BackupSRAM<<6)+(AddressSRAM<<3), $20 ; Backup RAM ID
		dc.l $00200001				; Backup RAM start address
		dc.l $002003FF				; Backup RAM end address
		dc.b "            "			; Modem support
		dc.b "                                                "	; Notes (unused, anything can be put in this space, but it has to be 48 bytes.)
		dc.b "JUE             "			; Country code (region)
EndOfHeader:
; ---------------------------------------------------------------------------

InitValues:	dc.w	$8000
		dc.w	bytesToLcnt($10000)
		dc.w	$100

		dc.l	Z80_RAM			; Z80 RAM start	location
		dc.l	Z80_Bus_Request		; Z80 bus request
		dc.l	Z80_Reset		; Z80 reset
		dc.l	vdp_data_port		; VDP data port
		dc.l	vdp_control_port	; VDP control port

VDPInitValues:		; values for VDP registers
		dc.b	4			; VDP $80 - 8-colour mode
		dc.b	$14			; VDP $81 - Megadrive mode, DMA enable
		dc.b	(vram_fg>>10)		; VDP $82 - foreground nametable address
		dc.b	(vram_window>>10)	; VDP $83 - window nametable address
		dc.b	(vram_bg>>13)		; VDP $84 - background nametable address
		dc.b	(vram_sprites>>9)	; VDP $85 - sprite table address
		dc.b	0			; VDP $86 - unused
		dc.b	0			; VDP $87 - background colour
		dc.b	0			; VDP $88 - unused
		dc.b	0			; VDP $89 - unused
		dc.b	255			; VDP $8A - HBlank register
		dc.b	0			; VDP $8B - full screen scroll
		dc.b	$81			; VDP $8C - 40 cell display
		dc.b	(vram_hscroll>>10)	; VDP $8D - hscroll table address
		dc.b	0			; VDP $8E - unused
		dc.b	1			; VDP $8F - VDP increment
		dc.b	1			; VDP $90 - 64 cell hscroll size
		dc.b	0			; VDP $91 - window h position
		dc.b	0			; VDP $92 - window v position
		dc.w	$FFFF			; VDP $93/94 - DMA length
		dc.w	0			; VDP $95/96 - DMA source
		dc.b	$80			; VDP $97 - DMA fill VRAM
VDPInitValues_End:
		dc.l	$40000080		; value	for VRAM fill

Z80StartupCodeBegin:
		; Z80 instructions (not the sound driver; that gets loaded later)
	save
	CPU	Z80			; start assembling Z80 code
	phase	0			; pretend we're at address 0
	xor	a		; clear a to 0
	ld	bc,((Z80_RAM_end-Z80_RAM)-zStartupCodeEndLoc)-1	; prepare to loop this many times
	ld	de,zStartupCodeEndLoc+1	; initial destination address
	ld	hl,zStartupCodeEndLoc	; initial source address
	ld	sp,hl		; set the address the stack starts at
	ld	(hl),a		; set first byte of the stack to 0
	ldir			; loop to fill the stack (entire remaining available Z80 RAM) with 0
	pop	ix		; clear ix
	pop	iy		; clear iy
	ld	i,a		; clear i
	ld	r,a		; clear r
	pop	de		; clear de
	pop	hl		; clear hl
	pop	af		; clear af
	ex	af,af'		; swap af with af'
	exx			; swap bc/de/hl with their shadow registers too
	pop	bc		; clear bc
	pop	de		; clear de
	pop	hl		; clear hl
	pop	af		; clear af
	ld	sp,hl		; clear sp
	di			; clear iff1 (for interrupt handler)
	im	1		; interrupt handling mode = 1
	ld	(hl),0E9h	; replace the first instruction with a jump to itself
	jp	(hl)		; jump to the first instruction (to stay there forever)
zStartupCodeEndLoc:
	dephase	; stop pretending
	restore
	padding	off	; unfortunately our flags got reset so we have to set them again...
Z80StartupCodeEnd:

		dc.w $8104				; VDP display mode
		dc.w $8F02				; VDP increment
		dc.l $C0000000				; value	for CRAM Write mode
		dc.l $40000010				; value	for VSRAM write	mode

PSGInitValues:
		dc.b $9F, $BF, $DF, $FF		; values for PSG channel volumes
PSGInitValues_End:
; ---------------------------------------------------------------------------

ErrorTrap:
		nop
		nop
		bra.s	ErrorTrap
; ---------------------------------------------------------------------------

EntryPoint:
		tst.l	(Z80_port_1_control).l		; test Port A Ctrl
		bne.s	PortA_OK
		tst.w	(Z80_expansion_control).l	; test Port C Ctrl

PortA_OK:
		bne.s	GameProgram
		lea	InitValues(pc),a5
		movem.w	(a5)+,d5-d7
		movem.l	(a5)+,a0-a4
		move.b	Z80_version-Z80_Bus_Request(a1),d0		; get hardware version
		andi.b	#$F,d0
		beq.s	SkipSecurity
		move.l	#"SEGA",security_addr-Z80_Bus_Request(a1)

SkipSecurity:
		move.w	(a4),d0
		moveq	#0,d0
		movea.l	d0,a6
		move.l	a6,usp
		moveq	#VDPInitValues_End-VDPInitValues-1,d1

VDPInitLoop:
		move.b	(a5)+,d5
		move.w	d5,(a4)
		add.w	d7,d5
		dbf	d1,VDPInitLoop
		move.l	(a5)+,(a4)
		move.w	d0,(a3)
		move.w	d7,(a1)
		move.w	d7,(a2)

WaitForZ80:
		btst	d0,(a1)
		bne.s	WaitForZ80
		moveq	#Z80StartupCodeEnd-Z80StartupCodeBegin-1,d2

Z80InitLoop:
		move.b	(a5)+,(a0)+
		dbf	d2,Z80InitLoop
		move.w	d0,(a2)
		move.w	d0,(a1)
		move.w	d7,(a2)

ClearRAMLoop:
		move.l	d0,-(a6)
		dbf	d6,ClearRAMLoop
		move.l	(a5)+,(a4)
		move.l	(a5)+,(a4)
		moveq	#bytesToLcnt($80),d3

ClearCRAMLoop:
		move.l	d0,(a3)
		dbf	d3,ClearCRAMLoop
		move.l	(a5)+,(a4)
		moveq	#bytesToLcnt($50),d4

ClearVSRAMLoop:
		move.l	d0,(a3)
		dbf	d4,ClearVSRAMLoop
		moveq	#PSGInitValues_End-PSGInitValues-1,d5

PSGInitLoop:
		move.b	(a5)+,psg_input-vdp_data_port(a3)
		dbf	d5,PSGInitLoop
		move.w	d0,(a2)
		movem.l	(a6),d0-a6
		disable_ints
		; Fall through to GameProgram
GameProgram:
-		move.w	(vdp_control_port).l,d1
		btst	#1,d1
		bne.s	-	; wait till a DMA is completed
		lea	(v_start&$FFFFFF).l,a6
		moveq	#0,d7
		move.w	#bytesToLcnt(v_end-v_start),d6
-		move.l	d7,(a6)+
		dbf	d6,-
		jsr	(Init_Renderer).l	; restore writable renderer after the complete RAM clear
		move.b	#1,(f_vramclear).w	; development default; retained until menu toggle/reset
		moveq	#Difficulty_Normal,d0
		jsr	(MenuScreen_SetDifficulty).l
		move.b	#1,(BSph_StandaloneProgress).l
		move.b	(HW_Version).l,d0
		andi.b	#$C0,d0
		move.b	d0,(v_megadrive).w

		bsr.w	InitDMAQueue
		bsr.w	VDPSetupGame
		jsr	(MCD_Init).l
		jsr	(MCD_RequireProgramRAM).l
		; Load the Sound Driver
		stopZ80
		resetZ80
		lea	(Snd_Driver).l,a0
		lea	(Z80_RAM).l,a1
		bsr.w	KosPlusDec
		lea	(Z80_RAM+zMusicPageMap).l,a0
		moveq	#Music_PageCount-1,d0
.clearMusicMap:
		clr.b	(a0)+
		dbf	d0,.clearMusicMap
		btst	#0,(VDP_control_port+1).l	; check video mode
		sne	(Z80_RAM+zPalModeByte).l	; set if PAL
		resetZ80a
		; Initialize Joypads AND the YM chips -- 52 cycles vs the laughable 16 of before
		moveq	#$40,d0
		move.b	d0,(HW_Port_1_Control).l
		move.b	d0,(HW_Port_2_Control).l
		move.b	d0,(HW_Expansion_Control).l
		resetZ80
		startZ80
		st	(Music_ServiceReady).l
		; We're done here!
		move.w	#SegaScreen,(v_gamemode).w	; Set the gamemode to SEGA screen

MainGameLoop:
		jsr	(MCD_StopTerrain).l
		movea.w	(v_gamemode).w,a0	; jump to apt location in ROM
		jsr	(a0)
		bra.s	MainGameLoop	; loop indefinitely

; The mode table stores sign-extended word addresses; keep a low-ROM entry.
BlueSpheres:
		jmp	(BlueSpheres_Run).l
; ===========================================================================
; vertical and horizontal interrupt handlers

V_Int:
		movem.l	d0-a6,-(sp)		; save all registers
		tst.b	(MCD_TerrainReady).l
		bne.s	.cdRunning
		jsr	(MCD_RequireProgramRAM).l
.cdRunning:
		lea	(vdp_data_port).l,a6
		lea	vdp_control_port-vdp_data_port(a6),a5
		tst.b	(v_vbla_counter).w
		ble.s	Vint_Lag_Main		; only the pending wait ($01) admits full work
.wait		moveq	#8,d0
		and.w	vdp_control_port-vdp_control_port(a5),d0
		beq.s	.wait
		move.l	#vdpComm(0,VSRAM,WRITE),vdp_control_port-vdp_control_port(a5)
		move.l	(v_scrposy_vdp).w,vdp_data_port-vdp_data_port(a6)	; send screen y-axis pos. to VSRAM
		btst	#0,(vdp_control_port-vdp_control_port)+1(a5)
		beq.s	+					; branch if it's not a PAL system
		bsr.w	Music_WaitPAL
+
		st	(v_vbla_counter).w
		move.b	(v_hbla_line).w,(v_hbla_pal_line).w
		movea.w	(v_vbla_routine).w,a0
		jsr	(a0)

VintRet:
		tst.b	(Music_BusSignal).l
		beq.s	+
		cmpi.b	#Music_LookaheadSignal,(Music_BusSignal).l
		beq.s	+
		bsr.w	Music_Service
+
		addq.l	#1,(Vint_runcount).w
		movem.l	(sp)+,d0-a6
		rte
Vint_Done:
		rts
; ===========================================================================
; loc_B86: VintSub0:
Vint_Lag:
		addq.w	#4,sp			; Don't execute "VintRet" twice

Vint_Lag_Main:
		addq.w	#1,(Lag_frame_count).w
		tst.b	(v_vbla_counter).w
		bmi.w	VintRet			; $FF: previous handler still owns the VDP
		; branch if a level or demo is running
		move.w	(v_gamemode).w,d0
		andi.w	#$7FFF,d0		; ignore the title-card/loading flag
		cmpi.w	#Demo,d0			; Demo play Mode?
		beq.s	VInt_0_Level			; return if not
		cmpi.w	#Level,d0			; Zone play Mode?
		bne.w	VintRet				; return if not
; ===========================================================================

VInt_0_Level:
		tst.b	(Water_flag).w
		beq.w	VintRet
		move.w	(vdp_control_port).l,d0
		btst	#6,(v_megadrive).w
		beq.s	+	; branch if it isn't a PAL system

		bsr.w	Music_WaitPAL
+
		move.b	(v_hbla_line).w,(v_hbla_pal_line).w
		stopZ80
		waitZ80
		tst.b	(f_wtr_state).w
		bne.s	VInt_0_FullyUnderwater
		writeCRAM	v_palette,0
		bra.s	VInt_0_Water_Cont

VInt_0_FullyUnderwater:
		writeCRAM	v_palette_water,0

VInt_0_Water_Cont:
		move.w	(v_hbla_hreg).w,(a5)
		startZ80
		tst.b	(Music_BusSignal).l
		beq.s	+
		cmpi.b	#Music_LookaheadSignal,(Music_BusSignal).l
		beq.s	+
		bsr.w	Music_Service
+
		addq.l	#1,(Vint_runcount).w	; we'll optimize by copying it here.
		movem.l	(sp)+,d0-a6
		rte
; ===========================================================================
; loc_CAA: VintSub2:
Vint_SEGA:
		bsr.w	Do_ControllerPal
		tst.w	(v_generictimer).w
		beq.s	.return
		subq.w	#1,(v_generictimer).w
.return:
		rts
; ===========================================================================
; loc_CAE: VintSub14:
Vint_PCM:
		move.b	(Vint_runcount+3).w,d0
		andi.w	#$F,d0
		bne.s	+	; run the following code once every 16 frames

		stopZ80
		waitZ80
		bsr.w	ReadJoypads
		startZ80
+
		tst.w	(v_generictimer).w
		beq.s	.return
		subq.w	#1,(v_generictimer).w
.return:
		rts
; ===========================================================================
; loc_CBC: VintSub4:
Vint_Title:
		bsr.w	Do_ControllerPal
		bsr.w	ProcessDPLC
		tst.w	(v_generictimer).w
		beq.s	.return
		subq.w	#1,(v_generictimer).w
.return:
		rts
; ===========================================================================
; loc_CD8: VintSub10:
Vint_Pause:
		cmpi.w	#BlueSpheres,(v_gamemode).w
		beq.w	Vint_BlueSpheres
		cmpi.w	#BonusStage,(v_gamemode).w
		beq.w	Vint_S1SS
; loc_CE2: VintSub8:
Vint_Level:
		bsr.w	WaterPalette_UpdateSplit
.palette_ready:
		stopZ80
		waitZ80
		bsr.w	ReadJoypads
		tst.b	(f_wtr_state).w
		bne.s	+
		writeCRAM	v_palette,0
		bra.s	++
+
		writeCRAM	v_palette_water,0
+
		move.w	(v_hbla_hreg).w,(a5)
		move.w	#$8200+(vram_fg>>10),(vdp_control_port).l
		writeHScroll
		writeVRAM	Sprite_Table,vram_sprites
		bsr.w	ProcessDMAQueue
		startZ80
		tst.b	(Water_flag).w
		beq.s	.updates
		cmpi.b	#92,(v_hbla_pal_line).w
		bhs.s	.updates
		st	(f_doupdatesinhblank).w
		enable_ints
		rts
.updates:
		enable_ints
; ---------------------------------------------------------------------------
; Subroutine to run a demo for an amount of time
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; Demo_Time:
Do_Updates:
		jsr	(LoadTilesAsYouMove).l
	;	jsr	(LoadTilesAsYouMove).l
		jsr	(HudUpdate).l
		clr.w	(Lag_frame_count).w
		bsr.w	ProcessDPLC2
		tst.w	(v_generictimer).w
		beq.s	.return
		subq.w	#1,(v_generictimer).w
.return:
		rts
; End of function Do_Updates

; ---------------------------------------------------------------------------
;VintSub1A
Vint_CtrlDMA:
		stopZ80
		waitZ80
		bsr.w	ProcessDMAQueue
		startZ80
		rts
; ===========================================================================
; loc_E02: VintSubA:
Vint_BlueSpheres:
		jmp	(BlueSpheres_VBlank).l

Vint_S1SS:
		stopZ80
		waitZ80
		bsr.w	ReadJoypads
		writeCRAM	v_palette,0
		writeVRAM	Sprite_Table,vram_sprites
		writeHScroll HScroll_Line
		bsr.w	S1SS_BgVBlank
		bsr.w	ProcessDMAQueue
		startZ80
		bsr.w	PalCycle_S1SS
		moveq	#0,d0
		move.b	(v_ssangle).l,d0	; get the Special Stage angle
		lsr.b	#2,d0			; divide by four so it can be used as frame ID
		andi.w	#$F,d0			; mask to a maximum of 16 frames
		cmp.b	(v_ssangleprev).w,d0	; does the modified angle match the recorded value?
		beq.w	Do_ControllerPal.return	; if so, branch
		move.b	d0,(v_ssangleprev).w	; record the modified angle for future comparison

		move.l	#Art_SSWalls,d1		; load wall art
		lsl.w	#8,d0			; multiply by $200 because...
		add.w	d0,d0			; ...tile_size ($20) * 16 sprites (extra add because lsl 9 doesn't work)
		add.l	d0,d1			; d1 = offset to current wall sprite for angle

		move.w	#ArtTile_SS_Wall*tile_size,d2	; VRAM destination
		move.w	#(16*tile_size)/2,d3		; 16 tiles * 32 bytes = $200 bytes = $100 words
		bsr.w	QueueDMATransfer
		tst.w	(v_generictimer).w
		beq.s	.return
		subq.w	#1,(v_generictimer).w
.return:
		rts
; ===========================================================================
; loc_EA2: VintSubC: VintSub18:
Vint_TitleCard:
		stopZ80
		waitZ80
		bsr.w	ReadJoypads
		tst.b	(f_wtr_state).w
		bne.s	+
		writeCRAM	v_palette,0
		bra.s	++

+
		writeCRAM	v_palette_water,0
+
		move.w	(v_hbla_hreg).w,(a5)
		writeHScroll
		writeVRAM	Sprite_Table,vram_sprites
		bsr.w	ProcessDMAQueue
		startZ80
		jsr	(LoadTilesAsYouMove).l
	;	jsr	(LoadTilesAsYouMove).l
		jsr	(HudUpdate).l
		bra.w	ProcessDPLC
; ===========================================================================
; ---------------------------------------------------------------------------
; First level VBlank after loading: enable the water split with a valid counter.
; H_Int ignores any old pending H-int delivered during this VBlank.
; ---------------------------------------------------------------------------

Vint_LevelLoad:
		bsr.w	WaterPalette_UpdateSplit
		move.w	(v_hbla_hreg).w,(a5)	; set the water line before enabling H-int
		tst.b	(Water_flag).w
		beq.s	.nowater
		move.w	#$8000+$14,(a5)		; enable H-int during VBlank
.nowater:
		bra.w	Vint_Level.palette_ready	; upload palettes and finish the usual level updates
; End of function Vint_LevelLoad

; ===========================================================================
; loc_F98: VintSub12:
Vint_Fade:
		bsr.w	Do_ControllerPal
		move.w	(v_hbla_hreg).w,(a5)
		bra.w	ProcessDPLC
; ===========================================================================
; loc_FA4: VintSub16:
Vint_SSResults:
		stopZ80
		waitZ80
		bsr.w	ReadJoypads
		writeCRAM	v_palette,0
		writeVRAM	Sprite_Table,vram_sprites
		writeHScroll HScroll_Line
		bsr.w	ProcessDMAQueue
		startZ80
		bsr.w	ProcessDPLC
		moveq	#0,d0
		move.b	(v_ssangle).l,d0	; get the Special Stage angle
		lsr.b	#2,d0			; divide by four so it can be used as frame ID
		andi.w	#$F,d0			; mask to a maximum of 16 frames
		cmp.b	(v_ssangleprev).w,d0	; does the modified angle match the recorded value?
		beq.s	.timer			; frozen Debug walls must still tick the exit fade
		move.b	d0,(v_ssangleprev).w	; record the modified angle for future comparison

		move.l	#Art_SSWalls,d1		; load wall art
		lsl.w	#8,d0			; multiply by $200 because...
		add.w	d0,d0			; ...tile_size ($20) * 16 sprites (extra add because lsl 9 doesn't work)
		add.l	d0,d1			; d1 = offset to current wall sprite for angle

		move.w	#ArtTile_SS_Wall*tile_size,d2	; VRAM destination
		move.w	#(16*tile_size)/2,d3		; 16 tiles * 32 bytes = $200 bytes = $100 words
		bsr.w	QueueDMATransfer
.timer:
		tst.w	(v_generictimer).w
		beq.s	.return
		subq.w	#1,(v_generictimer).w
.return:
		rts

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; sub_103C:
Do_ControllerPal:
		stopZ80
		waitZ80
		bsr.w	ReadJoypads
		tst.b	(f_wtr_state).w ; is water above top of screen?
		bne.s	.waterabove	; if yes, branch
		writeCRAM	v_palette,0
		bra.s	.waterbelow

.waterabove:
		writeCRAM	v_palette_water,0

.waterbelow:
		writeVRAM	Sprite_Table,vram_sprites

.hscroll:
		writeHScroll
.hscrollEnd:
		bsr.w	ProcessDMAQueue
		startZ80
.return:	rts
; End of function Do_ControllerPal

; ||||||||||||||| E N D   O F   V - I N T |||||||||||||||||||||||||||||||||||

; ===========================================================================
; Start of H-INT code
H_Int:
		cmpi.b	#224-1,(v_hbla_pal_line).w
		bhs.w	H_Int_done		; VBlank already set the palette for the whole screen
		btst	#3,(vdp_control_port+1).l
		bne.w	H_Int_done		; acknowledge a pending H-int during VBlank
		movem.l	d0/a0-a1,-(sp)
		; A late VBlank exit can deliver the previous frame's H-int during
		; active display. Keep the current split armed until its scanline.
		move.b	(vdp_control_port+4).l,d0
		cmp.b	(v_hbla_pal_line).w,d0
		blo.s	H_Int_early
		disable_ints
		move.b	#224-1,(v_hbla_pal_line).w
		lea	(vdp_data_port).l,a1
		move.w	#$8A00+224-1,4(a1)		; write %1101 %1111 to register 10 (interrupt every 224th line)
		lea	(v_palette_water).w,a0		; load palette from RAM
		move.l	#$C0000000,4(a1)		; set VDP to write to CRAM address $00
	rept (palette_size)/4
		move.l	(a0)+,(a1)			; move palette to CRAM (all 64 colors at once)
	endm
		movem.l	(sp)+,d0/a0-a1
		tst.b	(f_doupdatesinhblank).w
		beq.s	H_Int_done
		sf	(f_doupdatesinhblank).w
		movem.l	d0-a6,-(sp)
		bsr.w	Do_Updates
		movem.l	(sp)+,d0-a6
H_Int_done:
		rte

H_Int_early:
		movem.l	(sp)+,d0/a0-a1
		rte

; ===========================================================================
; game code
; ---------------------------------------------------------------------------
; Subroutine to read joypad input, and send it to the RAM
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||


ReadJoypads:
		lea	(v_jpadhold1).w,a0		; address where joypad states are written
		lea	(HW_Port_1_Data).l,a1		; first joypad port
		bsr.s	Joypad_Read			; do the first joypad
		addq.w	#2,a1				; do the second joypad

Joypad_Read:
		sf	(a1)
		nop
		nop
		move.b	(a1),d0
		lsl.b	#2,d0
		andi.b	#$C0,d0
		move.b	#$40,(a1)
		nop
		nop
		move.b	(a1),d1
		andi.b	#$3F,d1
		or.b	d1,d0
		not.b	d0
		move.b	(a0),d1
		eor.b	d0,d1
		move.b	d0,(a0)+
		and.b	d0,d1
		move.b	d1,(a0)+
		rts
; End of function ReadJoypads


; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||


VDPSetupGame:
		lea	(vdp_control_port).l,a0
		lea	(vdp_data_port).l,a1
		lea	(VDPSetupArray).l,a2
		moveq	#bytesToWcnt(VDPSetupArray_End-VDPSetupArray),d7

VDP_Loop:
		move.w	(a2)+,(a0)
		dbf	d7,VDP_Loop
		move.w	(VDPSetupArray+2).l,d0
		move.w	d0,(v_vdp_buffer1).w
		clr.b	(HScroll_Mode).w	; VDPSetupArray selects full-plane scrolling
		move.l	#HScrollDMACommand(HScroll_PlaneBytes),(HScroll_DMACommand).l
		move.w	#$8A00+224-1,(v_hbla_hreg).w
		moveq	#0,d0
		move.l	#$40000010,(vdp_control_port).l	; write to VRAM port
		move.w	d0,(a1)
		move.w	d0,(a1)
		move.l	#$C0000000,(vdp_control_port).l	; write to CRAM port
		move.w	#bytesToWcnt(palette_size),d7	; get palette size

VDP_ClrCRAM:
		move.w	d0,(a1)
		dbf	d7,VDP_ClrCRAM
		clr.l	(v_scrposy_vdp).w
		clr.l	(v_scrposx_vdp).w
		move.l	d1,-(sp)
		fillVRAM	0,0,$10000	; clear the entirety of VRAM
		move.l	(sp)+,d1
		rts
; End of function VDPSetupGame

; ===========================================================================
VDPSetupArray:
		dc.w $8004				; H-INT disabled
		dc.w $8134			; Mega Drive display, DMA enabled, V-INT enabled
		dc.w $8200+(vram_fg>>10)	; PNT A base: $C000
		dc.w $8300+(vram_window>>10)	; PNT W base: $A000
		dc.w $8400+(vram_bg>>13)	; PNT B base: $E000
		dc.w $8500+(vram_sprites>>9)	; Sprite attribute table base: $F800
		dc.w $8600
		dc.w $8700			; Background palette/color: 0/0
		dc.w $8800
		dc.w $8900
		dc.w $8A00			; H-INT every scanline
		dc.w $8B00			; EXT-INT off, V scroll by screen, H scroll by screen
		dc.w $8C81			; H res 40 cells, no interlace, S/H disabled
		dc.w $8D00+(vram_hscroll>>10)
		dc.w $8E00
		dc.w $8F02			; VRAM pointer increment: $0002
		dc.w $9001			; Scroll table size: 64x32
		dc.w $9100			; Disable window
		dc.w $9200			; Disable window
VDPSetupArray_End:

; Optional development clear before scene art loads. Ordinary loads retain
; unused patterns; plane maps, SAT links and scroll state initialize separately.
Debug_ClearVRAM:
		tst.b	(f_vramclear).w
		beq.s	.return
		move.w	sr,-(sp)
		disable_ints
		fillVRAM	0,0,$10000
		move.w	(sp)+,sr
.return:
		rts

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||


ClearScreen:
		fillVRAM 0, vram_fg, vram_fg+plane_size_64x32 ; clear foreground namespace
		fillVRAM 0, vram_bg, vram_bg+plane_size_64x32 ; clear background namespace
		clr.l	(v_scrposy_vdp).w
		clr.l	(v_scrposx_vdp).w
		jsr	(Init_SpriteTable).l	; S3&K fixed SAT links, initialized only on a clear
		clearRAM v_hscrolltablebuffer,v_hscrolltablebuffer_end_padded
		rts
; End of function ClearScreen

; ---------------------------------------------------------------------------
; Subroutine to transfer a plane map to VRAM
; ---------------------------------------------------------------------------

; control register:
;    CD1 CD0 A13 A12 A11 A10 A09 A08     (D31-D24)
;    A07 A06 A05 A04 A03 A02 A01 A00     (D23-D16)
;     ?   ?   ?   ?   ?   ?   ?   ?      (D15-D8)
;    CD5 CD4 CD3 CD2  ?   ?  A15 A14     (D7-D0)
;
;	A00-A15 - address
;	CD0-CD3 - code
;	CD4 - 1 if VRAM copy DMA mode. 0 otherwise.
;	CD5 - DMA operation
;
;	Bits CD3-CD0:
;	0000 - VRAM read
;	0001 - VRAM write
;	0011 - CRAM write
;	0100 - VSRAM read
;	0101 - VSRAM write
;	1000 - CRAM read
;
; d0 = control register
; d1 = width
; d2 = heigth
; a1 = source address

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; ShowVDPGraphics: PlaneMapToVRAM:
PlaneMapToVRAM_H40:
		lea	(vdp_data_port).l,a6
		move.l	#vdpCommDelta(planeLoc(64,0,1)),d4	; $800000
-		move.l	d0,vdp_control_port-vdp_data_port(a6)	; move d0 to VDP_control_port
		move.w	d1,d3
-		move.w	(a1)+,(a6)	; from source address to destination in VDP
		dbf	d3,-		; next tile
		add.l	d4,d0		; increase destination address by $80 (1 line)
		dbf	d2,--		; next line
		rts
; End of function PlaneMapToVRAM_H40

; ---------------------------------------------------------------------------
; MM: this routine and the table below control what PCM sample plays on the Sega screen
ChangeSegaSound:
		stopZ80
		waitZ80
		move.b	d0,(Z80_RAM+zPCMSound).l
		startZ80
		rts

SegaSndTblEntry	macro	offset,length,pitch
		if pitch<3
			fatal "PCM delay must leave two iterations for the word request check."
		endif
		dc.b	pitch-2,(offset>>15)&$FF
		dc.w	zROMWindow|(offset&$7FFF),length
		endm

SegaSndTbl:
	SegaSndTblEntry	Snd_Sega,Snd_Sega_End-Snd_Sega,$A


; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||
; MM: use these routines to pause/unpause sound
PauseSoundDriver:
		disable_ints
		stopZ80
		waitZ80
		move.b	#1,(Z80_RAM+zPauseRequest).l
		startZ80
		enable_ints
		rts

UnpauseSoundDriver:
		disable_ints
		stopZ80
		waitZ80
		clr.b	(Z80_RAM+zPauseRequest).l
		startZ80
		enable_ints
		rts
; ---------------------------------------------------------------------------

		include	"_inc/PauseGame.asm"

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||
; ---------------------------------------------------------------------------
; Subroutine to load pattern load cues (aka to queue pattern load requests)
; ---------------------------------------------------------------------------

; ARGUMENTS
; d0 = index of PLC list (see ArtLoadCues)

; NewPLC replaces the queue. LoadPLC appends only if the whole list fits.
; Both return d0.w = 0 on success or -1 for an empty or rejected list.
NewPLC:
		movem.l	d1/a1-a2,-(sp)
		move.w	d0,d1			; ClearPLC uses d0/a2
		bsr.w	ClearPLC
		move.w	d1,d0
		bra.s	LoadPLC_Index

; PLCLoad:
LoadPLC:
		movem.l	d1/a1-a2,-(sp)		; Save registers
LoadPLC_Index:
		lea	(ArtLoadCues).l,a1	; Prepare PLC list index
		add.w	d0,d0			; Get pointer to PLC list
		move.w	(a1,d0.w),d0
		moveq	#0,d1
		btst	#0,d0			; odd offset tags a KosM list
		beq.s	.nemesis
		subq.w	#PLCKos_IndexFlag,d0
		bset	#PLCKos_SourceBit,d1
.nemesis:
		lea	(a1,d0.w),a1

		bra.s	LoadPLC_Copy

; Raw callers have already saved a1-a2; keep their untagged-list ABI.
LoadPLC_Raw:
		move.l	d1,-(sp)
		moveq	#0,d1
LoadPLC_Copy:
		move.w	(a1)+,d0		; count minus one
		bmi.s	.reject
		; d1 retains the codec tag in its high byte. Its low word counts
		; possible starts, minus one. A full queue needs no terminator.
		move.w	#(v_plc_buffer_only_end-v_plc_buffer)/6-1,d1
		sub.w	d0,d1
		bmi.s	.reject
		lea	(v_plc_buffer).w,a2
.find:
		tst.l	(a2)
		beq.s	.found
		addq.w	#6,a2
		dbf	d1,.find
.reject:
		moveq	#-1,d0
		bra.s	.end
.found:
		clr.w	d1			; leave only the codec tag
.load:
		move.l	(a1)+,(a2)
		or.l	d1,(a2)+
		move.w	(a1)+,(a2)+
		dbf	d0,.load
		; ClearPLC and ProcessDPLC_Pop already zero every free source.
		moveq	#0,d0
.end:
		movem.l	(sp)+,d1/a1-a2
		rts
; End of function LoadPLC

; ---------------------------------------------------------------------------
; Process the raw art request at the head of the PLC queue.
; Source bit 0 marks a pending DMA batch and is cleared by ProcessDMAQueue.
; Once the last batch has completed ($20 tag, bit 0 clear), remove the request.
; Limit each batch to the gameplay PLC tile budget.
RunPLC_RawArt:
		btst	#0,(v_plc_buffer+3).w
		bne.w	ProcessDPLC_Done
		btst	#PLCRaw_TagBit,(v_plc_buffer).w
		bne.s	.submit
		bsr.w	ProcessDPLC_Pop
		bra.w	RunPLC_RAM
.submit:
		movem.l	d1-d5/a1,-(sp)
		move.w	sr,-(sp)
		disable_ints
		; The DMA routine can truncate a boundary-split upload with one slot.
		; Reserve both possible entries under the same IRQ mask as publication.
		cmpi.w	#VDP_Command_Buffer_Slot-2*DMAEntry.len,(VDP_Command_Buffer_Slot).w
		bhi.w	.restore
		moveq	#0,d3
		move.b	(v_plc_buffer).w,d3
		andi.w	#$3F,d3
		lsl.w	#5,d3
		move.w	(v_plc_buffer+4).w,d2
		move.w	d2,d0
		andi.w	#$1F,d0
		or.w	d0,d3
		addq.w	#1,d3
		andi.w	#$FFE0,d2
		move.w	d3,d4
		cmpi.w	#MCD_PLCTilesLevel,d3
		bls.s	.count
		moveq	#MCD_PLCTilesLevel,d3
.count:
		sub.w	d3,d4		; remaining tiles after this batch
		move.w	d3,d5
		lsl.w	#4,d3		; DMA length in words
		move.l	(v_plc_buffer).w,d1
		andi.l	#$FFFFFF,d1
		bsr.w	QueueDMATransfer
		tst.w	d4
		beq.s	.final
		lsl.w	#5,d5		; advance both byte addresses
		moveq	#0,d0
		move.w	d5,d0
		add.l	d0,(v_plc_buffer).w
		add.w	d5,(v_plc_buffer+4).w
		andi.w	#$FFE0,(v_plc_buffer+4).w
		subq.w	#1,d4
		move.w	d4,d0
		lsr.w	#5,d0
		ori.b	#PLCRaw_Tag,d0
		move.b	d0,(v_plc_buffer).w
		andi.w	#$1F,d4
		or.w	d4,(v_plc_buffer+4).w
		bra.s	.pending
.final:
		move.b	#PLCRaw_Final,(v_plc_buffer).w
.pending:
		bset	#0,(v_plc_buffer+3).w
.restore:
		move.w	(sp)+,sr
		movem.l	(sp)+,d1-d5/a1
		rts

; Tagged KosM requests retain their staging entry until the module DMA has
; passed a VBlank. Existing callers can still wait on v_plc_buffer. No decoder
; runs in an IRQ, and admission waits for the module queue to be empty, so an
; event cannot overflow the module queue or overtake an earlier level request.
; Source high byte: KosM/submitted/drain flags, then the low five VInt bits.
; The 24-bit source address is intact; only the scheduler owns its tag byte.
RunPLC_KosModule:
		btst	#PLCKos_SubmittedBit,(v_plc_buffer).w
		bne.s	.active
		tst.w	(Kos_modules_left).w
		bne.s	.return
		move.l	(v_plc_buffer).w,d0
		andi.l	#$FFFFFF,d0
		movea.l	d0,a1
		move.w	(v_plc_buffer+4).w,d2
		bsr.w	Queue_Kos_Module
		bset	#PLCKos_SubmittedBit,(v_plc_buffer).w
.return:	rts
.active:
		tst.w	(Kos_modules_left).w
		bne.s	.return
		btst	#PLCKos_DrainBit,(v_plc_buffer).w
		bne.s	.draining
		move.b	(Vint_runcount+3).w,d0
		andi.b	#PLCKos_FrameMask,d0
		ori.b	#PLCKos_DrainFlags,d0
		move.b	d0,(v_plc_buffer).w	; remember the final DMA's VInt, including loading screens
		rts
.draining:
		move.b	(Vint_runcount+3).w,d0
		sub.b	(v_plc_buffer).w,d0
		andi.b	#PLCKos_FrameMask,d0
		beq.s	.return		; repeated calls in one frame cannot retire it
		bsr.w	ProcessDPLC_Pop
		bra.w	RunPLC_RAM

; Clear the pattern load queue and its decompressor state.
ClearPLC:
		clr.w	(MCD_PLCPrepared).l
		lea	(v_plc_buffer).w,a2
		moveq	#bytesToLcnt(v_plc_buffer_end-v_plc_buffer),d0

.clear:
		clr.l	(a2)+
		dbf	d0,.clear
		rts
; End of function ClearPLC


; ---------------------------------------------------------------------------
; Subroutine to use graphics listed in a pattern load cue
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; RunPLC:
RunPLC_RAM:
		tst.l	(v_plc_buffer).w
		beq.s	ProcessDPLC_Done
		bmi.w	RunPLC_KosModule
		tst.b	(v_plc_buffer).w
		bne.w	RunPLC_RawArt
		tst.w	(v_plc_patternsleft).w
		bne.s	ProcessDPLC_Done
		tst.w	(v_plc_framepatternsleft).w
		bne.s	ProcessDPLC_Done
		movea.l	(v_plc_buffer).w,a0
		lea	(MCD_DecompPLC_Sub).l,a1
		bsr.w	MCD_InitPLC
		move.w	(a0),d0
		andi.w	#$7FFF,d0
		move.w	d0,(v_plc_patternsleft).w
		rts

; Foreground prepared/queued the art. ProcessDMAQueue has consumed it before
; this VBlank bookkeeping runs. No decoder or CD wait executes in an IRQ.
ProcessDPLC:
ProcessDPLC2:
		tst.w	(v_plc_framepatternsleft).w
		beq.s	ProcessDPLC_Done
		clr.w	(v_plc_framepatternsleft).w
		tst.w	(v_plc_patternsleft).w
		bne.s	ProcessDPLC_Done

ProcessDPLC_Pop:
		lea	(v_plc_buffer).w,a0
		moveq	#bytesToLcnt(v_plc_buffer_only_end-v_plc_buffer-6),d0

loc_17D2:
		move.l	6(a0),(a0)+
		dbf	d0,loc_17D2
	if (v_plc_buffer_only_end-v_plc_buffer-6)&2
		move.w	6(a0),(a0)
	endif
		clr.l	(v_plc_buffer_only_end-6).w

ProcessDPLC_Done:
		rts
; End of function ProcessDPLC


; ---------------------------------------------------------------------------
; Subroutine to execute a pattern load cue directly from the ROM
; rather than loading them into the queue first
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||



QuickPLC:
		move.w	(a1)+,d1
.load:
		movea.l	(a1)+,a0
		move.w	(a1)+,d2
		bsr.w	NemDec
		dbf	d1,.load
		rts
; End of function QuickPLC

; ===========================================================================

; ===========================================================================
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||


KosPlusArt_To_VDP:
		movea.l	a1,a3		; a1 will be changed by KosPlusDec, so we're backing it up to a3
		bsr.s	KosPlusDec
		move.l	a3,d1		; move the backed-up a1 to d1
		andi.l	#$FFFFFF,d1	; d1 will be used in the DMA transfer as the Source Address
		move.l	a1,d3		; move end address of decompressed art to d3
		sub.l	a3,d3		; subtract 'start address of decompressed art' from 'end address of decompressed art', giving you the size of the decompressed art
		lsr.l	#1,d3		; divide size of decompressed art by two, d3 will be used in the DMA transfer as the Transfer Length (size/2)
		move.w	a2,d2		; move VRAM address to d2, d2 will be used in the DMA transfer as the Destination Address
		movea.l	a1,a3		; backup a1, this allows the same address to be used by multiple calls to KosPlusArt_To_VDP without constant redefining
		bsr.w	QueueDMATransfer	; transfer *Transfer Length* of data from *Source Address* to *Destination Address*
		movea.l	a3,a1		; restore a1
		rts
; ===========================================================================
		include "_inc/Mega CD Decompression Jobs.asm"
		include "_inc/DMA Queue.asm"
		include "_inc/Mega CD.asm"
; ===========================================================================

; ---------------------------------------------------------------------------
; Subroutine to queue Moduled Kosinski PLCs per act
; ---------------------------------------------------------------------------

LoadKosPLC:
		lea	(KosMLoadCues).l,a6
		moveq	#0,d0
		move.w	(Current_ZoneAndAct).w,d0
		ror.b	#2,d0
		lsr.w	#5,d0
		adda.w	(a6,d0.w),a6

; Direct callers pass an untagged Kosinski+ module list in a6.
QuickKosPLC:
		move.w	(a6)+,d6		; count minus one
		bmi.s	.exit
.loop:
		movea.l	(a6)+,a1
		move.w	(a6)+,d2
		bsr.s	Queue_Kos_Module
		dbf	d6,.loop
.exit:
		rts
; End of function LoadKosPLC
; ---------------------------------------------------------------------------

; ===========================================================================
		include "_inc/KosinkiPlus_Moduled.asm"

; ===========================================================================
; ---------------------------------------------------------------------------
; Subroutine to fade in from black
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; Pal_FadeTo:
Pal_FadeFromBlack:
		move.w	#$3F,(v_pfade_start).w
Pal_FadeFromBlack2:
		moveq	#cBlack,d1
		bra.s	Pal_FadeFill
Pal_MakeWhite:
		move.w	#$3F,(v_pfade_start).w
		move.w	#cWhite,d1
Pal_FadeFill:
		moveq	#0,d0
		lea	(v_palette).w,a0
		move.b	(v_pfade_start).w,d0
		adda.w	d0,a0
		move.b	(v_pfade_size).w,d0
		tst.b	(Water_flag).w
		bne.s	.water
.dry:
		move.w	d1,(a0)+
		dbf	d0,.dry
		bra.s	Pal_FadeFromCurrent
.water:
		move.w	d1,(v_palette_water-v_palette)(a0)
		move.w	d1,(a0)+
		dbf	d0,.water

; Simultaneous RGB, inspired by MarkeyJester's improved fading guide.
; Seven DAC steps, three VBlanks each, plus final transfer = 22 frames.
; Delay smaller component changes so they converge on the same last step.
; Also handles a prepared palette (e.g. the title-card yellow) safely.
Pal_FadeFromCurrent:
		moveq	#14,d4
.loop:
		bsr.w	Pal_FadeWait3
		bsr.w	Pal_FadeInTimed
		subq.w	#2,d4
		bne.s	.loop
		bra.w	Pal_FadeWait1

Pal_FadeToBlack:
		move.w	#$3F,(v_pfade_start).w
		moveq	#6,d4
.loop:
		bsr.w	Pal_FadeWait3
		bsr.w	Pal_FadeOut
		dbf	d4,.loop
		bra.w	Pal_FadeWait1

Pal_MakeFlash:
		move.w	#$3F,(v_pfade_start).w
		moveq	#6,d4
.loop:
		bsr.w	Pal_FadeWait3
		bsr.w	Pal_ToWhite
		dbf	d4,.loop
		bra.w	Pal_FadeWait1

Pal_FadeWait3:
		bsr.s	Pal_FadeWait1
		bsr.w	Pal_FadeWait1	; adjacent target cannot use zero short displacement
Pal_FadeWait1:
		move.w	#Vint_Fade,(v_vbla_routine).w
		bsr.w	WaitForVint
		bra.w	RunPLC_RAM

; One step over the requested palette range. Target-based updates skip
; the underwater bank on dry levels; outward fades retain the old behavior.
; d4 is the remaining component distance (14,12,...,2) for timed updates.
Pal_FadeIn:
Pal_WhiteToBlack:
		lea	(Pal_TransitionRGB).l,a2
		bra.s	Pal_FadeTowardRange
Pal_FadeInTimed:
		lea	Pal_FadeTowardTimed(pc),a2
Pal_FadeTowardRange:
		move.l	d4,-(sp)
		bsr.s	Pal_FadeNormalRange
		tst.b	(Water_flag).w
		beq.s	.return
		bsr.s	Pal_FadeWaterRange
.return:
		move.l	(sp)+,d4
		rts

Pal_FadeOut:
		lea	Pal_DecColor(pc),a2
		bra.s	Pal_FadeOutRange
Pal_ToWhite:
		lea	Pal_AddColor2(pc),a2
Pal_FadeOutRange:
		bsr.s	Pal_FadeNormalRange
		bra.s	Pal_FadeWaterRange

Pal_FadeNormalRange:
		lea	(v_palette).w,a0
		lea	(v_palette_fading).w,a1
		bra.s	Pal_FadeRange
Pal_FadeWaterRange:
		lea	(v_palette_water).w,a0
		lea	(v_palette_water_fading).w,a1
Pal_FadeRange:
		moveq	#0,d0
		move.b	(v_pfade_start).w,d0
		adda.w	d0,a0
		adda.w	d0,a1
		move.b	(v_pfade_size).w,d0
.loop:
		jsr	(a2)
		dbf	d0,.loop
		rts

; Move each component one DAC step toward its target only when the
; remaining distance requires it. Callback preserves d0/d4/d7/a2.
; d4 = threshold for red, d6 = scaled threshold for green/blue.
Pal_FadeTowardTimed:
		move.w	(a1)+,d1
		move.w	(a0),d2
		move.w	d1,d3
		andi.w	#$E,d3
		move.w	d2,d5
		andi.w	#$E,d5
		sub.w	d5,d3
		cmp.w	d4,d3
		bge.s	.red_up
		neg.w	d3
		cmp.w	d4,d3
		blt.s	.green
		subq.w	#$2,d2
		bra.s	.green
.red_up:
		addq.w	#$2,d2
.green:
		move.w	d4,d6
		lsl.w	#4,d6
		move.w	d1,d3
		andi.w	#$E0,d3
		move.w	d2,d5
		andi.w	#$E0,d5
		sub.w	d5,d3
		cmp.w	d6,d3
		bge.s	.green_up
		neg.w	d3
		cmp.w	d6,d3
		blt.s	.blue
		subi.w	#$20,d2
		bra.s	.blue
.green_up:
		addi.w	#$20,d2
.blue:
		lsl.w	#4,d6
		move.w	d1,d3
		andi.w	#$E00,d3
		move.w	d2,d5
		andi.w	#$E00,d5
		sub.w	d5,d3
		cmp.w	d6,d3
		bge.s	.blue_up
		neg.w	d3
		cmp.w	d6,d3
		blt.s	.store
		subi.w	#$200,d2
		bra.s	.store
.blue_up:
		addi.w	#$200,d2
.store:
		move.w	d2,(a0)+
		rts

; Decrease all nonzero components by one DAC step without inter-channel
; borrow. OR-fold the three bits of each component onto its low bit.
Pal_DecColor:
		move.w	(a0),d2
		move.w	d2,d1
		lsr.w	#2,d1
		or.w	d2,d1
		move.w	d1,d3
		lsr.w	#1,d3
		or.w	d3,d1
		andi.w	#$222,d1
		sub.w	d1,d2
		move.w	d2,(a0)+
		rts

; Complement each valid MD component, then find the channels with room to
; increase. The resulting increment mask cannot carry into another channel.
Pal_AddColor2:
		move.w	(a0),d2
		move.w	d2,d1
		eori.w	#$EEE,d1
		move.w	d1,d3
		lsr.w	#2,d3
		or.w	d3,d1
		move.w	d1,d3
		lsr.w	#1,d3
		or.w	d3,d1
		andi.w	#$222,d1
		add.w	d1,d2
		move.w	d2,(a0)+
		rts


; ===========================================================================
; ---------------------------------------------------------------------------
; Subroutines to load main palettes into the fading buffer.
; These get displayed once PaletteFadeIn/PaletteWhiteIn is called.

; input:
; d0 = index number for palette
; ---------------------------------------------------------------------------

; Select a destination bank, then share the descriptor lookup and copy.
; Legacy entry labels remain for existing callers; new callers can supply a3
; directly to PalLoad. d0.w = palette ID, a3 = destination palette base.
; Clobbers d0.w, d7.w, a1-a3 (as before); other registers are preserved.
PalLoad1:
PalLoad_Fade:
		lea	(v_palette_fading).w,a3
		bra.s	PalLoad
PalLoad3_Water:
PalLoad_Water:
		lea	(v_palette_water).w,a3
		bra.s	PalLoad
PalLoad4_Water:
PalLoad_WaterFade:
		lea	(v_palette_water_fading).w,a3
		bra.s	PalLoad
PalLoad2:
PalLoad_Immediate:
		lea	(v_palette).w,a3
PalLoad:
		lea	PalPointers(pc),a1
		lsl.w	#3,d0
		adda.w	d0,a1
		movea.l	(a1)+,a2	; ROM palette
		adda.w	(a1)+,a3	; byte offset within selected palette bank
		move.w	(a1)+,d7	; longword count minus one
.loop:
		move.l	(a2)+,(a3)+
		dbf	d7,.loop
		rts
; ===========================================================================

		include	"_inc/Palette Pointers.asm"

; ===========================================================================
		include	"_inc/PaletteCycle.asm"
; ---------------------------------------------------------------------------

Pal_Sega1:	binclude "palette/Sega1.bin"
		even
Pal_Sega2:	binclude "palette/Sega2.bin"
		even
Pal_HTZCyc1:	binclude "palette/Hill Top Lava.bin"
		even
Pal_HTZCyc2:	binclude "palette/Hill Top Lava Delay.bin"
		even
Pal_GHZCyc:	binclude "palette/GHZ Water.bin"
		even
Pal_EHZCyc:	binclude "palette/EHZ Water.bin"
		even
Pal_EHZ2PPCyc:	binclude "palette/EHZ2 PP Water.bin"
		even
Pal_CPZCyc1:	binclude "palette/CPZ Cycle 1.bin"
		even
Pal_CPZCyc2:	binclude "palette/CPZ Cycle 2.bin"
		even
Pal_CPZCyc3:	binclude "palette/CPZ Cycle 3.bin"
		even
Pal_MTZCyc1:	binclude "palette/MTZ Cycle 1.bin"
		even
Pal_MTZCyc2:	binclude "palette/MTZ Cycle 2.bin"
		even
Pal_MTZCyc3:	binclude "palette/MTZ Cycle 3.bin"
		even
Pal_HPZCyc1:	binclude "palette/HPZ Water Cycle.bin"
		even
Pal_HPZCyc2:	binclude "palette/HPZ Underwater Cycle.bin"
		even
Pal_WZCyc:	binclude "palette/WZ Cycle.bin"
		even
; ---------------------------------------------------------------------------
; Subroutine to perform vertical synchronization
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; DelayProgram:
WaitForVint:
		tst.b	(Music_BusSignal).l
		beq.s	+
		cmpi.b	#Music_LookaheadSignal,(Music_BusSignal).l
		beq.s	+
		bsr.w	Music_ServiceSave
+
		bsr.w	Music_Prepare
		movem.l	d0-d3/a1,-(sp)	; callers retain loop counters across the wait
		tst.b	(MCD_dma_pending).w
		bne.s	.dmaOwnsWordRAM
		jsr	(MCD_BeginTerrainJob).l
.dmaOwnsWordRAM:
		jsr	(MCD_FinishTerrainJob).l
		jsr	(MCD_PublishDecompressionDMA).l
		movem.l	(sp)+,d0-d3/a1
		disable_ints
		; Active terrain leaves PRG RAM on CD throughout the frame.
		move.b	#1,(MCD_SubControl+1).l
		lea	(v_vbla_counter).w,a0
		move.b	#1,(a0)
		enable_ints

.wait:
		tst.b	(a0)
		bmi.s	.frameReady
		tst.b	(Music_BusSignal).l
		beq.s	.wait
		bsr.w	Music_ServiceSave
		bra.s	.wait
.frameReady:
		clr.b	(a0)
		rts
; End of function WaitForVint

	include "_inc/Music Streaming.asm"

; ---------------------------------------------------------------------------
; Subroutine to generate a pseudo-random number in d0
; d0 = (RNG & $FFFF0000) | ((RNG*41 & $FFFF) + ((RNG*41 & $FFFF0000) >> 16))
; RNG = ((RNG*41 + ((RNG*41 & $FFFF) << 16)) & $FFFF0000) | (RNG*41 & $FFFF)
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; PseudoRandomNumber:
RandomNumber:
		move.l	(v_random).w,d1
		bne.s	+
		move.l	#$2A6D365A,d1
+		; set the high word of d0 to be the high word of the RNG
		; and multiply the RNG by 41
		move.l	d1,d0
		asl.l	#2,d1
		add.l	d0,d1
		asl.l	#3,d1
		add.l	d0,d1
		; add the low word of the RNG to the high word of the RNG
		; and set the low word of d0 to be the result
		move.w	d1,d0
		swap	d1
		add.w	d1,d0
		move.w	d0,d1
		swap	d1
		move.l	d1,(v_random).w
		rts
; End of function RandomNumber

; ---------------------------------------------------------------------------
; Subroutine to calculate sine and cosine of an angle
; d0 = input byte = angle (360 degrees == 256)
; d0 = output word = 255 * sine(angle)
; d1 = output word = 255 * cosine(angle)
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||


CalcSine:
		andi.w	#$FF,d0
		add.w	d0,d0
		addi.w	#$80,d0
		move.w	Sine_Data(pc,d0.w),d1		; cos
		subi.w	#$80,d0
		move.w	Sine_Data(pc,d0.w),d0		; sin
		rts
; End of function CalcSine

; ===========================================================================
Sine_Data:	binclude "misc/sinewave.bin"
		even
; -------------------------------------------------------------------------
; 2-argument arctangent (angle between (0,0) and (x,y))
; Based on http://codebase64.org/doku.php?id=base:8bit_atan2_8-bit_angle
; -------------------------------------------------------------------------
; PARAMETERS:
; 	d1.w - X value
; 	d2.w - Y value
; RETURNS:
; 	d0.b - 2-argument arctangent value (angle between (0,0) and (x,y))
; -------------------------------------------------------------------------

CalcAngle:
		moveq	#0,d0				; Default to bottom right quadrant
		tst.w	d1				; Is the X value negative?
		beq.s	CalcAngle_XZero			; If the X value is zero, branch
		bpl.s	CalcAngle_CheckY		; If not, branch
		neg.w	d1				; If so, get the absolute value
		moveq	#4,d0				; Shift to left quadrant

CalcAngle_CheckY:
		tst.w	d2				; Is the Y value negative?
		beq.s	CalcAngle_YZero			; If the Y value is zero, branch
		bpl.s	CalcAngle_CheckOctet		; If not, branch
		neg.w	d2				; If so, get the absolute value
		addq.b	#2,d0				; Shift to top quadrant

CalcAngle_CheckOctet:
		cmp.w	d2,d1				; Are we horizontally closer to the center?
		bcc.s	CalcAngle_Divide		; If not, branch
		exg.l	d1,d2				; If so, divide Y from X instead
		addq.b	#1,d0				; Use octant that's horizontally closer to the center

CalcAngle_Divide:
		move.w	d1,-(sp)			; Shrink X and Y down into bytes
		moveq	#0,d3
		move.b	(sp)+,d3
		move.b	WordShiftTable(pc,d3.w),d3
		lsr.w	d3,d1
		lsr.w	d3,d2

		lea	Log2Table(pc),a2		; Perform logarithmic division
		move.b	(a2,d2.w),d2
		sub.b	(a2,d1.w),d2
		bne.s	CalcAngle_GetAtan2Val
		move.w	#$FF,d2				; Edge case where X and Y values are too close for the division to handle

CalcAngle_GetAtan2Val:
		lea	Atan2Table(pc),a2		; Get atan2 value
		move.b	(a2,d2.w),d2
		move.b	OctantAdjust(pc,d0.w),d0
		eor.b	d2,d0
		rts

; -------------------------------------------------------------------------

CalcAngle_YZero:
		tst.b	d0				; Was the X value negated?
		beq.s	CalcAngle_End			; If not, branch (d0 is already 0, so no need to set it again on branch)
		moveq	#$FFFFFF80,d0			; 180 degrees

CalcAngle_End:
		rts

CalcAngle_XZero:
		tst.w	d2				; Is the Y value negative?
		bmi.s	CalcAngle_XZeroYNeg		; If so, branch
		moveq	#$40,d0				; 90 degrees
		rts

CalcAngle_XZeroYNeg:
		moveq	#$FFFFFFC0,d0			; 270 degrees
		rts

; -------------------------------------------------------------------------

OctantAdjust:
		dc.b	%00000000			; +X, +Y, |X|>|Y|
		dc.b	%00111111			; +X, +Y, |X|<|Y|
		dc.b	%11111111			; +X, -Y, |X|>|Y|
		dc.b	%11000000			; +X, -Y, |X|<|Y|
		dc.b	%01111111			; -X, +Y, |X|>|Y|
		dc.b	%01000000			; -X, +Y, |X|<|Y|
		dc.b	%10000000			; -X, -Y, |X|>|Y|
		dc.b	%10111111			; -X, -Y, |X|<|Y|
		even

WordShiftTable:
		dc.b	$00, $01, $02, $02, $03, $03, $03, $03, $04, $04, $04, $04, $04, $04, $04, $04
		dc.b	$05, $05, $05, $05, $05, $05, $05, $05, $05, $05, $05, $05, $05, $05, $05, $05
		dc.b	$06, $06, $06, $06, $06, $06, $06, $06, $06, $06, $06, $06, $06, $06, $06, $06
		dc.b	$06, $06, $06, $06, $06, $06, $06, $06, $06, $06, $06, $06, $06, $06, $06, $06
		dc.b	$07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07
		dc.b	$07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07
		dc.b	$07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07
		dc.b	$07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07
		even

Log2Table:
		dc.b	$00, $00, $1F, $32, $3F, $49, $52, $59, $5F, $64, $69, $6E, $72, $75, $79, $7C
		dc.b	$7F, $82, $84, $87, $89, $8C, $8E, $90, $92, $94, $95, $97, $99, $9A, $9C, $9E
		dc.b	$9F, $A0, $A2, $A3, $A4, $A6, $A7, $A8, $A9, $AA, $AC, $AD, $AE, $AF, $B0, $B1
		dc.b	$B2, $B3, $B4, $B5, $B5, $B6, $B7, $B8, $B9, $BA, $BA, $BB, $BC, $BD, $BE, $BE
		dc.b	$BF, $C0, $C0, $C1, $C2, $C2, $C3, $C4, $C4, $C5, $C6, $C6, $C7, $C8, $C8, $C9
		dc.b	$C9, $CA, $CA, $CB, $CC, $CC, $CD, $CD, $CE, $CE, $CF, $CF, $D0, $D0, $D1, $D1
		dc.b	$D2, $D2, $D3, $D3, $D4, $D4, $D5, $D5, $D5, $D6, $D6, $D7, $D7, $D8, $D8, $D8
		dc.b	$D9, $D9, $DA, $DA, $DA, $DB, $DB, $DC, $DC, $DC, $DD, $DD, $DE, $DE, $DE, $DF
		dc.b	$DF, $DF, $E0, $E0, $E0, $E1, $E1, $E1, $E2, $E2, $E2, $E3, $E3, $E3, $E4, $E4
		dc.b	$E4, $E5, $E5, $E5, $E6, $E6, $E6, $E7, $E7, $E7, $E8, $E8, $E8, $E8, $E9, $E9
		dc.b	$E9, $EA, $EA, $EA, $EA, $EB, $EB, $EB, $EC, $EC, $EC, $EC, $ED, $ED, $ED, $ED
		dc.b	$EE, $EE, $EE, $EE, $EF, $EF, $EF, $F0, $F0, $F0, $F0, $F1, $F1, $F1, $F1, $F1
		dc.b	$F2, $F2, $F2, $F2, $F3, $F3, $F3, $F3, $F4, $F4, $F4, $F4, $F5, $F5, $F5, $F5
		dc.b	$F5, $F6, $F6, $F6, $F6, $F7, $F7, $F7, $F7, $F7, $F8, $F8, $F8, $F8, $F8, $F9
		dc.b	$F9, $F9, $F9, $F9, $FA, $FA, $FA, $FA, $FA, $FB, $FB, $FB, $FB, $FB, $FC, $FC
		dc.b	$FC, $FC, $FC, $FD, $FD, $FD, $FD, $FD, $FE, $FE, $FE, $FE, $FE, $FE, $FF, $FF
		even

Atan2Table:
		dc.b	$00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
		dc.b	$00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
		dc.b	$00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
		dc.b	$00, $00, $00, $00, $00, $00, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01
		dc.b	$01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01
		dc.b	$01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01
		dc.b	$01, $01, $01, $01, $01, $01, $01, $01, $01, $02, $02, $02, $02, $02, $02, $02
		dc.b	$02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02
		dc.b	$03, $03, $03, $03, $03, $03, $03, $03, $03, $03, $03, $03, $03, $03, $03, $03
		dc.b	$04, $04, $04, $04, $04, $04, $04, $04, $04, $04, $04, $05, $05, $05, $05, $05
		dc.b	$05, $05, $05, $05, $05, $06, $06, $06, $06, $06, $06, $06, $06, $07, $07, $07
		dc.b	$07, $07, $07, $08, $08, $08, $08, $08, $08, $09, $09, $09, $09, $09, $09, $0A
		dc.b	$0A, $0A, $0A, $0B, $0B, $0B, $0B, $0B, $0C, $0C, $0C, $0C, $0D, $0D, $0D, $0D
		dc.b	$0E, $0E, $0E, $0F, $0F, $0F, $0F, $10, $10, $10, $11, $11, $11, $12, $12, $12
		dc.b	$13, $13, $13, $14, $14, $14, $15, $15, $16, $16, $16, $17, $17, $17, $18, $18
		dc.b	$19, $19, $1A, $1A, $1A, $1B, $1B, $1C, $1C, $1C, $1D, $1D, $1E, $1E, $1F, $1F
		even
; ===========================================================================
; ---------------------------------------------------------------------------
; Sega logo
; ---------------------------------------------------------------------------

SegaScreen:
		clr.b	(f_lockctrl).w
		move.w	#CmdID_Stop,d0
		bsr.w	PlaySound_Special
		bsr.w	ClearPLC
		bsr.w	Pal_FadeToBlack
		disable_ints
		lea	(vdp_control_port).l,a6
		move.w	#$8000+4,(a6)	; use 8-colour mode
		move.w	#$8200+(vram_fg>>10),(a6) ; set foreground nametable address
		move.w	#$8400+(vram_bg>>13),(a6) ; set background nametable address
		move.w	#$8700,(a6)	; set background colour (palette entry 0)
		setHScrollMode HScroll_Plane
		move.w	#$8C00+$81,(a6)
		sf	(f_wtr_state).w
		move.w	(v_vdp_buffer1).w,d0
		andi.b	#$BF,d0
		move.w	d0,(vdp_control_port).l
		bsr.w	ClearScreen
		move.w	#ArtTile_Sega_Tiles*tile_size,d2
		lea	(Nem_SegaLogo).l,a0
		bsr.w	NemDec
		lea	(Chunk_Table).l,a1
		lea	(Eni_SegaLogo).l,a0
		move.w	#make_art_tile(ArtTile_Sega_Tiles,0,0),d0
		bsr.w	EniDec
		copyTilemap	Chunk_Table,vram_bg+$510,24,8
		copyTilemap	Chunk_Table+$180,vram_fg,40,28
		tst.b	(v_megadrive).w			; is console Japanese?
		bmi.s	.loadpal			; if not, branch
		copyTilemap	Chunk_Table+$A40,vram_fg+$53A,3,2 ; hide "TM" with a white rectangle

.loadpal:
		moveq	#palid_SegaBG,d0
		bsr.w	PalLoad2
		move.w	#-$A,(v_pcyc_num).w
		moveq	#0,d0
		move.w	d0,(v_pcyc_time).w
		move.w	d0,(v_pal_buffer+$12).w
		move.w	d0,(v_pal_buffer+$10).w
		move.w	(v_vdp_buffer1).w,d0
		ori.b	#$40,d0
		move.w	d0,(vdp_control_port).l

Sega_WaitPalette:
		move.w	#Vint_SEGA,(v_vbla_routine).w
		bsr.w	WaitForVint
		bsr.w	PalCycle_Sega
		bne.s	Sega_WaitPalette
	;	moveq	#0,d0	; unnecessary, at least according to tests so far
		bsr.w	ChangeSegaSound
		move.w	#CmdID_SegaSound,d0
		bsr.w	PlaySound
		move.w	#Vint_SEGA,(v_vbla_routine).w
		bsr.w	WaitForVint
		move.w	#100,(v_generictimer).w

Sega_WaitEnd:
		move.w	#Vint_PCM,(v_vbla_routine).w
		bsr.w	WaitForVint
		tst.w	(v_generictimer).w
		beq.s	Sega_GoToTitleScreen
		move.b	(v_jpadpress1).w,d0	; is Start button pressed?
		or.b	(v_jpadpress2).w,d0	; (either player)
		andi.b	#btnStart,d0
		beq.s	Sega_WaitEnd

Sega_GoToTitleScreen:
		move.w	#TitleScreen,(v_gamemode).w
		rts
; ===========================================================================

TitleScreen:
		clr.b	(Starpost_BonusActive).l ; abandoning a stage starts a new run
		bsr.w	ResetMusicTempo
		move.w	#CmdID_Stop,d0
		bsr.w	PlaySound_Special ; stop music
		bsr.w	ClearPLC
		bsr.w	Pal_FadeToBlack
		disable_ints
		lea	(vdp_control_port).l,a6
		move.w	#$8000+4,(a6)	; 8-colour mode
		move.w	#$8200+(vram_fg>>10),(a6) ; set foreground nametable address
		move.w	#$8400+(vram_bg>>13),(a6) ; set background nametable address
		move.w	#$9001,(a6)	; 64-cell hscroll size
		move.w	#$9200,(a6)	; window vertical position
		setHScrollMode HScroll_Line
		move.w	#$8700,(a6)	; backdrop: terrain palette entry 0
		sf	(f_wtr_state).w
		move.w	#$8C00+$81,(a6)	; H res 40 cells, no interlace, S/H disabled
		bsr.w	ClearScreen
		clearRAM v_spritequeue,v_spritequeue_end
		clearRAM v_objspace,v_objend
		clr.w	(Collision_response_list).l
		clearRAM v_levelvariables,v_levelvariables_end
		clearRAM Camera_RAM,Camera_RAM_End
		clearRAM v_palette_fading,v_palette_fading_end

		lea	(Kosp_CreditText).l,a0		; load alphabet
		lea	(Chunk_Table).l,a1
		move.w	#tiles_to_bytes(ArtTile_SonicTeamPresents),a2
		bsr.w	KosPlusArt_To_VDP
		moveq	#palid_SonicTails,d0
		bsr.w	PalLoad1
		move.l	#Credits,(v_sonicteam).w	; load "SONIC TEAM PRESENTS" object
		jsr	(ExecuteObjects).l
		jsr	(Render_Sprites).l
		bsr.w	Pal_FadeFromBlack
		moveq	#30-1,d4	; hold the fully visible credit for half a second (NTSC)
.creditHold:
		move.w	#Vint_Fade,(v_vbla_routine).w
		bsr.w	WaitForVint
		dbf	d4,.creditHold
		; Credits reuse the title's art VRAM; retire them before overwriting it.
		bsr.w	Pal_FadeToBlack
		disable_ints
		clearRAM v_sonicteam,v_sonicteam+object_size
		jsr	(Init_SpriteTable).l
		lea	(Kosp_Title).l,a0
		lea	(Chunk_Table).l,a1
		move.w	#tiles_to_bytes(ArtTile_Title_Foreground),a2
		bsr.w	KosPlusArt_To_VDP
		; Drain each upload before reusing the decompression staging buffer.
		bsr.w	MCD_FlushDecodeDMA
		lea	(Kosp_TitleCharacters).l,a0
		lea	(Chunk_Table).l,a1
		move.w	#tiles_to_bytes(ArtTile_Title_Sonic_And_Tails),a2
		bsr.w	KosPlusArt_To_VDP
		bsr.w	MCD_FlushDecodeDMA
		lea	(Kosp_TitleBackgroundArt).l,a0
		lea	(Chunk_Table).l,a1
		move.w	#tiles_to_bytes(ArtTile_Title_Background),a2
		bsr.w	KosPlusArt_To_VDP
		bsr.w	MCD_FlushDecodeDMA
		move.w	#tiles_to_bytes(ArtTile_Title_MenuFont),a2
		bsr.w	MenuFont_Load

		moveq	#0,d0
		move.b	d0,(v_lastlamp).w
		move.w	d0,(Debug_placement_mode).w
		move.w	d0,(f_demo).w
		move.w	d0,(v_pcyc_time).w
		move.b	d0,(Current_Timezone).w
		move.w	#id_GHZ<<8,(Current_ZoneAndAct).w
		disable_ints
		lea	(Chunk_Table).l,a1
		lea	(Eni_TitleMap).l,a0
		move.w	#make_art_tile(ArtTile_Title_Foreground,0,0),d0
		bsr.w	EniDec
		; Ribbon tips on row 20 must cover the low-priority island sprites.
		lea	(Chunk_Table+20*40*2).l,a1
		moveq	#40-1,d0
.titleRibbonPriority:
		ori.w	#$8000,(a1)+
		dbf	d0,.titleRibbonPriority
		copyTilemap	Chunk_Table,vram_fg,40,28
		lea	(Chunk_Table).l,a1
		lea	(Kosp_TitleBg1).l,a0
		bsr.w	KosPlusDec
		copyTilemap	Chunk_Table,vram_bg,32,28
		lea	(Chunk_Table).l,a1
		lea	(Kosp_TitleBg2).l,a0
		bsr.w	KosPlusDec
		copyTilemap	Chunk_Table,vram_bg+64,32,28
		jsr	(TitlePalette_Prepare).l
		clr.b	(Debug_mode_flag).w
		move.w	#-1,(Player_option).w	; blinking prompt, not an open selector
		move.w	#640,(v_generictimer).w
		clr.b	(v_jpadpress1).w
		clr.b	(v_jpadpress2).w
		move.l	#TitleEmblem,(v_titleemblem).w
		move.l	#TitleSonicTails,(v_titlesonic).w
		jsr	(ExecuteObjects).l
		jsr	(Render_Sprites).l
		moveq	#plcid_Main,d0
		bsr.w	NewPLC
	;	move.w	#id_EHZ<<8,(Current_ZoneAndAct).w
		moveq	#0,d0
		move.w	d0,(v_title_dcount).w
		move.w	d0,(v_title_ccount).w
		move.w	d0,(Sonic_Pos_Record_Buf).w
		move.w	#4,(Sonic_Pos_Record_Index).w
		move.w	(v_vdp_buffer1).w,d0
		ori.b	#$40,d0
		move.w	d0,(vdp_control_port).l
		bsr.w	Pal_FadeFromBlack

TitleScreen_Loop:
		move.w	#Vint_Title,(v_vbla_routine).w
		bsr.w	WaitForVint
		jsr	(ExecuteObjects).l
		jsr	(Deform_TitleScreen).l
		jsr	(Render_Sprites).l
		jsr	(TitleIslands_Append).l
		jsr	(TitleIntro_ApplyMask).l
		bsr.w	RunPLC_RAM
		tst.w	(Player_option).w
		bmi.s	Title_Cheat_Read
		jmp	(TitleMenu_TitleControls).l
Title_Cheat_Read:
		lea	(LvlSelCode).l,a0
		move.w	(v_title_dcount).w,d0
		adda.w	d0,a0
		move.b	(v_jpadpress1).w,d0
		andi.b	#$F,d0
		cmp.b	(a0),d0
		bne.s	Title_Cheat_NoMatch
		addq.w	#1,(v_title_dcount).w
		tst.b	d0
		bne.s	Title_Cheat_CountC
Title_Cheat_Unlock:
		move.w	(v_title_ccount).w,d1
		lsr.w	#1,d1
		andi.w	#3,d1
		beq.s	Title_Cheat_LevelSelect
		cmpi.w	#1,d1
		beq.s	Title_Cheat_SlowMotion
		tst.b	(v_megadrive).w
		bpl.s	Title_Cheat_CountC
Title_Cheat_SlowMotion:
		move.b	#1,(f_slomocheat).w
		bra.s	Title_Cheat_PlayRing
Title_Cheat_LevelSelect:
		move.b	#1,(f_levselcheat).w
Title_Cheat_PlayRing:
		move.w	#SndID_Ring,d0
		bsr.w	PlaySound_Special
		bra.s	Title_Cheat_CountC
; ---------------------------------------------------------------------------

Title_Cheat_NoMatch:
		tst.b	d0
		beq.s	Title_Cheat_CountC
		cmpi.w	#9,(v_title_dcount).w
		beq.s	Title_Cheat_CountC
		clr.w	(v_title_dcount).w

Title_Cheat_CountC:
		move.b	(v_jpadpress1).w,d0
		andi.b	#btnC,d0
		beq.s	Title_Cheat_NoC
		addq.w	#1,(v_title_ccount).w

Title_Cheat_NoC:
		tst.w	(v_generictimer).w
		beq.w	PrepareDemo
		tst.b	(v_titlesonic+TitleIntro_Complete).w
		beq.w	TitleScreen_Loop
		move.b	(v_jpadpress1).w,d0
		or.b	(v_jpadpress2).w,d0
		andi.b	#btnStart,d0
		beq.w	TitleScreen_Loop

Title_StartMenu:
		jmp	(TitleMenu_OpenTitle).l

PlayLevel:
		move.w	#Level,(v_gamemode).w
		bsr.s	NewGame_ResetProgress
		move.w	#CmdID_FadeOut,d0
		bra.w	PlaySound_Special

; Initialize once, before either the first act or the selected opening board.
NewGame_ResetProgress:
		clr.w	(TimeWarp_Target).l	; no pending travel or generator state on a new game
		move.b	#3,(v_lives).w
		moveq	#0,d0
		move.w	d0,(v_rings).w
		move.l	d0,(v_time).w
		move.l	d0,(v_score).w
		move.b	d0,(v_lastbonus).w
		move.b	d0,(v_bsph_super_mask).w
		move.b	d0,(v_bsph_entry).w
		move.w	d0,(BSph_CompletedCount).l	; new campaign, old IDs now unreachable
	;	move.b	d0,(v_lastspecial).w	; TODO
		move.b	d0,(v_emeralds).w
		move.l	d0,(v_emldlist).w
		move.l	d0,(v_emldlist+4).w
		move.b	d0,(v_continues).w
		move.l	#5000,(v_scorelife).w
		rts
; ---------------------------------------------------------------------------
LvlSelCode:	dc.b btnUp, btnDn, btnDn, btnDn, btnDn, btnUp, 0, $FF	; up, down, down, down, down, up
; ---------------------------------------------------------------------------

PrepareDemo:
		move.w	#30,(v_generictimer).w

.keepgoing:
		move.w	#Vint_Title,(v_vbla_routine).w
		bsr.w	WaitForVint
		bsr.w	RunPLC_RAM
		move.w	(v_objspace+obX).w,d0
		addq.w	#2,d0
		move.w	d0,(v_objspace+obX).w
		cmpi.w	#$1C00,d0
		blo.s	RunDemo
		move.w	#SegaScreen,(v_gamemode).w
		rts
; ---------------------------------------------------------------------------

RunDemo:
		move.b	(v_jpadpress1).w,d0
		or.b	(v_jpadpress2).w,d0
		andi.b	#btnStart,d0
		bne.w	Title_StartMenu
		tst.w	(v_generictimer).w
		bne.s	PrepareDemo.keepgoing
		move.w	#CmdID_FadeOut,d0
		bsr.w	PlaySound_Special	; fade out music
		move.w	(v_demonum).w,d0	; load demo number
		andi.w	#7,d0
		add.w	d0,d0
		move.w	Demo_Levels(pc,d0.w),d0	; load level number for demo
		move.w	d0,(Current_ZoneAndAct).w
		addq.w	#1,(v_demonum).w	; add 1 to demo number
		cmpi.w	#4,(v_demonum).w	; is this the 4th demo?
		blo.s	RunDemo2		; if so, continue
		clr.w	(v_demonum).w	; reset the demo counter & loop

RunDemo2:
		move.w	#1,(f_demo).w		; activate Demo mode
		move.w	#Demo,(v_gamemode).w	; set gamemode to $8 (demo)
		cmpi.w	#id_EndZ<<8,d0		; is this the ending?
		bne.s	Demo_Level		; if so, skip
		move.w	#BonusStage,(v_gamemode).w	; set gamemode to $10 (Special stage)
		clr.w	(Current_ZoneAndAct).w	; clear level number
		clr.b	(v_lastbonus).w		; clear bonus stage number

Demo_Level:
		move.b	#3,(v_lives).w	; reset lives, rings, time, score, and extra life points
		moveq	#0,d0
		move.w	d0,(v_rings).w
	;	move.w	#100,(v_ring1uplimit).w	; reset ring 1-up flag -- TODO --
		move.l	d0,(v_time).w
		move.l	d0,(v_score).w
		move.l	#5000,(v_scorelife).w
		rts
; ---------------------------------------------------------------------------
; Levels used in demos
; ---------------------------------------------------------------------------
Demo_Levels:
		dc.w	id_GHZ<<8
		dc.w	id_CPZ<<8
		dc.w	id_EHZ<<8
		dc.w	id_HPZ<<8
		dc.w	id_HTZ<<8
		dc.w	id_HTZ<<8
		dc.w	id_HTZ<<8
		dc.w	id_HTZ<<8
		dc.w	id_HTZ<<8
		dc.w	id_HPZ<<8
		dc.w	id_HPZ<<8
		dc.w	id_HPZ<<8
		dc.w	id_HPZ<<8

; =============== S U B R O U T I N E =======================================


		include "_inc/LevelSelect.asm"

; Per-act music IDs. Each row is one zone, with acts 1, 2, 3 and 4.
; Use any MusID_* entry; defaults preserve the existing zone music.
; Level entry and music restoration share this lookup.
GetLevelMusic:
		move.w	(Current_ZoneAndAct).w,d0
		ror.b	#2,d0
		lsr.w	#6,d0		; index = Zone*4 + Act (Act is 0-3)
		lea	MusicList(pc),a1
		add.w	d0,d0
		move.w	(a1,d0.w),d0	; d0.w music ID; clobbers d0/a1/CCR
		rts

MusicList:
;		     Act 1,   Act 2,   Act 3,   Act 4
		dc.w MusID_ALZ, MusID_ALZ, MusID_ALZ, MusID_ALZ ; GHZ
		dc.w MusID_LZ, MusID_LZ, MusID_LZ, MusID_LZ ; LZ
		dc.w MusID_CPZ, MusID_CPZ, MusID_CPZ, MusID_CPZ ; CPZ
		dc.w MusID_GRGZ1, MusID_GRGZ1, MusID_GRGZ1, MusID_GRGZ1 ; EHZ
		dc.w MusID_DDZ1, MusID_DDZ1, MusID_DDZ1, MusID_DDZ1 ; HPZ
		dc.w MusID_HTZ, MusID_HTZ, MusID_EggUtopia, MusID_Boss3 ; HTZ
		dc.w MusID_MTZ, MusID_MTZ, MusID_MTZ, MusID_MTZ ; LV6
		dc.w MusID_ALZ, MusID_ALZ, MusID_ALZ, MusID_ALZ ; LV7
		dc.w MusID_SBZ, MusID_GGZ1, MusID_GGZ2, MusID_SBZ ; SMZ
		dc.w MusID_ALZ, MusID_ALZ, MusID_ALZ, MusID_ALZ ; LV9
		dc.w MusID_ALZ, MusID_ALZ, MusID_ALZ, MusID_ALZ ; LV0A
		dc.w MusID_ALZ, MusID_ALZ, MusID_ALZ, MusID_ALZ ; LV0B
		dc.w MusID_ALZ, MusID_ALZ, MusID_ALZ, MusID_ALZ ; LV0C
		dc.w MusID_ALZ, MusID_ALZ, MusID_ALZ, MusID_ALZ ; LV0D
		dc.w MusID_ALZ, MusID_ALZ, MusID_ALZ, MusID_ALZ ; LV0E
		dc.w MusID_ALZ, MusID_ALZ, MusID_ALZ, MusID_ALZ ; LV0F
MusicList_End:
		if	MusicList_End-MusicList<>LevelActCount*2
			fatal	"MusicList must contain four entries for every zone"
		endif
		even
; ===========================================================================
; ---------------------------------------------------------------------------
; Level
; DEMO AND ZONE LOOP (MLS values $08, $0C; bit 7 set indicates that load routine is running)
; ---------------------------------------------------------------------------

Level:
		clr.w	(f_demo).w
Demo:		tst.w	(f_demo).w		; are we on an ending demo?
		bmi.s	Level_NoMusicFade	; if so, branch
		move.w	#CmdID_FadeOut,d0
		bsr.w	PlaySound_Special

Level_NoMusicFade:
		jsr	(MCD_StopTerrain).l
		bsr.w	Starpost_BonusPrepareReturn
		bsr.w	TimeWarp_PrepareLoad
		bsr.w	Pal_FadeToBlack
		bsr.w	ResetMusicTempo
		bsr.w	ClearPLC
		disable_ints
		bsr.w	Debug_ClearVRAM
		tst.b	(f_vramclear).w
		beq.s	.retain_common
		moveq	#plcid_Main,d0		; HUD/sparkles normally survive from the title screen
		bsr.w	LoadPLC
.retain_common:
		bset	#7,(v_gamemode).w	; GameModeFlag_TitleCard
		tst.w	(f_demo).w	; are we on an ending demo?
		bmi.s	Level_ClrRam	; if so, branch
		bsr.w	LoadLevelPrimaryPLC

Level_LoadCommonArt:
		; The previous scene has stopped. Discard any unprocessed modules
		; before queuing the three shared banks directly, outside LoadPLC.
		bsr.w	Clear_Kos_Queue
		lea	(PLC_Main2).l,a6
		bsr.w	QuickKosPLC
		jsr	(Load_LifeArtPLC).l

Level_ClrRam:
		clr.b	(Pit_death_disabled).w
		move.b	(Current_Timezone).w,d2	; level selection survives clearing transient RAM
		clr.w	(Debug_placement_mode).w	; retire the old cursor before creating the new player
		clr.w	(Collision_response_list).l
		clearRAM v_spritequeue,v_spritequeue_end
		clearRAM v_objspace,v_objend
		clearRAM v_levelvariables,v_levelvariables_end
		clearRAM v_misc_variables,v_misc_variables_end
		clearRAM v_ssbg_sines,v_ssbg_sines_end	; f_switch_count shares it's pool with this
		clearRAM v_timingvariables,v_timingvariables_end
		move.b	d2,(Current_Timezone).w	; clearRAM only changes d0-d1/a1
		jsr	(LCon_ResetWheels).l
		jsr	(MonitorArt_Reset).l
		bsr.w	TimeWarp_RestoreSwitches
		st	(TwinWalker_ArtFrame).w
		clr.b	(BossFace_ArtReady).l
		clr.w	(TimeWarp_Direction).w
Level_WaterFlagInit:
		move.w	(Current_ZoneAndAct).w,d0
		ror.b	#2,d0
		lsr.w	#6,d0			; zone * ActsPerZone + act
		lea	(WaterFlags).l,a1
		move.b	(a1,d0.w),(Water_flag).w
Level_WaterFlagInit_End:
		bsr.w	ClearScreen
		lea	(vdp_control_port).l,a6
		setHScrollMode HScroll_Line
		move.w	#$8200+(vram_fg>>10),(a6)
		move.w	#$8400+(vram_bg>>13),(a6)
		move.w	#$8500+(vram_sprites>>9),(a6)
		move.w	#$9001,(a6)
		move.w	#$8000+4,(a6)
		move.w	#$8700+(2<<4)+0,(a6)	; set background color to first slot of line 2
		move.w	#$8A00+224-1,(v_hbla_hreg).w
		move.w	(v_hbla_hreg).w,(a6)
		ResetDMAQueue
		moveq	#palid_TitleCard,d0
		bsr.w	PalLoad2
		bsr.w	CheckLevelForWater
		tst.w	(f_demo).w	; are we on an ending demo?
		bmi.w	Level_SkipTtlCard	; if so, branch

Level_PlayBgm:
		bsr.w	GetLevelMusic
		tst.b	(Starpost_BonusActive).l
		beq.s	.play
		bsr.w	Starpost_BonusSelectMusic
.play:
		bsr.w	PlaySound		; play the opening track as the card comes in
		tst.b	(TimeWarp_Target).l
		bne.s	Level_WarpArtLoop
		move.l	#TitleCards,(v_titlecard).w	; load title card object

Level_TtlCardLoop:
		move.w	#Vint_TitleCard,(v_vbla_routine).w
		bsr.w	Process_Kos_Queue
		bsr.w	WaitForVint
		jsr	(ExecuteObjects).l
		jsr	(Render_Sprites).l
		bsr.w	Process_Kos_Module_Queue
		bsr.w	RunPLC_RAM
		tst.l	(v_ttlcardact+code).w	; card DPLCs may still be waiting for DMA space
		beq.s	Level_TtlCardLoop
		move.w	(v_ttlcardact+obX).w,d0
		cmp.w	(v_ttlcardact+objoff_34).w,d0
		bne.s	Level_TtlCardLoop
		tst.l	(v_plc_buffer).w
		bne.s	Level_TtlCardLoop
		tst.w	(Kos_modules_left).w
		bne.s	Level_TtlCardLoop
		bra.s	Level_LoadHUD

; A same-act era load still drains all PLCs, without another title card.
Level_WarpArtLoop:
		move.w	#Vint_TitleCard,(v_vbla_routine).w
		bsr.w	Process_Kos_Queue
		bsr.w	WaitForVint
		bsr.w	Process_Kos_Module_Queue
		bsr.w	RunPLC_RAM
		tst.l	(v_plc_buffer).w
		bne.s	Level_WarpArtLoop
		tst.w	(Kos_modules_left).w
		bne.s	Level_WarpArtLoop
; The following VBlank also drains the last direct module DMA.
Level_LoadHUD:
		move.w	#Vint_TitleCard,(v_vbla_routine).w
		bsr.w	WaitForVint
		jsr	(HUD_Base).l
		tst.b	(TimeWarp_Target).l
		beq.s	Level_SkipTtlCard
		jsr	(HUD_Time).l		; restore the retained clock before the first fractional tick

Level_SkipTtlCard:
		moveq	#palid_SonicTails,d0
		bsr.w	PalLoad1
		jsr	(LoadPlayerEffectArt).l	; rebuild RAM sources after any scene overlay
		bsr.w	InitRingFrame
		jsr	(LevelSizeLoad).l
		jsr	(DeformBGLayer).l
		bset	#2,(Scroll_flags).w
		bsr.w	LoadZone
		bsr.w	LoadCollisionIndexes
		jsr	(MCD_LoadTerrain).l
		bsr.w	TimeWarp_ResolveEntry
		jsr	(LoadTilesFromStart).l
		bsr.w	WaterEffects
		move.l	#Obj01,(v_player).w
		cmpi.w	#PlayerMode_Tails,(Player_mode).w
		beq.s	.primaryTails
		cmpi.w	#PlayerMode_TailsAndTails,(Player_mode).w
		bne.s	+
.primaryTails:
		move.l	#Obj02,(v_player).w
+
		tst.w	(f_demo).w		; are we on an ending demo?
		bmi.s	Level_ChkDebug		; if not, branch
;		cmpi.b	#id_EHZ,(Current_Zone).w; This is an example on how to skip
;		beq.s	Level_ChkDebug		; the 2nd player, if neccesary

LevelInit_LoadTails:
		tst.w	(Player_mode).w
		beq.s	.companion
		cmpi.w	#PlayerMode_KnucklesAndTails,(Player_mode).w
		beq.s	.companion
		cmpi.w	#PlayerMode_TailsAndTails,(Player_mode).w
		bne.s	Level_ChkDebug
.companion:
		move.l	#Obj02,(v_player2).w	; load Tails object
		move.w	(v_player+obX).w,(v_player2+obX).w	; copy player 1's x position to player 2
		move.w	(v_player+obY).w,(v_player2+obY).w	; copy player 1's y position to player 2
		subi.w	#32,(v_player2+obX).w	; set player 2's x position 32 pixels behind player 1's
Level_ChkDebug:
		tst.b	(f_debugcheat).w
		beq.s	Level_ChkWater
		btst	#bitA,(v_jpadhold1).w
		beq.s	Level_ChkWater
		move.b	#1,(Debug_mode_flag).w

Level_ChkWater:
		clr.w	(v_jpadholdlogical).w
		clr.w	(v_jpadhold1).w
		tst.b	(Water_flag).w
		beq.s	Level_LoadObj
		move.l	#WaterSurface,(v_watersurface1).w
		move.w	#$60,(v_watersurface1+obX).w
		move.l	#WaterSurface,(v_watersurface2).w
		move.w	#$120,(v_watersurface2+obX).w

Level_LoadObj:
		jsr	(ObjectsManager).l
		jsr	(RingsManager).l
		jsr	(ExecuteObjects).l
		bsr.w	TimeWarp_RestoreMotion
		bsr.w	Starpost_BonusRestorePlayers
		jsr	(Render_Sprites).l
		jsr	(Animate_Tiles).l
		moveq	#0,d0
		tst.b	(TimeWarp_Target).l
		bne.s	Level_SkipClr
		tst.b	(v_lastlamp).w
		bne.s	Level_SkipClr
		move.w	d0,(v_rings).w
		move.l	d0,(v_time).w
		move.b	d0,(v_lifecount).w

Level_SkipClr:
		move.b	d0,(f_timeover).w
		move.w	d0,(Level_Inactive_flag).w
		move.w	d0,(Timer_frames).w
		bsr.w	OscillateNumInit
		move.b	#1,(f_scorecount).w
		move.b	#1,(f_ringcount).w
		move.b	#1,(f_timecount).w
		; Player initialization already filled and recorded the position history.
		move.w	d0,(Demo_button_index).w
		lea	(Demo_Index).l,a1
		move.b	(Current_Zone).w,d0
		lsl.w	#2,d0
		movea.l	(a1,d0.w),a1
		tst.w	(f_demo).w	; is this an ending demo?
		bpl.s	Level_Demo	; if not, branch
		lea	(DemoEndDataPtr).l,a1
		move.w	(v_creditsnum).w,d0
		subq.w	#1,d0
		lsl.w	#2,d0
		movea.l	(a1,d0.w),a1

Level_Demo:
		move.b	1(a1),(Demo_press_counter).w
		subq.b	#1,(Demo_press_counter).w
		move.w	#1800,(v_generictimer).w
		tst.w	(f_demo).w	; is this an ending demo?
		bpl.s	Level_ChkWaterPal	; if not, branch
		move.w	#60*9,(v_generictimer).w
		cmpi.w	#4,(v_creditsnum).w
		bne.s	Level_ChkWaterPal
		move.w	#510,(v_generictimer).w

Level_ChkWaterPal:
		tst.b	(Water_flag).w
		beq.s	Level_Delay
		bsr.w	GetWaterPaletteID

Level_WtrNotHtz:
		bsr.w	PalLoad4_Water

Level_Delay:
		tst.b	(Water_flag).w
		beq.s	.palette_ready
		move.w	(v_palette_water_fading+$3A).w,(v_palette_water+$3A).w ; underwater ACT color
.palette_ready:
		move.w	#Vint_LevelLoad,(v_vbla_routine).w	; safely enable the water split on the first frame
		moveq	#4-1,d1

Level_DelayLoop:
		bsr.w	WaitForVint
		move.w	#Vint_Level,(v_vbla_routine).w
		dbf	d1,Level_DelayLoop
		tst.b	(TimeWarp_Target).l
		beq.s	.title_palette
		bsr.w	Pal_FadeFromBlack
		bra.s	Level_ClrTitleCard	; cardless travel still queues the act/effect art
.title_palette:
		move.w	#$202F,(v_pfade_start).w
		bsr.w	Pal_FadeFromCurrent	; keep the title card's yellow while the level fades in
		tst.w	(f_demo).w	; is this an ending demo?
		bmi.s	Level_ClrTitleCard	; if so, branch
		addq.b	#2,(v_ttlcardname+obRoutine).w
		addq.b	#4,(v_ttlcardzone+obRoutine).w
		addq.b	#4,(v_ttlcardact+obRoutine).w
		addq.b	#4,(v_ttlcardoval+obRoutine).w
		bra.s	Level_StartGame
; ===========================================================================

Level_ClrTitleCard:
		moveq	#plcid_Explode,d0
		bsr.w	LoadPLC
		moveq	#0,d0
		move.b	(Current_Zone).w,d0
		add.w	d0,d0
		lea	(Card_AnimalPLC).l,a1
		move.w	(a1,d0.w),d0
		bsr.w	LoadPLC
		bsr.w	LoadKosPLC

Level_StartGame:
		tst.b	(Starpost_BonusActive).l
		beq.s	.normal_start
		move.l	(Starpost_BonusTime).l,(v_time).w ; loading/fades do not spend level time
		st	(f_timecount).w		; existing one-shot HUD refresh, without ticking
		clr.b	(Starpost_BonusActive).l
.normal_start:
		clr.b	(TimeWarp_Target).l
		bclr	#7,(v_gamemode).w	; GameModeFlag_TitleCard

; ---------------------------------------------------------------------------
; Main level loop (when all title card and loading sequences are finished)
; ---------------------------------------------------------------------------
Level_MainLoop:
		bsr.w	PauseGame
		move.w	#Vint_Level,(v_vbla_routine).w
		bsr.w	Process_Kos_Queue
		bsr.w	WaitForVint
		addq.w	#1,(Timer_frames).w
		bsr.w	RandomNumber
		bsr.w	MoveSonicInDemo
		bsr.w	WaterEffects
		jsr	(ExecuteObjects).l
		tst.b	(Music_BusSignal).l
		beq.s	+
		cmpi.b	#Music_LookaheadSignal,(Music_BusSignal).l
		beq.s	+
		bsr.w	Music_Service
+
		tst.w	(Level_Inactive_flag).w
		bne.w	Level
	if TimeTravel=1
		tst.b	(TimeWarp_Direction).w
		beq.s	.no_warp
		bsr.w	TimeWarp_Tick
		bne.w	Level
.no_warp:
	endif
		tst.w	(Debug_placement_mode).w
		bne.s	Level_DoScroll
		cmpi.b	#6,(v_player+obRoutine).w
		bhs.s	Level_SkipScroll

Level_DoScroll:
		jsr	(DeformBGLayer).l

Level_SkipScroll:
		bsr.w	ChangeWaterSurfacePos
		jsr	(RingsManager).l
		jsr	(Animate_Tiles).l
		bsr.w	PalCycle_Load
		bsr.w	RunPLC_RAM
		jsr     (Process_Kos_Module_Queue).l
		bsr.w	OscillateNumDo
		bsr.w	ChangeRingFrame
		jsr	(MCD_FinishRingJob).l
		jsr	(MCD_BeginTerrainJob).l
		jsr	(Render_Sprites).l
		jsr	(ObjectsManager).l
		cmpi.w	#Demo,(v_gamemode).w
		beq.s	Level_ChkDemo
		cmpi.w	#Level,(v_gamemode).w
		beq.w	Level_MainLoop
		rts
; ---------------------------------------------------------------------------

Level_ChkDemo:
		cmpi.b	#6,(v_player+obRoutine).w	; is Sonic dead?
		beq.s	Level_EndDemo			; if so, skip ahead
		tst.w	(Level_Inactive_flag).w		; is level set to restart?
		bne.s	Level_EndDemo			; if so, branch
		tst.w	(v_generictimer).w		; is there time left on the demo?
		beq.s	Level_EndDemo			; if not, branch
		cmpi.w	#Demo,(v_gamemode).w
		beq.w	Level_MainLoop
		move.w	#SegaScreen,(v_gamemode).w
		rts
; ---------------------------------------------------------------------------

Level_EndDemo:
		cmpi.w	#Demo,(v_gamemode).w
		bne.s	Level_FadeDemo
		move.w	#SegaScreen,(v_gamemode).w
		tst.w	(f_demo).w
		bpl.s	Level_FadeDemo
	;	move.w	#Credits,(v_gamemode).w	; TODO
		move.w	#SegaScreen,(v_gamemode).w

Level_FadeDemo:
		move.w	#60,(v_generictimer).w
		move.w	#$3F,(v_pfade_start).w
		clr.w	(PalChangeSpeed).w

Level_FDLoop:
		move.w	#Vint_Level,(v_vbla_routine).w
		bsr.w	WaitForVint
		bsr.w	MoveSonicInDemo
		jsr	(ExecuteObjects).l
		jsr	(Render_Sprites).l
		jsr	(ObjectsManager).l
		subq.w	#1,(PalChangeSpeed).w
		bpl.s	loc_400E
		move.w	#2,(PalChangeSpeed).w
		bsr.w	Pal_FadeOut

loc_400E:
		tst.w	(v_generictimer).w
		bne.s	Level_FDLoop
		rts

		include	"_inc/Time Travel.asm"
		include	"_inc/Starpost Bonus Stage.asm"
		include	"_inc/WaterFeatures.asm"
		include "_inc/MoveSonicInDemo.asm"

; ---------------------------------------------------------------------------
; Demos - Normal gameplay & Ending
; ---------------------------------------------------------------------------
Demo_GHZ:	binclude	"demodata/WIP/Intro - GHZ.bin"
		even
Demo_CPZ:	binclude	"demodata/Intro - CPZ.bin"
		even
Demo_EHZ:	binclude	"demodata/Intro - EHZ.bin"
		even
Demo_HPZ:	binclude	"demodata/Intro - HPZ.bin"
		even
Demo_HTZ:	binclude	"demodata/Intro - HTZ.bin"
		even
; The following ENDING DEMO's are deprecated & need to be remade
Demo_EndGHZ1:	binclude	"demodata/WIP/Ending - GHZ1.bin"
		even
Demo_EndMZ:	binclude	"demodata/WIP/Ending - MZ.bin"
		even
Demo_EndSYZ:	binclude	"demodata/WIP/Ending - SYZ.bin"
		even
Demo_EndLZ:	binclude	"demodata/WIP/Ending - LZ.bin"
		even
Demo_EndSLZ:	binclude	"demodata/WIP/Ending - SLZ.bin"
		even
Demo_EndSBZ1:	binclude	"demodata/WIP/Ending - SBZ1.bin"
		even
Demo_EndSBZ2:	binclude	"demodata/WIP/Ending - SBZ2.bin"
		even
Demo_EndGHZ2:	binclude	"demodata/WIP/Ending - GHZ2.bin"
		even

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; ColIndexLoad:
LoadCollisionIndexes:
		moveq	#0,d0
		move.w	(Current_ZoneAndAct).w,d0
		ror.b	#2,d0		; $ZZAA -> $ZZ(A*64), for acts 0..3
		lsr.w	#4,d0		; byte offset = Zone*16 + Act*4
		moveq	#0,d1
		move.b	(Current_Timezone).w,d1		; 0 = Present, 1 = Past, 2 = Good Future, 3 = Bad Future
		lsl.w	#2,d1				; d1 *= 4 (pointer size)
		lea	(TimeZoneTable).l,a1
		movea.l	(a1,d1.w),a1			; a1 = pointer table for current timezone
		adda.l	d0,a1
		move.l	(a1),d0
		move.l	d0,(v_colladdr1).w
		addq.l	#1,d0
		move.l	d0,(v_colladdr2).w
		move.l	(v_colladdr1).w,(Collision_addr).w
		rts
; End of function LoadCollisionIndexes

; ===========================================================================
; ---------------------------------------------------------------------------
; Array of Pointer tables, per timezone.
; Time travel is yet to be added, so for now, all tables are a duplicate of
; One another (At least their data. The entries themselves are unique)
; ---------------------------------------------------------------------------
TimeZoneTable:
	if	TimeTravel=1
		dc.l ColPointers	; 0 - Present
		dc.l PColPointers	; 1 - Past
		dc.l GColPointers	; 2 - Good Future
		dc.l BColPointers	; 3 - Bad Future
	else	; Main entry + 3 dummy Entries
		dc.l ColPointers	; 0 - Present
		dc.l ColPointers	; 1 - Past
		dc.l ColPointers	; 2 - Good Future
		dc.l ColPointers	; 3 - Bad Future
	endif
; ---------------------------------------------------------------------------
; Pointers to collision indexes (Present)
; Contains an array of pointers to the primary collision index data for each
; level. 1 pointer for act, pointing to an interleaved collision index.
; ---------------------------------------------------------------------------
ColPointers:
		dc.l Col_GHZ1		; act 1
		dc.l Col_GHZ2		; act 2
		dc.l Col_GHZ3		; act 3
		dc.l Col_GHZ4		; act 4
		dc.l Col_LZ1		; labyrinth zone
		dc.l Col_LZ2
		dc.l Col_LZ3
		dc.l Col_LZ4
		dc.l Col_CPZ1		; chemical plant
		dc.l Col_CPZ2
		dc.l Col_CPZ3
		dc.l Col_CPZ4
		dc.l Col_EHZ1
		dc.l Col_EHZ2
		dc.l Col_EHZ3
		dc.l Col_EHZ4
		dc.l Col_HPZ1
		dc.l Col_HPZ2
		dc.l Col_HPZ3
		dc.l Col_HPZ4
		dc.l Col_HTZ1
		dc.l Col_HTZ2
		dc.l Col_HTZ3
		dc.l Col_HTZ4
		dc.l Col_MTZ1		; Good Ending
		dc.l Col_MTZ2		; Bad Ending
		dc.l Col_MTZ3
		dc.l Col_MTZ4
		dc.l Col_GHZ1
		dc.l Col_GHZ1
		dc.l Col_GHZ1
		dc.l Col_GHZ1
		dc.l Col_SMZ1
		dc.l Col_SMZ2
		dc.l Col_SMZ3
		dc.l Col_SMZ4
		dc.l Col_GHZ1
		dc.l Col_GHZ2
		dc.l Col_GHZ3
		dc.l Col_GHZ4
		dc.l Col_GHZ1
		dc.l Col_GHZ2
		dc.l Col_GHZ3
		dc.l Col_GHZ4
		dc.l Col_GHZ1
		dc.l Col_GHZ2
		dc.l Col_GHZ3
		dc.l Col_GHZ4
		dc.l Col_GHZ1
		dc.l Col_GHZ2
		dc.l Col_GHZ3
		dc.l Col_GHZ4
		dc.l Col_GHZ1
		dc.l Col_GHZ2
		dc.l Col_GHZ3
		dc.l Col_GHZ4
		dc.l Col_GHZ1
		dc.l Col_GHZ2
		dc.l Col_GHZ3
		dc.l Col_GHZ4
		dc.l Col_MMZ1_Present
		dc.l Col_MMZ2_Present
		dc.l Col_GHZ3
		dc.l Col_GHZ4
	if	TimeTravel=1
; ---------------------------------------------------------------------------
; Pointers to collision indexes (Past)
; Contains an array of pointers to the primary collision index data for each
; level. 1 pointer for act, pointing to an interleaved collision index.
; ---------------------------------------------------------------------------
PColPointers:
		dc.l PCol_GHZ1		; act 1
		dc.l PCol_GHZ2		; act 2
		dc.l PCol_GHZ3		; act 3
		dc.l PCol_GHZ4		; act 4
		dc.l PCol_LZ1		; labyrinth zone
		dc.l PCol_LZ2
		dc.l PCol_LZ3
		dc.l PCol_LZ4
		dc.l PCol_CPZ1		; chemical plant
		dc.l PCol_CPZ2
		dc.l PCol_CPZ3
		dc.l PCol_CPZ4
		dc.l PCol_EHZ1
		dc.l PCol_EHZ2
		dc.l PCol_EHZ3
		dc.l PCol_EHZ4
		dc.l PCol_HPZ1
		dc.l PCol_HPZ2
		dc.l PCol_HPZ3
		dc.l PCol_HPZ4
		dc.l PCol_HTZ1
		dc.l PCol_HTZ2
		dc.l PCol_HTZ3
		dc.l PCol_HTZ4
		dc.l PCol_MTZ1		; Good Ending
		dc.l PCol_MTZ2		; Bad Ending
		dc.l PCol_MTZ3
		dc.l PCol_MTZ4
		dc.l PCol_GHZ1
		dc.l PCol_GHZ2
		dc.l PCol_GHZ3
		dc.l PCol_GHZ4
		dc.l PCol_SMZ1
		dc.l PCol_SMZ2
		dc.l PCol_SMZ3
		dc.l PCol_SMZ4
		dc.l PCol_GHZ1
		dc.l PCol_GHZ2
		dc.l PCol_GHZ3
		dc.l PCol_GHZ4
		dc.l PCol_GHZ1
		dc.l PCol_GHZ2
		dc.l PCol_GHZ3
		dc.l PCol_GHZ4
		dc.l PCol_GHZ1
		dc.l PCol_GHZ2
		dc.l PCol_GHZ3
		dc.l PCol_GHZ4
		dc.l PCol_GHZ1
		dc.l PCol_GHZ2
		dc.l PCol_GHZ3
		dc.l PCol_GHZ4
		dc.l PCol_GHZ1
		dc.l PCol_GHZ2
		dc.l PCol_GHZ3
		dc.l PCol_GHZ4
		dc.l PCol_GHZ1
		dc.l PCol_GHZ2
		dc.l PCol_GHZ3
		dc.l PCol_GHZ4
		dc.l Col_MMZ1_Past
		dc.l Col_MMZ2_Past
		dc.l PCol_GHZ3
		dc.l PCol_GHZ4
; ---------------------------------------------------------------------------
; Pointers to collision indexes (Good Future)
; Contains an array of pointers to the primary collision index data for each
; level. 1 pointer for act, pointing to an interleaved collision index.
; ---------------------------------------------------------------------------
GColPointers:
		dc.l GCol_GHZ1		; act 1
		dc.l GCol_GHZ2		; act 2
		dc.l GCol_GHZ3		; act 3
		dc.l GCol_GHZ4		; act 4
		dc.l GCol_LZ1		; labyrinth zone
		dc.l GCol_LZ2
		dc.l GCol_LZ3
		dc.l GCol_LZ4
		dc.l GCol_CPZ1		; chemical plant
		dc.l GCol_CPZ2
		dc.l GCol_CPZ3
		dc.l GCol_CPZ4
		dc.l GCol_EHZ1
		dc.l GCol_EHZ2
		dc.l GCol_EHZ3
		dc.l GCol_EHZ4
		dc.l GCol_HPZ1
		dc.l GCol_HPZ2
		dc.l GCol_HPZ3
		dc.l GCol_HPZ4
		dc.l GCol_HTZ1
		dc.l GCol_HTZ2
		dc.l GCol_HTZ3
		dc.l GCol_HTZ4
		dc.l GCol_MTZ1		; Good Ending
		dc.l GCol_MTZ2		; Bad Ending
		dc.l GCol_MTZ3
		dc.l GCol_MTZ4
		dc.l GCol_GHZ1
		dc.l GCol_GHZ2
		dc.l GCol_GHZ3
		dc.l GCol_GHZ4
		dc.l GCol_SMZ1
		dc.l GCol_SMZ2
		dc.l GCol_SMZ3
		dc.l GCol_SMZ4
		dc.l GCol_GHZ1
		dc.l GCol_GHZ2
		dc.l GCol_GHZ3
		dc.l GCol_GHZ4
		dc.l GCol_GHZ1
		dc.l GCol_GHZ2
		dc.l GCol_GHZ3
		dc.l GCol_GHZ4
		dc.l GCol_GHZ1
		dc.l GCol_GHZ2
		dc.l GCol_GHZ3
		dc.l GCol_GHZ4
		dc.l GCol_GHZ1
		dc.l GCol_GHZ2
		dc.l GCol_GHZ3
		dc.l GCol_GHZ4
		dc.l GCol_GHZ1
		dc.l GCol_GHZ2
		dc.l GCol_GHZ3
		dc.l GCol_GHZ4
		dc.l GCol_GHZ1
		dc.l GCol_GHZ2
		dc.l GCol_GHZ3
		dc.l GCol_GHZ4
		dc.l Col_MMZ1_GoodFuture
		dc.l Col_MMZ2_GoodFuture
		dc.l GCol_GHZ3
		dc.l GCol_GHZ4
; ---------------------------------------------------------------------------
; Pointers to collision indexes (Bad Future)
; Contains an array of pointers to the primary collision index data for each
; level. 1 pointer for act, pointing to an interleaved collision index.
; ---------------------------------------------------------------------------
BColPointers:
		dc.l BCol_GHZ1		; act 1
		dc.l BCol_GHZ2		; act 2
		dc.l BCol_GHZ3		; act 3
		dc.l BCol_GHZ4		; act 4
		dc.l BCol_LZ1		; labyrinth zone
		dc.l BCol_LZ2
		dc.l BCol_LZ3
		dc.l BCol_LZ4
		dc.l BCol_CPZ1		; chemical plant
		dc.l BCol_CPZ2
		dc.l BCol_CPZ3
		dc.l BCol_CPZ4
		dc.l BCol_EHZ1
		dc.l BCol_EHZ2
		dc.l BCol_EHZ3
		dc.l BCol_EHZ4
		dc.l BCol_HPZ1
		dc.l BCol_HPZ2
		dc.l BCol_HPZ3
		dc.l BCol_HPZ4
		dc.l BCol_HTZ1
		dc.l BCol_HTZ2
		dc.l BCol_HTZ3
		dc.l BCol_HTZ4
		dc.l BCol_MTZ1		; Good Ending
		dc.l BCol_MTZ2		; Bad Ending
		dc.l BCol_MTZ3
		dc.l BCol_MTZ4
		dc.l BCol_GHZ1
		dc.l BCol_GHZ1
		dc.l BCol_GHZ1
		dc.l BCol_GHZ1
		dc.l BCol_SMZ1
		dc.l BCol_SMZ2
		dc.l BCol_SMZ3
		dc.l BCol_SMZ4
		dc.l BCol_GHZ1
		dc.l BCol_GHZ1
		dc.l BCol_GHZ1
		dc.l BCol_GHZ1
		dc.l BCol_GHZ1
		dc.l BCol_GHZ1
		dc.l BCol_GHZ1
		dc.l BCol_GHZ1
		dc.l BCol_GHZ1
		dc.l BCol_GHZ1
		dc.l BCol_GHZ1
		dc.l BCol_GHZ1
		dc.l BCol_GHZ1
		dc.l BCol_GHZ1
		dc.l BCol_GHZ1
		dc.l BCol_GHZ1
		dc.l BCol_GHZ1
		dc.l BCol_GHZ1
		dc.l BCol_GHZ1
		dc.l BCol_GHZ1
		dc.l BCol_GHZ1
		dc.l BCol_GHZ1
		dc.l BCol_GHZ1
		dc.l BCol_GHZ1
		dc.l Col_MMZ1_BadFuture
		dc.l Col_MMZ2_BadFuture
		dc.l BCol_GHZ1
		dc.l BCol_GHZ1
	endif
		include	"_inc/Oscillatory Routines.asm"

; =============== S U B R O U T I N E =======================================


ChangeRingFrame:
; Used for the GHZ Spiked pole
		bsr.s	LoadRingFrame
		subq.b	#1,(v_ani0_time).w
		bpl.s	Sync2
		move.b	#11,(v_ani0_time).w
		subq.b	#1,(v_ani0_frame).w
		andi.b	#7,(v_ani0_frame).w

Sync2:
; Used for rings
		subq.b	#1,(v_ani1_time).w
		bpl.s	Sync3
		move.b	#4-1,(v_ani1_time).w
		addq.b	#1,(v_ani1_frame).w
		andi.b	#7,(v_ani1_frame).w
; Used for giant rings
Sync3:
		cmpi.b	#1,(v_gfxbigring).w	; Is there a special stage ring and is its animation not being overridden?
		bne.s	Sync4			; If not, branch
		subq.b	#1,(v_ani2_time).w
		bpl.s	Sync4
		move.b	#4-1,(v_ani2_time).w
		addq.b	#1,(v_ani2_frame).w
		andi.b	#7,(v_ani2_frame).w

Sync4:
		tst.b	(v_ani3_time).w
		beq.s	.return
		moveq	#0,d0
		move.b	(v_ani3_time).w,d0
		add.w	(v_ani3_buf).w,d0
		move.w	d0,(v_ani3_buf).w
		rol.w	#8,d0
		andi.w	#7,d0
		move.b	d0,(v_ani3_frame).w
		subq.b	#1,(v_ani3_time).w
.return:	rts
; End of function ChangeRingFrame

; ---------------------------------------------------------------------------
; Queue ring frame graphics loading
; ---------------------------------------------------------------------------

InitRingFrame:
		st.b	(v_ani1_prev).w			; Make sure initial frame art loads
		st.b	(v_ani2_prev).w
		st.b	(v_ani3_prev).w

LoadRingFrame:
	;	cmpi.b	#6,(v_player+obRoutine).w	; Is Sonic dead?
	;	bhs.s	Sync4.return			; If so, branch
		moveq	#0,d1				; Get ring frame offset for regular rings
		move.b	(v_ani1_frame).w,d1
		cmp.b	(v_ani1_prev).w,d1		; Has it changed?
		beq.s	.noring				; If not, branch
		move.b	d1,(v_ani1_prev).w		; Mark frame's art as loaded
		lsl.l	#7,d1				; Each ring frame takes $80 bytes, so multiply by $80
		addi.l	#Art_Ring,d1			; Queue a DMA transfer for this ring frame
		move.w	#ArtTile_Ring*tile_size,d2
		; Demo playback does not change the active stage's VRAM layout.
		move.w	(v_gamemode).w,d0
		andi.w	#$7FFF,d0			; Ignore the title-card/loading flag
		cmpi.w	#BonusStage,d0			; Only the S1 special stage uses this allocation
		bne.s	.skip
		move.w	#ArtTile_SS_Rings*tile_size,d2
.skip:		moveq	#$80/2,d3
		bsr.w	QueueDMATransfer		; (or DMA_68KtoVRAM)
.noring:
		move.w	(v_gamemode).w,d0
		andi.w	#$7FFF,d0			; Ignore the title-card/loading flag
		cmpi.w	#BonusStage,d0			; Are we in the S1 special stage?
		beq.s	.end				; If so, branch

		tst.b	(v_gfxbigring).w		; Is a there a special stage ring?
		beq.s	.nossring			; If not, branch

		move.l	#Art_BigRing,d2			; Use normal special stage ring graphics
		cmpi.b	#1,(v_gfxbigring).w		; Should we be using them?
		beq.s	.loadssring			; If so, branch
		move.l	#Art_BigFlash,d2		; Use special stage ring flash graphics

.loadssring:
		moveq	#0,d1				; Get ring frame offset for special stage rings
		move.b	(v_ani2_frame).w,d1
		cmp.b	(v_ani2_prev).w,d1		; Has it changed?
		beq.s	.nossring			; If not, branch
		move.b	d1,(v_ani2_prev).w		; Mark frame's art as loaded
		lsl.l	#8,d1				; Each giant ring frame takes $800 bytes, so multiply by $800
		lsl.l	#3,d1
		add.l	d2,d1				; Queue a DMA transfer for this ring frame
		move.w	#ArtTile_Giant_Ring*tile_size,d2
		move.w	#$800/2,d3
		bsr.w	QueueDMATransfer		; (or DMA_68KtoVRAM)

.nossring:
		moveq	#0,d1				; Get ring frame offset for lost rings
		move.b	(v_ani3_frame).w,d1
		cmp.b	(v_ani3_prev).w,d1		; Has it changed?
		beq.s	.end				; If not, branch
		move.b	d1,(v_ani3_prev).w		; Mark frame's art as loaded
		lsl.l	#7,d1				; Each ring frame takes $80 bytes, so multiply by $80
		add.l	#Art_Ring,d1			; Queue a DMA transfer for this ring frame
		move.w	#ArtTile_RingLoss*tile_size,d2
		moveq	#$80/2,d3
		bra.w	QueueDMATransfer		; (or DMA_68KtoVRAM)
.end:		rts

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; ---------------------------------------------------------------------------
; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||
; Queue the primary act list and its mutually exclusive MMZ supplements.
; Current_Timezone: 0 = Present, 1 = Past, 2 = Good Future, 3 = Bad Future.
; Both MMZ acts submit exactly seven requests; no default art is overwritten.

LoadLevelPrimaryPLC:
		bsr.s	GetLevelArtHeader
		moveq	#0,d0
		move.b	(a2),d0		; shared primary PLC for the selected act
		beq.s	.variants
		bsr.w	LoadPLC
.variants:
		move.w	(Current_ZoneAndAct).w,d0
		subi.w	#id_MMZ<<8,d0
		cmpi.w	#1,d0
		bhi.s	.return		; MMZ acts 1-2 only
		tst.w	d0
		bne.s	.generator
		move.w	#plcid_MMZ1_Saw,d0
	if	TimeTravel=1
		cmpi.b	#2,(Current_Timezone).w
		bne.s	.saw
		move.w	#plcid_MMZ1_SawGF,d0
.saw:
	endif
		bsr.w	LoadPLC
.generator:
		move.w	#plcid_MMZ_Generator,d0
	if	TimeTravel=1
		cmpi.b	#1,(Current_Timezone).w
		bne.s	.load
		move.w	#plcid_MMZ_GeneratorPast,d0
.load:
	endif
		bra.w	LoadPLC
.return:
		rts

; Return the current timezone/zone/act's LevelArtPointers entry in a2.
; Destroys d0-d1.
GetLevelArtHeader:
		move.w	(Current_ZoneAndAct).w,d0
		ror.b	#2,d0
		lsr.w	#3,d0
		move.w	d0,d1
		lsr.w	#1,d1
		add.w	d1,d0		; byte offset = (Zone*4 + Act)*12
		moveq	#0,d1
		move.b	(Current_Timezone).w,d1
		lsl.w	#2,d1
		movea.l	LevelArt_TimezoneTable(pc,d1.w),a2
		adda.w	d0,a2
		rts

LevelArt_TimezoneTable:
	if	TimeTravel=1
		dc.l LevelArtPointers	; Present
		dc.l LevelArtPointersP	; Past
		dc.l LevelArtPointersGF	; Good Future
		dc.l LevelArtPointersBF	; Bad Future
	else
		dc.l LevelArtPointers,LevelArtPointers,LevelArtPointers,LevelArtPointers
	endif

; ---------------------------------------------------------------------------
; Load level art, blocks, chunks, layout, secondary PLCs and palette.
; LevelArtPointers entries are 12 bytes: PLC1+art, PLC2+blocks, palette+chunks.
; Each pointer occupies the low 24 bits; the ID occupies the high byte.

LoadZone:
		bsr.s	GetLevelArtHeader
		move.l	(a2)+,d0
		andi.l	#$FFFFFF,d0	; 8x8 tile pointer
		movea.l	d0,a0
		move.l	a2,-(sp)	; keep the remaining header across RunPLC_RAM
		lea	(Chunk_Table).l,a1
		bsr.w	KosPlusDec	; temporarily decompress raw art into chunk RAM
		move.l	a1,d2
		subi.l	#Chunk_Table,d2	; byte count, independent of the buffer base
		subq.w	#1,d2		; last byte, so exact $1000 multiples use a full DMA
		move.w	d2,d3
		andi.w	#$FFF,d3
		addq.w	#1,d3
		lsr.w	#1,d3
		andi.w	#$F000,d2	; VRAM offset of the last $1000-byte block

.upload_art:
		moveq	#0,d1
		move.w	d2,d1
		addi.l	#Chunk_Table,d1
		move.w	d2,-(sp)	; preserve the offset across DMA/PLC processing
		bsr.w	QueueDMATransfer
		move.w	#Vint_TitleCard,(v_vbla_routine).w
		bsr.w	WaitForVint
		bsr.w	RunPLC_RAM
		move.w	(sp)+,d2
		move.w	#$1000/2,d3	; all remaining blocks contain $1000 bytes
		subi.w	#$1000,d2
		bcc.s	.upload_art

		movea.l	(sp)+,a2	; PLC2+blocks; KosPlusDec preserves a2
		move.l	(a2)+,d0
		andi.l	#$FFFFFF,d0	; pointer to block mappings
		movea.l	d0,a0
		lea	(MCD_TerrainBlocks_Sub).l,a1
		jsr	(MCD_KosToCD).l	; load block maps
		move.l	a1,d0
		subi.l	#MCD_TerrainBlocks_Sub,d0
		lsr.w	#2,d0		; two collision-index bytes per eight-byte block
		move.w	d0,(MCD_TerrainIndexBytes).l
		move.l	(a2),d0
		andi.l	#$FFFFFF,d0	; pointer to chunk mappings
		movea.l	d0,a0
		lea	(MCD_ChunkTable_SubStart).l,a1
		jsr	(MCD_KosToCD).l
		bsr.s	LevelLayoutLoad	; also preserves a2 (palette+chunks)
		moveq	#0,d0
		move.b	-4(a2),d0	; PLC2 ID
		beq.s	.palette
		bsr.w	LoadPLC
.palette:
		moveq	#0,d0
		move.b	(a2),d0	; palette ID
		bsr.w	PalLoad1
		bra.w	RunPLC_RAM	; start the newly queued secondary act PLC before display
; End of function LoadZone

; ===========================================================================
; ---------------------------------------------------------------------------
; Decompress the current act's level layout from ROM into RAM.
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

LevelLayoutLoad:
		moveq	#0,d0
		move.w	(Current_ZoneAndAct).w,d0
		ror.b	#2,d0
		lsr.w	#5,d0		; byte offset = Zone*8 + Act*2 (acts 0..3)
		moveq	#0,d1
		move.b	(Current_Timezone).w,d1
		lsl.w	#2,d1
		movea.l	LevelLayout_TimezoneTable(pc,d1.w),a0
		move.w	(a0,d0.w),d0
		adda.l	d0,a0
		lea	(MCD_TerrainLayout_Sub).l,a1
		jmp	(MCD_KosToCD).l

; End of function LevelLayoutLoad

LevelLayout_TimezoneTable:
	if	TimeTravel=1
		dc.l Level_Index	; Present
		dc.l Level_Index_Past	; Past
		dc.l Level_Index_GoodFuture	; Good Future
		dc.l Level_Index_BadFuture	; Bad Future
	else
		dc.l Level_Index,Level_Index,Level_Index,Level_Index
	endif

; ---------------------------------------------------------------------------
; MM: these functions now write directly to Z80 RAM
; If Music_to_play is clear, move d0 into Music_to_play,
; else move d0 into Music_to_play_2.

PlaySound_Special:
PlayMusic:	disable_ints
		stopZ80
		waitZ80
		move.w	d0,-(sp)
		andi.w	#SoundID_Mask,d0
		beq.s	.queue
		cmpi.w	#MusID__End,d0
		bhs.s	.queue
		bsr.w	Music_QueueHint
.queue:
		move.w	(sp),d0
		bsr.w	SelectRingSound
		tst.b	(Z80_RAM+zAbsVar.QueueToPlay).l
		bne.s	+
		tst.b	(Z80_RAM+zAbsVar.QueueToPlay+1).l
		bne.s	+
		WriteZ80Word d0,zAbsVar.QueueToPlay
		move.w	(sp)+,d0
		startZ80
		enable_ints
		rts
+
		WriteZ80Word d0,zAbsVar.SFXToPlay
		move.w	(sp)+,d0
		startZ80
		enable_ints
		rts
; End of function PlayMusic
; ---------------------------------------------------------------------------
; d0.b = speed-shoe tempo adjustment (8 enabled, 0 normal). Change the
; driver flag directly so simultaneous music/SFX requests cannot overwrite
; this update. During a 1-up jingle, change the saved song's flag instead,
; just as the driver's speed-up/slow-down commands do.
; ---------------------------------------------------------------------------
ChangeMusicTempo:
		disable_ints
		stopZ80
		waitZ80
		tst.b	(Z80_RAM+zAbsVar.1upPlaying).l
		beq.s	.live_song
		move.b	d0,(Z80_RAM+zSaveVar.SpeedUpFlag).l
		bra.s	.resume
.live_song:
		move.b	d0,(Z80_RAM+zAbsVar.SpeedUpFlag).l
.resume:
		startZ80
		enable_ints
		rts
; ---------------------------------------------------------------------------
; New scenes clear the players' power-ups. Clear both audio contexts too:
; new songs retain speed shoes for invincibility music, and a pending 1-up
; restoration must not resurrect the previous level's speed-up flag.
; ---------------------------------------------------------------------------
ResetMusicTempo:
		disable_ints
		stopZ80
		waitZ80
		clr.b	(Z80_RAM+zAbsVar.SpeedUpFlag).l
		clr.b	(Z80_RAM+zSaveVar.SpeedUpFlag).l
		clr.b	(Z80_RAM+zAbsVar.TempoTurbo).l
		clr.b	(Z80_RAM+zSaveVar.TempoTurbo).l
		bra.s	ChangeMusicTempo.resume
; ---------------------------------------------------------------------------
; play a sound in alternating speakers (as in the ring collection sound)

PlaySoundStereo:
		disable_ints
		stopZ80
		waitZ80
		move.w	d0,-(sp)
		bsr.w	SelectRingSound
		WriteZ80Word d0,zAbsVar.SFXStereoToPlay
		move.w	(sp)+,d0
		startZ80
		enable_ints
		rts
; End of function PlaySoundStereo
; ---------------------------------------------------------------------------
; Request a repeating movement sound every 16 VBlanks. No sound-driver state.
PlaySound_Continuous:
		move.b	(Vint_runcount+3).w,d1
		andi.b	#$F,d1
		bne.s	.return
		bra.w	PlaySound
.return:
		rts

; play a sound if the source is onscreen

PlaySoundLocal:
		tst.b	obRender(a0)
		bpl.s	+	; rts
PlaySound:	disable_ints
		stopZ80
		waitZ80
		move.w	d0,-(sp)
		andi.w	#SoundID_Mask,d0
		beq.s	.queue
		cmpi.w	#MusID__End,d0
		bhs.s	.queue
		bsr.w	Music_QueueHint
.queue:
		move.w	(sp),d0
		bsr.w	SelectRingSound
		WriteZ80Word d0,zAbsVar.SFXUnknown
		move.w	(sp)+,d0
		startZ80
		enable_ints
+		rts
; End of function PlaySoundLocal
; ---------------------------------------------------------------------------
; Ring variants occupy independent FM channels. Select on the MD so the
; Z80 sees ordinary SFX IDs. First request is left, matching the old driver.
; Raw RingLeft is unchanged; other requests pass through untouched.
SelectRingSound:
		cmpi.w	#SndID_Ring,d0
		bne.s	.return
		not.b	(RingSoundToggle).l
		beq.s	.return
		move.w	#SndID_RingLeft,d0
.return:
		rts

; Actual 8.8 player charge -> 0..11 semitones (3 per two charge units).
; The initial rev uses the base ID; added headers share the base FM score.
SelectSpindashRevSound:
		moveq	#0,d0
		move.w	spindash_counter(a0),d0
		add.w	d0,d0
		add.w	spindash_counter(a0),d0
		lsr.w	#8,d0
		lsr.w	#1,d0
		cmpi.w	#11,d0
		bls.s	.range
		moveq	#11,d0
.range:
		tst.w	d0
		beq.s	.base
		addi.w	#SndID_SpindashRev1-1,d0
		rts
.base:
		move.w	#SndID_SpindashRev,d0
		rts

PlaySound_Spindash:
		bsr.s	SelectSpindashRevSound
		bra.w	PlaySound_Special

; ===========================================================================
; Sonic 1 Special Stage
; GameMode10:
BonusStage:
		jsr	(MCD_StopTerrain).l
		bsr.w	Starpost_BonusSave
		move.b	(v_player+obStatusSecondary).w,d0
		andi.b	#PlayerShield_AllMask,d0
		move.b	d0,(S1SS_EntryShield).l
		bsr.w	ResetMusicTempo
		move.w	#SndID_SpecStageEntry,d0
		bsr.w	PlaySound_Special
		bsr.w	Clear_Kos_Queue
		clearRAM v_objspace,v_objend
		clr.w	(Collision_response_list).l
		clearRAM v_levelvariables,v_levelvariables_end
		clearRAM v_timingvariables,v_timingvariables_end
		clearRAM v_ssbg_sines,v_ssbg_sines_end
		bsr.w	Pal_MakeFlash
		disable_ints
		lea	(vdp_control_port).l,a6
		setHScrollMode HScroll_Line
		move.w	#$8004,(a6)	; 8-colour mode
		move.w	#$8A00+175,(v_hbla_hreg).w
		move.w	#$9001,(a6)	; two live 64x32 background planes
		move.w	#$8200+(vram_fg>>10),(a6)
		move.w	#$8400+(vram_bg>>13),(a6)
		move.w	(v_vdp_buffer1).w,d0
		andi.b	#$BF,d0
		move.w	d0,(vdp_control_port).l
		ResetDMAQueue
		bsr.w	ClearScreen
		bsr.w	Debug_ClearVRAM
		enable_ints
		bsr.w	S1_SSBGLoad
		lea	(PLCKosM_SSBackground).l,a6
		bsr.w	QuickKosPLC
		lea	(PLC_S1SpecialStage).l,a1
		bsr.w	QuickPLC
		; QuickKosPLC queues work. Finish its art and final DMA while blank;
		; otherwise clouds arrive before the opaque transition during entry.
		move.w	#Vint_CtrlDMA,(v_vbla_routine).w
.load_background_art:
		bsr.w	Process_Kos_Queue
		bsr.w	Process_Kos_Module_Queue
		bsr.w	WaitForVint
		tst.l	(Kos_module_queue).w
		bne.s	.load_background_art
		jsr	(LoadRingArt).l		; shared ring art, uploaded to the stage's own VRAM bank
		bsr.w	InitRingFrame
		sf	(f_wtr_state).w
		clr.w	(Level_Inactive_flag).w
		moveq	#palid_Special,d0
		bsr.w	PalLoad1		; load special stage palette
		jsr	(BonusStage_Load).l		; load SS layout data
		moveq	#0,d0
		move.l	d0,(Camera_X_pos).w
		move.l	d0,(Camera_Y_pos).w
		move.l	d0,(Camera_X_pos_copy).w
		move.l	d0,(Camera_Y_pos_copy).w
		move.l	#BonusPlayer,(v_player).w ; selected primary character; same S1 stage physics
		move.b	#-1,(v_ssangleprev).w
		bsr.w	PalCycle_S1SS
		clr.w	(v_ssangle).l	; set stage angle to "upright"
		move.w	#$40,(v_ssrotate).l ; set stage rotation speed
		move.w	#MusID_BonusStage,d0
		bsr.w	PlaySound	; play special stage BG	music
		clr.w	(v_rings).w
		clr.b	(v_lifecount).w
;		move.w	#100,(v_ring1uplimit).w	; TODO: IMPLEMENT reset ring 1-up flag
		clr.w	(Debug_placement_mode).w
		move.w	#60*30,(v_generictimer).w
		tst.b	(f_debugcheat).w ; has debug cheat been entered?
		beq.s	SS_NoDebug	; if not, branch
		btst	#bitA,(v_jpadhold1).w ; is A button pressed?
		beq.s	SS_NoDebug	; if not, branch
		move.b	#1,(Debug_mode_flag).w ; enable debug mode

SS_NoDebug:
		move.w	(v_vdp_buffer1).w,d0
		ori.b	#$40,d0
		move.w	d0,(vdp_control_port).l
		bsr.w	Pal_MakeWhite

; ---------------------------------------------------------------------------
; Main Special Stage loop
; ---------------------------------------------------------------------------

SS_MainLoop:
		bsr.w	PauseGame
		move.w	#Vint_S1SS,(v_vbla_routine).w
		bsr.w	Process_Kos_Queue
		bsr.w	Process_Kos_Module_Queue
		bsr.w	WaitForVint
		move.w	(v_jpadhold1).w,(v_jpadholdlogical).w
		jsr	(ExecuteObjects).l
		jsr	(Render_Sprites).l
		bsr.w	InitRingFrame
		jsr	(BS_ShowLayout).l
		bsr.w	S1SS_BgAnimate
		cmpi.w	#BonusStage,(v_gamemode).w ; is game mode $10 (special stage)?
		beq.w	SS_MainLoop	; if yes, branch
		move.w	#Level,(v_gamemode).w ; set screen mode to $0C (level)
		cmpi.w	#LevelCount<<8,(Current_ZoneAndAct).w ; is the zone outside $00-$0F?
		blo.s	SS_Finish	; if not, branch
		clr.w	(Current_ZoneAndAct).w	; set to GHZ1

SS_Finish:
		jsr	(S1SS_SaveShield).l
		move.w	#60,(v_generictimer).w ; set delay time to 1 second
		move.w	#$3F,(v_pfade_start).w
		clr.w	(PalChangeSpeed).w

SS_FinLoop:
		move.w	#Vint_SSResults,(v_vbla_routine).w
		bsr.w	WaitForVint
		jsr	(ExecuteObjects).l
		jsr	(Render_Sprites).l
		jsr	(BS_ShowLayout).l
		bsr.w	S1SS_BgAnimate
		subq.w	#1,(PalChangeSpeed).w
		bpl.s	loc_5214
		move.w	#2,(PalChangeSpeed).w
		bsr.w	Pal_ToWhite

loc_5214:
		tst.w	(v_generictimer).w
		bne.s	SS_FinLoop

; The rotating bonus stage enters its tally in Level mode.
BonusStage_Results:
		disable_ints
		lea	(vdp_control_port).l,a6
		move.w	#$8200+(vram_fg>>10),(a6) ; set foreground nametable address
		move.w	#$8400+(vram_bg>>13),(a6) ; set background nametable address
		move.w	#$9001,(a6)
		bsr.w	ClearScreen
		move.w	#Vint_TitleCard,(v_vbla_routine).w
		bsr.w	WaitForVint
		jsr	(HUD_Base).l
		ResetDMAQueue
		enable_ints
		moveq	#palid_SSResult,d0
		bsr.w	PalLoad2		; load results screen palette
		moveq	#plcid_Main,d0
		bsr.w	NewPLC
		jsr	(Load_LifeArtPLC).l
		moveq	#plcid_SSResult,d0
		bsr.w	LoadPLC			; load results screen patterns
		jsr	(Load_ResultsContinueArt).l
		move.b	#1,(f_scorecount).w	; update score counter
		move.b	#1,(f_endactbonus).w	; update ring bonus counter
		move.w	(v_rings).w,d0
		move.w	d0,d1			; multiply rings by 10
		lsl.w	#3,d0
		add.w	d1,d0
		add.w	d1,d0
		move.w	d0,(v_ringbonus).w	; set rings bonus
		move.w	#MusID_EndLevel,d0
		bsr.w	PlaySound_Special	; play end-of-level music
		clr.w	(Debug_placement_mode).w	; the stage's Debug object is about to be removed
		clearRAM v_objspace,v_objend	; clear object RAM
		clr.w	(Collision_response_list).l
		move.l	#BonusGotThrough,(v_endcard).w	; load results screen object

SS_NormalExit:
		bsr.w	PauseGame
		move.w	#Vint_TitleCard,(v_vbla_routine).w
		bsr.w	Process_Kos_Queue
		bsr.w	WaitForVint
		jsr	(ExecuteObjects).l
		jsr	(Render_Sprites).l
		bsr.w	RunPLC_RAM
		bsr.w	Process_Kos_Module_Queue
		tst.w	(Level_Inactive_flag).w
		beq.s	SS_NormalExit
		tst.l	(v_plc_buffer).w
		bne.s	SS_NormalExit
		move.w	#SndID_SpecStageEntry,d0
		bsr.w	PlaySound_Special
		bra.w	Pal_MakeFlash
; ---------------------------------------------------------------------------
; Special stage	background loading subroutine
; ---------------------------------------------------------------------------

; =============== S U B R O U T I N E =======================================


		include "_inc/S1 Special Stage Background.asm"
; ---------------------------------------------------------------------------
; Palette cycling routine - special stage
; ---------------------------------------------------------------------------

; =============== S U B R O U T I N E =======================================


PalCycle_S1SS:
		tst.w	(f_pause).w
		bne.s	locret_5424
		subq.w	#1,(v_palbs_time).w
		bpl.s	locret_5424
		move.w	(v_palbs_num).w,d0
		addq.w	#1,(v_palbs_num).w
		andi.w	#$1F,d0
		lsl.w	#2,d0
		lea	(S1SS_BgCycle).l,a0
		adda.w	d0,a0
		move.b	(a0)+,d0
		bpl.s	loc_53D0
		move.w	#$1FF,d0

loc_53D0:
		move.w	d0,(v_palbs_time).w
		moveq	#0,d0
		move.b	(a0)+,d0
		move.w	d0,(v_bsbganim).w
		clr.w	(v_scrposy_vdp).w	; live FG frame starts at row zero
		moveq	#0,d0
		move.b	(a0)+,d0
		cmp.w	(v_ssbg_bg_wanted).l,d0
		beq.s	.samebackground
		move.w	d0,(v_ssbg_bg_wanted).l
		clr.w	(v_ssbg_bg_build_row).l
.samebackground:
		move.l	#$40000010,(vdp_control_port).l
		move.l	(v_scrposy_vdp).w,(vdp_data_port).l
		moveq	#0,d0
		move.b	(a0)+,d0
		bmi.s	loc_5426
		lea	Pal_S1SSCyc1(pc),a1
		adda.w	d0,a1
		lea	(v_palette+$4E).w,a2
		move.l	(a1)+,(a2)+
		move.l	(a1)+,(a2)+
		move.l	(a1)+,(a2)+

locret_5424:
		rts
; ---------------------------------------------------------------------------

loc_5426:
		clr.w	d1
		cmpi.w	#$8A,d0
		blo.s	loc_5432
		addq.w	#1,d1

loc_5432:
		moveq	#0,d2
		move.w	d1,d2
		move.w	d1,d3
		lsl.w	#5,d1
		lsl.w	#3,d2
		add.w	d2,d1
		add.w	d3,d1
		add.w	d3,d1
		lea	Pal_S1SSCyc2(pc),a1
		adda.w	d1,a1
		andi.w	#$7F,d0
		bclr	#0,d0
		beq.s	loc_5456
		lea	(v_palette+$6E).w,a2
		move.l	(a1),(a2)+
		move.l	4(a1),(a2)+
		move.l	8(a1),(a2)+

loc_5456:
		adda.w	#$C,a1
		lea	(v_palette+$5A).w,a2
		cmpi.w	#$A,d0
		blo.s	loc_546C
		subi.w	#$A,d0
		lea	(v_palette+$7A).w,a2

loc_546C:
		move.w	d0,d1
		add.w	d0,d0
		add.w	d1,d0
		adda.w	d0,a1
		move.l	(a1)+,(a2)+
		move.w	(a1)+,(a2)+
		rts
; End of function PalCycle_S1SS

; ---------------------------------------------------------------------------
SSBGData:	macro time,anim,bg,index,flag1,flag2
		dc.b	(time), (anim), (bg)
	if flag1
		dc.b	(index)|$80|(flag2)
	else
		dc.b	(index)*12
	endif
		endm

S1SS_BgCycle:
		; Time, anim, BG layout (0 clouds/1 bubbles), palette cycle index & flags
		SSBGData  3,  0, 1, 18, TRUE , FALSE
		SSBGData  3,  0, 1, 16, TRUE , FALSE
		SSBGData  3,  0, 1, 14, TRUE , FALSE
		SSBGData  3,  0, 1, 12, TRUE , FALSE
		SSBGData  3,  0, 1, 10, TRUE , TRUE

		SSBGData  3,  0, 1,  0, TRUE , FALSE
		SSBGData  3,  0, 1,  2, TRUE , FALSE
		SSBGData  3,  0, 1,  4, TRUE , FALSE
		SSBGData  3,  0, 1,  6, TRUE , FALSE
		SSBGData  3,  0, 1,  8, TRUE , FALSE

		SSBGData  7,  8, 1,  0, FALSE, FALSE
		SSBGData  7, 10, 1,  1, FALSE, FALSE
		SSBGData -1, 12, 1,  2, FALSE, FALSE
		SSBGData -1, 12, 1,  2, FALSE, FALSE
		SSBGData  7, 10, 1,  1, FALSE, FALSE
		SSBGData  7,  8, 1,  0, FALSE, FALSE
		SSBGData  3,  0, 0,  8, TRUE , FALSE
		SSBGData  3,  0, 0,  6, TRUE , FALSE
		SSBGData  3,  0, 0,  4, TRUE , FALSE
		SSBGData  3,  0, 0,  2, TRUE , FALSE
		SSBGData  3,  0, 0,  0, TRUE , TRUE

		SSBGData  3,  0, 0, 10, TRUE , FALSE
		SSBGData  3,  0, 0, 12, TRUE , FALSE
		SSBGData  3,  0, 0, 14, TRUE , FALSE
		SSBGData  3,  0, 0, 16, TRUE , FALSE
		SSBGData  3,  0, 0, 18, TRUE , FALSE

		SSBGData  7,  2, 0,  3, FALSE, FALSE
		SSBGData  7,  4, 0,  4, FALSE, FALSE
		SSBGData -1,  6, 0,  5, FALSE, FALSE
		SSBGData -1,  6, 0,  5, FALSE, FALSE
		SSBGData  7,  4, 0,  4, FALSE, FALSE
		SSBGData  7,  2, 0,  3, FALSE, FALSE
		even

Pal_S1SSCyc1:	binclude	"palette/Cycle - Special Stage 1.bin"
		even
Pal_S1SSCyc2:	binclude	"palette/Cycle - Special Stage 2.bin"
		even

; ---------------------------------------------------------------------------
; Subroutine to	make the special stage background animated
; ---------------------------------------------------------------------------

; =============== S U B R O U T I N E =======================================


S1SS_BgAnimate:
		move.w	(v_bsbganim).w,d0
		bne.s	loc_5634
		clr.w	(Camera_BG_Y_pos).w
		move.w	(Camera_BG_Y_pos).w,(v_bgscrposy_vdp).w

loc_5634:
		cmpi.w	#8,d0
		bhs.s	loc_568C
		cmpi.w	#6,d0
		bne.s	loc_564E
		addq.w	#1,(Camera_BG3_X_pos).w
		addq.w	#1,(Camera_BG_Y_pos).w
		move.w	(Camera_BG_Y_pos).w,(v_bgscrposy_vdp).w

loc_564E:
		lea	byte_5709(pc),a1
		lea	(v_ssbg_sines).w,a3
		moveq	#10-1,d3

loc_5664:
		move.w	2(a3),d0
		bsr.w	CalcSine
		move.w	(a1)+,d2
		muls.w	d0,d2
		swap	d2
		move.w	d2,(a3)+
		move.w	(a1)+,d2
		add.w	d2,(a3)+
		dbf	d3,loc_5664
		lea	(v_ssbg_sines).w,a3
		lea	byte_56F6(pc),a2
		bra.s	loc_56BC
; ---------------------------------------------------------------------------

loc_568C:
		cmpi.w	#$C,d0
		bne.s	loc_56B2
		subq.w	#1,(Camera_BG3_X_pos).w
		lea	(v_ssscroll_buffer).l,a3
		move.l	#$18000,d2
		moveq	#7-1,d1

loc_56A2:
		move.l	(a3),d0
		sub.l	d2,d0
		move.l	d0,(a3)+
		subi.l	#$2000,d2
		dbf	d1,loc_56A2

loc_56B2:
		lea	(v_ssscroll_buffer).l,a3
		lea	byte_5701(pc),a2

loc_56BC:
		lea	(v_hscrolltablebuffer).w,a1
		move.w	(Camera_BG3_X_pos).w,d0
		neg.w	d0
		swap	d0
		moveq	#0,d3
		move.b	(a2)+,d3
		move.w	(Camera_BG_Y_pos).w,d2
		neg.w	d2
		andi.w	#$FF,d2
		add.w	d2,d2
		add.w	d2,d2

loc_56D8:
		move.w	(a3),d0
		addq.w	#4,a3
		moveq	#0,d1
		move.b	(a2)+,d1
		subq.w	#1,d1

loc_56E2:
		move.l	d0,(a1,d2.w)
		addq.w	#4,d2
		andi.w	#$3FC,d2
		dbf	d1,loc_56E2
		dbf	d3,loc_56D8
		bra.w	S1SS_BgPrepare
; End of function S1SS_BgAnimate

; ---------------------------------------------------------------------------
byte_56F6:				; SStage_Scroll_Buffer2
		dc.b 9, $28		; d3, d1
		dc.b $18, $10
		dc.b $28, $18
		dc.b $10, $30
		dc.b $18, 8
		dc.b $10, 0
byte_5701:				; SStage_Scroll_Buffer
		dc.b 6, $30		; d3, d1
		dc.b $30, $30
		dc.b $28, $18
		dc.b $18, $18
byte_5709:
		dc.w $800, 2		; sin, cos
		dc.w $400, -1
		dc.w $200, 3
		dc.w $800, -1
		dc.w $400, 2
		dc.w $200, 3
		dc.w $800, -3
		dc.w $400, 2
		dc.w $200, 3
		dc.w $200, -1
; Keep the Z80 banks at the first available $8000 boundary. The scene
; entry points and their short absolute addresses are all above this line.
; Keep the ROM palette payloads with the other art to leave room here.
		include "_inc/ROM Audio Banks.asm"

		include "_inc/Title Menu.asm"

; ---------------------------------------------------------------------------
; Rotating bonus-stage layout, following S3&K's Slots_RenderLayout.
; Its grid tiles use the S1 mapping ABI: byte count and five bytes per piece.
; Ordinary objects use the S3&K renderer before this routine appends the grid.
; Share the ordinary renderer's fixed SAT links and append its hidden terminator.
; ---------------------------------------------------------------------------
BS_ShowLayout:
		bsr.w	SS_AniWallsRings
		bsr.w	SS_AniItems
		move.b	(v_ssangle).l,d0
		jsr	(CalcSine).l
		; In screen space, one cell to the right adds (cos, sin)*24.
		; One row down adds (-sin, cos)*24. Keep both in signed 16.16.
		move.w	d0,d4
		move.w	d1,d5
		muls.w	#S1SS_CellSize,d4
		muls.w	#S1SS_CellSize,d5
		lsl.l	#8,d4
		lsl.l	#8,d5

		; Reuse the padded-window lookups for its address and the
		; camera remainders. a0 survives the coordinate loop.
		lea	(v_ssbuffer1).l,a0
		move.w	(Camera_X_pos).w,d2
		lea	(BS_ColLUT).l,a6
		moveq	#0,d6
		move.b	(a6,d2.w),d6		; column = X / 24
		adda.w	d6,a0
		move.w	d6,d7
		add.w	d6,d6
		add.w	d7,d6
		lsl.w	#3,d6			; column * 24
		sub.w	d2,d6			; -(X % 24)
		move.w	d6,d2
		subi.w	#$B4,d2
		move.w	(Camera_Y_pos).w,d3
		move.w	d3,d6
		add.w	d6,d6
		lea	(BS_RowLUT).l,a6
		move.w	(a6,d6.w),d6		; row * $80
		adda.w	d6,a0
		lsr.w	#4,d6			; row * 8
		move.w	d6,d7
		add.w	d6,d6
		add.w	d7,d6			; row * 24
		sub.w	d3,d6			; -(Y % 24)
		move.w	d6,d3
		subi.w	#$B4,d3

		; Rotate the first cell once. Accumulate from its exact position
		; across columns and rows, rounding only when writing a coordinate.
		move.w	d1,d6
		muls.w	d2,d6
		muls.w	d0,d2
		muls.w	d3,d0
		muls.w	d1,d3
		sub.l	d0,d6			; X = dx*cos - dy*sin
		add.l	d2,d3			; Y = dx*sin + dy*cos
		lsl.l	#8,d6
		lsl.l	#8,d3
		movea.l	d6,a3			; row origin X
		movea.l	d3,a4			; row origin Y
		lea	(v_ssbuffer3).l,a1
		moveq	#16-1,d7

.loop_gridrow:
		move.l	a3,d2
		move.l	a4,d3
		moveq	#4-1,d6			; four groups of four cells
.loop_gridcells:
	rept 4
		move.l	d2,d0			; keep integer X in the high word
		move.l	d3,d1
		swap	d1			; take integer Y from the high word
		move.w	d1,d0
		move.l	d0,(a1)+		; store the signed X/Y pair together
		add.l	d5,d2
		add.l	d4,d3
	endm
		dbf	d6,.loop_gridcells
		suba.l	d4,a3
		adda.l	d5,a4
		dbf	d7,.loop_gridrow

		; Append cells in row order after the ordinary sprite renderer.
		lea	(v_ssbuffer3).l,a4
		lea	(v_ssblocktypes).l,a6
		lea	(Sprite_Table).w,a2
		moveq	#0,d5
		move.b	(v_spritecount).w,d5
		move.w	d5,d0
		lsl.w	#3,d0
		adda.w	d0,a2
		; Render_Sprites leaves a hidden terminator at the first free entry.
		; Repair its link once, retaining all the other initialized links.
		moveq	#Sprite_Table_Max-1,d0
		sub.w	d5,d0			; remaining entries minus one
		bmi.w	.full
		beq.s	.links_ready		; entry 79 always has link zero
		addq.b	#1,d5
		move.b	d5,3(a2)
.links_ready:
		move.w	d0,d5
		moveq	#16-1,d7

.row:
		moveq	#16-1,d6
.cell:
		move.b	(a0)+,d0
		beq.w	.nextcell
		cmpi.b	#$4E,d0			; last valid layout item
		bhi.w	.nextcell
		; Clip relative coordinates first; only accepted cells need SAT bias.
		move.w	(a4),d3
		cmpi.w	#112-288,d3
		blt.s	.nextcell
		cmpi.w	#464-288,d3
		bge.s	.nextcell
		move.w	2(a4),d2
		cmpi.w	#112-240,d2
		blt.s	.nextcell
		cmpi.w	#368-240,d2
		bge.s	.nextcell
		addi.w	#288,d3
		addi.w	#240,d2
		ext.w	d0			; accepted IDs are positive bytes
		lsl.w	#3,d0
		lea	(a6,d0.w),a5
		movea.l	(a5)+,a1		; mappings pointer
		move.w	(a5)+,d1		; frame ID
		add.w	d1,d1
		adda.w	(a1,d1.w),a1
		movea.w	(a5)+,a3		; base tile and attributes
		moveq	#0,d1
		move.b	(a1)+,d1
		subq.b	#1,d1
		bmi.s	.nextcell

		; Read S1's five-byte pieces and write hardware SAT entries.
.draw_piece:
		move.b	(a1)+,d0
		ext.w	d0
		add.w	d2,d0
		move.w	d0,(a2)+		; Y
		move.b	(a1)+,(a2)+		; size
		addq.w	#1,a2			; preserve initialized link
		move.b	(a1)+,d0
		lsl.w	#8,d0
		move.b	(a1)+,d0
		add.w	a3,d0
		move.w	d0,(a2)+		; pattern and attributes
		move.b	(a1)+,d0
		ext.w	d0
		add.w	d3,d0
		andi.w	#$1FF,d0
		bne.s	.write_x
		addq.w	#1,d0			; avoid the VDP's X=0 sprite mask
.write_x:
		move.w	d0,(a2)+
		subq.w	#1,d5
		dbmi	d1,.draw_piece		; mapping count and SAT limit together
		; DBcc and address arithmetic preserve N from the capacity counter.
		; Cascade through the cell/row loops, testing exhaustion only at exit.
		addq.w	#4,a4
		dbmi	d6,.cell
		lea	S1SS_LayoutStride-16(a0),a0
		dbmi	d7,.row
		bra.s	.finish

.nextcell:
		; Rejected cells have clipping flags, not the capacity flags.
		addq.w	#4,a4
		dbf	d6,.cell
		lea	S1SS_LayoutStride-16(a0),a0
		dbf	d7,.row
.finish:
		tst.w	d5
		bmi.s	.full
		moveq	#Sprite_Table_Max-1,d0
		sub.w	d5,d0
		move.b	d0,(v_spritecount).w
		clr.l	(a2)			; terminate after the final appended sprite
		rts
.full:
		move.b	#Sprite_Table_Max,(v_spritecount).w
		clr.b	-5(a2)			; full SAT: terminate its final link
		rts

; ---------------------------------------------------------------------------
; Subroutine to	animate	walls and rings	in the special stage
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||


SS_AniWallsRings:
		lea	(v_ssbuffer2+5).l,a1
		subq.b	#1,(v_ani1_time).w
		bpl.s	loc_19CFA
		move.b	#4-1,(v_ani1_time).w
		addq.b	#1,(v_ani1_frame).w
		andi.b	#7,(v_ani1_frame).w

loc_19CFA:
		subq.b	#1,(v_ani2_time).w
		bpl.s	loc_19D16
		move.b	#7,(v_ani2_time).w
		addq.b	#1,(v_ani2_frame).w
		andi.b	#1,(v_ani2_frame).w

loc_19D16:
		move.b	(v_ani2_frame).w,d0
		move.b	d0,$138(a1)
		move.b	d0,S1SS_SolidGhostItem*8(a1)
		tst.b	(v_ssghost_solid).l
		beq.s	.ghost_ready
		move.b	d0,S1SS_GhostItem*8(a1)
.ghost_ready:
		move.b	d0,$148(a1)
		move.b	d0,$150(a1)
		move.b	d0,S1SS_CyanItem*8(a1)
		move.b	d0,$1D8(a1)
		move.b	d0,$1E0(a1)
		move.b	d0,$1E8(a1)
		move.b	d0,$1F0(a1)
		move.b	d0,$1F8(a1)
		move.b	d0,$200(a1)
		subq.b	#1,(v_ani3_time).w
		bpl.s	loc_19D58
		move.b	#4,(v_ani3_time).w
		addq.b	#1,(v_ani3_frame).w
		andi.b	#3,(v_ani3_frame).w

loc_19D58:
		move.b	(v_ani3_frame).w,d0
		move.b	d0,$168(a1)
		move.b	d0,$170(a1)
		move.b	d0,$178(a1)
		move.b	d0,$180(a1)
		subq.b	#1,(v_ani0_time).w
		bpl.s	loc_19D82
		move.b	#7,(v_ani0_time).w
		subq.b	#1,(v_ani0_frame).w
		andi.b	#7,(v_ani0_frame).w

loc_19D82:
		lea	(v_ssbuffer2+$16).l,a1
		lea	(S1SS_WaRiVramSet).l,a0
		moveq	#0,d0
		move.b	(v_ani0_frame).w,d0
		add.w	d0,d0
		lea	(a0,d0.w),a0
		move.w	(a0),(a1)
		move.w	2(a0),8(a1)
		move.w	4(a0),$10(a1)
		move.w	6(a0),$18(a1)
		move.w	8(a0),$20(a1)
		move.w	$A(a0),$28(a1)
		move.w	$C(a0),$30(a1)
		move.w	$E(a0),$38(a1)
		adda.w	#$20,a0
		adda.w	#$48,a1
		move.w	(a0),(a1)
		move.w	2(a0),8(a1)
		move.w	4(a0),$10(a1)
		move.w	6(a0),$18(a1)
		move.w	8(a0),$20(a1)
		move.w	$A(a0),$28(a1)
		move.w	$C(a0),$30(a1)
		move.w	$E(a0),$38(a1)
		adda.w	#$20,a0
		adda.w	#$48,a1
		move.w	(a0),(a1)
		move.w	2(a0),8(a1)
		move.w	4(a0),$10(a1)
		move.w	6(a0),$18(a1)
		move.w	8(a0),$20(a1)
		move.w	$A(a0),$28(a1)
		move.w	$C(a0),$30(a1)
		move.w	$E(a0),$38(a1)
		adda.w	#$20,a0
		adda.w	#$48,a1
		move.w	(a0),(a1)
		move.w	2(a0),8(a1)
		move.w	4(a0),$10(a1)
		move.w	6(a0),$18(a1)
		move.w	8(a0),$20(a1)
		move.w	$A(a0),$28(a1)
		move.w	$C(a0),$30(a1)
		move.w	$E(a0),$38(a1)
		adda.w	#$20,a0
		adda.w	#$48,a1
		rts
; End of function SS_AniWallsRings

; ---------------------------------------------------------------------------
S1SS_WaRiVramSet:
		; Keep the wall base symbolic when moving the stage art.
		dc.w ArtTile_SS_Wall, ArtTile_SS_Wall|$6000, ArtTile_SS_Wall, ArtTile_SS_Wall
		dc.w ArtTile_SS_Wall, ArtTile_SS_Wall, ArtTile_SS_Wall, ArtTile_SS_Wall|$6000
		dc.w ArtTile_SS_Wall, ArtTile_SS_Wall|$6000, ArtTile_SS_Wall, ArtTile_SS_Wall
		dc.w ArtTile_SS_Wall, ArtTile_SS_Wall, ArtTile_SS_Wall, ArtTile_SS_Wall|$6000
		dc.w ArtTile_SS_Wall|$2000, ArtTile_SS_Wall, ArtTile_SS_Wall|$2000, ArtTile_SS_Wall|$2000
		dc.w ArtTile_SS_Wall|$2000, ArtTile_SS_Wall|$2000, ArtTile_SS_Wall|$2000, ArtTile_SS_Wall
		dc.w ArtTile_SS_Wall|$2000, ArtTile_SS_Wall, ArtTile_SS_Wall|$2000, ArtTile_SS_Wall|$2000
		dc.w ArtTile_SS_Wall|$2000, ArtTile_SS_Wall|$2000, ArtTile_SS_Wall|$2000, ArtTile_SS_Wall
		dc.w ArtTile_SS_Wall|$4000, ArtTile_SS_Wall|$2000, ArtTile_SS_Wall|$4000, ArtTile_SS_Wall|$4000
		dc.w ArtTile_SS_Wall|$4000, ArtTile_SS_Wall|$4000, ArtTile_SS_Wall|$4000, ArtTile_SS_Wall|$2000
		dc.w ArtTile_SS_Wall|$4000, ArtTile_SS_Wall|$2000, ArtTile_SS_Wall|$4000, ArtTile_SS_Wall|$4000
		dc.w ArtTile_SS_Wall|$4000, ArtTile_SS_Wall|$4000, ArtTile_SS_Wall|$4000, ArtTile_SS_Wall|$2000
		dc.w ArtTile_SS_Wall|$6000, ArtTile_SS_Wall|$4000, ArtTile_SS_Wall|$6000, ArtTile_SS_Wall|$6000
		dc.w ArtTile_SS_Wall|$6000, ArtTile_SS_Wall|$6000, ArtTile_SS_Wall|$6000, ArtTile_SS_Wall|$4000
		dc.w ArtTile_SS_Wall|$6000, ArtTile_SS_Wall|$4000, ArtTile_SS_Wall|$6000, ArtTile_SS_Wall|$6000
		dc.w ArtTile_SS_Wall|$6000, ArtTile_SS_Wall|$6000, ArtTile_SS_Wall|$6000, ArtTile_SS_Wall|$4000
		even
; ---------------------------------------------------------------------------
; Subroutine to	remove items when you collect them in the special stage
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||


SS_RemoveCollectedItem:
		lea	(v_ssitembuffer).l,a2
		move.w	#(v_ssitembuffer_end-v_ssitembuffer)/8-1,d0

.loop:
		tst.b	(a2)
		beq.s	.return
		addq.w	#8,a2
		dbf	d0,.loop
.return:	rts
; End of function SS_RemoveCollectedItem

; ---------------------------------------------------------------------------
; Subroutine to	animate	special	stage items when you touch them
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||


SS_AniItems:
		lea	(v_ssitembuffer).l,a0
		move.w	#(v_ssitembuffer_end-v_ssitembuffer)/8-1,d7

.loop:
		moveq	#0,d0
		move.b	(a0),d0
		beq.s	.no_update
		lsl.w	#2,d0
		movea.l	S1SS_AniIndex-4(pc,d0.w),a1
		jsr	(a1)

.no_update:
		addq.w	#8,a0
		dbf	d7,.loop
.return:	rts
; End of function SS_AniItems

; ---------------------------------------------------------------------------
S1SS_AniIndex:
		dc.l SS_AniRingSparks
		dc.l SS_AniBumper
		dc.l SS_Ani1Up
		dc.l SS_AniReverse
		dc.l SS_AniEmeraldSparks
		dc.l SS_AniGlassBlock
; ---------------------------------------------------------------------------

SS_AniRingSparks:
		subq.b	#1,2(a0)
		bpl.s	SS_AniItems.return
		move.b	#5,2(a0)
		moveq	#0,d0
		move.b	3(a0),d0
		addq.b	#1,3(a0)
		movea.l	4(a0),a1
		move.b	SS_AniRingData(pc,d0.w),d0
		move.b	d0,(a1)
		bne.s	SS_AniItems.return
		clr.l	(a0)
		clr.l	4(a0)
		rts
; ---------------------------------------------------------------------------
SS_AniRingData:	dc.b $42, $43, $44, $45, 0
		even
; ---------------------------------------------------------------------------

SS_AniBumper:
		subq.b	#1,2(a0)
		bpl.s	SS_AniItems.return
		move.b	#7,2(a0)
		moveq	#0,d0
		move.b	3(a0),d0
		addq.b	#1,3(a0)
		movea.l	4(a0),a1
		move.b	SS_AniBumpData(pc,d0.w),d0
		bne.s	SS_AniReverse.update
		clr.l	(a0)
		clr.l	4(a0)
		move.b	#$25,(a1)
		rts
; ---------------------------------------------------------------------------
SS_AniBumpData:	dc.b $32, $33, $32, $33, 0
		even
; ---------------------------------------------------------------------------

SS_Ani1Up:
		subq.b	#1,2(a0)
		bpl.s	SS_AniReverse.return
		move.b	#5,2(a0)
		moveq	#0,d0
		move.b	3(a0),d0
		addq.b	#1,3(a0)
		movea.l	4(a0),a1
		move.b	SS_Ani1UpData(pc,d0.w),d0	; shared across objects
		move.b	d0,(a1)
		bne.s	SS_AniReverse.return
		clr.l	(a0)
		clr.l	4(a0)
		rts
; ---------------------------------------------------------------------------

SS_AniReverse:
		subq.b	#1,2(a0)
		bpl.s	SS_AniReverse.return
		move.b	#7,2(a0)
		moveq	#0,d0
		move.b	3(a0),d0
		addq.b	#1,3(a0)
		movea.l	4(a0),a1
		move.b	SS_AniRevData(pc,d0.w),d0
		bne.s	.update
		clr.l	(a0)
		clr.l	4(a0)
		move.b	#$2B,(a1)
		rts
; ---------------------------------------------------------------------------

.update:
		move.b	d0,(a1)
.return:	rts
; ---------------------------------------------------------------------------

SS_AniEmeraldSparks:
		subq.b	#1,2(a0)
		bpl.s	SS_AniReverse.return
		move.b	#5,2(a0)
		moveq	#0,d0
		move.b	3(a0),d0
		addq.b	#1,3(a0)
		movea.l	4(a0),a1
		move.b	SS_Ani1UpData(pc,d0.w),d0	; shared across objects
		move.b	d0,(a1)
		bne.s	SS_AniReverse.return
		clr.l	(a0)
		clr.l	4(a0)
		move.b	#4,(v_objspace+obRoutine).w
		move.w	#SndID_Goal,d0
		jmp	(PlaySound_Special).w
; ---------------------------------------------------------------------------
SS_Ani1UpData:	dc.b $46, $47, $48, $49, 0
SS_AniRevData:	dc.b $2B, $31, $2B, $31, 0
SS_AniGlassData:dc.b $4B, $4C, $4D, $4E, $4B, $4C, $4D, $4E, 0
		even
; ---------------------------------------------------------------------------

SS_AniGlassBlock:
		subq.b	#1,2(a0)
		bpl.s	SS_AniReverse.return
		move.b	#1,2(a0)
		moveq	#0,d0
		move.b	3(a0),d0
		addq.b	#1,3(a0)
		movea.l	4(a0),a1
		move.b	SS_AniGlassData(pc,d0.w),d0
		move.b	d0,(a1)
		bne.s	SS_AniReverse.return
		move.b	4(a0),(a1)
		clr.l	(a0)
		clr.l	4(a0)
		rts
; ---------------------------------------------------------------------------
; Special stage	layout pointers
; ---------------------------------------------------------------------------
Bonus_LayoutIndex:
		dc.l BS_1
		dc.l BS_2
		dc.l BS_3
		dc.l BS_4
		dc.l BS_5
		dc.l BS_6
		dc.l BS_7
Bonus_LayoutIndex_End:
		even
; ---------------------------------------------------------------------------
; Subroutine to	load the bonus stage layout
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||


BonusStage_Load:
		clr.b	(v_ss_emerald_collected).w	; success belongs to this attempt
		moveq	#S1SS_StageCount-1,d2
.next_stage:
		moveq	#0,d0
		move.b	(v_lastbonus).w,d0	; load number of last bonus stage entered
		addq.b	#1,(v_lastbonus).w
		cmpi.b	#S1SS_StageCount,(v_lastbonus).w
		blo.s	S1SS_ChkEmldNum
		sf	(v_lastbonus).w		; wrap after the final stage

S1SS_ChkEmldNum:
		cmpi.b	#ChaosEmerald_Count,(v_emeralds).w	; do you have all emeralds?
		beq.s	S1SS_LoadData		; if yes, branch
		moveq	#0,d1
		move.b	(v_emeralds).w,d1
		subq.b	#1,d1
		blo.s	S1SS_LoadData
		lea	(v_emldlist).w,a3	; check which emeralds you have

S1SS_ChkEmldLoop:
		cmp.b	(a3,d1.w),d0
		bne.s	S1SS_ChkEmldRepeat
		dbf	d2,BonusStage_Load.next_stage
		; Keep malformed ownership data inside the stage pointer table.
		moveq	#S1SS_StageCount-1,d0
		bra.s	S1SS_LoadData
; ---------------------------------------------------------------------------

S1SS_ChkEmldRepeat:
		dbf	d1,S1SS_ChkEmldLoop

S1SS_LoadData:
		; Load player position data
		lsl.w	#2,d0
		lea	Bonus_StartLoc(pc,d0.w),a1
		move.w	(a1)+,(v_player+obX).w
		move.w	(a1)+,(v_player+obY).w
		; Load layout data
		movea.l	Bonus_LayoutIndex(pc,d0.w),a0
		lea	(v_ssbuffer2).l,a1
		jsr	(KosPlusDec).w
		; Clear everything from v_ssbuffer1 to v_ssbuffer2
		lea	(v_ssbuffer1).l,a1
		move.w	#bytesToLcnt(v_ssbuffer2-v_ssbuffer1),d0

S1SS_ClrRAM3:
		clr.l	(a1)+
		dbf	d0,S1SS_ClrRAM3
		; Copy $1000 of data from v_ssbuffer2 to v_ssblockbuffer,
		; inserting $40 bytes of padding for every $40 bytes copied.
		lea	(v_ssblockbuffer).l,a1
		lea	(v_ssbuffer2).l,a0
		moveq	#bytesToXcnt(v_ssblockbuffer_end-v_ssblockbuffer,$80),d1
-		moveq	#$40-1,d2
-		move.b	(a0)+,(a1)+
		dbf	d2,-
		lea	$40(a1),a1
		dbf	d1,--

		lea	(v_ssblocktypes+8).l,a1
		lea	(S1SS_MapIndex).l,a0
		moveq	#bytesToXcnt(S1SS_MapIndex_End-S1SS_MapIndex,6),d1
-		move.l	(a0)+,(a1)+
		clr.w	(a1)+
		move.b	-4(a0),-1(a1)
		move.w	(a0)+,(a1)+
		dbf	d1,-
		; Layout decompression shared this space. Initialize animations,
		; contact lists and the ghost state together before the first frame.
		lea	(v_ssitembuffer).l,a1
		move.w	#bytesToLcnt(v_ssbuffer3-v_ssitembuffer),d1

-		clr.l	(a1)+
		dbf	d1,-
		rts
; End of function BonusStage_Load

; ---------------------------------------------------------------------------
; Bonus stage start locations
; ---------------------------------------------------------------------------
Bonus_StartLoc:	include	"_inc/Start Location Array - Bonus Stages.asm"
		even
; ---------------------------------------------------------------------------
		include	"objects/Bonus & Special Stages/04 Player in Bonus Stage.asm"
; ---------------------------------------------------------------------------
LevelSizeLoad:
		clr.w	(Scroll_flags).w
		clr.w	(Scroll_flags_BG).w
		clr.w	(Scroll_flags_BG2).w
		clr.w	(Scroll_flags_BG3).w
		clr.b	(Deform_lock).w
		moveq	#0,d0
		move.b	d0,(Dynamic_Resize_Routine).w
		move.w	(Current_ZoneAndAct).w,d0
		lsl.b	#6,d0
		lsr.w	#3,d0
		lea	LevelSizeArray(pc,d0.w),a0
		move.l	(a0)+,d0
		move.l	d0,(Camera_Min_X_pos).w
		move.l	d0,(Camera_Min_X_pos_target).w
		move.l	(a0)+,d0
		move.l	d0,(Camera_Min_Y_pos).w
		move.l	d0,(Camera_Min_Y_pos_target).w
		move.w	#Camera_LookCenter,(Camera_Y_pos_bias).w
		bra.w	LevelSize_CheckLamp
; ===========================================================================
LevelSizeArray:
		;    |-------------------------------------Left boundary
		;    |      |------------------------------Right boundary
		;    |      |      |-----------------------Top boundary
		;    |      |      |      |----------------Bottom boundary
		dc.w $0000, $24BF, $0200, $0500	; GHZ1
		dc.w $0000, $1EBF, $0200, $0500	; GHZ2
		dc.w $0000, $2960, $0200, $0500	; GHZ3
		dc.w $0000, $2ABF, $0200, $0700	; GHZ4: reach the water below the entrance gap
		dc.w $0000, $3FFF, $0000, $0720	; LZ1
		dc.w $0000, $3FFF, $0000, $0720	; LZ2
		dc.w $0000, boss_lz_end-1, $FF00, $0800	; LZ3: vertical waterfall loop
		dc.w $0000, $3FFF, $0000, $0720	; LZ4
		dc.w $0000, $2780, $0000, $0720	; CPZ1
		dc.w $0000, $2A80, $0000, $0720	; CPZ2
		dc.w $0000, $3FFF, $0000, $0720	; CPZ3 (MZ3)
		dc.w $0000, $3FFF, $0000, $0720	; CPZ4 (MZ4)
		dc.w $0000, $29A0, $0300, $0620	; EHZ1
		dc.w $0000, $2940, $0300, $0720	; EHZ2
		dc.w $0000, $25C0, $0300, $0A20	; EHZ3
		dc.w $0000, $3FFF, $0300, $0A20	; EHZ4
		dc.w $0000, $3FFF, $0000, $0720	; HPZ1 (SYZ1)
		dc.w $0000, $3FFF, $0000, $0720	; HPZ2 (SYZ2)
		dc.w $0000, $3FFF, $0000, $0720	; HPZ3 (SYZ3)
		dc.w $0000, $3FFF, $0000, $0720	; HPZ4 (SYZ4)
		dc.w $0000, $3FFF, $0000, $0720	; HTZ1 (SBZ1)
		dc.w $0000, $1E40, $FF00, $0720	; HTZ2 (SBZ2)
		dc.w $0000, $3FFF, $0510, $0720	; HTZ3 (SBZ3)
		dc.w $0000, $3FFF, $0000, $0720	; HTZ4 (SBZ4)
		dc.w $0000, $3FFF, $0500, $0610	; MTZ1 (Was S1 Good Ending)
		dc.w $0000, $0600, $0000, $0200 ; $06 act 2
		dc.w $0000, $0600, $0000, $0200 ; $06 act 3
		dc.w $0000, $0600, $0000, $0200 ; $06 act 4
		; The following levels don't exist yet:
		dc.w $0000, $0600, $0000, $0200 ; $07 act 1
		dc.w $0000, $0600, $0000, $0200 ; $07 act 2
		dc.w $0000, $0600, $0000, $0200 ; $07 act 3
		dc.w $0000, $0600, $0000, $0200 ; $07 act 4
		dc.w $0000, $21C0, $0000, $0720 ; $08 act 1
		dc.w $0000, $1E40, $FF00, $0800 ; $08 act 2
		dc.w $0000, $0600, $0000, $0200 ; $08 act 3
		dc.w $0000, $0600, $0000, $0200 ; $08 act 4
		dc.w $0000, $0600, $0000, $0200 ; $09 act 1
		dc.w $0000, $0600, $0000, $0200 ; $09 act 2
		dc.w $0000, $0600, $0000, $0200 ; $09 act 3
		dc.w $0000, $0600, $0000, $0200 ; $09 act 4
		dc.w $0000, $0600, $0000, $0200 ; $0A act 1
		dc.w $0000, $0600, $0000, $0200 ; $0A act 2
		dc.w $0000, $0600, $0000, $0200 ; $0A act 3
		dc.w $0000, $0600, $0000, $0200 ; $0A act 4
		dc.w $0000, $0600, $0000, $0200 ; $0B act 1
		dc.w $0000, $0600, $0000, $0200 ; $0B act 2
		dc.w $0000, $0600, $0000, $0200 ; $0B act 3
		dc.w $0000, $0600, $0000, $0200 ; $0B act 4
		dc.w $0000, $0600, $0000, $0200 ; $0C act 1
		dc.w $0000, $0600, $0000, $0200 ; $0C act 2
		dc.w $0000, $0600, $0000, $0200 ; $0C act 3
		dc.w $0000, $0600, $0000, $0200 ; $0C act 4
		dc.w $0000, $0600, $0000, $0200 ; $0D act 1
		dc.w $0000, $0600, $0000, $0200 ; $0D act 2
		dc.w $0000, $0600, $0000, $0200 ; $0D act 3
		dc.w $0000, $0600, $0000, $0200 ; $0D act 4
		dc.w $0000, $0600, $0000, $0200 ; $0E act 1
		dc.w $0000, $0600, $0000, $0200 ; $0E act 2
		dc.w $0000, $0600, $0000, $0200 ; $0E act 3
		dc.w $0000, $0600, $0000, $0200 ; $0E act 4
		dc.w $0000, $1E97, $0000, $0710 ; $0F act 1 - Metallic Madness
		dc.w $0000, $1E97, $0000, $0710 ; $0F act 2 - Metallic Madness
		dc.w $0000, $0600, $0000, $0200 ; $0F act 3
		dc.w $0000, $0600, $0000, $0200 ; $0F act 4
		dc.w $0000, $3FFF, $0000, $0800	; ZONE 10 1
		dc.w $0000, $3FFF, $0000, $0800	; ZONE 10 2
		dc.w $0000, $3FFF, $0000, $0800	; ZONE 10 3
		dc.w $0000, $3FFF, $0000, $0800	; ZONE 10 4
; ===========================================================================

S1EndingStartLoc:
		dc.w  $50,   $5B0, $EA0,  $46C, $1750, $BD,  $A00,  $62C
		dc.w  $BB0,  $34C, $1570, $16C, $1B0,  $72C, $1400, $4AC
; ===========================================================================

LevelSize_CheckLamp:
		tst.b	(TimeWarp_Target).l
		beq.s	.check_checkpoint
		move.w	(TimeWarp_ResumeX).l,d1
		move.w	(TimeWarp_ResumeY).l,d0
		move.w	d1,(v_player+obX).w
		move.w	d0,(v_player+obY).w
		bra.s	LevelSize_StartLocLoaded
.check_checkpoint:
		tst.b	(v_lastlamp).w
		beq.s	LevelSize_StartLoc
		jsr	(Lamppost_LoadInfo).l
		move.w	(v_player+obX).w,d1
		move.w	(v_player+obY).w,d0
		bra.s	LevelSize_StartLocLoaded
; ---------------------------------------------------------------------------

LevelSize_StartLoc:
		move.w	(Current_ZoneAndAct).w,d0
		lsl.b	#6,d0
		lsr.w	#4,d0
		lea	StartLocArray(pc,d0.w),a1
		tst.w	(f_demo).w	; is this an ending demo?
		bpl.s	loc_58CE	; if not, skip this part

		move.w	(v_creditsnum).w,d0
		subq.w	#1,d0
		lsl.w	#2,d0
		lea	S1EndingStartLoc(pc,d0.w),a1

loc_58CE:
		moveq	#0,d1
		move.w	(a1)+,d1
		move.w	d1,(v_player+obX).w
		moveq	#0,d0
		move.w	(a1),d0
		move.w	d0,(v_player+obY).w

LevelSize_StartLocLoaded:
		subi.w	#$A0,d1
		bhs.s	loc_58E6
		moveq	#0,d1

loc_58E6:
		move.w	(Camera_Max_X_pos).w,d2
		cmp.w	d2,d1
		blo.s	loc_58F0
		move.w	d2,d1

loc_58F0:
		move.w	d1,(Camera_X_pos).w
		subi.w	#$60,d0
		bhs.s	loc_5900
		moveq	#0,d0

loc_5900:
		cmp.w	(Camera_Max_Y_pos).w,d0
		blt.s	loc_590A
		move.w	(Camera_Max_Y_pos).w,d0

loc_590A:
		move.w	d0,(Camera_Y_pos).w
		; The streamer expects the opposite of each camera's current bit 4.
		; A fixed $1010 skips the first row/column at nonzero start positions.
		move.b	d1,(Horiz_block_crossed_flag).w
		andi.b	#$10,(Horiz_block_crossed_flag).w
		eori.b	#$10,(Horiz_block_crossed_flag).w
		move.b	d0,(Verti_block_crossed_flag).w
		andi.b	#$10,(Verti_block_crossed_flag).w
		eori.b	#$10,(Verti_block_crossed_flag).w
		bra.w	BgScrollSpeed
; End of function LevelSizeLoad

; ---------------------------------------------------------------------------
StartLocArray:
		binclude	"startpos/GHZ_1.bin"	; GHZ1
		binclude	"startpos/GHZ_2.bin"	; GHZ2
		binclude	"startpos/GHZ_3.bin"	; GHZ3
		binclude	"startpos/GHZ_4.bin"	; GHZ4
		binclude	"startpos/LZ_1.bin"	; LZ1
		binclude	"startpos/LZ_2.bin"	; LZ2
		binclude	"startpos/LZ_3.bin"	; LZ3
		binclude	"startpos/LZ_4.bin"	; LZ4
		binclude	"startpos/CPZ_1.bin"	; CPZ1
		binclude	"startpos/CPZ_2.bin"	; CPZ2
		binclude	"startpos/CPZ_3.bin"	; CPZ3
		binclude	"startpos/CPZ_4.bin"	; CPZ4
		binclude	"startpos/EHZ_1.bin"	; EHZ1
		binclude	"startpos/EHZ_2.bin"	; EHZ2
		binclude	"startpos/EHZ_3.bin"	; EHZ3
		binclude	"startpos/EHZ_4.bin"	; EHZ4
		binclude	"startpos/HPZ_1.bin"	; HPZ1
		binclude	"startpos/HPZ_2.bin"	; HPZ2
		binclude	"startpos/HPZ_3.bin"	; HPZ3
		binclude	"startpos/HPZ_4.bin"	; HPZ4
		binclude	"startpos/HTZ_1.bin"	; HTZ1
		binclude	"startpos/HTZ_2.bin"	; HTZ2
		binclude	"startpos/HTZ_3.bin"	; HTZ2
		binclude	"startpos/HTZ_4.bin"	; HTZ4
		binclude	"startpos/006_1.bin"	; S1 Ending 1
		binclude	"startpos/006_2.bin"	; S1 Ending 2
		binclude	"startpos/006_3.bin"	; S1 Ending 3
		binclude	"startpos/006_4.bin"	; S1 Ending 4

		binclude "startpos/LV07_1.bin"
		binclude "startpos/LV07_2.bin"
		binclude "startpos/LV07_3.bin"
		binclude "startpos/LV07_4.bin"
		binclude "startpos/SMZ_1.bin"
		binclude "startpos/SMZ_2.bin"
		binclude "startpos/SMZ_3.bin"
		binclude "startpos/SMZ_4.bin"
		binclude "startpos/LV09_1.bin"
		binclude "startpos/LV09_2.bin"
		binclude "startpos/LV09_3.bin"
		binclude "startpos/LV09_4.bin"
		binclude "startpos/LV0A_1.bin"
		binclude "startpos/LV0A_2.bin"
		binclude "startpos/LV0A_3.bin"
		binclude "startpos/LV0A_4.bin"
		binclude "startpos/LV0B_1.bin"
		binclude "startpos/LV0B_2.bin"
		binclude "startpos/LV0B_3.bin"
		binclude "startpos/LV0B_4.bin"
		binclude "startpos/LV0C_1.bin"
		binclude "startpos/LV0C_2.bin"
		binclude "startpos/LV0C_3.bin"
		binclude "startpos/LV0C_4.bin"
		binclude "startpos/LV0D_1.bin"
		binclude "startpos/LV0D_2.bin"
		binclude "startpos/LV0D_3.bin"
		binclude "startpos/LV0D_4.bin"
		binclude "startpos/LV0E_1.bin"
		binclude "startpos/LV0E_2.bin"
		binclude "startpos/LV0E_3.bin"
		binclude "startpos/LV0E_4.bin"
		binclude "startpos/LV0F_1.bin"
		binclude "startpos/LV0F_2.bin"
		binclude "startpos/LV0F_3.bin"
		binclude "startpos/LV0F_4.bin"

; =============== S U B R O U T I N E =======================================


BgScrollSpeed:
		tst.b	(v_lastlamp).w	; was a star pole hit yet?
		bne.s	.skip		; if yes, branch
		move.w	d0,(Camera_BG_Y_pos).w
		move.w	d0,(Camera_BG2_Y_pos).w
		move.w	d1,(Camera_BG_X_pos).w
		move.w	d1,(Camera_BG2_X_pos).w
		move.w	d1,(Camera_BG3_X_pos).w

.skip:
		movem.w	d0-d1,-(sp)
		bsr.w	GetLevelPlaneRecord
		movea.l	(a2),a0
		movem.l	a2,-(sp)
		jsr	(a0)
		movea.l	(sp)+,a2
		movea.l	4(a2),a0
		movem.w	(sp)+,d0-d1
		jmp	(a0)
; End of function BgScrollSpeed

; ---------------------------------------------------------------------------
; ---------------------------------------------------------------------------

BgScroll_SMZ:
		tst.b	(v_lastlamp).w		; retain all restored parallax cameras
		bne.s	.return
		andi.w	#$7F8,d0
		lsr.w	#3,d0
		addq.w	#1,d0
		move.w	d0,(Camera_BG_Y_pos).w
		move.w	d0,(Camera_BG2_Y_pos).w
		move.w	d0,(Camera_BG3_Y_pos).w
.return:
		rts
; ---------------------------------------------------------------------------

Deform_SMZ:
; S1 REV01: cloud gradient and three independently streamed building layers.

		tst.b	(Current_Act).w				; is this SMZ act 1?
		bne.w	Deform_SMZ_Act2				; if not, branch

		; block 1 - lower black buildings
		move.w	(Camera_X_pos_diff).w,d4			; get camera x pos change since last frame
		ext.l	d4
		asl.l	#7,d4					; multiply by $80
		moveq	#2,d6
		bsr.w	ScrollBlock4

		; block 3 - distant brown buildings
		move.w	(Camera_X_pos_diff).w,d4			; get camera x pos change since last frame
		ext.l	d4
		asl.l	#6,d4					; multiply by $40
		moveq	#6,d6
		bsr.w	ScrollBlock6

		; block 2 - upper black buildings
		move.w	(Camera_X_pos_diff).w,d4			; get camera x pos change since last frame
		ext.l	d4
		asl.l	#5,d4
		move.l	d4,d1
		asl.l	#1,d4
		add.l	d1,d4					; multiply by $60
		moveq	#4,d6
		bsr.w	ScrollBlock5

		; vertical scrolling
		move.w	(Camera_Y_pos_diff).w,d5
		ext.l	d5
		asl.l	#5,d5
		moveq	#0,d6				; vertical row flags
		bsr.w	ScrollBlock2

		move.w	(Camera_BG_Y_pos).w,d0
		move.w	d0,(Camera_BG2_Y_pos).w
		move.w	d0,(Camera_BG3_Y_pos).w
		move.w	d0,(v_bgscrposy_vdp).w
		move.b	(Scroll_flags_BG).w,d0
		or.b	(Scroll_flags_BG3).w,d0
		or.b	d0,(Scroll_flags_BG2).w
		clr.b	(Scroll_flags_BG).w
		clr.b	(Scroll_flags_BG3).w

		; calculate background scroll buffer
		lea	(v_bgscroll_buffer).w,a1
		move.w	(Camera_X_pos).w,d2
		neg.w	d2
		asr.w	#2,d2
		move.w	d2,d0
		asr.w	#1,d0
		sub.w	d2,d0
		ext.l	d0
		asl.l	#5,d0				; *8 /4 *$1000 = *$2000
		asl.l	#8,d0
		moveq	#0,d3
		move.w	d2,d3
		move.w	#4-1,d1
	.cloudLoop:
		move.w	d3,(a1)+
		swap	d3
		add.l	d0,d3
		swap	d3
		dbf	d1,.cloudLoop

		move.w	(Camera_BG3_X_pos).w,d0
		neg.w	d0
		move.w	#10-1,d1
	.buildingLoop1:						; distant brown buildings
		move.w	d0,(a1)+
		dbf	d1,.buildingLoop1

		move.w	(Camera_BG2_X_pos).w,d0
		neg.w	d0
		move.w	#7-1,d1
	.buildingLoop2:						; upper black buildings
		move.w	d0,(a1)+
		dbf	d1,.buildingLoop2

		move.w	(Camera_BG_X_pos).w,d0
		neg.w	d0
		move.w	#11-1,d1
	.buildingLoop3:						; lower black buildings
		move.w	d0,(a1)+
		dbf	d1,.buildingLoop3

		lea	(v_bgscroll_buffer).w,a2
		move.w	(Camera_BG_Y_pos).w,d0
		move.w	d0,d2
		andi.w	#$1F0,d0
		lsr.w	#3,d0
		lea	(a2,d0.w),a2
		bra.w	Bg_Scroll_X
; ---------------------------------------------------------------------------

Deform_SMZ_Act2:
		; plain background deformation
		move.w	(Camera_X_pos_diff).w,d4
		ext.l	d4
		asl.l	#6,d4
		move.w	(Camera_Y_pos_diff).w,d5
		ext.l	d5
		asl.l	#5,d5
		bsr.w	ScrollBlock1
		move.w	(Camera_BG_Y_pos).w,(v_bgscrposy_vdp).w

		; copy fg & bg x-position to h-scroll table
		lea	(v_hscrolltablebuffer).w,a1
		move.w	#224-1,d1
		move.w	(Camera_X_pos).w,d0
		neg.w	d0
		swap	d0
		move.w	(Camera_BG_X_pos).w,d0
		neg.w	d0
	.loop_hscroll:
		move.l	d0,(a1)+
		dbf	d1,.loop_hscroll
		rts
; End of function Deform_SMZ
; ---------------------------------------------------------------------------

BgScroll_GHZ:
		clr.l	(Camera_BG_X_pos).w
		clr.l	(Camera_BG_Y_pos).w
		clr.l	(Camera_BG2_Y_pos).w
		clr.l	(Camera_BG3_Y_pos).w
		lea	(v_bgscroll_buffer).w,a2
		clr.l	(a2)+
		clr.l	(a2)+
		clr.l	(a2)+
		rts
; ---------------------------------------------------------------------------

BgScroll_LZ:
		asr.l	#1,d0
		move.w	d0,(Camera_BG_Y_pos).w
		rts
; ---------------------------------------------------------------------------

BgScroll_CPZ:
		move.w	(Camera_X_pos).w,d1
		lsr.w	#1,d1
		move.w	d1,(Camera_BG2_X_pos).w
		lsr.w	#2,d1
		move.w	d1,(Camera_BG_X_pos).w
		lsr.w	#2,d0
		move.w	d0,(Camera_BG_Y_pos).w
		rts

BgScroll_CPZPrototype:
		lsr.w	#2,d0
		move.w	d0,(Camera_BG_Y_pos).w
		clr.l	(Camera_BG_X_pos).w
		clr.l	(Camera_BG2_X_pos).w
		rts
; ---------------------------------------------------------------------------

BgScroll_EHZ:
		; identical to BgScroll_GHZ
		clr.l	(Camera_BG_X_pos).w
		clr.l	(Camera_BG_Y_pos).w
		clr.l	(Camera_BG2_Y_pos).w
		clr.l	(Camera_BG3_Y_pos).w
		lea	(v_bgscroll_buffer).w,a2
		clr.l	(a2)+
		clr.l	(a2)+
		clr.l	(a2)+
		rts
; ---------------------------------------------------------------------------

BgScroll_HPZ:
		asr.w	#1,d0
		move.w	d0,(Camera_BG_Y_pos).w
		clr.l	(Camera_BG_X_pos).w
		rts
; ---------------------------------------------------------------------------

BgScroll_S1SYZ:						; leftover from Sonic 1
		asl.l	#4,d0
		move.l	d0,d2
		asl.l	#1,d0
		add.l	d2,d0
		asr.l	#8,d0
		addq.w	#1,d0
		move.w	d0,(Camera_BG_Y_pos).w
		clr.l	(Camera_BG_X_pos).w
		rts
; ---------------------------------------------------------------------------

BgScroll_S1Ending:
		move.w	(Camera_RAM).w,d0
		asr.w	#1,d0
		move.w	d0,(Camera_BG_X_pos).w
		move.w	d0,(Camera_BG2_X_pos).w
		asr.w	#2,d0
		move.w	d0,d1
		add.w	d0,d0
		add.w	d1,d0
		move.w	d0,(Camera_BG3_X_pos).w
		clr.l	(Camera_BG_Y_pos).w
		clr.l	(Camera_BG2_Y_pos).w
		clr.l	(Camera_BG3_Y_pos).w
		lea	(v_bgscroll_buffer).w,a2
		clr.l	(a2)+
		clr.l	(a2)+
		clr.l	(a2)+
-		rts

; ---------------------------------------------------------------------------
; Background layer deformation subroutines
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; DeformLayers:
DeformBGLayer:
		jmp	LevelPlane_Events
; End of function DeformBGLayer

; ---------------------------------------------------------------------------
; ---------------------------------------------------------------------------

Deform_GHZ:
	; block 3 - distant mountains
		move.w	(Camera_X_pos_diff).w,d4
		ext.l	d4
		asl.l	#6,d4	; shaving some cycles off
;		move.l	d4,d1
;		asl.l	#1,d4
;		add.l	d1,d4
		moveq	#0,d6	; changes from 0 to 6 in Palmtree panic
		bsr.w	ScrollBlock6
	; block 2 - hills & waterfalls
		move.w	(Camera_X_pos_diff).w,d4
		ext.l	d4
		asl.l	#7,d4
		moveq	#0,d6	; changes from 0 to 4 in Palmtree panic
		bsr.w	ScrollBlock5
	; calculate Y position
		lea	(v_hscrolltablebuffer).w,a1
		move.w	(Camera_Y_pos).w,d0
		andi.w	#$7FF,d0
		lsr.w	#5,d0
		neg.w	d0
		addi.w	#$20,d0
		bpl.s	.limitY
		moveq	#0,d0
.limitY:
		move.w	d0,d4
		move.w	d0,(v_bgscrposy_vdp).w
		move.w	(Camera_RAM).w,d0
		neg.w	d0
		swap	d0
	; auto-scroll clouds
		lea	(v_bgscroll_buffer).w,a2
		addi.l	#$10000,(a2)+
		addi.l	#$C000,(a2)+
		addi.l	#$8000,(a2)+
	;	addi.l	#$4000,(a2)+	; Palmtree panic has 1 extra scroll layer
	; calculate background scroll
		move.w	(v_bgscroll_buffer).w,d0
		add.w	(Camera_BG3_X_pos).w,d0
		neg.w	d0
		moveq	#32-1,d1
		sub.w	d4,d1
		blo.s	.gotoCloud2
.cloudLoop1:		; upper cloud (32px)
		move.l	d0,(a1)+
		dbf	d1,.cloudLoop1

.gotoCloud2:
		move.w	(v_bgscroll_buffer+4).w,d0
		add.w	(Camera_BG3_X_pos).w,d0
		neg.w	d0
		moveq	#16-1,d1
.cloudLoop2:		; middle cloud (16px)
		move.l	d0,(a1)+
		dbf	d1,.cloudLoop2
		move.w	(v_bgscroll_buffer+8).w,d0
		add.w	(Camera_BG3_X_pos).w,d0
		neg.w	d0
		moveq	#16-1,d1
.cloudLoop3:		; lower cloud (16px)
		move.l	d0,(a1)+
		dbf	d1,.cloudLoop3
		moveq	#48-1,d1
		move.w	(Camera_BG3_X_pos).w,d0
		neg.w	d0
.mountainLoop:		; distant mountains (48px)
		move.l	d0,(a1)+
		dbf	d1,.mountainLoop
		moveq	#40-1,d1
		move.w	(Camera_BG2_X_pos).w,d0
		neg.w	d0
.hillLoop:		; hills & waterfalls (40px)
		move.l	d0,(a1)+
		dbf	d1,.hillLoop
		move.w	(Camera_BG2_X_pos).w,d0
		move.w	(Camera_RAM).w,d2
		sub.w	d0,d2
		ext.l	d2
		asl.l	#8,d2
		divs.w	#$68,d2
		ext.l	d2
		asl.l	#8,d2
		moveq	#0,d3
		move.w	d0,d3
		moveq	#72-1,d1
		add.w	d4,d1
.waterLoop:		; water deformation
		move.w	d3,d0
		neg.w	d0
		move.l	d0,(a1)+
		swap	d3
		add.l	d2,d3
		swap	d3
		dbf	d1,.waterLoop
		rts
; ---------------------------------------------------------------------------

Deform_LZ:
		move.w	(Camera_X_pos_diff).w,d4
		ext.l	d4
		asl.l	#7,d4
		move.w	(Camera_Y_pos_diff).w,d5
		ext.l	d5
		asl.l	#7,d5
		bsr.w	ScrollBlock1
		move.w	(Camera_BG_Y_pos).w,(v_bgscrposy_vdp).w
		lea	(Deform_LZ_Data1).l,a3
		lea	(Drown_WobbleData).l,a2
		move.b	(v_lz_deform).w,d2
		move.b	d2,d3
		addi.w	#$80,(v_lz_deform).w
		add.w	(Camera_BG_Y_pos).w,d2
		andi.w	#$FF,d2
		add.w	(Camera_Y_pos).w,d3
		andi.w	#$FF,d3
		lea	(v_hscrolltablebuffer).w,a1
		move.w	#bytesToLcnt(v_hscrolltablebuffer_end-v_hscrolltablebuffer),d1
		move.w	(Camera_RAM).w,d0
		neg.w	d0
		move.w	d0,d6
		swap	d0
		move.w	(Camera_BG_X_pos).w,d0
		neg.w	d0
		move.w	(v_waterpos1).w,d4
		move.w	(Camera_Y_pos).w,d5

loc_5EC6:
		cmp.w	d4,d5
		bge.s	loc_5ED8
		move.l	d0,(a1)+
		addq.w	#1,d5
		addq.b	#1,d2
		addq.b	#1,d3
		dbf	d1,loc_5EC6
		rts
; ---------------------------------------------------------------------------

loc_5ED8:
		move.b	(a3,d3.w),d4
		ext.w	d4
		add.w	d6,d4
		move.w	d4,(a1)+
		move.b	(a2,d2.w),d4
		ext.w	d4
		add.w	d0,d4
		move.w	d4,(a1)+
		addq.b	#1,d2
		addq.b	#1,d3
		dbf	d1,loc_5ED8
		rts
; ---------------------------------------------------------------------------
Deform_LZ_Data1:dc.b   1,  1,  2,  2,  3,  3,  3,  3,  2,  2,  1,  1,  0,  0,  0,  0
		dc.b   0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0
		dc.b   0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0
		dc.b   0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0
		dc.b   0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0
		dc.b   0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0
		dc.b   0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0
		dc.b   0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0
		dc.b $FF,$FF,$FE,$FE,$FD,$FD,$FD,$FD,$FE,$FE,$FF,$FF,  0,  0,  0,  0
		dc.b   0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0
		dc.b   1,  1,  2,  2,  3,  3,  3,  3,  2,  2,  1,  1,  0,  0,  0,  0
		dc.b   0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0
		dc.b   0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0
		dc.b   0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0
		dc.b   0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0
		dc.b   0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0
; ---------------------------------------------------------------------------

; The skyline uses X/8. A sixteen-line reflection separates it from the
; foreground machinery at X/2. Derive both cameras even on checkpoint entry.
Deform_CPZ:
		move.w	(Camera_Y_pos).w,d0
		bsr.w	BgScroll_CPZ
		move.w	d0,(v_bgscrposy_vdp).w
		move.w	d0,d2
		lea	(v_hscrolltablebuffer).w,a1
		move.w	#bytesToLcnt(v_hscrolltablebuffer_end-v_hscrolltablebuffer),d1
		move.w	(Camera_X_pos).w,d0
		neg.w	d0
		swap	d0
		move.w	(Camera_BG_X_pos).w,d0
		neg.w	d0
		cmpi.w	#$120,d2
		bhs.s	.water
.far:
		move.l	d0,(a1)+
		addq.w	#1,d2
		cmpi.w	#$120,d2
		dbeq	d1,.far
		subq.w	#1,d1
		bmi.s	.return
.water:
		cmpi.w	#$130,d2
		bhs.s	.near
		move.w	d0,d3
		move.w	(Vint_runcount+2).w,d4
		lsr.w	#3,d4
		neg.w	d4
		add.w	d2,d4
		moveq	#0,d5
.ripple:
		andi.w	#$1F,d4
		move.b	.offsets(pc,d4.w),d5
		move.w	d3,d0
		add.w	d5,d0
		move.l	d0,(a1)+
		addq.w	#1,d4
		addq.w	#1,d2
		cmpi.w	#$130,d2
		dbeq	d1,.ripple
		subq.w	#1,d1
		bmi.s	.return
.near:
		move.w	(Camera_BG2_X_pos).w,d0
		neg.w	d0
.draw:
		move.l	d0,(a1)+
		dbf	d1,.draw
.return:
		rts
.offsets:
		dc.b 1,2,1,3,1,2,2,1,2,3,1,2,1,2,0,0
		dc.b 2,0,3,2,2,3,2,2,1,3,0,0,1,0,1,3

Deform_CPZPrototype:
		move.w	(Camera_X_pos_diff).w,d4
		ext.l	d4
		asl.l	#5,d4
		move.w	(Camera_Y_pos_diff).w,d5
		ext.l	d5
		asl.l	#6,d5
		bsr.w	ScrollBlock1
		move.w	(Camera_BG_Y_pos).w,(v_bgscrposy_vdp).w
		lea	(v_hscrolltablebuffer).w,a1
		move.w	#bytesToLcnt(v_hscrolltablebuffer_end-v_hscrolltablebuffer),d1
		move.w	(Camera_RAM).w,d0
		neg.w	d0
		swap	d0
		move.w	(Camera_BG_X_pos).w,d0
		neg.w	d0

loc_6026:
		move.l	d0,(a1)+
		dbf	d1,loc_6026
		rts

; ---------------------------------------------------------------------------

Deform_TitleScreen:
		clr.b	(Starpost_BonusActive).l
		clr.w	(v_bgscrposy_vdp).w
		clr.w	(v_scrposy_vdp).w
		; SS4's independent scenery bands repeat at 512 pixels, with
		; quarter/half/full-pixel frame velocities.
		move.w	(Camera_RAM).w,d2
		addq.w	#1,d2
		andi.w	#$7FF,d2
		move.w	d2,(Camera_RAM).w
		lea	(v_hscrolltablebuffer).w,a1
		moveq	#0,d0
		move.w	d2,d0
		lsr.w	#2,d0
		neg.w	d0
		moveq	#72-1,d1
.islands:
		move.l	d0,(a1)+
		dbf	d1,.islands
		move.w	d2,d0
		lsr.w	#1,d0
		neg.w	d0
		move.w	#128-1,d1
.mountain:
		move.l	d0,(a1)+
		dbf	d1,.mountain
		move.w	d2,d0
		neg.w	d0
		moveq	#24-1,d1
.lower:
		move.l	d0,(a1)+
		dbf	d1,.lower
		; Center odd-width labels using the foreground half-tile shift.
		; The normal menu's OPTIONS row is odd; 1 PLAYER and LEVEL SELECT
		; (with or without their two stars) are already tile-centered.
		lea	(v_hscrolltablebuffer+TitlePrompt_Row*8*4).w,a1
		moveq	#TitlePrompt_Shift,d0
		move.w	(Player_option).w,d1
		bmi.s	.promptSetup
		cmpi.w	#TitleMenu_LevelSelect,d1
		beq.s	.menuDone
		lea	(v_hscrolltablebuffer+TitleMenu_OptionsTitleRow*8*4).w,a1
		moveq	#TitleMenu_OptionsShift,d0
.promptSetup:
		moveq	#8-1,d1
.prompt:
		move.w	d0,(a1)
		addq.l	#4,a1
		dbf	d1,.prompt
.menuDone:
		rts
; ---------------------------------------------------------------------------

Deform_EHZ:
		; Update the background's vertical scrolling.
		move.w	(Camera_BG_Y_pos).w,(v_bgscrposy_vdp).w
		; Update the background's (and foreground's) horizontal scrolling.
		; This creates an elaborate parallax effect.
		lea	(v_hscrolltablebuffer).w,a1
		move.w	(Camera_RAM).w,d0
		neg.w	d0
		move.w	d0,d2
		swap	d0
+		clr.w	d0
		; Do 22 lines.
		move.w	#22-1,d1
-		move.l	d0,(a1)+
		dbf	d1,-

		move.w	d2,d0
		asr.w	#6,d0
		; Do 58 lines.
		move.w	#58-1,d1
-		move.l	d0,(a1)+
		dbf	d1,-

		move.w	d0,d3
		; Make the 'ripple' animate every 8 frames.
		move.b	(Vint_runcount+3).w,d1
		andi.w	#7,d1
		bne.s	+
		subq.w	#1,(v_bgscroll_buffer).w
+
		move.w	(v_bgscroll_buffer).w,d1
		andi.w	#$1F,d1
		lea	(Deform_EHZ_Data).l,a2
		lea	(a2,d1.w),a2
		; Do 21 lines.
		move.w	#21-1,d1
-		move.b	(a2)+,d0
		ext.w	d0
		add.w	d3,d0
		move.l	d0,(a1)+
		dbf	d1,-

		clr.w	d0
		; Do 11 lines.
		move.w	#11-1,d1
-		move.l	d0,(a1)+
		dbf	d1,-

		move.w	d2,d0
		asr.w	#4,d0
		; Do 16 lines.
		move.w	#16-1,d1
-		move.l	d0,(a1)+
		dbf	d1,-

		move.w	d2,d0
		asr.w	#4,d0
		move.w	d0,d1
		asr.w	#1,d1
		add.w	d1,d0
		; Do 16 lines.
		move.w	#16-1,d1
-		move.l	d0,(a1)+
		dbf	d1,-

		move.l	d0,d4
		swap	d4
		move.w	d2,d0
		asr.w	#1,d0
		move.w	d2,d1
		asr.w	#3,d1
		sub.w	d1,d0
		ext.l	d0
		asl.l	#8,d0
		divs.w	#$30,d0
		ext.l	d0
		asl.l	#8,d0
		moveq	#0,d3		; clear the grass scroll accumulator, including its fractional word
		move.w	d2,d3
		asr.w	#3,d3
		; Do 15 lines.
		move.w	#15-1,d1
-		move.w	d4,(a1)+
		move.w	d3,(a1)+
		swap	d3
		add.l	d0,d3
		swap	d3
		dbf	d1,-
		; Do 18 lines.
		move.w	#18/2-1,d1
-		move.w	d4,(a1)+
		move.w	d3,(a1)+
		move.w	d4,(a1)+
		move.w	d3,(a1)+
		swap	d3
		add.l	d0,d3
		add.l	d0,d3
		swap	d3
		dbf	d1,-
		; Do 45 lines.
		moveq	#45/3-1,d1
-		move.w	d4,(a1)+
		move.w	d3,(a1)+
		move.w	d4,(a1)+
		move.w	d3,(a1)+
		move.w	d4,(a1)+
		move.w	d3,(a1)+
		swap	d3
		add.l	d0,d3
		add.l	d0,d3
		add.l	d0,d3
		swap	d3
		dbf	d1,-

		move.w	d4,(a1)+
		move.w	d3,(a1)+
		move.w	d4,(a1)+
		move.w	d3,(a1)+
		rts
; End of function Deform_TitleScreen

; ---------------------------------------------------------------------------
Deform_EHZ_Data:
		dc.b   1,  2,  1,  3,  1,  2,  2,  1,  2,  3,  1,  2,  1,  2,  0,  0; 16
		dc.b   2,  0,  3,  2,  2,  3,  2,  2,  1,  3,  0,  0,  1,  0,  1,  3; 32
		dc.b   1,  2,  1,  3,  1,  2,  2,  1,  2,  3,  1,  2,  1,  2,  0,  0; 48
		dc.b   2,  0,  3,  2,  2,  3,  2,  2,  1,  3,  0,  0,  1,  0,  1,  3; 64
		dc.b   1,  2	; 66
		even
; ---------------------------------------------------------------------------

Bg_Scroll_X:
		lea	(v_hscrolltablebuffer).w,a1
		move.w	#224/16+1-1,d1
		move.w	(Camera_RAM).w,d0
		neg.w	d0
		swap	d0
		andi.w	#$F,d2
		add.w	d2,d2
		move.w	(a2)+,d0
		jmp	loc_6324(pc,d2.w)
; ---------------------------------------------------------------------------

loc_6322:
		move.w	(a2)+,d0

loc_6324:
		move.l	d0,(a1)+
		move.l	d0,(a1)+
		move.l	d0,(a1)+
		move.l	d0,(a1)+
		move.l	d0,(a1)+
		move.l	d0,(a1)+
		move.l	d0,(a1)+
		move.l	d0,(a1)+
		move.l	d0,(a1)+
		move.l	d0,(a1)+
		move.l	d0,(a1)+
		move.l	d0,(a1)+
		move.l	d0,(a1)+
		move.l	d0,(a1)+
		move.l	d0,(a1)+
		move.l	d0,(a1)+
		dbf	d1,loc_6322
		rts
; ---------------------------------------------------------------------------

Deform_HPZ:
		move.w	(Camera_X_pos_diff).w,d4
		ext.l	d4
		asl.l	#6,d4
		moveq	#2,d6
		bsr.w	ScrollBlock4
		move.w	(Camera_Y_pos_diff).w,d5
		ext.l	d5
		asl.l	#7,d5
		moveq	#6,d6
		bsr.w	ScrollBlock2

		; Update the background's vertical scrolling.
		move.w	(Camera_BG_Y_pos).w,(v_bgscrposy_vdp).w

		; Rather than scroll each individual line of the background, this
		; zone scrolls entire blocks of lines (16 lines) at once. The scroll
		; value of each row is written to 'TempArray_LayerDef', before it is
		; applied to 'Horiz_Scroll_Buf' in 'Deform_HPZ_Continued'. This is
		; vaguely similar to how Chemical Plant Zone scrolls its background,
		; even overflowing 'Horiz_Scroll_Buf' in the same way.
		lea	(v_bgscroll_buffer).w,a1
		move.w	(Camera_RAM).w,d2
		neg.w	d2

		; Do 8 line blocks.
		move.w	d2,d0
		asr.w	#1,d0
		move.w	#8-1,d1
loc_637E:	move.w	d0,(a1)+
		dbf	d1,loc_637E

		move.w	d2,d0
		asr.w	#3,d0
		sub.w	d2,d0
		ext.l	d0
		asl.l	#3,d0
		asr.w	#3,d0	; replaced with asr.w #3,d0 to save 150 cycles
		ext.l	d0
		asl.l	#4,d0
		asl.l	#8,d0
		moveq	#0,d3
		move.w	d2,d3
		asr.w	#1,d3
		lea	(v_bgscroll_buffer+(8+7+26+7)*2).w,a2
		swap	d3
		add.l	d0,d3
		swap	d3
		move.w	d3,(a1)+
		move.w	d3,(a1)+
		move.w	d3,(a1)+
		move.w	d3,-(a2)
		move.w	d3,-(a2)
		move.w	d3,-(a2)
		swap	d3
		add.l	d0,d3
		swap	d3
		move.w	d3,(a1)+
		move.w	d3,(a1)+
		move.w	d3,-(a2)
		move.w	d3,-(a2)
		swap	d3
		add.l	d0,d3
		swap	d3
		move.w	d3,(a1)+
		move.w	d3,-(a2)
		swap	d3
		add.l	d0,d3
		swap	d3
		move.w	d3,(a1)+
		move.w	d3,-(a2)

		; Do 26 line blocks.
		move.w	(Camera_BG_X_pos).w,d0
		neg.w	d0
		move.w	#26-1,d1
loc_63E0:	move.w	d0,(a1)+
		dbf	d1,loc_63E0
		adda.w	#7*2,a1	; Skip 7 line blocks which were done earlier.

		; Do 24 line blocks.
		move.w	d2,d0
		asr.w	#1,d0
		moveq	#24-1,d1
loc_63F2:	move.w	d0,(a1)+
		dbf	d1,loc_63F2

		lea	(v_bgscroll_buffer).w,a2
		move.w	(Camera_BG_Y_pos).w,d0
		move.w	d0,d2
		andi.w	#$3F0,d0
		lsr.w	#3,d0
		lea	(a2,d0.w),a2
		bra.w	Bg_Scroll_X
; ---------------------------------------------------------------------------

Deform_HTZ:
		move.w	(Camera_BG_Y_pos).w,(v_bgscrposy_vdp).w
		lea	(v_hscrolltablebuffer).w,a1
		move.w	(Camera_RAM).w,d0
		neg.w	d0
		move.w	d0,d2
		swap	d0
		move.w	d2,d0
		asr.w	#3,d0
		move.w	#128-1,d1

loc_642C:
		move.l	d0,(a1)+
		dbf	d1,loc_642C
		move.l	d0,d4
		move.w	d2,d0
		asr.w	#1,d0
		move.w	d2,d1
		asr.w	#3,d1
		sub.w	d1,d0
		ext.l	d0
		asl.l	#4,d0
		divs.w	#$18,d0
		ext.l	d0
		asl.l	#4,d0
		asl.l	#8,d0
		moveq	#0,d3
		move.w	d2,d3
		asr.w	#3,d3
		swap	d3
		add.l	d0,d3
		swap	d3
		move.w	d3,d4
		move.l	d4,(a1)+
		move.l	d4,(a1)+
		move.l	d4,(a1)+
		swap	d3
		add.l	d0,d3
		swap	d3
		move.w	d3,d4
		move.l	d4,(a1)+
		move.l	d4,(a1)+
		move.l	d4,(a1)+
		move.l	d4,(a1)+
		move.l	d4,(a1)+
		swap	d3
		add.l	d0,d3
		swap	d3
		move.w	d3,d4
		move.w	#7-1,d1

loc_647E:
		move.l	d4,(a1)+
		dbf	d1,loc_647E
		swap	d3
		add.l	d0,d3
		add.l	d0,d3
		swap	d3
		move.w	d3,d4
		move.w	#8-1,d1

loc_6492:
		move.l	d4,(a1)+
		dbf	d1,loc_6492
		swap	d3
		add.l	d0,d3
		add.l	d0,d3
		swap	d3
		move.w	d3,d4
		move.w	#10-1,d1

loc_64A6:
		move.l	d4,(a1)+
		dbf	d1,loc_64A6
		swap	d3
		add.l	d0,d3
		add.l	d0,d3
		add.l	d0,d3
		swap	d3
		move.w	d3,d4
		move.w	#15-1,d1

loc_64BC:
		move.l	d4,(a1)+
		dbf	d1,loc_64BC
		swap	d3
		add.l	d0,d3
		add.l	d0,d3
		add.l	d0,d3
		swap	d3
		move.w	#3-1,d2

loc_64D0:
		move.w	d3,d4
		move.w	#16-1,d1

loc_64D6:
		move.l	d4,(a1)+
		dbf	d1,loc_64D6
		swap	d3
		add.l	d0,d3
		add.l	d0,d3
		add.l	d0,d3
		add.l	d0,d3
		swap	d3
		dbf	d2,loc_64D0
		rts

; =============== S U B R O U T I N E =======================================


ScrollHorizontal:
		move.w	(a1),d4
		bsr.s	ScrollHoriz
		move.w	(a1),d0
		andi.w	#16,d0
		move.b	(a2),d1
		eor.b	d1,d0
		bne.s	.return
		eori.b	#16,(a2)
		move.w	(a1),d0
		sub.w	d4,d0
		bpl.s	loc_650E
		bset	#2,(a3)
.return:	rts
; ---------------------------------------------------------------------------

loc_650E:
		bset	#3,(a3)
		rts
; End of function ScrollHorizontal


; =============== S U B R O U T I N E =======================================

;sub_6514:
ScrollHoriz:
	if FixBugs
		; To prevent the bug that is described below, this caps the position
		; array index offset so that it does not access position data from
		; before the spin dash was performed. Note that this required
		; modifications to 'Sonic_UpdateSpindash' and 'Tails_UpdateSpindash'.
		move.b	Horiz_scroll_delay_val-Camera_Delay(a5),d1	; should scrolling be delayed?
		beq.s	.scrollNotDelayed				; if not, branch
		lsl.b	#2,d1		; multiply by 4, the size of a position buffer entry
		subq.b	#1,Horiz_scroll_delay_val-Camera_Delay(a5)	; reduce delay value
		move.b	Sonic_Pos_Record_Index+1-Camera_Delay(a5),d0
		sub.b	Horiz_scroll_delay_val+1-Camera_Delay(a5),d0
		cmp.b	d0,d1
		blo.s	.doNotCap
		move.b	d0,d1
.doNotCap:
	else
		; The intent of this code is to make the camera briefly lag behind the
		; player right after releasing a spin dash, however it does this by
		; simply making the camera use position data from previous frames. This
		; means that if the camera had been moving recently enough, then
		; releasing a spin dash will cause the camera to jerk around instead of
		; remain still. This can be encountered by running into a wall, and
		; quickly turning around and spin dashing away. Sonic 3 would have had
		; this same issue with the Fire Shield's dash abiliity, but it shoddily
		; works around the issue by resetting the old position values to the
		; current position (see 'Reset_Player_Position_Array').
		move.w	Horiz_scroll_delay_val-Camera_Delay(a5),d1	; should scrolling be delayed?
		beq.s	.scrollNotDelayed				; if not, branch
		subi.w	#$100,d1					; reduce delay value
		move.w	d1,Horiz_scroll_delay_val-Camera_Delay(a5)
		moveq	#0,d1
		move.b	Horiz_scroll_delay_val-Camera_Delay(a5),d1	; get delay value
		lsl.b	#2,d1		; multiply by 4, the size of a position buffer entry
		addq.b	#4,d1
	endif
		move.w	Sonic_Pos_Record_Index-Camera_Delay(a5),d0
		sub.b	d1,d0
		move.w	(a6,d0.w),d0
		andi.w	#$3FFF,d0
		bra.s	.checkIfShouldScroll
; ---------------------------------------------------------------------------

.scrollNotDelayed:
		move.w	obX(a0),d0

.checkIfShouldScroll:
		sub.w	(a1),d0
		subi.w	#(320/2)-16,d0
		blt.s	.scrollLeft
		subi.w	#16,d0
		bge.s	.scrollRight
		clr.w	(a4)
		rts
; ---------------------------------------------------------------------------

.scrollLeft:
		cmpi.w	#-16,d0
		bgt.s	.maxNotReached
		move.w	#-16,d0

.maxNotReached:
		add.w	(a1),d0
		cmp.w	(Camera_Min_X_pos).w,d0
		bgt.s	.doScroll
		move.w	(Camera_Min_X_pos).w,d0
		bra.s	.doScroll
; ---------------------------------------------------------------------------

.scrollRight:
		cmpi.w	#16,d0
		blo.s	.maxNotReached2
		move.w	#16,d0

.maxNotReached2:
		add.w	(a1),d0
		cmp.w	(Camera_Max_X_pos).w,d0
		blt.s	.doScroll
		move.w	(Camera_Max_X_pos).w,d0

.doScroll:
		move.w	d0,d1
		sub.w	(a1),d1
		asl.w	#8,d1
		move.w	d0,(a1)
		move.w	d1,(a4)
		rts
; End of function ScrollHoriz


; =============== S U B R O U T I N E =======================================


ScrollVertical:
		moveq	#(1<<status.player.in_air)|(1<<status.player.rolling),d1
		move.w	obY(a0),d0
		sub.w	(a1),d0
		tst.w	(Camera_Min_Y_pos).w
		bpl.s	.no_wrap
		; Signed 11-bit distance: looking down can put the jumping player
		; above the camera. An unsigned mask makes that look nearly $800 below.
		lsl.w	#5,d0
		asr.w	#5,d0
.no_wrap:
		; Track the standing anchor for rolls, ducks and charged spindashes.
		; Airborne non-ball poses such as gliding retain their own center.
		and.b	obStatus(a0),d1
		cmpi.b	#1<<status.player.in_air,d1
		beq.s	.air
		move.b	default_y_radius(a0),d1
		sub.b	obHeight(a0),d1
		sub.w	d1,d0
		btst	#status.player.in_air,obStatus(a0)
		beq.s	.ground
.air:
		addi.w	#32,d0
		sub.w	(Camera_Y_pos_bias).w,d0
		blo.s	loc_6602
		subi.w	#64,d0
		bhs.s	loc_6602
		tst.b	(Camera_Max_Y_Pos_Changing).w
		bne.w	loc_6614
		clr.w	(a4)
		rts
; ---------------------------------------------------------------------------

.ground:
		sub.w	(Camera_Y_pos_bias).w,d0
		bne.s	loc_65C8
		tst.b	(Camera_Max_Y_Pos_Changing).w
		bne.s	loc_6614

; loc_65C4:
		clr.w	(a4)
		rts
; ---------------------------------------------------------------------------

loc_65C8:
		cmpi.w	#Camera_LookCenter,(Camera_Y_pos_bias).w
		bne.s	loc_65F0
		move.w	obInertia(a0),d1
		bpl.s	loc_65D8
		neg.w	d1

loc_65D8:
		cmpi.w	#$800,d1
		bhs.s	loc_6602
		move.w	#$600,d1
		cmpi.w	#6,d0
		bgt.w	loc_665C
		cmpi.w	#-6,d0
		blt.s	loc_662A
		moveq	#0,d1
		move.w	d0,d1
		add.w	(a1),d1
		tst.w	d0
		bpl.w	loc_6664
		bra.s	loc_6634
; ---------------------------------------------------------------------------

loc_65F0:
		move.w	#$200,d1
		cmpi.w	#2,d0
		bgt.w	loc_665C
		cmpi.w	#-2,d0
		blt.s	loc_662A
		moveq	#0,d1
		move.w	d0,d1
		add.w	(a1),d1
		tst.w	d0
		bpl.w	loc_6664
		bra.s	loc_6634
; ---------------------------------------------------------------------------

loc_6602:
		move.w	#$1000,d1
		cmpi.w	#16,d0
		bgt.w	loc_665C
		cmpi.w	#-16,d0
		blt.s	loc_662A
		moveq	#0,d1
		move.w	d0,d1
		add.w	(a1),d1
		tst.w	d0
		bpl.w	loc_6664
		bra.s	loc_6634
; ---------------------------------------------------------------------------

loc_6614:
		clr.b	(Camera_Max_Y_Pos_Changing).w
		moveq	#0,d1
		move.w	(a1),d1
		; A stationary player still needs to follow a rising top boundary.
		cmp.w	(Camera_Min_Y_pos).w,d1
		blt.s	loc_6656
		bra.w	loc_6664
; ---------------------------------------------------------------------------

loc_662A:
		neg.w	d1
		ext.l	d1
		asl.l	#8,d1
		add.l	(a1),d1
		swap	d1

loc_6634:
		cmp.w	(Camera_Min_Y_pos).w,d1
		bgt.s	+
		tst.w	(Camera_Min_Y_pos).w
		bpl.s	loc_6656		; ordinary acts clamp, even beyond the old wrap height
		cmpi.w	#$FF00,d1
		bgt.s	loc_6656
		andi.w	#Level_YWrapMask,d1
		bset	#0,(a3)			; wrap seam: redraw the entering top row
		andi.w	#Level_YWrapMask,(a1)
		andi.w	#$3FF,obX(a1)
+		move.w	(a1),d4
		swap	d1
		move.l	d1,d3
		sub.l	(a1),d3
		ror.l	#8,d3
		move.w	d3,(a4)
		move.l	d1,(a1)
		move.w	(a1),d0
		andi.w	#16,d0
		move.b	(a2),d1
		eor.b	d1,d0
		bne.s	.return
		eori.b	#16,(a2)
		move.w	(a1),d0
		sub.w	d4,d0
		bpl.s	+
		bset	#0,(a3)
.return:	rts
; ---------------------------------------------------------------------------

+
		bset	#1,(a3)
		rts
; ---------------------------------------------------------------------------

loc_6656:
		move.w	(Camera_Min_Y_pos).w,d1
		move.w	(a1),d4
		swap	d1
		move.l	d1,d3
		sub.l	(a1),d3
		ror.l	#8,d3
		move.w	d3,(a4)
		move.l	d1,(a1)
		move.w	(a1),d0
		andi.w	#16,d0
		move.b	(a2),d1
		eor.b	d1,d0
		bne.s	.return
		eori.b	#16,(a2)
		move.w	(a1),d0
		sub.w	d4,d0
		bpl.s	+
		bset	#0,(a3)
.return:	rts
; ---------------------------------------------------------------------------

+
		bset	#1,(a3)
		rts
; ---------------------------------------------------------------------------

loc_665C:
		ext.l	d1
		asl.l	#8,d1
		add.l	(a1),d1
		swap	d1

loc_6664:
		cmp.w	(Camera_Max_Y_pos).w,d1
		blt.s	+
		tst.w	(Camera_Min_Y_pos).w
		bpl.s	loc_6682		; only a negative top bound enables the Y seam
		subi.w	#Level_YWrapMask+1,d1
		blo.s	loc_6682
		bset	#1,(a3)			; wrap seam: redraw the entering bottom row
		subi.w	#Level_YWrapMask+1,(a1)
		andi.w	#$3FF,obX(a1)
+		move.w	(a1),d4
		swap	d1
		move.l	d1,d3
		sub.l	(a1),d3
		ror.l	#8,d3
		move.w	d3,(a4)
		move.l	d1,(a1)
		move.w	(a1),d0
		andi.w	#16,d0
		move.b	(a2),d1
		eor.b	d1,d0
		bne.s	.return
		eori.b	#16,(a2)
		move.w	(a1),d0
		sub.w	d4,d0
		bpl.s	+
		bset	#0,(a3)
.return:	rts
; ---------------------------------------------------------------------------

+
		bset	#1,(a3)
		rts
; ---------------------------------------------------------------------------

loc_6682:
		move.w	(Camera_Max_Y_pos).w,d1
		move.w	(a1),d4
		swap	d1
		move.l	d1,d3
		sub.l	(a1),d3
		ror.l	#8,d3
		move.w	d3,(a4)
		move.l	d1,(a1)
		move.w	(a1),d0
		andi.w	#16,d0
		move.b	(a2),d1
		eor.b	d1,d0
		bne.s	.return
		eori.b	#16,(a2)
		move.w	(a1),d0
		sub.w	d4,d0
		bpl.s	+
		bset	#0,(a3)
.return:	rts
; ---------------------------------------------------------------------------

+
		bset	#1,(a3)
		rts
; End of function ScrollVertical


; =============== S U B R O U T I N E =======================================


ScrollBlock1:
		move.l	(Camera_BG_X_pos).w,d2
		move.l	d2,d0
		add.l	d4,d0
		move.l	d0,(Camera_BG_X_pos).w
		move.l	d0,d1
		swap	d1
		andi.w	#16,d1
		move.b	(Horiz_block_crossed_flag_BG).w,d3
		eor.b	d3,d1
		bne.s	loc_66EA
		eori.b	#16,(Horiz_block_crossed_flag_BG).w
		sub.l	d2,d0
		bpl.s	loc_66E4
		bset	#2,(Scroll_flags_BG).w
		bra.s	loc_66EA
; ---------------------------------------------------------------------------

loc_66E4:
		bset	#3,(Scroll_flags_BG).w

loc_66EA:
		move.l	(Camera_BG_Y_pos).w,d3
		move.l	d3,d0
		add.l	d5,d0
		move.l	d0,(Camera_BG_Y_pos).w
		move.l	d0,d1
		swap	d1
		andi.w	#16,d1
		move.b	(Verti_block_crossed_flag_BG).w,d2
		eor.b	d2,d1
		bne.s	.return
		eori.b	#16,(Verti_block_crossed_flag_BG).w
		sub.l	d3,d0
		bpl.s	loc_6718
		bset	#0,(Scroll_flags_BG).w
.return:	rts
; ---------------------------------------------------------------------------

loc_6718:
		bset	#1,(Scroll_flags_BG).w
		rts
; End of function ScrollBlock1


; =============== S U B R O U T I N E =======================================


ScrollBlock2:
		move.l	(Camera_BG_Y_pos).w,d3
		move.l	d3,d0
		add.l	d5,d0
		move.l	d0,(Camera_BG_Y_pos).w
		move.l	d0,d1
		swap	d1
		andi.w	#16,d1
		move.b	(Verti_block_crossed_flag_BG).w,d2
		eor.b	d2,d1
		bne.s	.return
		eori.b	#16,(Verti_block_crossed_flag_BG).w
		sub.l	d3,d0
		bpl.s	loc_674C
		bset	d6,(Scroll_flags_BG).w
.return:	rts
; ---------------------------------------------------------------------------

loc_674C:
		addq.b	#1,d6
		bset	d6,(Scroll_flags_BG).w
		rts
; End of function ScrollBlock2

; ---------------------------------------------------------------------------

ScrollBlock3:
		move.w	(Camera_BG_Y_pos).w,d3
		move.w	d0,(Camera_BG_Y_pos).w
		move.w	d0,d1
		andi.w	#16,d1
		move.b	(Verti_block_crossed_flag_BG).w,d2
		eor.b	d2,d1
		bne.s	.return
		eori.b	#16,(Verti_block_crossed_flag_BG).w
		sub.w	d3,d0
		bpl.s	loc_677C
		bset	#0,(Scroll_flags_BG).w
.return:	rts
; ---------------------------------------------------------------------------

loc_677C:
		bset	#1,(Scroll_flags_BG).w
		rts

; =============== S U B R O U T I N E =======================================


ScrollBlock4:
		move.l	(Camera_BG_X_pos).w,d2
		move.l	d2,d0
		add.l	d4,d0
		move.l	d0,(Camera_BG_X_pos).w
		move.l	d0,d1
		swap	d1
		andi.w	#16,d1
		move.b	(Horiz_block_crossed_flag_BG).w,d3
		eor.b	d3,d1
		bne.s	.return
		eori.b	#16,(Horiz_block_crossed_flag_BG).w
		sub.l	d2,d0
		bpl.s	loc_67B0
		bset	d6,(Scroll_flags_BG).w
.return:	rts
; ---------------------------------------------------------------------------

loc_67B0:
		addq.b	#1,d6
		bset	d6,(Scroll_flags_BG).w
		rts
; End of function ScrollBlock4


; =============== S U B R O U T I N E =======================================


ScrollBlock5:
		move.l	(Camera_BG2_X_pos).w,d2
		move.l	d2,d0
		add.l	d4,d0
		move.l	d0,(Camera_BG2_X_pos).w
		move.l	d0,d1
		swap	d1
		andi.w	#16,d1
		move.b	(Horiz_block_crossed_flag_BG2).w,d3
		eor.b	d3,d1
		bne.s	.return
		eori.b	#16,(Horiz_block_crossed_flag_BG2).w
		sub.l	d2,d0
		bpl.s	loc_67E4
		bset	d6,(Scroll_flags_BG2).w
.return:	rts
; ---------------------------------------------------------------------------

loc_67E4:
		addq.b	#1,d6
		bset	d6,(Scroll_flags_BG2).w
		rts
; End of function ScrollBlock5


; =============== S U B R O U T I N E =======================================


ScrollBlock6:
		move.l	(Camera_BG3_X_pos).w,d2
		move.l	d2,d0
		add.l	d4,d0
		move.l	d0,(Camera_BG3_X_pos).w
		move.l	d0,d1
		swap	d1
		andi.w	#16,d1
		move.b	(Horiz_block_crossed_flag_BG3).w,d3
		eor.b	d3,d1
		bne.s	.return
		eori.b	#16,(Horiz_block_crossed_flag_BG3).w
		sub.l	d2,d0
		bpl.s	loc_6818
		bset	d6,(Scroll_flags_BG3).w
.return:	rts
; ---------------------------------------------------------------------------

loc_6818:
		addq.b	#1,d6
		bset	d6,(Scroll_flags_BG3).w
		rts
; End of function ScrollBlock6

; =============== S U B R O U T I N E =======================================


		include "_inc/Level Plane Events.asm"
		include "_inc/Metallic Madness Events.asm"

DynScreenResizeLoad:
		moveq	#0,d0
		move.b	(Current_Zone).w,d0
		add.w	d0,d0
		move.w	DynResize_Index(pc,d0.w),d0
		jsr	DynResize_Index(pc,d0.w) ; run level-specific events
		moveq	#2,d1
		move.w	(Camera_Max_Y_pos_target).w,d0
		sub.w	(Camera_Max_Y_pos).w,d0 ; has the lower level boundary changed recently?
		beq.s	locret_756A	; if not, branch
		bhs.s	loc_756C
		neg.w	d1
		move.w	(Camera_Y_pos).w,d0
		cmp.w	(Camera_Max_Y_pos_target).w,d0
		bls.s	loc_7560
		move.w	d0,(Camera_Max_Y_pos).w
		andi.w	#-2,(Camera_Max_Y_pos).w

loc_7560:
		add.w	d1,(Camera_Max_Y_pos).w
		move.w	(Camera_Max_Y_pos).w,(Tails_Max_Y_pos).w
		move.b	#1,(Camera_Max_Y_Pos_Changing).w

locret_756A:
		rts
; ---------------------------------------------------------------------------

loc_756C:
		move.w	(Camera_Y_pos).w,d0
		addq.w	#8,d0
		cmp.w	(Camera_Max_Y_pos).w,d0
		blo.s	loc_7586
		btst	#1,(v_player+obStatus).w
		beq.s	loc_7586
		add.w	d1,d1
		add.w	d1,d1

loc_7586:
		add.w	d1,(Camera_Max_Y_pos).w
		move.w	(Camera_Max_Y_pos).w,(Tails_Max_Y_pos).w
		move.b	#1,(Camera_Max_Y_Pos_Changing).w
		rts
; End of function DynScreenResizeLoad

; ---------------------------------------------------------------------------
DynResize_Index:
		dc.w DynResize_GHZ-DynResize_Index
		dc.w DynResize_LZ-DynResize_Index
		dc.w DynResize_CPZ-DynResize_Index
		dc.w DynResize_EHZ-DynResize_Index
		dc.w DynResize_SYZ-DynResize_Index
		dc.w DynResize_SBZ-DynResize_Index
		dc.w DynResize_MTZ-DynResize_Index
		dc.w DynResize_MTZ4-DynResize_Index
		dc.w DynResize_SBZ-DynResize_Index
		dc.w DynResize_MTZ4-DynResize_Index
		dc.w DynResize_MTZ4-DynResize_Index
		dc.w DynResize_MTZ4-DynResize_Index
		dc.w DynResize_MTZ4-DynResize_Index
		dc.w DynResize_MTZ4-DynResize_Index
		dc.w DynResize_MTZ4-DynResize_Index
		dc.w DynResize_MTZ4-DynResize_Index
; ---------------------------------------------------------------------------

DynResize_GHZ:
		moveq	#0,d0
		move.b	(Current_Act).w,d0
		add.w	d0,d0
		move.w	DynResize_GHZ_Index(pc,d0.w),d0
		jmp	DynResize_GHZ_Index(pc,d0.w)
; ---------------------------------------------------------------------------
DynResize_GHZ_Index:
		dc.w DynResize_GHZ1-DynResize_GHZ_Index
		dc.w DynResize_GHZ2-DynResize_GHZ_Index
		dc.w DynResize_GHZ3-DynResize_GHZ_Index
		dc.w DynResize_GHZ4-DynResize_GHZ_Index	; Filler
; ---------------------------------------------------------------------------

DynResize_GHZ1:
		move.w	#$500,(Camera_Max_Y_pos_target).w
		cmpi.w	#$1780,(Camera_RAM).w
		blo.s	.return
		move.w	#$600,(Camera_Max_Y_pos_target).w
.return:	rts
; ---------------------------------------------------------------------------

DynResize_GHZ2:
		move.w	#$500,(Camera_Max_Y_pos_target).w
		cmpi.w	#$ED0,(Camera_RAM).w
		blo.s	.return
		move.w	#$400,(Camera_Max_Y_pos_target).w
		cmpi.w	#$1600,(Camera_RAM).w
		blo.s	.return
		move.w	#$600,(Camera_Max_Y_pos_target).w
		cmpi.w	#$1D60,(Camera_RAM).w
		blo.s	.return
		move.w	#$500,(Camera_Max_Y_pos_target).w
.return:	rts
; ---------------------------------------------------------------------------

DynResize_GHZ3:
		moveq	#0,d0
		move.b	(Dynamic_Resize_Routine).w,d0
		move.w	DynResize_GHZ3_Index(pc,d0.w),d0
		jmp	DynResize_GHZ3_Index(pc,d0.w)
; ---------------------------------------------------------------------------
DynResize_GHZ3_Index:
		dc.w DynResize_GHZ3_Main-DynResize_GHZ3_Index
		dc.w DynResize_GHZ3_Boss-DynResize_GHZ3_Index
		dc.w DynResize_GHZ3_End-DynResize_GHZ3_Index
; ---------------------------------------------------------------------------

DynResize_GHZ3_Main:
		move.w	#$500,(Camera_Max_Y_pos_target).w
		cmpi.w	#$380,(Camera_RAM).w
		blo.s	.return
		move.w	#$510,(Camera_Max_Y_pos_target).w
		cmpi.w	#$960,(Camera_RAM).w
		blo.s	.return
		cmpi.w	#$480,(Camera_Y_pos).w
		blo.s	loc_765A
		move.w	#$600,(Camera_Max_Y_pos_target).w
		cmpi.w	#$1380,(Camera_RAM).w
		bhs.s	+
		move.w	#$6C0,(Camera_Max_Y_pos_target).w
		move.w	#$6C0,(Camera_Max_Y_pos).w

+		cmpi.w	#$1700,(Camera_RAM).w
		bhs.s	loc_765A
.return:	rts
; ---------------------------------------------------------------------------

loc_765A:
		move.w	#$500,(Camera_Max_Y_pos_target).w
		addq.b	#2,(Dynamic_Resize_Routine).w
		rts
; ---------------------------------------------------------------------------

DynResize_GHZ3_Boss:
		cmpi.w	#$960,(Camera_RAM).w
		bhs.s	loc_7672
		subq.b	#2,(Dynamic_Resize_Routine).w

loc_7672:
		cmpi.w	#$2960,(Camera_RAM).w
		blo.s	DynResize_GHZ3_Main.return
		jsr	(FindFreeObj).l
		bne.w	DynResize_GHZ3_Main.return
		move.l	#Obj3D,code(a1)
		move.w	#$2A60,obX(a1)
		move.w	#boss_ghz_y-$80,obY(a1)

		move.w	#MusID_Boss,d0
		jsr	(PlaySound).w
		move.b	#1,(f_lockscreen).w
		addq.b	#2,(Dynamic_Resize_Routine).w
		moveq	#plcid_GHZBoss,d0
		jmp	(LoadPLC).l
; ---------------------------------------------------------------------------

DynResize_GHZ3_End:
		move.w	(Camera_RAM).w,(Camera_Min_X_pos).w
		tst.b	(Boss_defeated_flag).w
		beq.s	.return
		st	(Pit_death_disabled).w
.return:	rts
; ---------------------------------------------------------------------------

DynResize_GHZ4:
		rts
; ---------------------------------------------------------------------------

DynResize_LZ:
		moveq	#0,d0
		move.b	(Current_Act).w,d0
		add.w	d0,d0
		move.w	DynResize_LZ_Index(pc,d0.w),d0
		jmp	DynResize_LZ_Index(pc,d0.w)
; ---------------------------------------------------------------------------
DynResize_LZ_Index:
		dc.w DynResize_LZ1-DynResize_LZ_Index
		dc.w DynResize_LZ2-DynResize_LZ_Index
		dc.w DynResize_LZ3-DynResize_LZ_Index
		dc.w DynResize_LZ4-DynResize_LZ_Index
; ---------------------------------------------------------------------------

DynResize_LZ1:
		rts
; ---------------------------------------------------------------------------

DynResize_LZ2:
		rts
; ---------------------------------------------------------------------------

DynResize_LZ3:
		tst.b	(f_switch+$F).w
		beq.s	.check_boss
		move.w	#$206,d0
		jsr	(Layout_Read).l
		cmpi.w	#7,d0
		beq.s	.check_boss
		move.w	#$206,d0
		moveq	#7,d1
		jsr	(Layout_Write).l
		move.w	#SndID_Rumbling,d0
		jsr	(PlaySound_Special).w

.check_boss:
		tst.b	(Dynamic_Resize_Routine).w
		bne.s	.return
		cmpi.w	#boss_lz_x-$140,(Camera_X_pos).w
		blo.s	.return
		cmpi.w	#boss_lz_y+$540,(Camera_Y_pos).w
		bhs.s	.return
		jsr	(FindFreeObj).l
		bne.s	.return
		move.w	#plcid_LZBoss,d0
		jsr	(LoadPLC).l
		tst.w	d0
		bne.s	.return			; retry the entire event if the queue is full
		move.l	#BossLabyrinth,code(a1)
		move.b	#1,(f_lockscreen).w
		addq.b	#2,(Dynamic_Resize_Routine).w
		cmpi.w	#12,(v_air).w
		blo.s	.return			; surfacing selects the boss track
		move.w	#MusID_Boss,d0
		jmp	(PlayMusic).l
.return:	rts
; ---------------------------------------------------------------------------

DynResize_LZ4:
		cmpi.w	#$D00,(Camera_RAM).w
		blo.s	.return
		cmpi.w	#$18,(v_player+obY).w
		bhs.s	.return
		clr.b	(v_lastlamp).w
		move.w	#1,(Level_Inactive_flag).w
		move.w	#(id_SBZ<<8)+2,(Current_ZoneAndAct).w
		move.b	#1,(f_playerctrl).w
.return:	rts
; ---------------------------------------------------------------------------

DynResize_CPZ:
		moveq	#0,d0
		move.b	(Current_Act).w,d0
		add.w	d0,d0
		move.w	DynResize_CPZ_Index(pc,d0.w),d0
		jmp	DynResize_CPZ_Index(pc,d0.w)
; ---------------------------------------------------------------------------
DynResize_CPZ_Index:
		dc.w DynResize_CPZ1-DynResize_CPZ_Index
		dc.w DynResize_CPZ2-DynResize_CPZ_Index
		dc.w DynResize_CPZ3-DynResize_CPZ_Index
		dc.w DynResize_CPZ4-DynResize_CPZ_Index
; ---------------------------------------------------------------------------

DynResize_CPZ1:
		rts
; ---------------------------------------------------------------------------

DynResize_CPZ2:
		move.b	(Dynamic_Resize_Routine).w,d0
		beq.s	.approach
		cmpi.b	#1,d0
		beq.s	.lock
		cmpi.b	#92,d0
		bhs.w	DynResize_EHZ2_Routine4
		cmpi.w	#$448,(Camera_Y_pos).w
		blo.s	.delay
		move.w	#$448,(Camera_Min_Y_pos).w
		move.w	#$448,(Tails_Min_Y_pos).w
.delay:
		cmpi.b	#91,d0
		blo.s	.advance
		jsr	(FindFreeObj).l
		bne.s	.return
		move.l	#CPZBoss,code(a1)
		move.b	#1,(f_lockscreen).w
		addq.b	#1,(Dynamic_Resize_Routine).w
		cmpi.w	#12,(v_air).w
		blo.s	.return
		move.w	#MusID_Boss,d0
		jmp	(PlayMusic).l
.approach:
		cmpi.w	#$2680,(Camera_X_pos).w
		blo.s	.return
		move.w	(Camera_X_pos).w,(Camera_Min_X_pos).w
		move.w	(Camera_X_pos).w,(Tails_Min_X_pos).w
		move.w	#$450,(Camera_Max_Y_pos_target).w
		move.w	#$450,(Tails_Max_Y_pos).w
.advance:
		addq.b	#1,(Dynamic_Resize_Routine).w
.return:
		rts
.lock:
		cmpi.w	#$2A20,(Camera_X_pos).w
		blo.s	.return
		move.w	#plcid_CPZBoss,d0
		jsr	(LoadPLC).l
		tst.w	d0
		bne.s	.return
		move.w	#$2A20,(Camera_Min_X_pos).w
		move.w	#$2A20,(Camera_Max_X_pos).w
		move.w	#$2A20,(Tails_Min_X_pos).w
		move.w	#$2A20,(Tails_Max_X_pos).w
		addq.b	#1,(Dynamic_Resize_Routine).w
		cmpi.w	#12,(v_air).w
		blo.s	.return
		move.w	#CmdID_FadeOut,d0
		jmp	(PlayMusic).l
; ===========================================================================

DynResize_CPZ3:
		moveq	#0,d0
		move.b	(Dynamic_Resize_Routine).w,d0
		move.w	DynCPZ3_Index(pc,d0.w),d0
		jmp	DynCPZ3_Index(pc,d0.w)
; ===========================================================================
DynCPZ3_Index:
		dc.w DynResize_CPZ3_Routine1-DynCPZ3_Index
; ===========================================================================

DynResize_CPZ3_Routine1:
		rts
; ---------------------------------------------------------------------------

DynResize_CPZ4:
		rts
; ---------------------------------------------------------------------------

DynResize_EHZ:
		moveq	#0,d0
		move.b	(Current_Act).w,d0
		add.w	d0,d0
		move.w	DynResize_EHZ_Index(pc,d0.w),d0
		jmp	DynResize_EHZ_Index(pc,d0.w)
; ---------------------------------------------------------------------------
DynResize_EHZ_Index:
		dc.w DynResize_EHZ1-DynResize_EHZ_Index
		dc.w DynResize_EHZ2-DynResize_EHZ_Index
		dc.w DynResize_EHZ3-DynResize_EHZ_Index
		dc.w DynResize_EHZ4-DynResize_EHZ_Index
; ---------------------------------------------------------------------------

DynResize_EHZ1:
		rts
; ---------------------------------------------------------------------------

DynResize_EHZ2:
		moveq	#0,d0
		move.b	(Dynamic_Resize_Routine).w,d0
		cmpi.b	#4,d0
		blo.s	.sync_limits
		; Maintain the lock after debug entry/exit too. The generic boundary
		; updater lowers Max_Y smoothly; raising Min_Y must also wake scrolling.
		move.w	#EHZBoss_CameraY,(Camera_Max_Y_pos_target).w
		move.w	(Camera_Y_pos).w,d1
		cmpi.w	#EHZBoss_CameraY,d1
		bhi.s	.below_arena
		beq.s	.at_arena
		move.w	#EHZBoss_CameraY,(Camera_Max_Y_pos).w
		addq.w	#2,d1
		cmpi.w	#EHZBoss_CameraY,d1
		bls.s	.set_min
.below_arena:
		move.w	#EHZBoss_CameraY,d1
.set_min:
		move.b	#1,(Camera_Max_Y_Pos_Changing).w
		bra.s	.store_min
.at_arena:
		move.w	#EHZBoss_CameraY,(Camera_Max_Y_pos).w
		move.w	#EHZBoss_CameraY,d1
.store_min:
		move.w	d1,(Camera_Min_Y_pos).w
.sync_limits:
		; These limits belong to the same arena, including while it settles.
		move.w	(Camera_Min_X_pos).w,(Tails_Min_X_pos).w
		move.w	(Camera_Max_X_pos).w,(Tails_Max_X_pos).w
		move.w	(Camera_Min_Y_pos).w,(Tails_Min_Y_pos).w
		move.w	(Camera_Max_Y_pos).w,(Tails_Max_Y_pos).w
		move.w	DynResize_EHZ2_Index(pc,d0.w),d0
		jmp	DynResize_EHZ2_Index(pc,d0.w)
; ---------------------------------------------------------------------------
DynResize_EHZ2_Index:
		dc.w DynResize_EHZ2_Routine1-DynResize_EHZ2_Index
		dc.w DynResize_EHZ2_Routine2-DynResize_EHZ2_Index
		dc.w DynResize_EHZ2_Routine3-DynResize_EHZ2_Index
		dc.w DynResize_EHZ2_Routine4-DynResize_EHZ2_Index
; ---------------------------------------------------------------------------

DynResize_EHZ2_Routine1:
		cmpi.w	#$2780,(Camera_X_pos).w
		blo.s	.return
		move.w	(Camera_X_pos).w,(Camera_Min_X_pos).w
		move.w	(Camera_X_pos).w,(Tails_Min_X_pos).w
		move.w	#EHZBoss_CameraY,(Camera_Max_Y_pos_target).w
		addq.b	#2,(Dynamic_Resize_Routine).w
.return:	rts
; ---------------------------------------------------------------------------
DynResize_EHZ2_Routine2:
		cmpi.w	#$28F0,(Camera_X_pos).w
		blo.s	DynResize_EHZ2_Routine1.return	; rts
		move.w	#EHZBoss_CameraLeft,(Camera_Min_X_pos).w
		move.w	#EHZBoss_CameraFightRight,(Camera_Max_X_pos).w
		move.w	#EHZBoss_CameraLeft,(Tails_Min_X_pos).w
		move.w	#EHZBoss_CameraFightRight,(Tails_Max_X_pos).w
		addq.b	#2,(Dynamic_Resize_Routine).w ; => DynResize_EHZ2_Routine3
		move.w	#CmdID_FadeOut,d0
		jsr	(PlaySound).l
		moveq	#plcid_Boss,d0
		jmp	(LoadPLC).l
; ---------------------------------------------------------------------------
DynResize_EHZ2_Routine3:
		; Wait for either vertical approach to finish before starting the fight.
		cmpi.w	#EHZBoss_CameraY,(Camera_Y_pos).w
		bne.s	DynResize_EHZ2_Routine4.return
		jsr	(FindFreeObj).l
		bne.s	DynResize_EHZ2_Routine4.return	; retry until a controller slot is available
		move.l	#EHZBoss,code(a1)		; load EHZ Boss object
		move.w	#$81,obSubtype(a1)
		move.w	#EHZBoss_LandingX,obX(a1)
		move.w	#EHZBoss_LandingY+8,obY(a1)
		move.b	#1,(f_lockscreen).w	; keep power-up music changes on the boss track
		addq.b	#2,(Dynamic_Resize_Routine).w ; => DynResize_EHZ2_Routine4
		move.w	#MusID_Boss,d0
		jmp	(PlaySound).w
; ---------------------------------------------------------------------------

DynResize_EHZ2_Routine4:
		tst.b	(Boss_defeated_flag).w
		beq.s	.return
		move.w	(Camera_X_pos).w,(Camera_Min_X_pos).w
		move.w	(Camera_Max_X_pos).w,(Tails_Max_X_pos).w
		move.w	(Camera_X_pos).w,(Tails_Min_X_pos).w
		; The capsule/results own completion; let the escape finish in level mode.
.return:	rts
; ---------------------------------------------------------------------------

DynResize_EHZ3:
		rts
; ---------------------------------------------------------------------------

DynResize_EHZ4:
		rts
; ===========================================================================

DynResize_SYZ:
		moveq	#0,d0
		move.b	(Current_Act).w,d0
		add.w	d0,d0
		move.w	DynResize_SYZ_Index(pc,d0.w),d0
		jmp	DynResize_SYZ_Index(pc,d0.w)
; ---------------------------------------------------------------------------
DynResize_SYZ_Index:
		dc.w DynResize_SYZ1-DynResize_SYZ_Index
		dc.w DynResize_SYZ2-DynResize_SYZ_Index
		dc.w DynResize_SYZ3-DynResize_SYZ_Index
		dc.w DynResize_SYZ4-DynResize_SYZ_Index
; ---------------------------------------------------------------------------

DynResize_SYZ1:
		rts
; ---------------------------------------------------------------------------

DynResize_SYZ2:
		move.w	#$520,(Camera_Max_Y_pos_target).w
		cmpi.w	#$25A0,(Camera_RAM).w
		blo.s	.return
		move.w	#$420,(Camera_Max_Y_pos_target).w
		cmpi.w	#$4D0,(v_player+obY).w
		blo.s	.return
		move.w	#$520,(Camera_Max_Y_pos_target).w
.return:	rts
; ---------------------------------------------------------------------------

DynResize_SYZ3:
		moveq	#0,d0
		move.b	(Dynamic_Resize_Routine).w,d0
		move.w	DynResize_SYZ3_Index(pc,d0.w),d0
		jmp	DynResize_SYZ3_Index(pc,d0.w)
; ---------------------------------------------------------------------------
DynResize_SYZ3_Index:
		dc.w DynResize_SYZ3_Main-DynResize_SYZ3_Index
		dc.w DynResize_SYZ3_Boss-DynResize_SYZ3_Index
		dc.w DynResize_SYZ3_End-DynResize_SYZ3_Index
; ---------------------------------------------------------------------------

DynResize_SYZ3_Main:
		cmpi.w	#$2AC0,(Camera_RAM).w
		blo.s	.return
		jsr	(FindFreeObj).l
		bne.s	.return
		move.l	#ObjNull,code(a1)	; load object Spring Yard's boss (No longer exists)
		addq.b	#2,(Dynamic_Resize_Routine).w
.return:	rts
; ---------------------------------------------------------------------------

DynResize_SYZ3_Boss:
		cmpi.w	#$2C00,(Camera_RAM).w
		blo.s	DynResize_SYZ3_Main.return
		move.w	#$4CC,(Camera_Max_Y_pos_target).w
		jsr	(FindFreeObj).l
		bne.s	loc_7A64
		move.l	#ObjNull,code(a1)	; load object 75
		addq.b	#2,(Dynamic_Resize_Routine).w

loc_7A64:
		move.w	#MusID_Boss,d0
		jsr	(PlaySound).w
		move.b	#1,(f_lockscreen).w
		moveq	#plcid_Boss,d0
		jmp	(LoadPLC).l
; ---------------------------------------------------------------------------

DynResize_SYZ3_End:
		move.w	(Camera_RAM).w,(Camera_Min_X_pos).w
		rts
; ---------------------------------------------------------------------------

DynResize_SYZ4:
		rts
; ===========================================================================

DynResize_SBZ:
		moveq	#0,d0
		move.b	(Current_Act).w,d0
		add.w	d0,d0
		move.w	DynResize_SBZ_Index(pc,d0.w),d0
		jmp	DynResize_SBZ_Index(pc,d0.w)
; ---------------------------------------------------------------------------
DynResize_SBZ_Index:
		dc.w DynResize_SBZ1-DynResize_SBZ_Index
		dc.w DynResize_SBZ2-DynResize_SBZ_Index
		dc.w DynResize_SBZ3-DynResize_SBZ_Index
		dc.w DynResize_SBZ4-DynResize_SBZ_Index
; ---------------------------------------------------------------------------

DynResize_SBZ1:
		move.w	#$720,(Camera_Max_Y_pos_target).w
		cmpi.w	#$1880,(Camera_RAM).w
		blo.s	.return
		move.w	#$620,(Camera_Max_Y_pos_target).w
		cmpi.w	#$2000,(Camera_RAM).w
		blo.s	.return
		move.w	#$2A0,(Camera_Max_Y_pos_target).w
.return:	rts
; ---------------------------------------------------------------------------

DynResize_SBZ2:
		cmpi.b	#id_SMZ,(Current_Zone).w
		bne.w	.legacy
; Act 2 keeps its original approach limits. No SBZ2/FZ placeholder event may
; race the trap for the camera once its normal crossing has armed the arena.
		move.w	#$800,(Camera_Max_Y_pos_target).w
		cmpi.w	#$1800,(Camera_X_pos).w
		blo.w	.return
		move.w	#$510,(Camera_Max_Y_pos_target).w
		cmpi.w	#$1D80,(Camera_X_pos).w
		blo.w	.return
		; The industrial background contains high-priority pipe panels.
		; Actors and their tails must stay above that backdrop in this room.
		bset	#7,(v_player+obGfx).w
		bset	#7,(v_player2+obGfx).w
		bset	#7,(v_player2tails+obGfx).w
		bset	#7,(v_player1tails+obGfx).w
		tst.b	(Dynamic_Resize_Routine).w
		beq.w	.return
		cmpi.b	#SMZ_ExitWalk,(Dynamic_Resize_Routine).w
		bhs.w	.exitCamera
		move.w	#MS_ArenaX,(Camera_Min_X_pos).w
		move.w	#MS_ArenaX,(Camera_Max_X_pos).w
		move.w	#MS_ArenaY,(Camera_Max_Y_pos_target).w
		move.w	(Camera_Y_pos).w,d0
		cmpi.w	#MS_ArenaY,d0
		bhi.s	.below_arena
		beq.s	.at_arena
		; Move the top edge two pixels per update when entering from above.
		move.w	#MS_ArenaY,(Camera_Max_Y_pos).w
		addq.w	#2,d0
		cmpi.w	#MS_ArenaY,d0
		bls.s	.set_min
		move.w	#MS_ArenaY,d0
		bra.s	.set_min
.below_arena:
		; Keep odd camera coordinates smooth too: the generic path rounds to even.
		subq.w	#2,d0
		cmpi.w	#MS_ArenaY,d0
		bhs.s	.set_max
		move.w	#MS_ArenaY,d0
.set_max:
		move.w	d0,(Camera_Max_Y_pos).w
		move.w	d0,(Camera_Max_Y_pos_target).w
		move.w	#MS_ArenaY,d0
		bra.s	.set_min
.at_arena:
		move.w	d0,(Camera_Max_Y_pos).w
.set_min:
		move.w	d0,(Camera_Min_Y_pos).w
		move.b	#1,(Camera_Max_Y_Pos_Changing).w
		move.w	(Camera_Min_X_pos).w,(Tails_Min_X_pos).w
		move.w	(Camera_Max_X_pos).w,(Tails_Max_X_pos).w
		move.w	(Camera_Min_Y_pos).w,(Tails_Min_Y_pos).w
		move.w	(Camera_Max_Y_pos).w,(Tails_Max_Y_pos).w
.return:	rts

; Keep the approach playable. Once the gap enters view the left edge
; follows the camera so the player cannot retreat behind a broken floor.
.exitCamera:
		move.w	(Camera_X_pos).w,d0
		cmpi.w	#SMZ_ExitX-$1A0,d0
		blo.s	.cameraDone
		move.w	d0,(Camera_Min_X_pos).w
		move.w	d0,(Tails_Min_X_pos).w
		cmpi.w	#SMZ_ExitX-$F0,d0
		blo.s	.cameraDone
		move.b	#1,(f_lockscreen).w
.cameraDone:	rts

.legacy:
		moveq	#0,d0
		move.b	(Dynamic_Resize_Routine).w,d0
		move.w	DynResize_SBZ2_Index(pc,d0.w),d0
		jmp	DynResize_SBZ2_Index(pc,d0.w)
; ---------------------------------------------------------------------------
DynResize_SBZ2_Index:
		dc.w loc_7AD2-DynResize_SBZ2_Index
		dc.w loc_7AF4-DynResize_SBZ2_Index
		dc.w loc_7B12-DynResize_SBZ2_Index
		dc.w loc_7B30-DynResize_SBZ2_Index
; ---------------------------------------------------------------------------

loc_7AD2:
		move.w	#$800,(Camera_Max_Y_pos_target).w
		cmpi.w	#$1800,(Camera_RAM).w
		blo.s	.return
		move.w	#$510,(Camera_Max_Y_pos_target).w
		cmpi.w	#$1E00,(Camera_RAM).w
		blo.s	.return
		addq.b	#2,(Dynamic_Resize_Routine).w
.return:	rts
; ---------------------------------------------------------------------------

loc_7AF4:
		cmpi.w	#$1EB0,(Camera_RAM).w
		blo.s	loc_7AD2.return
		jsr	(FindFreeObj).l
		bne.s	loc_7AD2.return
		move.l	#ObjNull,code(a1) ; load object 83 (collapsing block object in S1)
		addq.b	#2,(Dynamic_Resize_Routine).w
		moveq	#plcid_Boss,d0		; keep HTZ2's existing generic boss art
		jmp	(LoadPLC).l
; ---------------------------------------------------------------------------

loc_7B12:
		cmpi.w	#$1F60,(Camera_RAM).w
		blo.s	loc_7B2E
		jsr	(FindFreeObj).l
		bne.s	loc_7B28
		move.l	#ObjNull,code(a1)	; load object 82 (SBZ Eggman in S1)
		addq.b	#2,(Dynamic_Resize_Routine).w

loc_7B28:
		move.b	#1,(f_lockscreen).w

loc_7B2E:
		move.w	(Camera_RAM).w,(Camera_Min_X_pos).w
		rts
; ---------------------------------------------------------------------------

loc_7B30:
		cmpi.w	#$2050,(Camera_RAM).w
		blo.s	loc_7B3A
		rts
; ---------------------------------------------------------------------------

loc_7B3A:
		move.w	(Camera_RAM).w,(Camera_Min_X_pos).w
		rts
; ---------------------------------------------------------------------------

DynResize_SBZ3:
		moveq	#0,d0
		move.b	(Dynamic_Resize_Routine).w,d0
		move.w	DynResize_SBZ3_Index(pc,d0.w),d0
		jmp	DynResize_SBZ3_Index(pc,d0.w)
; ---------------------------------------------------------------------------
DynResize_SBZ3_Index:
		dc.w DynResize_SBZ3_Main-DynResize_SBZ3_Index
		dc.w DynResize_SBZ3_Boss-DynResize_SBZ3_Index
		dc.w DynResize_SBZ3_End-DynResize_SBZ3_Index
		dc.w DynResize_SBZ3_Null-DynResize_SBZ3_Index
		dc.w DynResize_SBZ3_End2-DynResize_SBZ3_Index
; ---------------------------------------------------------------------------

DynResize_SBZ3_Main:
		cmpi.w	#$2148,(Camera_RAM).w
		blo.s	loc_7B6C
		addq.b	#2,(Dynamic_Resize_Routine).w
		moveq	#plcid_FZBoss,d0
		jsr	(LoadPLC).l

loc_7B6C:
		move.w	(Camera_RAM).w,(Camera_Min_X_pos).w
		rts
; ---------------------------------------------------------------------------

DynResize_SBZ3_Boss:
		cmpi.w	#$2300,(Camera_RAM).w
		blo.s	loc_7B8A
		jsr	(FindFreeObj).l
		bne.s	loc_7B8A
		move.l	#ObjNull,code(a1)	; load object 85 (final boss object)
		addq.b	#2,(Dynamic_Resize_Routine).w
		move.b	#1,(f_lockscreen).w

loc_7B8A:
		move.w	(Camera_RAM).w,(Camera_Min_X_pos).w
		rts
; ---------------------------------------------------------------------------

DynResize_SBZ3_End:
		cmpi.w	#$2450,(Camera_RAM).w
		blo.s	loc_7B98
		addq.b	#2,(Dynamic_Resize_Routine).w

loc_7B98:
		move.w	(Camera_RAM).w,(Camera_Min_X_pos).w
		rts
; ---------------------------------------------------------------------------

DynResize_SBZ3_Null:
		rts
; ---------------------------------------------------------------------------

DynResize_SBZ3_End2:
		move.w	(Camera_RAM).w,(Camera_Min_X_pos).w
		rts
; ---------------------------------------------------------------------------

DynResize_SBZ4:
		rts
; ===========================================================================

DynResize_MTZ:					; Metropolis Zone; TODO
		moveq	#0,d0
		move.b	(Current_Act).w,d0
		add.w	d0,d0
		move.w	DynResize_MTZ_Index(pc,d0.w),d0
		jmp	DynResize_MTZ_Index(pc,d0.w)
; ---------------------------------------------------------------------------
DynResize_MTZ_Index:
		dc.w DynResize_MTZ1-DynResize_MTZ_Index
		dc.w DynResize_MTZ2-DynResize_MTZ_Index
		dc.w DynResize_MTZ3-DynResize_MTZ_Index
		dc.w DynResize_MTZ4-DynResize_MTZ_Index
; ---------------------------------------------------------------------------

DynResize_MTZ1:
		rts
; ---------------------------------------------------------------------------

DynResize_MTZ2:
		rts
; ---------------------------------------------------------------------------

DynResize_MTZ3:
		rts
; ---------------------------------------------------------------------------

DynResize_MTZ4:
		rts
; ===========================================================================

DynResize_MZ:					; leftover from Sonic 1
		moveq	#0,d0
		move.b	(Current_Act).w,d0
		add.w	d0,d0
		move.w	DynResize_MZ_Index(pc,d0.w),d0
		jmp	DynResize_MZ_Index(pc,d0.w)
; ---------------------------------------------------------------------------
DynResize_MZ_Index:
		dc.w DynResize_MZ1-DynResize_MZ_Index
		dc.w DynResize_MZ2-DynResize_MZ_Index
		dc.w DynResize_MZ3-DynResize_MZ_Index
		dc.w DynResize_MZ4-DynResize_MZ_Index
; ---------------------------------------------------------------------------

DynResize_MZ1:
		moveq	#0,d0
		move.b	(Dynamic_Resize_Routine).w,d0
		move.w	DynMZ1_Index(pc,d0.w),d0
		jmp	DynMZ1_Index(pc,d0.w)
; ---------------------------------------------------------------------------
DynMZ1_Index:
		dc.w loc_777E-DynMZ1_Index
		dc.w loc_77AE-DynMZ1_Index
		dc.w loc_77F2-DynMZ1_Index
		dc.w loc_781C-DynMZ1_Index
; ---------------------------------------------------------------------------

loc_777E:
		move.w	#$1D0,(Camera_Max_Y_pos_target).w
		cmpi.w	#$700,(Camera_RAM).w
		blo.s	.return
		move.w	#$220,(Camera_Max_Y_pos_target).w
		cmpi.w	#$D00,(Camera_RAM).w
		blo.s	.return
		move.w	#$340,(Camera_Max_Y_pos_target).w
		cmpi.w	#$340,(Camera_Y_pos).w
		blo.s	.return
		addq.b	#2,(Dynamic_Resize_Routine).w
.return:	rts
; ---------------------------------------------------------------------------

loc_77AE:
		cmpi.w	#$340,(Camera_Y_pos).w
		bhs.s	loc_77BC
		subq.b	#2,(Dynamic_Resize_Routine).w
		rts
; ---------------------------------------------------------------------------

loc_77BC:
		clr.w	(Camera_Min_Y_pos).w
		cmpi.w	#$E00,(Camera_RAM).w
		bhs.s	.return
		move.w	#$340,(Camera_Min_Y_pos).w
		move.w	#$340,(Camera_Max_Y_pos_target).w
		cmpi.w	#$A90,(Camera_RAM).w
		bhs.s	.return
		move.w	#$500,(Camera_Max_Y_pos_target).w
		cmpi.w	#$370,(Camera_Y_pos).w
		blo.s	.return
		addq.b	#2,(Dynamic_Resize_Routine).w
.return:	rts
; ---------------------------------------------------------------------------

loc_77F2:
		cmpi.w	#$370,(Camera_Y_pos).w
		bhs.s	loc_7800
		subq.b	#2,(Dynamic_Resize_Routine).w
		rts
; ---------------------------------------------------------------------------

loc_7800:
		cmpi.w	#$500,(Camera_Y_pos).w
		blo.s	.return
		cmpi.w	#$B80,(Camera_RAM).w
		blo.s	.return
		move.w	#$500,(Camera_Min_Y_pos).w
		addq.b	#2,(Dynamic_Resize_Routine).w
.return:	rts
; ---------------------------------------------------------------------------

loc_781C:
		cmpi.w	#$B80,(Camera_RAM).w
		bhs.s	loc_7832
		cmpi.w	#$340,(Camera_Min_Y_pos).w
		beq.s	.return
		subq.w	#2,(Camera_Min_Y_pos).w
.return:	rts
; ---------------------------------------------------------------------------

loc_7832:
		cmpi.w	#$500,(Camera_Min_Y_pos).w
		beq.s	+
		cmpi.w	#$500,(Camera_Y_pos).w
		blo.s	.return
		move.w	#$500,(Camera_Min_Y_pos).w
+
		cmpi.w	#$E70,(Camera_RAM).w
		blo.s	.return
		clr.w	(Camera_Min_Y_pos).w
		move.w	#$500,(Camera_Max_Y_pos_target).w
		cmpi.w	#$1430,(Camera_RAM).w
		blo.s	.return
		move.w	#$210,(Camera_Max_Y_pos_target).w
.return:	rts
; ---------------------------------------------------------------------------

DynResize_MZ2:
		move.w	#$520,(Camera_Max_Y_pos_target).w
		cmpi.w	#$1700,(Camera_X_pos).w
		blo.s	.return
		move.w	#$200,(Camera_Max_Y_pos_target).w
.return:	rts
; ---------------------------------------------------------------------------

DynResize_MZ3:
		moveq	#0,d0
		move.b	(Dynamic_Resize_Routine).w,d0
		move.w	DynMZ3_Index(pc,d0.w),d0
		jmp	DynMZ3_Index(pc,d0.w)
; ---------------------------------------------------------------------------
DynMZ3_Index:
		dc.w DynResize_MZ3Boss-DynMZ3_Index
		dc.w DynResize_MZ3End-DynMZ3_Index
; ---------------------------------------------------------------------------

DynResize_MZ3Boss:
		move.w	#$720,(Camera_Max_Y_pos_target).w
		cmpi.w	#$1560,(Camera_X_pos).w
		bcs.s	DynResize_MZ3End.return
		move.w	#$210,(Camera_Max_Y_pos_target).w
		cmpi.w	#$17F0,(Camera_X_pos).w
		bcs.s	DynResize_MZ3End.return
		jsr	(FindFreeObj).l
		bne.s	+
		move.l	#EHZBoss,code(a1)			; load Obj55 (EHZ boss, Placeholder)
		move.w	#$19F0,obX(a1)
		move.w	#$22C,obY(a1)
+
		move.w	#MusID_Boss,d0
		jsr	(PlaySound).w	; play boss music
		move.b	#1,(f_lockscreen).w ; lock screen
		addq.b	#2,(Dynamic_Resize_Routine).w
		moveq	#plcid_Boss,d0
		jmp	(LoadPLC).l
; ---------------------------------------------------------------------------

DynResize_MZ3End:
		move.w	(Camera_RAM).w,(Camera_Min_X_pos).w
.return:	rts
; ---------------------------------------------------------------------------

DynResize_MZ4:
		rts
; ===========================================================================

DynResize_SLZ:					; leftover from Sonic 1
		moveq	#0,d0
		move.b	(Current_Act).w,d0
		add.w	d0,d0
		move.w	DynResize_SLZ_Index(pc,d0.w),d0
		jmp	DynResize_SLZ_Index(pc,d0.w)
; ---------------------------------------------------------------------------
DynResize_SLZ_Index:
		dc.w DynResize_SLZ1-DynResize_SLZ_Index
		dc.w DynResize_SLZ2-DynResize_SLZ_Index
		dc.w DynResize_SLZ3-DynResize_SLZ_Index
		dc.w DynResize_SLZ4-DynResize_SLZ_Index
; ---------------------------------------------------------------------------

DynResize_SLZ1:
		rts
; ---------------------------------------------------------------------------

DynResize_SLZ2:
		rts
; ---------------------------------------------------------------------------

DynResize_SLZ3:
		moveq	#0,d0
		move.b	(Dynamic_Resize_Routine).w,d0
		move.w	DynSLZ3_Index(pc,d0.w),d0
		jmp	DynSLZ3_Index(pc,d0.w)
; ---------------------------------------------------------------------------
DynSLZ3_Index:
		dc.w loc_7996-DynSLZ3_Index
		dc.w loc_79AA-DynSLZ3_Index
		dc.w loc_79D6-DynSLZ3_Index
; ---------------------------------------------------------------------------

loc_7996:
		cmpi.w	#$1E70,(Camera_RAM).w
		blo.s	.return
		move.w	#$210,(Camera_Max_Y_pos_target).w
		addq.b	#2,(Dynamic_Resize_Routine).w
.return:	rts
; ---------------------------------------------------------------------------

loc_79AA:
		cmpi.w	#$2000,(Camera_RAM).w
		blo.s	loc_7996.return
		jsr	(FindFreeObj).l
		bne.s	+
		move.l	#SpecialStageEntry,code(a1)	; load object 7A
+
		move.w	#MusID_Boss,d0
		jsr	(PlaySound).w
		move.b	#1,(f_lockscreen).w
		addq.b	#2,(Dynamic_Resize_Routine).w
		moveq	#plcid_Boss,d0
		jmp	(LoadPLC).l
; ---------------------------------------------------------------------------

loc_79D6:
		move.w	(Camera_RAM).w,(Camera_Min_X_pos).w
		rts
; ---------------------------------------------------------------------------

DynResize_SLZ4:
		rts
; ===========================================================================
		include	"objects/Common/Platform Mounts.asm"
		include	"objects/0E Animals.asm"
		include	"objects/Common/17 Swinging Platforms.asm"
; Fireballs and badniks near movement, rendering and terrain queries.
		include	"objects/C0 & C1 Fireballs.asm"
		include	"objects/Enemies/B8 Mecha-Bu.asm"
		include	"objects/Enemies/BA Dango.asm"
		include	"objects/Metallic Madness/B9 Time Generator.asm"
		include	"objects/Metallic Madness/Twin Walker.asm"
		include	"objects/Enemies/Poh Bee.asm"
		include	"objects/Enemies/AE Bomb.asm"
		include	"objects/Enemies/B2 PP Mosqui.asm"
		include	"objects/Enemies/B3 PP Pata-Bata.asm"
		include	"objects/Enemies/B4 PP Taga-Taga.asm"
		include	"objects/Enemies/B5 PP Tamabboh.asm"

		include	"objects/Common/18 Platforms.asm"
		include	"objects/D9 Hanging Surface.asm"
		include	"objects/Common/1A Collapsing Platforms.asm"
		include	"objects/Common/78 Staircase.asm"
		include	"objects/1C Scenery.asm"
		include	"objects/CPZ Machinery.asm"
		include	"objects/Enemies/CPZ Badniks.asm"
		include	"objects/C5 Spin Tube.asm"
		include	"objects/C6 Pressure Spring.asm"
		include	"objects/1D Bridge.asm"
		include	"objects/1E HPZ Waterfall.asm"

		include	"objects/Enemies/21 Ball Hog.asm"
		include	"objects/Common/12 Monitor.asm"
		include	"objects/Common/Collapsing Fragments.asm"
		include	"objects/Common/0A Collision Switcher.asm"
		include	"objects/84 AutoSpin.asm"
		include	"objects/Common/20 Morphing Platform.asm"
		include	"objects/Empty Slots/24.asm"
		include	"objects/Empty Slots/25.asm"

; ---------------------------------------------------------------------------
		include	"objects/Enemies/22 Buzz Bomber.asm"
		include	"objects/Enemies/23 Buzz Bomber Missile.asm"
		include	"objects/Enemies/2B Chopper.asm"
		include	"objects/Enemies/2C Jaws.asm"
		include	"objects/Enemies/40 Wanderers.asm"
		include	"objects/Enemies/42 Newtron.asm"
		include	"objects/Enemies/4B Buzzer.asm"
		include	"objects/Enemies/60 Caterkiller.asm"
		include	"objects/Enemies/61 Crabmeat.asm"
		include	"objects/Enemies/62 Basaran.asm"
		include	"objects/Enemies/63 Octus.asm"
; ---------------------------------------------------------------------------
		include	"objects/16 HTZ Descending lift.asm"
		include	"objects/19 CPZ Platform.asm"
		include	"objects/Common/24 Blue Balls.asm"
		include	"objects/Empty Slots/27.asm"
		include	"objects/Empty Slots/28.asm"
		include	"objects/Empty Slots/2A.asm"
		include	"objects/Scrap Madness/30 Vertical Door.asm"
		include	"objects/Common/15 Spikes.asm"
		include	"objects/S1/3B Purple Rock.asm"
		include	"objects/S1/3C Smashable Wall.asm"
		include	"objects/S1/sub SmashObject.asm"
; ---------------------------------------------------------------------------
		include	"objects/Bonus & Special Stages/7A Special Stage Entry.asm"
		include	"objects/Bonus & Special Stages/7B Giant Ring.asm"
		include	"objects/Bonus & Special Stages/7C Ring Flash.asm"
		include	"objects/Title Emblem.asm"
		include	"objects/92 Title screen palette handler.asm"
		include	"objects/93 Press Start Button.asm"
		include	"_inc/Title Islands.asm"
		include	"objects/94 Title Cards.asm"
		include	"objects/95 Got Through Card.asm"
		include	"objects/Bonus & Special Stages/96 Special Stage Results.asm"
		include	"objects/Bonus & Special Stages/97 SS Result Chaos Emeralds.asm"
		include	"objects/98 Game Over.asm"
		include	"objects/FC, FD & FE Explosions.asm"
		include	"objects/FF Points.asm"
; ===========================================================================
; ---------------------------------------------------------------------------
; This runs the code of all the objects that are in Object_RAM
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; ObjectsLoad:
ExecuteObjects:
		lea	(v_objspace).w,a0
		moveq	#(v_player2tails-v_objspace)/object_size-1,d7
		bsr.w	RunObject
		; A score page can arrive during the player updates. Refill it before
		; running the level object pool, rather than delaying it to frame end.
		tst.b	(Music_BusSignal).l
		beq.s	+
		cmpi.b	#Music_LookaheadSignal,(Music_BusSignal).l
		beq.s	+
		jsr	(Music_ServiceSave).l
+
		; Both players consume the previous object pass's candidates first.
		; S3&K does this reset from Reserved_object_3; keep our UI slots free.
		tst.w	(Collision_response_list).l
		bpl.s	.build_list
		; A rolling census avoids periodically rebuilding an overflowing list
		; in one burst. It only recommends a switch; registration validates it.
		jsr	(Touch_ProbeDense).l
		bra.s	.reserved
.build_list:
		clr.w	(Collision_response_list).l
.reserved:
		; The tail and shields follow after transports move their owners.
		lea	(v_shieldobj2+object_size).w,a0
		moveq	#(v_player1tails-v_shieldobj2)/object_size-2,d7
		bsr.w	RunObject
		lea	(v_lvlobjspace).w,a0	; slot 23 is the second deferred tail
		moveq	#dynamic_object_slots-1,d7
		tst.w	(Collision_response_list).l
		bmi.s	RunTouchObject_RunDense
	if LiveObjectTraversal
		jmp	(RunTouchObjectLive).l
	endif

; Register after updating, including invisible hitboxes and newly initialized
; objects. Legacy composite records overlay obColType; attachments retain it.
RunTouchObject:
		move.l	code(a0),d0
		beq.s	.skip
		movea.l	d0,a1
		jsr	(a1)
		tst.b	obColType(a0)
		beq.s	.skip
		btst	#obRender.multi_sprite,obRender(a0)
		beq.s	.hitbox
		btst	#obRender.static_mappings,obRender(a0)
		beq.s	.skip
.hitbox:
		; Normal execution registers in increasing-slot order. Append here
		; without another JSR/RTS; the rare external insertion stays shared.
		lea	(Collision_response_list).l,a1
		move.w	(a1),d0
		cmpi.w	#Collision_response_bytes,d0
		bhs.s	RunTouchObject_Insert
		move.w	a0,d1
		tst.w	d0
		beq.s	.append
		cmp.w	(a1,d0.w),d1
		bls.s	RunTouchObject_Insert
.append:
		addq.w	#2,d0
		move.w	d0,(a1)
		move.w	a0,(a1,d0.w)
.skip:
		lea	object_size(a0),a0
		dbf	d7,RunTouchObject
.tail:
		lea	(v_shieldobj).w,a0
		moveq	#1,d7
		bsr.s	RunObject
		jsr	(InvincibilityStars_Draw).l
		; Carriers move the body after its normal update. Animate and queue
		; the separate tail last, using the body's final position and state.
		lea	(v_player2tails).w,a0
		moveq	#0,d7
		bsr.s	RunObject
		lea	(v_player1tails).w,a0
		moveq	#0,d7
		; Objects deliberately continue running after the primary player dies.

; Ordinary reserved slots never expose their overlaid bytes as NPC hitboxes.
RunObject:
		move.l	code(a0),d0
		beq.s	.skip
		movea.l	d0,a1
		jsr	(a1)
.skip:
		lea	object_size(a0),a0
		dbf	d7,RunObject
		rts

; Dense from the start: run every dynamic SST without registration.
RunTouchObject_RunDense:
		pea	RunTouchObject.tail(pc)
		bra.s	RunObject

; Full, out-of-order or duplicate candidates use the same insertion path.
RunTouchObject_Insert:
		jsr	(Add_SpriteToCollisionResponseList.validated).l
		tst.w	(Collision_response_list).l
		bpl.s	RunTouchObject.skip
		; The current SST already ran. Resume at the ordinary loop's advance.
		pea	RunTouchObject.tail(pc)
		bra.s	RunObject.skip
; ---------------------------------------------------------------------------
; End of function ExecuteObjects

; ===========================================================================
; ---------------------------------------------------------------------------
; OBJECT POINTER ARRAY ; object pointers ; sprite pointers ; object list ; sprite list
;
; Byte IDs in the eight-byte placement records resolve through this array once,
; when loaded. Dynamically created objects store their code pointer directly.
; ---------------------------------------------------------------------------
Obj_Index:
		dc.l ObjNull		; $00 - reserved for now
		dc.l Obj01		; $01 - Sonic / Knuckles
		dc.l Obj02		; $02 - Tails
		dc.l TailsTails		; $03 - Tails' tails
		dc.l BonusPlayer		; $04 - selected leader in the rotating bonus stage
		dc.l SpindashDust		; $05 - independent spindash/skid dust
		dc.l Splash		; $06 - Water splash in HPZ
		dc.l MouthBubbles		; $07 - Small bubbles from Sonic's face while underwater
		dc.l Bubbles		; $08 - Bubble maker
		dc.l WaterSurface		; $09 - Surface of the water
		dc.l CollisionSwitcher		; $0A - Collision plane/layer switcher
		dc.l TwistingPathway		; $0B - EHZ twisting pathway / FBZ-MTZ wire cage
		dc.l TiltingPlatform		; $0C - Tilting platform segment in CPZ
		dc.l FlapDoor		; $0D - (S1) Flapping door in LZ
		dc.l Flicky		; $0E - Flickies (Also summons the 100 points from a badnik)
		dc.l Ring		; $0F - A ring
		dc.l LostRings		; $10 - Scattered rings from the primary character
		dc.l GoddessRings		; $11 - Wacky Workbench goddess ring spill
		dc.l Monitor		; $12 - Monitor
		dc.l ObjNull		; $13
		dc.l Springs		; $14 - Spring
		dc.l Spikes		; $15 - Vertical spikes
		dc.l Obj16		; $16 - Diagonally moving lift from HTZ
		dc.l SwingingPtfm		; $17 - Swinging platforms in GHZ, CPZ and EHZ
		dc.l Obj18		; $18 - Stationary/moving platforms from GHZ and EHZ
		dc.l Obj19		; $19 - Platform from CPZ
		dc.l Obj1A		; $1A - Collapsing platform from GHZ and HPZ
		dc.l Obj1B		; $1B - Collapsing floors (SBZ and MZ?)
		dc.l Scenery		; $1C - Stage decorations in GHZ, EHZ, HTZ and HPZ
		dc.l Bridge		; $1D - Bridges in GHZ, EHZ and HPZ
		dc.l HPZ_Waterfall		; $1E - Waterfall from Hidden Palace Zone
		dc.l LabyrinthConvey		; $1F - Conveyor belts
		dc.l MorphingPlatform		; $20 - Morphing Platform from MMZ
		dc.l Ballhog		; $21 - Horizontal and Vertical Ballhog
		dc.l Obj22		; $22 - (S1) Buzz Bomber from GHZ
		dc.l Obj23		; $23 - (S1) Buzz Bomber/Newtron missile
		dc.l BlueBalls		; $24 - CPZ blue chemical droplets
		dc.l ObjNull		; $25
		dc.l ObjNull		; $26
		dc.l ObjNull		; $27 - Empty
		dc.l ObjNull		; $28 - Empty
		dc.l ObjNull		; $29
		dc.l ObjNull		; $2A
		dc.l Obj2B		; $2B - (S1) Chopper from GHZ
		dc.l Obj2C		; $2C - (S1) Jaws from LZ
		dc.l CPZGate		; $2D
		dc.l ObjNull		; $2E
		dc.l ObjNull		; $2F
		dc.l Obj30		; $30 - Scrap / Metallic Madness vertical door
		dc.l ObjNull		; $31
		dc.l CPZCap		; $32
		dc.l ObjNull		; $33
		dc.l ObjNull		; $34
		dc.l Obj35		; $35 - Composite invincibility stars
		dc.l ObjNull		; $36
		dc.l ObjNull		; $37
		dc.l Obj38		; $38 - Shield
		dc.l ObjNull		; $39
		dc.l ObjNull		; $3A
		dc.l Obj3B		; $3B - Rock and Emerald (GHZ, HPZ)
		dc.l Obj3C		; $3C - (S1) Breakable wall
		dc.l Obj3D		; $3D - (S1) GHZ boss
		dc.l PrisonCapsule		; $3E - Egg prison
		dc.l ObjNull		; $3F - Empty
		dc.l Wanderer		; $40 - Motobug / Anton / Yadrin
		dc.l ObjNull		; $41
		dc.l Newtron		; $42 - (S1) Newtron from GHZ
		dc.l ObjNull		; $43
		dc.l Obj44		; $44 - (S1) Breakable wall
		dc.l ObjNull		; $45
		dc.l ObjNull		; $46
		dc.l Obj47		; $47 - (S1) Bumper
		dc.l Obj48		; $48 - (S1) Eggman's wrecking ball
		dc.l Obj49		; $49 - Waterfall sound effect
		dc.l ObjNull		; $4A
		dc.l Obj4B		; $4B - Buzzer from EHZ
		dc.l Obj4C		; $4C - BBat from HPZ
		dc.l Obj4D		; $4D - Rhinobot from HPZ
		dc.l Obj4E		; $4E - Gator from HPZ
		dc.l Splats		; $4F - Bunny badnick from the Sonic 1 Prototype
		dc.l Obj50		; $50 - Seahorse/Aquis from HPZ
		dc.l Obj51		; $51 - Skyhorse from HPZ
		dc.l Piranha		; $52 - Piranha from HPZ
		dc.l Obj53		; $53 - Empty
		dc.l InvisibleHazard		; $54 - typed, dynamically sized invisible hurt region
		dc.l EHZBoss		; $55 - Sonic 2 final EHZ boss
		dc.l ObjNull		; $56 - Free: prototype EHZ boss part 2
		dc.l ObjNull		; $57 - Free: prototype EHZ boss part 3
		dc.l BossExplosion		; $58 - Sonic 2 final large boss explosion
		dc.l ObjNull		; $59
		dc.l ObjNull		; $5A
		dc.l ObjNull		; $5B
		dc.l ObjNull		; $5C
		dc.l CPZBoss		; $5D - Chemical Plant, Act 2
		dc.l Obj5E		; $5E - Seesaw from Hill Top Zone
		dc.l ObjNull		; $5F
		dc.l Caterkiller		; $60 - Caterkiller from MZ & SBZ
		dc.l Crabmeat		; $61 - Crabmeat from GHZ
		dc.l Basaran		; $62 - Basaran (Batbrain) from MZ
		dc.l Octus		; $63 - Octus from OOZ
		dc.l ObjNull		; $64
		dc.l ObjNull		; $65
		dc.l ObjNull		; $66
		dc.l ObjNull		; $67
		dc.l ObjNull		; $68
		dc.l ObjNull		; $69
		dc.l ObjNull		; $6A
		dc.l CPZSquare		; $6B
		dc.l ObjNull		; $6C
		dc.l ObjNull		; $6D
		dc.l ObjNull		; $6E
		dc.l ObjNull		; $6F
		dc.l ObjNull		; $70
		dc.l ObjNull		; $71
		dc.l ObjNull		; $72
		dc.l ObjNull		; $73
		dc.l ObjNull		; $74
		dc.l ObjNull		; $75
		dc.l ObjNull		; $76
		dc.l BossLabyrinth	; $77 - (S1) Labyrinth chase
		dc.l Obj78		; $78 - SLZ/CPZ/DEZ staircase
		dc.l Obj79		; $79 - Checkpoint
		dc.l SpecialStageEntry		; $7A
		dc.l GiantRing		; $7B - Bonus stage entry
		dc.l GiantRingFlash		; $7C
		dc.l Obj7D		; $7D - Hidden points at end of stage
ptr_Obj_Signpost:
		dc.l Signpost		; $7E - End of level signpost
		dc.l ObjNull		; $7F
		dc.l ObjNull		; $80 - Was originally Continue Screen Elements, but was completely stripped out
		dc.l ObjNull		; $81 - Was originally Continue Screen Sonic, but was completely stripped out
		dc.l ObjNull		; $82 - Was originally Eggman - Scrap Brain 2, but was completely stripped out
		dc.l ObjNull		; $83 - Was originally SBZ Eggman's Crumbling Floor, but was completely stripped out
		dc.l AutoSpin		; $84 - Rolling tunnel entrance
		dc.l ObjNull		; $85 - Was originally Boss - Final, but was completely stripped out
		dc.l ObjNull		; $86 - Was originally FZ Plasma Ball Launcher, but was completely stripped out
		dc.l ObjNull		; $87 - Was originally Ending Sequence Sonic, but was completely stripped out
		dc.l ObjNull		; $88 - Was originally Ending Sequence Emeralds, but was completely stripped out
		dc.l ObjNull		; $89 - Was originally Ending Sequence STH, but was completely stripped out
		dc.l ObjNull		; $8A
		dc.l ObjNull		; $8B - Was originally Try Again & End Eggman, but was completely stripped out
		dc.l ObjNull		; $8C - Was originally Try Again Emeralds, but was completely stripped out
		dc.l ObjNull		; $8D
		dc.l ObjNull		; $8E
		dc.l ObjNull		; $8F
		dc.l Credits		; $90 - "SONIC TEAM PRESENTS" screen and credits
		dc.l TitleSonicTails		; $91 - Sonic and Tails from the title screen
		dc.l TitleEmblem		; $92 - Sonic 2 Final title emblem upper rim
		dc.l PressStartButton		; $93 - Press Start Button
		dc.l TitleCards		; $94 - Level title card
		dc.l GotThrough		; $95 - End of level results screen
		dc.l BonusGotThrough		; $96 - Special Stage Results
		dc.l ChaosEmeralds		; $97 - SS Result Chaos Emeralds (These now belong to S2 special stages, so... To be changed)
		dc.l GameOver		; $98 - Game Over/Time Over text
		dc.l ObjNull		; $99
		dc.l ObjNull		; $9A
		dc.l ObjNull		; $9B
		dc.l ObjNull		; $9C
		dc.l ObjNull		; $9D
		dc.l ObjNull		; $9E
		dc.l ObjNull		; $9F
		dc.l SMZ_Junction		; $A0
		dc.l SMZ_RunningDisc		; $A1
		dc.l Conveyor		; $A2
		dc.l SMZ_SpinPlatform		; $A3
		dc.l SMZ_Saws		; $A4
		dc.l SMZ_ScrapStomp		; $A5
		dc.l SMZ_VanishPlatform		; $A6
		dc.l SMZ_Flamethrower		; $A7
		dc.l SMZ_Electro		; $A8
		dc.l SMZ_SpinConvey		; $A9
		dc.l SMZ_Girder		; $AA
		dc.l SMZ_Teleport		; $AB
		dc.l SMZ_Invisibarrier		; $AC
		dc.l SMZ_MovingBlock		; $AD
		dc.l Bomb		; $AE
		dc.l SMZ_Button		; $AF
		dc.l WheelCarrier		; $B0
		dc.l ObjNull		; $B1 - free (Anton merged into $40)
		dc.l PP_Mosqui		; $B2
		dc.l PP_PataBata		; $B3
		dc.l PP_TagaTaga		; $B4
		dc.l PP_Tamabboh		; $B5
		dc.l PP_TamabbohMissile		; $B6
		dc.l MM_Propeller		; $B7
		dc.l MMZ_MechaBu		; $B8
		dc.l TimeGenerator		; $B9
		dc.l MMZ_Dango		; $BA
		dc.l MMZ_TwinWalker		; $BB
		dc.l MMZ_Seesaw		; $BC
		dc.l MMZ_SpikeCrusher		; $BD
		dc.l MMZ_PohBee		; $BE
		dc.l MMZ_Laser		; $BF
		dc.l S1Fireball		; $C0 - standalone Sonic 1 fireball
		dc.l S1FireballSpawner		; $C1 - Sonic 1 fireball spawner
		dc.l Harpoon		; $C2 - Sonic 1 Labyrinth harpoon
		dc.l MMZ_Goal		; $C3 - approach marker before the signpost
		dc.l CPZBooster		; $C4
		dc.l CPZTube		; $C5
		dc.l CPZLever		; $C6
		dc.l CPZFloat		; $C7
		dc.l CPZExit		; $C8
		dc.l Spiny		; $C9
		dc.l SpinyWall		; $CA
		dc.l Grabber		; $CB
		dc.l ObjNull		; $CC
		dc.l ObjNull		; $CD
		dc.l ObjNull		; $CE
		dc.l ObjNull		; $CF
		dc.l ObjNull		; $D0
		dc.l ObjNull		; $D1
		dc.l ObjNull		; $D2
		dc.l ObjNull		; $D3
		dc.l ObjNull		; $D4
		dc.l ObjNull		; $D5
		dc.l ObjNull		; $D6
		dc.l ObjNull		; $D7
		dc.l ObjNull		; $D8
		dc.l HangingSurface		; $D9 - classic grip / configurable row of traversable handholds
		dc.l PullChain		; $DA - reversible hanging chain
		dc.l SwingingPtfm_ArtTerrain0		; $DB
		dc.l SwingingPtfm_ArtTerrain1		; $DC
		dc.l SwingingPtfm_ArtRail		; $DD
		dc.l SwingingPtfm_ArtBall		; $DE
		dc.l ObjNull		; $DF
		dc.l ObjNull		; $E0
		dc.l ObjNull		; $E1
		dc.l ObjNull		; $E2
		dc.l ObjNull		; $E3
		dc.l ObjNull		; $E4
		dc.l ObjNull		; $E5
		dc.l ObjNull		; $E6
		dc.l ObjNull		; $E7
		dc.l ObjNull		; $E8
		dc.l ObjNull		; $E9
		dc.l ObjNull		; $EA
		dc.l ObjNull		; $EB
		dc.l ObjNull		; $EC
		dc.l ObjNull		; $ED
		dc.l ObjNull		; $EE
		dc.l ObjNull		; $EF
		dc.l ObjNull		; $F0
		dc.l ObjNull		; $F1
		dc.l ObjNull		; $F2
		dc.l ObjNull		; $F3
		dc.l ObjNull		; $F4
		dc.l ObjNull		; $F5
		dc.l ObjNull		; $F6
		dc.l ObjNull		; $F7
		dc.l ObjNull		; $F8
		dc.l ObjNull		; $F9
		dc.l ObjNull		; $FA
		dc.l ObjNull		; $FB
		dc.l Explosion		; $FC - An explosion, giving off an animal and 100 points
		dc.l FieryExplosion		; $FD - Boss explosion
		dc.l GroundExplosion		; $FE - Ballhog bomb explosion
		dc.l Points		; $FF - "100 points" text

id_Signpost:	equ (ptr_Obj_Signpost-Obj_Index)/4

; ---------------------------------------------------------------------------
; Subroutine translating object speed to update object position
; This moves the object horizontally and vertically
; but does not apply gravity to it
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

SpeedToPos:
ObjectMove:
		movem.w	obVelX(a0),d0/d2			; load xy speed
		lsl.l	#8,d0					; shift velocity to line up with the middle 16 bits of the 32-bit position
		lsl.l	#8,d2					; shift velocity to line up with the middle 16 bits of the 32-bit position
		add.l	d0,obX(a0)				; add to x-axis position ; note this affects the subpixel position x_sub(a0) = 2+x_pos(a0)
		add.l	d2,obY(a0)				; add to y-axis position ; note this affects the subpixel position y_sub(a0) = 2+y_pos(a0)
		rts
; End of function ObjectMove

; =============== S U B R O U T I N E =======================================

ObjectMove_Parent:
		movem.w	obVelX(a1),d0/d2			; load xy speed
		lsl.l	#8,d0					; shift velocity to line up with the middle 16 bits of the 32-bit position
		lsl.l	#8,d2					; shift velocity to line up with the middle 16 bits of the 32-bit position
		add.l	d0,obX(a1)				; add to x-axis position ; note this affects the subpixel position x_sub(a0) = 2+obX(a0)
		add.l	d2,obY(a1)				; add to y-axis position ; note this affects the subpixel position y_sub(a0) = 2+obY(a0)
		rts
; End of function ObjectMove_Parent

; =============== S U B R O U T I N E =======================================

ObjectMove_Reserved:
		movem.w	obVelX(a0),d0/d2			; load xy speed
		lsl.l	#8,d0					; shift velocity to line up with the middle 16 bits of the 32-bit position
		lsl.l	#8,d2					; shift velocity to line up with the middle 16 bits of the 32-bit position
		add.l	d0,objoff_34(a0)			; add to x-axis position ; note this affects the subpixel position x_sub(a0) = 2+obX(a0)
		add.l	d2,objoff_38(a0)			; add to y-axis position ; note this affects the subpixel position y_sub(a0) = 2+obY(a0)
		rts
; End of function ObjectMove_Reserved

; =============== S U B R O U T I N E =======================================
; BossMove:
ObjectMove_Reserved2:
		movem.w	obVelX(a0),d0/d2			; load xy speed
		lsl.l	#8,d0					; shift velocity to line up with the middle 16 bits of the 32-bit position
		lsl.l	#8,d2					; shift velocity to line up with the middle 16 bits of the 32-bit position
		add.l	d0,objoff_34(a0)			; add to x-axis position ; note this affects the subpixel position x_sub(a0) = 2+obX(a0)
		add.l	d2,objoff_3C(a0)			; add to y-axis position ; note this affects the subpixel position y_sub(a0) = 2+obY(a0)
		rts
; End of function ObjectMove_Reserved2

; ---------------------------------------------------------------------------
; Subroutine to make an object move and fall downward increasingly fast
; This moves the object horizontally and vertically
; and also applies gravity to its speed
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

ObjectFall:
ObjectMoveAndFall:
		movem.w	obVelX(a0),d0/d2			; load xy speed
		lsl.l	#8,d0					; shift velocity to line up with the middle 16 bits of the 32-bit position
		lsl.l	#8,d2					; shift velocity to line up with the middle 16 bits of the 32-bit position
		add.l	d0,obX(a0)				; add to x-axis position ; note this affects the subpixel position x_sub(a0) = 2+x_pos(a0)
		add.l	d2,obY(a0)				; add to y-axis position ; note this affects the subpixel position y_sub(a0) = 2+y_pos(a0)
		addi.w	#Player_AirGravity,obVelY(a0)				; increase vertical speed (apply gravity)
		rts
; End of function ObjectMoveAndFall

; =============== S U B R O U T I N E =======================================

ObjectMoveAndFall_LightGravity:
		moveq	#$20,d1

ObjectMoveAndFall_CustomGravity:
		movem.w	obVelX(a0),d0/d2			; load xy speed
		lsl.l	#8,d0					; shift velocity to line up with the middle 16 bits of the 32-bit position
		lsl.l	#8,d2					; shift velocity to line up with the middle 16 bits of the 32-bit position
		add.l	d0,obX(a0)				; add to x-axis position ; note this affects the subpixel position x_sub(a0) = 2+obX(a0)
		add.l	d2,obY(a0)				; add to y-axis position ; note this affects the subpixel position y_sub(a0) = 2+obY(a0)
		add.w	d1,obVelY(a0)				; increase vertical speed (apply gravity)
		rts
; End of function ObjectMoveAndFall_LightGravity

; =============== S U B R O U T I N E =======================================

ObjectMoveAndFall_Parent:
		moveq	#$38,d1

ObjectMoveAndFall_Parent_CustomGravity:
		movem.w	obVelX(a1),d0/d2				; load xy speed
		lsl.l	#8,d0					; shift velocity to line up with the middle 16 bits of the 32-bit position
		lsl.l	#8,d2					; shift velocity to line up with the middle 16 bits of the 32-bit position
		add.l	d0,obX(a1)				; add to x-axis position ; note this affects the subpixel position x_sub(a0) = 2+obX(a0)
		add.l	d2,obY(a1)				; add to y-axis position ; note this affects the subpixel position y_sub(a0) = 2+obY(a0)
		add.w	d1,obVelY(a1)				; increase vertical speed (apply gravity)
		rts
; End of function ObjectMoveAndFall_Parent

; =============== S U B R O U T I N E =======================================

ObjectMoveAndFall_Reserved:
		movem.w	obVelX(a0),d0/d2				; load xy speed
		lsl.l	#8,d0					; shift velocity to line up with the middle 16 bits of the 32-bit position
		lsl.l	#8,d2					; shift velocity to line up with the middle 16 bits of the 32-bit position
		add.l	d0,objoff_34(a0)			; add to x-axis position ; note this affects the subpixel position x_sub(a0) = 2+obX(a0)
		add.l	d2,objoff_38(a0)			; add to y-axis position ; note this affects the subpixel position y_sub(a0) = 2+obY(a0)
		addi.w	#Player_AirGravity,obVelY(a0)				; increase vertical speed (apply gravity)
		rts
; End of function ObjectMoveAndFall_Reserved

; ---------------------------------------------------------------------------
; Subroutine to display a sprite/object, when a0 is the object RAM
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||


DisplaySprite:
		lea	(v_spritequeue).w,a1
		adda.w	obPriority(a0),a1
		move.w	(a1),d0
		addq.b	#2,d0
		bmi.s	.return
		move.w	d0,(a1)
		move.w	a0,(a1,d0.w)
.return:	rts
; End of function DisplaySprite

; ---------------------------------------------------------------------------
; Subroutine to display a sprite/object, when a1 is the object RAM
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; DisplayA1Sprite:
DisplaySprite2:
		lea	(v_spritequeue).w,a2
		adda.w	obPriority(a1),a2
		move.w	(a2),d0
		addq.b	#2,d0
		bmi.s	.return
		move.w	d0,(a2)
		move.w	a1,(a2,d0.w)
.return:	rts
; End of function DisplaySprite2

; ---------------------------------------------------------------------------
; Subroutine to display a sprite/object, when a0 is the object RAM
; and d0 is already (priority/2)&$380
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; DisplaySprite_Param:
DisplaySprite3:
		lea	(v_spritequeue).w,a1
		adda.w	d0,a1
		move.w	(a1),d0
		addq.b	#2,d0
		bmi.s	.return
		move.w	d0,(a1)
		move.w	a0,(a1,d0.w)
.return:	rts
; End of function DisplaySprite3

Draw_Sprite:
		lea	(v_spritequeue).w,a1
		adda.w	obPriority(a0),a1
-		cmpi.w	#$7E,(a1)
		bhs.s	+
		addq.w	#2,(a1)
		adda.w	(a1),a1
		move.w	a0,(a1)
.return:	rts
; ---------------------------------------------------------------------------
+
		cmpa.w	#v_spritequeue+($80*7),a1
		beq.s	.return
		adda.w	#$80,a1
		bra.s	-
; End of function Draw_Sprite
; ===========================================================================
; ---------------------------------------------------------------------------
; Routines to mark an enemy/monitor/ring/platform as destroyed
; a0 = the object
; ---------------------------------------------------------------------------
RememberState:
MarkObjGone:
		out_of_range.s	.check_spawn
		bra.w	DisplaySprite
.check_spawn:
		bsr.w	Object_CheckSpawnXRange
		bhi.w	UnloadObject
		bra.w	DisplaySprite
; ---------------------------------------------------------------------------
; does nothing instead of calling DisplaySprite in the case of no deletion
; a0 = the object
MarkObjGone2:
		out_of_range.s	.check_spawn
		rts
.check_spawn:
		bsr.w	Object_CheckSpawnXRange
		bhi.w	UnloadObject
		rts
; ---------------------------------------------------------------------------
; Special case where the x-coordinate is pre-fed by the object itself
; d0 = the object
MarkObjGone3:
		out_of_range3.s	MarkObjGone.check_spawn
		bra.w	DisplaySprite
; ---------------------------------------------------------------------------

; Moving objects retain their original loading window. CD owns the placement
; data; query its X only after the object's own X lifetime check has failed.
Object_CheckSpawnXRange:
		movem.l	d0-d1/a1,-(sp)
		move.w	respawn_addr(a0),d1
		beq.s	.dynamic
		move.w	d1,d0
		jsr	(Object_PlacementX).l
		andi.w	#Object_Load_CoarseMask,d0
		sub.w	(Camera_X_pos_coarse_back).w,d0
		cmpi.w	#128+320+192,d0
		movem.l	(sp)+,d0-d1/a1
		rts
.dynamic:
		cmpi.w	#128+320+192,d0
		movem.l	(sp)+,d0-d1/a1
		rts

; Dynamic helpers have handle zero; CD guards it before touching placement state.
UnloadObject:
loc_CEB0:
		move.w	respawn_addr(a0),d0
		beq.s	DeleteObject
		jsr	(Object_RespawnRelease).l

; ---------------------------------------------------------------------------
; Subroutine to delete an object
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

ObjNull:	; The anti-life equation
DeleteObject:
		movea.l	a0,a1
; sub_CF3C:
DeleteObject2:
		moveq	#0,d1
		moveq	#bytesToLcnt(object_size),d0	; we want to clear up to the next object
		; delete the object by setting all of its bytes to 0
-		move.l	d1,(a1)+
		dbf	d0,-
	if object_size&2
		move.w	d1,(a1)+			; clear the final word of a non-longword-sized SST
	endif
		rts
; End of function DeleteObject

; Composite owners can retire a child after its independent or parent-driven
; display call. Remove all queued headers inside that SST before freeing it.
; Cold cleanup path only; normal DeleteObject and the renderer stay unchanged.
DeleteQueuedTier macro tieraddr
		move.w	(tieraddr).w,d3
		beq.s	.empty
		lea	(tieraddr+2).w,a3
		movea.l	a3,a4
		lsr.w	#1,d3
		subq.w	#1,d3
.entry:
		move.w	(a3)+,d0
		sub.w	d2,d0
		cmpi.w	#object_size,d0
		blo.s	.skip
		add.w	d2,d0			; restore the original word without rereading RAM
		move.w	d0,(a4)+
.skip:
		dbf	d3,.entry
		move.w	a4,d0
		subi.w	#((tieraddr+2)&$FFFF),d0
		move.w	d0,(tieraddr).w
.empty:
		endm

DeleteQueuedObject:
		movea.l	a0,a1
DeleteQueuedObject2:
		movem.l	d2-d3/a3-a4,-(sp)
		move.w	a1,d2
		; Eight fixed priority tiers. Empty tiers need only a load and branch.
		; Keep the variable-length entry loop; no tier counter or pointer update.
	if v_spritequeue_end-v_spritequeue<>$400
		fatal "DeleteQueuedObject expects eight $80-byte priority tiers"
	endif
		DeleteQueuedTier v_spritequeue+$000
		DeleteQueuedTier v_spritequeue+$080
		DeleteQueuedTier v_spritequeue+$100
		DeleteQueuedTier v_spritequeue+$180
		DeleteQueuedTier v_spritequeue+$200
		DeleteQueuedTier v_spritequeue+$280
		DeleteQueuedTier v_spritequeue+$300
		DeleteQueuedTier v_spritequeue+$380
		movem.l	(sp)+,d2-d3/a3-a4
		bra.w	DeleteObject2

; ---------------------------------------------------------------------------
; Subroutine to animate a sprite using an animation script
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||


AnimateSprite:
		moveq	#0,d0
		move.b	obAnim(a0),d0			; move animation number to d0
		cmp.b	obPrevAni(a0),d0		; is animation set to change?
		beq.s	Anim_Run			; if not, branch

		move.b	d0,obPrevAni(a0)		; set previous animation to current one
		clr.b	obAniFrame(a0)			; reset animation
		clr.b	obTimeFrame(a0)			; reset frame duration
; loc_CF64:
Anim_Run:
		subq.b	#1,obTimeFrame(a0)		; subtract 1 from frame duration
		bpl.s	Anim_Wait			; if time remains, branch
		add.w	d0,d0
		adda.w	(a1,d0.w),a1			; calculate address of appropriate animation script
		move.b	(a1),obTimeFrame(a0)		; load frame duration
		moveq	#0,d1
		move.b	obAniFrame(a0),d1		; load current frame number
		move.b	1(a1,d1.w),d0			; read sprite number from script
		cmpi.b	#afRoutine,d0			; $FC-$FF are animation commands
		bhs.s	Anim_End_FF
; loc_CF80:
Anim_Next:
		move.b	d0,d1				; move animation number to current frame number
		andi.w	#$1F,d0
		move.w	d0,obFrame(a0)			; load sprite number
		move.b	obStatus(a0),d0			; match the orientation dictated by the object
		rol.b	#3,d1				; with the orientation used by the object engine
		eor.b	d0,d1
		andi.b	#3,d1
		andi.b	#$FC,obRender(a0)
		or.b	d1,obRender(a0)
		addq.b	#1,obAniFrame(a0)		; next frame number
; locret_CFA4:
Anim_Wait:
		rts
; ===========================================================================
; loc_CFA6:
Anim_End_FF:
		addq.b	#1,d0				; is the end flag = $FF ?
		bne.s	Anim_End_FE			; if not, branch
		clr.b	obAniFrame(a0)			; restart the animation
		move.b	1(a1),d0			; read sprite number
		bra.s	Anim_Next
; ===========================================================================
; loc_CFB6:
Anim_End_FE:
		addq.b	#1,d0				; is the end flag = $FE ?
		bne.s	Anim_End_FD			; if not, branch
		move.b	2(a1,d1.w),d0			; read the next byte in the script
		sub.b	d0,obAniFrame(a0)		; jump back d0 bytes in the script
		sub.b	d0,d1
		move.b	1(a1,d1.w),d0			; read sprite number
		bra.s	Anim_Next
; ===========================================================================
; loc_CFCA:
Anim_End_FD:
		addq.b	#1,d0				; is the end flag = $FD ?
		bne.s	Anim_End_FC			; if not, branch
		move.b	2(a1,d1.w),obAnim(a0)		; read next byte, run that animation
		rts
; ===========================================================================
; loc_CFD6:
Anim_End_FC:
		addq.b	#2,obRoutine(a0)		; advance the object's main routine
		rts
; End of function AnimateSprite

; ===========================================================================
; ---------------------------------------------------------------------------
; =============== S U B R O U T I N E =======================================


; Keep the entire renderer and all its PC-relative tables together in RAM.
; The ROM image is copied on every cold/warm GameProgram initialization.
Init_Renderer:
		lea	(Render_Sprites_ROM_Start).l,a0
		lea	(Render_Sprites_RAM_Start&$FFFFFF).l,a1
		move.w	#(Render_Sprites_ROM_End-Render_Sprites_ROM_Start)/2-1,d0
.copy:
		move.w	(a0)+,(a1)+
		dbf	d0,.copy
		rts

; Install one six-byte instruction template for the actual player's form.
; Disabled forms receive an absolute JMP that skips the complete offset path.
; Only called after successful initialization/size changes, never per frame.
; Preserve registers; non-player uses of the profile routines are ignored.
Render_SetSlideProfile:
		movem.l	a1-a2,-(sp)
		lea	(Render_Sprites_Player1Slide).l,a1
		cmpa.w	#v_player,a0
		beq.s	.select
		cmpa.w	#v_player2,a0
		bne.s	.return
		lea	(Render_Sprites_Player2Slide).l,a1
.select:
		lea	Render_SlideProfile_None(pc),a2
		cmpi.l	#Map_Sonic,obMap(a0)
		bne.s	.mini_sonic
		lea	Render_SlideProfile_Sonic(pc),a2
		bra.s	.copy
.mini_sonic:
		cmpi.l	#Map_MiniSonic,obMap(a0)
		bne.s	.tails
		lea	Render_SlideProfile_MiniSonic(pc),a2
		bra.s	.copy
.tails:
		cmpi.l	#Map_Tails,obMap(a0)
		bne.s	.mini_tails
		lea	Render_SlideProfile_Tails(pc),a2
		bra.s	.copy
.mini_tails:
		cmpi.l	#Map_MiniTails,obMap(a0)
		bne.s	.copy
		lea	Render_SlideProfile_MiniTails(pc),a2
.copy:
		move.l	(a2)+,(a1)+
		move.w	(a2),(a1)
.return:
		movem.l	(sp)+,a1-a2
		rts

; Scene clears retire both player specializations (title/stage reuse object RAM slots).
Render_ResetSlideProfiles:
		move.l	(Render_SlideProfile_None).l,(Render_Sprites_Player1Slide).l
		move.w	(Render_SlideProfile_None+4).l,(Render_Sprites_Player1Slide+4).l
		move.l	(Render_SlideProfile_None).l,(Render_Sprites_Player2Slide).l
		move.w	(Render_SlideProfile_None+4).l,(Render_Sprites_Player2Slide+4).l
		rts

; Executable instruction templates, copied as data; offsets are render-only.
Render_SlideProfile_None:
		jmp	(Render_Sprites_Visible).l	; exact six-byte bypass
Render_SlideProfile_Sonic:
		moveq	#-4,d2
		moveq	#4,d3
		moveq	#$4E,d4
Render_SlideProfile_MiniSonic:
		moveq	#0,d2
		moveq	#4,d3
		moveq	#$4E,d4
Render_SlideProfile_Tails:
		moveq	#0,d2
		moveq	#8,d3
		moveq	#$48,d4
Render_SlideProfile_MiniTails:
		moveq	#0,d2
		moveq	#3,d3
		moveq	#$48,d4

Render_Sprites_ROM_Start:
		phase	Render_Sprites_RAM_Start&$FFFFFF
		include	"_inc/Render Sprites.asm"
		dephase
Render_Sprites_ROM_End:
		if (Render_Sprites_ROM_End-Render_Sprites_ROM_Start)>(Render_Sprites_RAM_End-Render_Sprites_RAM_Start)
		fatal "RAM sprite renderer exceeds its reserved capacity."
		endif

; ---------------------------------------------------------------------------
		include	"objects/S1/sub ChkObjectVisible.asm"
; ============================================================================
; ----------------------------------------------------------------------------
; Pseudo-object that manages where rings are placed onscreen
; as you move through the level, and otherwise updates them.
; ----------------------------------------------------------------------------

; RingPosLoad:
RingsManager:
		moveq	#0,d0
		move.b	(Rings_manager_routine).w,d0
		move.w	RingsManager_States(pc,d0.w),d0
		jmp	RingsManager_States(pc,d0.w)
; End of function RingsManager

; ===========================================================================
; RPL_Index:
RingsManager_States:
		dc.w RingsManager_Init-RingsManager_States
		dc.w RingsManager_Main-RingsManager_States
; ===========================================================================
; RPL_Main:
RingsManager_Init:
		addq.b	#2,(Rings_manager_routine).w	; => RingsManager_Main
		bsr.w	RingsManager_Setup		; perform initial setup
		jsr	(TimeWarp_RestoreRings).l
		lea	(Ring_Positions).w,a1
		move.w	(Camera_RAM).w,d4
		subq.w	#8,d4
		bhi.s	loc_D896
		moveq	#1,d4				; no negative values allowed
		bra.s	loc_D896
; ---------------------------------------------------------------------------

loc_D892:
		lea	6(a1),a1			; load next ring

loc_D896:
		cmp.w	2(a1),d4			; is the X pos of the ring < camera X pos?
		bhi.s	loc_D892			; if it is, check next ring
		move.w	a1,(Ring_start_addr).w		; set start addresses
		move.w	a1,(Ring_start_addr_P2).w
		addi.w	#$150,d4			; advance by a screen
		bra.s	loc_D8AE
; ---------------------------------------------------------------------------

loc_D8AA:
		lea	6(a1),a1			; load next ring

loc_D8AE:
		cmp.w	2(a1),d4			; is the X pos of the ring < camera X + 336?
		bhi.s	loc_D8AA			; if it is, check next ring
		move.w	a1,(Ring_end_addr).w		; set end addresses
		move.w	a1,(Ring_end_addr_P2).w
		move.b	#1,(Level_started_flag).w
		rts
; ===========================================================================
; RPL_Next:
RingsManager_Main:
		jsr	(MCD_BeginRingJob).l

		; update ring start and end addresses
		movea.w	(Ring_start_addr).w,a1
		move.w	(Camera_RAM).w,d4
		subq.w	#8,d4
		bhi.s	loc_D906
		moveq	#1,d4
		bra.s	loc_D906
; ---------------------------------------------------------------------------

loc_D902:
		lea	6(a1),a1

loc_D906:
		cmp.w	2(a1),d4
		bhi.s	loc_D902
		bra.s	loc_D910
; ---------------------------------------------------------------------------

loc_D90E:
		subq.w	#6,a1

loc_D910:
		cmp.w	-4(a1),d4
		bls.s	loc_D90E
		move.w	a1,(Ring_start_addr).w		; update start address

		movea.w	(Ring_end_addr).w,a2
		addi.w	#$150,d4
		bra.s	loc_D928
; ---------------------------------------------------------------------------

loc_D924:
		lea	6(a2),a2

loc_D928:
		cmp.w	2(a2),d4
		bhi.s	loc_D924
		bra.s	loc_D932
; ---------------------------------------------------------------------------

loc_D930:
		subq.w	#6,a2

loc_D932:
		cmp.w	-4(a2),d4
		bls.s	loc_D930
		move.w	a2,(Ring_end_addr).w		; update end address
		move.w	a1,(Ring_start_addr_P2).w	; otherwise, copy over P1 addresses
		move.w	a2,(Ring_end_addr_P2).w
		rts
; ---------------------------------------------------------------------------
; Subroutine to handle ring collision
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; sub_D998:
Touch_Rings:
		movea.w	(Ring_start_addr).w,a1
		movea.w	(Ring_end_addr).w,a2
		cmpa.w	#v_player,a0
		beq.s	+
		movea.w	(Ring_start_addr_P2).w,a1
		movea.w	(Ring_end_addr_P2).w,a2
+
		cmpa.l	a1,a2
		beq.w	locret_DA36
		cmpi.b	#90,flashtime(a0)
		bhs.w	locret_DA36
	if FixBugs
		jsr	(Player_TouchBounds).l
	else
		cmpi.b	#Player_MiniHeight,default_y_radius(a0)
		beq.s	.mini_bounds
		move.w	obX(a0),d2
		move.w	obY(a0),d3
		subq.w	#8,d2
		moveq	#0,d5
		move.b	obHeight(a0),d5
		subq.b	#3,d5
		sub.w	d5,d3
		cmpi.b	#CharacterID_Tails,character_id(a0)
		bne.s	.sonic_old_frame
		cmpi.w	#$6A,obFrame(a0)	; previous Tails frame $39
		bra.s	.check_old_frame
.sonic_old_frame:
		cmpi.w	#$39,obFrame(a0)
.check_old_frame:
		bne.s	.old_bounds
		addi.w	#$C,d3
		moveq	#$A,d5
.old_bounds:
		move.w	#$10,d4
		add.w	d5,d5
		bra.s	.touch_bounds
.mini_bounds:
		jsr	(Player_TouchBounds).l
.touch_bounds:
	endif
		btst	#obStatusSecondary_hasLightningShield,obStatusSecondary(a0)
		beq.s	.bounds_ready
		btst	#obStatusSecondary_hasShield,obStatusSecondary(a0)
		beq.s	.bounds_ready
		move.w	obX(a0),d2
		subi.w	#$40,d2
		move.w	obY(a0),d3
		subi.w	#$40,d3
		move.w	#$80,d4
		move.w	d4,d5
.bounds_ready:
		move.w	#6,d1
		move.w	#12,d6

loc_D9EE:
		tst.w	(a1)
		bne.w	loc_DA2C
		move.w	2(a1),d0
		sub.w	d1,d0
		sub.w	d2,d0
		bhs.s	loc_DA06
		add.w	d6,d0
		blo.s	loc_DA0C
		bra.w	loc_DA2C
; ---------------------------------------------------------------------------

loc_DA06:
		cmp.w	d4,d0
		bhi.w	loc_DA2C

loc_DA0C:
		move.w	4(a1),d0
		andi.w	#(~RingPath_Mask)&$FFFF,d0
		sub.w	d1,d0
		sub.w	d3,d0
		bhs.s	loc_DA1E
		add.w	d6,d0
		blo.s	loc_DA24
		bra.w	loc_DA2C
; ---------------------------------------------------------------------------

loc_DA1E:
		cmp.w	d5,d0
		bhi.w	loc_DA2C

loc_DA24:
		move.w	4(a1),d0
		andi.w	#RingPath_Mask,d0
		beq.s	.collect
		move.b	obTopSolidBit(a0),d0
		btst	#15,d0
		beq.s	.primary
		cmpi.b	#$E,d0
		bne.w	loc_DA2C
		bra.s	.collect
.primary:
		cmpi.b	#$C,d0
		bne.w	loc_DA2C
.collect:
		btst	#obStatusSecondary_hasLightningShield,obStatusSecondary(a0)
		beq.s	.collect_now
		btst	#obStatusSecondary_hasShield,obStatusSecondary(a0)
		beq.s	.collect_now
		movem.l	d1-d6/a1-a2,-(sp)
		movea.l	a1,a3
		jsr	(FindFreeObj).l
		bne.s	.no_slot
		move.l	#AttractedRing,code(a1)
		move.w	2(a3),obX(a1)
		move.w	4(a3),d0
		move.w	d0,d1
		andi.w	#(~RingPath_Mask)&$FFFF,d0
		move.w	d0,obY(a1)
		clr.w	obSubtype(a1)
		andi.w	#RingPath_Mask,d1
		beq.s	.path_ready
		move.w	#Object_FilterPath,obSubtype(a1)
		tst.w	d1
		bpl.s	.path_ready
		ori.w	#Object_SecondaryPath,obSubtype(a1)
.path_ready:
		move.w	a0,obParent(a1)
		move.w	a3,attracted_ring_record(a1)
		move.w	#RingStatus_Attracted,(a3) ; reserve before either actor checks again
		movem.l	(sp)+,d1-d6/a1-a2
		bra.s	loc_DA2C
.no_slot:
		movem.l	(sp)+,d1-d6/a1-a2 ; S3&K fallback: award directly when the pool is full
.collect_now:
		move.w	#$601,(a1)
		jsr	(MCD_RecordRingCollection).l
		jsr	(CollectRing).l

loc_DA2C:
		lea	6(a1),a1
		cmpa.l	a1,a2
		bne.w	loc_D9EE

locret_DA36:
		rts
; End of function Touch_Rings


; =============== S U B R O U T I N E =======================================


; ---------------------------------------------------------------------------
; Subroutine to perform initial rings manager setup
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; RingsManager2:
RingsManager_Setup:
		jsr	(MCD_ResetRingAnimations).l
		clearRAM Ring_Positions, Ring_Positions_End
		moveq	#0,d0
		move.w	(Current_ZoneAndAct).w,d0
		ror.b	#2,d0			; Pack the act below the zone.
		lsr.w	#4,d0			; Four timezones per act.
		add.b	(Current_Timezone).w,d0
		add.w	d0,d0			; Word offsets.
		lea	(RingPos_Index).l,a1
		move.w	(a1,d0.w),d0
		lea	(a1,d0.w),a1
		lea	(Ring_Positions+6).w,a2
		bra.s	RingsMgr_NextEntry

; Single: X/Y longword. Group: prefix word, then the same X/Y longword.
; Path bits in Y are already in their RAM positions. Status was cleared above.
RingsMgr_Single:
		addq.w	#2,a2
		move.l	d2,(a2)+
RingsMgr_NextEntry:
		move.l	(a1)+,d2
		bpl.s	RingsMgr_Single
		swap	d2				; group X in upper word, prefix in lower word
		move.w	d2,d0
		cmpi.w	#RingLayout_End,d0
		beq.s	RingsMgr_SortRings
		move.w	(a1)+,d2			; replace prefix with tagged Y
		moveq	#$18,d1				; vertical Y step
		andi.w	#RingLayout_Vertical|RingLayout_CountMask,d0
		bclr	#RingLayout_VerticalBit,d0	; leave the DBF count
		bne.s	RingsMgr_Group
		swap	d1				; horizontal X step
RingsMgr_Group:
		addq.w	#2,a2
		move.l	d2,(a2)+
		add.l	d1,d2
		dbf	d0,RingsMgr_Group
		bra.s	RingsMgr_NextEntry

RingsMgr_SortRings:
		moveq	#-1,d0
		move.l	d0,(a2)			; end status and X
		lea	(Ring_Positions+8).w,a1	; first actual X
		bra.s	.next

; Stable insertion sort of X/Y only. The zero X of the leading sentinel
; bounds the backwards search; the negative end X bounds the forward scan.
; All status words were cleared before expansion and are never moved.
.advance:
		addq.w	#6,a1
.next:
		move.w	(a1),d0
		bmi.s	.done
		cmp.w	-6(a1),d0
		bhs.s	.advance		; sorted prefix: no writes, equal X stays in order
		move.l	(a1),d1			; retain X and tagged Y together
		movea.l	a1,a2
.shift:
		move.l	-6(a2),(a2)
		subq.w	#6,a2
		cmp.w	-6(a2),d0
		blo.s	.shift
		move.l	d1,(a2)
		bra.s	.advance
.done:
		rts
; End of function RingsManager_Setup

; ---------------------------------------------------------------------------

; ===========================================================================
		include	"_inc/Objects Manager.asm"

; ===========================================================================
; ---------------------------------------------------------------------------
; Single object loading subroutine
; Find an empty object array
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; loc_E182: SingleObjectLoad:
AllocateObject:

FindFreeObj:
		lea	(v_lvlobjspace).w,a1		; a1=object
		move.w	#(v_lvlobjend-v_lvlobjspace)/object_size-1,d0	; search to end of table

; Continue an allocation scan with a1 at the current slot and the saved
; DBF count in d0.w. A filled slot is skipped on the next search.
.loop:
		tst.l	code(a1)			; is object RAM slot empty?
		beq.s	.return				; if yes, branch
		lea	object_size(a1),a1		; load obj address ; goto next object RAM slot
		dbf	d0,.loop			; repeat until end
.return:	rts
; End of function FindFreeObj

; ===========================================================================
; ---------------------------------------------------------------------------
; Single object loading subroutine
; Find an empty object array AFTER the current one in the table
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; loc_E198: S1SingleObjectLoad2:
AllocateObjectAfterCurrent:
FindNextFreeObj:
		movea.l	a0,a1
		move.w	#v_lvlobjend,d0
		sub.w	a0,d0				; subtract current object location
		lsr.w	#object_size_bits,d0		; select a lookup bucket, independent of SST size
		move.b	.lookup(pc,d0.w),d0		; load the right number of objects from table
		bmi.s	FindFreeObj.return		; if negative, we have failed!

.loop:
		tst.l	code(a1)			; is object RAM slot empty?
		beq.s	FindFreeObj.return		; if yes, branch
		lea	object_size(a1),a1		; load obj address ; goto next object RAM slot
		dbf	d0,.loop			; repeat until end
		rts
; End of function FindNextFreeObj
; ===========================================================================
.lookup:
.a	set	v_lvlobjspace
.b	set	v_lvlobjend
.c	set	.b			; begin from bottom of array and decrease backwards
	rept	(.b-.a)/(1<<object_size_bits)+1	; include the first slot's bucket, even on an exact boundary
.c	set	.c-(1<<object_size_bits)	; upper edge of the previous lookup bucket
	dc.b	(.b-.c-1)/object_size-1	; remaining slots in this bucket, minus the DBF adjustment
	endm
.lookup_end:
	even
; ===========================================================================
		include	"objects/Common/14 Springs.asm"
		include	"objects/0C Tilting platform.asm"
		include	"objects/0D Labyrinth Flapdoor.asm"
		include	"objects/S1/C2 LZ Harpoon.asm"
		include	"objects/DA Pull Chain.asm"
		include	"objects/S1/44 GHZ Edge Walls.asm"
		include	"_inc/Object Collision.asm"
		include	"objects/Common/01 Sonic.asm"
		include	"objects/Common/02 Tails.asm"
		include	"_inc/Player Size.asm"
		include	"objects/Common/03 Tails' Tails.asm"
		include	"objects/09 Water Surface.asm"
		include	"objects/06 Water Splash.asm"
		include	"_inc/Dynamic Sprite Art.asm"
		include	"objects/05 Spindash Dust.asm"
		include	"objects/08 Bubbles.asm"
		include	"objects/07 Drowning Countdown.asm"
; ===========================================================================
KillCharacter:
		jmp	(KillSonic).l
; ===========================================================================

; ---------------------------------------------------------------------------
		include	"objects/0B Twisting Pathway.asm"
		include	"objects/0F & 10 Rings.asm"
		include	"objects/11 Goddess Ring Spill.asm"

; =============== S U B R O U T I N E =======================================


ResumeMusic:
		cmpi.w	#12,(v_air).w
		bhi.s	loc_12310
		jsr	(GetLevelMusic).l

loc_122F6:
		move.b	(v_player+obStatusSecondary).w,d1
		or.b	(v_player2+obStatusSecondary).w,d1
		btst	#obStatusSecondary_isInvincible,d1
		beq.s	loc_12300
		move.w	#MusID_Invincible,d0

loc_12300:
		tst.b	(f_lockscreen).w
		beq.s	loc_1230A
		move.w	#MusID_Boss,d0

loc_1230A:
		jsr	(Music_QueueAir).l

loc_12310:
		move.w	#30,(v_air).w
		clr.b	(v_sonicbubbles+objoff_36).w
		rts
; End of function ResumeMusic

; ---------------------------------------------------------------------------
		include	"objects/35 Invincibility Stars.asm"
		include	"objects/38 Shield.asm"

; =============== S U B R O U T I N E =======================================

		include "_inc/Mega CD Terrain Jobs.asm"


		include	"objects/S1/5E See-Saw.asm"

; Moving terrain and hazards use these shared actor and collision routines.
		include	"objects/Scrap Madness/A1 Running Disc.asm"
		include	"objects/A2 Conveyor Belt.asm"
		include	"objects/Scrap Madness/A3 Spinning Platforms.asm"
		include	"objects/Common/Platform Groups.asm"
		include	"objects/Common/1B Collapsing Floors.asm"
		include	"objects/Metallic Madness/Seesaw.asm"
		include	"objects/Metallic Madness/Spike Crusher.asm"
		include	"objects/Metallic Madness/Size Laser.asm"
		include	"objects/Scrap Madness/A4 Saws.asm"
		include	"objects/Scrap Madness/A5 Stomper.asm"
		include	"objects/Common/A6 Vanishing Platforms.asm"
		include	"objects/Scrap Madness/A7 Flamethrower.asm"
		include	"objects/Scrap Madness/A8 Electrocuter.asm"
		include	"objects/Scrap Madness/A9 Spin Conveyor.asm"
		include	"objects/Scrap Madness/AA Girder.asm"
		include	"objects/Common/54 & AC Invisible Blocks.asm"
		include	"objects/Scrap Madness/AD Moving Blocks.asm"
		include	"objects/Scrap Madness/A0 Junction.asm"
		include	"_inc/Automatic Paths.asm"
		include	"objects/Scrap Madness/AB Teleporter.asm"
		include	"objects/Common/AF Button.asm"
		include	"objects/B0 Wheel Carrier.asm"
		include	"objects/B7 MM Propeller.asm"

		include	"objects/S1/1F LZ Conveyor.asm"
		include	"objects/47 Bumper.asm"
		include	"objects/79 Lamppost.asm"
		include	"objects/S1/7D Hidden Bonuses.asm"
		include	"objects/7E Signpost.asm"
		include "objects/Mecha Sonic.asm"
		include "objects/S1/Scrap Madness Exit.asm"
		include	"objects/49 EHZ Waterfalls.asm"
		include	"objects/Enemies/4D Rhinobot.asm"
		include	"objects/Enemies/4F Splats.asm"
		include	"objects/Enemies/52 Piranha.asm"
		include	"objects/Empty Slots/53.asm"
		include	"objects/Enemies/50 & 51 Aquis and Skyhorse.asm"
		include	"objects/Enemies/4C BBat.asm"
		include	"objects/Enemies/4E Gator.asm"
		include "objects/55 EHZ Boss.asm"
; ===========================================================================
		include	"objects/90 Credits.asm"
		include	"objects/Common/Boss Children.asm"
		include "objects/S1/3D Boss - Green Hill.asm"
		include "objects/S1/48 Eggman's Swinging Ball.asm"
		include	"objects/S1/77 Boss - Labyrinth.asm"
		include	"objects/5D CPZ Boss.asm"
		include "objects/3E Prison Capsule.asm"

; =============== S U B R O U T I N E =======================================


; ---------------------------------------------------------------------------
; S3&K Add_SpriteToCollisionResponseList / Touch_Process, skdisasm
; 73de97c6b55055bcb8089c1d55d006b02136f163. Keep the fast pointer format.
; A full queue selects a complete pool scan, never drops a collision candidate.
; a0 candidate; scratch d0-d2/a1-a2. d7 is the object-loop counter, not scratch.
Add_SpriteToCollisionResponseList:
		tst.l	code(a0)
		beq.s	.return
		tst.b	obColType(a0)
		beq.s	.return
		btst	#obRender.multi_sprite,obRender(a0)
		beq.s	.validated
		btst	#obRender.static_mappings,obRender(a0)
		beq.s	.return
.validated:
		lea	(Collision_response_list).l,a1
		move.w	(a1),d0
		bmi.s	.return
		move.w	a0,d1
		tst.w	d0
		beq.s	.append
		cmp.w	(a1,d0.w),d1
		beq.s	.return
		bhi.s	.append
		lea	2(a1),a2
		move.w	d0,d2
.find:
		cmp.w	(a2),d1
		beq.s	.return
		blo.s	.insert
		addq.w	#2,a2
		subq.w	#2,d2
		bne.s	.find
.append:
		cmpi.w	#Collision_response_bytes,d0
		bhs.s	.dense
		addq.w	#2,d0
		move.w	d0,(a1)
		move.w	a0,(a1,d0.w)
.return:
		rts
.insert:
		cmpi.w	#Collision_response_bytes,d0
		bhs.s	.dense
		addq.w	#2,(a1)
		lea	2(a1,d0.w),a1
.shift:
		cmpa.l	a2,a1
		bls.s	.store
		move.w	-(a1),2(a1)
		bra.s	.shift
.store:
		move.w	d1,(a2)
		rts
.dense:
		move.w	#-1,(a1)
		move.w	#v_lvlobjspace,2(a1)
		clr.w	4(a1)
		rts

; Four records per dense update replace the old 16-frame overflow spike.
; The census is advisory: objects can change between samples, so only a full
; RunTouchObject pass can publish a new candidate list. No pointers are exposed
; to players while the count is negative, and no extra RAM is required.
Touch_ProbeDense:
		lea	(Collision_response_list).l,a1
		movea.w	2(a1),a2
		move.w	4(a1),d1
		moveq	#Collision_response_probe_slots-1,d2
.loop:
		tst.l	code(a2)
		beq.s	.next
		tst.b	obColType(a2)
		beq.s	.next
		btst	#obRender.multi_sprite,obRender(a2)
		beq.s	.hitbox
		btst	#obRender.static_mappings,obRender(a2)
		beq.s	.next
.hitbox:
		addq.w	#1,d1
		cmpi.w	#Collision_response_list_capacity,d1
		bhi.s	.reset
.next:
		lea	object_size(a2),a2
		cmpa.w	#v_lvlobjend,a2
		bhs.s	.rebuild
		dbf	d2,.loop
		move.w	a2,2(a1)
		move.w	d1,4(a1)
		rts
.reset:
		move.w	#v_lvlobjspace,2(a1)
		clr.w	4(a1)
		rts
.rebuild:
		clr.w	(a1)
		rts

; a0 updating owner, a1 child. Earlier slots have already had their turn.
; Also used after parent-driven payload behavior enables a dormant hitbox.
; Preserve constructor registers; callers do not use the returned CCR.
Touch_RegisterEarlierObject:
		cmpa.w	a0,a1
		bhs.s	.return
		cmpa.w	#v_lvlobjspace,a1
		blo.s	.return
		movem.l	d0-d2/a0-a2,-(sp)
		movea.l	a1,a0
		bsr.w	Add_SpriteToCollisionResponseList
		movem.l	(sp)+,d0-d2/a0-a2
.return:
		rts

; Compute the same collision rectangle for rings and object touch.
; d2/d3 = top-left; d4/d5 = width/height. Keep the full-size contact window.
Player_TouchBounds:
		move.w	obX(a0),d2
		move.w	obY(a0),d3
		moveq	#0,d5
		move.b	obHeight(a0),d5
		cmpi.b	#Player_MiniHeight,default_y_radius(a0)
		beq.s	.mini
		moveq	#8,d4
		subq.w	#3,d5
		bra.s	.top
.mini:
		moveq	#0,d4
		move.b	obWidth(a0),d4
		subq.w	#1,d5
.top:
		sub.w	d5,d3
		cmpi.b	#AniIDSonAni_Duck,obAnim(a0)
		bne.s	.bounds
		; Trim two pixels at the head only. The compact center already
		; accounts for the rest of the duck, including Tails's shorter body.
		addq.w	#2,d3
		subq.w	#1,d5
.bounds:
		sub.w	d4,d2
		add.w	d4,d4
		add.w	d5,d5
		rts

TouchResponse:
		jsr	(Touch_Rings).l
		jsr	(Shield_TouchProjectiles).l
		bsr.w	Player_TouchBounds
		jsr	(Player_InstaShieldActive).l
		bcc.s	.ordinary
		move.w	obX(a0),d2
		subi.w	#24,d2
		move.w	obY(a0),d3
		subi.w	#24,d3
		moveq	#48,d4
		moveq	#48,d5
.ordinary:
		lea	(Collision_response_list).l,a4
		move.w	(a4)+,d6
		bmi.w	Touch_Dense
		beq.s	Touch_Return
loc_19820:
		movea.w	(a4)+,a1
		move.b	obColType(a1),d0
		beq.s	loc_19826
		cmpi.b	#$47,d0
		bne.w	Touch_Height
		; A spill can put 32 size-7 items in this list. Expand the
		; player's rectangle by their six-pixel radius on each side.
		move.w	obX(a1),d0
		sub.w	d2,d0
		addq.w	#6,d0
		moveq	#12,d1
		add.w	d4,d1
		cmp.w	d1,d0
		bhi.s	loc_19826
		move.w	obY(a1),d0
		sub.w	d3,d0
		addq.w	#6,d0
		moveq	#12,d1
		add.w	d5,d1
		cmp.w	d1,d0
		bhi.s	loc_19826
		; Keep exact edge arithmetic, composite checks and pickup order
		; in one place. Only definite misses skip the full test.
		moveq	#$47,d0
		bra.w	Touch_Height
loc_19826:
		subq.w	#2,d6
		bne.s	loc_19820
Touch_Return:
		moveq	#0,d0
		rts

; A crowded scene can make registration cost more than the scan it replaces.
; Keep this tight loop separate: no per-candidate iterator-mode branch.
Touch_Dense:
		lea	(v_lvlobjspace).w,a1
		move.w	#Collision_response_capacity-1,d6
.loop:
		move.b	obColType(a1),d0
		beq.s	.next
		btst	#obRender.multi_sprite,obRender(a1)
		beq.s	.hitbox
		btst	#obRender.static_mappings,obRender(a1)
		beq.s	.next
.hitbox:
		andi.w	#$3F,d0
		beq.s	.next
		add.w	d0,d0
		lea	Touch_Sizes-2(pc,d0.w),a2
		moveq	#0,d1
		move.b	(a2)+,d1
		move.w	obX(a1),d0
		sub.w	d1,d0
		sub.w	d2,d0
		bhs.s	.right
		add.w	d1,d1
		add.w	d1,d0
		blo.s	.height
		bra.s	.next
.right:
		cmp.w	d4,d0
		bhi.s	.next
.height:
		moveq	#0,d1
		move.b	(a2)+,d1
		move.w	obY(a1),d0
		sub.w	d1,d0
		sub.w	d3,d0
		bhs.s	.bottom
		add.w	d1,d1
		add.w	d1,d0
		blo.w	loc_198C0
		bra.s	.next
.bottom:
		cmp.w	d5,d0
		bls.w	loc_198C0
.next:
		lea	object_size(a1),a1
		dbf	d6,.loop
		moveq	#0,d0
		rts
Touch_NextCandidate:
		tst.w	(Collision_response_list).l
		bmi.w	Touch_Dense.next
		bra.w	loc_19826
; ---------------------------------------------------------------------------
Touch_Sizes:	dc.b $14,$14
		dc.b  $C,$14
		dc.b $14, $C
		dc.b   4,$10
		dc.b  $C,$12
		dc.b $10,$10
		dc.b   6,  6
		dc.b $18, $C
		dc.b  $C,$10
		dc.b $10, $C
		dc.b   8,  8
		dc.b $14,$10
		dc.b $14,  8
		dc.b  $E, $E
		dc.b $18,$18
		dc.b $28,$10
		dc.b $10,$18
		dc.b   8,$10
		dc.b $20,$70
		dc.b $40,$20
		dc.b $80,$20
		dc.b $20,$20
		dc.b   8,  8
		dc.b   4,  4
		dc.b $20,  8
		dc.b  $C, $C
		dc.b   8,  4
		dc.b $18,  4
		dc.b $28,  4
		dc.b   4,  8
		dc.b   4,$18
		dc.b   4,$28
		dc.b   4,$20
		dc.b $18,$18
		dc.b  $C,$18
		dc.b $48,  8
Touch_Size_KemusiBody:
		dc.b 8, $C
Touch_Size_Propeller:
		dc.b $20, 4
Touch_Size_MechaHead:
		dc.b $C,4
Touch_Size_MechaFront:
		dc.b $10,$40
Touch_Size_MMZSaw:
		dc.b $1C,$1C	; CD buzzsaw: 28-pixel harmful half-size
Touch_Size_MMZMechaBu:
		dc.b $10,$E
Touch_Size_BigbomBody:
		dc.b $10,$10
Touch_Size_BigbomDebris:
		dc.b 6,6
Touch_Size_TimeGenerator:
		dc.b $28,$24	; CD hit envelope extends past the machine's solid body
Touch_Size_DangoBody:
		dc.b 16,9
Touch_Size_DangoShell:
		dc.b 16,16
Touch_Size_DangoBody_ID = (Touch_Size_DangoBody-Touch_Sizes)/2+1
Touch_Size_PohBeeBody:
		dc.b	12,14
Touch_Size_PohBeeBody_ID = (Touch_Size_PohBeeBody-Touch_Sizes)/2+1
Touch_Size_DangoShell_ID = (Touch_Size_DangoShell-Touch_Sizes)/2+1
Touch_Size_TimeGenerator_ID = (Touch_Size_TimeGenerator-Touch_Sizes)/2+1
Touch_Size_BigbomBody_ID = (Touch_Size_BigbomBody-Touch_Sizes)/2+1
Touch_Size_BigbomDebris_ID = (Touch_Size_BigbomDebris-Touch_Sizes)/2+1
Touch_Size_MMZMechaBu_ID = (Touch_Size_MMZMechaBu-Touch_Sizes)/2+1
Touch_Size_MMZSaw_ID = (Touch_Size_MMZSaw-Touch_Sizes)/2+1
Touch_Size_MechaHead_ID = (Touch_Size_MechaHead-Touch_Sizes)/2+1
Touch_Size_MechaFront_ID = (Touch_Size_MechaFront-Touch_Sizes)/2+1
; ---------------------------------------------------------------------------

Touch_Height:
		; Legacy child records overlay collision fields. The attachment
		; mode keeps the parent's ordinary hitbox.
		btst	#obRender.multi_sprite,obRender(a1)
		beq.s	.hitbox
		btst	#obRender.static_mappings,obRender(a1)
		beq.w	loc_19826
.hitbox:
		andi.w	#$3F,d0
		beq.w	loc_19826
		add.w	d0,d0
		lea	Touch_Sizes-2(pc,d0.w),a2
		moveq	#0,d1
		move.b	(a2)+,d1
		move.w	obX(a1),d0
		sub.w	d1,d0
		sub.w	d2,d0
		bhs.s	loc_1989C
		add.w	d1,d1
		add.w	d1,d0
		blo.s	loc_198A2
		bra.w	loc_19826
; ---------------------------------------------------------------------------

loc_1989C:
		cmp.w	d4,d0
		bhi.w	loc_19826

loc_198A2:
		moveq	#0,d1
		move.b	(a2)+,d1
		move.w	obY(a1),d0
		sub.w	d1,d0
		sub.w	d3,d0
		bhs.s	loc_198BA
		add.w	d1,d1
		add.w	d1,d0
		blo.s	loc_198C0
		bra.w	loc_19826
; ---------------------------------------------------------------------------

loc_198BA:
		cmp.w	d5,d0
		bhi.w	loc_19826

loc_198C0:
		tst.l	code(a1)
		beq.w	Touch_NextCandidate
		move.b	obColType(a1),d1
		andi.b	#$C0,d1
		beq.w	Touch_Enemy
		cmpi.b	#$C0,d1
		beq.w	Touch_Special
		tst.b	d1
		bmi.w	Touch_Hurt
		move.b	obColType(a1),d0
		andi.b	#$3F,d0
		cmpi.b	#6,d0
		beq.s	loc_198FA
		cmpi.b	#90,flashtime(a0)
		bhs.s	.return
		cmpi.b	#7,d0
		bne.s	.other_item
		; Keep flying/falling ring pickups on their current collision path.
		; Unknown size-7 item objects retain their generic routine contract.
		move.l	#LostRing_Collect,d1
		cmpi.l	#LostRing_Move,code(a1)
		beq.s	.ring_path
		move.l	#Ring_Collect,d1
		cmpi.l	#AttractedRing_Move,code(a1)
		beq.s	.ring_path
		cmpi.l	#Ring_Animate,code(a1)
		bne.s	.other_item
.ring_path:
		exg	a0,a1
		jsr	(Object_MatchesPath).l
		exg	a0,a1
		beq.s	.collect_ring
		; The owner can touch on the exact switch tick, before this SST moves.
		cmpi.l	#AttractedRing_Move,code(a1)
		bne.s	.return
		cmpa.w	obParent(a1),a0
		bne.s	.return
		bchg	#3,obSubtype(a1)
		bchg	#7,obGfx(a1)
.collect_ring:
		move.b	#4,obRoutine(a1)
		move.l	d1,code(a1)
		rts
.other_item:
		move.b	#4,obRoutine(a1)
.return:	rts
; ---------------------------------------------------------------------------

loc_198FA:
		exg	a0,a1
		jsr	(Object_MatchesPath).l
		exg	a0,a1
		bne.s	loc_19912.return
		; Preserve S1/S2/S3's rising underside bump. Other rolling contact,
		; including rising side diagonals, must still break the monitor.
		tst.w	obVelY(a0)
		bpl.s	loc_19926
		move.w	obY(a0),d0
		subi.w	#$10,d0
		cmp.w	obY(a1),d0
		blo.s	loc_19926

loc_1990E:
		neg.w	obVelY(a0)

loc_19912:
		move.w	#-$180,obVelY(a1)
		tst.b	Monitor_Falling(a1)
		bne.s	.return
		move.b	#4,Monitor_Falling(a1)
.return:	rts
; ---------------------------------------------------------------------------

loc_19926:
		bsr.w	Player_RollOrGlide
		bne.s	.return
.break:
		neg.w	obVelY(a0)
		move.w	a0,obParent(a1)		; remember which player broke the monitor
		move.b	#4,obRoutine(a1)	; carried monitors keep their entry
		cmpi.l	#Monitor_Active,code(a1)
		bne.s	.return
		move.l	#Monitor_Break,code(a1)
.return:	rts
; ---------------------------------------------------------------------------

Touch_Special:
		move.b	obColType(a1),d1	; Get collision_flags
		andi.b	#$3F,d1			; Get only collision size (but that doesn't seems to be its use here?)
		cmpi.b	#Touch_Size_TimeGenerator_ID,d1
		bne.s	.other_special
		jmp	(TimeGenerator_Touch).l
.other_special:
		cmpi.b	#Touch_Size_DangoShell_ID,d1
		bne.s	.bomb
		jmp	(MMZ_Dango_Touch).l
.bomb:
		cmpi.b	#Touch_Size_BigbomBody_ID,d1
		beq.w	Touch_BigbomPath
		cmpi.b	#Touch_Size_BigbomDebris_ID,d1
		beq.w	Touch_BigbomPath
		cmpi.b	#6,d1
		beq.w	Touch_D7
		cmpi.b	#7,d1
		beq.w	Touch_Unknown
		cmpi.b	#$A,d1
		beq.w	Touch_D7
		cmpi.b	#$B,d1
		beq.w	Touch_Caterkiller
		cmpi.b	#$C,d1
		beq.w	Touch_Yadrin
		cmpi.b	#$14,d1
		beq.w	Touch_D7
		cmpi.b	#$15,d1
		beq.w	Touch_D7
		cmpi.b	#$16,d1
		beq.w	Touch_D7
		cmpi.b	#$17,d1
		beq.w	Touch_D7
		cmpi.b	#$18,d1
		beq.w	Touch_D7
		cmpi.b	#$1A,d1
		beq.w	Touch_Inv
		cmpi.b	#$21,d1
		beq.w	Touch_E1
		rts
; ---------------------------------------------------------------------------

Touch_BigbomPath:
		cmpi.b	#$C,obTopSolidBit(a0)
		bne.w	Touch_Return
		bra.w	Touch_Hurt

Touch_Yadrin:
		sub.w	d0,d5
		cmpi.w	#8,d5
		bhs.w	Touch_Enemy
		move.w	obX(a1),d0
		subq.w	#4,d0
		btst	#0,obStatus(a1)
		beq.s	loc_19B42
		subi.w	#$10,d0

loc_19B42:
		sub.w	d2,d0
		bhs.s	loc_19B4E
		addi.w	#$18,d0
		blo.w	Touch_Hurt
		bra.w	Touch_Enemy
; ---------------------------------------------------------------------------

loc_19B4E:
		cmp.w	d4,d0
		bhi.w	Touch_Enemy
		bra.w	Touch_Hurt
; ---------------------------------------------------------------------------

Touch_D7:
		move.w	a0,d1
		subi.w	#v_player,d1
		beq.s	Touch_E1
		addq.b	#1,obColProp(a1)

Touch_E1:
		addq.b	#1,obColProp(a1)
		rts
; ---------------------------------------------------------------------------

Touch_Unknown:	; Touch_E2?
		move.b	#2,obColProp(a1)	; set collision property to 2 (?)
		bra.w	Touch_Enemy
; ---------------------------------------------------------------------------

Touch_Inv:	; Touch_E3?
		st	obColProp(a1)	; set to -1 (as if invulnerable?)
	;	bra.w	Touch_Enemy
; ---------------------------------------------------------------------------

; Z set for monitor-breaking contact. An idle spindash still stands on
; monitors. The same state byte means flight or a shield move on other actors.
Player_RollOrGlide:
		cmpi.b	#AniIDSonAni_Roll,obAnim(a0)
		beq.s	.return
		cmpi.b	#CharacterID_Knuckles,character_id(a0)
		bne.s	.return
		cmpi.b	#Knuckles_Gliding,knuckles_glide_flag(a0)
		beq.s	.return
		cmpi.b	#Knuckles_Sliding,knuckles_glide_flag(a0)
.return:	rts

; Return carry for attacks accepted by the enemy touch response.
Player_AttacksOnContact:
		btst	#obStatusSecondary_isInvincible,obStatusSecondary(a0)	; is Sonic invincible?
		bne.s	.attack			; if yes, branch
		cmpi.b	#AniIDSonAni_Spindash,obAnim(a0)
		beq.s	.attack
		bsr.s	Player_RollOrGlide
		beq.s	.attack
		cmpi.b	#CharacterID_Tails,character_id(a0)	; spinning tails attack while flying
		bne.s	.ordinary_contact
		tst.b	tails_flight_flag(a0)
		beq.s	.ordinary_contact
		btst	#status.player.underwater,obStatus(a0)
		bne.s	.ordinary_contact		; swimming does not have the flight attack
		move.w	obX(a0),d1
		move.w	obY(a0),d2
		sub.w	obX(a1),d1
		sub.w	obY(a1),d2
		jsr	(Tails_CalcFlightAttackAngle).l
		subi.b	#Tails_FlightAttackMinAngle,d0
		cmpi.b	#Tails_FlightAttackArc,d0
		rts
.attack:
		ori	#1,ccr
		rts
.ordinary_contact:
		andi	#$FE,ccr
		rts

Touch_Enemy:
		bsr.s	Player_AttacksOnContact
		bcc.w	Touch_Hurt
		tst.b	obColProp(a1)
		beq.s	Touch_KillEnemy	; skip if zero
		cmpi.l	#MechaSonic,code(a1)
		bne.s	.reflect
		jsr	(MS_RecordHit).l
.reflect:
		jsr	(Player_InstaShieldActive).l
		bcs.s	.hit
		neg.w	obVelX(a0)
		neg.w	obVelY(a0)
		neg.w	obInertia(a0)		; full rebound, as in the original S3&K fight
		cmpi.b	#CharacterID_Knuckles,character_id(a0)
		bne.s	.hit
		cmpi.b	#Knuckles_Gliding,knuckles_glide_flag(a0)
		bne.s	.hit
		jsr	(Knuckles_LetGo).l	; keep the rebound and face the boss
		bclr	#status.player.x_flip,obStatus(a0)
		tst.w	obVelX(a0)
		bmi.s	.hit
		bset	#status.player.x_flip,obStatus(a0)
.hit:
		clr.b	obColType(a1)
		subq.b	#1,obColProp(a1)
		bne.s	.return
		bset	#7,obStatus(a1)
.return:	rts
; ---------------------------------------------------------------------------

Touch_KillEnemy:	; Shared with Animals & Explosion for the chain hit bonus (The chain starts here)
		bset	#7,obStatus(a1)
		moveq	#0,d0
		move.w	(v_itembonus).w,d0
		addq.w	#2,(v_itembonus).w
		cmpi.w	#6,d0
		blo.s	loc_19994
		moveq	#6,d0

loc_19994:
		move.w	d0,enemy_combo(a1)
		move.w	Enemy_Points(pc,d0.w),d0
		cmpi.w	#$20,(v_itembonus).w
		blo.s	loc_199AE
		move.w	#1000,d0
		move.w	#10,enemy_combo(a1)

loc_199AE:
		move.w	a0,points_parent(a1)		; preserve the attacker through explosion/animal setup
		bsr.w	AddPoints
		move.l	#Explosion,code(a1)
		clr.b	obRoutine(a1)
		jsr	(Player_InstaShieldActive).l
		bcs.w	Touch_Return
		tst.w	obVelY(a0)
		bmi.s	loc_199D4
		move.w	obY(a0),d0
		cmp.w	obY(a1),d0
		bhs.s	loc_199DC
		neg.w	obVelY(a0)
		rts
; ---------------------------------------------------------------------------

loc_199D4:
		addi.w	#$100,obVelY(a0)
		rts
; ---------------------------------------------------------------------------

loc_199DC:
		subi.w	#$100,obVelY(a0)
		rts
; ---------------------------------------------------------------------------
Enemy_Points:
		dc.w 10, 20, 50, 100
; ---------------------------------------------------------------------------

; a0 = actor, a1 = source. C set only if contact should inflict damage.
; Rejected contacts return d0 = -1, including a successfully deflected shot.
; Keep this gate separate from damage application: solid hazards may need to
; correct the actor's position, but only AFTER protection has been checked.
Player_CheckContactDamage:
		move.b	shield_reaction(a1),d1
; a0 actor, a1 source position, d1.b reaction mask. An embedded sprite
; header is not a full SST; its caller supplies a zero mask explicitly.
Player_CheckContactDamageMask:
		tst.l	code(a0)
		beq.s	.protected
		cmpi.b	#4,obRoutine(a0)
		bhs.s	.protected
		move.b	obStatusSecondary(a0),d0
		btst	#obStatusSecondary_isInvincible,d0
		bne.s	.protected
		btst	#obStatusSecondary_hasShield,d0
		bne.s	.shielded
		; Both active Insta-Shield and Knuckles' glide use aerial state 1.
		; Ordinary unshielded contact skips character-specific checks.
	if Knuckles_Gliding<>1
		fatal "Contact gate expects active glide and Insta-Shield state 1"
	endif
		cmpi.b	#1,double_jump_flag(a0)
		beq.s	.ability
.damage:
		cmpi.b	#1,flashtime(a0)	; C set exactly when the timer is zero
		bcc.s	.protected
		rts
.ability:
		tst.b	character_id(a0)
		bne.s	.glide
		; Match Player_InstaShieldActive even for stale elemental bits.
		andi.b	#PlayerShield_ElementMask,d0
		bne.s	.damage
		btst	#3,d1
		bne.s	.deflect
		bra.s	.protected
.glide:
		cmpi.b	#CharacterID_Knuckles,character_id(a0)
		bne.s	.damage
		btst	#3,d1	; contact only, no extended shield radius
		beq.s	.damage
		bra.s	.deflect
.shielded:
		andi.b	#PlayerShield_ElementMask,d0
		and.b	d1,d0
		bne.s	.protected
		btst	#3,d1
		beq.s	.damage
.deflect:
		jsr	(Shield_DeflectProjectile).l
.protected:
		moveq	#-1,d0		; clears carry
Touch_ContactRejected:
		rts

; Sources that expose only a display header have no shield reaction field.
Touch_ChkHurtUntyped:
		moveq	#0,d1
		bsr.s	Player_CheckContactDamageMask
		bra.s	Touch_ApplyCheckedDamage

Touch_Caterkiller:
		bset	#7,obStatus(a1)

; Normal contact falls straight into confirmed damage; no extra tail jump.
Touch_ChkHurt:
Touch_Hurt:
		bsr.w	Player_CheckContactDamage
Touch_ApplyCheckedDamage:
		bcc.s	Touch_ContactRejected
		movea.l	a1,a2

; Apply confirmed damage: a0 = actor, a2 = damage source.
; Callers that have not checked protection must use Touch_ChkHurt instead.
HurtCharacter:
HurtSonic:
		btst	#obStatusSecondary_hasShield,obStatusSecondary(a0)
		bne.s	HurtShield
		tst.w	(v_rings).w
		bne.s	.rings
		tst.b	(Debug_mode_flag).w
		bne.s	HurtShield
		bra.w	KillSonic
.rings:
		; The primary actor owns the shared rings; companion damage never
		; spawns a second spill or takes rings away from the primary.
		cmpa.w	#v_player2,a0
		beq.s	HurtShield
		jsr	(FindFreeObj).l
		bne.s	.no_spill_slot
		move.l	#LostRings,code(a1)
		move.w	obX(a0),obX(a1)
		move.w	obY(a0),obY(a1)
		bra.s	HurtShield
.no_spill_slot:
		; A full object pool can suppress the visuals, not the loss of rings.
		clr.w	(v_rings).w
		move.b	#$80,(f_ringcount).w
		clr.b	(v_lifecount).w

HurtShield:
		andi.b	#~PlayerShield_AllMask&$FF,obStatusSecondary(a0)
		move.b	#4,obRoutine(a0)
		jsr	(Player_ResetOnFloor).l
		bset	#1,obStatus(a0)
	if obVelY<>obVelX+2
		fatal "Packed hurt velocity requires adjacent X/Y words"
	endif
		move.l	#$FE00FC00,obVelX(a0)	; X=-$200, Y=-$400
		btst	#6,obStatus(a0)
		beq.s	Hurt_Reverse
		move.l	#$FF00FE00,obVelX(a0)	; underwater: X=-$100, Y=-$200

Hurt_Reverse:
		move.w	obX(a0),d0
		cmp.w	obX(a2),d0
		blo.s	Hurt_ChkSpikes
		neg.w	obVelX(a0)

Hurt_ChkSpikes:
		clr.w	obInertia(a0)
		move.b	#AniIDSonAni_Hurt,obAnim(a0)
		cmpi.b	#CharacterID_Knuckles,character_id(a0)
		bne.s	.pose_ready
		move.b	#AniIDSonAni_Hurt2,obAnim(a0)	; S&K $1A, not the $19 slide pose
.pose_ready:
		move.b	#Player_HurtFlashTime,flashtime(a0)
.play_sound:
		move.w	#SndID_Hurt,d0
		cmpi.l	#Spikes,code(a2)
		beq.s	.spike_sound
		cmpi.l	#Harpoon,code(a2)
		bne.s	+
.spike_sound:
		move.w	#SndID_HurtBySpikes,d0
+		jsr	(PlaySound_Special).l
.exit:
		moveq	#-1,d0
		rts
; End of function HurtCharacter


; =============== S U B R O U T I N E =======================================


TimeOver:
		clr.w	(Debug_placement_mode).w	; frame cycling obeys the time limit
		lea	(v_player).w,a0
		movea.l	a0,a2
		moveq	#1,d0
		bra.s	Player_BeginDeath

Kill_Character:
KillSonic:
		tst.w	(Debug_placement_mode).w
		bne.s	Player_BeginDeath.exit
		moveq	#0,d0

; Only the primary actor owns the HUD clock. Stop it before starting the
; fall, and keep the first cause even if another object calls us again.
Player_BeginDeath:
		cmpa.w	#v_player,a0
		bne.s	.companion
		move.b	(f_timecount).w,d1
		clr.b	(f_timecount).w
		cmpi.b	#6,obRoutine(a0)
		bhs.s	.exit
		tst.b	(f_lockctrl).w
		bmi.s	.exit			; drowning owns the death before routine 6
		move.b	d1,death_saved_clock(a0)
		move.b	d0,(f_timeover).w
		bra.s	.kill
.companion:
		cmpi.b	#6,obRoutine(a0)
		bhs.s	.exit
.kill:
		jsr	(Player_ClearPowerUps).l
		move.b	#6,obRoutine(a0)
		jsr	(Player_ResetOnFloor).l
		bset	#1,obStatus(a0)
		move.l	#$0000F900,obVelX(a0)	; X=0, Y=-$700
		clr.w	obInertia(a0)
		move.b	#AniIDSonAni_Death,obAnim(a0)
		bset	#7,obGfx(a0)
		bra.w	Hurt_ChkSpikes.play_sound
.exit:
		moveq	#-1,d0
		rts

; End of function KillSonic

; ---------------------------------------------------------------------------
; Subroutine to add points to the score counter
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||


AddPoints:
		move.b	#1,(f_scorecount).w
		lea	(v_score).w,a3
		add.l	d0,(a3)
		move.l	#Score_Max,d1
		cmp.l	(a3),d1
		bhi.s	loc_1B214
		move.l	d1,(a3)

loc_1B214:
		move.l	(a3),d0
		cmp.l	(v_scorelife).w,d0
		blo.s	.return
		addi.l	#5000,(v_scorelife).w
		addq.b	#1,(v_lives).w
		addq.b	#1,(f_lifecount).w
		move.w	#MusID_ExtraLife,d0
		jmp	(PlaySound).l
.return:
		rts
; End of function AddPoints

; ---------------------------------------------------------------------------
; S3&K's angle quantization for the flight attack sector. The general CalcAngle
; rounds the 45-degree boundary down; keep the stock table for this contact test.
; Input: d1.w = player X - enemy X, d2.w = player Y - enemy Y; d0.w = angle.
; From skdisasm 73de97c6b55055bcb8089c1d55d006b02136f163, GetArcTan.
; ---------------------------------------------------------------------------
Tails_CalcFlightAttackAngle:
		movem.l d3-d4,-(sp)
		moveq   #0,d3
		moveq   #0,d4
		move.w  d1,d3
		move.w  d2,d4
		or.w    d3,d4
		beq.s   .zero
		move.w  d2,d4
		tst.w   d3
		bpl.s   .x_positive
		neg.w   d3
.x_positive:
		tst.w   d4
		bpl.s   .y_positive
		neg.w   d4
.y_positive:
		cmp.w   d3,d4
		bhs.s   .y_larger
		lsl.l   #8,d4
		divu.w  d3,d4
		moveq   #0,d0
		move.b  Tails_FlightArcTanTable(pc,d4.w),d0
		bra.s   .quadrant
.y_larger:
		lsl.l   #8,d3
		divu.w  d4,d3
		moveq   #$40,d0
		sub.b   Tails_FlightArcTanTable(pc,d3.w),d0
.quadrant:
		tst.w   d1
		bpl.s   .x_quadrant
		neg.w   d0
		addi.w  #$80,d0
.x_quadrant:
		tst.w   d2
		bpl.s   .return
		neg.w   d0
		addi.w  #$100,d0
.return:
		movem.l (sp)+,d3-d4
		rts
.zero:
		move.w  #$40,d0
		bra.s   .return
Tails_FlightArcTanTable:
		dc.b $00,$00,$00,$00,$01,$01,$01,$01,$01,$01,$02,$02,$02,$02,$02,$02
		dc.b $03,$03,$03,$03,$03,$03,$03,$04,$04,$04,$04,$04,$04,$05,$05,$05
		dc.b $05,$05,$05,$06,$06,$06,$06,$06,$06,$06,$07,$07,$07,$07,$07,$07
		dc.b $08,$08,$08,$08,$08,$08,$08,$09,$09,$09,$09,$09,$09,$0A,$0A,$0A
		dc.b $0A,$0A,$0A,$0A,$0B,$0B,$0B,$0B,$0B,$0B,$0B,$0C,$0C,$0C,$0C,$0C
		dc.b $0C,$0C,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0E,$0E,$0E,$0E,$0E,$0E,$0E
		dc.b $0F,$0F,$0F,$0F,$0F,$0F,$0F,$10,$10,$10,$10,$10,$10,$10,$11,$11
		dc.b $11,$11,$11,$11,$11,$11,$12,$12,$12,$12,$12,$12,$12,$13,$13,$13
		dc.b $13,$13,$13,$13,$13,$14,$14,$14,$14,$14,$14,$14,$14,$15,$15,$15
		dc.b $15,$15,$15,$15,$15,$15,$16,$16,$16,$16,$16,$16,$16,$16,$17,$17
		dc.b $17,$17,$17,$17,$17,$17,$17,$18,$18,$18,$18,$18,$18,$18,$18,$18
		dc.b $19,$19,$19,$19,$19,$19,$19,$19,$19,$19,$1A,$1A,$1A,$1A,$1A,$1A
		dc.b $1A,$1A,$1A,$1B,$1B,$1B,$1B,$1B,$1B,$1B,$1B,$1B,$1B,$1C,$1C,$1C
		dc.b $1C,$1C,$1C,$1C,$1C,$1C,$1C,$1C,$1D,$1D,$1D,$1D,$1D,$1D,$1D,$1D
		dc.b $1D,$1D,$1D,$1E,$1E,$1E,$1E,$1E,$1E,$1E,$1E,$1E,$1E,$1E,$1F,$1F
		dc.b $1F,$1F,$1F,$1F,$1F,$1F,$1F,$1F,$1F,$1F,$20,$20,$20,$20,$20,$20
		dc.b $20,$00
		even

; =============== S U B R O U T I N E =======================================


; MD HUD. A cue is a byte offset into DPLC_HUD_Glyphs, or a blank cell.
; a6 = VDP data port, a3 = selected tile.
HUD_Cue_Blank	equ $80

; One unrolled tile copy, also used inline by the two Debug rows.
hudCopyTile macro
		rept	tile_size/4
		move.l	(a3)+,(a6)
		endm
		endm

; Advance one game tick. Return d1.w = frame, zero on rollover, -1 at
; Time Over. Placement bypasses the limit and wraps 9:59 to 9:00.
HUD_TickClock:
		lea	(v_timecent).w,a1
		moveq	#0,d1
		move.b	(a1),d1
		addq.b	#1,d1
		cmpi.b	#60,d1
		bhs.s	.second
		move.b	d1,(a1)
		rts
.second:
		cmpi.l	#HUD_TimeLimit,(v_time).w
		bne.s	.advance
		cmpi.b	#DebugType_Placement,(Debug_placement_type).w
		beq.s	.advance
		moveq	#-1,d1
		rts
.advance:
		clr.b	(a1)
		addq.b	#1,-(a1)
		cmpi.b	#60,(a1)
		blo.s	.reset
		clr.b	(a1)
		cmpi.b	#9,-(a1)
		bhs.s	.reset
		addq.b	#1,(a1)
.reset:
		moveq	#0,d1
		rts

HudUpdate:
		lea	(vdp_data_port).l,a6
		cmpi.b	#DebugType_Placement,(Debug_placement_type).w
		beq.s	HudUpdate_Debug
		tst.b	(f_scorecount).w
		beq.s	Hud_ChkTime
		clr.b	(f_scorecount).w
		bsr.w	HUD_Score

Hud_ChkTime:
		tst.b	(f_timecount).w
		beq.s	Hud_UpdateCounters
		bmi.s	.refresh			; one-shot redraw without advancing
		tst.w	(f_pause).w
		bne.s	Hud_UpdateCounters
		bsr.s	HUD_TickClock
		bmi.s	.timeout
		beq.s	.second
		bsr.w	HUD_UpdateFraction
		bra.s	Hud_UpdateCounters
.second:
		bsr.w	HUD_UpdateSecond
		bra.s	Hud_UpdateCounters
.refresh:
		move.b	#1,(f_timecount).w
		bsr.w	HUD_Time
		bra.s	Hud_UpdateCounters
.timeout:
		bsr.w	TimeOver
		bra.s	Hud_UpdateCounters

HudUpdate_Debug:
		bsr.w	HUDDebug_XY
		moveq	#0,d1
		move.b	(v_spritecount).w,d1
		cmp.b	(HUD_Cue_SpriteCount).w,d1
		beq.s	.clock
		move.b	d1,(HUD_Cue_SpriteCount).w
		locVRAM	(ArtTile_HUD_Time+2)*tile_size,4(a6)
		bsr.w	HUD_Secs
.clock:
		; Placement ticks even with the normal clock stopped, but cannot expire.
		tst.w	(f_pause).w
		bne.s	Hud_UpdateCounters
		bsr.w	HUD_TickClock

; Both HUD displays share the same ring, life and result-bonus update flags.
; Drawing the new ring count also clears any digits lost in a spill.
Hud_UpdateCounters:
		move.w	(f_lifecount).w,d0	; high byte lives, low byte rings
		beq.s	.bonuses
		tst.b	d0
		beq.s	.update_lives
		clr.b	(f_ringcount).w
		bsr.w	HUD_Rings
		tst.b	(f_lifecount).w
		beq.s	.bonuses
.update_lives:
		clr.b	(f_lifecount).w
		bsr.w	HUD_Lives
.bonuses:
		tst.b	(f_endactbonus).w
		beq.s	.return
		clr.b	(f_endactbonus).w
		bsr.w	HUD_TimeBonus
		bra.w	HUD_RingBonus
.return:
		rts

; ---------------------------------------------------------------------------
; A fresh display owns the whole number bank. The first nine bonus cells
; and the Debug-only cells have not been loaded yet.
HUD_Base:
		lea	(vdp_data_port).l,a6
		bsr.w	HUD_Lives
		lea	DPLC_HUD_Glyphs(pc),a1
		lea	(HUD_Cue_TimeBonus).w,a4
		moveq	#-1,d2
		rept	(HUD_Cue_Score-HUD_Cue_TimeBonus)/4
		move.l	d2,(a4)+
		endm
		move.w	d2,(a4)+
		st	(HUD_Cue_SpriteCount).w
		locVRAM	ArtTile_HUD_Numbers*tile_size,4(a6)
		lea	DPLC_HUD_Base(pc),a2
		moveq	#DPLC_HUD_Base_End-DPLC_HUD_Base-1,d3
		moveq	#0,d2
.next:
		move.b	(a2)+,d2
		move.b	d2,(a4)+
		bmi.s	.blank
		movea.l	(a1,d2.w),a3
		hudCopyTile
		dbf	d3,.next
		rts
.blank:
		bsr.w	HUD_BlankDigit
		dbf	d3,.next
		rts

; ---------------------------------------------------------------------------
; Only a changed cell needs a VDP command. d0/a4 step through the
; destination bank and its cue tags together, including cache hits.
; d5 = tile_size << 16, one tile in the VDP command's address field.
hudUpdateCell macro
		cmp.b	(a4)+,d2
		beq.s	.same
		move.b	d2,-1(a4)
		move.l	d0,4(a6)
		movea.l	(a1,d2.w),a3
		hudCopyTile
.same:
		add.l	d5,d0
		endm

; The two coordinate rows alternate player and camera nibbles. Rotate
; each word two positions ahead so the mask extracts a glyph pointer offset.
hudInitialNibble macro coord
		rol.w	#4,coord
		move.w	coord,d2
		and.w	d4,d2
		move.b	d2,(a4)+
		movea.l	(a1,d2.w),a3
		hudCopyTile
		endm

HUDDebug_XY:
		locVRAM	ArtTile_HUD_Debug_Numbers*tile_size,d0
		lea	(HUD_Cue_Debug).w,a4
		lea	DPLC_HUD_Glyphs(pc),a1
		moveq	#tile_size,d5
		swap	d5
		moveq	#$F*4,d4
		move.w	(Camera_RAM).w,d3
		move.w	(v_player+obX).w,d1
		bsr.s	.row
		move.w	(Camera_Y_pos).w,d3
		move.w	(v_player+obY).w,d1
.row:
		rol.w	#2,d3
		rol.w	#2,d1
		tst.b	(a4)			; an invalid first tag means a whole new row
		bmi.s	.initial
		swap	d3
		move.w	d1,d3
		moveq	#8-1,d6
.next:
		rol.w	#4,d3
		move.w	d3,d2
		and.w	d4,d2
		hudUpdateCell
		swap	d3
		dbf	d6,.next
		rts
.initial:
		move.l	d0,4(a6)		; stream all eight tiles with one command
		addi.l	#(8*tile_size)<<16,d0
		moveq	#4-1,d6
.load:
		hudInitialNibble d1
		hudInitialNibble d3
		dbf	d6,.load
		rts

; ---------------------------------------------------------------------------
; Field setup for HUD_DrawDecimal. d1.l = value, a2 = first divisor,
; d6 = high places minus one, d0.l = VDP command, a4 = first tag.
HUD_Rings:
		locVRAM	ArtTile_HUD_Rings*tile_size,d0
		lea	(HUD_Cue_Rings).w,a4
		moveq	#0,d1
		move.w	(v_rings).w,d1
		beq.s	.zero
		lea	HUD_100(pc),a2
		moveq	#0,d6
		bra.s	HUD_DrawDecimal
.zero:
		moveq	#tile_size,d5
		swap	d5
		bsr.w	HUD_BlankCell
		bsr.w	HUD_BlankCell
		moveq	#0,d2			; rings always show at least one digit
		lea	DPLC_HUD_Glyphs(pc),a1
		bra.w	HUD_DrawDecimal.units

HUD_TimeBonus:
		locVRAM	ArtTile_Bonuses*tile_size,d0
		lea	(HUD_Cue_TimeBonus).w,a4
		moveq	#0,d1
		move.w	(v_timebonus).w,d1
		lea	HUD_10000(pc),a2
		moveq	#2,d6
		bra.s	HUD_DrawDecimal

HUD_RingBonus:
		; HUD_TimeBonus leaves d0 and a4 at the first ring bonus cell.
		moveq	#0,d1
		move.w	(v_ringbonus).w,d1
		lea	HUD_1000(pc),a2
		moveq	#1,d6
		bra.s	HUD_DrawDecimal

HUD_Score:
		locVRAM	ArtTile_HUD_Numbers*tile_size,d0
		lea	(HUD_Cue_Score).w,a4
		move.l	(v_score).w,d1
		lea	HUD_100000(pc),a2
		moveq	#3,d6

HUD_DrawDecimal:
		lea	DPLC_HUD_Glyphs(pc),a1
		moveq	#tile_size,d5
		swap	d5
		moveq	#0,d4			; no significant digit yet
.place:
		move.l	(a2)+,d3
		moveq	#-4,d2
.count:
		addq.w	#4,d2			; next glyph pointer
		sub.l	d3,d1
		bcc.s	.count
		add.l	d3,d1
		or.b	d2,d4
		bne.s	.digit
		bsr.w	HUD_BlankCell
		bra.s	.next
.digit:
		hudUpdateCell
.next:
		dbf	d6,.place

		; A nonzero prefix makes both cues significant, even for 00.
		lea	DPLC_HUD_Pairs(pc),a2
		add.w	d1,d1
		adda.w	d1,a2
		move.b	(a2)+,d2
		or.b	d2,d4
		beq.s	.single
		hudUpdateCell
		move.b	(a2),d2
.units:
		hudUpdateCell
		rts
.single:
		bsr.s	HUD_BlankCell
		move.b	(a2),d2
		bne.s	.units

HUD_BlankCell:
		cmpi.b	#HUD_Cue_Blank,(a4)+
		beq.s	.same
		move.b	#HUD_Cue_Blank,-1(a4)
		move.l	d0,4(a6)
		add.l	d5,d0
		bra.s	HUD_BlankDigit
.same:
		add.l	d5,d0
		rts

HUD_WriteDigit:
		movea.l	DPLC_HUD_Glyphs(pc,d2.w),a3
		hudCopyTile
		rts

HUD_BlankDigit:
		moveq	#0,d2
		rept	tile_size/4
		move.l	d2,(a6)
		endm
		rts

; ---------------------------------------------------------------------------
; M:SS.CC. The ones cue changes on every tick. A zero ones cue marks the
; nine frames that also change the tens digit. Frame zero is a new second.
HUD_UpdateFraction:
		add.w	d1,d1
		moveq	#0,d2
		move.b	DPLC_HUD_Frames+1(pc,d1.w),d2
		beq.s	.both
		cmpi.w	#59*2,d1
		bne.s	.ones
		cmpi.l	#HUD_TimeLimit,(v_time).w
		bne.s	.ones
		moveq	#9*4,d2			; last tick is 9:59.99
.ones:
		locVRAM	(ArtTile_HUD_Centiseconds+1)*tile_size,4(a6)
		bra.s	HUD_WriteDigit
.both:
		lea	DPLC_HUD_Frames(pc,d1.w),a2
		bra.w	HUD_WriteFraction

		include "mappings/spriteDPLC/HUD.asm"

HUD_100000:	dc.l 100000
HUD_10000:	dc.l 10000
HUD_1000:	dc.l 1000
HUD_100:	dc.l 100

; ---------------------------------------------------------------------------
; Explicit restores always redraw the full time. Normal rollovers only
; replace the minute and tens of seconds when their cues actually change.
HUD_Time:
		st	(HUD_Cue_Time).w
HUD_UpdateSecond:
		moveq	#0,d2
		move.b	(v_timemin).w,d2
		lsl.w	#2,d2
		cmp.b	(HUD_Cue_Time).w,d2
		beq.s	.seconds
		move.b	d2,(HUD_Cue_Time).w
		locVRAM	ArtTile_HUD_Time*tile_size,4(a6)
		bsr.w	HUD_WriteDigit
		st	(HUD_Cue_Time+2).w
.seconds:
		moveq	#0,d1
		move.b	(v_timesec).w,d1
		add.w	d1,d1
		lea	DPLC_HUD_Pairs(pc),a2
		adda.w	d1,a2
		move.b	(a2)+,d2
		cmp.b	(HUD_Cue_Time+2).w,d2
		beq.s	.units
		move.b	d2,(HUD_Cue_Time+2).w
		locVRAM	(ArtTile_HUD_Time+2)*tile_size,4(a6)
		bsr.w	HUD_WriteDigit
		bra.s	.seconds_end
.units:
		locVRAM	(ArtTile_HUD_Time+3)*tile_size,4(a6)
.seconds_end:
		move.b	(a2),d2
		bsr.w	HUD_WriteDigit
		lea	DPLC_HUD_Pairs+99*2(pc),a2
		cmpi.l	#HUD_TimeLimit,(v_time).w
		beq.s	HUD_WriteFraction
		lea	DPLC_HUD_Frames(pc),a2
		moveq	#0,d1
		move.b	(v_timecent).w,d1
		add.w	d1,d1
		adda.w	d1,a2
HUD_WriteFraction:
		locVRAM	ArtTile_HUD_Centiseconds*tile_size,4(a6)
		bra.s	HUD_WritePair

; Debug shows the sprite count in place of seconds.
ContScrCounter:
		lea	(vdp_data_port).l,a6
		locVRAM	ArtTile_Continue_Number*tile_size,4(a6)
HUD_Secs:
		lea	DPLC_HUD_Pairs(pc),a2
		add.w	d1,d1
		adda.w	d1,a2
HUD_WritePair:
		moveq	#0,d2
		move.b	(a2)+,d2
		bsr.w	HUD_WriteDigit
		move.b	(a2),d2
		bra.w	HUD_WriteDigit

; The two live cells sit one column apart in a two-tile-high name sprite.
HUD_Lives:
		moveq	#0,d1
		move.b	(v_lives).w,d1
		cmpi.w	#99,d1
		bls.s	.in_range
		moveq	#99,d1			; cap only the displayed value
.in_range:
		lea	DPLC_HUD_Pairs(pc),a2
		add.w	d1,d1
		adda.w	d1,a2
		locVRAM	(ArtTile_Lives_Counter+9)*tile_size,4(a6)
		moveq	#0,d2
		move.b	(a2)+,d2
		beq.s	.blank
		bsr.w	HUD_WriteDigit
		bra.s	.ones
.blank:
		bsr.w	HUD_BlankDigit
.ones:
		locVRAM	(ArtTile_Lives_Counter+11)*tile_size,4(a6)
		move.b	(a2),d2
		bra.w	HUD_WriteDigit

; ---------------------------------------------------------------------------

	if	AdvancedHandler=0
BusError:
		move.b	#2,(v_errortype).w
		bra.s	ErrorMsg_TwoAddresses
; ---------------------------------------------------------------------------

AddressError:
		move.b	#4,(v_errortype).w
		bra.s	ErrorMsg_TwoAddresses
; ---------------------------------------------------------------------------

IllegalInstr:
		move.b	#6,(v_errortype).w
		addq.l	#2,2(sp)
		bra.s	ErrorMessage
; ---------------------------------------------------------------------------

ZeroDivide:
		move.b	#8,(v_errortype).w
		bra.s	ErrorMessage
; ---------------------------------------------------------------------------

ChkInstr:
		move.b	#$A,(v_errortype).w
		bra.s	ErrorMessage
; ---------------------------------------------------------------------------

TrapvInstr:
		move.b	#$C,(v_errortype).w
		bra.s	ErrorMessage
; ---------------------------------------------------------------------------

PrivilegeViol:
		move.b	#$E,(v_errortype).w
		bra.s	ErrorMessage
; ---------------------------------------------------------------------------

Trace:
		move.b	#$10,(v_errortype).w
		bra.s	ErrorMessage
; ---------------------------------------------------------------------------

Line1010Emu:
		move.b	#$12,(v_errortype).w
		addq.l	#2,2(sp)
		bra.s	ErrorMessage
; ---------------------------------------------------------------------------

Line1111Emu:
		move.b	#$14,(v_errortype).w
		addq.l	#2,2(sp)
		bra.s	ErrorMessage
; ---------------------------------------------------------------------------

ErrorExcept:
		clr.b	(v_errortype).w
		bra.s	ErrorMessage
; ---------------------------------------------------------------------------

ErrorMsg_TwoAddresses:
		disable_ints
		addq.w	#2,sp
		move.l	(sp)+,(v_spbuffer).w
		addq.w	#2,sp
		movem.l	d0-sp,(v_regbuffer).w
		bsr.s	ShowErrorMsg
		move.l	2(sp),d0
		bsr.w	ShowErrAddress
		move.l	(v_spbuffer).w,d0
		bsr.w	ShowErrAddress
		bsr.w	ErrorWaitForC
		movem.l	(v_regbuffer).w,d0-sp
		enable_ints
		rte
; ---------------------------------------------------------------------------

ErrorMessage:
		disable_ints
		movem.l	d0-sp,(v_regbuffer).w
		bsr.s	ShowErrorMsg
		move.l	2(sp),d0
		bsr.s	ShowErrAddress
		bsr.w	ErrorWaitForC
		movem.l	(v_regbuffer).w,d0-sp
		enable_ints
		rte

; =============== S U B R O U T I N E =======================================


ShowErrorMsg:
		lea	(vdp_data_port).l,a6
		locVRAM	ArtTile_Error_Handler_Font*tile_size
		lea	Art_Text(pc),a0
		move.w	#bytesToWcnt(Art_Text_End-Art_Text),d1
.loadgfx:	move.w	(a0)+,(a6)
		dbf	d1,.loadgfx

		moveq	#0,d0
		move.b	(v_errortype).w,d0
		move.w	ErrorText(pc,d0.w),d0
		lea	ErrorText(pc,d0.w),a0
		locVRAM	vram_fg+$604

		moveq	#$13-1,d1
.showchars:	moveq	#0,d0
		move.b	(a0)+,d0
		addi.w	#-'0'+ArtTile_Error_Handler_Font,d0 ; rebase from ASCII to a VRAM index
		move.w	d0,(a6)
		dbf	d1,.showchars	; repeat for number of characters
		rts
; End of function ShowErrorMsg

; =============== S U B R O U T I N E =======================================


ShowErrAddress:
		move.w	#ArtTile_Error_Handler_Font+10,(a6)	; display "$" symbol
		moveq	#8-1,d2

ShowErrAddress_DigitLoop:
		rol.l	#4,d0
		bsr.s	ShowErrDigit
		dbf	d2,ShowErrAddress_DigitLoop
		rts
; End of function ShowErrAddress

; ---------------------------------------------------------------------------
ErrorText:
		dc.w .exception-ErrorText	; $00
		dc.w .bus-ErrorText		; $02
		dc.w .address-ErrorText		; $04
		dc.w .illinstruct-ErrorText	; $06
		dc.w .zerodivide-ErrorText	; $08
		dc.w .chkinstruct-ErrorText	; $0A
		dc.w .trapv-ErrorText		; $0C
		dc.w .privilege-ErrorText	; $0E
		dc.w .trace-ErrorText		; $10
		dc.w .line1010-ErrorText	; $12
		dc.w .line1111-ErrorText	; $14
; ---------------------------------------------------------------------------

; =============== S U B R O U T I N E =======================================


ShowErrDigit:
		move.w	d0,d1
		andi.w	#$F,d1
		cmpi.w	#$A,d1
		blo.s	ShowErrDigit_NoOverflow
		addq.w	#7,d1		; add 7 for characters A-F

ShowErrDigit_NoOverflow:
		addi.w	#ArtTile_Error_Handler_Font,d1
		move.w	d1,(a6)
		rts
; End of function ShowErrDigit


; =============== S U B R O U T I N E =======================================


ErrorWaitForC:
		jsr	(ReadJoypads).l
;		cmpi.b	#btnC,(v_jpadpress1).w	; is button C pressed? temporarily commented out
		cmpi.b	#btnC,(v_jpadhold1).w	; is button C held?
		bne.s	ErrorWaitForC		; if not, branch
		rts
; End of function ErrorWaitForC
; ---------------------------------------------------------------------------
ErrorText.exception:	dc.b "ERROR EXCEPTION    "
ErrorText.bus:		dc.b "BUS ERROR          "
ErrorText.address:	dc.b "ADDRESS ERROR      "
ErrorText.illinstruct:	dc.b "ILLEGAL INSTRUCTION"
ErrorText.zerodivide:	dc.b "@ERO DIVIDE        "
ErrorText.chkinstruct:	dc.b "CHK INSTRUCTION    "
ErrorText.trapv:	dc.b "TRAPV INSTRUCTION  "
ErrorText.privilege:	dc.b "PRIVILEGE VIOLATION"
ErrorText.trace:	dc.b "TRACE              "
ErrorText.line1010:	dc.b "LINE 1010 EMULATOR "
ErrorText.line1111:	dc.b "LINE 1111 EMULATOR "
		even
	endif
; ---------------------------------------------------------------------------
Art_HUD:	binclude	"art/uncompressed/HUD Numbers.bin"	; 0-9, A-F, colon and period
		even
Art_Text:	binclude	"art/uncompressed/Level select and Debug Mode text.bin"
Art_Text_End:	even
; ---------------------------------------------------------------------------

; ===========================================================================
; ---------------------------------------------------------------------------
; When debug mode is currently in use
; ---------------------------------------------------------------------------

		include	"_inc/Debug Mode.asm"


; ===========================================================================
; ---------------------------------------------------------------------------
; Subroutine to animate stage art
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; DynamicArtCues:
Animate_Tiles:
		moveq	#0,d0
		move.b	(Current_Zone).w,d0
		add.w	d0,d0
		add.w	d0,d0
		move.w	Offs_AniPLC(pc,d0.w),d1
		lea	Offs_AniFunc(pc,d1.w),a2
		move.w	Offs_AniFunc(pc,d0.w),d0
		jmp	Offs_AniFunc(pc,d0.w)
; End of function Animate_Tiles

; ---------------------------------------------------------------------------
; ZONE ANIMATION PROCEDURES AND SCRIPTS
;
; Each zone gets two entries in this jump table. The first entry points to the
; zone's animation procedure (usually Dynamic_Null, AKA none). The second points
; to the zone's animation script.
;
; Seems like stage IDs were already being shifted, since listings for $07-$0F
; can be found, alongside HPZ's art listed from $08 (its ID in the final).
; ---------------------------------------------------------------------------
Offs_AniFunc:	dc.w Dynamic_Normal-Offs_AniFunc	; GHZ
Offs_AniPLC:	dc.w AnimCue_GHZ-Offs_AniFunc		; GHZ
		dc.w Dynamic_Null-Offs_AniFunc		; LZ
		dc.w Dynamic_Null-Offs_AniFunc		; LZ
		dc.w Dynamic_Normal-Offs_AniFunc	; CPZ
		dc.w Animated_CPZ-Offs_AniFunc		; CPZ
		dc.w Animate_EHZ-Offs_AniFunc	; EHZ
		dc.w AnimCue_EHZ-Offs_AniFunc		; EHZ
		dc.w Dynamic_Normal-Offs_AniFunc	; HPZ
		dc.w AnimCue_HPZ-Offs_AniFunc		; HPZ
		dc.w Dynamic_Normal-Offs_AniFunc	; HTZ
		dc.w AnimCue_HTZ-Offs_AniFunc		; HTZ
		dc.w Dynamic_Null-Offs_AniFunc		; 06
		dc.w Dynamic_Null-Offs_AniFunc		; 06
		dc.w Dynamic_Null-Offs_AniFunc		; 07
		dc.w Dynamic_Null-Offs_AniFunc		; 07
		dc.w Animate_SMZ-Offs_AniFunc		; 08
		dc.w AnimCue_SMZ-Offs_AniFunc		; 08
		dc.w Dynamic_Null-Offs_AniFunc		; 09
		dc.w Dynamic_Null-Offs_AniFunc		; 09
		dc.w Dynamic_Null-Offs_AniFunc		; 0A
		dc.w Dynamic_Null-Offs_AniFunc		; 0A
		dc.w Dynamic_Null-Offs_AniFunc		; 0B
		dc.w Dynamic_Null-Offs_AniFunc		; 0B
		dc.w Dynamic_Null-Offs_AniFunc		; 0C
		dc.w Dynamic_Null-Offs_AniFunc		; 0C
		dc.w Dynamic_Null-Offs_AniFunc		; 0D
		dc.w Dynamic_Null-Offs_AniFunc		; 0D
		dc.w Dynamic_Null-Offs_AniFunc		; 0E
		dc.w Dynamic_Null-Offs_AniFunc		; 0E
		dc.w Animate_MMZ-Offs_AniFunc		; 0F
		dc.w AnimCue_MMZ1_Present-Offs_AniFunc	; 0F
; ===========================================================================

Dynamic_Null:
		rts
; ===========================================================================

Animate_EHZ:
		; The shared flower scripts run first. Act 2's private waterfall
		; uses the next counter without resetting or retiming those flowers.
		bsr.w	Dynamic_Normal
		cmpi.b	#1,(Current_Act).w
		bne.s	.return
		lea	AnimCue_EHZ2BG(pc),a2
		bra.w	Dynamic_Normal_AtCounter
.return:
		rts

Animate_MMZ:
		moveq	#0,d0
		move.b	(Current_Act).w,d0
		cmpi.b	#1,d0
		bhi.s	.return
		lsl.w	#2,d0
		add.b	(Current_Timezone).w,d0
		lsl.w	#2,d0
		movea.l	.scripts(pc,d0.w),a2
		bra.w	Dynamic_Normal
.return:
		rts
.scripts:
		dc.l AnimCue_MMZ1_Present,AnimCue_MMZ1_Past,AnimCue_MMZ1_GoodFuture,AnimCue_MMZ1_BadFuture
		dc.l AnimCue_MMZ2_Present,AnimCue_MMZ2_Past,AnimCue_MMZ2_GoodFuture,AnimCue_MMZ2_BadFuture

Animate_SMZ:
		cmpi.b	#1,(Current_Act).w	; indoor Act 2 reuses the smoke bank for Kemusi
		beq.w	Dynamic_Null

Dynamic_Normal:
		lea	(Anim_Counters).w,a3
Dynamic_Normal_AtCounter:			; also used by the S1 background's palette-clocked art
;.customCounters:
		move.w	(a2)+,d6	; Get number of scripts in list
		bmi.s	Dynamic_Normal_Scripts.exit	; If there's none, bail

; a2 = first script, a3 = its counter, d6 = number of scripts minus one.
Dynamic_Normal_Scripts:
.loop:
		subq.b	#1,(a3)		; Tick down frame duration
		bcc.s	.nextscript	; If frame isn't over, move on to next script

;.nextframe:
		moveq	#0,d0
		move.b	1(a3),d0	; Get current frame
		cmp.b	6(a2),d0	; Have we processed the last frame in the script?
		blo.s	.notlastframe
		moveq	#0,d0		; If so, reset to first frame
		move.b	d0,1(a3)	; ''
; loc_3FF48:
.notlastframe:
		addq.b	#1,1(a3)	; Consider this frame processed; set counter to next frame
		move.b	(a2),(a3)	; Set frame duration to global duration value
		bpl.s	.globalduration
		; If script uses per-frame durations, use those instead
		add.w	d0,d0
		move.b	9(a2,d0.w),(a3)	; Set frame duration to current frame's duration value
; loc_3FF56:
.globalduration:
; Prepare for DMA transfer
		; Get relative address of frame's art
		move.b	8(a2,d0.w),d0	; Get tile ID
		lsl.w	#5,d0		; Turn it into an offset
		; Get VRAM destination address
		move.w	4(a2),d2
		; Get ROM source address
		move.l	(a2),d1		; Get start address of animated tile art
		andi.l	#$FFFFFF,d1
		add.l	d0,d1		; Offset into art, to get the address of new frame
		; Get size of art to be transferred
		moveq	#0,d3
		move.b	7(a2),d3
		lsl.w	#4,d3		; Turn it into actual size (in words)
		; Use d1, d2 and d3 to queue art for transfer
		jsr	(QueueDMATransfer).l
; loc_3FF78:
.nextscript:
		move.b	6(a2),d0	; Get total size of frame data
		tst.b	(a2)		; Is per-frame duration data present?
		bpl.s	.globalduration2; If not, keep the current size; it's correct
		add.b	d0,d0		; Double size to account for the additional frame duration data
; loc_3FF82:
.globalduration2:
		addq.b	#1,d0
		andi.w	#$FE,d0		; Round to next even address, if it isn't already
		lea	8(a2,d0.w),a2	; Advance to next script in list
		addq.w	#2,a3		; Advance to next script's slot in a3 (usually Anim_Counters)
		dbf	d6,.loop
.exit:
		rts
; ===========================================================================
; ZONE ANIMATION SCRIPTS
;
; The Dynamic_Normal subroutine uses these scripts to reload certain tiles,
; thus animating them. All the relevant art must be uncompressed, because
; otherwise the subroutine would spend so much time waiting for the art to be
; decompressed that the VBLANK window would close before all the animating was done.
;
;    zoneanimdecl -1, Art_Flowers1, ArtTile_Art_Flowers1, 6, 2
;	-1			Global frame duration. If -1, then each frame will use its own duration, instead
;	ArtUnc_Flowers1		Source address
;	ArtTile_ArtUnc_Flowers1	Destination VRAM address
;	6			Number of frames
;	2			Number of tiles to load into VRAM for each frame
;
;    dc.b   0,$7F		; Start of the script proper
;	0			Tile ID of first tile in ArtUnc_Flowers1 to transfer
;	$7F			Frame duration. Only here if global duration is -1


AnimCue_GHZ:	zoneanimstart
		; Classic sunflower: two poses, sixteen active updates each.
		zoneanimdecl 15, Art_GHZFlowerLarge, ArtTile_GHZ_Big_Flower_1, 2, 16
		dc.b 0,16
		even
		; Purple flower: long end-pose holds with short transitions.
		zoneanimdecl -1, Art_GHZFlowerSmall, ArtTile_GHZ_Small_Flower, 4, 12
		dc.b 0,127,12,7,24,127,12,7
		even
		; Static stalk, loaded with the heads; refresh only every 256 updates.
		zoneanimdecl -1, Art_GHZFlowerStalk, ArtTile_GHZ_Flower_Stalk, 1, 4
		dc.b 0,255
		even
		; Only the 32x8 crest changes. The rows below use the cycling water tiles.
		zoneanimdecl 5, Art_GHZWaterfallTop, ArtTile_GHZ_Waterfall, 2, 4
		dc.b 0,4
		even
		zoneanimend

; EHZ uses its grouped P3 ramp; HTZ keeps the original pixel encodings.
AnimCue_EHZ:	zoneanimstart
		; Flowers
		zoneanimdecl	-1,	Art_EHZFlowers1, ArtTile_Art_Flowers1, 6, 2
		dc.b	0,$7F		; Start of the script proper
		dc.b	2,$13
		dc.b	0,  7
		dc.b	2,  7
		dc.b	0,  7
		dc.b	2,  7
		even
		; Flowers
		zoneanimdecl	-1,	Art_EHZFlowers2, ArtTile_Art_Flowers2, 8, 2
		dc.b	2,$7F
		dc.b	0, $B
		dc.b	2, $B
		dc.b	0, $B
		dc.b	2,  5
		dc.b	0,  5
		dc.b	2,  5
		dc.b	0,  5
		even
		; Flowers
		zoneanimdecl	7,	Art_EHZFlowers3, ArtTile_Art_Flowers3, 2, 2
		dc.b	0
		dc.b	2
		even
		; Flowers
		zoneanimdecl	-1,	Art_EHZFlowers4, ArtTile_Art_Flowers4, 8, 2
		dc.b	0,$7F
		dc.b	2,  7
		dc.b	0,  7
		dc.b	2,  7
		dc.b	0,  7
		dc.b	2, $B
		dc.b	0, $B
		dc.b	2, $B
		even
		; Pulsing thing against checkered background
		zoneanimdecl	1,	Art_EHZPulseBall, ArtTile_Art_EHZPulseBall, 6, 2
		dc.b	0,  2
		dc.b	4,  6
		dc.b	4,  2
		even
		zoneanimend

AnimCue_EHZ2BG:	zoneanimstart
		zoneanimdecl	8,	Art_EHZ2BGWaterfall, ArtTile_EHZ2_BGWaterfall, 3, ArtTile_EHZ2_BGWaterfall_Count
		dc.b	ArtTile_EHZ2_BGWaterfall_Count,ArtTile_EHZ2_BGWaterfall_Count*2,0
		even
		zoneanimend

AnimCue_HTZ:	zoneanimstart
		; Flowers
		zoneanimdecl -1, Art_Flowers1, ArtTile_Art_Flowers1, 6, 2
		dc.b   0,$7F		; Start of the script proper
		dc.b   2,$13
		dc.b   0,  7
		dc.b   2,  7
		dc.b   0,  7
		dc.b   2,  7
		even
		; Flowers
		zoneanimdecl -1, Art_Flowers2, ArtTile_Art_Flowers2, 8, 2
		dc.b   2,$7F
		dc.b   0, $B
		dc.b   2, $B
		dc.b   0, $B
		dc.b   2,  5
		dc.b   0,  5
		dc.b   2,  5
		dc.b   0,  5
		even
		; Flowers
		zoneanimdecl 7, Art_Flowers3, ArtTile_Art_Flowers3, 2, 2
		dc.b   0
		dc.b   2
		even
		; Flowers
		zoneanimdecl -1, Art_Flowers4, ArtTile_Art_Flowers4, 8, 2
		dc.b   0,$7F
		dc.b   2,  7
		dc.b   0,  7
		dc.b   2,  7
		dc.b   0,  7
		dc.b   2, $B
		dc.b   0, $B
		dc.b   2, $B
		even
		; Pulsing thing against checkered background
		zoneanimdecl 1, Art_HTZPulseBall, ArtTile_Art_EHZPulseBall, 6, 2
		dc.b   0,  2
		dc.b   4,  6
		dc.b   4,  2
		even
		zoneanimend

Animated_CPZ:	zoneanimstart
		; Animated background section in CPZ and DEZ
		zoneanimdecl 4, Art_CPZAnimBGPlates, ArtTile_ArtUnc_CPZAnimBack, 8, 2
		dc.b   0
		dc.b   2
		dc.b   4
		dc.b   6
		dc.b   8
		dc.b  $A
		dc.b  $C
		dc.b  $E
		even
	zoneanimend



AnimCue_HPZ:	zoneanimstart
		; Pulsing orb from HPZ
		zoneanimdecl 8, Art_HPZPulseOrb, ArtTile_Art_HPZPulseOrb_1, 6, 8
		dc.b   0
		dc.b   0
		dc.b   8
		dc.b $10
		dc.b $10
		dc.b   8
		even
		; Pulsing orb from HPZ
		zoneanimdecl 8, Art_HPZPulseOrb, ArtTile_Art_HPZPulseOrb_2, 6, 8
		dc.b   8
		dc.b $10
		dc.b $10
		dc.b   8
		dc.b   0
		dc.b   0
		even
		; Pulsing orb from HPZ
		zoneanimdecl 8, Art_HPZPulseOrb, ArtTile_Art_HPZPulseOrb_3, 6, 8
		dc.b $10
		dc.b   8
		dc.b   0
		dc.b   0
		dc.b   8
		dc.b $10
		even
		zoneanimend

AnimCue_SMZ:	zoneanimstart
		; Smoke vent 1
AnimCue_SMZ_Vent1:
		zoneanimdecl	-1, Art_SMZSmoke, ArtTile_SMZ_Smoke1, 8, 12
		dc.b	$54,$B3
		dc.b	0,7
		dc.b	$C,7
		dc.b	$18,7
		dc.b	$24,7
		dc.b	$30,7
		dc.b	$3C,7
		dc.b	$48,7
		even
		; Smoke vent 2
AnimCue_SMZ_Vent2:
		zoneanimdecl	-1, Art_SMZSmoke, ArtTile_SMZ_Smoke2, 8, 12
		dc.b	$54,$77
		dc.b	0,7
		dc.b	$C,7
		dc.b	$18,7
		dc.b	$24,7
		dc.b	$30,7
		dc.b	$3C,7
		dc.b	$48,7
		even
		zoneanimend

; ---------------------------------------------------------------------------
		include "_inc/Metallic Madness Animation Data.asm"
		include "_inc/Metallic Madness 2 Animation Data.asm"

; These subroutines are yet to be properly implemented
; ---------------------------------------------------------------------------
; =============== S U B R O U T I N E =======================================


AfterBoss_Cleanup:
		moveq	#0,d0
		lea	(Current_ZoneAndAct).w,a1
		ror.b	#2,d0
		lsr.w	#5,d0
		adda.w	(a1,d0.w),a1
		move.w	AfterBoss_Index(pc,d0.w),d0
		jmp	AfterBoss_Index(pc,d0.w)
; End of function AfterBoss_Cleanup

; ---------------------------------------------------------------------------
AfterBoss_Index:
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
		dc.w AfterBoss_None-AfterBoss_Index
; ---------------------------------------------------------------------------
; Kept as examples
AfterBoss_AIZ1:
	;	lea	(Pal_AIZ).l,a1
		lea	(Pal_GHZ).l,a1
		lea	(v_palette_line_2).w,a2
		moveq	#bytesToLcnt(v_palette_end-v_palette_line_2),d0

.loop:
		move.l	(a1)+,(a2)+
		dbf	d0,.loop
		rts
; ---------------------------------------------------------------------------

AfterBoss_AIZ2:
	;	lea	(Pal_AIZFire).l,a1
		jsr	(PalLoad_Line1).l
	;	lea	PLC_AfterMiniboss_AIZ(pc),a1
		jmp	(LoadPLC_Raw).l
; ---------------------------------------------------------------------------

AfterBoss_MGZ:
	;	lea	PLC_MonitorsSpikesSprings(pc),a1
		jmp	(LoadPLC_Raw).l
; ---------------------------------------------------------------------------

AfterBoss_None:
		rts
; ---------------------------------------------------------------------------

; =============== S U B R O U T I N E =======================================


PalLoad_Line1:
		lea	(v_palette_line_2).w,a2
		moveq	#bytesToLcnt(palette_line_size),d0

.loop:
		move.l	(a1)+,(a2)+
		dbf	d0,.loop
		rts
; End of function PalLoad_Line1

; =============== S U B R O U T I N E =======================================


PalLoad_Water_Line1:
		lea	(v_palette_water_line_2).w,a2
		moveq	#bytesToLcnt(palette_line_size),d0

.loop:
		move.l	(a1)+,(a2)+
		dbf	d0,.loop
		rts
; End of function PalLoad_Water_Line1

; =============== S U B R O U T I N E =======================================


Set_IndexedVelocity:
		moveq	#0,d1
		move.w	obSubtype(a0),d1
		add.w	d1,d1
		add.w	d1,d0
		lea	Obj_VelocityIndex(pc,d0.w),a1
		move.w	(a1)+,obVelX(a0)
		move.w	(a1)+,obVelY(a0)
		btst	#0,obRender(a0)
		beq.s	.noflip
		neg.w	obVelX(a0)

.noflip:
		rts
; End of function Set_IndexedVelocity

; ---------------------------------------------------------------------------
Obj_VelocityIndex:
		dc.w  -$100, -$100	; 0
		dc.w   $100, -$100	; 2
		dc.w  -$200, -$200	; 4
		dc.w   $200, -$200	; 6
		dc.w  -$300, -$200	; 8
		dc.w   $300, -$200	;$A
		dc.w  -$200, -$200	;$C
		dc.w      0, -$200	;$E
		dc.w  -$400, -$300	;$10
		dc.w   $400, -$300	;$12
		dc.w   $300, -$300	;$14
		dc.w  -$400, -$300	;$16
		dc.w   $400, -$300	;$18
		dc.w  -$200, -$200	;$1A
		dc.w   $200, -$200	;$1C
		dc.w      0, -$100	;$1E
		dc.w   -$40, -$700	;$20
		dc.w   -$80, -$700	;$22
		dc.w  -$180, -$700	;$24
		dc.w  -$100, -$700	;$26
		dc.w  -$200, -$700	;$28
		dc.w  -$280, -$700	;$2A
		dc.w  -$300, -$700	;$2C
		dc.w      0, -$100	;$2E
		dc.w  -$100, -$100	;$30
		dc.w   $100, -$100	;$32
		dc.w  -$200, -$100	;$34
		dc.w   $200, -$100	;$36
		dc.w  -$200, -$200	;$38
		dc.w   $200, -$200	;$3A
		dc.w  -$300, -$200	;$3C
		dc.w   $300, -$200	;$3E
		dc.w  -$300, -$300	;$40
		dc.w   $300, -$300	;$42
		dc.w  -$400, -$300	;$44
		dc.w   $400, -$300	;$46
		dc.w  -$200, -$300	;$48
		dc.w   $200, -$300	;$4A

; =============== S U B R O U T I N E =======================================


Find_SonicTails8Way:
		bsr.w	Find_SonicTails		; This routine seems bugged slightly. Shouldn't the first two cmpi instructions look at d3 and not d2?
		cmp.w	d2,d3
		beq.s	loc_853E2
		bhi.s	loc_853BC
		swap	d3			; If Y distance is closer to object
		clr.w	d3
		divu.w	d2,d3
		tst.w	d0
		beq.s	loc_853AE
		cmpi.w	#$8000,d2	; If Y was closer and Sonic is to right of object
		blo.s	loc_853FE
		tst.w	d0
		beq.s	loc_853FA
		bra.w	loc_85402
; ---------------------------------------------------------------------------

loc_853AE:
		cmpi.w	#$8000,d2	; If Y was closer and Sonic is to left of object
		blo.s	loc_8540E
		tst.w	d1
		bne.s	loc_8540A
		bra.w	loc_85412
; ---------------------------------------------------------------------------

loc_853BC:
		swap	d2			; If X distance is closer to object
		clr.w	d2
		divu.w	d3,d2
		tst.w	d1
		bne.s	loc_853D4
		cmpi.w	#$8000,d2
		blo.s	loc_853F6
		tst.w	d0
		bne.s	loc_853FA
		bra.w	loc_85412
; ---------------------------------------------------------------------------

loc_853D4:
		cmpi.w	#$8000,d2
		blo.s	loc_85406
		tst.w	d0
		bne.s	loc_85402
		bra.w	loc_8540A
; ---------------------------------------------------------------------------

loc_853E2:
		tst.w	d0				; If X and Y distance are identical
		beq.s	loc_853EE
		tst.w	d1
		beq.s	loc_853FA
		bra.w	loc_85402
; ---------------------------------------------------------------------------

loc_853EE:
		tst.w	d1
		bne.s	loc_8540A
		bra.w	loc_85412
; ---------------------------------------------------------------------------

loc_853F6:
		moveq	#0,d4
		rts
; ---------------------------------------------------------------------------

loc_853FA:
		moveq	#1,d4
		rts
; ---------------------------------------------------------------------------

loc_853FE:
		moveq	#2,d4
		rts
; ---------------------------------------------------------------------------

loc_85402:
		moveq	#3,d4
		rts
; ---------------------------------------------------------------------------

loc_85406:
		moveq	#4,d4
		rts
; ---------------------------------------------------------------------------

loc_8540A:
		moveq	#5,d4
		rts
; ---------------------------------------------------------------------------

loc_8540E:
		moveq	#6,d4
		rts
; ---------------------------------------------------------------------------

loc_85412:
		moveq	#7,d4
		rts
; End of function Find_SonicTails8Way


; =============== S U B R O U T I N E =======================================


Set_VelocityXTrackSonic:
		lea	(v_player).w,a1
		bsr.w	Find_OtherObject
		bclr	#0,obRender(a0)
		tst.w	d0
		beq.s	loc_85430
		neg.w	d4
		bset	#0,obRender(a0)

loc_85430:
		move.w	d4,obVelX(a0)
		rts
; End of function Set_VelocityXTrackSonic


; =============== S U B R O U T I N E =======================================


Chase_Object:
		move.w	d0,d2			; d0 = Maximum speed
		neg.w	d2
		move.w	d1,d3			; d1 = acceleration
		move.w	obX(a0),d4
		cmp.w	obX(a1),d4
		seq	d5
		beq.s	loc_8545E
		bcs.s	loc_8544C
		neg.w	d1

loc_8544C:
		move.w	obVelX(a0),d4
		add.w	d1,d4
		cmp.w	d2,d4
		blt.s	loc_8545E
		cmp.w	d0,d4
		bgt.s	loc_8545E
		move.w	d4,obVelX(a0)

loc_8545E:
		move.w	obY(a0),d4
		cmp.w	obY(a1),d4
		beq.s	loc_85480
		bcs.s	loc_8546C
		neg.w	d3

loc_8546C:
		move.w	obVelY(a0),d4
		add.w	d3,d4
		cmp.w	d2,d4
		blt.s	locret_8547E
		cmp.w	d0,d4
		bgt.s	locret_8547E
		move.w	d4,obVelY(a0)

locret_8547E:
		rts
; ---------------------------------------------------------------------------

loc_85480:
		tst.b	d5
		beq.s	locret_8547E
		clr.w	obVelX(a0)
		clr.w	obVelY(a0)
		rts
; End of function Chase_Object


; =============== S U B R O U T I N E =======================================


Chase_ObjectXOnly:
		move.w	d0,d2
		neg.w	d2
		move.w	obX(a1),d3
		move.b	child_dx(a0),d4
		ext.w	d4
		add.w	d4,d3
		cmp.w	obX(a0),d3
		bhs.s	loc_854A6
		neg.w	d1

loc_854A6:
		move.w	obVelX(a0),d3
		add.w	d1,d3
		cmp.w	d2,d3
		blt.s	locret_854B8
		cmp.w	d0,d3
		bgt.s	locret_854B8
		move.w	d3,obVelX(a0)

locret_854B8:
		rts
; End of function Chase_ObjectXOnly


; =============== S U B R O U T I N E =======================================


Chase_ObjectYOnly:
		move.w	d0,d2
		neg.w	d2
		move.w	obY(a1),d3
		move.b	child_dy(a0),d4
		ext.w	d4
		add.w	d4,d3
		cmp.w	obY(a0),d3
		bhs.s	loc_854D2
		neg.w	d1

loc_854D2:
		move.w	obVelY(a0),d3
		add.w	d1,d3
		cmp.w	d2,d3
		blt.s	locret_854E4
		cmp.w	d0,d3
		bgt.s	locret_854E4
		move.w	d3,obVelY(a0)

locret_854E4:
		rts
; End of function Chase_ObjectYOnly

; ---------------------------------------------------------------------------

Chase_ObjectXY:
		move.w	d0,d2
		neg.w	d2
		move.w	d1,d3
		move.w	obX(a1),d6
		move.b	child_dx(a0),d4
		ext.w	d4
		add.w	d4,d6
		cmp.w	obX(a0),d6
		seq	d5
		beq.s	loc_85516
		bcc.s	loc_85504
		neg.w	d1

loc_85504:
		move.w	obVelX(a0),d4
		add.w	d1,d4
		cmp.w	d2,d4
		blt.s	loc_85516
		cmp.w	d0,d4
		bgt.s	loc_85516
		move.w	d4,obVelX(a0)

loc_85516:
		move.w	obY(a1),d6
		move.b	child_dy(a0),d4
		ext.w	d4
		add.w	d4,d6
		cmp.w	obY(a0),d6
		beq.s	loc_85540
		bcc.s	loc_8552C
		neg.w	d3

loc_8552C:
		move.w	obVelY(a0),d4
		add.w	d3,d4
		cmp.w	d2,d4
		blt.s	locret_8553E
		cmp.w	d0,d4
		bgt.s	locret_8553E
		move.w	d4,obVelY(a0)

locret_8553E:
		rts
; ---------------------------------------------------------------------------

loc_85540:
		tst.b	d5
		beq.s	locret_8553E
		clr.w	obVelX(a0)
		clr.w	obVelY(a0)
		rts

; =============== S U B R O U T I N E =======================================


Find_SonicTails:
		moveq	#0,d0			; d0 = 0 if Sonic/Tails is left of object, 2 if right of object
		lea	(v_player).w,a1
		move.w	obX(a0),d2
		sub.w	obX(a1),d2
		bpl.s	+
		neg.w	d2
		addq.w	#2,d0
+
		moveq	#0,d1			; d1 = 0 if Sonic/Tails is above object, 2 if below object
		lea	(v_player2).w,a2
		move.w	obX(a0),d3
		sub.w	obX(a2),d3
		bpl.s	+
		neg.w	d3
		addq.w	#2,d1
+
		cmp.w	d3,d2
		bls.s	+
		movea.l	a2,a1
		move.w	d1,d0
		move.w	d3,d2
+
		moveq	#0,d1
		move.w	obY(a0),d3
		sub.w	obY(a1),d3
		bpl.s	+
		neg.w	d3
		addq.w	#2,d1
+
		rts
; End of function Find_SonicTails

; =============== S U B R O U T I N E =======================================


Find_OtherObject:
		moveq	#0,d0			; d0 = 0 if other object is left of calling object, 2 if right of it
		move.w	obX(a0),d2
		sub.w	obX(a1),d2
		bpl.s	+
		neg.w	d2
		addq.w	#2,d0
+
		moveq	#0,d1			; d1 = 0 if other object is above calling object, 2 if below it
		move.w	obY(a0),d3
		sub.w	obY(a1),d3
		bpl.s	+
		neg.w	d3
		addq.w	#2,d1
+
		rts
; End of function Find_OtherObject

; =============== S U B R O U T I N E =======================================


Change_FlipX:
		bclr	#0,obRender(a0)
		tst.w	d0
		beq.s	+
		bset	#0,obRender(a0)
+
		rts
; End of function Change_FlipX


; =============== S U B R O U T I N E =======================================


Change_FlipXWithVelocity:
		bclr	#0,obRender(a0)
		tst.w	obVelX(a0)
		bmi.s	+
		bset	#0,obRender(a0)
+
		rts
; End of function Change_FlipXWithVelocity


; =============== S U B R O U T I N E =======================================

Change_FlipXUseParent:
		bclr	#0,obRender(a0)
		movea.w	obParent3(a0),a1	; this doesn't exist yet; as object
		btst	#0,obRender(a1)		; variables end at $3F in this game
		beq.s	+
		bset	#0,obRender(a0)
+
		rts
; End of function Change_FlipXUseParent

; =============== S U B R O U T I N E =======================================




; ===========================================================================
; ---------------------------------------------------------------------------
; S2 sound driver (Kosinski+)
; ---------------------------------------------------------------------------
Snd_Driver:
	save
	include "s2.sounddriver.asm" ; CPU Z80
	restore
		padding off
	!org (Snd_Driver+Size_of_Snd_driver_guess) ; don't worry; I know what I'm doing


Snd_Driver_End:
; ---------------------------------------------------------------------------
; Level metadata and ordinary art.
; ---------------------------------------------------------------------------
		include	"_inc/LevelHeaders.asm"
	if	TimeTravel=1
		include	"_inc/LevelHeaders_Past.asm"
		include	"_inc/LevelHeaders_GF.asm"
		include	"_inc/LevelHeaders_BF.asm"
	endif
		include	"_inc/Pattern Load Cues.asm"
Nem_SegaLogo:	binclude "art/nemesis/Sega Logo (JP1).nem"
		even
Nem_HUD:	binclude "art/nemesis/HUD.nem"
		even
Kosp_Title:		binclude	"art/kosinski/level/8x8 - Title.kosp"	; S2 Final emblem, rim and retained copyright
		even
Kosp_MenuFont:	binclude	"art/kosinski/level/Menu Font.kosp"
		even
Kosp_BSTallyFont:	binclude	"art/kosinski/level/Blue Spheres Tally.kosp"
		even
Kosp_TitleBackgroundArt:	binclude	"art/kosinski/level/8x8 - Title Background.kosp"
		even
Kosp_TitleCharacters:	binclude	"art/kosinski/level/Title Sonic and Tails.kosp"
			even
; ---------------------------------------------------------------------------
; Misc. compressed data - Tilemaps
; ---------------------------------------------------------------------------
		; enigma assets seem to be even by default?
Eni_SegaLogo:	binclude	"tilemaps/Sega Logo (JP1).eni"
Eni_TitleMap:	binclude	"tilemaps/Title Emblem.eni"
Kosp_TitleBg1:	binclude	"tilemaps/Title Background - 1.kosp"
Kosp_TitleBg2:	binclude	"tilemaps/Title Background - 2.kosp"
; ---------------------------------------------------------------------------
; Green Hill Zone stage assets
; ---------------------------------------------------------------------------
Nem_Stalk:	binclude	"art/nemesis/GHZ Flower Stalk.nem"
		even
Nem_Swing:	binclude	"art/nemesis/GHZ Swinging Platform.nem"
		even
Nem_GHZ_Bridge:	binclude	"art/nemesis/GHZ Bridge.nem"
		even
Nem_GHZ_Ball:	binclude	"art/nemesis/GHZ Giant Ball.nem"
		even
Nem_GHZ_Rock:	binclude	"art/nemesis/GHZ Purple Rock.nem"
		even
Nem_GHZ_BWall:	binclude	"art/nemesis/GHZ Breakable Wall.nem"
		even
Nem_GHZ_SWall:	binclude	"art/nemesis/GHZ Edge Wall.nem"
		even
; ---------------------------------------------------------------------------
; Rustic Ruins Zone stage assets
; ---------------------------------------------------------------------------
Kospm_CPZTilt:	binclude	"art/moduled kosinski/CPZ Tilt.kospm"
		even
Kospm_CPZObjects:	binclude	"art/moduled kosinski/CPZ Objects.kospm"
		even
Kospm_FlapDoor:	binclude	"art/moduled kosinski/Flapping Door.kospm"
		even
Kospm_LzWheel:	binclude	"art/moduled kosinski/LZ conveyor.kospm"
		even
Art_Harpoon:	binclude	"art/uncompressed/LZ Harpoon.unc"
Art_Harpoon_End:
		if Art_Harpoon_End-Art_Harpoon<>ArtTile_LZ_Harpoon_Count*32
		fatal "Harpoon art size mismatch"
		endif
		even
; ---------------------------------------------------------------------------
; Ancient Workbench Zone stage assets
; ---------------------------------------------------------------------------
Nem_CPZ_Platform1:	binclude	"art/nemesis/CPZ Floating Platform.nem"
		even
Nem_BlueBalls:	binclude	"art/nemesis/Blue Balls.nem"
		even
; ---------------------------------------------------------------------------
; Emerald Hill Zone stage assets
; ---------------------------------------------------------------------------
Nem_EHZ_Waterfall:	binclude	"art/nemesis/Waterfall tiles.nem"
			even
Nem_EHZ_Bridge:		binclude	"art/nemesis/EHZ bridge.nem"
			even

; ---------------------------------------------------------------------------
; Hidden Palace Zone stage assets
; ---------------------------------------------------------------------------
Nem_HPZ_Bridge:		binclude	"art/nemesis/HPZ bridge.nem"
			even
Nem_HPZ_Waterfall:	binclude	"art/nemesis/HPZ waterfall.nem"
			even
Nem_HPZ_Emerald:	binclude	"art/nemesis/HPZ Emerald.nem"
			even
Nem_HPZ_Platform:	binclude	"art/nemesis/HPZ Platform.nem"
			even
Nem_HPZ_PulsingBall:	binclude	"art/nemesis/HPZ Pulsing Ball.nem"
			even
Nem_HPZ_Various:	binclude	"art/nemesis/HPZ Various.nem"
			even
; ---------------------------------------------------------------------------
; Hill Top Zone stage assets
; ---------------------------------------------------------------------------
Nem_HTZ_Lift:		binclude	"art/nemesis/HTZ zip-line platform.nem"
			even
Nem_HTZ_AutomaticDoor:	binclude	"art/nemesis/HTZ Autodoor.nem"
			even
Nem_Seesaw:		binclude	"art/nemesis/Seesaw.nem"
			even
; ---------------------------------------------------------------------------
; Scrap Madness Zone stage assets
; ---------------------------------------------------------------------------
Art_MechaSonic:	binclude "art/uncompressed/Mecha Sonic.unc"
		even
Kospm_MechaEffects:	binclude "art/moduled kosinski/Mecha Sonic effects.kospm"
		even
Nem_Swing2:		binclude	"art/nemesis/SLZ Swinging Platform.nem"
			even

Nem_MorphingPlatform:	binclude	"art/nemesis/Morphing Orbs.nem"
			even
; ---------------------------------------------------------------------------
; Palette data
; ---------------------------------------------------------------------------
Pal_SegaBG:	binclude	"palette/Sega Background.bin"
		even
Pal_Title:
Pal_TitleBackground:	binclude	"palette/Title Background.bin"
Pal_TitleForeground:	binclude	"palette/Title Foreground.bin"
		even
Pal_LevelSel:	binclude	"palette/Level Select.bin"
		even
Pal_SonicTails:	binclude	"palette/SonicAndTails.bin"
		even
; Loaded with Pal_SonicTails for title cards, as Sonic 2 loads two lines.
; Only the ACT-number yellow is needed before the level palette is available.
Pal_TitleCardYellow:
		dc.l	0,0,0,0,0,0
		dc.w	0,$0EE,$088,$044
		if Pal_TitleCardYellow-Pal_SonicTails<>palette_line_size
			fatal "Title-card palette must follow the player palette"
		endif
Pal_MechaSonic:	binclude	"palette/Mecha Sonic.bin"
		even
Pal_GHZ:	binclude	"palette/GHZ.bin"
		even
Pal_LZ:		binclude	"palette/LZ.bin"
		even
Pal_CPZWater:	binclude	"palette/CPZ Water.bin"
		even
Pal_CPZ:	binclude	"palette/CPZ.bin"
		even
Pal_EHZ:	binclude	"palette/EHZ.bin"
		even
Pal_EHZ2_PP:	binclude "palette/EHZ2 PP.bin"
		even
Pal_HPZ:	binclude	"palette/HPZ.bin"
		even
Pal_HTZ:	binclude	"palette/HTZ.bin"
		even
Pal_MTZ:	binclude	"palette/MTZ.bin"
		even
Pal_LZ4:	binclude	"palette/LZ4.bin"
		even
Pal_MMZ2_Present:	binclude "palette/MMZ2 Present.bin"
		even
Pal_MMZ2_Past:	binclude "palette/MMZ2 Past.bin"
		even
Pal_MMZ2_GoodFuture:	binclude "palette/MMZ2 Good Future.bin"
		even
Pal_MMZ2_BadFuture:	binclude "palette/MMZ2 Bad Future.bin"
		even
Pal_MMZ1_Present:	binclude	"palette/MMZ1 Present.bin"
		even
Pal_MMZ1_Past:	binclude	"palette/MMZ1 Past.bin"
		even
Pal_MMZ1_GoodFuture:	binclude	"palette/MMZ1 Good Future.bin"
		even
Pal_MMZ1_BadFuture:	binclude	"palette/MMZ1 Bad Future.bin"
		even
Pal_SMZ1:	binclude	"palette/SMZ1.bin"
		even
Pal_SMZ2:	binclude	"palette/SMZ2.bin"
		even
Pal_LZ4Water:	binclude	"palette/LZ4 Underwater.bin"
		even
Pal_GHZ4Water:	binclude	"palette/GHZ4 Underwater.bin"
		even
Pal_GHZ4WaterCyc: binclude "palette/GHZ4 Underwater Cycle.bin"
		even
Pal_LZWater:	binclude "palette/LZ Underwater.bin"
		even
Pal_HPZWater:	binclude	"palette/HPZ Underwater.bin"
		even
Pal_HPZSonWat:	binclude	"palette/HPZ Sonic Underwater.bin"
		even
Pal_LZSonWater:	binclude	"palette/LZ Sonic Underwater.bin"
		even
Pal_SBZSonWat:	binclude	"palette/LZ4 Sonic Underwater.bin"
		even
Pal_Special:	binclude	"palette/Special Stage.bin"
		even
Pal_SSResult:	binclude	"palette/Special Stage Results.bin"
		even
Pal_S1Continue:	binclude	"palette/Continue Screen.bin"
		even
Pal_S1Ending:	binclude	"palette/Ending.bin"
		even
Pal_MechaFlash1:	binclude "palette/Mecha Sonic Flash 1.bin"
		even
Pal_MechaFlash2:	binclude "palette/Mecha Sonic Flash 2.bin"
		even

	include "sound/musicinfo.gen.asm"
	include "sound/musicdata.gen.asm"

; Any compressed art left after the early bank gaps uses ordinary ROM space.
	PackSoundBankArt 0
; ---------------------------------------------------------------------------
; Compressed misc. graphics - Level placeholders
; ---------------------------------------------------------------------------
	;	align	$1000
; ---------------------------------------------------------------------------
; Compressed graphics - enemies
; ---------------------------------------------------------------------------
		; Keep each independently addressed module archive word aligned.
; Shared fireball art.
Kospm_Fireballs:	binclude	"art/moduled kosinski/Fireballs.kospm"
			even
Kospm_Anton:	binclude "art/moduled kosinski/Anton.kospm"
		even
Art_BadnikSmoke:	binclude "art/uncompressed/Badnik Smoke.unc"
		even

Nem_Sparkles:	binclude	"art/nemesis/Ring Sparkles.nem"
		even
Kospm_MonitorBodies:	binclude "art/moduled kosinski/Monitor bodies.kospm"
		even
Kospm_Lamppost:	binclude "art/moduled kosinski/Lamppost.kospm"
		even
Nem_Wheel:	binclude	"art/nemesis/Wheel carrier.nem"
		even
Kospm_MMZ_CrusherFloor:
		binclude "art/moduled kosinski/MMZ Crusher and floor.kospm"
		even
Kospm_MMZ_MechaBu:
		binclude "art/moduled kosinski/MMZ Mecha-Bu.kospm"
		even
Kospm_MMZ_TimePostHeads:
		binclude "art/moduled kosinski/MMZ Time post heads.kospm"
		even
Kospm_MMZ_Generator:
		binclude "art/moduled kosinski/MMZ Generator.kospm"
		even
Kospm_MMZ_GeneratorPast:
		binclude "art/moduled kosinski/MMZ Generator Past.kospm"
		even
Kospm_MMZ1_Platforms:
		binclude "art/moduled kosinski/MMZ1 Platforms.kospm"
		even
Kospm_MMZ1_SawsSeesaw:
		binclude "art/moduled kosinski/MMZ1 Saws and seesaw.kospm"
		even
Kospm_MMZ1_SawsSeesawGoodFuture:
		binclude "art/moduled kosinski/MMZ1 Saws and seesaw Good Future.kospm"
		even
Kospm_MMZ1_Enemies:
		binclude "art/moduled kosinski/MMZ1 Enemies.kospm"
		even
Kospm_MMZ2_EmittersDoors:
		binclude "art/moduled kosinski/MMZ2 Emitters and doors.kospm"
		even
Kospm_MMZ2_BombCrushers:
		binclude "art/moduled kosinski/MMZ2 Bomb and crushers.kospm"
		even
Kospm_MMZ2_DangoDoors:
		binclude "art/moduled kosinski/MMZ2 Dango and doors.kospm"
		even
Art_TwinWalker:
		binclude "art/uncompressed/MMZ2 Twin Walker.unc"
Art_TwinWalker_End:
		even

Nem_MM_Propeller:
		binclude	"art/nemesis/MM Propeller.nem"
		even
Nem_Springs:	binclude	"art/nemesis/Springs.nem"
		even
; S3&K side and floor spikes, remapped to the shared player palette.
Kospm_Spikes:	binclude "art/moduled kosinski/Spikes.kospm"
		even
Nem_Bumper:	binclude	"art/nemesis/Bumper.nem"
		even
Nem_PlatformButton: binclude "art/nemesis/Platform button.nem"
		even
Nem_Button:	binclude	"art/nemesis/Button.nem"
		even
Art_Water_Surface:	binclude	"art/uncompressed/Water Surface.unc"
		even
		even
Nem_WaterBubbles:
		binclude	"art/nemesis/Water bubbles.nem"
		even
Nem_GameOver:	binclude	"art/nemesis/Game Over.nem"
		even
; ---------------------------------------------------------------------------
; Compressed graphics - Bosses and explosions
; ---------------------------------------------------------------------------
Kospm_OldEggPod:	binclude "art/moduled kosinski/Old Eggpod.kospm"
		even
Kospm_EggmanFace:	binclude "art/moduled kosinski/Eggman face.kospm"
		even
Kospm_EggRoboHead:	binclude "art/moduled kosinski/Egg Robo head.kospm"
		even
Kospm_FzEggman:	binclude "art/moduled kosinski/Boss - Eggman after FZ Fight.kospm" ; damaged cockpit, reserved for FZ
		even
Nem_Eggman:	binclude	"art/nemesis/Boss - Eggman in SBZ2 & FZ.nem"		; Walking/Running/Jumping frames
		even
Kospm_Weapons:	binclude "art/moduled kosinski/Boss weapons.kospm"
		even
Kospm_FzBoss:	binclude "art/moduled kosinski/Boss - Final Zone.kospm" ; piston assembly, reserved for FZ
		even
Kospm_Exhaust:	binclude "art/moduled kosinski/Boss exhaust.kospm"
		even
Kospm_Prison:	binclude "art/moduled kosinski/Prison Capsule.kospm"
		even
Kospm_EHZ_Boss:	binclude "art/moduled kosinski/EHZ boss.kospm"
		even
; CPZ shares the column ramp. Other prepared banks have their own palettes.
Pal_CPZBossWeapons:	equ Pal_CPZ
Pal_ARZBossWeapons:	binclude "palette/ARZ Boss Weapons.bin"
Pal_CNZBossWeapons:	binclude "palette/CNZ Boss Weapons.bin"
Pal_MCZBossWeapons:	binclude "palette/MCZ Boss Weapons.bin"
Pal_MTZBossWeapons:	binclude "palette/MTZ Boss Weapons.bin"
Pal_CNZBossWeaponsCycle1:	binclude "palette/CNZ Boss Weapons Cycle 1.bin"
Pal_CNZBossWeaponsCycle2:	binclude "palette/CNZ Boss Weapons Cycle 2.bin"
Pal_CNZBossWeaponsCycle3:	binclude "palette/CNZ Boss Weapons Cycle 3.bin"
		even
Kospm_CPZBossWeapons:	binclude "art/moduled kosinski/CPZ boss weapons.kospm"
		even
Kospm_ARZBossWeapons:	binclude "art/moduled kosinski/ARZ boss weapons.kospm"
		even
Kospm_CNZBossWeapons:	binclude "art/moduled kosinski/CNZ boss weapons.kospm"
		even
Kospm_MCZBossWeapons:	binclude "art/moduled kosinski/MCZ boss weapons.kospm"
		even
Kospm_MTZBossWeapons:	binclude "art/moduled kosinski/MTZ boss weapons.kospm"
		even
Kospm_CPZBossSmoke:	binclude "art/moduled kosinski/CPZ boss smoke.kospm"
		even
Kospm_MCZBossDebris:	binclude "art/moduled kosinski/MCZ boss debris.kospm"
		even
Kos_MCZBossDrills:	binclude "art/kosinski/MCZ boss drills.kosp"
		even
Nem_HangingSurface:	binclude "art/nemesis/Hanging surface.nem"
		even
Kospm_BossExplosion:	binclude "art/moduled kosinski/Large explosion.kospm"
		even
Nem_GroundExplosion:
		binclude	"art/nemesis/Explosion - Ground.nem"
		even
; ---------------------------------------------------------------------------
; Uncompressed Assets
; ---------------------------------------------------------------------------
Art_MonitorIcons:	binclude "art/uncompressed/Monitor icons.unc"
		even
Art_SonicLifeText:	binclude "art/uncompressed/Sonic Life Text.unc"
Art_SonicLifeText_End:
		even
Art_TailsLifeText:	binclude "art/uncompressed/Tails Life Text.unc"
Art_TailsLifeText_End:
		even
Art_KnucklesLives:	binclude "art/uncompressed/Knuckles Lives.unc"
Art_KnucklesLives_End:
Art_KnucklesLifeText = Art_KnucklesLives+MonitorArt_IconTiles*tile_size
Art_KnucklesLifeText_End = Art_KnucklesLives_End
		if Art_KnucklesLives_End-Art_KnucklesLives<>(MonitorArt_IconTiles+LifeArt_NameTiles)*tile_size
			fatal "Knuckles life HUD must match its VRAM bank"
		endif
		if Art_SonicLifeText_End-Art_SonicLifeText<>LifeArt_NameTiles*tile_size
			fatal "Sonic life HUD name must match its VRAM bank"
		endif
		if Art_TailsLifeText_End-Art_TailsLifeText<>LifeArt_NameTiles*tile_size
			fatal "Tails life HUD name must match its VRAM bank"
		endif
		even
	;	align $100
	;	align $8000
Art_Sonic:	binclude	"art/uncompressed/Sonic's art.unc"
		even
Art_SpecialStageSonic:	binclude "art/uncompressed/Special stage Sonic.unc"
Art_SpecialStageKnuckles:	binclude "art/uncompressed/Special stage Knuckles.unc"
		even
Art_SpecialStageTailsTail:	binclude "art/uncompressed/Special stage Tails tails.unc"
		even
Art_HangingSonic:	binclude "art/uncompressed/Sonic hanging.unc"
	;	align $100
	;	align $8000
; S&K body/extra/tail pixels are remapped to Pal_SonicTails' slot order.
; Preserve this hack's warmer skin shades and green-to-dark-red replacement.
Art_MiniSonic:	binclude	"art/uncompressed/Mini Sonic.unc"
Art_MiniKnuckles:	binclude	"art/uncompressed/Mini Knuckles.unc"
Art_MiniTails:	binclude	"art/uncompressed/Mini Tails.unc"
Art_MiniTailsTail:	binclude	"art/uncompressed/Mini Tails tails.unc"
Art_Tails:	binclude	"art/uncompressed/Tails' art.bin"
Art_Tails_Extra:	binclude "art/uncompressed/Tails extra.bin"
Art_Tails_Tails:	binclude "art/uncompressed/Tails tails.bin"
; ---------------------------------------------------------------------------
Art_SpindashDust:	binclude "art/uncompressed/Spindash and skid dust.bin"
Art_WaterSplash:	binclude "art/uncompressed/Water splash.unc"
Art_WaterSplash_End:
Art_AirCountdown:	binclude "art/uncompressed/Drowning countdown.unc"
Art_AirCountdown_End:
		even
Art_LConWheels:	binclude "art/uncompressed/LZ conveyor wheels.unc"
Art_LConWheels_End:
Art_Points:		binclude	"art/uncompressed/Points.unc"
Art_Points_End:
Nem_Shield_Dynamic:	binclude "art/nemesis/Shield Dynamic.nem"
		even
		if (Art_Invincibility_End-Art_Invincibility)>((ArtTile_Points-ArtTile_Invincibility)*tile_size)
			fatal "Invincibility art exceeds the primary effect bank."
		endif
		align $100
Art_CardFont:	binclude	"art/uncompressed/Card Font.unc"
Art_CardFont_End:
Art_Signpost:	binclude	"art/uncompressed/Signpost.unc"
		binclude	"art/uncompressed/Signpost extra.unc"
Art_Signpost_End:
Nem_Ring:	binclude	"art/nemesis/Ring.nem"
		even
Art_BigRing:	binclude	"art/uncompressed/Giant Ring.bin"
Art_BigFlash:	binclude	"art/uncompressed/Giant Ring Flash.bin"
; ---------------------------------------------------------------------------
; Misc. animated tiles
; ---------------------------------------------------------------------------
	;		align $20
Art_GHZFlowerLarge:	binclude	"art/uncompressed/GHZ Flower Large.unc"
		even
Art_GHZFlowerSmall:	binclude	"art/uncompressed/GHZ Flower Small.unc"
		even
Art_GHZFlowerStalk:	binclude	"art/uncompressed/GHZ Flower Stalk.unc"
		even
Art_GHZWaterfallTop:	binclude	"art/uncompressed/GHZ Waterfall Top.unc"
		even
Art_EHZFlowers1:	binclude	"art/uncompressed/EHZ flowers - 1.bin"
Art_EHZFlowers2:	binclude	"art/uncompressed/EHZ flowers - 2.bin"
Art_EHZFlowers3:	binclude	"art/uncompressed/EHZ flowers - 3.bin"
Art_EHZFlowers4:	binclude	"art/uncompressed/EHZ flowers - 4.bin"
Art_EHZPulseBall:	binclude	"art/uncompressed/EHZ Pulse Ball.bin"
		even
Art_EHZ2BGWaterfall:	binclude	"art/uncompressed/EHZ2 Background Waterfall.unc"
		even
Art_EHZReflection:	binclude	"art/uncompressed/EHZ Reflections.unc"
		even
Art_Flowers1:		binclude	"art/uncompressed/EHZ and HTZ flowers - 1.bin"
Art_Flowers2:		binclude	"art/uncompressed/EHZ and HTZ flowers - 2.bin"
Art_Flowers3:		binclude	"art/uncompressed/EHZ and HTZ flowers - 3.bin"
Art_Flowers4:		binclude	"art/uncompressed/EHZ and HTZ flowers - 4.bin"
Art_HTZPulseBall:	binclude	"art/uncompressed/Pulsing ball against checkered background (EHZ).bin"
Art_CPZAnimBGPlates:	binclude	"art/uncompressed/CPZ animated background section.bin"
Art_HPZPulseOrb:	binclude	"art/uncompressed/Pulsing orb (HPZ).bin"
; ---------------------------------------------------------------------------
; Compressed graphics - continue screen
; ---------------------------------------------------------------------------
; These files are already even, so...
Kospm_ContSonic:	binclude	"art/moduled kosinski/Continue Screen Sonic.kospm"
		even
Kospm_ContTails:	binclude	"art/moduled kosinski/Continue screen Tails.kospm"
		even
Kospm_ResultsContinueSonic:	binclude "art/moduled kosinski/Results continue Sonic.kospm"
		even
Kospm_ResultsContinueTails:	binclude "art/moduled kosinski/Results continue Tails.kospm"
		even
Kospm_MiniSonic:	binclude	"art/moduled kosinski/Mini Sonic Continue.kospm"
		even
Kospm_MiniTails:	binclude	"art/moduled kosinski/Mini Tails continue.kospm"
		even
; ---------------------------------------------------------------------------
; Compressed graphics - Ending (Leftover placeholder - to be re-used)
; ---------------------------------------------------------------------------
Nem_EndEm:		binclude	"art/nemesis/Ending - Emeralds.nem"
			even
Nem_EndSonic:		binclude	"art/nemesis/Ending - Sonic.nem"
			even
Kospm_EndFlowers:	binclude	"art/moduled kosinski/Ending - Flowers.kospm"
		even
Kospm_EndStalk:		binclude	"art/moduled kosinski/Ending - Flower Stalk.kospm"
		even
Kosp_CreditText:	binclude	"art/kosinski/Ending - Credits.kosp"
Kospm_TryAgain:		binclude	"art/moduled kosinski/Ending - Try Again.kospm"
		even
Nem_EndStH:		binclude	"art/nemesis/Ending - StH Logo.nem"
			even
; ---------------------------------------------------------------------------
; Bonus & Special Stage data
; ---------------------------------------------------------------------------
BS_RowLUT:	binclude	"Bonus & Special Stages/BS Precalculated Rows.bin"
BS_ColLUT:	binclude	"Bonus & Special Stages/BS Precalculated Columns.bin"
; Renderer originally uses 84 cells. Extend the same quotient table to all
; 128 padded columns for the player AABB, with no second copy of its prefix.
BS_ColLUT_OriginalEnd:
	if (BS_ColLUT_OriginalEnd-BS_ColLUT)<>(84*S1SS_CellSize)
		fatal "Review the special-stage column LUT extension."
	endif
S1SS_LUTColumn := 84
	rept S1SS_LayoutStride-84
		dc.b	[S1SS_CellSize]S1SS_LUTColumn
S1SS_LUTColumn := S1SS_LUTColumn+1
	endm
BS_ColLUT_End:
BS_1:		binclude	"Bonus & Special Stages/1.kosp"
BS_2:		binclude	"Bonus & Special Stages/2.kosp"
BS_3:		binclude	"Bonus & Special Stages/3.kosp"
BS_4:		binclude	"Bonus & Special Stages/4.kosp"
BS_5:		binclude	"Bonus & Special Stages/5.kosp"
BS_6:		binclude	"Bonus & Special Stages/6.kosp"
BS_7:		binclude	"Bonus & Special Stages/7.kosp"
		even
; ---------------------------------------------------------------------------
; Compressed graphics - Bonus & Special stages
; ---------------------------------------------------------------------------
; Bonus Stage
; ---------------------------------------------------------------------------
Art_SSWalls:		binclude	"art/Bonus & Special Stage/Bonus Stage Walls.bin" ; bonus stage walls
Kospm_SSBgTransition:	binclude	"art/Bonus & Special Stage/Bonus BG Transition.kospm" ; opaque S1 background transition
		even
Art_S1SSBGBirds:		binclude	"art/uncompressed/S1 Special Stage BG Animation.bin"
Art_S1SSBGFish	= Art_S1SSBGBirds+3*$800
		even
Kospm_SSBgCloud:	binclude	"art/Bonus & Special Stage/Bonus Clouds.kospm" ; bonus stage clouds background
		even
Kospm_SSGhost:		binclude	"art/Bonus & Special Stage/Bonus Stage Ghost.kospm" ; bonus stage ghost block
		even
Kospm_SS1UpBlock:	binclude	"art/Bonus & Special Stage/Bonus Stage 1UP.kospm" ; bonus stage 1UP block
		even
Nem_SSRedWhite:		binclude	"art/Bonus & Special Stage/Bonus Stage Red-White.nem" ; bonus stage red/white block
			even
Kospm_SSUpDown:		binclude	"art/Bonus & Special Stage/Bonus Stage UP-DOWN.kospm" ; bonus stage UP/DOWN block
			even
Nem_SSRBlock:		binclude	"art/Bonus & Special Stage/Bonus Stage R.nem"	; bonus stage R block
			even
Nem_SSWBlock:		binclude	"art/Bonus & Special Stage/Bonus Stage W.nem"	; bonus stage W block
			even
Nem_SSGlass:		binclude	"art/Bonus & Special Stage/Bonus Stage Glass.nem" ; bonus stage destroyable glass block
			even
Nem_SSGOAL:		binclude	"art/Bonus & Special Stage/Bonus Stage GOAL.nem" ; bonus stage GOAL block
			even
Nem_SSEmerald:		binclude	"art/Bonus & Special Stage/Bonus Stage Emeralds.nem" ; bonus stage chaos emeralds
			even
Nem_SSEmStars:		binclude	"art/Bonus & Special Stage/Bonus Stage Emerald Twinkle.nem" ; bonus stage stars from a collected emerald
			even
Nem_Warp:		binclude	"art/Bonus & Special Stage/Bonus Stage Flash.nem" ; bonus stage entry flash (Leftover from Sonic 1 beta; TO BE RESTORED)
			even
Kospm_ResultEm:		binclude	"art/moduled kosinski/Results emeralds.kospm" ; chaos emeralds on special stage results screen
			even
; ---------------------------------------------------------------------------
; Compressed graphics - primary patterns and block mappings
; ---------------------------------------------------------------------------
; ===========================================================================
; Zone 00
Kosp_GHZ:	binclude	"art/kosinski/level/8x8 - GHZ.kosp"
Map16_GHZ:	binclude	"mappings/16x16/GHZ.kosp"
Map128_GHZ:	binclude	"mappings/128x128/GHZ.kosp"
Map128_Blank:	binclude	"mappings/128x128/Blank.kosp"
	if	TimeTravel=1
; Past
PKosp_GHZ:	binclude	"art/kosinski/level/8x8 - GHZ.kosp"
PMap16_GHZ:	binclude	"mappings/16x16/GHZ.kosp"
PMap128_GHZ:	binclude	"mappings/128x128/GHZ.kosp"
; Good Future
GKosp_GHZ:	binclude	"art/kosinski/level/8x8 - GHZ.kosp"
GMap16_GHZ:	binclude	"mappings/16x16/GHZ.kosp"
GMap128_GHZ:	binclude	"mappings/128x128/GHZ.kosp"
; Bad Future
BKosp_GHZ:	binclude	"art/kosinski/level/8x8 - GHZ.kosp"
BMap16_GHZ:	binclude	"mappings/16x16/GHZ.kosp"
BMap128_GHZ:	binclude	"mappings/128x128/GHZ.kosp"
	endif
; ===========================================================================
; Zone 01
Kosp_LZ:	binclude	"art/kosinski/level/8x8 - LZ.kosp"
Map16_LZ:	binclude	"mappings/16x16/LZ.kosp"
Map128_LZ:	binclude	"mappings/128x128/LZ.kosp"
	if	TimeTravel=1
; Past
PKosp_LZ:	binclude	"art/kosinski/level/8x8 - LZ.kosp"
PMap16_LZ:	binclude	"mappings/16x16/LZ.kosp"
PMap128_LZ:	binclude	"mappings/128x128/LZ.kosp"
; Good Future
GKosp_LZ:	binclude	"art/kosinski/level/8x8 - LZ.kosp"
GMap16_LZ:	binclude	"mappings/16x16/LZ.kosp"
GMap128_LZ:	binclude	"mappings/128x128/LZ.kosp"
; Bad Future
BKosp_LZ:	binclude	"art/kosinski/level/8x8 - LZ.kosp"
BMap16_LZ:	binclude	"mappings/16x16/LZ.kosp"
BMap128_LZ:	binclude	"mappings/128x128/LZ.kosp"
	endif
; ===========================================================================
; Zone 02
Kosp_CPZ:	binclude	"art/kosinski/level/8x8 - CPZ.kosp"
Map16_CPZ:	binclude	"mappings/16x16/CPZ.kosp"
Map128_CPZ:	binclude	"mappings/128x128/CPZ.kosp"
	if	TimeTravel=1
; Past
PKosp_CPZ:	binclude	"art/kosinski/level/8x8 - CPZ.kosp"
PMap16_CPZ:	binclude	"mappings/16x16/CPZ.kosp"
PMap128_CPZ:	binclude	"mappings/128x128/CPZ.kosp"
; Good Future
GKosp_CPZ:	binclude	"art/kosinski/level/8x8 - CPZ.kosp"
GMap16_CPZ:	binclude	"mappings/16x16/CPZ.kosp"
GMap128_CPZ:	binclude	"mappings/128x128/CPZ.kosp"
; Bad Future
BKosp_CPZ:	binclude	"art/kosinski/level/8x8 - CPZ.kosp"
BMap16_CPZ:	binclude	"mappings/16x16/CPZ.kosp"
BMap128_CPZ:	binclude	"mappings/128x128/CPZ.kosp"
	endif
; ===========================================================================
; Zone 03: Act 2 owns its PP-background terrain bank.
Kosp_EHZ2:	binclude "art/kosinski/level/8x8 - EHZ2.kosp"
		even
Map16_EHZ2:	binclude "mappings/16x16/EHZ2.kosp"
		even
Map128_EHZ2:	binclude "mappings/128x128/EHZ2.kosp"
		even
Kosp_EHZ:	binclude	"art/kosinski/level/8x8 - EHZ.kosp"
Map16_EHZ:	binclude	"mappings/16x16/EHZ.kosp"
Map128_EHZ:	binclude	"mappings/128x128/EHZ.kosp"
	if	TimeTravel=1
; Past
PKosp_EHZ:	binclude	"art/kosinski/level/8x8 - EHZ.kosp"
PMap16_EHZ:	binclude	"mappings/16x16/EHZ.kosp"
PMap128_EHZ:	binclude	"mappings/128x128/EHZ.kosp"
; Good Future
GKosp_EHZ:	binclude	"art/kosinski/level/8x8 - EHZ.kosp"
GMap16_EHZ:	binclude	"mappings/16x16/EHZ.kosp"
GMap128_EHZ:	binclude	"mappings/128x128/EHZ.kosp"
; Bad Future
BKosp_EHZ:	binclude	"art/kosinski/level/8x8 - EHZ.kosp"
BMap16_EHZ:	binclude	"mappings/16x16/EHZ.kosp"
BMap128_EHZ:	binclude	"mappings/128x128/EHZ.kosp"
	endif
; ===========================================================================
; Zone 04
Kosp_HPZ:	binclude	"art/kosinski/level/8x8 - HPZ.kosp"
Map16_HPZ:	binclude	"mappings/16x16/HPZ.kosp"
Map128_HPZ:	binclude	"mappings/128x128/HPZ.kosp"
	if	TimeTravel=1
; Past
PKosp_HPZ:	binclude	"art/kosinski/level/8x8 - HPZ.kosp"
PMap16_HPZ:	binclude	"mappings/16x16/HPZ.kosp"
PMap128_HPZ:	binclude	"mappings/128x128/HPZ.kosp"
; Good Future
GKosp_HPZ:	binclude	"art/kosinski/level/8x8 - HPZ.kosp"
GMap16_HPZ:	binclude	"mappings/16x16/HPZ.kosp"
GMap128_HPZ:	binclude	"mappings/128x128/HPZ.kosp"
; Bad Future
BKosp_HPZ:	binclude	"art/kosinski/level/8x8 - HPZ.kosp"
BMap16_HPZ:	binclude	"mappings/16x16/HPZ.kosp"
BMap128_HPZ:	binclude	"mappings/128x128/HPZ.kosp"
	endif
; ===========================================================================
; Zone 05
Kosp_HTZ:	binclude	"art/kosinski/level/8x8 - HTZ.kosp"
Map16_HTZ:	binclude	"mappings/16x16/HTZ.kosp"
Map128_HTZ:	binclude	"mappings/128x128/HTZ.kosp"
	if	TimeTravel=1
; Past
PKosp_HTZ:	binclude	"art/kosinski/level/8x8 - HTZ.kosp"
PMap16_HTZ:	binclude	"mappings/16x16/HTZ.kosp"
PMap128_HTZ:	binclude	"mappings/128x128/HTZ.kosp"
; Good Future
GKosp_HTZ:	binclude	"art/kosinski/level/8x8 - HTZ.kosp"
GMap16_HTZ:	binclude	"mappings/16x16/HTZ.kosp"
GMap128_HTZ:	binclude	"mappings/128x128/HTZ.kosp"
; Bad Future
BKosp_HTZ:	binclude	"art/kosinski/level/8x8 - HTZ.kosp"
BMap16_HTZ:	binclude	"mappings/16x16/HTZ.kosp"
BMap128_HTZ:	binclude	"mappings/128x128/HTZ.kosp"
	endif
; ===========================================================================
; Zone 06 (Filler; currently S1's leftover ending)
Kosp_MTZ:	binclude	"art/kosinski/level/8x8 - MTZ.kosp"
Map16_MTZ:	binclude	"mappings/16x16/MTZ.kosp"
Map128_MTZ:	binclude	"mappings/128x128/MTZ.kosp"
	if	TimeTravel=1
; Past
PKosp_MTZ:	binclude	"art/kosinski/level/8x8 - MTZ.kosp"
PMap16_MTZ:	binclude	"mappings/16x16/MTZ.kosp"
PMap128_MTZ:	binclude	"mappings/128x128/MTZ.kosp"
; Good Future
GKosp_MTZ:	binclude	"art/kosinski/level/8x8 - MTZ.kosp"
GMap16_MTZ:	binclude	"mappings/16x16/MTZ.kosp"
GMap128_MTZ:	binclude	"mappings/128x128/MTZ.kosp"
; Bad Future
BKosp_MTZ:	binclude	"art/kosinski/level/8x8 - MTZ.kosp"
BMap16_MTZ:	binclude	"mappings/16x16/MTZ.kosp"
BMap128_MTZ:	binclude	"mappings/128x128/MTZ.kosp"
	endif
; From here onwards, filler data for the NEW levels.
; ===========================================================================
; Zone 07
Map128_MTZBlank:	binclude	"mappings/128x128/MTZ Blank.kosp"
Kosp_LV7:	equ Kosp_GHZ
Map16_LV7:	equ Map16_GHZ
Map128_LV7:	equ Map128_Blank
	if	TimeTravel=1
; Past
PKosp_LV7:	equ Kosp_GHZ
PMap16_LV7:	equ Map16_GHZ
PMap128_LV7:	equ Map128_Blank
; Good Future
GKosp_LV7:	equ Kosp_GHZ
GMap16_LV7:	equ Map16_GHZ
GMap128_LV7:	equ Map128_Blank
; Bad Future
BKosp_LV7:	equ Kosp_GHZ
BMap16_LV7:	equ Map16_GHZ
BMap128_LV7:	equ Map128_Blank
	endif
; ===========================================================================
; Zone 08 - Scrap Madness, independent per-act terrain banks
Kosp_SMZ1:	binclude	"art/kosinski/level/8x8 - SMZ1.kosp"
		even
Map16_SMZ1:	binclude	"mappings/16x16/SMZ1.kosp"
		even
Map128_SMZ1:	binclude	"mappings/128x128/SMZ1.kosp"
		even
Kosp_SMZ2:	binclude	"art/kosinski/level/8x8 - SMZ2.kosp"
		even
Map16_SMZ2:	binclude	"mappings/16x16/SMZ2.kosp"
		even
Map128_SMZ2:	binclude	"mappings/128x128/SMZ2.kosp"
		even
Map128_SMZBlank:	binclude	"mappings/128x128/SMZ Blank.kosp"
; ===========================================================================
; Zone 09
Kosp_LV9:	equ Kosp_GHZ
Map16_LV9:	equ Map16_GHZ
Map128_LV9:	equ Map128_Blank
	if	TimeTravel=1
; Past
PKosp_LV9:	equ Kosp_GHZ
PMap16_LV9:	equ Map16_GHZ
PMap128_LV9:	equ Map128_Blank
; Good Future
GKosp_LV9:	equ Kosp_GHZ
GMap16_LV9:	equ Map16_GHZ
GMap128_LV9:	equ Map128_Blank
; Bad Future
BKosp_LV9:	equ Kosp_GHZ
BMap16_LV9:	equ Map16_GHZ
BMap128_LV9:	equ Map128_Blank
	endif
; ===========================================================================
; Zone $0A
Kosp_LVA:	equ Kosp_GHZ
Map16_LVA:	equ Map16_GHZ
Map128_LVA:	equ Map128_Blank
	if	TimeTravel=1
; Past
PKosp_LVA:	equ Kosp_GHZ
PMap16_LVA:	equ Map16_GHZ
PMap128_LVA:	equ Map128_Blank
; Good Future
GKosp_LVA:	equ Kosp_GHZ
GMap16_LVA:	equ Map16_GHZ
GMap128_LVA:	equ Map128_Blank
; Bad Future
BKosp_LVA:	equ Kosp_GHZ
BMap16_LVA:	equ Map16_GHZ
BMap128_LVA:	equ Map128_Blank
	endif
; ===========================================================================
; Zone $0B
Kosp_LVB:	equ Kosp_GHZ
Map16_LVB:	equ Map16_GHZ
Map128_LVB:	equ Map128_Blank
	if	TimeTravel=1
; Past
PKosp_LVB:	equ Kosp_GHZ
PMap16_LVB:	equ Map16_GHZ
PMap128_LVB:	equ Map128_Blank
; Good Future
GKosp_LVB:	equ Kosp_GHZ
GMap16_LVB:	equ Map16_GHZ
GMap128_LVB:	equ Map128_Blank
; Bad Future
BKosp_LVB:	equ Kosp_GHZ
BMap16_LVB:	equ Map16_GHZ
BMap128_LVB:	equ Map128_Blank
	endif
; ===========================================================================
; Zone $0C
Kosp_LVC:	equ Kosp_GHZ
Map16_LVC:	equ Map16_GHZ
Map128_LVC:	equ Map128_Blank
	if	TimeTravel=1
; Past
PKosp_LVC:	equ Kosp_GHZ
PMap16_LVC:	equ Map16_GHZ
PMap128_LVC:	equ Map128_Blank
; Good Future
GKosp_LVC:	equ Kosp_GHZ
GMap16_LVC:	equ Map16_GHZ
GMap128_LVC:	equ Map128_Blank
; Bad Future
BKosp_LVC:	equ Kosp_GHZ
BMap16_LVC:	equ Map16_GHZ
BMap128_LVC:	equ Map128_Blank
	endif
; ===========================================================================
; Zone $0D
Kosp_LVD:	equ Kosp_GHZ
Map16_LVD:	equ Map16_GHZ
Map128_LVD:	equ Map128_Blank
	if	TimeTravel=1
; Past
PKosp_LVD:	equ Kosp_GHZ
PMap16_LVD:	equ Map16_GHZ
PMap128_LVD:	equ Map128_Blank
; Good Future
GKosp_LVD:	equ Kosp_GHZ
GMap16_LVD:	equ Map16_GHZ
GMap128_LVD:	equ Map128_Blank
; Bad Future
BKosp_LVD:	equ Kosp_GHZ
BMap16_LVD:	equ Map16_GHZ
BMap128_LVD:	equ Map128_Blank
	endif
; ===========================================================================
; Zone $0E
Kosp_LVE:	equ Kosp_GHZ
Map16_LVE:	equ Map16_GHZ
Map128_LVE:	equ Map128_Blank
	if	TimeTravel=1
; Past
PKosp_LVE:	equ Kosp_GHZ
PMap16_LVE:	equ Map16_GHZ
PMap128_LVE:	equ Map128_Blank
; Good Future
GKosp_LVE:	equ Kosp_GHZ
GMap16_LVE:	equ Map16_GHZ
GMap128_LVE:	equ Map128_Blank
; Bad Future
BKosp_LVE:	equ Kosp_GHZ
BMap16_LVE:	equ Map16_GHZ
BMap128_LVE:	equ Map128_Blank
	endif
; ===========================================================================
; Zone $0F - Metallic Madness 1, independent time-zone terrain
Kosp_MMZ1_Present:	binclude	"art/kosinski/level/8x8 - MMZ1 Present.kosp"
		even
Map16_MMZ1_Present:	binclude	"mappings/16x16/MMZ1 Present.kosp"
		even
Map128_MMZ1_Present:	binclude	"mappings/128x128/MMZ1 Present.kosp"
		even
Kosp_MMZ1_Past:	binclude	"art/kosinski/level/8x8 - MMZ1 Past.kosp"
		even
Map16_MMZ1_Past:	binclude	"mappings/16x16/MMZ1 Past.kosp"
		even
Map128_MMZ1_Past:	binclude	"mappings/128x128/MMZ1 Past.kosp"
		even
Kosp_MMZ1_GoodFuture:	binclude	"art/kosinski/level/8x8 - MMZ1 Good Future.kosp"
		even
Map16_MMZ1_GoodFuture:	binclude	"mappings/16x16/MMZ1 Good Future.kosp"
		even
Map128_MMZ1_GoodFuture:	binclude	"mappings/128x128/MMZ1 Good Future.kosp"
		even
Kosp_MMZ1_BadFuture:	binclude	"art/kosinski/level/8x8 - MMZ1 Bad Future.kosp"
		even
Map16_MMZ1_BadFuture:	binclude	"mappings/16x16/MMZ1 Bad Future.kosp"
		even
Map128_MMZ1_BadFuture:	binclude	"mappings/128x128/MMZ1 Bad Future.kosp"
		even
Kosp_MMZ2_Present:	binclude "art/kosinski/level/8x8 - MMZ2 Present.kosp"
		even
Map16_MMZ2_Present:	binclude "mappings/16x16/MMZ2 Present.kosp"
		even
Map128_MMZ2_Present:	binclude "mappings/128x128/MMZ2 Present.kosp"
		even
Kosp_MMZ2_Past:	binclude "art/kosinski/level/8x8 - MMZ2 Past.kosp"
		even
Map16_MMZ2_Past:	binclude "mappings/16x16/MMZ2 Past.kosp"
		even
Map128_MMZ2_Past:	binclude "mappings/128x128/MMZ2 Past.kosp"
		even
Kosp_MMZ2_GoodFuture:	binclude "art/kosinski/level/8x8 - MMZ2 Good Future.kosp"
		even
Map16_MMZ2_GoodFuture:	binclude "mappings/16x16/MMZ2 Good Future.kosp"
		even
Map128_MMZ2_GoodFuture:	binclude "mappings/128x128/MMZ2 Good Future.kosp"
		even
Kosp_MMZ2_BadFuture:	binclude "art/kosinski/level/8x8 - MMZ2 Bad Future.kosp"
		even
Map16_MMZ2_BadFuture:	binclude "mappings/16x16/MMZ2 Bad Future.kosp"
		even
Map128_MMZ2_BadFuture:	binclude "mappings/128x128/MMZ2 Bad Future.kosp"
		even
Col_MMZ2_Present:	binclude "collision/present/LV0F2.bin"
		even
Col_MMZ2_Past:	binclude "collision/past/LV0F2.bin"
		even
Col_MMZ2_GoodFuture:	binclude "collision/good Future/LV0F2.bin"
		even
Col_MMZ2_BadFuture:	binclude "collision/bad future/LV0F2.bin"
		even
Col_MMZ1_Present:	binclude	"collision/present/LV0F1.bin"
		even
Col_MMZ1_Past:	binclude	"collision/past/LV0F1.bin"
		even
Col_MMZ1_GoodFuture:	binclude	"collision/good Future/LV0F1.bin"
		even
Col_MMZ1_BadFuture:	binclude	"collision/bad future/LV0F1.bin"
		even
; Development terrain retained for the other three act slots.
Kosp_LVF:	equ Kosp_GHZ
Map16_LVF:	equ Map16_GHZ
Map128_LVF:	equ Map128_Blank
	if	TimeTravel=1
; Past
PKosp_LVF:	equ Kosp_GHZ
PMap16_LVF:	equ Map16_GHZ
PMap128_LVF:	equ Map128_Blank
; Good Future
GKosp_LVF:	equ Kosp_GHZ
GMap16_LVF:	equ Map16_GHZ
GMap128_LVF:	equ Map128_Blank
; Bad Future
BKosp_LVF:	equ Kosp_GHZ
BMap16_LVF:	equ Map16_GHZ
BMap128_LVF:	equ Map128_Blank
	endif
		even
; ---------------------------------------------------------------------------
; Shared collision profiles, in the order used by the CD terrain loader.
ColArray1:	binclude	"collision/Collision array 1.bin"
		even
ColArray2:	binclude	"collision/Collision array 2.bin"
		even
AngleMap:	binclude	"collision/Curve and resistance mapping.bin"
		even
CollisionProfiles_End:
	if (ColArray2-ColArray1<>$1000)||(AngleMap-ColArray2<>$1000)||(CollisionProfiles_End-AngleMap<>$100)
		fatal "Shared terrain profile sizes must match CD staging"
	endif
; ---------------------------------------------------------------------------
; Present Collision
; ---------------------------------------------------------------------------
Col_GHZ1:	binclude	"collision/present/GHZ1.bin"	; To be replaced
		even
Col_GHZ2:	binclude	"collision/present/GHZ2.bin"	; To be replaced
		even
Col_GHZ3:	binclude	"collision/present/GHZ3.bin"	; To be replaced
		even
Col_GHZ4:	binclude	"collision/present/GHZ4.bin"	; To be replaced
		even
Col_LZ1:	binclude	"collision/present/LZ1.bin"
		even
Col_LZ2:	binclude	"collision/present/LZ2.bin"
		even
Col_LZ3:	binclude	"collision/present/LZ3.bin"
		even
Col_LZ4:	binclude	"collision/present/LZ4.bin"
		even
Col_EHZ1:	binclude	"collision/present/EHZ1.bin"
		even
Col_EHZ2:	binclude	"collision/present/EHZ2.bin"
		even
Col_EHZ3:	binclude	"collision/present/EHZ3.bin"
		even
Col_EHZ4:	binclude	"collision/present/EHZ4.bin"
		even
Col_CPZ1:	binclude	"collision/present/CPZ1.bin"
		even
Col_CPZ2:	binclude	"collision/present/CPZ2.bin"
		even
Col_CPZ3:	binclude	"collision/present/CPZ3.bin"
		even
Col_CPZ4:	binclude	"collision/present/CPZ4.bin"
		even
Col_HPZ1:	binclude	"collision/present/HPZ1.bin"
		even
Col_HPZ2:	binclude	"collision/present/HPZ2.bin"
		even
Col_HPZ3:	binclude	"collision/present/HPZ3.bin"
		even
Col_HPZ4:	binclude	"collision/present/HPZ4.bin"
		even
Col_HTZ1:	binclude	"collision/present/HTZ1.bin"
		even
Col_HTZ2:	binclude	"collision/present/HTZ2.bin"
		even
Col_HTZ3:	binclude	"collision/present/HTZ3.bin"
		even
Col_HTZ4:	binclude	"collision/present/HTZ4.bin"
		even
Col_MTZ1:	binclude	"collision/present/MTZ1.bin"
		even
Col_MTZ2:	binclude	"collision/present/MTZ2.bin"
		even
Col_MTZ3:	binclude	"collision/present/MTZ3.bin"
		even
Col_MTZ4:	binclude	"collision/present/MTZ4.bin"
		even
Col_SMZ1:	binclude	"collision/present/SMZ1.bin"
		even
Col_SMZ2:	binclude	"collision/present/SMZ2.bin"
		even
Col_SMZ3:	binclude	"collision/present/SMZ3.bin"
		even
Col_SMZ4:	binclude	"collision/present/SMZ4.bin"
		even
	if	TimeTravel=1
; ---------------------------------------------------------------------------
; Past Collision
; ---------------------------------------------------------------------------
PCol_GHZ1:	binclude	"collision/past/GHZ1.bin"	; To be replaced
		even
PCol_GHZ2:	binclude	"collision/past/GHZ2.bin"	; To be replaced
		even
PCol_GHZ3:	binclude	"collision/past/GHZ3.bin"	; To be replaced
		even
PCol_GHZ4:	binclude	"collision/past/GHZ4.bin"	; To be replaced
		even
PCol_LZ1:	binclude	"collision/past/LZ1.bin"
		even
PCol_LZ2:	binclude	"collision/past/LZ2.bin"
		even
PCol_LZ3:	binclude	"collision/past/LZ3.bin"
		even
PCol_LZ4:	binclude	"collision/past/LZ4.bin"
		even
PCol_EHZ1:	binclude	"collision/past/EHZ1.bin"
		even
PCol_EHZ2:	binclude	"collision/past/EHZ2.bin"
		even
PCol_EHZ3:	binclude	"collision/past/EHZ3.bin"
		even
PCol_EHZ4:	binclude	"collision/past/EHZ4.bin"
		even
PCol_CPZ1:	binclude	"collision/past/CPZ1.bin"
		even
PCol_CPZ2:	binclude	"collision/past/CPZ2.bin"
		even
PCol_CPZ3:	binclude	"collision/past/CPZ3.bin"
		even
PCol_CPZ4:	binclude	"collision/past/CPZ4.bin"
		even
PCol_HPZ1:	binclude	"collision/past/HPZ1.bin"
		even
PCol_HPZ2:	binclude	"collision/past/HPZ2.bin"
		even
PCol_HPZ3:	binclude	"collision/past/HPZ3.bin"
		even
PCol_HPZ4:	binclude	"collision/past/HPZ4.bin"
		even
PCol_HTZ1:	binclude	"collision/past/HTZ1.bin"
		even
PCol_HTZ2:	binclude	"collision/past/HTZ2.bin"
		even
PCol_HTZ3:	binclude	"collision/past/HTZ3.bin"
		even
PCol_HTZ4:	binclude	"collision/past/HTZ4.bin"
		even
PCol_MTZ1:	binclude	"collision/past/MTZ1.bin"
		even
PCol_MTZ2:	binclude	"collision/past/MTZ2.bin"
		even
PCol_MTZ3:	binclude	"collision/past/MTZ3.bin"
		even
PCol_MTZ4:	binclude	"collision/past/MTZ4.bin"
		even
PCol_SMZ1:	binclude	"collision/past/SMZ1.bin"
		even
PCol_SMZ2:	binclude	"collision/past/SMZ2.bin"
		even
PCol_SMZ3:	binclude	"collision/past/SMZ3.bin"
		even
PCol_SMZ4:	binclude	"collision/past/SMZ4.bin"
		even
; ---------------------------------------------------------------------------
; Good Future Collision
; ---------------------------------------------------------------------------
GCol_GHZ1:	binclude	"collision/good Future/GHZ1.bin"	; To be replaced
		even
GCol_GHZ2:	binclude	"collision/good Future/GHZ2.bin"	; To be replaced
		even
GCol_GHZ3:	binclude	"collision/good Future/GHZ3.bin"	; To be replaced
		even
GCol_GHZ4:	binclude	"collision/good Future/GHZ4.bin"	; To be replaced
		even
GCol_LZ1:	binclude	"collision/good Future/LZ1.bin"
		even
GCol_LZ2:	binclude	"collision/good Future/LZ2.bin"
		even
GCol_LZ3:	binclude	"collision/good Future/LZ3.bin"
		even
GCol_LZ4:	binclude	"collision/good Future/LZ4.bin"
		even
GCol_EHZ1:	binclude	"collision/good Future/EHZ1.bin"
		even
GCol_EHZ2:	binclude	"collision/good Future/EHZ2.bin"
		even
GCol_EHZ3:	binclude	"collision/good Future/EHZ3.bin"
		even
GCol_EHZ4:	binclude	"collision/good Future/EHZ4.bin"
		even
GCol_CPZ1:	binclude	"collision/good Future/CPZ1.bin"
		even
GCol_CPZ2:	binclude	"collision/good Future/CPZ2.bin"
		even
GCol_CPZ3:	binclude	"collision/good Future/CPZ3.bin"
		even
GCol_CPZ4:	binclude	"collision/good Future/CPZ4.bin"
		even
GCol_HPZ1:	binclude	"collision/good Future/HPZ1.bin"
		even
GCol_HPZ2:	binclude	"collision/good Future/HPZ2.bin"
		even
GCol_HPZ3:	binclude	"collision/good Future/HPZ3.bin"
		even
GCol_HPZ4:	binclude	"collision/good Future/HPZ4.bin"
		even
GCol_HTZ1:	binclude	"collision/good Future/HTZ1.bin"
		even
GCol_HTZ2:	binclude	"collision/good Future/HTZ2.bin"
		even
GCol_HTZ3:	binclude	"collision/good Future/HTZ3.bin"
		even
GCol_HTZ4:	binclude	"collision/good Future/HTZ4.bin"
		even
GCol_MTZ1:	binclude	"collision/good Future/MTZ1.bin"
		even
GCol_MTZ2:	binclude	"collision/good Future/MTZ2.bin"
		even
GCol_MTZ3:	binclude	"collision/good Future/MTZ3.bin"
		even
GCol_MTZ4:	binclude	"collision/good Future/MTZ4.bin"
		even
GCol_SMZ1:	binclude	"collision/good Future/SMZ1.bin"
		even
GCol_SMZ2:	binclude	"collision/good Future/SMZ2.bin"
		even
GCol_SMZ3:	binclude	"collision/good Future/SMZ3.bin"
		even
GCol_SMZ4:	binclude	"collision/good Future/SMZ4.bin"
		even
; ---------------------------------------------------------------------------
; Bad Future Collision
; ---------------------------------------------------------------------------
BCol_GHZ1:	binclude	"collision/bad future/GHZ1.bin"	; To be replaced
		even
BCol_GHZ2:	binclude	"collision/bad future/GHZ2.bin"	; To be replaced
		even
BCol_GHZ3:	binclude	"collision/bad future/GHZ3.bin"	; To be replaced
		even
BCol_GHZ4:	binclude	"collision/bad future/GHZ4.bin"	; To be replaced
		even
BCol_LZ1:	binclude	"collision/bad future/LZ1.bin"
		even
BCol_LZ2:	binclude	"collision/bad future/LZ2.bin"
		even
BCol_LZ3:	binclude	"collision/bad future/LZ3.bin"
		even
BCol_LZ4:	binclude	"collision/bad future/LZ4.bin"
		even
BCol_EHZ1:	binclude	"collision/bad future/EHZ1.bin"
		even
BCol_EHZ2:	binclude	"collision/bad future/EHZ2.bin"
		even
BCol_EHZ3:	binclude	"collision/bad future/EHZ3.bin"
		even
BCol_EHZ4:	binclude	"collision/bad future/EHZ4.bin"
		even
BCol_CPZ1:	binclude	"collision/bad future/CPZ1.bin"
		even
BCol_CPZ2:	binclude	"collision/bad future/CPZ2.bin"
		even
BCol_CPZ3:	binclude	"collision/bad future/CPZ3.bin"
		even
BCol_CPZ4:	binclude	"collision/bad future/CPZ4.bin"
		even
BCol_HPZ1:	binclude	"collision/bad future/HPZ1.bin"
		even
BCol_HPZ2:	binclude	"collision/bad future/HPZ2.bin"
		even
BCol_HPZ3:	binclude	"collision/bad future/HPZ3.bin"
		even
BCol_HPZ4:	binclude	"collision/bad future/HPZ4.bin"
		even
BCol_HTZ1:	binclude	"collision/bad future/HTZ1.bin"
		even
BCol_HTZ2:	binclude	"collision/bad future/HTZ2.bin"
		even
BCol_HTZ3:	binclude	"collision/bad future/HTZ3.bin"
		even
BCol_HTZ4:	binclude	"collision/bad future/HTZ4.bin"
		even
BCol_MTZ1:	binclude	"collision/bad future/MTZ1.bin"
		even
BCol_MTZ2:	binclude	"collision/bad future/MTZ2.bin"
		even
BCol_MTZ3:	binclude	"collision/bad future/MTZ3.bin"
		even
BCol_MTZ4:	binclude	"collision/bad future/MTZ4.bin"
		even
BCol_SMZ1:	binclude	"collision/bad future/SMZ1.bin"
		even
BCol_SMZ2:	binclude	"collision/bad future/SMZ2.bin"
		even
BCol_SMZ3:	binclude	"collision/bad future/SMZ3.bin"
		even
BCol_SMZ4:	binclude	"collision/bad future/SMZ4.bin"
		even
	endif
; ---------------------------------------------------------------------------
; Level layouts, four entries per act
; ---------------------------------------------------------------------------
Level_Index:
		; Zone 00
		dc.w Level_GHZ1-Level_Index
		dc.w Level_GHZ2-Level_Index
		dc.w Level_GHZ3-Level_Index
		dc.w Level_GHZ4-Level_Index
		; Zone 01 - Placeholder entries
		dc.w Level_LZ1-Level_Index
		dc.w Level_LZ2-Level_Index
		dc.w Level_LZ3-Level_Index
		dc.w Level_LZ4-Level_Index
		; Zone 02
		dc.w Level_CPZ1-Level_Index
		dc.w Level_CPZ2-Level_Index
		dc.w Level_CPZ3-Level_Index
		dc.w Level_CPZ4-Level_Index
		; Zone 03
		dc.w Level_EHZ1-Level_Index
		dc.w Level_EHZ2-Level_Index
		dc.w Level_EHZ3-Level_Index
		dc.w Level_EHZ4-Level_Index
		; Zone 04
		dc.w Level_HPZ1-Level_Index
		dc.w Level_HPZ2-Level_Index
		dc.w Level_HPZ3-Level_Index
		dc.w Level_HPZ4-Level_Index
		; Zone 05
		dc.w Level_HTZ1-Level_Index
		dc.w Level_HTZ2-Level_Index
		dc.w Level_HTZ3-Level_Index
		dc.w Level_HTZ4-Level_Index
		; Zone 06 - Placeholder entries
		dc.w Level_MTZ1-Level_Index
		dc.w Level_MTZ2-Level_Index
		dc.w Level_MTZ3-Level_Index
		dc.w Level_MTZ4-Level_Index

		dc.w Level_LV071-Level_Index
		dc.w Level_LV072-Level_Index
		dc.w Level_LV073-Level_Index
		dc.w Level_LV074-Level_Index

		dc.w Level_SMZ1-Level_Index
		dc.w Level_SMZ2-Level_Index
		dc.w Level_SMZ3-Level_Index
		dc.w Level_SMZ4-Level_Index

		dc.w Level_LV091-Level_Index
		dc.w Level_LV092-Level_Index
		dc.w Level_LV093-Level_Index
		dc.w Level_LV094-Level_Index

		dc.w Level_LV0A1-Level_Index
		dc.w Level_LV0A2-Level_Index
		dc.w Level_LV0A3-Level_Index
		dc.w Level_LV0A4-Level_Index

		dc.w Level_LV0B1-Level_Index
		dc.w Level_LV0B2-Level_Index
		dc.w Level_LV0B3-Level_Index
		dc.w Level_LV0B4-Level_Index

		dc.w Level_LV0C1-Level_Index
		dc.w Level_LV0C2-Level_Index
		dc.w Level_LV0C3-Level_Index
		dc.w Level_LV0C4-Level_Index

		dc.w Level_LV0D1-Level_Index
		dc.w Level_LV0D2-Level_Index
		dc.w Level_LV0D3-Level_Index
		dc.w Level_LV0D4-Level_Index

		dc.w Level_LV0E1-Level_Index
		dc.w Level_LV0E2-Level_Index
		dc.w Level_LV0E3-Level_Index
		dc.w Level_LV0E4-Level_Index

		dc.w Level_LV0F1-Level_Index
		dc.w Level_LV0F2-Level_Index
		dc.w Level_LV0F3-Level_Index
		dc.w Level_LV0F4-Level_Index

Level_GHZ1:
		binclude "level/layout/GHZ_1.kosp"
		even
Level_GHZ2:
		binclude "level/layout/GHZ_2.kosp"
		even
Level_GHZ3:
		binclude "level/layout/GHZ_3.kosp"
		even
Level_GHZ4:
		binclude "level/layout/GHZ_4.kosp"
		even

Level_LZ1:
		binclude "level/layout/LZ_1.kosp"
		even
Level_LZ2:
		binclude "level/layout/LZ_2.kosp"
		even
Level_LZ3:
		binclude "level/layout/LZ_3.kosp"
		even
Level_LZ4:
		binclude "level/layout/LZ_4.kosp"
		even

Level_CPZ1:
		binclude "level/layout/CPZ_1.kosp"
		even
Level_CPZ2:
		binclude "level/layout/CPZ_2.kosp"
		even
Level_CPZ3:
		binclude "level/layout/CPZ_3.kosp"
		even
Level_CPZ4:
		binclude "level/layout/CPZ_4.kosp"
		even

Level_EHZ1:
		binclude "level/layout/EHZ_1.kosp"
		even
Level_EHZ2:
		binclude "level/layout/EHZ_2.kosp"
		even
Level_EHZ3:
		binclude "level/layout/EHZ_3.kosp"
		even
Level_EHZ4:
		binclude "level/layout/EHZ_4.kosp"
		even

Level_HPZ1:
		binclude "level/layout/HPZ_1.kosp"
		even
Level_HPZ2:
		binclude "level/layout/HPZ_2.kosp"
		even
Level_HPZ3:
		binclude "level/layout/HPZ_3.kosp"
		even
Level_HPZ4:
		binclude "level/layout/HPZ_4.kosp"
		even

Level_HTZ1:
		binclude "level/layout/HTZ_1.kosp"
		even
Level_HTZ2:
		binclude "level/layout/HTZ_2.kosp"
		even
Level_HTZ3:
		binclude "level/layout/HTZ_3.kosp"
		even
Level_HTZ4:
		binclude "level/layout/HTZ_4.kosp"
		even

Level_MTZ1:
		binclude "level/layout/MTZ_1.kosp"
		even
Level_MTZ2:
		binclude "level/layout/MTZ_2.kosp"
		even
Level_MTZ3:
		binclude "level/layout/MTZ_3.kosp"
		even
Level_MTZ4:
		binclude "level/layout/MTZ_4.kosp"
		even

Level_LV071:
		binclude "level/layout/LV07_1.kosp"
		even
Level_LV072:
		binclude "level/layout/LV07_2.kosp"
		even
Level_LV073:
		binclude "level/layout/LV07_3.kosp"
		even
Level_LV074:
		binclude "level/layout/LV07_4.kosp"
		even

Level_SMZ1:
		binclude "level/layout/SMZ_1.kosp"
		even
Level_SMZ2:
		binclude "level/layout/SMZ_2.kosp"
		even
Level_SMZ3:
		binclude "level/layout/SMZ_3.kosp"
		even
Level_SMZ4:
		binclude "level/layout/SMZ_4.kosp"
		even

Level_LV091:
		binclude "level/layout/LV09_1.kosp"
		even
Level_LV092:
		binclude "level/layout/LV09_2.kosp"
		even
Level_LV093:
		binclude "level/layout/LV09_3.kosp"
		even
Level_LV094:
		binclude "level/layout/LV09_4.kosp"
		even

Level_LV0A1:
		binclude "level/layout/LV0A_1.kosp"
		even
Level_LV0A2:
		binclude "level/layout/LV0A_2.kosp"
		even
Level_LV0A3:
		binclude "level/layout/LV0A_3.kosp"
		even
Level_LV0A4:
		binclude "level/layout/LV0A_4.kosp"
		even

Level_LV0B1:
		binclude "level/layout/LV0B_1.kosp"
		even
Level_LV0B2:
		binclude "level/layout/LV0B_2.kosp"
		even
Level_LV0B3:
		binclude "level/layout/LV0B_3.kosp"
		even
Level_LV0B4:
		binclude "level/layout/LV0B_4.kosp"
		even

Level_LV0C1:
		binclude "level/layout/LV0C_1.kosp"
		even
Level_LV0C2:
		binclude "level/layout/LV0C_2.kosp"
		even
Level_LV0C3:
		binclude "level/layout/LV0C_3.kosp"
		even
Level_LV0C4:
		binclude "level/layout/LV0C_4.kosp"
		even

Level_LV0D1:
		binclude "level/layout/LV0D_1.kosp"
		even
Level_LV0D2:
		binclude "level/layout/LV0D_2.kosp"
		even
Level_LV0D3:
		binclude "level/layout/LV0D_3.kosp"
		even
Level_LV0D4:
		binclude "level/layout/LV0D_4.kosp"
		even

Level_LV0E1:
		binclude "level/layout/LV0E_1.kosp"
		even
Level_LV0E2:
		binclude "level/layout/LV0E_2.kosp"
		even
Level_LV0E3:
		binclude "level/layout/LV0E_3.kosp"
		even
Level_LV0E4:
		binclude "level/layout/LV0E_4.kosp"
		even

Level_LV0F1:
		binclude "level/layout/LV0F_1.kosp"
		even
Level_LV0F2:
		binclude "level/layout/LV0F_2.kosp"
		even
Level_LV0F3:
		binclude "level/layout/LV0F_3.kosp"
		even
Level_LV0F4:
		binclude "level/layout/LV0F_4.kosp"
		even
Level_Null:	dc.l	0
	if	TimeTravel=1
		include	"_inc/LevelLayouts_Timezones.asm"
	endif
; --------------------------------------------------------------------------------------
; Object layouts
; --------------------------------------------------------------------------------------

ObjPos_Index:
		dc.w ObjPos_GHZ1-ObjPos_Index
		dc.w ObjPos_GHZ2-ObjPos_Index
		dc.w ObjPos_GHZ3-ObjPos_Index
		dc.w ObjPos_GHZ4-ObjPos_Index

		dc.w ObjPos_LZ1-ObjPos_Index
		dc.w ObjPos_LZ2-ObjPos_Index
		dc.w ObjPos_LZ3-ObjPos_Index
		dc.w ObjPos_LZ4-ObjPos_Index

		dc.w ObjPos_CPZ1-ObjPos_Index
		dc.w ObjPos_CPZ2-ObjPos_Index
		dc.w ObjPos_CPZ3-ObjPos_Index
		dc.w ObjPos_CPZ4-ObjPos_Index

		dc.w ObjPos_EHZ1-ObjPos_Index
		dc.w ObjPos_EHZ2-ObjPos_Index
		dc.w ObjPos_EHZ3-ObjPos_Index
		dc.w ObjPos_EHZ4-ObjPos_Index

		dc.w ObjPos_HPZ1-ObjPos_Index
		dc.w ObjPos_HPZ2-ObjPos_Index
		dc.w ObjPos_HPZ3-ObjPos_Index
		dc.w ObjPos_HPZ4-ObjPos_Index

		dc.w ObjPos_HTZ1-ObjPos_Index
		dc.w ObjPos_HTZ2-ObjPos_Index
		dc.w ObjPos_HTZ3-ObjPos_Index
		dc.w ObjPos_HTZ4-ObjPos_Index

		dc.w ObjPos_MTZ1-ObjPos_Index
		dc.w ObjPos_MTZ2-ObjPos_Index
		dc.w ObjPos_MTZ3-ObjPos_Index
		dc.w ObjPos_MTZ4-ObjPos_Index

		dc.w ObjPos_LV071-ObjPos_Index
		dc.w ObjPos_LV072-ObjPos_Index
		dc.w ObjPos_LV073-ObjPos_Index
		dc.w ObjPos_LV074-ObjPos_Index

		dc.w ObjPos_SMZ1-ObjPos_Index
		dc.w ObjPos_SMZ2-ObjPos_Index
		dc.w ObjPos_SMZ3-ObjPos_Index
		dc.w ObjPos_SMZ4-ObjPos_Index

		dc.w ObjPos_LV091-ObjPos_Index
		dc.w ObjPos_LV092-ObjPos_Index
		dc.w ObjPos_LV093-ObjPos_Index
		dc.w ObjPos_LV094-ObjPos_Index

		dc.w ObjPos_LV0A1-ObjPos_Index
		dc.w ObjPos_LV0A2-ObjPos_Index
		dc.w ObjPos_LV0A3-ObjPos_Index
		dc.w ObjPos_LV0A4-ObjPos_Index

		dc.w ObjPos_LV0B1-ObjPos_Index
		dc.w ObjPos_LV0B2-ObjPos_Index
		dc.w ObjPos_LV0B3-ObjPos_Index
		dc.w ObjPos_LV0B4-ObjPos_Index

		dc.w ObjPos_LV0C1-ObjPos_Index
		dc.w ObjPos_LV0C2-ObjPos_Index
		dc.w ObjPos_LV0C3-ObjPos_Index
		dc.w ObjPos_LV0C4-ObjPos_Index

		dc.w ObjPos_LV0D1-ObjPos_Index
		dc.w ObjPos_LV0D2-ObjPos_Index
		dc.w ObjPos_LV0D3-ObjPos_Index
		dc.w ObjPos_LV0D4-ObjPos_Index

		dc.w ObjPos_LV0E1-ObjPos_Index
		dc.w ObjPos_LV0E2-ObjPos_Index
		dc.w ObjPos_LV0E3-ObjPos_Index
		dc.w ObjPos_LV0E4-ObjPos_Index

		dc.w ObjPos_LV0F1-ObjPos_Index
		dc.w ObjPos_LV0F2-ObjPos_Index
		dc.w ObjPos_LV0F3-ObjPos_Index
		dc.w ObjPos_LV0F4-ObjPos_Index

		ObjectLayoutBoundary
ObjPos_GHZ1:	ObjectLayoutFile "level/objects/GHZ_1.bin"
		ObjectLayoutBoundary
ObjPos_GHZ2:	ObjectLayoutFile "level/objects/GHZ_2.bin"
		ObjectLayoutBoundary
ObjPos_GHZ3:	ObjectLayoutFile "level/objects/GHZ_3.bin"
		ObjectLayoutBoundary
ObjPos_GHZ4:	ObjectLayoutFile "level/objects/GHZ_4.bin"
		ObjectLayoutBoundary
ObjPos_LZ1:	ObjectLayoutFile "level/objects/LZ_1.bin"
		ObjectLayoutBoundary
ObjPos_LZ2:	ObjectLayoutFile "level/objects/LZ_2.bin"
		ObjectLayoutBoundary
ObjPos_LZ3:	ObjectLayoutFile "level/objects/LZ_3.bin"
		ObjectLayoutBoundary
ObjPos_LZ4:	ObjectLayoutFile "level/objects/LZ_4.bin"
		ObjectLayoutBoundary
ObjPos_CPZ1:	ObjectLayoutFile "level/objects/CPZ_1.bin"
		ObjectLayoutBoundary
ObjPos_CPZ2:	ObjectLayoutFile "level/objects/CPZ_2.bin"
		ObjectLayoutBoundary
ObjPos_CPZ3:	ObjectLayoutFile "level/objects/CPZ_3.bin"
		ObjectLayoutBoundary
ObjPos_CPZ4:	ObjectLayoutFile "level/objects/CPZ_4.bin"
		ObjectLayoutBoundary
ObjPos_EHZ1:	ObjectLayoutFile "level/objects/EHZ_1.bin"
		ObjectLayoutBoundary
ObjPos_EHZ2:	ObjectLayoutFile "level/objects/EHZ_2.bin"
		ObjectLayoutBoundary
ObjPos_EHZ3:	ObjectLayoutFile "level/objects/EHZ_3.bin"
		ObjectLayoutBoundary
ObjPos_EHZ4:	ObjectLayoutFile "level/objects/EHZ_4.bin"
		ObjectLayoutBoundary
ObjPos_HPZ1:	ObjectLayoutFile "level/objects/HPZ_1.bin"
		ObjectLayoutBoundary
ObjPos_HPZ2:	ObjectLayoutFile "level/objects/HPZ_2.bin"
		ObjectLayoutBoundary
ObjPos_HPZ3:	ObjectLayoutFile "level/objects/HPZ_3.bin"
		ObjectLayoutBoundary
ObjPos_HPZ4:	ObjectLayoutFile "level/objects/HPZ_4.bin"
		ObjectLayoutBoundary
ObjPos_HTZ1:	ObjectLayoutFile "level/objects/HTZ_1.bin"
		ObjectLayoutBoundary
ObjPos_HTZ2:	ObjectLayoutFile "level/objects/HTZ_2.bin"
		ObjectLayoutBoundary
ObjPos_HTZ3:	ObjectLayoutFile "level/objects/HTZ_3.bin"
		ObjectLayoutBoundary
ObjPos_HTZ4:	ObjectLayoutFile "level/objects/HTZ_4.bin"
		ObjectLayoutBoundary
ObjPos_MTZ1:	ObjectLayoutFile "level/objects/MTZ_1.bin"
		ObjectLayoutBoundary
ObjPos_MTZ2:	ObjectLayoutFile "level/objects/MTZ_2.bin"
		ObjectLayoutBoundary
ObjPos_MTZ3:	ObjectLayoutFile "level/objects/MTZ_3.bin"
		ObjectLayoutBoundary
ObjPos_MTZ4:	ObjectLayoutFile "level/objects/MTZ_4.bin"
		ObjectLayoutBoundary
ObjPos_LV071:	ObjectLayoutFile "level/objects/LV07_1.bin"
		ObjectLayoutBoundary
ObjPos_LV072:	ObjectLayoutFile "level/objects/LV07_2.bin"
		ObjectLayoutBoundary
ObjPos_LV073:	ObjectLayoutFile "level/objects/LV07_3.bin"
		ObjectLayoutBoundary
ObjPos_LV074:	ObjectLayoutFile "level/objects/LV07_4.bin"
		ObjectLayoutBoundary
ObjPos_SMZ1:	ObjectLayoutFile "level/objects/SMZ_1.bin"
		ObjectLayoutBoundary
ObjPos_SMZ2:	ObjectLayoutFile "level/objects/SMZ_2.bin"
		ObjectLayoutBoundary
ObjPos_SMZ3:	ObjectLayoutFile "level/objects/SMZ_3.bin"
		ObjectLayoutBoundary
ObjPos_SMZ4:	ObjectLayoutFile "level/objects/SMZ_4.bin"
		ObjectLayoutBoundary
ObjPos_LV091:	ObjectLayoutFile "level/objects/LV09_1.bin"
		ObjectLayoutBoundary
ObjPos_LV092:	ObjectLayoutFile "level/objects/LV09_2.bin"
		ObjectLayoutBoundary
ObjPos_LV093:	ObjectLayoutFile "level/objects/LV09_3.bin"
		ObjectLayoutBoundary
ObjPos_LV094:	ObjectLayoutFile "level/objects/LV09_4.bin"
		ObjectLayoutBoundary
ObjPos_LV0A1:	ObjectLayoutFile "level/objects/LV0A_1.bin"
		ObjectLayoutBoundary
ObjPos_LV0A2:	ObjectLayoutFile "level/objects/LV0A_2.bin"
		ObjectLayoutBoundary
ObjPos_LV0A3:	ObjectLayoutFile "level/objects/LV0A_3.bin"
		ObjectLayoutBoundary
ObjPos_LV0A4:	ObjectLayoutFile "level/objects/LV0A_4.bin"
		ObjectLayoutBoundary
ObjPos_LV0B1:	ObjectLayoutFile "level/objects/LV0B_1.bin"
		ObjectLayoutBoundary
ObjPos_LV0B2:	ObjectLayoutFile "level/objects/LV0B_2.bin"
		ObjectLayoutBoundary
ObjPos_LV0B3:	ObjectLayoutFile "level/objects/LV0B_3.bin"
		ObjectLayoutBoundary
ObjPos_LV0B4:	ObjectLayoutFile "level/objects/LV0B_4.bin"
		ObjectLayoutBoundary
ObjPos_LV0C1:	ObjectLayoutFile "level/objects/LV0C_1.bin"
		ObjectLayoutBoundary
ObjPos_LV0C2:	ObjectLayoutFile "level/objects/LV0C_2.bin"
		ObjectLayoutBoundary
ObjPos_LV0C3:	ObjectLayoutFile "level/objects/LV0C_3.bin"
		ObjectLayoutBoundary
ObjPos_LV0C4:	ObjectLayoutFile "level/objects/LV0C_4.bin"
		ObjectLayoutBoundary
ObjPos_LV0D1:	ObjectLayoutFile "level/objects/LV0D_1.bin"
		ObjectLayoutBoundary
ObjPos_LV0D2:	ObjectLayoutFile "level/objects/LV0D_2.bin"
		ObjectLayoutBoundary
ObjPos_LV0D3:	ObjectLayoutFile "level/objects/LV0D_3.bin"
		ObjectLayoutBoundary
ObjPos_LV0D4:	ObjectLayoutFile "level/objects/LV0D_4.bin"
		ObjectLayoutBoundary
ObjPos_LV0E1:	ObjectLayoutFile "level/objects/LV0E_1.bin"
		ObjectLayoutBoundary
ObjPos_LV0E2:	ObjectLayoutFile "level/objects/LV0E_2.bin"
		ObjectLayoutBoundary
ObjPos_LV0E3:	ObjectLayoutFile "level/objects/LV0E_3.bin"
		ObjectLayoutBoundary
ObjPos_LV0E4:	ObjectLayoutFile "level/objects/LV0E_4.bin"
		ObjectLayoutBoundary
ObjPos_LV0F1:	ObjectLayoutFile "level/objects/LV0F_1.bin"
		ObjectLayoutBoundary
ObjPos_LV0F2:	ObjectLayoutFile "level/objects/LV0F_2.bin"
		ObjectLayoutBoundary
ObjPos_LV0F3:	ObjectLayoutFile "level/objects/LV0F_3.bin"
		ObjectLayoutBoundary
ObjPos_LV0F4:	ObjectLayoutFile "level/objects/LV0F_4.bin"
		ObjectLayoutBoundary
ObjPos_Null:	ObjectLayoutFile "level/objects/S1_Ending.bin"
		ObjectLayoutBoundary
		even
; ---------------------------------------------------------------------------
; ---------------------------------------------------------------------------
; Ring layouts; one entry per act, four entries per zone
; ---------------------------------------------------------------------------
; Ring layouts by zone, act and era (Present, Past, Good Future, Bad Future).
RingPositions_AllEras	macro	layout
		dc.w	layout-RingPos_Index,layout-RingPos_Index
		dc.w	layout-RingPos_Index,layout-RingPos_Index
		endm

RingPos_Index:
		RingPositions_AllEras	RingPos_GHZ1
		RingPositions_AllEras	RingPos_GHZ2
		RingPositions_AllEras	RingPos_GHZ3
		RingPositions_AllEras	RingPos_GHZ4

		RingPositions_AllEras	RingPos_LZ1
		RingPositions_AllEras	RingPos_LZ2
		RingPositions_AllEras	RingPos_LZ3
		RingPositions_AllEras	RingPos_LZ4

		RingPositions_AllEras	RingPos_CPZ1
		RingPositions_AllEras	RingPos_CPZ2
		RingPositions_AllEras	RingPos_CPZ3
		RingPositions_AllEras	RingPos_CPZ4

		RingPositions_AllEras	RingPos_EHZ1
		RingPositions_AllEras	RingPos_EHZ2
		RingPositions_AllEras	RingPos_EHZ3
		RingPositions_AllEras	RingPos_EHZ4

		RingPositions_AllEras	RingPos_HPZ1
		RingPositions_AllEras	RingPos_HPZ2
		RingPositions_AllEras	RingPos_HPZ3
		RingPositions_AllEras	RingPos_HPZ4

		RingPositions_AllEras	RingPos_HTZ1
		RingPositions_AllEras	RingPos_HTZ2
		RingPositions_AllEras	RingPos_HTZ3
		RingPositions_AllEras	RingPos_HTZ4

		RingPositions_AllEras	RingPos_MTZ1
		RingPositions_AllEras	RingPos_MTZ2
		RingPositions_AllEras	RingPos_MTZ3
		RingPositions_AllEras	RingPos_MTZ4

		RingPositions_AllEras	RingPos_LV071
		RingPositions_AllEras	RingPos_LV072
		RingPositions_AllEras	RingPos_LV073
		RingPositions_AllEras	RingPos_LV074

		RingPositions_AllEras	RingPos_SMZ1
		RingPositions_AllEras	RingPos_SMZ2
		RingPositions_AllEras	RingPos_SMZ3
		RingPositions_AllEras	RingPos_SMZ4

		RingPositions_AllEras	RingPos_LV091
		RingPositions_AllEras	RingPos_LV092
		RingPositions_AllEras	RingPos_LV093
		RingPositions_AllEras	RingPos_LV094

		RingPositions_AllEras	RingPos_LV0A1
		RingPositions_AllEras	RingPos_LV0A2
		RingPositions_AllEras	RingPos_LV0A3
		RingPositions_AllEras	RingPos_LV0A4

		RingPositions_AllEras	RingPos_LV0B1
		RingPositions_AllEras	RingPos_LV0B2
		RingPositions_AllEras	RingPos_LV0B3
		RingPositions_AllEras	RingPos_LV0B4

		RingPositions_AllEras	RingPos_LV0C1
		RingPositions_AllEras	RingPos_LV0C2
		RingPositions_AllEras	RingPos_LV0C3
		RingPositions_AllEras	RingPos_LV0C4

		RingPositions_AllEras	RingPos_LV0D1
		RingPositions_AllEras	RingPos_LV0D2
		RingPositions_AllEras	RingPos_LV0D3
		RingPositions_AllEras	RingPos_LV0D4

		RingPositions_AllEras	RingPos_LV0E1
		RingPositions_AllEras	RingPos_LV0E2
		RingPositions_AllEras	RingPos_LV0E3
		RingPositions_AllEras	RingPos_LV0E4

		dc.w	RingPos_LV0F1-RingPos_Index, RingPos_LV0F1_Past-RingPos_Index
		dc.w	RingPos_LV0F1_GoodFuture-RingPos_Index, RingPos_LV0F1_BadFuture-RingPos_Index
		dc.w	RingPos_LV0F2-RingPos_Index
		dc.w	RingPos_LV0F2_Past-RingPos_Index
		dc.w	RingPos_LV0F2_GoodFuture-RingPos_Index
		dc.w	RingPos_LV0F2_BadFuture-RingPos_Index
		RingPositions_AllEras	RingPos_LV0F3
		RingPositions_AllEras	RingPos_LV0F4
RingPos_Index_End:
	if	RingPos_Index_End-RingPos_Index<>LevelActCount*4*2
		fatal	"Ring positions need four era offsets for every act."
	endif

RingPos_GHZ1:	binclude	"level/rings/GHZ_1.bin"
		even
RingPos_GHZ2:	binclude	"level/rings/GHZ_2.bin"
		even
RingPos_GHZ3:	binclude	"level/rings/GHZ_3.bin"
		even
RingPos_GHZ4:	binclude	"level/rings/GHZ_4.bin"
		even
RingPos_LZ1:	binclude	"level/rings/LZ_1.bin"
		even
RingPos_LZ2:	binclude	"level/rings/LZ_2.bin"
		even
RingPos_LZ3:	binclude	"level/rings/LZ_3.bin"
		even
RingPos_LZ4:	binclude	"level/rings/LZ_4.bin"
		even
RingPos_CPZ1:	binclude	"level/rings/CPZ_1.bin"
		even
RingPos_CPZ2:	binclude	"level/rings/CPZ_2.bin"
		even
RingPos_CPZ3:	binclude	"level/rings/CPZ_3.bin"
		even
RingPos_CPZ4:	binclude	"level/rings/CPZ_4.bin"
		even
RingPos_EHZ1:	binclude	"level/rings/EHZ_1.bin"
		even
RingPos_EHZ2:	binclude	"level/rings/EHZ_2.bin"
		even
RingPos_EHZ3:	binclude	"level/rings/EHZ_3.bin"
		even
RingPos_EHZ4:	binclude	"level/rings/EHZ_4.bin"
		even
RingPos_HPZ1:	binclude	"level/rings/HPZ_1.bin"
		even
RingPos_HPZ2:	binclude	"level/rings/HPZ_2.bin"
		even
RingPos_HPZ3:	binclude	"level/rings/HPZ_3.bin"
		even
RingPos_HPZ4:	binclude	"level/rings/HPZ_4.bin"
		even
RingPos_HTZ1:	binclude	"level/rings/HTZ_1.bin"
		even
RingPos_HTZ2:	binclude	"level/rings/HTZ_2.bin"
		even
RingPos_HTZ3:	binclude	"level/rings/HTZ_3.bin"
		even
RingPos_HTZ4:	binclude	"level/rings/HTZ_4.bin"
		even
RingPos_MTZ1:	binclude	"level/rings/MTZ_1.bin"
		even
RingPos_MTZ2:	binclude	"level/rings/MTZ_2.bin"
		even
RingPos_MTZ3:	binclude	"level/rings/MTZ_3.bin"
		even
RingPos_MTZ4:	binclude	"level/rings/MTZ_4.bin"
		even
RingPos_LV071:	binclude	"level/rings/LV07_1.bin"
		even
RingPos_LV072:	binclude	"level/rings/LV07_2.bin"
		even
RingPos_LV073:	binclude	"level/rings/LV07_3.bin"
		even
RingPos_LV074:	binclude	"level/rings/LV07_4.bin"
		even
RingPos_SMZ1:	binclude	"level/rings/SMZ_1.bin"
		even
RingPos_SMZ2:	binclude	"level/rings/SMZ_2.bin"
		even
RingPos_SMZ3:	binclude	"level/rings/SMZ_3.bin"
		even
RingPos_SMZ4:	binclude	"level/rings/SMZ_4.bin"
		even
RingPos_LV091:	binclude	"level/rings/LV09_1.bin"
		even
RingPos_LV092:	binclude	"level/rings/LV09_2.bin"
		even
RingPos_LV093:	binclude	"level/rings/LV09_3.bin"
		even
RingPos_LV094:	binclude	"level/rings/LV09_4.bin"
		even
RingPos_LV0A1:	binclude	"level/rings/LV0A_1.bin"
		even
RingPos_LV0A2:	binclude	"level/rings/LV0A_2.bin"
		even
RingPos_LV0A3:	binclude	"level/rings/LV0A_3.bin"
		even
RingPos_LV0A4:	binclude	"level/rings/LV0A_4.bin"
		even
RingPos_LV0B1:	binclude	"level/rings/LV0B_1.bin"
		even
RingPos_LV0B2:	binclude	"level/rings/LV0B_2.bin"
		even
RingPos_LV0B3:	binclude	"level/rings/LV0B_3.bin"
		even
RingPos_LV0B4:	binclude	"level/rings/LV0B_4.bin"
		even
RingPos_LV0C1:	binclude	"level/rings/LV0C_1.bin"
		even
RingPos_LV0C2:	binclude	"level/rings/LV0C_2.bin"
		even
RingPos_LV0C3:	binclude	"level/rings/LV0C_3.bin"
		even
RingPos_LV0C4:	binclude	"level/rings/LV0C_4.bin"
		even
RingPos_LV0D1:	binclude	"level/rings/LV0D_1.bin"
		even
RingPos_LV0D2:	binclude	"level/rings/LV0D_2.bin"
		even
RingPos_LV0D3:	binclude	"level/rings/LV0D_3.bin"
		even
RingPos_LV0D4:	binclude	"level/rings/LV0D_4.bin"
		even
RingPos_LV0E1:	binclude	"level/rings/LV0E_1.bin"
		even
RingPos_LV0E2:	binclude	"level/rings/LV0E_2.bin"
		even
RingPos_LV0E3:	binclude	"level/rings/LV0E_3.bin"
		even
RingPos_LV0E4:	binclude	"level/rings/LV0E_4.bin"
		even
RingPos_LV0F1:	binclude	"level/rings/LV0F_1.bin"
		even
RingPos_LV0F1_Past:
		binclude	"level/rings/past/LV0F_1.bin"
		even
RingPos_LV0F1_GoodFuture:
		binclude	"level/rings/good future/LV0F_1.bin"
		even
RingPos_LV0F1_BadFuture:
		binclude	"level/rings/bad future/LV0F_1.bin"
		even
RingPos_LV0F2:
		binclude	"level/rings/LV0F_2.bin"
		even
RingPos_LV0F2_Past:
		binclude	"level/rings/past/LV0F_2.bin"
		even
RingPos_LV0F2_GoodFuture:
		binclude	"level/rings/good future/LV0F_2.bin"
		even
RingPos_LV0F2_BadFuture:
		binclude	"level/rings/bad future/LV0F_2.bin"
		even
RingPos_LV0F3:	binclude	"level/rings/LV0F_3.bin"
		even
RingPos_LV0F4:	binclude	"level/rings/LV0F_4.bin"
		even
RingPos_Data_End:
	if	RingPos_Data_End-RingPos_Index>$8000
		fatal	"Ring position data exceeds the signed word offset range."
	endif
; ---------------------------------------------------------------------------
SpriteTerminator:
		ObjectLayoutBoundary
; -------------------------------------------------------------------------------
Art_InstaShield:	binclude "art/uncompressed/Insta-Shield.unc"
Art_InstaShield_End:
Art_FireShield:	binclude "art/uncompressed/Fire Shield.unc"
Art_FireShield_End:
Art_LightningShield:	binclude "art/uncompressed/Lightning Shield.unc"
Art_LightningShield_End:
Art_LightningShield_Sparks = Art_LightningShield_End-5*tile_size
Art_BubbleShield:	binclude "art/uncompressed/Bubble Shield.unc"
Art_BubbleShield_End:
Art_S1SS_Shields:	binclude "art/uncompressed/Special stage Shields.unc"
Art_S1SS_Shield = Art_S1SS_Shields
Art_S1SS_FireShield = Art_S1SS_Shield+(Art_Shield_End-Art_Shield)
Art_S1SS_LightningShield = Art_S1SS_FireShield+(Art_FireShield_End-Art_FireShield)
Art_S1SS_BubbleShield = Art_S1SS_LightningShield+(Art_LightningShield_End-Art_LightningShield)
Art_S1SS_InstaShield = Art_S1SS_BubbleShield+(Art_BubbleShield_End-Art_BubbleShield)
		even

Kospm_SMZAtlas:	binclude	"art/moduled kosinski/SMZ Sprite Atlas.kospm"
		even
Kospm_IndustrialFloor:	binclude "art/moduled kosinski/Collapsing Floor (Industrial).kospm"
		even
Kospm_SwingSpikeball:	binclude "art/moduled kosinski/Swinging Spikeball.kospm"
		even
Kospm_IndustrialBlock:	binclude "art/moduled kosinski/Moving Block (Industrial).kospm"
		even

Eni_S3LevelSelect:
		binclude	"mappings/misc/S3 Level Select.eni"
		even
Art_S3LevelSelectBackground:
		binclude	"art/uncompressed/S3 Level Select Background.unc"
		even

Art_MMZ1Animated:
		binclude	"art/uncompressed/MMZ1 Animated.unc"
		even
Art_MMZ2Animated:
		binclude	"art/uncompressed/MMZ2 Animated.unc"
		even

Art_SMZSmoke:	binclude	"art/uncompressed/SMZ Smoke.bin"
		even
		include		"_inc/DebugList.asm"

; Title-only code is reached by absolute pointers, outside the main object code.
		include		"objects/91 Title Sonic And Tails.asm"
		include		"_inc/Blue Spheres Scene.asm"

; Embed the separate CD-CPU program at its execution address. The MD loader
; copies this ROM image to CD PRG RAM before starting MCD_SubEntry.
		include "_definitions/Compressed Assets.asm"
MCD_SubProgram:
		phase	0
		include "mcd-main.asm"
		dephase
MCD_SubProgramEnd:
		if (MCD_SubProgramEnd-MCD_SubProgram)>MCD_BIOS_RAM_End
			fatal "Mode 1 bootstrap overlaps the first user PRG-RAM allocation"
		endif

	if	AdvancedHandler=1
; ===========================================================================
; ---------------------------------------------------------------------------
; Debugging modules
; ---------------------------------------------------------------------------

	include	"SampleDebugger.asm"
	include	"ErrorHandler.asm"
AdvancedHandler_End:

	else
	;	align	$2FFFFF			; Pad to 3MB
		even
	endif
; ---------------------------------------------------------------------------
; Sprite mappings and DPLCs
; Keep this block after code and bank-aligned data. Use Obj_Index order.
; Sprite animation scripts live with their object code.
; ---------------------------------------------------------------------------

; Shared screen and prepared boss mappings
Map_obj21:	include	"mappings/sprite/obj21.asm"
		even
		; CPZ2 loads its attachments with the shared pod. Other arenas remain deferred.
		; S2 arenas may reuse attachment tiles for the capsule after retiring
		; the weapon. Keep the shared exhaust and monitors outside that range.
		include "mappings/sprite/CPZ Boss.asm"
		include "mappings/sprite/ARZ Boss.asm"
		include "mappings/sprite/CNZ Boss.asm"
		include "mappings/sprite/MCZ Boss.asm"
		include "mappings/sprite/MTZ Boss.asm"
		include "mappings/spriteDPLC/MCZ boss drills.asm"
		if (MOMPASS>1)&&(ArtTile_BossWeapons+CPZBoss_WeaponTiles>ArtTile_CPZBossSmoke)
			fatal "CPZ weapons overlap the smoke"
		endif
		if ArtTile_CPZBossSmoke+16>ArtTile_Prison_Capsule
			fatal "CPZ smoke overlaps the capsule"
		endif
		if (MOMPASS>1)&&(ArtTile_BossWeapons+ARZBoss_WeaponTiles>ArtTile_Eggman_Exhaust)
			fatal "Prepared ARZ weapons overlap the shared exhaust"
		endif
		if (MOMPASS>1)&&(ArtTile_BossWeapons+CNZBoss_WeaponTiles>ArtTile_Eggman_Exhaust)
			fatal "Prepared CNZ weapons overlap the shared exhaust"
		endif
		if (MOMPASS>1)&&(ArtTile_BossWeapons+MCZBoss_WeaponTiles>ArtTile_Eggman_Exhaust)
			fatal "Prepared MCZ weapons overlap the shared exhaust"
		endif
		if (MOMPASS>1)&&(ArtTile_BossWeapons+MTZBoss_WeaponTiles>ArtTile_Eggman_Exhaust)
			fatal "Prepared MTZ weapons overlap the shared exhaust"
		endif
		even

; Blue Spheres scene sprites use private slots outside Obj_Index.
		include "mappings/sprite/Blue Spheres/Icons.asm"
		include "mappings/sprite/Blue Spheres/Get Blue Spheres.asm"
		include "mappings/sprite/Blue Spheres/Sphere.asm"
		even
		include "mappings/sprite/Blue Spheres/Ring.asm"
		even
		include "mappings/sprite/Blue Spheres/Chaos Emerald.asm"
		even
		include "mappings/sprite/Blue Spheres/Super Emerald.asm"
		even
		include "mappings/sprite/Blue Spheres/Sonic.asm"
		even
		include "mappings/sprite/Blue Spheres/Knuckles.asm"
		even
		include "mappings/sprite/Blue Spheres/Tails.asm"
		even
		include "mappings/sprite/Blue Spheres/Tails tails.asm"
		even
		include "mappings/sprite/Blue Spheres/Results Text.asm"
		even
		include "mappings/sprite/Blue Spheres/Results Numbers.asm"
		even
BlueSpheres_ResultPoseMap:
		dc.w .B0-BlueSpheres_ResultPoseMap,.B1-BlueSpheres_ResultPoseMap,.B2-BlueSpheres_ResultPoseMap,.B3-BlueSpheres_ResultPoseMap
.B0:	dc.w 2
		dc.b $EC,$D,0,0,$FF,$EA
		dc.b $FC,$A,0,8,$FF,$F2
.B1:	dc.w 3
		dc.b $EC,8,0,0,$FF,$EF
		dc.b $F4,$D,0,3,$FF,$EF
		dc.b 4,9,0,$B,$FF,$EF
.B2:	dc.w 3
		dc.b $EC,8,0,0,$FF,$EF
		dc.b $F4,$D,0,3,$FF,$EF
		dc.b 4,9,0,$B,$FF,$EF
.B3:	dc.w 3
		dc.b $EC,8,0,0,$FF,$EF
		dc.b $F4,$D,0,3,$FF,$EF
		dc.b 4,9,0,$B,$FF,$EF
BlueSpheres_ResultPoseDPLC:
		dc.w .B0-BlueSpheres_ResultPoseDPLC,.B1-BlueSpheres_ResultPoseDPLC,.B2-BlueSpheres_ResultPoseDPLC,.B3-BlueSpheres_ResultPoseDPLC
.B0:	dc.w 2,$7000,$8008
.B1:	dc.w 3,$2011,$7014,$501C
.B2:	dc.w 3,$2011,$7022,$501C
.B3:	dc.w 3,$2011,$702A,$501C

; $01 Sonic
Map_Sonic:	binclude	"mappings/sprite/Sonic Mappings.bin"
		even
Map_MiniSonic:	binclude	"mappings/sprite/Mini Sonic.bin"
Map_MiniKnuckles:	binclude	"mappings/sprite/Mini Knuckles.bin"
		even
SonicDynPLC:	binclude	"mappings/spriteDPLC/Sonic DPLCs.bin"
		even
MiniSonicDynPLC:	binclude	"mappings/spriteDPLC/Mini Sonic.bin"
MiniKnucklesDynPLC:	binclude	"mappings/spriteDPLC/Mini Knuckles.bin"
		even

; $02 Tails
Map_Tails:	include		"mappings/sprite/Tails.asm"
		even
Map_MiniTails:	binclude	"mappings/sprite/Mini Tails.bin"
		even
TailsDynPLC:	include		"mappings/spriteDPLC/Tails.asm"
		even
MiniTailsDynPLC:	binclude	"mappings/spriteDPLC/Mini Tails.bin"
		even

; $03 Tails' tails
Map_Tails_Tail:	include "mappings/sprite/Tails tails.asm"
		even
Map_MiniTailsTail:	binclude	"mappings/sprite/Mini Tails tails.bin"
		even
TailsTailsDynPLC:	include "mappings/spriteDPLC/Tails tails.asm"
		even
MiniTailsTailDynPLC:	binclude	"mappings/spriteDPLC/Mini Tails tails.bin"
		even

; $04 Rotating special stage
S1SS_MapIndex:	include	"_inc/Special Stage Mappings & VRAM Pointers.asm"
S1SS_MapIndex_End:
; ---------------------------------------------------------------------------
; These mappings use Sonic 1's format. The backbone of sprite rotation
; ---------------------------------------------------------------------------
Map_SSWalls:	binclude	"mappings/sprite/S1/SS Walls.bin"
Map_SS_R:	binclude	"mappings/sprite/S1/SS R Block.bin"
Map_SS_Glass:	binclude	"mappings/sprite/S1/SS Glass Block.bin"
Map_SS_Up:	binclude	"mappings/sprite/S1/SS UP Block.bin"
Map_SS_Down:	binclude	"mappings/sprite/S1/SS DOWN Block.bin"
Map_SS_Ring:	binclude	"mappings/sprite/S1/SS Rings.bin"
Map_SS_Bump:	binclude	"mappings/sprite/S1/SS Bumper.bin"
		even
		include	"mappings/sprite/S1/SS Chaos Emeralds.asm"
		even
; Use the same 16x16 ring and flipped four-tile pickup sparkle as the
; rotating grid, but in the ordinary six-byte-piece object mapping format.
Map_S1SSMagneticRing:
		dc.w .ring-Map_S1SSMagneticRing,.spark1-Map_S1SSMagneticRing,.spark2-Map_S1SSMagneticRing,.spark3-Map_S1SSMagneticRing,.spark4-Map_S1SSMagneticRing
.ring:		dc.w 1
		dc.b -8,5
		dc.w 0,-8
.spark1:	dc.w 1
		dc.b -8,5
		dc.w ArtTile_SS_Sparkles-ArtTile_SS_Rings,-8
.spark2:	dc.w 1
		dc.b -8,5
		dc.w $1800+(ArtTile_SS_Sparkles-ArtTile_SS_Rings),-8
.spark3:	dc.w 1
		dc.b -8,5
		dc.w $0800+(ArtTile_SS_Sparkles-ArtTile_SS_Rings),-8
.spark4:	dc.w 1
		dc.b -8,5
		dc.w $1000+(ArtTile_SS_Sparkles-ArtTile_SS_Rings),-8
		even
DPLC_SpecialStageSonic:	binclude "mappings/spriteDPLC/Special stage Sonic.bin"
DPLC_SpecialStageKnuckles:	binclude "mappings/spriteDPLC/Special stage Knuckles.bin"
		even
DPLC_SpecialStageTailsTail:	binclude "mappings/spriteDPLC/Special stage Tails tails.bin"
		even

; $05 Spindash dust
Map_SpindashDust:
		include "mappings/sprite/Spindash Dust.asm"
		even
DPLC_SpindashDust:
		include "mappings/spriteDPLC/Spindash Dust.asm"
		even

; $06 Water splash
Map_Splash:	include	"mappings/sprite/Water splash.asm"
		even
DPLC_Splash:
		include "mappings/spriteDPLC/Water splash.asm"
		even

; $07-$08 Bubbles and air countdown
Map_Bubbles:	include	"mappings/sprite/Bubbles.asm"
		even
DPLC_AirCountdown:
		dc.w .empty-DPLC_AirCountdown
		dc.w .runs+0*4-DPLC_AirCountdown,.runs+1*4-DPLC_AirCountdown
		dc.w .runs+2*4-DPLC_AirCountdown,.runs+3*4-DPLC_AirCountdown
		dc.w .runs+4*4-DPLC_AirCountdown,.runs+5*4-DPLC_AirCountdown
		dc.w .runs+6*4-DPLC_AirCountdown,.runs+7*4-DPLC_AirCountdown
		dc.w .runs+8*4-DPLC_AirCountdown,.runs+9*4-DPLC_AirCountdown
.empty:	dc.w 0
.runs:
		dc.w 1,$5000+0*6,1,$5000+1*6,1,$5000+2*6,1,$5000+3*6,1,$5000+4*6
		dc.w 1,$5000+5*6,1,$5000+6*6,1,$5000+7*6,1,$5000+8*6,1,$5000+9*6
		even

; $09 Water surface
Map_Obj07:	binclude	"mappings/sprite/Water surface.bin"
		even
DPLC_Water_Surface:
		include	"mappings/spriteDPLC/Water Surface.asm"
		even

; $0A Collision switcher and revolving door
Map_Obj03:	binclude	"mappings/sprite/Patch switcher.bin"
		even
Map_MMZ_RevolveDoor:
		binclude "mappings/sprite/MMZ RevolveDoor.bin"
		even

; $0C Tilting platform
Map_Obj0B:	binclude	"mappings/sprite/Tilting Platform.bin"
		even

; $0D Labyrinth flapdoor
Map_Flap:	binclude	"mappings/sprite/Flapping Door.bin"
		even
		include "mappings/sprite/Harpoon.asm"
		even

; $0E Animals
Map_Animals1:	binclude	"mappings/sprite/Map - Chicken Flicky Eagle.bin"
		even
Map_Animals2:	binclude	"mappings/sprite/Map - Bear Pig Squirrel Mouse Monkey.bin"
		even
Map_Animals3:	binclude	"mappings/sprite/Map - Turtle.bin"
		even
Map_Animals4:	binclude	"mappings/sprite/Map - Seal.bin"
		even
Map_Animals5:	binclude	"mappings/sprite/Map - Rabbit Penguin.bin"
		even

; $0F-$11 Rings
Map_Ring:	binclude	"mappings/sprite/Ring.bin"
		even
MapUnc_Rings:	include	"mappings/sprite/Ring.asm"
		even

; $12 Monitor
		include "mappings/sprite/Monitor.asm"
		even
MonitorArt_Maps:	dc.l Map_Obj26,Map_MonitorSlot1,Map_MonitorSlot2,Map_MonitorSlot3
		even
DPLC_MonitorIcons:	binclude "mappings/spriteDPLC/Monitor.bin"
		even
Map_MonitorRetired:
		dc.w	2,0
		even

; $14 Springs
Map_obj41:	binclude	"mappings/sprite/Spring.bin"
		even
Map_obj41a:	binclude	"mappings/sprite/Spring (Yellow).bin"
		even
Map_MovSpring:	binclude	"mappings/sprite/Wheel for the moving spring.bin"
		even

; $15 Spikes
Map_Obj36:	binclude	"mappings/sprite/Spikes.bin"
		even

; $16 Descending lift
Map_Obj16:	binclude	"mappings/sprite/HTZ Descending lift.bin"
		even

; $17 Swinging platforms
Map_SwingRail: binclude "mappings/sprite/Swinging platform rail.bin"
		even
Map_SwingRail_SLZ: binclude "mappings/sprite/SLZ Swinging Platform rail.bin"
		even
Map_SwingRail_SMZ: binclude "mappings/sprite/SMZ Swing rail.bin"
		even
Map_Obj17:	binclude	"mappings/sprite/Swinging platform.bin"
		even
Map_Obj17_SLZ:	binclude	"mappings/sprite/SLZ Swinging Platform.bin"
		even
Map_SMZ_Swing:	binclude	"mappings/sprite/SMZ Swing.bin"
		even

; $18 Moving platforms
Map_Obj18_GHZ:	binclude	"mappings/sprite/18 - GHZ platform mappings.bin"
		even
Map_Obj18_EHZ:	binclude	"mappings/sprite/18 - EHZ platform mappings.bin"
		even

; $19 Chemical Plant platform
Map_CPZBooster:	binclude	"mappings/sprite/CPZ Booster.bin"
		even
Map_CPZGate:	binclude	"mappings/sprite/CPZ Gate.bin"
		even
Map_CPZCap:	binclude	"mappings/sprite/CPZ Cap.bin"
		even
Map_CPZLever:	binclude	"mappings/sprite/CPZ Lever.bin"
		even
Map_CPZFloat:	binclude	"mappings/sprite/CPZ Float.bin"
		even
Map_CPZExit:	binclude	"mappings/sprite/CPZ Exit.bin"
		even
Map_Spiny:	binclude	"mappings/sprite/Spiny.bin"
		even
Map_Grabber:	binclude	"mappings/sprite/Grabber.bin"
		even
Map_GrabberCable:	binclude	"mappings/sprite/Grabber Cable.bin"
		even
Map_Obj19:	binclude	"mappings/sprite/CPZ platform.bin"
		even

; $1A Collapsing platforms
Map_Obj1A:	binclude	"mappings/sprite/GHZ Collapsing Ledge.bin"
		even
Map_Obj1A_HPZ:	binclude	"mappings/sprite/HPZ Collapsing platform.bin"
		even

; $1B Collapsing floors
Map_Obj1B:	binclude	"mappings/sprite/Collapsing Floors.bin"
		even
Map_SMZ_Floor:	binclude	"mappings/sprite/SMZ Floor.bin"
		even
Map_MMZ_Floor:	binclude "mappings/sprite/MMZ Floor.bin"
		even

; $1C Scenery
Map_HPZ_Orb:	binclude	"mappings/sprite/HPZ Pulsing Orb.bin"
		even

; $1D Bridges
Map_GHZ_Bridge:	binclude	"mappings/sprite/obj1D_GHZ.bin"
		even
Map_EHZ_Bridge:	binclude	"mappings/sprite/obj1D_EHZ.bin"
		even
Map_HPZ_Bridge:	binclude	"mappings/sprite/obj1D_HPZ.bin"
		even

; $1E Hidden Palace waterfall
Map_Waterfall2:	binclude	"mappings/sprite/HPZ Waterfall.bin"
		even

; $1F Labyrinth conveyor
		include	"mappings/sprite/LZ conveyor.asm"
		even
; S3&K DPLC format: one 16-tile run for each source wheel frame.
DPLC_LConWheels:
		dc.w .frame0-DPLC_LConWheels, .frame1-DPLC_LConWheels
		dc.w .frame2-DPLC_LConWheels, .frame3-DPLC_LConWheels
.frame0:	dc.w 1, $F000
.frame1:	dc.w 1, $F010
.frame2:	dc.w 1, $F020
.frame3:	dc.w 1, $F030
		even

; $20 Morphing platform
Map_Mplat:	binclude	"mappings/sprite/Morphing Platform.bin"
		even

; $21 Ball Hog
Map_BallHogV:	binclude	"mappings/sprite/Vertical Ballhog.bin"
		even
Map_BallHogH:	binclude	"mappings/sprite/Horizontal Ballhog.bin"
		even

; $22 Buzz Bomber
Map_obj22:	binclude	"mappings/sprite/Buzz Bomber.bin"
		even

; $23 Buzz Bomber missile
Map_obj23:	binclude	"mappings/sprite/Buzz Bomber Missile.bin"
		even

; $24 Blue Balls
		include	"mappings/sprite/Blue Balls.asm"
		even

; $2B Chopper
Map_Obj2B:	binclude	"mappings/sprite/GHZ Chopper.bin"
		even
Map_obj2B_1:	binclude	"mappings/sprite/EHZ Chopper.bin"
		even

; $2C Jaws
Map_Jaws:	binclude	"mappings/sprite/Jaws.bin"
		even

; $30 Vertical doors
Map_Obj30:	binclude	"mappings/sprite/SBZ Door.bin"
		even
Map_SMZ_Door:	binclude	"mappings/sprite/SMZ Door.bin"
		even
Map_MMZ_Door1:	binclude "mappings/sprite/MMZ Door 1.bin"
		even
Map_MMZ_Door2:	binclude "mappings/sprite/MMZ Door 2.bin"
		even
Map_MMZ_Door3:	binclude "mappings/sprite/MMZ Door 3.bin"
		even
Map_MMZ_TubeDoor:	binclude "mappings/sprite/MMZ TubeDoor.bin"
		even

; $35 Invincibility stars
Map_InvincibilityStars:
		include	"mappings/sprite/Invincibility Stars.asm"
		even

; $38 Shields
Map_obj38:	binclude	"mappings/sprite/Shield.bin"
		even
DPLC_Shield:	binclude	"mappings/spriteDPLC/Shield.bin"
		even
Map_InstaShield:	binclude "mappings/sprite/Insta-Shield.bin"
		even
Map_FireShield:	binclude "mappings/sprite/Fire Shield.bin"
		even
Map_LightningShield:	binclude "mappings/sprite/Lightning Shield.bin"
		even
Map_BubbleShield:	binclude "mappings/sprite/Bubble Shield.bin"
		even
		include "mappings/spriteDPLC/Insta-Shield.asm"
		even
		include "mappings/spriteDPLC/Fire Shield.asm"
		even
		include "mappings/spriteDPLC/Lightning Shield.asm"
		even
		include "mappings/spriteDPLC/Bubble Shield.asm"
		even

; $3B Purple rock and Hidden Palace emerald
Map_PRock:	binclude	"mappings/sprite/Purple Rock.bin"
		even
Map_Emerald:	binclude	"mappings/sprite/HPZ Emerald.bin"
		even

; $3C Breakable wall
Map_Obj3C:	binclude	"mappings/sprite/Breakable wall.bin"
		even

; $3D Green Hill boss and shared boss children
		include "mappings/sprite/GHZ Boss Hull.asm"
		even
		include "mappings/spriteDPLC/Boss heads.asm"
		include "mappings/sprite/GHZ Boss Cockpit.asm"
		include "mappings/sprite/EHZ Boss Cockpit.asm"
		include "mappings/sprite/Boss exhaust.asm"
		even

; $3E Prison capsule
Map_Pri:	binclude	"mappings/sprite/Prison Capsule.bin"
		even

; $40 Wanderers and smoke
Map_obj40:	binclude	"mappings/sprite/Motobug.bin"
		even
Map_Anton:	binclude "mappings/sprite/Anton.bin"
		even
Map_Yad:	binclude "mappings/sprite/Yadrin.bin"
		even
Map_BadnikSmoke:binclude "mappings/sprite/Badnik Smoke.bin"
		even

; $42 Newtron
Map_Newtron:	include		"mappings/sprite/Newtron.asm"
		even

; $44 Green Hill breakable wall
Map_obj44:	include		"mappings/sprite/GHZ Edge Walls.asm"
		even

; $47 Bumper
Map_Bump:	binclude	"mappings/sprite/Bumper.bin"
		even

; $48 Eggman's swinging ball and boss weapons
Map_GBall:	binclude	"mappings/sprite/Giant Ball.bin"
		even
		include "mappings/sprite/Boss Items.asm"
		even

; $49 Emerald Hill waterfall
Map_Waterfall1:	binclude	"mappings/sprite/EHZ Waterfall.bin"
		even

; $4B Buzzer
Map_Buzzer:	binclude	"mappings/sprite/obj4B.bin"
		even

; $4C BBat
		include "mappings/sprite/BBat.asm"
		even

; $4D Rhinobot
Map_Rhinobot:	binclude	"mappings/sprite/Rhinobot.bin"
		even

; $4E Gator
		include "mappings/sprite/Gator.asm"
		even

; $4F Splats
Map_Splats:	binclude	"mappings/sprite/Splats.bin"
		even

; $50-$51 Aquis and Skyhorse
		include "mappings/sprite/Aquis and Skyhorse.asm"
		even

; $52 Piranha
Map_Piranha:	binclude	"mappings/sprite/Piranha.bin"
		even

; $55 Emerald Hill boss
; ----------------------------------------------------------------------------
; sprite mappings
; ----------------------------------------------------------------------------
	include "mappings/sprite/EHZ Boss Ground.asm"
	; ground vehicle
	; frame 0 = vehicle itself
	; frame 1-3 = spike
	; frame 4-5 = foreground wheel
	; frame 6-7 = background wheel

; ----------------------------------------------------------------------------
; sprite mappings
; ----------------------------------------------------------------------------
	include "mappings/sprite/EHZ Boss Vehicle.asm"
	; flying vehicle
	; frame 0 = bottom
	; frame 1-2 = top, normal
	; frame 3-4 = top, laughter
	; frame 5 = top, when hit
	; frame 6 = top, when flying off
		even

; $58 Boss explosion
		include "mappings/sprite/Boss Explosion.asm"
		even

; $5E See-Saw
Map_obj5E:	binclude	"mappings/sprite/obj5E_a.bin"
		even
Map_obj5Eb:	binclude	"mappings/sprite/obj5E_b.bin"
		even

; $60 Caterkillers
Map_Cat:	binclude	"mappings/sprite/Caterkiller.bin"
		even
Map_Kemusi:	binclude	"mappings/sprite/Kemusi.bin"
		even

; $61 Crabmeat
Map_Crab:	binclude	"mappings/sprite/Crabmeat.bin"
		even

; $62 Basaran
Map_Bas:	binclude	"mappings/sprite/Basaran.bin"
		even

; $63 Octus
Map_Octus:	binclude	"mappings/sprite/Octus.bin"
		even

; $78 Staircase
		include		"mappings/sprite/Staircase.asm"
		even

; $79 Checkpoint and stars
Map_Obj79:	binclude	"mappings/sprite/Checkpoint.bin"
		even
Map_CheckpointStars: binclude "mappings/sprite/Checkpoint Stars.bin"
		even
DPLC_CheckpointStars: binclude "mappings/spriteDPLC/Checkpoint Stars.bin"
		even

; $7A Special stage warp
Map_SpecialWarp:binclude	"mappings/sprite/Special Stage Warp.bin"
		even

; $7B Giant ring
Map_GiantRing:	binclude	"mappings/sprite/GiantRing.bin"
		even

; $7D Hidden bonus
Map_Obj7D:	binclude	"mappings/sprite/Hidden Bonuses.bin"
		even

; $7E Signpost and its Mecha Sonic encounter
Map_Signpost:	binclude	"mappings/sprite/Signpost DPLC.bin"
		even
		include		"mappings/spriteDPLC/Signpost.asm"
		even
Map_MechaSonic:	binclude "mappings/sprite/Mecha Sonic.bin"
		even
Map_MechaEffects:	binclude "mappings/sprite/Mecha Sonic effects.bin"
		even
Map_MechaSignDebris:	binclude "mappings/sprite/Mecha signpost debris.bin"
		even
		include "mappings/spriteDPLC/Mecha Sonic.asm"
		include "mappings/sprite/Scrap Madness Exit.asm"
		even

; $90 Credits
Map_Credits:	binclude	"mappings/sprite/Sonic Team Presents.bin"
		even

; $91 Title Sonic and Tails
Map_TitleST:	binclude "mappings/sprite/Sonic & Tails on the title screen.bin"
		even

Map_TitleIntroMask:
		dc.w .frame-Map_TitleIntroMask
.frame:
		dc.w 4
		dc.w $0003,0,8
		dc.w $0003,0,0
		dc.w $2003,0,8
		dc.w $2003,0,0
		even

; $92 Title emblem and scenery sprites
		include "mappings/sprite/Title Emblem.asm"
		include "mappings/sprite/Title Islands.asm"
		even

; $94 Title cards and shared card DPLCs
Map_Card:	include		"mappings/sprite/Title_Cards.asm"
		even
		include		"mappings/spriteDPLC/Cards.asm"
		even

; $95 Level results
Map_Got:	include		"mappings/sprite/Got_Through.asm"
		even

; $96 Special stage results
Map_SSR:	include		"mappings/sprite/SSResults.asm"
		even

; $97 Special stage result emeralds
Map_SSRE:	binclude	"mappings/sprite/SSR Emeralds.bin"
		even

; $98 Game Over
Map_Over:	include		"mappings/sprite/Game_Over.asm"
		even

; $A0 Junction
Map_SMZ_Jun: binclude "mappings/sprite/SMZ Jun.bin"
		even
DPLC_SMZ_Junction: include "mappings/spriteDPLC/SMZ Junction.asm"
		even

; $A1 Running disc
Map_SMZ_Disc: binclude "mappings/sprite/SMZ Disc.bin"
		even

; $A3 Trapdoors; small spinners share the $A9/MMZ mapping
Map_SMZ_Trap: binclude "mappings/sprite/SMZ Trap.bin"
		even

; $A4 Saws
Map_SMZ_Saw:		binclude "mappings/sprite/SMZ Saw.bin"
		even
Map_MMZ_Saw:		binclude "mappings/sprite/MMZ Saw.bin"
		even
Map_MMZ_SawHandle:	binclude "mappings/sprite/MMZ Saw Handle.bin"
		even

; $A5 Stompers
Map_SMZ_Stomp: binclude "mappings/sprite/SMZ Stomp.bin"
		even
Map_MMZ_Crusher:	binclude "mappings/sprite/MMZ Crusher.bin"
		even

; $A6 Vanishing platforms
Map_SMZ_VanP:	binclude "mappings/sprite/SMZ VanP.bin"
		even
Map_MMZ_Vanish:	binclude "mappings/sprite/MMZ Vanish.bin"
		even

; $A7 Flamethrower
Map_SMZ_Flame: binclude "mappings/sprite/SMZ Flame.bin"
		even

; $A8 Electrocuter
Map_SMZ_Elec: binclude "mappings/sprite/SMZ Elec.bin"
		even

; $A9 Spin conveyor
Map_MMZ_Spin:	binclude "mappings/sprite/MMZ Spin.bin"
		even

; $AA Girder
Map_SMZ_Gird: binclude "mappings/sprite/SMZ Gird.bin"
		even

; $AC Invisible barrier debug marker
Map_SMZ_Invis: binclude "mappings/sprite/SMZ Invis.bin"
		even

; $AD Moving block
Map_SMZ_MBlock: binclude "mappings/sprite/SMZ MBlock.bin"
		even
Map_IndustrialMovingBlock: binclude "mappings/sprite/Moving Block (Industrial).bin"
		even

; $AE Bomb and Bigbom
Map_SMZ_Bomb:	binclude	"mappings/sprite/SMZ Bomb.bin"
		even
Map_Bigbom:	binclude	"mappings/sprite/MMZ BigBom 1.bin"
		even
Map_BigbomFuse:	binclude	"mappings/sprite/MMZ BigBom 2.bin"
		even
Map_BigbomDebris:
		binclude	"mappings/sprite/MMZ BigBom 3.bin"
		even

; $AF Platform buttons
Map_PlatformButton:	binclude	"mappings/sprite/Platform button.bin"
		even

; $B2 Mosqui
Map_PP_Mosqui1:	binclude	"mappings/sprite/PP Mosqui Normal.bin"
		even
Map_PP_Mosqui2:	binclude	"mappings/sprite/PP Mosqui Damaged.bin"
		even

; $B3 Pata-Bata
Map_PP_PataBata1:
		binclude	"mappings/sprite/PP Pata-Bata Normal.bin"
		even
Map_PP_PataBata2:
		binclude	"mappings/sprite/PP Pata-Bata Damaged.bin"
		even

; $B4 Taga-Taga
Map_PP_TagaTaga1:
		binclude	"mappings/sprite/PP Taga-Taga Normal.bin"
		even
Map_PP_TagaTaga2:
		binclude	"mappings/sprite/PP Taga-Taga Damaged.bin"
		even

; $B5-$B6 Tamabboh and missile
Map_PP_Tamabboh1:
		binclude	"mappings/sprite/PP Tamabboh Normal.bin"
		even
Map_PP_Tamabboh2:
		binclude	"mappings/sprite/PP Tamabboh Damaged.bin"
		even
Map_PP_TamabbohMissile:
		binclude	"mappings/sprite/PP Tamabboh Missile.bin"
		even

; $B7 Metallic Madness propeller
Map_MM_PropellerBase:
		binclude	"mappings/sprite/MM Propeller base.bin"
		even
Map_MM_PropellerBlade:
		binclude	"mappings/sprite/MM Propeller blade.bin"
		even

; $B8 Mecha-Bu
Map_MMZ_MechaBu:binclude	"mappings/sprite/MMZ MechaBu.bin"
		even
Map_MMZ_MechaBuSaw:
		binclude	"mappings/sprite/MMZ MechaBu Saw.bin"
		even

; $B9 Time generator
Map_TimeGenerator:
		binclude "mappings/sprite/MMZ Generator.bin"
		even

; $BA Dango
Map_MMZ_Dango:	binclude "mappings/sprite/MMZ Dango 1.bin"
		even
Map_MMZ_DangoSlow:	binclude "mappings/sprite/MMZ Dango 2.bin"
		even

; $BB Twin Walker
Map_MMZ_TwinWalker:	binclude "mappings/sprite/MMZ TwinWalker.bin"
		even
DPLC_MMZ_TwinWalker:	binclude "mappings/spriteDPLC/MMZ TwinWalker.bin"
		even

; $BC Metallic Madness See-Saw
Map_MMZ_Seesaw:
		binclude "mappings/sprite/MMZ Seesaw.bin"
		even

; $BD Spike crusher
Map_MMZ_SpikeCrusher:
		binclude "mappings/sprite/MMZ SpikeCrusher.bin"
		even

; $BE Poh Bee
Map_MMZ_PohBee:	binclude	"mappings/sprite/MMZ PohBee.bin"
		even
Map_MMZ_PohBeeSlow:
		binclude	"mappings/sprite/MMZ PohBee Alternate.bin"
		even

; $BF Size laser
Map_MMZ_Laser1:	binclude	"mappings/sprite/MMZ Laser 1.bin"
		even
Map_MMZ_Laser2:	binclude	"mappings/sprite/MMZ Laser 2.bin"
		even

; $C0-$C1 Fireballs and spawner
		include "mappings/sprite/Fireballs.asm"
		even
Map_FireballMaker:	binclude "mappings/sprite/Fireball maker.bin"
			even

; $C3 Metallic Madness goal marker
Map_MMZ_Goal:	binclude "mappings/sprite/MMZ Goal.bin"
		even

; $D9 Hanging surface and player
		include "mappings/sprite/Sonic hanging.asm"

Map_HangingSurface:
		binclude "mappings/sprite/Hanging surface.bin"
		include "mappings/spriteDPLC/Sonic hanging.asm"
		even

; $DA Pull chain
Map_PullChain:
		binclude "mappings/sprite/Pull chain.bin"
		even

; $FC Explosion
Map_Explosion:	binclude	"mappings/sprite/Explosion.bin"
		even

; $FD Fiery explosion
Map_FExplosion:	binclude	"mappings/sprite/Fiery Explosion.bin"
		even

; $FE Ground explosion
Map_GExplosion:	binclude	"mappings/sprite/Ground Explosion.bin"
		even

; $FF Points
Map_Points:	include		"mappings/sprite/Points.asm"
		even
DPLC_Points:	include		"mappings/spriteDPLC/Points.asm"
		even

; Keep the experimental unroll outside the existing PC-relative object code.
	if LiveObjectTraversal
; The experimental schedule reads the SST's current code pointer at its turn.
; No allocation/deletion hooks, no cached occupancy, no extra RAM.
; Preserve D7's upper word, the original low-word counter and incoming X.
; Keep the fast append inline; only unusual insertions call the shared helper.
RunLiveObjectSlot macro slotaddr,remaining
		move.l	(slotaddr).w,d0
		beq.s	.next
		move.w	#remaining,d7
		lea	(slotaddr).w,a0
		movea.l	d0,a1
		tst.l	d0		; restore NZVC from the pointer load; leave X alone
		jsr	(a1)
		tst.b	obColType(a0)
		beq.s	.next
		btst	#obRender.multi_sprite,obRender(a0)
		beq.s	.hitbox
		btst	#obRender.static_mappings,obRender(a0)
		beq.s	.next
.hitbox:
		lea	(Collision_response_list).l,a1
		move.w	(a1),d0
		cmpi.w	#Collision_response_bytes,d0
		bhs.s	.insert
		move.w	a0,d1
		tst.w	d0
		beq.s	.append
		cmp.w	(a1,d0.w),d1
		bhi.s	.append
.insert:
		jsr	(Add_SpriteToCollisionResponseList.validated).l
		tst.w	(Collision_response_list).l
		bmi.w	RunTouchObject_LiveDense
		bra.s	.next
.append:
		addq.w	#2,d0
		move.w	d0,(a1)
		move.w	a0,(a1,d0.w)
.next:
		endm

; The current object has already executed; the original DBF loop can
; finish the remaining SSTs with the original a0 and d7 state.
RunTouchObject_LiveDense:
		pea	(RunTouchObject.tail).l
		jmp	(RunObject.skip).l

RunTouchObjectLive:
LiveObjectIndex := 0
	rept dynamic_object_slots
		RunLiveObjectSlot v_lvlobjspace+LiveObjectIndex*object_size,dynamic_object_slots-1-LiveObjectIndex
LiveObjectIndex := LiveObjectIndex+1
	endm
		move.w	#-1,d7
		jmp	(RunTouchObject.tail).l
	endif

; Knuckles shares the primary player bank and cached frame with Sonic.
; Shared player palette, standard S3K six-byte mappings and packed DPLCs.
Knuckles_FrameCount = Map_Knuckles_frames
Art_Knuckles:	binclude "art/uncompressed/Knuckles.unc"
Art_Knuckles_End:
		even
Map_Knuckles:	binclude "mappings/sprite/Knuckles.bin"
Map_Knuckles_End:
		even
KnucklesDynPLC:	binclude "mappings/spriteDPLC/Knuckles.bin"
KnucklesDynPLC_End:
		even
	if (Art_Knuckles_End-Art_Knuckles)<>4092*tile_size
		fatal "Knuckles art source tile count changed"
	endif

; ConvSym appends debugger symbols immediately after this last data block.
EndOfRom:
	if (EndOfRom>$400000)
		fatal "Mode 1 cartridge overlaps the Mega-CD mapping above $400000"
	endif
	if MOMPASS=2
		; "About" because it will be off by the same amount that Size_of_Snd_driver_guess is incorrect (if you changed it), and because I may have missed a small amount of internal padding somewhere
		message "ROM size is $\{EndOfRom-StartOfRom} bytes (\{(EndOfRom-StartOfRom)/1024.0} KiB). About $\{paddingSoFar} bytes are padding. "
	endif
	END
