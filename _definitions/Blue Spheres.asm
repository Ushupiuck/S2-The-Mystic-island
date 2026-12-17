; Blue Spheres private work record. Offsets relative to a6; the live record
; occupies the normal chunk-table overlay while terrain is stopped.
BSph_StageCount		equ 14
BSph_CampaignRandom	equ 0
BSph_CampaignOfficial	equ 1
BSph_EntryStandalone	equ 1
BSph_EntryLevelSelect	equ 2	; opening board only
Difficulty_Easy		equ 0
Difficulty_Normal	equ 1
Difficulty_Hard		equ 2
	phase 0
BSph_Board:		ds.b $400
BSph_LoopStack:		ds.l $400	; one DFS record per board cell
BSph_RingQueue:		ds.w $400	; one BFS record per original blue sphere
BSph_BlueLeft:		ds.w 1
BSph_RingsLeft:		ds.w 1
BSph_Rings:		ds.w 1
BSph_Angle:		ds.w 1
BSph_X:			ds.w 1
BSph_Y:			ds.w 1
BSph_Cleared:		ds.b 1
BSph_Failed:		ds.b 1
BSph_Difficulty:	ds.w 1
BSph_QuadrantIDs:	ds.b 4
BSph_StageIndex:	ds.b 1
BSph_Outcome:		ds.b 1	; 0 playing, 1 fly-away, 2 load/wait, 3 approach, 4 exit
BSph_AnimFrame:		ds.w 1
BSph_PaletteFrame:	ds.b 1
BSph_PrevFloor:		ds.b 1
BSph_PalettePtr:	ds.l 1
BSph_Fade:		ds.b 1
BSph_Turning:		ds.b 1
BSph_TurnLock:		ds.b 1
BSph_Advancing:		ds.b 1
BSph_Started:		ds.b 1
BSph_BumperLock:	ds.b 1
BSph_Jumping:		ds.b 1
BSph_SonicFrame:	ds.b 1
BSph_TailsFrame:	ds.b 1
BSph_TailFrame:		ds.b 1
BSph_Tick:		ds.w 1
BSph_Rate:		ds.w 1
BSph_RateTimer:		ds.w 1
BSph_Velocity:		ds.w 1
BSph_LastCell:		ds.w 1
BSph_Interact:		ds.w 1
BSph_ClearTimer:	ds.w 1
BSph_ExitTimer:		ds.w 1
BSph_JumpHeight:	ds.l 1
BSph_JumpVelocity:	ds.l 1
BSph_PrevX:		ds.w 1
BSph_PrevY:		ds.w 1
BSph_RunPhase:		ds.w 1
BSph_DrawFrame:		ds.w 1
BSph_ScreenY:		ds.w 1
BSph_LastBlue:		ds.w 1
BSph_LastRings:		ds.w 1
BSph_ExtraSprites:	ds.b 14*8
BSph_Response:		ds.b $100	; original 32 eight-byte contact records
BSph_RingAnimTimer:	ds.b 1
BSph_RingAnimFrame:	ds.b 1
BSph_LifeFlags:		ds.b 1
BSph_Reward:		ds.b 1	; 0 no campaign reward, 1..7 Blue Spheres Chaos palette/stage index + 1
BSph_Primary:		ds.b $48
BSph_Companion:		ds.b $48
BSph_Tail:		ds.b $48
BSph_History:		ds.b $100
BSph_HistoryIndex:	ds.w 1
BSph_TailsIdle:		ds.w 1
BSph_JumpingP2:	ds.b 1
BSph_StandaloneRules:	ds.b 1	; standalone password game HUD and ring rules
BSph_ScalarIndex0:	ds.w 1
BSph_ScalarIndex1:	ds.w 1
BSph_ScalarIndex2:	ds.w 1
BSph_ScalarResult0:	ds.l 1
BSph_ScalarResult1:	ds.l 1
BSph_ScalarResult2:	ds.l 1
BSph_ScalarResult3:	ds.l 1
BSph_EmeraldTimer:	ds.b 1
BSph_FadeTimer:	ds.b 1
BSph_FadeDelay:	ds.b 1
			ds.b 1
BSph_MessageLeft:	ds.b $34	; original message-object scratch offsets
BSph_MessageRight:	ds.b $34
BSph_LevelNumber:	ds.l 1	; zero-based procedural level ID
BSph_ResultWork:
BSph_ResultWait:	ds.w 1
BSph_ResultPhase:	ds.b 1
BSph_ResultExit:	ds.b 1
BSph_ResultPerfect:	ds.b 1	; deferred text update on transition
BSph_ResultPoseFrame:	ds.b 1
BSph_ResultPoseCache:	ds.b 1
BSph_ResultPoseTimer:	ds.b 1
BSph_ResultPoseIndex:	ds.b 1
BSph_ResultOrbitPhase:	ds.b 1
BSph_ResultRadius:	ds.w 1
BSph_ResultAngles:	ds.b 7
			ds.b 1
BSph_ResultCoords:	ds.w 7*2
BSph_ResultDigits:	ds.b 11
			ds.b 1
BSph_ResultDigitX:	ds.w 11
BSph_ResultWorkEnd:
BSph_TallyTimer:	ds.w 1
BSph_TallySlide:	ds.w 1
BSph_TallyPhase:	ds.w 1
BSph_TallyMap:		ds.l 1
BSph_TallyBlink:	ds.b 1
			ds.b 1
; Mode 5: independent lead-tail animation and cache. Preserve old offsets.
BSph_PrimaryTail:	ds.b $48
BSph_PrimaryTailFrame:	ds.b 1
			ds.b 1
BSph_StateSize:
	dephase
	!org 0			; record offsets must not advance the cartridge origin

BSph_State		equ Chunk_Table
BSph_FloorRAM		equ BSph_State+BSph_StateSize
BSph_FloorSize		equ 9*40*28*2
	if BSph_FloorRAM+BSph_FloorSize>Chunk_Table_End
		fatal "Blue Spheres scene exceeds the chunk table overlay."
	endif

; S3&K scene-specific VRAM allocation. The full-screen scroll mode uses only
; four bytes at F000; F020..F7FF is available to stage art.
ArtTile_BSph_Layout		equ $000
ArtTile_BSph_Intro		equ $55F
ArtTile_BSph_Icons		equ $589
ArtTile_BSph_BG			equ $59B
ArtTile_BSph_Ring		equ $5A7
ArtTile_BSph_Emerald		equ ArtTile_BSph_Ring
ArtTile_BSph_Sphere		equ $680
ArtTile_BSph_Arrow		equ ArtTile_BSph_Intro+$199
	if ArtTile_BSph_Arrow<>$6F8
		fatal "Blue Spheres message arrow art must match original mapping offsets."
	endif
ArtTile_BSph_Digits		equ $781
ArtTile_BSph_Shadow		equ $7A0
ArtTile_BSph_TailsTail		equ $7B0
; Plane A is fixed at Y=0 and writes rows 0..27 only. This bank is retired
; before ClearScreen or a results scene reuses the foreground namespace.
ArtTile_BSph_PrimaryTail		equ (vram_fg+28*64*2)/tile_size ; $670
	if ArtTile_BSph_PrimaryTail+9>(vram_fg+plane_size_64x32)/tile_size
		fatal "Blue Spheres primary tail exceeds unused foreground rows."
	endif
ArtTile_BSph_Sonic		equ $7D4
ArtTile_BSph_Knuckles		equ ArtTile_BSph_Sonic ; mutually exclusive primary actors
ArtTile_BSph_Tails		equ $7EC ; 24 primary tiles, 20 remaining tiles for Tails
	if ArtTile_BSph_Sonic*tile_size<>vram_sprites+Sprite_Table_Max*8
		fatal "Blue Spheres Sonic art must follow the SAT."
	endif
	if ArtTile_BSph_Knuckles+$18>ArtTile_BSph_Tails
		fatal "Blue Spheres primary art overlaps Tails."
	endif
	if ArtTile_BSph_Tails+$13>$800
		fatal "Blue Spheres Tails art exceeds VRAM."
	endif


; The campaign tally decodes its font over the retired board.
	if MenuFont_TileCount*tile_size>BSph_Rings
		fatal "Menu font staging overlaps the Blue Spheres tally inputs."
	endif

; Procedural congratulations scene. Keep its logo palette on line 1 so the
; project's existing result emerald maps retain their original lines 2/3.
ArtTile_BSResult_BG		equ $001
ArtTile_BSResult_Title		equ ArtTile_BSResult_BG+$43
ArtTile_BSResult_Misc		equ ArtTile_BSResult_Title+$41
ArtTile_BSResult_Pose		equ ArtTile_BSResult_Misc+$6D
	if (MOMPASS>1)&&(ArtTile_BSResult_Pose+17>ArtTile_SS_Results_Emeralds)
		fatal "Blue Spheres results art overlaps the shared emerald bank."
	endif
