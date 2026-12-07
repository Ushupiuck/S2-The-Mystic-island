; Blue Spheres private work record. Offsets relative to a6, not live RAM yet.
; The eventual scene must reserve and assert this range against CD/MD overlays.
BSph_StageCount		equ 14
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
BSph_StateSize:
	dephase
