SampleDebugger:
	Console.WriteLine "%<pal1>Camera (FG): %<pal0>%<.w Camera_X_pos>-%<.w Camera_Y_pos>"
	Console.WriteLine "%<pal1>Camera (BG): %<pal0>%<.w Camera_BG_X_pos>-%<.w Camera_BG_Y_pos>"
	Console.WriteLine	"%<pal1>Sonic Pos: %<pal0>%<.w v_player+obX>-%<.w v_player+obY>"
	Console.WriteLine	"%<pal1>Sonic Frame: %<pal0>%<.b v_player+obFrame>"
	Console.WriteLine "%<pal1>Object code pointers (24-bit):%<pal0>"
	Console.Write "%<setw>%<35>"       ; five seven-character cells per row

	lea 	v_objspace, a0
	move.w 	#(v_lvlobjend-v_objspace)/object_size-1, d0
	
	.DisplayObjSlot:
		Console.Write	"%<.b code+1(a0)>%<.w code+2(a0)> "
		lea	next_object(a0), a0
		dbf	d0, .DisplayObjSlot

	rts
