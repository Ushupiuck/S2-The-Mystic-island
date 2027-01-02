DebugList:
		dc.w Debug_GHZ-DebugList,Debug_GHZ-DebugList,Debug_GHZ-DebugList,Debug_GHZ4-DebugList
		dc.w Debug_LZ-DebugList,Debug_LZ-DebugList,Debug_LZ-DebugList,Debug_LZ-DebugList
		dc.w Debug_CPZ-DebugList,Debug_CPZ-DebugList,Debug_CPZProto-DebugList,Debug_CPZProto-DebugList
		dc.w Debug_EHZ-DebugList,Debug_EHZ-DebugList,Debug_EHZ-DebugList,Debug_EHZ-DebugList
		dc.w Debug_HPZ-DebugList,Debug_HPZ-DebugList,Debug_HPZ-DebugList,Debug_HPZ-DebugList
		dc.w Debug_HTZ-DebugList,Debug_HTZ-DebugList,Debug_HTZ-DebugList,Debug_HTZ-DebugList
		dc.w Debug_GHZ-DebugList,Debug_GHZ-DebugList,Debug_GHZ-DebugList,Debug_GHZ-DebugList
		dc.w Debug_GHZ-DebugList,Debug_GHZ-DebugList,Debug_GHZ-DebugList,Debug_GHZ-DebugList
		dc.w Debug_SMZ-DebugList,Debug_SMZIndoor-DebugList,Debug_SMZ-DebugList,Debug_SMZ-DebugList
		dc.w Debug_GHZ-DebugList,Debug_GHZ-DebugList,Debug_GHZ-DebugList,Debug_GHZ-DebugList
		dc.w Debug_PP-DebugList,Debug_PP-DebugList,Debug_PP-DebugList,Debug_PP-DebugList
		dc.w Debug_GHZ-DebugList,Debug_GHZ-DebugList,Debug_GHZ-DebugList,Debug_GHZ-DebugList
		dc.w Debug_GHZ-DebugList,Debug_GHZ-DebugList,Debug_GHZ-DebugList,Debug_GHZ-DebugList
		dc.w Debug_GHZ-DebugList,Debug_GHZ-DebugList,Debug_GHZ-DebugList,Debug_GHZ-DebugList
		dc.w Debug_GHZ-DebugList,Debug_GHZ-DebugList,Debug_GHZ-DebugList,Debug_GHZ-DebugList
		dc.w Debug_MMZ1-DebugList,Debug_MMZ2-DebugList,Debug_GHZ-DebugList,Debug_GHZ-DebugList

dbug:	macro map,object,subtype,frame,vram
	dc.l object,map
	dc.w subtype
	dc.b frame,0
	dc.w vram
	endm

; Use the existing spare byte in DebugEntry for placement flip flags.
dbug_yflip:	macro map,object,subtype,frame,vram
	dc.l object,map
	dc.w subtype
	dc.b frame,2
	dc.w vram
	endm

Debug_GHZ:	dc.w (Debug_GHZ_End-Debug_GHZ-2)/DebugEntry_size
;			mappings		object			subtype				frame			VRAM setting
	dbug		Map_Ring,		Ring,			0,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj26,		Monitor,		MonitorType_Eggman,		1,			make_art_tile(ArtTile_Monitor,0,0)
	dbug		Map_Obj26,		Monitor,		MonitorType_Rings,		2,			make_art_tile(ArtTile_Monitor,0,0)	; Rings
	dbug		Map_Obj26,		Monitor,		MonitorType_Shield,		3,			make_art_tile(ArtTile_Monitor,0,0)	; Shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Water,		4,			make_art_tile(ArtTile_Monitor,0,0)	; Bubble shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Fire,		5,			make_art_tile(ArtTile_Monitor,0,0)	; Fire shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Electric,		6,			make_art_tile(ArtTile_Monitor,0,0)	; Lightning shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Invincibility,	8,			make_art_tile(ArtTile_Monitor,0,0)	; Invincibility
	dbug		Map_Obj26,		Monitor,		MonitorType_Shoes,		7,			make_art_tile(ArtTile_Monitor,0,0)	; Speed shoes
	dbug		Map_Obj03,		CollisionSwitcher,	0,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		CollisionSwitcher,	9,				1,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		CollisionSwitcher,	$D,				5,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		AutoSpin,		$20,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		AutoSpin,		4,				4,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj36,		Spikes,			0,				0,			make_art_tile(ArtTile_Spikes,0,0)
	dbug		Map_obj41,		Springs,		$00,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$02,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41,		Springs,		$10,				3,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$12,				3,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41,		Springs,		$00,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41a,		Springs,		$02,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41,		Springs,		$30,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$32,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41,		Springs,		$30,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41a,		Springs,		$32,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_Obj17,		SwingingPtfm,		$0005,				0,			make_art_tile(ArtTile_GHZ_MZ_Swing,0,0)
	dbug		Map_Obj17,		SwingingPtfm,		$0015,				0,			make_art_tile(ArtTile_GHZ_MZ_Swing,0,0)
	dbug		Map_Obj17,		SwingingPtfm,		$0025,				0,			make_art_tile(ArtTile_GHZ_MZ_Swing,0,0)
	dbug		Map_Obj17,		SwingingPtfm,		$0035,				0,			make_art_tile(ArtTile_GHZ_MZ_Swing,0,0)
	dbug		Map_SwingRail,		SwingingPtfm_ArtRail,	$0045,				0,			make_art_tile(ArtTile_GHZ_MZ_Swing,0,0)
	dbug		Map_Obj17,		SwingingPtfm,		$0055,				0,			make_art_tile(ArtTile_GHZ_MZ_Swing,0,0)
	dbug		Map_Obj17,		SwingingPtfm,		$0065,				0,			make_art_tile(ArtTile_GHZ_MZ_Swing,0,0)
	dbug		Map_GBall,		SwingingPtfm_ArtBall,	$0205,				1,			make_art_tile(ArtTile_GHZ_Giant_Ball,2,0)
	dbug		Map_GBall,		SwingingPtfm_ArtBall,	$0275,				1,			make_art_tile(ArtTile_GHZ_Giant_Ball,2,0)
	dbug		Map_Obj17,		SwingingPtfm,		$1005,				0,			make_art_tile(ArtTile_GHZ_MZ_Swing,0,0)
	dbug		Map_Crab,		Crabmeat,		0,				0,			make_art_tile(ArtTile_Crabmeat,0,0)
	dbug		Map_obj22,		Obj22,			0,				0,			make_art_tile(ArtTile_Buzz_Bomber,0,0)
	dbug		Map_Obj2B,		Obj2B,			7,				0,			make_art_tile(ArtTile_Chopper,0,0)
;	dbug		Map_BallHogV,		Ballhog,		$12,				0,			make_art_tile(ArtTile_Ball_HogV,1,0)
;	dbug		Map_BallHogV,		Ballhog,		$13,				0,			make_art_tile(ArtTile_Ball_HogV,1,0)
;	dbug		Map_BallHogH,		Ballhog,		$00,				0,			make_art_tile(ArtTile_Ball_HogH,1,0)
;	dbug		Map_BallHogH,		Ballhog,		$06,				0,			make_art_tile(ArtTile_Ball_HogH,1,0)
	dbug		Map_Obj18_GHZ,		Obj18,			$0080,				0,			make_art_tile(ArtTile_Level,2,0)
	dbug		Map_Obj18_GHZ,		Obj18,			$0601,				0,			make_art_tile(ArtTile_Level,2,0)
	dbug		Map_Ring,		HangingSurface,		$0000,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_PRock,		Obj3B,			0,				0,			make_art_tile(ArtTile_GHZ_Purple_Rock,3,0)
	dbug		Map_obj40,		Wanderer,		$01,				0,			make_art_tile(ArtTile_Moto_Bug,0,0)
	dbug		Map_Newtron,		Newtron,		0,				0,			make_art_tile(ArtTile_Newtron,0,0)
	dbug		Map_Newtron,		Newtron,		1,				0,			make_art_tile(ArtTile_Newtron,1,0)
	dbug		Map_obj44,		Obj44,			0,				0,			make_art_tile(ArtTile_GHZ_Edge_Wall,2,0)
	dbug		Map_Obj79,		Obj79,			1,				0,			0
	dbug		Map_GiantRing,		GiantRing,		0,				0,			make_art_tile(ArtTile_Giant_Ring,1,0)
	dbug		Map_Ring,		GoddessRings,		0,				0,			make_art_tile(ArtTile_Ring,0,0)
Debug_GHZ_End:

Debug_GHZ4:	dc.w (Debug_GHZ4_End-Debug_GHZ4-2)/DebugEntry_size
; Act-specific kit: these are the art banks loaded by GHZ4's PLCs.
;			mappings		object			subtype				frame			VRAM setting
	dbug		Map_Ring,		Ring,			0,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj26,		Monitor,		MonitorType_Eggman,		1,			make_art_tile(ArtTile_Monitor,0,0)
	dbug		Map_Obj26,		Monitor,		MonitorType_Rings,		2,			make_art_tile(ArtTile_Monitor,0,0)	; Rings
	dbug		Map_Obj26,		Monitor,		MonitorType_Shield,		3,			make_art_tile(ArtTile_Monitor,0,0)	; Shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Water,		4,			make_art_tile(ArtTile_Monitor,0,0)	; Bubble shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Fire,		5,			make_art_tile(ArtTile_Monitor,0,0)	; Fire shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Electric,		6,			make_art_tile(ArtTile_Monitor,0,0)	; Lightning shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Invincibility,	8,			make_art_tile(ArtTile_Monitor,0,0)	; Invincibility
	dbug		Map_Obj26,		Monitor,		MonitorType_Shoes,		7,			make_art_tile(ArtTile_Monitor,0,0)	; Speed shoes
	dbug		Map_Obj03,		CollisionSwitcher,	0,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		CollisionSwitcher,	9,				1,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		CollisionSwitcher,	$D,				5,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		AutoSpin,		$20,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		AutoSpin,		4,				4,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj36,		Spikes,			0,				0,			make_art_tile(ArtTile_Spikes,0,0)
	dbug		Map_obj41,		Springs,		$00,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$02,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41,		Springs,		$10,				3,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$12,				3,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41,		Springs,		$00,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41a,		Springs,		$02,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41,		Springs,		$30,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$32,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41,		Springs,		$30,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41a,		Springs,		$32,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_Obj17,		SwingingPtfm,		$0005,				0,			make_art_tile(ArtTile_GHZ_MZ_Swing,0,0)
	dbug		Map_Obj17,		SwingingPtfm,		$0015,				0,			make_art_tile(ArtTile_GHZ_MZ_Swing,0,0)
	dbug		Map_Obj17,		SwingingPtfm,		$0025,				0,			make_art_tile(ArtTile_GHZ_MZ_Swing,0,0)
	dbug		Map_Obj17,		SwingingPtfm,		$0035,				0,			make_art_tile(ArtTile_GHZ_MZ_Swing,0,0)
	dbug		Map_SwingRail,		SwingingPtfm_ArtRail,	$0045,				0,			make_art_tile(ArtTile_GHZ_MZ_Swing,0,0)
	dbug		Map_Obj17,		SwingingPtfm,		$0055,				0,			make_art_tile(ArtTile_GHZ_MZ_Swing,0,0)
	dbug		Map_Obj17,		SwingingPtfm,		$0065,				0,			make_art_tile(ArtTile_GHZ_MZ_Swing,0,0)
	dbug		Map_Obj17,		SwingingPtfm,		$0125,				0,			make_art_tile(ArtTile_GHZ_MZ_Swing,0,0)
	dbug		Map_GBall,		SwingingPtfm_ArtBall,	$0205,				1,			make_art_tile(ArtTile_GHZ_Giant_Ball,2,0)
	dbug		Map_GBall,		SwingingPtfm_ArtBall,	$0225,				1,			make_art_tile(ArtTile_GHZ_Giant_Ball,2,0)
	dbug		Map_GBall,		SwingingPtfm_ArtBall,	$0275,				1,			make_art_tile(ArtTile_GHZ_Giant_Ball,2,0)
	dbug		Map_Obj17,		SwingingPtfm,		$0325,				0,			make_art_tile(ArtTile_GHZ_MZ_Swing,0,0)
	dbug		Map_Obj17,		SwingingPtfm,		$0425,				0,			make_art_tile(ArtTile_GHZ_MZ_Swing,0,0)
	dbug		Map_GBall,		SwingingPtfm_ArtBall,	$0525,				1,			make_art_tile(ArtTile_GHZ_Giant_Ball,2,0)
	dbug		Map_Obj17,		SwingingPtfm,		$0625,				0,			make_art_tile(ArtTile_GHZ_MZ_Swing,0,0)
	dbug		Map_Obj17,		SwingingPtfm,		$0725,				0,			make_art_tile(ArtTile_GHZ_MZ_Swing,0,0)
	dbug		Map_Obj17,		SwingingPtfm,		$0825,				0,			make_art_tile(ArtTile_GHZ_MZ_Swing,0,0)
	dbug		Map_Obj17,		SwingingPtfm,		$0925,				0,			make_art_tile(ArtTile_GHZ_MZ_Swing,0,0)
	dbug		Map_GBall,		SwingingPtfm_ArtBall,	$0A25,				1,			make_art_tile(ArtTile_GHZ_Giant_Ball,2,0)
	dbug		Map_GBall,		SwingingPtfm_ArtBall,	$0B25,				1,			make_art_tile(ArtTile_GHZ_Giant_Ball,2,0)
	dbug		Map_Obj17,		SwingingPtfm,		$1005,				0,			make_art_tile(ArtTile_GHZ_MZ_Swing,0,0)
	dbug		Map_Ring,		HangingSurface,		$0000,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_HangingSurface,	HangingSurface,		$0084,				3,			make_art_tile(ArtTile_HangingSurface,0,0)
	dbug		Map_PullChain,		PullChain,		$0410,				4,			make_art_tile(ArtTile_HangingSurface,0,0)
	dbug		Map_PullChain,		PullChain,		$0490,				4,			make_art_tile(ArtTile_HangingSurface,0,0)
	dbug		Map_Obj18_GHZ,		Obj18,			$0000,				0,			make_art_tile(ArtTile_Level,2,0)
	dbug		Map_Obj18_GHZ,		Obj18,			$0080,				0,			make_art_tile(ArtTile_Level,2,0)
	dbug		Map_Obj18_GHZ,		Obj18,			$0100,				0,			make_art_tile(ArtTile_Level,2,0)
	dbug		Map_Obj18_GHZ,		Obj18,			$0200,				0,			make_art_tile(ArtTile_Level,2,0)
	dbug		Map_Obj18_GHZ,		Obj18,			$0300,				0,			make_art_tile(ArtTile_Level,2,0)
	dbug		Map_Obj18_GHZ,		Obj18,			$0400,				0,			make_art_tile(ArtTile_Level,2,0)
	dbug		Map_Obj18_GHZ,		Obj18,			$0500,				0,			make_art_tile(ArtTile_Level,2,0)
	dbug		Map_Obj18_GHZ,		Obj18,			$0600,				0,			make_art_tile(ArtTile_Level,2,0)
	dbug		Map_Obj18_GHZ,		Obj18,			$0601,				0,			make_art_tile(ArtTile_Level,2,0)
	dbug		Map_Obj18_GHZ,		Obj18,			$0700,				0,			make_art_tile(ArtTile_Level,2,0)
	dbug		Map_Obj18_GHZ,		Obj18,			$0A00,				0,			make_art_tile(ArtTile_Level,2,0)
	dbug		Map_Obj18_GHZ,		Obj18,			$0B00,				0,			make_art_tile(ArtTile_Level,2,0)
	dbug		Map_Obj18_GHZ,		Obj18,			$0800,				0,			make_art_tile(ArtTile_Level,2,0)
	dbug		Map_Obj18_GHZ,		Obj18,			$0900,				0,			make_art_tile(ArtTile_Level,2,0)
	dbug		Map_Obj18_GHZ,		Obj18,			$1901,				0,			make_art_tile(ArtTile_Level,2,0)
	dbug		Map_Yad,		Wanderer,		$02,				0,			make_art_tile(ArtTile_Yadrin,0,0)
	dbug		Map_Staircase,		Obj78,			$0000,				0,			make_art_tile(ArtTile_Staircase,0,0)
	dbug		Map_Staircase,		Obj78,			$0001,				0,			make_art_tile(ArtTile_Staircase,0,0)
	dbug		Map_Staircase,		Obj78,			$0002,				0,			make_art_tile(ArtTile_Staircase,0,0)
	dbug		Map_Staircase,		Obj78,			$0003,				0,			make_art_tile(ArtTile_Staircase,0,0)
	dbug		Map_Staircase,		Obj78,			$0004,				0,			make_art_tile(ArtTile_Staircase,0,0)
	dbug		Map_Staircase,		Obj78,			$0005,				0,			make_art_tile(ArtTile_Staircase,0,0)
	dbug		Map_Staircase,		Obj78,			$0006,				0,			make_art_tile(ArtTile_Staircase,0,0)
	dbug		Map_Staircase,		Obj78,			$0007,				0,			make_art_tile(ArtTile_Staircase,0,0)
	dbug		Map_SMZ_Invis,		InvisibleHazard,		$0011,				0,			make_art_tile(ArtTile_Monitor,0,1)
	dbug		Map_SMZ_Invis,		InvisibleHazard,		$0111,				0,			make_art_tile(ArtTile_Monitor,0,1)
	dbug		Map_SMZ_Invis,		InvisibleHazard,		$0211,				0,			make_art_tile(ArtTile_Monitor,0,1)
	dbug		Map_SMZ_Invis,		InvisibleHazard,		$0311,				0,			make_art_tile(ArtTile_Monitor,0,1)
Debug_GHZ4_End:

Debug_LZ:	dc.w (Debug_LZ_End-Debug_LZ-2)/DebugEntry_size
;			mappings		object			subtype				frame			VRAM setting
	dbug		Map_Ring,		Ring,			0,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj26,		Monitor,		MonitorType_Eggman,		1,			make_art_tile(ArtTile_Monitor,0,0)
	dbug		Map_Obj26,		Monitor,		MonitorType_Rings,		2,			make_art_tile(ArtTile_Monitor,0,0)	; Rings
	dbug		Map_Obj26,		Monitor,		MonitorType_Shield,		3,			make_art_tile(ArtTile_Monitor,0,0)	; Shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Water,		4,			make_art_tile(ArtTile_Monitor,0,0)	; Bubble shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Fire,		5,			make_art_tile(ArtTile_Monitor,0,0)	; Fire shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Electric,		6,			make_art_tile(ArtTile_Monitor,0,0)	; Lightning shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Invincibility,	8,			make_art_tile(ArtTile_Monitor,0,0)	; Invincibility
	dbug		Map_Obj26,		Monitor,		MonitorType_Shoes,		7,			make_art_tile(ArtTile_Monitor,0,0)	; Speed shoes
	dbug		Map_Obj03,		CollisionSwitcher,	0,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		CollisionSwitcher,	9,				1,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		CollisionSwitcher,	$D,				5,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		AutoSpin,		$20,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		AutoSpin,		4,				4,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj36,		Spikes,			0,				0,			make_art_tile(ArtTile_Spikes,0,0)
	dbug		Map_obj41,		Springs,		$00,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$02,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41,		Springs,		$10,				3,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$12,				3,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41,		Springs,		$00,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41a,		Springs,		$02,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41,		Springs,		$30,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$32,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41,		Springs,		$30,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41a,		Springs,		$32,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_Mplat,		MorphingPlatform,	0,				0,			make_art_tile(ArtTile_MorphingOrbs,0,0)
	dbug		Map_Mplat,		MorphingPlatform,	0,				3,			make_art_tile(ArtTile_MorphingOrbs,0,0)
	dbug		Map_Harp,		Harpoon,		0,				0,			make_art_tile(ArtTile_LZ_Harpoon,0,0)
	dbug		Map_Harp,		Harpoon,		2,				3,			make_art_tile(ArtTile_LZ_Harpoon,0,0)
	dbug_yflip	Map_Harp,		Harpoon,		2,				3,			make_art_tile(ArtTile_LZ_Harpoon,0,0)
Debug_LZ_End:

DebugCPZCommon:	macro
;			mappings		object			subtype				frame			VRAM setting
	dbug		Map_Ring,		Ring,			0,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj26,		Monitor,		MonitorType_Eggman,		1,			make_art_tile(ArtTile_Monitor,0,0)
	dbug		Map_Obj26,		Monitor,		MonitorType_Rings,		2,			make_art_tile(ArtTile_Monitor,0,0)	; Rings
	dbug		Map_Obj26,		Monitor,		MonitorType_Shield,		3,			make_art_tile(ArtTile_Monitor,0,0)	; Shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Water,		4,			make_art_tile(ArtTile_Monitor,0,0)	; Bubble shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Fire,		5,			make_art_tile(ArtTile_Monitor,0,0)	; Fire shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Electric,		6,			make_art_tile(ArtTile_Monitor,0,0)	; Lightning shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Invincibility,	8,			make_art_tile(ArtTile_Monitor,0,0)	; Invincibility
	dbug		Map_Obj26,		Monitor,		MonitorType_Shoes,		7,			make_art_tile(ArtTile_Monitor,0,0)	; Speed shoes
	dbug		Map_Obj03,		CollisionSwitcher,	0,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		CollisionSwitcher,	9,				1,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		CollisionSwitcher,	$D,				5,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		AutoSpin,		$20,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		AutoSpin,		4,				4,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj36,		Spikes,			0,				0,			make_art_tile(ArtTile_Spikes,0,0)
	dbug		Map_obj41,		Springs,		$00,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$02,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41,		Springs,		$10,				3,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$12,				3,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41,		Springs,		$00,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41a,		Springs,		$02,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41,		Springs,		$30,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$32,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41,		Springs,		$30,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41a,		Springs,		$32,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_Obj0B,		TiltingPlatform,	0,				0,			make_art_tile(ArtTile_CPZ_Tilt,3,1)
	dbug		Map_Obj19,		Obj19,			1,				0,			make_art_tile(ArtTile_CPZ_Platform,3,0)
	dbug		Map_GiantRing,		GiantRing,		0,				0,			make_art_tile(ArtTile_Giant_Ring,1,0)
	dbug		Map_BlueBalls,		BlueBalls,		5,				0,			make_art_tile(ArtTile_BlueBalls,3,0)
	dbug		Map_BlueBalls,		BlueBalls,		$15,				0,			make_art_tile(ArtTile_BlueBalls,3,0)
	endm

Debug_CPZ:	dc.w (Debug_CPZ_End-Debug_CPZ-2)/DebugEntry_size
	DebugCPZCommon
	dbug		Map_CPZGate,		CPZGate,		$02,				0,			make_art_tile(ArtTile_CPZ_Gate,1,0)
	dbug		Map_CPZCap,		CPZCap,		$00,				0,			make_art_tile(ArtTile_CPZ_Cap,3,0)
	dbug		Map_Staircase,		CPZSquare,		$19,				0,			make_art_tile(ArtTile_CPZ_Block,3,0)
	dbug		Map_Staircase,		Obj78,		$00,				0,			make_art_tile(ArtTile_CPZ_Block,3,0)
	dbug		Map_CPZBooster,		CPZBooster,		$00,				0,			make_art_tile(ArtTile_CPZ_Booster,3,1)
	dbug		Map_CPZLever,		CPZLever,		$03,				0,			make_art_tile(ArtTile_CPZ_Lever,0,0)
	dbug		Map_CPZFloat,		CPZFloat,		$00,				0,			make_art_tile(ArtTile_CPZ_Block,3,1)
	dbug		Map_CPZExit,		CPZExit,		$02,				0,			make_art_tile(ArtTile_CPZ_Exit,0,0)
	dbug		Map_Spiny,		Spiny,		$32,				0,			make_art_tile(ArtTile_Spiny,1,0)
	dbug		Map_Spiny,		SpinyWall,		$32,				3,			make_art_tile(ArtTile_Spiny,1,0)
	dbug		Map_Grabber,		Grabber,		$36,				0,			make_art_tile(ArtTile_Grabber,1,1)
Debug_CPZ_End:

Debug_CPZProto:	dc.w (Debug_CPZProto_End-Debug_CPZProto-2)/DebugEntry_size
	DebugCPZCommon
	dbug		Map_Flap,		FlapDoor,		2,				0,			make_art_tile(ArtTile_CPZ_Flapping_Door,2,0)
Debug_CPZProto_End:

Debug_EHZ:	dc.w (Debug_EHZ_End-Debug_EHZ-2)/DebugEntry_size
;			mappings		object			subtype				frame			VRAM setting
	dbug		Map_Ring,		Ring,			0,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj26,		Monitor,		MonitorType_Eggman,		1,			make_art_tile(ArtTile_Monitor,0,0)
	dbug		Map_Obj26,		Monitor,		MonitorType_Rings,		2,			make_art_tile(ArtTile_Monitor,0,0)	; Rings
	dbug		Map_Obj26,		Monitor,		MonitorType_Shield,		3,			make_art_tile(ArtTile_Monitor,0,0)	; Shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Water,		4,			make_art_tile(ArtTile_Monitor,0,0)	; Bubble shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Fire,		5,			make_art_tile(ArtTile_Monitor,0,0)	; Fire shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Electric,		6,			make_art_tile(ArtTile_Monitor,0,0)	; Lightning shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Invincibility,	8,			make_art_tile(ArtTile_Monitor,0,0)	; Invincibility
	dbug		Map_Obj26,		Monitor,		MonitorType_Shoes,		7,			make_art_tile(ArtTile_Monitor,0,0)	; Speed shoes
	dbug		Map_Obj03,		CollisionSwitcher,	0,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		CollisionSwitcher,	9,				1,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		CollisionSwitcher,	$D,				5,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		AutoSpin,		$20,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		AutoSpin,		4,				4,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj36,		Spikes,			0,				0,			make_art_tile(ArtTile_Spikes,0,0)
	dbug		Map_obj41,		Springs,		$00,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$02,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41,		Springs,		$10,				3,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$12,				3,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41,		Springs,		$00,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41a,		Springs,		$02,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41,		Springs,		$30,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$32,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41,		Springs,		$30,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41a,		Springs,		$32,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_Obj79,		Obj79,			1,				0,			0
	dbug		Map_Waterfall1,		Obj49,			0,				0,			make_art_tile(ArtTile_Waterfall,1,0)
	dbug		Map_Waterfall1,		Obj49,			2,				3,			make_art_tile(ArtTile_Waterfall,1,0)
	dbug		Map_Waterfall1,		Obj49,			4,				5,			make_art_tile(ArtTile_Waterfall,1,0)
	dbug		Map_Obj18_EHZ,		Obj18,			$0082,				0,			make_art_tile(ArtTile_Level,2,0)
	dbug		Map_Obj18_EHZ,		Obj18,			$0093,				1,			make_art_tile(ArtTile_Level,2,0)
	dbug		Map_Obj3C,		Obj3C,			0,				3,			make_art_tile(ArtTile_Level,2,0)
	dbug		Map_obj5E,		Obj5E,			0,				0,			make_art_tile(ArtTile_EHZ_Seesaw,0,0)
	dbug		Map_Buzzer,		Obj4B,			0,				0,			make_art_tile(ArtTile_Buzzer,0,0)
	dbug		Map_obj40,		Wanderer,		$01,				0,			make_art_tile(ArtTile_Moto_Bug,0,0)
	dbug		Map_Obj2B,		Obj2B,			3,				0,			make_art_tile(ArtTile_Masher,0,0)
	dbug		Map_Obj2B,		Obj2B,			4,				0,			make_art_tile(ArtTile_Masher,0,0)
	dbug		Map_GiantRing,		GiantRing,		0,				0,			make_art_tile(ArtTile_Giant_Ring,1,0)
	dbug		Map_FireballMaker,	S1FireballSpawner,	$30,				1,			make_art_tile(ArtTile_FireballMaker,0,0)
	dbug		Map_FireballMaker,	S1FireballSpawner,	$34,				1,			make_art_tile(ArtTile_FireballMaker,0,0)
	dbug		Map_FireballMaker,	S1FireballSpawner,	$3C,				0,			make_art_tile(ArtTile_FireballMaker,0,0)
	dbug		Map_Fireballs,		S1Fireball,		$00,				0,			make_art_tile(ArtTile_Fireball,0,0)|$1000
	dbug		Map_Fireballs,		S1Fireball,		$04,				0,			make_art_tile(ArtTile_Fireball,0,0)|$1000
	dbug		Map_Fireballs,		S1Fireball,		$0C,				3,			make_art_tile(ArtTile_Fireball,0,0)
	dbug		Map_Ring,		TwistingPathway,	$0098,				0,			make_art_tile(ArtTile_Ring,0,0)
Debug_EHZ_End:

Debug_HTZ:	dc.w (Debug_HTZ_End-Debug_HTZ-2)/DebugEntry_size
;			mappings		object			subtype				frame			VRAM setting
	dbug		Map_Ring,		Ring,			0,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj26,		Monitor,		MonitorType_Eggman,		1,			make_art_tile(ArtTile_Monitor,0,0)
	dbug		Map_Obj26,		Monitor,		MonitorType_Rings,		2,			make_art_tile(ArtTile_Monitor,0,0)	; Rings
	dbug		Map_Obj26,		Monitor,		MonitorType_Shield,		3,			make_art_tile(ArtTile_Monitor,0,0)	; Shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Water,		4,			make_art_tile(ArtTile_Monitor,0,0)	; Bubble shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Fire,		5,			make_art_tile(ArtTile_Monitor,0,0)	; Fire shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Electric,		6,			make_art_tile(ArtTile_Monitor,0,0)	; Lightning shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Invincibility,	8,			make_art_tile(ArtTile_Monitor,0,0)	; Invincibility
	dbug		Map_Obj26,		Monitor,		MonitorType_Shoes,		7,			make_art_tile(ArtTile_Monitor,0,0)	; Speed shoes
	dbug		Map_Obj03,		CollisionSwitcher,	0,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		CollisionSwitcher,	9,				1,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		CollisionSwitcher,	$D,				5,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		AutoSpin,		$20,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		AutoSpin,		4,				4,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj36,		Spikes,			0,				0,			make_art_tile(ArtTile_Spikes,0,0)
	dbug		Map_obj41,		Springs,		$00,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$02,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41,		Springs,		$10,				3,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$12,				3,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41,		Springs,		$00,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41a,		Springs,		$02,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41,		Springs,		$30,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$32,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41,		Springs,		$30,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41a,		Springs,		$32,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_Obj79,		Obj79,			1,				0,			0
	dbug		Map_Obj18_GHZ,		Obj18,			$0082,				0,			make_art_tile(ArtTile_Level,2,0)
	dbug		Map_Obj18_GHZ,		Obj18,			$0093,				1,			make_art_tile(ArtTile_Level,2,0)
	dbug		Map_Obj36,		Spikes,			0,				0,			make_art_tile(ArtTile_Spikes,0,0)
	dbug		Map_obj5E,		Obj5E,			0,				0,			make_art_tile(ArtTile_HTZ_Seesaw,0,0)
	dbug		Map_Obj16,		Obj16,			$14,				0,			make_art_tile(ArtTile_HtzZipline,2,0)
	dbug		Map_Obj16,		Obj16,			$8014,				0,			make_art_tile(ArtTile_HtzZipline,2,0)
	dbug		Map_Obj16,		Scenery,			4,				3,			make_art_tile(ArtTile_HtzZipline,2,0)
	dbug		Map_Obj16,		Scenery,			5,				4,			make_art_tile(ArtTile_HtzZipline,2,0)
	dbug		Map_Obj16,		Scenery,			6,				1,			make_art_tile(ArtTile_HtzZipline,2,0)
	dbug		Map_GiantRing,		GiantRing,		0,				0,			make_art_tile(ArtTile_Giant_Ring,1,0)
	dbug		Map_FireballMaker,	S1FireballSpawner,	$30,				1,			make_art_tile(ArtTile_FireballMaker,0,0)
	dbug		Map_FireballMaker,	S1FireballSpawner,	$34,				1,			make_art_tile(ArtTile_FireballMaker,0,0)
	dbug		Map_FireballMaker,	S1FireballSpawner,	$3C,				0,			make_art_tile(ArtTile_FireballMaker,0,0)
	dbug		Map_Fireballs,		S1Fireball,		$00,				0,			make_art_tile(ArtTile_Fireball,0,0)|$1000
	dbug		Map_Fireballs,		S1Fireball,		$04,				0,			make_art_tile(ArtTile_Fireball,0,0)|$1000
	dbug		Map_Fireballs,		S1Fireball,		$0C,				3,			make_art_tile(ArtTile_Fireball,0,0)
Debug_HTZ_End:

Debug_HPZ:	dc.w (Debug_HPZ_End-Debug_HPZ-2)/DebugEntry_size
;			mappings		object			subtype				frame			VRAM setting
	dbug		Map_Ring,		Ring,			0,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj26,		Monitor,		MonitorType_Eggman,		1,			make_art_tile(ArtTile_Monitor,0,0)
	dbug		Map_Obj26,		Monitor,		MonitorType_Rings,		2,			make_art_tile(ArtTile_Monitor,0,0)	; Rings
	dbug		Map_Obj26,		Monitor,		MonitorType_Shield,		3,			make_art_tile(ArtTile_Monitor,0,0)	; Shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Water,		4,			make_art_tile(ArtTile_Monitor,0,0)	; Bubble shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Fire,		5,			make_art_tile(ArtTile_Monitor,0,0)	; Fire shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Electric,		6,			make_art_tile(ArtTile_Monitor,0,0)	; Lightning shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Invincibility,	8,			make_art_tile(ArtTile_Monitor,0,0)	; Invincibility
	dbug		Map_Obj26,		Monitor,		MonitorType_Shoes,		7,			make_art_tile(ArtTile_Monitor,0,0)	; Speed shoes
	dbug		Map_Obj03,		CollisionSwitcher,	0,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		CollisionSwitcher,	9,				1,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		CollisionSwitcher,	$D,				5,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		AutoSpin,		$20,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		AutoSpin,		4,				4,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj36,		Spikes,			0,				0,			make_art_tile(ArtTile_Spikes,0,0)
	dbug		Map_obj41,		Springs,		$00,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$02,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41,		Springs,		$10,				3,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$12,				3,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41,		Springs,		$00,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41a,		Springs,		$02,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41,		Springs,		$30,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$32,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41,		Springs,		$30,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41a,		Springs,		$32,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_Waterfall2,		HPZ_Waterfall,		4,				4,			make_art_tile(ArtTile_HPZ_Waterfall,3,1)
	dbug		Map_Piranha,		Piranha,		0,				0,			make_art_tile(ArtTile_BFish,1,0)
	dbug		Map_Splats,		Splats,			0,				0,			make_art_tile(ArtTile_Splats,1,0)
	dbug		Map_Rhinobot,		Obj4D,			0,				0,			make_art_tile(ArtTile_Rhinobot,1,0)
	dbug		Map_Obj4E,		Obj4E,			0,				0,			make_art_tile(ArtTile_Gator,1,0)
	dbug		Map_Obj4C,		Obj4C,			0,				0,			make_art_tile(ArtTile_BBat,1,0)
	dbug		Map_Octus,		Octus,			0,				0,			make_art_tile(ArtTile_Octus,1,0)
	dbug		Map_Obj1A_HPZ,		Obj1A,			0,				0,			make_art_tile($34A,2,0)
	dbug		Map_HPZ_Orb,		Scenery,			$21,				3,			make_art_tile($35A,3,1)
	dbug		Map_GiantRing,		GiantRing,		0,				0,			make_art_tile(ArtTile_Giant_Ring,1,0)
Debug_HPZ_End:

Debug_SMZ:	dc.w (Debug_SMZ_End-Debug_SMZ-2)/DebugEntry_size
	dbug		Map_Ring,		Ring,			0,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj26,		Monitor,		MonitorType_Eggman,		1,			make_art_tile(ArtTile_Monitor,0,0)
	dbug		Map_Obj26,		Monitor,		MonitorType_Rings,		2,			make_art_tile(ArtTile_Monitor,0,0)	; Rings
	dbug		Map_Obj26,		Monitor,		MonitorType_Shield,		3,			make_art_tile(ArtTile_Monitor,0,0)	; Shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Water,		4,			make_art_tile(ArtTile_Monitor,0,0)	; Bubble shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Fire,		5,			make_art_tile(ArtTile_Monitor,0,0)	; Fire shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Electric,		6,			make_art_tile(ArtTile_Monitor,0,0)	; Lightning shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Invincibility,	8,			make_art_tile(ArtTile_Monitor,0,0)	; Invincibility
	dbug		Map_Obj26,		Monitor,		MonitorType_Shoes,		7,			make_art_tile(ArtTile_Monitor,0,0)	; Speed shoes
	dbug		Map_Obj03,		CollisionSwitcher,	0,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		CollisionSwitcher,	9,				1,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		CollisionSwitcher,	$D,				5,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		AutoSpin,		$20,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		AutoSpin,		4,				4,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj36,		Spikes,			0,				0,			make_art_tile(ArtTile_Spikes,0,0)
	dbug		Map_obj41,		Springs,		$00,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$02,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41,		Springs,		$10,				3,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$12,				3,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41,		Springs,		$00,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41a,		Springs,		$02,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41,		Springs,		$30,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$32,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41,		Springs,		$30,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41a,		Springs,		$32,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_SMZ_Bomb,		Bomb,			0,				0,			make_art_tile(ArtTile_Bomb,0,0)
	dbug		Map_MMZ_Spin,		SMZ_SpinPlatform,	$80,				0,			make_art_tile(ArtTile_SMZ_Spin,0,0)
	dbug		Map_SMZ_Saw,		SMZ_Saws,		0,				0,			make_art_tile(ArtTile_SMZ_Saw,2,0)
	dbug		Map_SMZ_Saw,		SMZ_Saws,		$016,				2,			make_art_tile(ArtTile_SMZ_Saw,2,0)
	dbug		Map_SMZ_Saw,		SMZ_Saws,		$116,				2,			make_art_tile(ArtTile_SMZ_Saw,2,0)
	dbug		Map_SMZ_Saw,		SMZ_Saws,		$216,				2,			make_art_tile(ArtTile_SMZ_Saw,2,0)
	dbug		Map_SMZ_Saw,		SMZ_Saws,		$208,				2,			make_art_tile(ArtTile_SMZ_Saw,2,0)
	dbug		Map_SMZ_VanP,		SMZ_VanishPlatform,	0,				0,			make_art_tile(ArtTile_SMZ_VanP,2,0)
	dbug		Map_SMZ_Door,		Obj30,			0,				1,			make_art_tile(ArtTile_SMZ_Atlas,0,0)
	dbug		Map_Cat,		Caterkiller,		0,				0,			make_art_tile(ArtTile_SMZ_Caterkiller,1,0)
Debug_SMZ_End:

Debug_SMZIndoor:	dc.w (Debug_SMZIndoor_End-Debug_SMZIndoor-2)/DebugEntry_size
	dbug		Map_Ring,		Ring,			0,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj26,		Monitor,		MonitorType_Eggman,		1,			make_art_tile(ArtTile_Monitor,0,0)
	dbug		Map_Obj26,		Monitor,		MonitorType_Rings,		2,			make_art_tile(ArtTile_Monitor,0,0)	; Rings
	dbug		Map_Obj26,		Monitor,		MonitorType_Shield,		3,			make_art_tile(ArtTile_Monitor,0,0)	; Shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Water,		4,			make_art_tile(ArtTile_Monitor,0,0)	; Bubble shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Fire,		5,			make_art_tile(ArtTile_Monitor,0,0)	; Fire shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Electric,		6,			make_art_tile(ArtTile_Monitor,0,0)	; Lightning shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Invincibility,	8,			make_art_tile(ArtTile_Monitor,0,0)	; Invincibility
	dbug		Map_Obj26,		Monitor,		MonitorType_Shoes,		7,			make_art_tile(ArtTile_Monitor,0,0)	; Speed shoes
	dbug		Map_Obj03,		CollisionSwitcher,	0,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		CollisionSwitcher,	9,				1,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		CollisionSwitcher,	$D,				5,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		AutoSpin,		$20,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		AutoSpin,		4,				4,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj36,		Spikes,			0,				0,			make_art_tile(ArtTile_Spikes,0,0)
	dbug		Map_obj41,		Springs,		$00,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$02,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41,		Springs,		$10,				3,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$12,				3,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41,		Springs,		$00,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41a,		Springs,		$02,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41,		Springs,		$30,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$32,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41,		Springs,		$30,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41a,		Springs,		$32,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_SMZ_Disc,		SMZ_RunningDisc,	$4088,				0,			make_art_tile(ArtTile_SMZ_Atlas,0,0)
	dbug		Map_SMZ_Disc,		SMZ_RunningDisc,	$C088,				0,			make_art_tile(ArtTile_SMZ_Atlas,0,0)
	dbug		Map_Kemusi,		Caterkiller,		1,				2,			make_art_tile(ArtTile_SMZ_Kemusi,1,0)
	dbug		Map_Kemusi,		Caterkiller,		2,				3,			make_art_tile(ArtTile_SMZ_Kemusi,1,0)
Debug_SMZIndoor_End:

; LV0A is an editable asset/behavior library, not a port of the PP stage.
Debug_PP: dc.w (Debug_PP_End-Debug_PP-2)/DebugEntry_size
	dbug		Map_Ring,		Ring,			0,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj26,		Monitor,		MonitorType_Eggman,		1,			make_art_tile(ArtTile_Monitor,0,0)
	dbug		Map_Obj26,		Monitor,		MonitorType_Rings,		2,			make_art_tile(ArtTile_Monitor,0,0)	; Rings
	dbug		Map_Obj26,		Monitor,		MonitorType_Shield,		3,			make_art_tile(ArtTile_Monitor,0,0)	; Shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Water,		4,			make_art_tile(ArtTile_Monitor,0,0)	; Bubble shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Fire,		5,			make_art_tile(ArtTile_Monitor,0,0)	; Fire shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Electric,		6,			make_art_tile(ArtTile_Monitor,0,0)	; Lightning shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Invincibility,	8,			make_art_tile(ArtTile_Monitor,0,0)	; Invincibility
	dbug		Map_Obj26,		Monitor,		MonitorType_Shoes,		7,			make_art_tile(ArtTile_Monitor,0,0)	; Speed shoes
	dbug		Map_Obj03,		CollisionSwitcher,	0,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		CollisionSwitcher,	9,				1,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		CollisionSwitcher,	$D,				5,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		AutoSpin,		$20,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		AutoSpin,		4,				4,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj36,		Spikes,			0,				0,			make_art_tile(ArtTile_Spikes,0,0)
	dbug		Map_obj41,		Springs,		$00,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$02,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41,		Springs,		$10,				3,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$12,				3,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41,		Springs,		$00,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41a,		Springs,		$02,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41,		Springs,		$30,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$32,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41,		Springs,		$30,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41a,		Springs,		$32,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_Anton,		Wanderer,		$00,				0,			make_art_tile(ArtTile_Anton,0,0)
	dbug		Map_Anton,		Wanderer,		$80,				2,			make_art_tile(ArtTile_Anton,0,0)
	dbug		Map_PP_Mosqui1,		PP_Mosqui,		0,				0,			make_art_tile(ArtTile_PP_Mosqui,0,0)
	dbug		Map_PP_Mosqui2,		PP_Mosqui,		1,				0,			make_art_tile(ArtTile_PP_Mosqui,0,0)
	dbug		Map_PP_PataBata1,	PP_PataBata,		0,				0,			make_art_tile(ArtTile_PP_PataBata,0,0)
	dbug		Map_PP_PataBata2,	PP_PataBata,		1,				0,			make_art_tile(ArtTile_PP_PataBata,0,0)
	dbug		Map_PP_TagaTaga1,	PP_TagaTaga,		0,				0,			make_art_tile(ArtTile_PP_TagaTaga,0,0)
	dbug		Map_PP_TagaTaga2,	PP_TagaTaga,		1,				0,			make_art_tile(ArtTile_PP_TagaTaga,0,0)
	dbug		Map_PP_Tamabboh1,	PP_Tamabboh,		0,				0,			make_art_tile(ArtTile_PP_Tamabboh,0,0)
	dbug		Map_PP_Tamabboh2,	PP_Tamabboh,		1,				0,			make_art_tile(ArtTile_PP_Tamabboh,0,0)
	dbug		Map_MM_PropellerBase,	MM_Propeller,		0,				0,			make_art_tile(ArtTile_Propeller,0,0)
	dbug		Map_MovSpring,		WheelCarrier,		0,				0,			make_art_tile(ArtTile_Wheel,0,0)
	dbug		Map_MovSpring,		WheelCarrier,		1,				0,			make_art_tile(ArtTile_Wheel,0,0)
	dbug		Map_MovSpring,		WheelCarrier,		2,				0,			make_art_tile(ArtTile_Wheel,0,0)
	dbug		Map_MovSpring,		WheelCarrier,		3,				0,			make_art_tile(ArtTile_Wheel,0,0)
	dbug		Map_MovSpring,		WheelCarrier,		4,				0,			make_art_tile(ArtTile_Wheel,0,0)
	dbug		Map_MovSpring,		WheelCarrier,		5,				0,			make_art_tile(ArtTile_Wheel,0,0)
	dbug		Map_MovSpring,		WheelCarrier,		6,				0,			make_art_tile(ArtTile_Wheel,0,0)
	dbug		Map_MovSpring,		WheelCarrier,		7,				0,			make_art_tile(ArtTile_Wheel,0,0)
Debug_PP_End:

; MMZ1 only: all entries use art resident in every era.
Debug_MMZ1:	dc.w (Debug_MMZ1_End-Debug_MMZ1-2)/DebugEntry_size
	dbug		Map_Ring,		Ring,			0,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj26,		Monitor,		MonitorType_Eggman,		1,			make_art_tile(ArtTile_Monitor,0,0)
	dbug		Map_Obj26,		Monitor,		MonitorType_Rings,		2,			make_art_tile(ArtTile_Monitor,0,0)	; Rings
	dbug		Map_Obj26,		Monitor,		MonitorType_Shield,		3,			make_art_tile(ArtTile_Monitor,0,0)	; Shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Water,		4,			make_art_tile(ArtTile_Monitor,0,0)	; Bubble shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Fire,		5,			make_art_tile(ArtTile_Monitor,0,0)	; Fire shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Electric,		6,			make_art_tile(ArtTile_Monitor,0,0)	; Lightning shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Invincibility,	8,			make_art_tile(ArtTile_Monitor,0,0)	; Invincibility
	dbug		Map_Obj26,		Monitor,		MonitorType_Shoes,		7,			make_art_tile(ArtTile_Monitor,0,0)	; Speed shoes
	dbug		Map_Obj03,		CollisionSwitcher,	0,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		CollisionSwitcher,	9,				1,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		CollisionSwitcher,	$D,				5,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		AutoSpin,		$20,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		AutoSpin,		4,				4,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj36,		Spikes,			0,				0,			make_art_tile(ArtTile_Spikes,0,0)
	dbug		Map_obj41,		Springs,		$00,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$02,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41,		Springs,		$10,				3,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$12,				3,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41,		Springs,		$00,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41a,		Springs,		$02,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41,		Springs,		$30,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$32,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41,		Springs,		$30,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41a,		Springs,		$32,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_MMZ_Saw,		SMZ_Saws,		$216,				0,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_MMZ_Saw,		SMZ_Saws,		$296,				16,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_MMZ_Saw,		SMZ_Saws,		$204,				0,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_MMZ_Saw,		SMZ_Saws,		$008,				Saw_BareMetalFrame,	make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_MMZ_Saw,		SMZ_Saws,		$113,				Saw_BareMetalFrame,	make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_MMZ_Crusher,	SMZ_ScrapStomp,		$100,				0,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_MMZ_Crusher,	SMZ_ScrapStomp,		$101,				1,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_MMZ_Crusher,	SMZ_ScrapStomp,		$141,				1,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_MMZ_Vanish,		SMZ_VanishPlatform,	$102,				0,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_MMZ_Vanish,		SMZ_VanishPlatform,	$103,				0,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_MMZ_Vanish,		SMZ_VanishPlatform,	$106,				0,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_MMZ_Vanish,		SMZ_VanishPlatform,	$109,				0,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_MMZ_Spin,		SMZ_SpinConvey,		$100,				0,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_MMZ_Spin,		SMZ_SpinConvey,		$102,				0,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_MMZ_Spin,		SMZ_SpinConvey,		$101,				0,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_Mplat,		MorphingPlatform,	0,				0,			make_art_tile(ArtTile_MMZ_HVPlatform,0,0)
	dbug		Map_MM_PropellerBase,	MM_Propeller,		0,				0,			make_art_tile(ArtTile_MMZ_Propeller,0,0)
	dbug		Map_MovSpring,		WheelCarrier,		$100,				0,			make_art_tile(ArtTile_Wheel,0,0)
	dbug		Map_MovSpring,		WheelCarrier,		$181,				0,			make_art_tile(ArtTile_Wheel,0,0)
	dbug		Map_MMZ_Floor,		Obj1B,			$101,				0,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_MMZ_Floor,		Obj1B,			$104,				3,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_MMZ_Floor,		Obj1B,			$108,				7,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_MMZ_Floor,		Obj1B,			$181,				0,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_Obj79,		Obj79,			1,				0,			0
	dbug		Map_Obj79,		Obj79,			1+Pole_Yellow,			2,			0
	dbug		Map_Obj79,		Obj79,			PoleType_Past,			6,			0
	dbug		Map_Obj79,		Obj79,			PoleType_Future,		8,			0
	dbug		Map_MMZ_MechaBu,	MMZ_MechaBu,		0,				0,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_MMZ_MechaBu,	MMZ_MechaBu,		1,				0,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_TimeGenerator,	TimeGenerator,		0,				0,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_SMZ_Bomb,		Bomb,			0,				0,			make_art_tile(ArtTile_Bomb_MMZ,0,0)
	dbug		Map_MMZ_Seesaw,		MMZ_Seesaw,		0,				9,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_MMZ_PohBee,		MMZ_PohBee,		0,				4,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_MMZ_PohBeeSlow,	MMZ_PohBee,		1,				4,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
Debug_MMZ1_End:

; MMZ2 - placed animals only appear in the Good Future.
Debug_MMZ2:	dc.w (Debug_MMZ2_End-Debug_MMZ2-2)/DebugEntry_size
	dbug		Map_Ring,		Ring,			0,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj26,		Monitor,		MonitorType_Eggman,		1,			make_art_tile(ArtTile_Monitor,0,0)
	dbug		Map_Obj26,		Monitor,		MonitorType_Rings,		2,			make_art_tile(ArtTile_Monitor,0,0)	; Rings
	dbug		Map_Obj26,		Monitor,		MonitorType_Shield,		3,			make_art_tile(ArtTile_Monitor,0,0)	; Shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Water,		4,			make_art_tile(ArtTile_Monitor,0,0)	; Bubble shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Fire,		5,			make_art_tile(ArtTile_Monitor,0,0)	; Fire shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Electric,		6,			make_art_tile(ArtTile_Monitor,0,0)	; Lightning shield
	dbug		Map_Obj26,		Monitor,		MonitorType_Invincibility,	8,			make_art_tile(ArtTile_Monitor,0,0)	; Invincibility
	dbug		Map_Obj26,		Monitor,		MonitorType_Shoes,		7,			make_art_tile(ArtTile_Monitor,0,0)	; Speed shoes
	dbug		Map_Obj03,		CollisionSwitcher,	0,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		CollisionSwitcher,	9,				1,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj03,		CollisionSwitcher,	$D,				5,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_Obj36,		Spikes,			0,				0,			make_art_tile(ArtTile_Spikes,0,0)
	dbug		Map_obj41,		Springs,		$00,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$02,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41,		Springs,		$10,				3,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$12,				3,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41,		Springs,		$00,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41a,		Springs,		$02,				0,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41,		Springs,		$30,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_obj41a,		Springs,		$32,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41,		Springs,		$30,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug_yflip	Map_obj41a,		Springs,		$32,				6,			make_art_tile(ArtTile_Springs,0,0)
	dbug		Map_Ring,		SMZ_RunningDisc,	$0188,				0,			make_art_tile(ArtTile_Ring,0,0)
	dbug		Map_MMZ_Crusher,	SMZ_ScrapStomp,		$100,				0,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_MMZ_Crusher,	SMZ_ScrapStomp,		$101,				1,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_MMZ_Crusher,	SMZ_ScrapStomp,		$141,				1,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_MovSpring,		WheelCarrier,		$100,				0,			make_art_tile(ArtTile_Wheel,0,0)
	dbug		Map_MovSpring,		WheelCarrier,		$181,				0,			make_art_tile(ArtTile_Wheel,0,0)
	dbug		Map_MMZ_Floor,		Obj1B,			$101,				0,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_MMZ_Floor,		Obj1B,			$104,				3,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_MMZ_Floor,		Obj1B,			$108,				7,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_MMZ_Floor,		Obj1B,			$181,				0,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_Obj79,		Obj79,			1,				0,			0
	dbug		Map_Obj79,		Obj79,			1+Pole_Yellow,			2,			0
	dbug		Map_Obj79,		Obj79,			PoleType_Past,			6,			0
	dbug		Map_Obj79,		Obj79,			PoleType_Future,		8,			0
	dbug		Map_PlatformButton,	SMZ_Button,		0,				0,			make_art_tile(ArtTile_MMZ2_Button,0,0)
	dbug		Map_MMZ_Door2,		Obj30,			$81,				2,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_MMZ_Door3,		Obj30,			$82,				2,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_MMZ_RevolveDoor,	CollisionSwitcher,	PathSwitch_Door|$30,		5,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_MMZ_MechaBu,	MMZ_MechaBu,		0,				0,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_MMZ_MechaBu,	MMZ_MechaBu,		1,				0,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_TimeGenerator,	TimeGenerator,		0,				0,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_SMZ_Bomb,		Bomb,			0,				0,			make_art_tile(ArtTile_Bomb_MMZ,0,0)
	dbug		Map_Bigbom,		Bomb,			$10,				0,			make_art_tile(ArtTile_MMZ_Atlas,0,1)
	dbug		Map_MMZ_Dango,		MMZ_Dango,		0,				0,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_MMZ_DangoSlow,	MMZ_Dango,		1,				0,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_MMZ_TwinWalker,	MMZ_TwinWalker,		0,				2,			make_art_tile(ArtTile_MMZ2_TwinWalker,0,0)
	dbug		Map_MMZ_SpikeCrusher,	MMZ_SpikeCrusher,	0,				7,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_MMZ_Laser1,		MMZ_Laser,		0,				1,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_MMZ_Laser2,		MMZ_Laser,		1,				2,			make_art_tile(ArtTile_MMZ_Atlas,0,0)
	dbug		Map_Animals1,		Flicky,			1,				0,			make_art_tile(ArtTile_Animal_2,0,0)
	dbug		Map_Animals2,		Flicky,			2,				0,			make_art_tile(ArtTile_Animal_1,0,0)
	dbug		Map_MMZ_Goal,		MMZ_Goal,		0,				0,			make_art_tile(ArtTile_MMZ2_Goal,0,1)
Debug_MMZ2_End:
