; S3&K player objects - unassembled reference for the MD main CPU.
; Source: https://github.com/sonicretro/skdisasm/blob/73de97c6b55055bcb8089c1d55d006b02136f163/sonic3k.asm
; Original lines 21452-30239 and 30346-33308; MGZ2 boss transition omitted.
; Original labels, code, tables and animation include paths retained.
; External S3&K engine symbols and includes are intentionally unresolved here.
; Not included by md-main.asm; no Mystic Island player integration yet.

Obj_Sonic2P:
		cmpa.w	#Player_1,a0
		bne.s	loc_105F2
		lea	(Max_speed).w,a4
		lea	(Distance_from_top).w,a5
		lea	(Dust).w,a6
		move.b	(Player_2+character_id).w,d0
		cmp.b	character_id(a0),d0
		bne.s	loc_105E6
		bchg	#3,render_flags(a0)

loc_105E6:
		tst.w	(Debug_placement_mode).w
		beq.s	loc_1060E
		jmp	(DebugMode).l
; ---------------------------------------------------------------------------

loc_105F2:
		lea	(Max_speed_P2).w,a4
		lea	(Distance_from_top_P2).w,a5
		lea	(Dust_P2).w,a6
		move.b	(Player_1+character_id).w,d0
		cmp.b	character_id(a0),d0
		bne.s	loc_1060E
		bchg	#4,render_flags(a0)

loc_1060E:
		moveq	#0,d0
		move.b	routine(a0),d0
		move.w	Sonic2P_Index(pc,d0.w),d1
		jmp	Sonic2P_Index(pc,d1.w)
; ---------------------------------------------------------------------------
Sonic2P_Index:
		dc.w loc_10628-Sonic2P_Index
		dc.w loc_10740-Sonic2P_Index
		dc.w loc_122BE-Sonic2P_Index
		dc.w loc_12390-Sonic2P_Index
		dc.w loc_1257C-Sonic2P_Index
		dc.w loc_12590-Sonic2P_Index
; ---------------------------------------------------------------------------

loc_10628:
		addq.b	#2,routine(a0)
		move.b	#$B,y_radius(a0)
		move.b	#5,x_radius(a0)
		move.b	#$B,default_y_radius(a0)
		move.b	#5,default_x_radius(a0)
		move.w	#$100,priority(a0)
		move.b	#$C,width_pixels(a0)
		move.b	#$C,height_pixels(a0)
		move.b	#4,render_flags(a0)
		lea	(Character_Speeds).l,a1
		moveq	#0,d0
		move.b	character_id(a0),d0
		lsl.w	#3,d0
		lea	(a1,d0.w),a1
		move.w	(a1)+,Max_speed-Max_speed(a4)
		move.w	(a1)+,Acceleration-Max_speed(a4)
		move.w	(a1)+,Deceleration-Max_speed(a4)
		tst.b	(Last_star_post_hit).w
		bne.w	loc_10724
		move.b	#$C,top_solid_bit(a0)
		move.b	#$D,lrb_solid_bit(a0)
		cmpa.w	#Player_1,a0
		bne.s	loc_106DC
		move.w	#make_art_tile(ArtTile_Player_1,0,0),art_tile(a0)
		move.l	#Map_Sonic2P,mappings(a0)
		tst.b	character_id(a0)
		beq.s	loc_106B4
		move.l	#Map_Knuckles2P,mappings(a0)
		addi.w	#palette_line_1,art_tile(a0)

loc_106B4:
		cmpi.b	#$12,(Current_zone).w
		bne.s	loc_106C2
		ori.w	#high_priority,art_tile(a0)

loc_106C2:
		move.w	x_pos(a0),(Saved_X_pos).w
		move.w	y_pos(a0),(Saved_Y_pos).w
		move.w	art_tile(a0),(Saved_art_tile).w
		move.w	top_solid_bit(a0),(Saved_solid_bits).w
		bra.s	loc_10724
; ---------------------------------------------------------------------------

loc_106DC:
		move.w	#make_art_tile(ArtTile_Player_2,0,0),art_tile(a0)
		move.l	#Map_Sonic2P,mappings(a0)
		tst.b	character_id(a0)
		beq.s	loc_106FE
		move.l	#Map_Knuckles2P,mappings(a0)
		addi.w	#palette_line_1,art_tile(a0)

loc_106FE:
		cmpi.b	#$12,(Current_zone).w
		bne.s	loc_1070C
		ori.w	#high_priority,art_tile(a0)

loc_1070C:
		move.w	x_pos(a0),(Saved2_X_pos).w
		move.w	y_pos(a0),(Saved2_Y_pos).w
		move.w	art_tile(a0),(Saved2_art_tile).w
		move.w	top_solid_bit(a0),(Saved2_solid_bits).w

loc_10724:
		move.b	#0,flips_remaining(a0)
		move.b	#4,flip_speed(a0)
		move.b	#0,(Super_Sonic_Knux_flag).w
		move.b	#30,air_left(a0)
		bsr.w	Reset_Player_Position_Array

loc_10740:
		tst.w	(Debug_mode_flag).w
		beq.s	loc_10760
		cmpa.w	#Player_1,a0
		bne.s	loc_10760
		btst	#button_B,(Ctrl_1_pressed).w
		beq.s	loc_10760
		move.w	#1,(Debug_placement_mode).w
		clr.b	(Ctrl_1_locked).w
		rts
; ---------------------------------------------------------------------------

loc_10760:
		cmpa.w	#Player_1,a0
		bne.s	loc_10774
		tst.b	(Ctrl_1_locked).w
		bne.s	loc_10780
		move.w	(Ctrl_1).w,(Ctrl_1_logical).w
		bra.s	loc_10780
; ---------------------------------------------------------------------------

loc_10774:
		tst.b	(Ctrl_2_locked).w
		bne.s	loc_10780
		move.w	(Ctrl_2).w,(Ctrl_1_logical).w

loc_10780:
		bsr.w	Sonic_Display
		btst	#0,object_control(a0)
		bne.s	loc_1079E
		moveq	#0,d0
		move.b	status(a0),d0
		andi.w	#6,d0
		move.w	off_107EE(pc,d0.w),d1
		jsr	off_107EE(pc,d1.w)

loc_1079E:
		cmpi.w	#-$100,(Camera_min_Y_pos).w
		bne.s	loc_107AE
		move.w	(Screen_Y_wrap_value).w,d0
		and.w	d0,y_pos(a0)

loc_107AE:
		move.w	(Screen_X_wrap_value).w,d0
		and.w	d0,x_pos(a0)
		addi.w	#$400,x_pos(a0)
		bsr.w	Sonic_RecordPos
		move.b	(Primary_Angle).w,next_tilt(a0)
		move.b	(Secondary_Angle).w,tilt(a0)
		btst	#1,object_control(a0)
		bne.s	loc_107DC
		bsr.w	Animate_SonicKnuckles_2P
		bsr.w	SonicKnuckles2P_Load_PLC

loc_107DC:
		move.b	object_control(a0),d0
		andi.b	#$A0,d0
		bne.s	locret_107EC
		jsr	(TouchResponse_CompetitionMode).l

locret_107EC:
		rts
; ---------------------------------------------------------------------------
off_107EE:
		dc.w loc_107F6-off_107EE
		dc.w loc_10868-off_107EE
		dc.w loc_10896-off_107EE
		dc.w loc_108B8-off_107EE
; ---------------------------------------------------------------------------

loc_107F6:
		move.b	(Ctrl_1_pressed_logical).w,d0
		andi.b	#button_A_mask|button_B_mask|button_C_mask,d0
		bne.s	loc_10844
		cmpi.b	#$A,anim(a0)
		beq.s	locret_10866
		cmpi.b	#$B,anim(a0)
		beq.s	locret_10866
		cmpi.b	#5,anim(a0)
		bne.s	loc_10844
		cmpi.b	#$1E,anim_frame(a0)
		blo.s	loc_10844
		bsr.w	Player_SlopeResist
		move.b	(Ctrl_1_logical).w,d0
		andi.b	#button_up_mask|button_down_mask|button_left_mask|button_right_mask|button_A_mask|button_B_mask|button_C_mask,d0
		beq.s	loc_1085E
		move.b	#$A,anim(a0)
		cmpi.b	#$AC,anim_frame(a0)
		blo.s	loc_1085E
		move.b	#$B,anim(a0)
		bra.s	loc_1085E
; ---------------------------------------------------------------------------

loc_10844:
		bsr.w	sub_1094C
		bsr.w	Sonic_Jump
		bsr.w	Player_SlopeResist
		bsr.w	Sonic_Move
		bsr.w	sub_108E6
		jsr	(MoveSprite2).l

loc_1085E:
		bsr.w	Player_AnglePos
		bsr.w	Player_SlopeRepel

locret_10866:
		rts
; ---------------------------------------------------------------------------

loc_10868:
		bsr.w	Sonic_JumpHeight
		bsr.w	Sonic_ChgJumpDir
		jsr	(MoveSprite).l
		btst	#Status_Underwater,status(a0)
		beq.s	loc_10884
		subi.w	#$28,y_vel(a0)

loc_10884:
		bsr.w	Player_JumpAngle
		movem.l	a4-a6,-(sp)
		bsr.w	SonicKnux_DoLevelCollision
		movem.l	(sp)+,a4-a6
		rts
; ---------------------------------------------------------------------------

loc_10896:
		tst.b	spin_dash_flag(a0)
		bne.s	loc_108A0
		bsr.w	Sonic_Jump

loc_108A0:
		bsr.w	Player_RollRepel
		bsr.w	Sonic_RollSpeed
		jsr	(MoveSprite2).l
		bsr.w	Player_AnglePos
		bsr.w	Player_SlopeRepel
		rts
; ---------------------------------------------------------------------------

loc_108B8:
		bsr.w	Sonic_JumpHeight
		bsr.w	Sonic_ChgJumpDir
		jsr	(MoveSprite).l
		btst	#Status_Underwater,status(a0)
		beq.s	loc_108D4
		subi.w	#$28,y_vel(a0)

loc_108D4:
		bsr.w	Player_JumpAngle
		movem.l	a4-a6,-(sp)
		bsr.w	SonicKnux_DoLevelCollision
		movem.l	(sp)+,a4-a6
		rts

; =============== S U B R O U T I N E =======================================


sub_108E6:
		tst.b	status_secondary(a0)
		bmi.s	locret_1090C
		move.w	ground_vel(a0),d0
		bpl.s	loc_108F4
		neg.w	d0

loc_108F4:
		cmpi.w	#$80,d0
		blo.s	locret_1090C
		move.b	(Ctrl_1_logical).w,d0
		andi.b	#button_left_mask|button_right_mask,d0
		bne.s	locret_1090C
		btst	#button_down,(Ctrl_1_held_logical).w
		bne.s	loc_1090E

locret_1090C:
		rts
; ---------------------------------------------------------------------------

loc_1090E:
		btst	#Status_Roll,status(a0)
		beq.s	loc_10918
		rts
; ---------------------------------------------------------------------------

loc_10918:
		bset	#Status_Roll,status(a0)
		move.b	#7,y_radius(a0)
		move.b	#3,x_radius(a0)
		move.b	#2,anim(a0)
		addq.w	#4,y_pos(a0)
		move.w	#sfx_Roll,d0
		jsr	(Play_SFX).l
		tst.w	ground_vel(a0)
		bne.s	locret_1094A
		move.w	#$200,ground_vel(a0)

locret_1094A:
		rts
; End of function sub_108E6


; =============== S U B R O U T I N E =======================================


sub_1094C:
		tst.b	spin_dash_flag(a0)
		bne.s	loc_10998
		cmpi.b	#8,anim(a0)
		bne.s	locret_10996
		move.b	(Ctrl_1_pressed_logical).w,d0
		andi.b	#button_A_mask|button_B_mask|button_C_mask,d0
		beq.w	locret_10996
		move.b	#9,anim(a0)
		move.w	#signextendB(sfx_Spindash),d0
		jsr	(Play_SFX).l
		addq.l	#4,sp
		move.b	#1,spin_dash_flag(a0)
		move.w	#0,spin_dash_counter(a0)
		cmpi.b	#12,air_left(a0)
		blo.s	loc_10992
		move.b	#2,anim(a6)

loc_10992:
		bsr.w	Player_AnglePos

locret_10996:
		rts
; ---------------------------------------------------------------------------

loc_10998:
		move.b	(Ctrl_1_logical).w,d0
		btst	#button_down,d0
		bne.w	loc_10A38
		move.b	#7,y_radius(a0)
		move.b	#3,x_radius(a0)
		move.b	#2,anim(a0)
		addq.w	#4,y_pos(a0)
		move.b	#0,spin_dash_flag(a0)
		moveq	#0,d0
		move.b	spin_dash_counter(a0),d0
		add.w	d0,d0
		move.w	word_10A14(pc,d0.w),ground_vel(a0)
		move.w	ground_vel(a0),d0
		subi.w	#$800,d0
		add.w	d0,d0
		andi.w	#$1F00,d0
		neg.w	d0
		addi.w	#$2000,d0
		lea	(H_scroll_frame_offset).w,a1
		cmpa.w	#Player_1,a0
		beq.s	loc_109F0
		lea	(H_scroll_frame_offset_P2).w,a1

loc_109F0:
		move.w	d0,(a1)
		btst	#Status_Facing,status(a0)
		beq.s	loc_109FE
		neg.w	ground_vel(a0)

loc_109FE:
		bset	#Status_Roll,status(a0)
		move.b	#0,anim(a6)
		moveq	#signextendB(sfx_Dash),d0
		jsr	(Play_SFX).l
		bra.s	loc_10A80
; ---------------------------------------------------------------------------
word_10A14:
		dc.w   $800
		dc.w   $880
		dc.w   $900
		dc.w   $980
		dc.w   $A00
		dc.w   $A80
		dc.w   $B00
		dc.w   $B80
		dc.w   $C00
word_10A26:
		dc.w   $B00
		dc.w   $B80
		dc.w   $C00
		dc.w   $C80
		dc.w   $D00
		dc.w   $D80
		dc.w   $E00
		dc.w   $E80
		dc.w   $F00
; ---------------------------------------------------------------------------

loc_10A38:
		tst.w	spin_dash_counter(a0)
		beq.s	loc_10A50
		move.w	spin_dash_counter(a0),d0
		lsr.w	#5,d0
		sub.w	d0,spin_dash_counter(a0)
		bcc.s	loc_10A50
		move.w	#0,spin_dash_counter(a0)

loc_10A50:
		move.b	(Ctrl_1_pressed_logical).w,d0
		andi.b	#button_A_mask|button_B_mask|button_C_mask,d0
		beq.w	loc_10A80
		move.w	#9<<8,anim(a0)	; and prev_anim
		move.w	#signextendB(sfx_Spindash),d0
		jsr	(Play_SFX).l
		addi.w	#$200,spin_dash_counter(a0)
		cmpi.w	#$800,spin_dash_counter(a0)
		blo.s	loc_10A80
		move.w	#$800,spin_dash_counter(a0)

loc_10A80:
		addq.l	#4,sp
		cmpi.w	#$60,(a5)
		beq.s	loc_10A8E
		bcc.s	loc_10A8C
		addq.w	#4,(a5)

loc_10A8C:
		subq.w	#2,(a5)

loc_10A8E:
		bsr.w	Player_AnglePos
		rts
; End of function sub_1094C

; ---------------------------------------------------------------------------

Obj_Sonic:
		; Load some addresses into registers
		; This is done to allow some subroutines to be
		; shared with Tails/Knuckles.
		lea	(Max_speed).w,a4
		lea	(Distance_from_top).w,a5
		lea	(Dust).w,a6

		tst.w	(Debug_placement_mode).w
		beq.s	Sonic_Normal

		; Debug only code
		cmpi.b	#1,(Debug_placement_type).w	; Is Sonic in debug object placement mode?
		beq.s	JmpTo_DebugMode			; If so, skip to debug mode routine
		; By this point, we're assuming you're in frame cycling mode
		btst	#button_B,(Ctrl_1_pressed).w
		beq.s	loc_10ABC
		move.w	#0,(Debug_placement_mode).w	; Leave debug mode

loc_10ABC:
		addq.b	#1,mapping_frame(a0)		; Next frame
		cmpi.b	#$FB,mapping_frame(a0)		; Have we reached the end of Sonic's frames?
		blo.s	loc_10ACE
		move.b	#0,mapping_frame(a0)		; If so, reset to Sonic's first frame

loc_10ACE:
		bsr.w	Sonic_Load_PLC
		jmp	(Draw_Sprite).l
; ---------------------------------------------------------------------------

JmpTo_DebugMode:
		jmp	(DebugMode).l
; ---------------------------------------------------------------------------

Sonic_Normal:
		moveq	#0,d0
		move.b	routine(a0),d0
		move.w	Sonic_Index(pc,d0.w),d1
		jmp	Sonic_Index(pc,d1.w)
; ---------------------------------------------------------------------------
Sonic_Index:
		dc.w Sonic_Init-Sonic_Index	;  0
		dc.w Sonic_Control-Sonic_Index	;  2
		dc.w loc_122BE-Sonic_Index	;  4
		dc.w loc_12390-Sonic_Index	;  6
		dc.w loc_1257C-Sonic_Index	;  8
		dc.w loc_12590-Sonic_Index	; $A
		dc.w loc_125AC-Sonic_Index	; $C
; ---------------------------------------------------------------------------

Sonic_Init:	; Routine 0
		addq.b	#2,routine(a0)		; => Sonic_Control
		move.b	#$13,y_radius(a0)	; this sets Sonic's collision height (2*pixels)
		move.b	#9,x_radius(a0)
		move.b	#$13,default_y_radius(a0)
		move.b	#9,default_x_radius(a0)
		move.l	#Map_Sonic,mappings(a0)
		move.w	#$100,priority(a0)
		move.b	#$18,width_pixels(a0)
		move.b	#$18,height_pixels(a0)
		move.b	#4,render_flags(a0)
		move.b	#0,character_id(a0)
		move.w	#$600,Max_speed-Max_speed(a4)
		move.w	#$C,Acceleration-Max_speed(a4)
		move.w	#$80,Deceleration-Max_speed(a4)
		tst.b	(Last_star_post_hit).w
		bne.s	Sonic_Init_Continued
		; only happens when not starting at a checkpoint:
		move.w	#make_art_tile(ArtTile_Player_1,0,0),art_tile(a0)
		move.b	#$C,top_solid_bit(a0)
		move.b	#$D,lrb_solid_bit(a0)
		cmpi.b	#2,(Special_bonus_entry_flag).w
		beq.s	Sonic_Init_Continued
		; only happens when not starting at a Special Stage ring:
		move.w	x_pos(a0),(Saved_X_pos).w
		move.w	y_pos(a0),(Saved_Y_pos).w
		move.w	art_tile(a0),(Saved_art_tile).w
		move.w	top_solid_bit(a0),(Saved_solid_bits).w

Sonic_Init_Continued:
		move.b	#0,flips_remaining(a0)
		move.b	#4,flip_speed(a0)
		move.b	#0,(Super_Sonic_Knux_flag).w
		move.b	#30,air_left(a0)
		subi.w	#$20,x_pos(a0)
		addi.w	#4,y_pos(a0)
		bsr.w	Reset_Player_Position_Array
		addi.w	#$20,x_pos(a0)
		subi.w	#4,y_pos(a0)
		rts

; ---------------------------------------------------------------------------
; Normal state for Sonic
; ---------------------------------------------------------------------------

Sonic_Control:	; Routine 2
		tst.w	(Debug_mode_flag).w		; is debug cheat enabled?
		beq.s	loc_10BF0			; if not, branch
		bclr	#button_A,(Ctrl_1_pressed).w	; is button A pressed?
		beq.s	loc_10BCE			; if not, branch
		eori.b	#1,(Reverse_gravity_flag).w	; toggle reverse gravity

loc_10BCE:
		btst	#button_B,(Ctrl_1_pressed).w	; is button B pressed?
		beq.s	loc_10BF0			; if not, branch
		move.w	#1,(Debug_placement_mode).w	; change Sonic into a ring/item
		clr.b	(Ctrl_1_locked).w		; unlock control
		btst	#button_C,(Ctrl_1_held).w	; was button C held before pressing B?
		beq.s	locret_10BEE			; if not, branch
		move.w	#2,(Debug_placement_mode).w	; enter animation cycle mode

locret_10BEE:
		rts
; ---------------------------------------------------------------------------

loc_10BF0:
		tst.b	(Ctrl_1_locked).w		; are controls locked?
		bne.s	loc_10BFC			; if yes, branch
		move.w	(Ctrl_1).w,(Ctrl_1_logical).w	; copy new held buttons, to enable joypad control

loc_10BFC:
		btst	#0,object_control(a0)	; is Sonic interacting with another object that holds him in place or controls his movement somehow?
		beq.s	loc_10C0C		; if yes, branch to skip Sonic's control
		move.b	#0,double_jump_flag(a0)	; enable double jump
		bra.s	loc_10C26
; ---------------------------------------------------------------------------

loc_10C0C:
		movem.l	a4-a6,-(sp)
		moveq	#0,d0
		move.b	status(a0),d0
		andi.w	#6,d0
		move.w	Sonic_Modes(pc,d0.w),d1
		jsr	Sonic_Modes(pc,d1.w)	; run Sonic's movement control code
		movem.l	(sp)+,a4-a6

loc_10C26:
		cmpi.w	#-$100,(Camera_min_Y_pos).w	; is vertical wrapping enabled?
		bne.s	loc_10C36			; if not, branch
		move.w	(Screen_Y_wrap_value).w,d0
		and.w	d0,y_pos(a0)			; perform wrapping of Sonic's y position

loc_10C36:
		bsr.s	Sonic_Display
		bsr.w	SonicKnux_SuperHyper
		bsr.w	Sonic_RecordPos
		bsr.w	Sonic_Water
		move.b	(Primary_Angle).w,next_tilt(a0)
		move.b	(Secondary_Angle).w,tilt(a0)
		tst.b	(WindTunnel_flag).w
		beq.s	loc_10C62
		tst.b	anim(a0)
		bne.s	loc_10C62
		move.b	prev_anim(a0),anim(a0)

loc_10C62:
		btst	#1,object_control(a0)
		bne.s	loc_10C7E
		bsr.w	Animate_Sonic
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_10C7A
		eori.b	#2,render_flags(a0)

loc_10C7A:
		bsr.w	Sonic_Load_PLC

loc_10C7E:
		move.b	object_control(a0),d0
		andi.b	#$A0,d0
		bne.s	locret_10C8E
		jsr	(TouchResponse).l

locret_10C8E:
		rts
; ---------------------------------------------------------------------------
; secondary states under state Sonic_Control
Sonic_Modes:
		dc.w Sonic_MdNormal-Sonic_Modes
		dc.w Sonic_MdAir-Sonic_Modes
		dc.w Sonic_MdRoll-Sonic_Modes
		dc.w Sonic_MdJump-Sonic_Modes

; =============== S U B R O U T I N E =======================================


Sonic_Display:
		move.b	invulnerability_timer(a0),d0
		beq.s	loc_10CA6
		subq.b	#1,invulnerability_timer(a0)
		lsr.b	#3,d0
		bcc.s	Sonic_ChkInvin

loc_10CA6:
		jsr	(Draw_Sprite).l

Sonic_ChkInvin:	; Checks if invincibility has expired and disables it if it has.
		btst	#Status_Invincible,status_secondary(a0)
		beq.s	Sonic_ChkShoes
		tst.b	invincibility_timer(a0)
		beq.s	Sonic_ChkShoes	; If there wasn't any time left, that means we're in Super/Hyper mode
		move.b	(Level_frame_counter+1).w,d0
		andi.b	#7,d0
		bne.s	Sonic_ChkShoes
		subq.b	#1,invincibility_timer(a0)	; reduce invincibility_timer only on every 8th frame
		bne.s	Sonic_ChkShoes			; if time is still left, branch
		tst.b	(Boss_flag).w		; Don't change music if in a boss fight
		bne.s	Sonic_RmvInvin
		cmpi.b	#12,air_left(a0)	; Don't change music if drowning
		blo.s	Sonic_RmvInvin
		move.w	(Current_music).w,d0
		jsr	(Play_Music).l		; stop playing invincibility theme and resume normal level music

Sonic_RmvInvin:
		bclr	#Status_Invincible,status_secondary(a0)

Sonic_ChkShoes:	; Checks if Speed Shoes have expired and disables them if they have.
		btst	#Status_SpeedShoes,status_secondary(a0)	; does Sonic have speed shoes?
		beq.s	Sonic_ExitChk				; if so, branch
		tst.b	speed_shoes_timer(a0)
		beq.s	Sonic_ExitChk
		move.b	(Level_frame_counter+1).w,d0
		andi.b	#7,d0
		bne.s	Sonic_ExitChk
		subq.b	#1,speed_shoes_timer(a0)	; reduce speed_shoes_timer only on every 8th frame
		bne.s	Sonic_ExitChk
		tst.w	(Competition_mode).w		; is this Competition mode?
		bne.s	Sonic_ChkShoesCompetition	; if so, branch
		move.w	#$600,Max_speed-Max_speed(a4)		; set Max_speed
		move.w	#$C,Acceleration-Max_speed(a4)		; set Acceleration
		move.w	#$80,Deceleration-Max_speed(a4)		; set Deceleration
		tst.b	(Super_Sonic_Knux_flag).w
		beq.s	loc_10D32	; if Super/Hyper, set different values
		move.w	#$A00,Max_speed-Max_speed(a4)		; set Max_speed
		move.w	#$30,Acceleration-Max_speed(a4)		; set Acceleration
		move.w	#$100,Deceleration-Max_speed(a4)	; set Deceleration

loc_10D32:
		bclr	#Status_SpeedShoes,status_secondary(a0)
		moveq	#0,d0		; Slow down tempo
		jmp	(Change_Music_Tempo).l
; ---------------------------------------------------------------------------

Sonic_ExitChk:
		rts
; ---------------------------------------------------------------------------

Sonic_ChkShoesCompetition:
		lea	(Character_Speeds).l,a1
		moveq	#0,d0
		move.b	character_id(a0),d0
		lsl.w	#3,d0
		lea	(a1,d0.w),a1
		move.w	(a1)+,Max_speed-Max_speed(a4)
		move.w	(a1)+,Acceleration-Max_speed(a4)
		move.w	(a1)+,Deceleration-Max_speed(a4)
		bclr	#Status_SpeedShoes,status_secondary(a0)
		rts
; End of function Sonic_Display

; ---------------------------------------------------------------------------
; Subroutine to record Sonic's previous positions for invincibility stars
; and input/status flags for Tails' AI to follow
; ---------------------------------------------------------------------------

; =============== S U B R O U T I N E =======================================


Sonic_RecordPos:
		tst.w	(Competition_mode).w		; are we in Competition mode?
		bne.s	Sonic_RecordPosCompetition	; if so, branch
		cmpa.w	#Player_1,a0			; is Sonic the sidekick?
		bne.s	locret_10D9E			; if so, branch
		move.w	(Pos_table_index).w,d0
		lea	(Pos_table).w,a1
		lea	(a1,d0.w),a1
		move.w	x_pos(a0),(a1)+			; write location to pos_table
		move.w	y_pos(a0),(a1)+
		addq.b	#4,(Pos_table_index+1).w	; increment index as the post-increments did a1
		lea	(Pos_table_P2).w,a1
		lea	(a1,d0.w),a1
		move.w	(Ctrl_1_logical).w,(a1)+
		move.b	status(a0),(a1)+
		move.b	art_tile(a0),(a1)+

locret_10D9E:
		rts
; ---------------------------------------------------------------------------

Sonic_RecordPosCompetition:
		cmpa.w	#Player_1,a0			; is object player 1?
		bne.s	Sonic_RecordPosCompetitionP2	; if not, branch
		move.w	(Pos_table_index).w,d0
		lea	(Pos_table).w,a1
		lea	(a1,d0.w),a1
		move.w	x_pos(a0),(a1)+			; write location to pos_table
		move.w	y_pos(a0),(a1)+
		addq.b	#4,(Pos_table_index+1).w	; increment index as the post-increments did a1
		rts
; ---------------------------------------------------------------------------

Sonic_RecordPosCompetitionP2:
		move.w	(Pos_table_index_P2).w,d0
		lea	(Pos_table_P2).w,a1
		lea	(a1,d0.w),a1
		move.w	x_pos(a0),(a1)+			; write location to pos_table
		move.w	y_pos(a0),(a1)+
		addq.b	#4,(Pos_table_index_P2+1).w	; increment index as the post-increments did a1
		rts
; End of function Sonic_RecordPos


; =============== S U B R O U T I N E =======================================


Reset_Player_Position_Array:
		cmpa.w	#Player_1,a0			; is object player 1?
		bne.s	Reset_Player_Position_ArrayP2	; if not, branch
		lea	(Pos_table).w,a1
		lea	(Pos_table_P2).w,a2
		move.w	#bytesToLcnt(Pos_table_end-Pos_table),d0

.loop:
		move.w	x_pos(a0),(a1)+			; write location to pos_table
		move.w	y_pos(a0),(a1)+
		move.l	#0,(a2)+
		dbf	d0,.loop
		move.w	#0,(Pos_table_index).w

Reset_Player_Position_ArrayP2:
		tst.w	(Competition_mode).w	; are we in Competition mode?
		beq.s	.return		; if not, branch
		lea	(Pos_table_P2).w,a1
		move.w	#bytesToLcnt(Pos_table_P2_end-Pos_table_P2),d0

.loop:
		move.w	x_pos(a0),(a1)+
		move.w	y_pos(a0),(a1)+
		dbf	d0,.loop
		move.w	#0,(Pos_table_index_P2).w

.return:
		rts
; End of function Reset_Player_Position_Array

; ---------------------------------------------------------------------------
; Subroutine for Sonic when he's underwater
; ---------------------------------------------------------------------------

; =============== S U B R O U T I N E =======================================


Sonic_Water:
		tst.b	(Water_flag).w	; does level have water?
		bne.s	Sonic_InWater	; if yes, branch

locret_10E2C:
		rts
; ---------------------------------------------------------------------------

Sonic_InWater:
		move.w	(Water_level).w,d0
		cmp.w	y_pos(a0),d0	; is Sonic above the water?
		bge.s	Sonic_OutWater	; if yes, branch

		bset	#Status_Underwater,status(a0)	; set underwater flag
		bne.s	locret_10E2C	; if already underwater, branch

		addq.b	#1,(Water_entered_counter).w
		movea.l	a0,a1
		bsr.w	Player_ResetAirTimer
		move.l	#Obj_AirCountdown,(Breathing_bubbles).w	; load Sonic's breathing bubbles
		move.b	#$81,(Breathing_bubbles+subtype).w
		move.l	a0,(Breathing_bubbles+objoff_40).w
		move.w	#$300,Max_speed-Max_speed(a4)
		move.w	#6,Acceleration-Max_speed(a4)
		move.w	#$40,Deceleration-Max_speed(a4)
		tst.b	(Super_Sonic_Knux_flag).w
		beq.s	loc_10E82		; if Super/Hyper, set different values
		move.w	#$500,Max_speed-Max_speed(a4)
		move.w	#$18,Acceleration-Max_speed(a4)
		move.w	#$80,Deceleration-Max_speed(a4)

loc_10E82:
		tst.b	object_control(a0)
		bne.s	locret_10E2C
		asr	x_vel(a0)
		asr	y_vel(a0)		; memory operands can only be shifted one bit at a time
		asr	y_vel(a0)
		beq.s	locret_10E2C
		move.w	#1<<8,anim(a6)		; splash animation, write 1 to anim and clear prev_anim
		move.w	#sfx_Splash,d0
		jmp	(Play_SFX).l
; ---------------------------------------------------------------------------

Sonic_OutWater:
		bclr	#Status_Underwater,status(a0)	; unset underwater flag
		beq.w	locret_10E2C			; if already above water, branch
		addq.b	#1,(Water_entered_counter).w

		movea.l	a0,a1
		bsr.w	Player_ResetAirTimer
		move.w	#$600,Max_speed-Max_speed(a4)
		move.w	#$C,Acceleration-Max_speed(a4)
		move.w	#$80,Deceleration-Max_speed(a4)
		tst.b	(Super_Sonic_Knux_flag).w
		beq.s	loc_10EE0	; if Super/Hyper, set different values
		move.w	#$A00,Max_speed-Max_speed(a4)
		move.w	#$30,Acceleration-Max_speed(a4)
		move.w	#$100,Deceleration-Max_speed(a4)

loc_10EE0:
		cmpi.b	#4,routine(a0)	; is Sonic falling back from getting hurt?
		beq.s	loc_10EFC	; if yes, branch
		tst.b	object_control(a0)
		bne.s	loc_10EFC
		move.w	y_vel(a0),d0
		cmpi.w	#-$400,d0
		blt.s	loc_10EFC
		asl	y_vel(a0)

loc_10EFC:
		cmpi.b	#$1C,anim(a0)	; is Sonic in his 'blank' animation?
		beq.w	locret_10E2C	; if so, branch
		tst.w	y_vel(a0)
		beq.w	locret_10E2C
		move.w	#1<<8,anim(a6)	; splash animation, write 1 to anim and clear prev_anim
		cmpi.w	#-$1000,y_vel(a0)
		bgt.s	loc_10F22
		move.w	#-$1000,y_vel(a0)	; limit upward y velocity exiting the water

loc_10F22:
		move.w	#sfx_Splash,d0
		jmp	(Play_SFX).l
; End of function Sonic_Water

; ---------------------------------------------------------------------------
; Start of subroutine Obj01_MdNormal
; Called if Sonic is neither airborne nor rolling this frame
; ---------------------------------------------------------------------------

Sonic_MdNormal:
		bsr.w	SonicKnux_Spindash
		bsr.w	Sonic_Jump
		bsr.w	Player_SlopeResist
		bsr.w	Sonic_Move
		bsr.w	SonicKnux_Roll
		bsr.w	Player_LevelBound
		jsr	(MoveSprite_TestGravity2).l
		bsr.w	Call_Player_AnglePos
		bsr.w	Player_SlopeRepel
		tst.b	(Background_collision_flag).w
		beq.s	locret_10F82
		bsr.w	sub_F846
		tst.w	d1
		bmi.w	Kill_Character
		movem.l	a4-a6,-(sp)
		bsr.w	CheckLeftWallDist
		tst.w	d1
		bpl.s	loc_10F72
		sub.w	d1,x_pos(a0)

loc_10F72:
		bsr.w	CheckRightWallDist
		tst.w	d1
		bpl.s	loc_10F7E
		add.w	d1,x_pos(a0)

loc_10F7E:
		movem.l	(sp)+,a4-a6

locret_10F82:
		rts

; =============== S U B R O U T I N E =======================================


Call_Player_AnglePos:
		tst.b	(Reverse_gravity_flag).w
		beq.w	Player_AnglePos
		move.b	angle(a0),d0
		addi.b	#$40,d0
		neg.b	d0
		subi.b	#$40,d0
		move.b	d0,angle(a0)
		bsr.w	Player_AnglePos
		move.b	angle(a0),d0
		addi.b	#$40,d0
		neg.b	d0
		subi.b	#$40,d0
		move.b	d0,angle(a0)
		rts
; End of function Call_Player_AnglePos

; ---------------------------------------------------------------------------
; Start of subroutine Sonic_MdAir
; Called if Sonic is airborne, but not in a ball (thus, probably not jumping)

Sonic_MdAir:
		bsr.w	Sonic_JumpHeight
		bsr.w	Sonic_ChgJumpDir
		bsr.w	Player_LevelBound
		jsr	(MoveSprite_TestGravity).l
		btst	#Status_Underwater,status(a0)	; is Sonic underwater?
		beq.s	loc_10FD6			; if not, branch
		subi.w	#$28,y_vel(a0)			; reduce gravity by $28 ($38-$28=$10)

loc_10FD6:
		bsr.w	Player_JumpAngle
		bsr.w	SonicKnux_DoLevelCollision
		rts
; ---------------------------------------------------------------------------
; Start of subroutine Sonic_MdRoll
; Called if Sonic is in a ball, but not airborne (thus, probably rolling)

Sonic_MdRoll:
		tst.b	spin_dash_flag(a0)
		bne.s	loc_10FEA
		bsr.w	Sonic_Jump

loc_10FEA:
		bsr.w	Player_RollRepel
		bsr.w	Sonic_RollSpeed
		bsr.w	Player_LevelBound
		jsr	(MoveSprite_TestGravity2).l
		bsr.w	Call_Player_AnglePos
		bsr.w	Player_SlopeRepel
		tst.b	(Background_collision_flag).w
		beq.s	locret_11034
		bsr.w	sub_F846
		tst.w	d1
		bmi.w	Kill_Character
		movem.l	a4-a6,-(sp)
		bsr.w	CheckLeftWallDist
		tst.w	d1
		bpl.s	loc_11024
		sub.w	d1,x_pos(a0)

loc_11024:
		bsr.w	CheckRightWallDist
		tst.w	d1
		bpl.s	loc_11030
		add.w	d1,x_pos(a0)

loc_11030:
		movem.l	(sp)+,a4-a6

locret_11034:
		rts
; ---------------------------------------------------------------------------
; Start of subroutine Sonic_MdJump
; Called if Sonic is in a ball and airborne (he could be jumping but not necessarily)
; Notes: This is identical to Sonic_MdAir, at least at this outer level.
;        Why they gave it a separate copy of the code, I don't know.

Sonic_MdJump:
		bsr.w	Sonic_JumpHeight
		bsr.w	Sonic_ChgJumpDir
		bsr.w	Player_LevelBound
		jsr	(MoveSprite_TestGravity).l
		btst	#Status_Underwater,status(a0)	; is Sonic underwater?
		beq.s	loc_11056			; if not, branch
		subi.w	#$28,y_vel(a0)			; reduce gravity by $28 ($38-$28=$10)

loc_11056:
		bsr.w	Player_JumpAngle
		bsr.w	SonicKnux_DoLevelCollision
		rts

; ---------------------------------------------------------------------------
; Subroutine to make Sonic walk/run
; ---------------------------------------------------------------------------

; =============== S U B R O U T I N E =======================================


Sonic_Move:
		move.w	Max_speed-Max_speed(a4),d6	; set Max_speed
		move.w	Acceleration-Max_speed(a4),d5	; set Acceleration
		move.w	Deceleration-Max_speed(a4),d4	; set Deceleration
		tst.b	status_secondary(a0)	; is bit 7 set? (Infinite inertia)
		bmi.w	loc_11332		; if so, branch
		tst.w	move_lock(a0)
		bne.w	loc_112EA
		btst	#button_left,(Ctrl_1_held_logical).w	; is left being pressed?
		beq.s	Sonic_NotLeft			; if not, branch
		bsr.w	sub_113F6

Sonic_NotLeft:
		btst	#button_right,(Ctrl_1_held_logical).w	; is right being pressed?
		beq.s	Sonic_NotRight				; if not, branch
		bsr.w	sub_11482

Sonic_NotRight:
		move.b	angle(a0),d0
		addi.b	#$20,d0
		andi.b	#$C0,d0		; is Sonic on a slope?
		bne.w	loc_112EA	; if yes, branch
		tst.w	ground_vel(a0)	; is Sonic moving?
		bne.w	loc_112EA	; if yes, branch
		bclr	#Status_Push,status(a0)
		move.b	#5,anim(a0)	; use standing animation
		btst	#Status_OnObj,status(a0)
		beq.w	Sonic_Balance
		movea.w	interact(a0),a1	; load interacting object's RAM space
		tst.b	status(a1)	; is status bit 7 set? (unused?)
		bmi.w	loc_11276	; if so, branch

		; Calculations to determine where on the object Sonic is, and make him balance accordingly
		moveq	#0,d1			; Clear d1
		move.b	width_pixels(a1),d1	; Load interacting object's width into d1
		move.w	d1,d2			; Move to d2 for separate calculations
		add.w	d2,d2			; Double object width, converting it to X pos' units of measurement
		subq.w	#2,d2			; Subtract 2: This is the margin for 'on edge'
		add.w	x_pos(a0),d1		; Add Sonic's X position to object width
		sub.w	x_pos(a1),d1		; Subtract object's X position from width+Sonic's X pos, giving you Sonic's distance from left edge of object
		tst.b	(Super_Sonic_Knux_flag).w	; is Sonic Super/Hyper?
		bne.w	SuperSonic_Balance		; if so, branch
		cmpi.w	#2,d1		; is Sonic within two units of object's left edge?
		blt.s	Sonic_BalanceOnObjLeft	; if so, branch
		cmp.w	d2,d1
		bge.s	Sonic_BalanceOnObjRight	; if Sonic is within two units of object's right edge, branch (Realistically, it checks this, and BEYOND the right edge of the object)
		bra.w	loc_11276	; if Sonic is more than 2 units from both edges, branch
; ---------------------------------------------------------------------------

SuperSonic_Balance:
		cmpi.w	#2,d1		; is Sonic within two units of object's left edge?
		blt.w	loc_11268	; if so, branch
		cmp.w	d2,d1
		bge.w	loc_11258	; if Sonic is within two units of object's right edge, branch (Realistically, it checks this, and BEYOND the right edge of the object)
		bra.w	loc_11276	; if Sonic is more than 2 units from both edges, branch
; ---------------------------------------------------------------------------
; balancing checks for when you're on the right edge of an object

Sonic_BalanceOnObjRight:
		btst	#Status_Facing,status(a0)	; is Sonic facing right?
		bne.s	loc_11128			; if so, branch
		move.b	#6,anim(a0)	; Balance animation 1
		addq.w	#6,d2		; extend balance range
		cmp.w	d2,d1		; is Sonic within (two units before and) four units past the right edge?
		blt.w	loc_112EA	; if so, branch
		move.b	#$C,anim(a0)	; if REALLY close to the edge, use different animation (Balance animation 2)
		bra.w	loc_112EA

loc_11128:
		; Somewhat dummied out/redundant code from Sonic 2
		; Originally, Sonic displayed different animations for each direction faced
		; But now, Sonic uses only the one set of animations no matter what, making the check pointless, and the code redundant
		bclr	#Status_Facing,status(a0)
		move.b	#6,anim(a0)	; Balance animation 1
		addq.w	#6,d2		; extend balance range
		cmp.w	d2,d1		; is Sonic within (two units before and) four units past the right edge?
		blt.w	loc_112EA	; if so, branch
		move.b	#$C,anim(a0)	; if REALLY close to the edge, use different animation (Balance animation 2)
		bra.w	loc_112EA
; ---------------------------------------------------------------------------

Sonic_BalanceOnObjLeft:
		btst	#Status_Facing,status(a0)	; is Sonic facing right?
		beq.s	loc_11166
		move.b	#6,anim(a0)	; Balance animation 1
		cmpi.w	#-4,d1		; is Sonic within (two units before and) four units past the left edge?
		bge.w	loc_112EA	; if so branch (instruction signed to match)
		move.b	#$C,anim(a0)	; if REALLY close to the edge, use different animation (Balance animation 2)
		bra.w	loc_112EA

loc_11166:
		; Somewhat dummied out/redundant code from Sonic 2
		; Originally, Sonic displayed different animations for each direction faced
		; But now, Sonic uses only the one set of animations no matter what, making the check pointless, and the code redundant
		bset	#Status_Facing,status(a0)	; is Sonic facing right?
		move.b	#6,anim(a0)	; Balance animation 1
		cmpi.w	#-4,d1		; is Sonic within (two units before and) four units past the left edge?
		bge.w	loc_112EA	; if so branch (instruction signed to match)
		move.b	#$C,anim(a0)	; if REALLY close to the edge, use different animation (Balance animation 2)
		bra.w	loc_112EA
; ---------------------------------------------------------------------------
; balancing checks for when you're on the edge of part of the level

Sonic_Balance:
		move.w	x_pos(a0),d3
		bsr.w	ChooseChkFloorEdge
		cmpi.w	#$C,d1
		blt.w	loc_11276
		tst.b	(Super_Sonic_Knux_flag).w	; is Sonic Super/Hyper?
		bne.w	loc_11250			; if so, branch
		cmpi.b	#3,next_tilt(a0)
		bne.s	loc_111F6
		btst	#Status_Facing,status(a0)
		bne.s	loc_111CE
		move.b	#6,anim(a0)
		move.w	x_pos(a0),d3
		subq.w	#6,d3
		bsr.w	ChooseChkFloorEdge
		cmpi.w	#$C,d1
		blt.w	loc_112EA
		move.b	#$C,anim(a0)
		bra.w	loc_112EA
		; on right edge but facing left:

loc_111CE:
		; Somewhat dummied out/redundant code from Sonic 2
		; Originally, Sonic displayed different animations for each direction faced
		; But now, Sonic uses only the one set of animations no matter what, making the check pointless, and the code redundant
		bclr	#Status_Facing,status(a0)
		move.b	#6,anim(a0)
		move.w	x_pos(a0),d3
		subq.w	#6,d3
		bsr.w	ChooseChkFloorEdge
		cmpi.w	#$C,d1
		blt.w	loc_112EA
		move.b	#$C,anim(a0)
		bra.w	loc_112EA
; ---------------------------------------------------------------------------

loc_111F6:
		cmpi.b	#3,tilt(a0)
		bne.s	loc_11276
		btst	#Status_Facing,status(a0)
		beq.s	loc_11228
		move.b	#6,anim(a0)
		move.w	x_pos(a0),d3
		addq.w	#6,d3
		bsr.w	ChooseChkFloorEdge
		cmpi.w	#$C,d1
		blt.w	loc_112EA
		move.b	#$C,anim(a0)
		bra.w	loc_112EA
; ---------------------------------------------------------------------------

loc_11228:
		bset	#Status_Facing,status(a0)
		move.b	#6,anim(a0)
		move.w	x_pos(a0),d3
		addq.w	#6,d3
		bsr.w	ChooseChkFloorEdge
		cmpi.w	#$C,d1
		blt.w	loc_112EA
		move.b	#$C,anim(a0)
		bra.w	loc_112EA
; ---------------------------------------------------------------------------

loc_11250:
		cmpi.b	#3,next_tilt(a0)
		bne.s	loc_11260

loc_11258:
		bclr	#Status_Facing,status(a0)
		bra.s	loc_1126E
; ---------------------------------------------------------------------------

loc_11260:
		cmpi.b	#3,tilt(a0)
		bne.s	loc_11276

loc_11268:
		bset	#Status_Facing,status(a0)

loc_1126E:
		move.b	#6,anim(a0)
		bra.s	loc_112EA
; ---------------------------------------------------------------------------

loc_11276:
		btst	#button_down,(Ctrl_1_logical).w
		beq.s	loc_112B0
		move.b	#8,anim(a0)
		addq.b	#1,scroll_delay_counter(a0)
		cmpi.b	#120,scroll_delay_counter(a0)
		blo.s	loc_112F0
		move.b	#120,scroll_delay_counter(a0)
		tst.b	(Reverse_gravity_flag).w
		bne.s	loc_112A6
		cmpi.w	#8,(a5)
		beq.s	loc_112FC
		subq.w	#2,(a5)
		bra.s	loc_112FC
; ---------------------------------------------------------------------------

loc_112A6:
		cmpi.w	#$D8,(a5)
		beq.s	loc_112FC
		addq.w	#2,(a5)
		bra.s	loc_112FC
; ---------------------------------------------------------------------------

loc_112B0:
		btst	#button_up,(Ctrl_1_held_logical).w
		beq.s	loc_112EA
		move.b	#7,anim(a0)
		addq.b	#1,scroll_delay_counter(a0)
		cmpi.b	#120,scroll_delay_counter(a0)
		blo.s	loc_112F0
		move.b	#120,scroll_delay_counter(a0)
		tst.b	(Reverse_gravity_flag).w
		bne.s	loc_112E0
		cmpi.w	#$C8,(a5)
		beq.s	loc_112FC
		addq.w	#2,(a5)
		bra.s	loc_112FC
; ---------------------------------------------------------------------------

loc_112E0:
		cmpi.w	#$18,(a5)
		beq.s	loc_112FC
		subq.w	#2,(a5)
		bra.s	loc_112FC
; ---------------------------------------------------------------------------

loc_112EA:
		move.b	#0,scroll_delay_counter(a0)

loc_112F0:
		cmpi.w	#$60,(a5)
		beq.s	loc_112FC
		bcc.s	loc_112FA
		addq.w	#4,(a5)

loc_112FA:
		subq.w	#2,(a5)

loc_112FC:
		tst.b	(Super_Sonic_Knux_flag).w
		beq.s	loc_11306
		move.w	#$C,d5

loc_11306:
		move.b	(Ctrl_1_held_logical).w,d0
		andi.b	#button_left_mask|button_right_mask,d0
		bne.s	loc_11332
		move.w	ground_vel(a0),d0
		beq.s	loc_11332
		bmi.s	loc_11326
		sub.w	d5,d0
		bcc.s	loc_11320
		move.w	#0,d0

loc_11320:
		move.w	d0,ground_vel(a0)
		bra.s	loc_11332
; ---------------------------------------------------------------------------

loc_11326:
		add.w	d5,d0
		bcc.s	loc_1132E
		move.w	#0,d0

loc_1132E:
		move.w	d0,ground_vel(a0)

loc_11332:
		move.b	angle(a0),d0
		jsr	(GetSineCosine).l
		muls.w	ground_vel(a0),d1
		asr.l	#8,d1
		move.w	d1,x_vel(a0)
		muls.w	ground_vel(a0),d0
		asr.l	#8,d0
		move.w	d0,y_vel(a0)

loc_11350:
		btst	#6,object_control(a0)
		bne.w	locret_113F4
		move.b	angle(a0),d0
		andi.b	#$3F,d0
		beq.s	loc_11370
		move.b	angle(a0),d0
		addi.b	#$40,d0
		bmi.w	locret_113F4

loc_11370:
		move.b	#$40,d1
		tst.w	ground_vel(a0)
		beq.s	locret_113F4
		bmi.s	loc_1137E
		neg.w	d1

loc_1137E:
		move.b	angle(a0),d0
		add.b	d1,d0
		move.w	d0,-(sp)
		bsr.w	sub_F61C
		move.w	(sp)+,d0
		tst.w	d1
		bpl.s	locret_113F4
		asl.w	#8,d1
		cmpi.b	#8,(Current_zone).w
		bne.s	loc_113A0
		tst.b	d0
		bpl.s	loc_113A0
		subq.b	#1,d0

loc_113A0:
		addi.b	#$20,d0
		andi.b	#$C0,d0
		beq.s	loc_113F0
		cmpi.b	#$40,d0
		beq.s	loc_113D6
		cmpi.b	#$80,d0
		beq.s	loc_113D0
		add.w	d1,x_vel(a0)
		move.w	#0,ground_vel(a0)
		btst	#Status_Facing,status(a0)
		bne.s	locret_113CE
		bset	#Status_Push,status(a0)

locret_113CE:
		rts
; ---------------------------------------------------------------------------

loc_113D0:
		sub.w	d1,y_vel(a0)
		rts
; ---------------------------------------------------------------------------

loc_113D6:
		sub.w	d1,x_vel(a0)
		move.w	#0,ground_vel(a0)
		btst	#Status_Facing,status(a0)
		beq.s	locret_113CE
		bset	#Status_Push,status(a0)
		rts
; ---------------------------------------------------------------------------

loc_113F0:
		add.w	d1,y_vel(a0)

locret_113F4:
		rts
; End of function Sonic_Move


; =============== S U B R O U T I N E =======================================


sub_113F6:
		move.w	ground_vel(a0),d0
		beq.s	loc_113FE
		bpl.s	loc_11430

loc_113FE:
		bset	#Status_Facing,status(a0)
		bne.s	loc_11412
		bclr	#Status_Push,status(a0)
		move.b	#1,prev_anim(a0)

loc_11412:
		sub.w	d5,d0
		move.w	d6,d1
		neg.w	d1
		cmp.w	d1,d0
		bgt.s	loc_11424
		add.w	d5,d0
		cmp.w	d1,d0
		ble.s	loc_11424
		move.w	d1,d0

loc_11424:
		move.w	d0,ground_vel(a0)
		move.b	#0,anim(a0)
		rts
; ---------------------------------------------------------------------------

loc_11430:
		sub.w	d4,d0
		bcc.s	loc_11438
		move.w	#-$80,d0

loc_11438:
		move.w	d0,ground_vel(a0)
	if FixBugs
		move.b	angle(a0),d1
		addi.b	#$20,d1
		andi.b	#$C0,d1
	else
		; These three instructions partially overwrite the inertia value in
		; 'd0'! This causes the character to trigger their skidding
		; animation at different speeds depending on whether they're going
		; right or left. To fix this, make these instructions use 'd1'
		; instead.
		move.b	angle(a0),d0
		addi.b	#$20,d0
		andi.b	#$C0,d0
	endif
		bne.s	locret_11480
		cmpi.w	#$400,d0
		blt.s	locret_11480
		tst.b	flip_type(a0)
		bmi.s	locret_11480
		move.w	#sfx_Skid,d0
		jsr	(Play_SFX).l
		move.b	#$D,anim(a0)
		bclr	#Status_Facing,status(a0)
		cmpi.b	#12,air_left(a0)
		blo.s	locret_11480
		move.b	#6,routine(a6)
		move.b	#$15,mapping_frame(a6)

locret_11480:
		rts
; End of function sub_113F6


; =============== S U B R O U T I N E =======================================


sub_11482:
		move.w	ground_vel(a0),d0
		bmi.s	loc_114B6
		bclr	#Status_Facing,status(a0)
		beq.s	loc_1149C
		bclr	#Status_Push,status(a0)
		move.b	#1,prev_anim(a0)

loc_1149C:
		add.w	d5,d0
		cmp.w	d6,d0
		blt.s	loc_114AA
		sub.w	d5,d0
		cmp.w	d6,d0
		bge.s	loc_114AA
		move.w	d6,d0

loc_114AA:
		move.w	d0,ground_vel(a0)
		move.b	#0,anim(a0)
		rts
; ---------------------------------------------------------------------------

loc_114B6:
		add.w	d4,d0
		bcc.s	loc_114BE
		move.w	#$80,d0

loc_114BE:
		move.w	d0,ground_vel(a0)
	if FixBugs
		move.b	angle(a0),d1
		addi.b	#$20,d1
		andi.b	#$C0,d1
	else
		; These three instructions partially overwrite the inertia value in
		; 'd0'! This causes the character to trigger their skidding
		; animation at different speeds depending on whether they're going
		; right or left. To fix this, make these instructions use 'd1'
		; instead.
		move.b	angle(a0),d0
		addi.b	#$20,d0
		andi.b	#$C0,d0
	endif
		bne.s	locret_11506
		cmpi.w	#-$400,d0
		bgt.s	locret_11506
		tst.b	flip_type(a0)
		bmi.s	locret_11506
		move.w	#sfx_Skid,d0
		jsr	(Play_SFX).l
		move.b	#$D,anim(a0)
		bset	#Status_Facing,status(a0)
		cmpi.b	#12,air_left(a0)
		blo.s	locret_11506
		move.b	#6,routine(a6)
		move.b	#$15,mapping_frame(a6)

locret_11506:
		rts
; End of function sub_11482


; =============== S U B R O U T I N E =======================================


Sonic_RollSpeed:
		move.w	Max_speed-Max_speed(a4),d6
		asl.w	#1,d6
		move.w	Acceleration-Max_speed(a4),d5
		asr.w	#1,d5
		tst.b	(Super_Sonic_Knux_flag).w
		beq.s	loc_1151C
		move.w	#6,d5

loc_1151C:
		move.w	#$20,d4
		tst.b	spin_dash_flag(a0)
		bmi.w	loc_115C6
		tst.b	status_secondary(a0)
		bmi.w	loc_115C6
		tst.w	move_lock(a0)
		bne.s	loc_1154E
		btst	#button_left,(Ctrl_1_logical).w
		beq.s	loc_11542
		bsr.w	sub_11608

loc_11542:
		btst	#button_right,(Ctrl_1_logical).w
		beq.s	loc_1154E
		bsr.w	sub_1162C

loc_1154E:
		move.w	ground_vel(a0),d0
		beq.s	loc_11570
		bmi.s	loc_11564
		sub.w	d5,d0
		bcc.s	loc_1155E
		move.w	#0,d0

loc_1155E:
		move.w	d0,ground_vel(a0)
		bra.s	loc_11570
; ---------------------------------------------------------------------------

loc_11564:
		add.w	d5,d0
		bcc.s	loc_1156C
		move.w	#0,d0

loc_1156C:
		move.w	d0,ground_vel(a0)

loc_11570:
		move.w	ground_vel(a0),d0
		bpl.s	loc_11578
		neg.w	d0

loc_11578:
		cmpi.w	#$80,d0
		bhs.s	loc_115C6
		tst.b	spin_dash_flag(a0)
		bne.s	loc_115B4
		bclr	#Status_Roll,status(a0)
		move.b	y_radius(a0),d0
		move.b	default_y_radius(a0),y_radius(a0)
		move.b	default_x_radius(a0),x_radius(a0)
		move.b	#5,anim(a0)
		sub.b	default_y_radius(a0),d0
		ext.w	d0
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_115AE
		neg.w	d0

loc_115AE:
		add.w	d0,y_pos(a0)
		bra.s	loc_115C6
; ---------------------------------------------------------------------------

loc_115B4:
		move.w	#$400,ground_vel(a0)
		btst	#Status_Facing,status(a0)
		beq.s	loc_115C6
		neg.w	ground_vel(a0)

loc_115C6:
		cmpi.w	#$60,(a5)
		beq.s	loc_115D2
		bcc.s	loc_115D0
		addq.w	#4,(a5)

loc_115D0:
		subq.w	#2,(a5)

loc_115D2:
		move.b	angle(a0),d0
		jsr	(GetSineCosine).l
		muls.w	ground_vel(a0),d0
		asr.l	#8,d0
		move.w	d0,y_vel(a0)
		muls.w	ground_vel(a0),d1
		asr.l	#8,d1
		cmpi.w	#$1000,d1
		ble.s	loc_115F6
		move.w	#$1000,d1

loc_115F6:
		cmpi.w	#-$1000,d1
		bge.s	loc_11600
		move.w	#-$1000,d1

loc_11600:
		move.w	d1,x_vel(a0)
		bra.w	loc_11350
; End of function Sonic_RollSpeed


; =============== S U B R O U T I N E =======================================


sub_11608:
		move.w	ground_vel(a0),d0
		beq.s	loc_11610
		bpl.s	loc_1161E

loc_11610:
		bset	#Status_Facing,status(a0)
		move.b	#2,anim(a0)
		rts
; ---------------------------------------------------------------------------

loc_1161E:
		sub.w	d4,d0
		bcc.s	loc_11626
		move.w	#-$80,d0

loc_11626:
		move.w	d0,ground_vel(a0)
		rts
; End of function sub_11608


; =============== S U B R O U T I N E =======================================


sub_1162C:
		move.w	ground_vel(a0),d0
		bmi.s	loc_11640
		bclr	#Status_Facing,status(a0)
		move.b	#2,anim(a0)
		rts
; ---------------------------------------------------------------------------

loc_11640:
		add.w	d4,d0
		bcc.s	loc_11648
		move.w	#$80,d0

loc_11648:
		move.w	d0,ground_vel(a0)
		rts
; End of function sub_1162C

; ---------------------------------------------------------------------------
; Subroutine for moving Sonic left or right when he's in the air
; ---------------------------------------------------------------------------

; =============== S U B R O U T I N E =======================================


Sonic_ChgJumpDir:
		move.w	Max_speed-Max_speed(a4),d6
		move.w	Acceleration-Max_speed(a4),d5
		asl.w	#1,d5
		btst	#Status_RollJump,status(a0)		; did Sonic jump from rolling?
		bne.s	Sonic_Jump_ResetScr	; if yes, branch to skip midair control
		move.w	x_vel(a0),d0
		btst	#button_left,(Ctrl_1_held_logical).w
		beq.s	loc_11682	; if not holding left, branch

		bset	#Status_Facing,status(a0)
		sub.w	d5,d0	; add acceleration to the left
		move.w	d6,d1
		neg.w	d1
		cmp.w	d1,d0	; compare new speed with top speed
		bgt.s	loc_11682	; if new speed is less than the maximum, branch
		add.w	d5,d0		; remove this frame's acceleration change
		cmp.w	d1,d0		; compare speed with top speed
		ble.s	loc_11682	; if speed was already greater than the maximum, branch
		move.w	d1,d0

loc_11682:
		btst	#button_right,(Ctrl_1_held_logical).w
		beq.s	loc_1169E	; if not holding right, branch

		bclr	#Status_Facing,status(a0)
		add.w	d5,d0	; accelerate right in the air
		cmp.w	d6,d0	; compare new speed with top speed
		blt.s	loc_1169E	; if new speed is less than the maximum, branch
		sub.w	d5,d0		; remove this frame's acceleration change
		cmp.w	d6,d0		; compare speed with top speed
		bge.s	loc_1169E	; if speed was already greater than the maximum, branch
		move.w	d6,d0

loc_1169E:
		move.w	d0,x_vel(a0)

Sonic_Jump_ResetScr:
		cmpi.w	#$60,(a5)	; is screen in its default position?
		beq.s	Sonic_JumpPeakDecelerate	; if yes, branch
		bhs.s	loc_116AC	; depending on the sign of the difference,
		addq.w	#4,(a5)		; either add 2

loc_116AC:
		subq.w	#2,(a5)		; or subtract 2

Sonic_JumpPeakDecelerate:
		cmpi.w	#-$400,y_vel(a0)	; is Sonic moving faster than -$400 upwards?
		blo.s	locret_116DC		; if yes, return
		move.w	x_vel(a0),d0
		move.w	d0,d1
		asr.w	#5,d1		; d1 = x_velocity / 32
		beq.s	locret_116DC	; return if d1 is 0
		bmi.s	Sonic_JumpPeakDecelerateLeft	; branch if moving left

		sub.w	d1,d0	; reduce x velocity by d1
		bcc.s	loc_116CA
		move.w	#0,d0

loc_116CA:
		move.w	d0,x_vel(a0)
		rts
; ---------------------------------------------------------------------------

Sonic_JumpPeakDecelerateLeft:
		sub.w	d1,d0	; reduce x velocity by d1
		bcs.s	loc_116D8
		move.w	#0,d0

loc_116D8:
		move.w	d0,x_vel(a0)

locret_116DC:
		rts
; End of function Sonic_ChgJumpDir


; ---------------------------------------------------------------------------
; Subroutine to prevent Sonic from leaving the boundaries of a level
; ---------------------------------------------------------------------------

; =============== S U B R O U T I N E =======================================


Player_LevelBound:
		move.l	x_pos(a0),d1
		move.w	x_vel(a0),d0
		ext.l	d0
		asl.l	#8,d0
		add.l	d0,d1
		swap	d1
		move.w	(Camera_min_X_pos).w,d0
		addi.w	#$10,d0
		cmp.w	d1,d0			; has Sonic touched the left boundary?
		bhi.s	Player_Boundary_Sides	; if yes, branch
		move.w	(Camera_max_X_pos).w,d0
		addi.w	#$128,d0
		cmp.w	d1,d0
		blo.s	Player_Boundary_Sides

Player_Boundary_CheckBottom:
		tst.b	(Disable_death_plane).w
		bne.s	locret_11720
		tst.b	(Reverse_gravity_flag).w
		bne.s	loc_11722
		move.w	(Camera_max_Y_pos).w,d0
		addi.w	#$E0,d0
		cmp.w	y_pos(a0),d0		; has Sonic touched the bottom boundary?
		blt.s	Player_Boundary_Bottom	; if yes, branch

locret_11720:
		rts
; ---------------------------------------------------------------------------

loc_11722:
		move.w	(Camera_min_Y_pos).w,d0
		cmp.w	y_pos(a0),d0
		blt.s	locret_11720

Player_Boundary_Bottom:
		jmp	(Kill_Character).l
; ---------------------------------------------------------------------------

Player_Boundary_Sides:
		move.w	d0,x_pos(a0)
		move.w	#0,2+x_pos(a0)	; subpixel x
		move.w	#0,x_vel(a0)
		move.w	#0,ground_vel(a0)
		bra.s	Player_Boundary_CheckBottom
; End of function Player_LevelBound


; =============== S U B R O U T I N E =======================================


SonicKnux_Roll:
		tst.b	status_secondary(a0)
		bmi.s	locret_1177E
		move.b	(Ctrl_1_held_logical).w,d0
		andi.b	#button_left_mask|button_right_mask,d0	; is left/right being pressed?
		bne.s	locret_1177E	; if yes, branch
		btst	#button_down,(Ctrl_1_logical).w	; is down being pressed?
		beq.s	Player_ChkWalk			; if not, branch
		move.w	ground_vel(a0),d0
		bpl.s	loc_1176A
		neg.w	d0

loc_1176A:
		cmpi.w	#$100,d0		; is Sonic moving at $100 speed or faster?
		bhs.s	Player_ChkRoll		; if so, branch
		btst	#Status_OnObj,status(a0)
		bne.s	locret_1177E
		move.b	#8,anim(a0)	; enter ducking animation

locret_1177E:
		rts
; ---------------------------------------------------------------------------

Player_ChkWalk:
		cmpi.b	#8,anim(a0)	; is Sonic ducking?
		bne.s	locret_1177E
		move.b	#0,anim(a0)	; if so, enter walking animation
		rts
; ---------------------------------------------------------------------------

Player_ChkRoll:
		btst	#Status_Roll,status(a0)	; is Sonic already rolling?
		beq.s	Player_DoRoll	; if not, branch
		rts
; ---------------------------------------------------------------------------

Player_DoRoll:
		bset	#Status_Roll,status(a0)
		move.b	#$E,y_radius(a0)
		move.b	#7,x_radius(a0)
		move.b	#2,anim(a0)	; enter roll animation
		addq.w	#5,y_pos(a0)
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_117C2
		subi.w	#2*5,y_pos(a0)

loc_117C2:
		move.w	#sfx_Roll,d0
		jsr	(Play_SFX).l
		tst.w	ground_vel(a0)
		bne.s	locret_117D8
		move.w	#$200,ground_vel(a0)

locret_117D8:
		rts
; End of function SonicKnux_Roll


; ---------------------------------------------------------------------------
; Subroutine allowing Sonic to jump
; ---------------------------------------------------------------------------

; =============== S U B R O U T I N E =======================================


Sonic_Jump:
		move.b	(Ctrl_1_pressed_logical).w,d0
		andi.b	#button_A_mask|button_B_mask|button_C_mask,d0	; is A, B or C pressed?
		beq.w	locret_118B2	; if not, return
		moveq	#0,d0
		move.b	angle(a0),d0
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_117FC
		addi.b	#$40,d0
		neg.b	d0
		subi.b	#$40,d0

loc_117FC:
		addi.b	#$80,d0
		movem.l	a4-a6,-(sp)
		bsr.w	CalcRoomOverHead
		movem.l	(sp)+,a4-a6
		cmpi.w	#6,d1			; does Sonic have enough room to jump?
		blt.w	locret_118B2		; if not, branch
		move.w	#$680,d2
		tst.b	(Super_Sonic_Knux_flag).w
		beq.s	loc_11822
		move.w	#$800,d2	; set higher jump speed if super

loc_11822:
		btst	#Status_Underwater,status(a0)	; Test if underwater
		beq.s	loc_1182E
		move.w	#$380,d2	; set lower jump speed if under

loc_1182E:
		moveq	#0,d0
		move.b	angle(a0),d0
		subi.b	#$40,d0
		jsr	(GetSineCosine).l
		muls.w	d2,d1
		asr.l	#8,d1
		add.w	d1,x_vel(a0)	; make Sonic jump (in X... this adds nothing on level ground)
		muls.w	d2,d0
		asr.l	#8,d0
		add.w	d0,y_vel(a0)	; make Sonic jump (in Y)
		bset	#Status_InAir,status(a0)
		bclr	#Status_Push,status(a0)
		addq.l	#4,sp
		move.b	#1,jumping(a0)
		clr.b	stick_to_convex(a0)
		move.w	#sfx_Jump,d0
		jsr	(Play_SFX).l
		move.b	default_y_radius(a0),y_radius(a0)
		move.b	default_x_radius(a0),x_radius(a0)
		btst	#Status_Roll,status(a0)
		bne.s	Sonic_RollJump
		move.b	#$E,y_radius(a0)
		move.b	#7,x_radius(a0)
		move.b	#2,anim(a0)	; use "jumping" animation
		bset	#Status_Roll,status(a0)
		move.b	y_radius(a0),d0
		sub.b	default_y_radius(a0),d0
		ext.w	d0
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_118AE
		neg.w	d0

loc_118AE:
		sub.w	d0,y_pos(a0)

locret_118B2:
		rts
; ---------------------------------------------------------------------------

Sonic_RollJump:
		bset	#Status_RollJump,status(a0)	; set the rolling+jumping flag
		rts
; End of function Sonic_Jump


; =============== S U B R O U T I N E =======================================

Sonic_JumpHeight:
		tst.b	jumping(a0)	; is Sonic jumping?
		beq.s	Sonic_UpVelCap	; if not, branch

		move.w	#-$400,d1
		btst	#Status_Underwater,status(a0)	; is Sonic underwater?
		beq.s	loc_118D2			; if not, branch
		move.w	#-$200,d1			; Underwater-specific

loc_118D2:
		cmp.w	y_vel(a0),d1		; is y speed greater than 4? (2 if underwater)
		ble.w	Sonic_ShieldMoves	; if not, branch
		move.b	(Ctrl_1_held_logical).w,d0
		andi.b	#button_A_mask|button_B_mask|button_C_mask,d0	; are buttons A, B or C being pressed?
		bne.s	locret_118E8		; if yes, branch
		move.w	d1,y_vel(a0)		; cap jump height

locret_118E8:
		rts
; ---------------------------------------------------------------------------

Sonic_UpVelCap:
		tst.b	spin_dash_flag(a0)	; is Sonic charging his spin dash?
		bne.s	locret_118FE		; if yes, branch
		cmpi.w	#-$FC0,y_vel(a0)	; is Sonic's Y speed faster (less than) than -15.75 (-$FC0)?
		bge.s	locret_118FE		; if not, branch
		move.w	#-$FC0,y_vel(a0)	; cap upward speed

locret_118FE:
		rts
; ---------------------------------------------------------------------------

Sonic_ShieldMoves:
		tst.b	double_jump_flag(a0)		; is Sonic currently performing a double jump?
		bne.w	locret_11A14			; if yes, branch
		move.b	(Ctrl_1_pressed_logical).w,d0
		andi.b	#button_A_mask|button_B_mask|button_C_mask,d0	; are buttons A, B, or C being pressed?
		beq.w	locret_11A14			; if not, branch
		bclr	#Status_RollJump,status(a0)
		tst.b	(Super_Sonic_Knux_flag).w	; check Super-state
		beq.s	Sonic_FireShield		; if not in a super-state, branch
		bmi.w	Sonic_HyperDash			; if Hyper, branch
		move.b	#1,double_jump_flag(a0)
		rts
; ---------------------------------------------------------------------------

Sonic_FireShield:
		btst	#Status_Invincible,status_secondary(a0)	; first, does Sonic have invincibility?
		bne.w	locret_11A14				; if yes, branch
		btst	#Status_FireShield,status_secondary(a0)	; does Sonic have a Fire Shield?
		beq.s	Sonic_LightningShield			; if not, branch
		move.b	#1,(Shield+anim).w
		move.b	#1,double_jump_flag(a0)
		move.w	#$800,d0
		btst	#Status_Facing,status(a0)		; is Sonic facing left?
		beq.s	loc_11958				; if not, branch
		neg.w	d0					; reverse speed value, moving Sonic left

loc_11958:
		move.w	d0,x_vel(a0)		; apply velocity...
		move.w	d0,ground_vel(a0)	; ...both ground and air
		move.w	#0,y_vel(a0)		; kill y-velocity
		move.w	#$2000,(H_scroll_frame_offset).w
		bsr.w	Reset_Player_Position_Array
		move.w	#sfx_FireAttack,d0
		jmp	(Play_SFX).l
; ---------------------------------------------------------------------------

Sonic_LightningShield:
		btst	#Status_LtngShield,status_secondary(a0)	; does Sonic have a Lightning Shield?
		beq.s	Sonic_BubbleShield			; if not, branch
		move.b	#1,(Shield+anim).w
		move.b	#1,double_jump_flag(a0)
		move.w	#-$580,y_vel(a0)	; bounce Sonic up, creating the double jump effect
		clr.b	jumping(a0)
		move.w	#sfx_ElectricAttack,d0
		jmp	(Play_SFX).l
; ---------------------------------------------------------------------------

Sonic_BubbleShield:
		btst	#Status_BublShield,status_secondary(a0)	; does Sonic have a Bubble Shield?
		beq.s	Sonic_CheckTransform			; if not, branch
		move.b	#1,(Shield+anim).w
		move.b	#1,double_jump_flag(a0)
		move.w	#0,x_vel(a0)		; halt horizontal speed...
		move.w	#0,ground_vel(a0)	; ...both ground and air
		move.w	#$800,y_vel(a0)		; force Sonic down
		move.w	#sfx_BubbleAttack,d0
		jmp	(Play_SFX).l
; ---------------------------------------------------------------------------
; Code that transforms Sonic into Super/Hyper Sonic
; if he has enough rings and emeralds
; ---------------------------------------------------------------------------

Sonic_CheckTransform:
		cmpi.b	#7,(Super_emerald_count).w	; does Sonic have all 7 Super Emeralds?
		bhs.s	loc_119E8			; if yes, branch
		cmpi.b	#7,(Chaos_emerald_count).w	; does Sonic have all 7 Chaos Emeralds?
		blo.s	Sonic_InstaShield		; if not, branch
		tst.b	(Emeralds_converted_flag).w
		bne.s	Sonic_InstaShield

loc_119E8:
		cmpi.w	#50,(Ring_count).w	; does Sonic have at least 50 rings?
		blo.s	Sonic_InstaShield	; if not, perform Insta-Shield
		tst.b	(Update_HUD_timer).w
		bne.s	Sonic_Transform

Sonic_InstaShield:
		btst	#Status_Shield,status_secondary(a0)	; does Sonic have an S2 shield? (the elementals were already filtered out at this point)
		bne.s	locret_11A14				; if yes, branch
		move.b	#1,(Shield+anim).w
		move.b	#1,double_jump_flag(a0)
		move.w	#sfx_InstaAttack,d0
		jmp	(Play_SFX).l
; ---------------------------------------------------------------------------

locret_11A14:
		rts
; ---------------------------------------------------------------------------

Sonic_Transform:
		move.b	#1,(Super_palette_status).w	; set Super/Hyper palette status to 'fading'
		move.b	#$F,(Palette_timer).w
		move.w	#60,(Super_frame_count).w
		move.l	#Map_SuperSonic,mappings(a0)
		move.b	#$81,object_control(a0)
		move.b	#$1F,anim(a0)				; enter 'transformation' animation
		cmpi.b	#7,(Super_emerald_count).w		; does Sonic have all 7 Super Emeralds?
		blo.s	.super					; if not, turn Super

		move.b	#-1,(Super_Sonic_Knux_flag).w		; set flag to Hyper Sonic
		move.l	#Obj_HyperSonic_Stars,(Invincibility_stars).w	; load Hyper Stars object
		move.l	#Obj_HyperSonicKnux_Trail,(Super_stars).w	; load After-Images object
		bra.s	.continued
; ---------------------------------------------------------------------------

	.super:
		move.b	#1,(Super_Sonic_Knux_flag).w		; set flag to Super Sonic
		move.l	#Obj_SuperSonicKnux_Stars,(Super_stars).w	; load Super Stars object

	.continued:
		move.w	#$A00,Max_speed-Max_speed(a4)
		move.w	#$30,Acceleration-Max_speed(a4)
		move.w	#$100,Deceleration-Max_speed(a4)
		move.b	#0,invincibility_timer(a0)
		bset	#Status_Invincible,status_secondary(a0)
		moveq	#signextendB(sfx_SuperTransform),d0
		jsr	(Play_SFX).l
		moveq	#signextendB(mus_Invincibility),d0		; play invincibility theme
		jmp	(Play_Music).l
; ---------------------------------------------------------------------------

Sonic_HyperDash:
		bsr.w	HyperAttackTouchResponse
		move.w	#$2000,(H_scroll_frame_offset).w
		bsr.w	Reset_Player_Position_Array
		move.b	#1,double_jump_flag(a0)
		move.b	#1,(Invincibility_stars+anim).w	; This causes the screen flash, and sparks to come out of Sonic
		moveq	#signextendB(sfx_Dash),d0
		jsr	(Play_SFX).l
		move.b	(Ctrl_1_logical).w,d0
		andi.w	#button_up_mask|button_down_mask|button_left_mask|button_right_mask,d0	; Get D-pad input
		beq.s	.noInput
		; Any values totaling $B or above are produced by holding
		; both opposing directions on the D-pad, which is invalid
		cmpi.b	#$B,d0
		bhs.s	.noInput
		lsl.w	#2,d0
		lea	Sonic_HyperDash_Velocities-4(pc,d0.w),a1
		move.w	(a1)+,d0
		move.w	d0,x_vel(a0)
		move.w	d0,ground_vel(a0)
		move.w	(a1)+,d0
		move.w	d0,y_vel(a0)
		rts
; ---------------------------------------------------------------------------

	.noInput:
		; If there's no directional input, we just dash forward
		move.w	#$800,d0	; Go right...
		btst	#Status_Facing,status(a0)	; ...unless Sonic is facing left...
		beq.s	.applySpeeds
		neg.w	d0		; ...in which case, go left

	.applySpeeds:
		move.w	d0,x_vel(a0)
		move.w	d0,ground_vel(a0)
		move.w	#0,y_vel(a0)
		rts
; End of function Sonic_JumpHeight

; ---------------------------------------------------------------------------
Sonic_HyperDash_Velocities:
		dc.w      0, -$800	; up
		dc.w      0,  $800	; down
		dc.w      0,     0	; up + down (shouldn't happen)
		dc.w  -$800,     0	; left
		dc.w  -$800, -$800	; left + up
		dc.w  -$800,  $800	; left + down
		dc.w      0,     0	; left + up + down (shouldn't happen)
		dc.w   $800,     0	; right
		dc.w   $800, -$800	; right + up
		dc.w   $800,  $800	; right + down
		; Everything after this would be bad button combinations
; ---------------------------------------------------------------------------

Tails_Super:
		tst.b	(Super_Tails_flag).w
		beq.w	SonicKnux_SuperHyper.return
		bra.s	SonicKnux_SuperHyper.continued

; =============== S U B R O U T I N E =======================================


SonicKnux_SuperHyper:
		tst.b	(Super_Sonic_Knux_flag).w
		beq.w	.return		; If not Super/Hyper, return

	.continued:
		tst.b	(Update_HUD_timer).w	; Level over?
		beq.s	.revertToNormal
		subq.w	#1,(Super_frame_count).w
	if FixBugs
		bhi.w	.return
	else
		; Bug: This should be a 'bhi'; currently counts down 61 frames
		bpl.w	.return
	endif
		move.w	#60,(Super_frame_count).w
		tst.w	(Ring_count).w
		beq.s	.revertToNormal	; If rings depleted, return to normal
		; This checks if the ring counter needs to be blanked
		; for example, this ticks '10' down to ' 9' instead of '19' (yes, this does happen)
		ori.b	#1,(Update_HUD_ring_count).w	; Update ring counter
		cmpi.w	#1,(Ring_count).w
		beq.s	.resetHUD
		cmpi.w	#10,(Ring_count).w
		beq.s	.resetHUD
		cmpi.w	#100,(Ring_count).w
		bne.s	.updateHUD

	.resetHUD:
		ori.b	#$80,(Update_HUD_ring_count).w	; Re-init ring counter

	.updateHUD:
		subq.w	#1,(Ring_count).w
		bne.s	.return	; If rings aren't depleted, we're done here
		; If rings depleted, return to normal

	.revertToNormal:
		move.b	#2,(Super_palette_status).w
		move.w	#$1E,(Palette_frame).w
		move.b	#0,(Super_Sonic_Knux_flag).w
		move.b	#0,(Super_Tails_flag).w
		move.b	#-1,(Player_prev_frame).w
		tst.b	character_id(a0)	; Is this Sonic?
		bne.s	.notSonic
		move.l	#Map_Sonic,mappings(a0)	; If so, load Sonic's normal mappings (was using Super/Hyper mappings)

	.notSonic:
		move.b	#1,prev_anim(a0)
		move.b	#1,invincibility_timer(a0)
		move.w	#$600,Max_speed-Max_speed(a4)
		move.w	#$C,Acceleration-Max_speed(a4)
		move.w	#$80,Deceleration-Max_speed(a4)
		btst	#Status_Underwater,status(a0)
		beq.s	.return
		; If underwater, apply corrected speed/acceleration/deceleration
		move.w	#$300,Max_speed-Max_speed(a4)
		move.w	#6,Acceleration-Max_speed(a4)
		move.w	#$40,Deceleration-Max_speed(a4)

	.return:
		rts
; End of function SonicKnux_SuperHyper


; =============== S U B R O U T I N E =======================================


SonicKnux_Spindash:
		tst.b	spin_dash_flag(a0)
		bne.s	loc_11C5E
		cmpi.b	#8,anim(a0)
		bne.s	locret_11C5C
		move.b	(Ctrl_1_pressed_logical).w,d0
		andi.b	#button_A_mask|button_B_mask|button_C_mask,d0
		beq.w	locret_11C5C
		move.b	#9,anim(a0)
		move.w	#signextendB(sfx_Spindash),d0
		jsr	(Play_SFX).l
		addq.l	#4,sp
		move.b	#1,spin_dash_flag(a0)
		move.w	#0,spin_dash_counter(a0)
		cmpi.b	#12,air_left(a0)
		blo.s	loc_11C24
		move.b	#2,anim(a6)

loc_11C24:
		bsr.w	Player_LevelBound
		bsr.w	Call_Player_AnglePos
		tst.b	(Background_collision_flag).w
		beq.s	locret_11C5C
		bsr.w	sub_F846
		tst.w	d1
		bmi.w	Kill_Character
		movem.l	a4-a6,-(sp)
		bsr.w	CheckLeftWallDist
		tst.w	d1
		bpl.s	loc_11C4C
		sub.w	d1,x_pos(a0)

loc_11C4C:
		bsr.w	CheckRightWallDist
		tst.w	d1
		bpl.s	loc_11C58
		add.w	d1,x_pos(a0)

loc_11C58:
		movem.l	(sp)+,a4-a6

locret_11C5C:
		rts
; ---------------------------------------------------------------------------

loc_11C5E:
		move.b	(Ctrl_1_held_logical).w,d0
		btst	#button_down,d0
		bne.w	loc_11D16
		move.b	#$E,y_radius(a0)
		move.b	#7,x_radius(a0)
		move.b	#2,anim(a0)
		addq.w	#5,y_pos(a0)
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_11C8C
		subi.w	#5*2,y_pos(a0)

loc_11C8C:
		move.b	#0,spin_dash_flag(a0)
		moveq	#0,d0
		move.b	spin_dash_counter(a0),d0
		add.w	d0,d0
		move.w	word_11CF2(pc,d0.w),ground_vel(a0)
		tst.b	(Super_Sonic_Knux_flag).w
		beq.s	loc_11CAC
		move.w	word_11D04(pc,d0.w),ground_vel(a0)

loc_11CAC:
		move.w	ground_vel(a0),d0
		subi.w	#$800,d0
		add.w	d0,d0
		andi.w	#$1F00,d0
		neg.w	d0
		addi.w	#$2000,d0
		lea	(H_scroll_frame_offset).w,a1
		cmpa.w	#Player_1,a0
		beq.s	loc_11CCE
		lea	(H_scroll_frame_offset_P2).w,a1

loc_11CCE:
		move.w	d0,(a1)
		btst	#Status_Facing,status(a0)
		beq.s	loc_11CDC
		neg.w	ground_vel(a0)

loc_11CDC:
		bset	#Status_Roll,status(a0)
		move.b	#0,anim(a6)
		moveq	#signextendB(sfx_Dash),d0
		jsr	(Play_SFX).l
		bra.s	loc_11D5E
; ---------------------------------------------------------------------------
word_11CF2:
		dc.w   $800
		dc.w   $880
		dc.w   $900
		dc.w   $980
		dc.w   $A00
		dc.w   $A80
		dc.w   $B00
		dc.w   $B80
		dc.w   $C00
word_11D04:
		dc.w   $B00
		dc.w   $B80
		dc.w   $C00
		dc.w   $C80
		dc.w   $D00
		dc.w   $D80
		dc.w   $E00
		dc.w   $E80
		dc.w   $F00
; ---------------------------------------------------------------------------

loc_11D16:
		tst.w	spin_dash_counter(a0)
		beq.s	loc_11D2E
		move.w	spin_dash_counter(a0),d0
		lsr.w	#5,d0
		sub.w	d0,spin_dash_counter(a0)
		bcc.s	loc_11D2E
		move.w	#0,spin_dash_counter(a0)

loc_11D2E:
		move.b	(Ctrl_1_pressed_logical).w,d0
		andi.b	#button_A_mask|button_B_mask|button_C_mask,d0
		beq.w	loc_11D5E
		move.w	#9<<8,anim(a0)	; and prev_anim
		move.w	#signextendB(sfx_Spindash),d0
		jsr	(Play_SFX).l
		addi.w	#$200,spin_dash_counter(a0)
		cmpi.w	#$800,spin_dash_counter(a0)
		blo.s	loc_11D5E
		move.w	#$800,spin_dash_counter(a0)

loc_11D5E:
		addq.l	#4,sp
		cmpi.w	#$60,(a5)
		beq.s	loc_11D6C
		bcc.s	loc_11D6A
		addq.w	#4,(a5)

loc_11D6A:
		subq.w	#2,(a5)

loc_11D6C:
		bsr.w	Player_LevelBound
		bsr.w	Call_Player_AnglePos
		tst.b	(Background_collision_flag).w
		beq.s	locret_11DA4
		bsr.w	sub_F846
		tst.w	d1
		bmi.w	Kill_Character
		movem.l	a4-a6,-(sp)
		bsr.w	CheckLeftWallDist
		tst.w	d1
		bpl.s	loc_11D94
		sub.w	d1,x_pos(a0)

loc_11D94:
		bsr.w	CheckRightWallDist
		tst.w	d1
		bpl.s	loc_11DA0
		add.w	d1,x_pos(a0)

loc_11DA0:
		movem.l	(sp)+,a4-a6

locret_11DA4:
		rts
; End of function SonicKnux_Spindash


; ---------------------------------------------------------------------------
; Subroutine to slow Sonic walking up a slope
; ---------------------------------------------------------------------------

; =============== S U B R O U T I N E =======================================


Player_SlopeResist:
		move.b	angle(a0),d0
		addi.b	#$60,d0
		cmpi.b	#-$40,d0
		bhs.s	locret_11DDA
		move.b	angle(a0),d0
		jsr	(GetSineCosine).l
		muls.w	#$20,d0
		asr.l	#8,d0
		tst.w	ground_vel(a0)
		beq.s	loc_11DDC
		bmi.s	loc_11DD6
		tst.w	d0
		beq.s	locret_11DD4
		add.w	d0,ground_vel(a0)

locret_11DD4:
		rts
; ---------------------------------------------------------------------------

loc_11DD6:
		add.w	d0,ground_vel(a0)

locret_11DDA:
		rts
; ---------------------------------------------------------------------------

loc_11DDC:
		move.w	d0,d1
		bpl.s	loc_11DE2
		neg.w	d1

loc_11DE2:
		cmpi.w	#$D,d1
		blo.s	locret_11DDA
		add.w	d0,ground_vel(a0)
		rts
; End of function Player_SlopeResist

; ---------------------------------------------------------------------------
; Subroutine to push Sonic down a slope while he's rolling
; ---------------------------------------------------------------------------

; =============== S U B R O U T I N E =======================================


Player_RollRepel:
		move.b	angle(a0),d0
		addi.b	#$60,d0
		cmpi.b	#-$40,d0
		bhs.s	locret_11E28
		move.b	angle(a0),d0
		jsr	(GetSineCosine).l
		muls.w	#$50,d0
		asr.l	#8,d0
		tst.w	ground_vel(a0)
		bmi.s	loc_11E1E
		tst.w	d0
		bpl.s	loc_11E18
		asr.l	#2,d0

loc_11E18:
		add.w	d0,ground_vel(a0)
		rts
; ---------------------------------------------------------------------------

loc_11E1E:
		tst.w	d0
		bmi.s	loc_11E24
		asr.l	#2,d0

loc_11E24:
		add.w	d0,ground_vel(a0)

locret_11E28:
		rts
; End of function Player_RollRepel


; ---------------------------------------------------------------------------
; Subroutine to push Sonic down a slope
; ---------------------------------------------------------------------------

; =============== S U B R O U T I N E =======================================


Player_SlopeRepel:
		nop
		tst.b	stick_to_convex(a0)
		bne.s	locret_11E6E
		tst.w	move_lock(a0)
		bne.s	loc_11E86
		move.b	angle(a0),d0
		addi.b	#$18,d0
		cmpi.b	#$30,d0
		blo.s	locret_11E6E
		move.w	ground_vel(a0),d0
		bpl.s	loc_11E4E
		neg.w	d0

loc_11E4E:
		cmpi.w	#$280,d0
		bhs.s	locret_11E6E
		move.w	#30,move_lock(a0)
		move.b	angle(a0),d0
		addi.b	#$30,d0
		cmpi.b	#$60,d0
		blo.s	loc_11E70
		bset	#Status_InAir,status(a0)

locret_11E6E:
		rts
; ---------------------------------------------------------------------------

loc_11E70:
		cmpi.b	#$30,d0
		blo.s	loc_11E7E
		addi.w	#$80,ground_vel(a0)
		rts
; ---------------------------------------------------------------------------

loc_11E7E:
		subi.w	#$80,ground_vel(a0)
		rts
; ---------------------------------------------------------------------------

loc_11E86:
		subq.w	#1,move_lock(a0)
		rts
; End of function Player_SlopeRepel


; ---------------------------------------------------------------------------
; Subroutine to return Sonic's angle to 0 as he jumps
; ---------------------------------------------------------------------------

; =============== S U B R O U T I N E =======================================


Player_JumpAngle:
		move.b	angle(a0),d0	; get Sonic's angle
		beq.s	Player_JumpFlip	; if already 0, branch
		bpl.s	loc_11E9C	; if higher than 0, branch

		addq.b	#2,d0		; increase angle
		bcc.s	loc_11E9A
		moveq	#0,d0

loc_11E9A:
		bra.s	Player_JumpAngleSet
; ---------------------------------------------------------------------------

loc_11E9C:
		subq.b	#2,d0		; decrease angle
		bcc.s	Player_JumpAngleSet
		moveq	#0,d0

Player_JumpAngleSet:
		move.b	d0,angle(a0)
; End of function Player_JumpAngle
	; continue straight to Player_JumpFlip

; ---------------------------------------------------------------------------
; Updates Sonic's secondary angle if he's tumbling
; ---------------------------------------------------------------------------

; =============== S U B R O U T I N E =======================================


Player_JumpFlip:
		move.b	flip_angle(a0),d0
		beq.s	locret_11EEA
		tst.w	ground_vel(a0)
		bmi.s	Player_JumpLeftFlip

Player_JumpRightFlip:
		move.b	flip_speed(a0),d1
		add.b	d1,d0
		bcc.s	loc_11EC8
		subq.b	#1,flips_remaining(a0)
		bcc.s	loc_11EC8
		move.b	#0,flips_remaining(a0)
		moveq	#0,d0

loc_11EC8:
		bra.s	Player_JumpFlipSet
; ---------------------------------------------------------------------------

Player_JumpLeftFlip:
		tst.b	flip_type(a0)
		bmi.s	Player_JumpRightFlip
		move.b	flip_speed(a0),d1
		sub.b	d1,d0
		bcc.s	Player_JumpFlipSet
		subq.b	#1,flips_remaining(a0)
		bcc.s	Player_JumpFlipSet
		move.b	#0,flips_remaining(a0)
		moveq	#0,d0

Player_JumpFlipSet:
		move.b	d0,flip_angle(a0)

locret_11EEA:
		rts
; End of function Player_JumpAngle


; ---------------------------------------------------------------------------
; Subroutine for Sonic to interact with the floor and walls when he's in the air
; ---------------------------------------------------------------------------

; =============== S U B R O U T I N E =======================================


SonicKnux_DoLevelCollision:
		move.l	(Primary_collision_addr).w,(Collision_addr).w
		cmpi.b	#$C,top_solid_bit(a0)
		beq.s	loc_11F00
		move.l	(Secondary_collision_addr).w,(Collision_addr).w

loc_11F00:
		move.b	lrb_solid_bit(a0),d5
		move.w	x_vel(a0),d1
		move.w	y_vel(a0),d2
		jsr	(GetArcTan).l
		subi.b	#$20,d0
		andi.b	#$C0,d0
		cmpi.b	#$40,d0
		beq.w	Player_HitLeftWall
		cmpi.b	#$80,d0
		beq.w	Player_HitCeilingAndWalls
		cmpi.b	#$C0,d0
		beq.w	loc_12102
		bsr.w	CheckLeftWallDist
		tst.w	d1
		bpl.s	loc_11F44
		sub.w	d1,x_pos(a0)
		move.w	#0,x_vel(a0)	; stop Sonic since he hit a wall

loc_11F44:
		bsr.w	CheckRightWallDist
		tst.w	d1
		bpl.s	loc_11F56
		add.w	d1,x_pos(a0)
		move.w	#0,x_vel(a0)	; stop Sonic since he hit a wall

loc_11F56:
		bsr.w	sub_11FD6
		tst.w	d1
		bpl.s	locret_11FD4
		move.b	y_vel(a0),d2
		addq.b	#8,d2
		neg.b	d2
		cmp.b	d2,d1
		bge.s	loc_11F6E
		cmp.b	d2,d0
		blt.s	locret_11FD4

loc_11F6E:
		move.b	d3,angle(a0)
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_11F7A
		neg.w	d1

loc_11F7A:
		add.w	d1,y_pos(a0)
		move.b	d3,d0
		addi.b	#$20,d0
		andi.b	#$40,d0
		bne.s	loc_11FAE
		move.b	d3,d0
		addi.b	#$10,d0
		andi.b	#$20,d0
		beq.s	loc_11F9C
		asr	y_vel(a0)
		bra.s	loc_11FC2
; ---------------------------------------------------------------------------

loc_11F9C:
		move.w	#0,y_vel(a0)
		move.w	x_vel(a0),ground_vel(a0)
		bsr.w	Player_TouchFloor_Check_Spindash
		rts
; ---------------------------------------------------------------------------

loc_11FAE:
		move.w	#0,x_vel(a0)	; stop Sonic since he hit a wall
		cmpi.w	#$FC0,y_vel(a0)
		ble.s	loc_11FC2
		move.w	#$FC0,y_vel(a0)

loc_11FC2:
		bsr.w	Player_TouchFloor_Check_Spindash
		move.w	y_vel(a0),ground_vel(a0)
		tst.b	d3
		bpl.s	locret_11FD4
		neg.w	ground_vel(a0)

locret_11FD4:
		rts
; End of function SonicKnux_DoLevelCollision


; =============== S U B R O U T I N E =======================================


sub_11FD6:
		tst.b	(Reverse_gravity_flag).w
		beq.w	Sonic_CheckFloor
		bsr.w	Sonic_CheckCeiling
		addi.b	#$40,d3
		neg.b	d3
		subi.b	#$40,d3
		rts
; End of function sub_11FD6


; =============== S U B R O U T I N E =======================================


sub_11FEE:
		tst.b	(Reverse_gravity_flag).w
		beq.w	Sonic_CheckCeiling
		bsr.w	Sonic_CheckFloor
		addi.b	#$40,d3
		neg.b	d3
		subi.b	#$40,d3
		rts
; End of function sub_11FEE


; =============== S U B R O U T I N E =======================================


ChooseChkFloorEdge:
		tst.b	(Reverse_gravity_flag).w
		beq.w	ChkFloorEdge_Part2
		bra.w	ChkFloorEdge_ReverseGravity
; End of function ChooseChkFloorEdge

; ---------------------------------------------------------------------------

Player_HitLeftWall:
		bsr.w	CheckLeftWallDist
		tst.w	d1
		bpl.s	Player_HitCeiling	; branch if distance is positive (not inside wall)
		sub.w	d1,x_pos(a0)
		move.w	#0,x_vel(a0)	; stop Sonic since he hit a wall
		move.w	y_vel(a0),ground_vel(a0)

Player_HitCeiling:
		bsr.w	sub_11FEE
		tst.w	d1
		bpl.s	loc_12068	; branch if distance is positive (not inside ceiling)
		neg.w	d1
		cmpi.w	#$14,d1
		bhs.s	loc_12054
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_12042
		neg.w	d1

loc_12042:
		add.w	d1,y_pos(a0)
		tst.w	y_vel(a0)
		bpl.s	locret_12052
		move.w	#0,y_vel(a0)	; stop Sonic in y since he hit a ceiling

locret_12052:
		rts
; ---------------------------------------------------------------------------

loc_12054:
		bsr.w	CheckRightWallDist
		tst.w	d1
		bpl.s	locret_12066
		add.w	d1,x_pos(a0)
		move.w	#0,x_vel(a0)

locret_12066:
		rts
; ---------------------------------------------------------------------------

loc_12068:
		tst.b	(WindTunnel_flag).w
		bne.s	loc_12074
		tst.w	y_vel(a0)
		bmi.s	locret_1209C

loc_12074:
		bsr.w	sub_11FD6
		tst.w	d1
		bpl.s	locret_1209C
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_12084
		neg.w	d1

loc_12084:
		add.w	d1,y_pos(a0)
		move.b	d3,angle(a0)
		move.w	#0,y_vel(a0)
		move.w	x_vel(a0),ground_vel(a0)
		bsr.w	Player_TouchFloor_Check_Spindash

locret_1209C:
		rts
; ---------------------------------------------------------------------------

Player_HitCeilingAndWalls:
		bsr.w	CheckLeftWallDist
		tst.w	d1
		bpl.s	loc_120B0
		sub.w	d1,x_pos(a0)
		move.w	#0,x_vel(a0)	; stop Sonic since he hit a wall

loc_120B0:
		bsr.w	CheckRightWallDist
		tst.w	d1
		bpl.s	loc_120C2
		add.w	d1,x_pos(a0)
		move.w	#0,x_vel(a0)	; stop Sonic since he hit a wall

loc_120C2:
		bsr.w	sub_11FEE
		tst.w	d1
		bpl.s	locret_12100
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_120D2
		neg.w	d1

loc_120D2:
		sub.w	d1,y_pos(a0)
		move.b	d3,d0
		addi.b	#$20,d0
		andi.b	#$40,d0
		bne.s	loc_120EA
		move.w	#0,y_vel(a0)	; stop Sonic in y since he hit a ceiling
		rts
; ---------------------------------------------------------------------------

loc_120EA:
		move.b	d3,angle(a0)
		bsr.w	Player_TouchFloor_Check_Spindash
		move.w	y_vel(a0),ground_vel(a0)
		tst.b	d3
		bpl.s	locret_12100
		neg.w	ground_vel(a0)

locret_12100:
		rts
; ---------------------------------------------------------------------------

loc_12102:
		bsr.w	CheckRightWallDist
		tst.w	d1
		bpl.s	loc_1211A
		add.w	d1,x_pos(a0)
		move.w	#0,x_vel(a0)
		move.w	y_vel(a0),ground_vel(a0)

loc_1211A:
		bsr.w	sub_11FEE
		tst.w	d1
		bpl.s	loc_1213C
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_1212A
		neg.w	d1

loc_1212A:
		sub.w	d1,y_pos(a0)
		tst.w	y_vel(a0)
		bpl.s	locret_1213A
		move.w	#0,y_vel(a0)

locret_1213A:
		rts
; ---------------------------------------------------------------------------

loc_1213C:
		tst.b	(WindTunnel_flag).w
		bne.s	loc_12148
		tst.w	y_vel(a0)
		bmi.s	locret_12170

loc_12148:
		bsr.w	sub_11FD6
		tst.w	d1
		bpl.s	locret_12170
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_12158
		neg.w	d1

loc_12158:
		add.w	d1,y_pos(a0)
		move.b	d3,angle(a0)
		move.w	#0,y_vel(a0)
		move.w	x_vel(a0),ground_vel(a0)
		bsr.w	Player_TouchFloor_Check_Spindash

locret_12170:
		rts

; =============== S U B R O U T I N E =======================================


Player_TouchFloor_Check_Spindash:
		tst.b	spin_dash_flag(a0)
		bne.s	loc_121D8
		move.b	#0,anim(a0)
; End of function Player_TouchFloor_Check_Spindash


; =============== S U B R O U T I N E =======================================


Player_TouchFloor:
		cmpi.b	#1,character_id(a0)
		beq.w	Tails_TouchFloor
		cmpi.b	#2,character_id(a0)
		beq.w	Knux_TouchFloor

		move.b	y_radius(a0),d0
		move.b	default_y_radius(a0),y_radius(a0)
		move.b	default_x_radius(a0),x_radius(a0)
		btst	#Status_Roll,status(a0)
		beq.s	loc_121D8
		bclr	#Status_Roll,status(a0)
		move.b	#0,anim(a0)
		sub.b	default_y_radius(a0),d0
		ext.w	d0
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_121C4
		neg.w	d0

loc_121C4:
		move.w	d0,-(sp)
		move.b	angle(a0),d0
		addi.b	#$40,d0
		bpl.s	loc_121D2
		neg.w	(sp)

loc_121D2:
		move.w	(sp)+,d0
		add.w	d0,y_pos(a0)

loc_121D8:
		bclr	#Status_InAir,status(a0)
		bclr	#Status_Push,status(a0)
		bclr	#Status_RollJump,status(a0)
		move.b	#0,jumping(a0)
		move.w	#0,(Chain_bonus_counter).w
		move.b	#0,flip_angle(a0)
		move.b	#0,flip_type(a0)
		move.b	#0,flips_remaining(a0)
		move.b	#0,scroll_delay_counter(a0)
		tst.b	double_jump_flag(a0)
		beq.s	locret_12230
		tst.b	character_id(a0)
		bne.s	loc_1222A
		tst.b	(Super_Sonic_Knux_flag).w
		bne.s	loc_1222A
		btst	#Status_BublShield,status_secondary(a0)
		beq.s	loc_1222A
		bsr.s	BubbleShield_Bounce

loc_1222A:
		move.b	#0,double_jump_flag(a0)

locret_12230:
		rts
; End of function Player_TouchFloor


; =============== S U B R O U T I N E =======================================


BubbleShield_Bounce:
		movem.l	d1-d2,-(sp)
		move.w	#$780,d2
		btst	#Status_Underwater,status(a0)
		beq.s	loc_12246
		move.w	#$400,d2

loc_12246:
		moveq	#0,d0
		move.b	angle(a0),d0
		subi.b	#$40,d0
		jsr	(GetSineCosine).l
		muls.w	d2,d1
		asr.l	#8,d1
		add.w	d1,x_vel(a0)
		muls.w	d2,d0
		asr.l	#8,d0
		add.w	d0,y_vel(a0)
		movem.l	(sp)+,d1-d2
		bset	#Status_InAir,status(a0)
		bclr	#Status_Push,status(a0)
		move.b	#1,jumping(a0)
		clr.b	stick_to_convex(a0)
		move.b	#$E,y_radius(a0)
		move.b	#7,x_radius(a0)
		move.b	#2,anim(a0)
		bset	#Status_Roll,status(a0)
		move.b	y_radius(a0),d0
		sub.b	default_y_radius(a0),d0
		ext.w	d0
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_122AA
		neg.w	d0

loc_122AA:
		sub.w	d0,y_pos(a0)
		move.b	#2,(Shield+anim).w
		move.w	#sfx_BubbleAttack,d0
		jmp	(Play_SFX).l
; End of function BubbleShield_Bounce

; ---------------------------------------------------------------------------

loc_122BE:
		tst.w	(Debug_mode_flag).w
		beq.s	loc_122D8
		btst	#button_B,(Ctrl_1_pressed).w
		beq.s	loc_122D8
		move.w	#1,(Debug_placement_mode).w
		clr.b	(Ctrl_1_locked).w
		rts
; ---------------------------------------------------------------------------

loc_122D8:
		jsr	(MoveSprite_TestGravity2).l
		addi.w	#$30,y_vel(a0)
		btst	#Status_Underwater,status(a0)
		beq.s	loc_122F2
		subi.w	#$20,y_vel(a0)

loc_122F2:
		cmpi.w	#-$100,(Camera_min_Y_pos).w
		bne.s	loc_12302
		move.w	(Screen_Y_wrap_value).w,d0
		and.w	d0,y_pos(a0)

loc_12302:
		bsr.w	sub_12318
		bsr.w	Player_LevelBound
		bsr.w	Sonic_RecordPos
		bsr.w	sub_125E0
		jmp	(Draw_Sprite).l

; =============== S U B R O U T I N E =======================================


sub_12318:
		tst.b	(Disable_death_plane).w
		bne.s	loc_12344
		tst.b	(Reverse_gravity_flag).w
		bne.s	loc_12336
		move.w	(Camera_max_Y_pos).w,d0
		addi.w	#$E0,d0
		cmp.w	y_pos(a0),d0
		blt.w	loc_1238A
		bra.s	loc_12344
; ---------------------------------------------------------------------------

loc_12336:
		move.w	(Camera_min_Y_pos).w,d0
		cmp.w	y_pos(a0),d0
		blt.s	loc_12344
		bra.w	loc_1238A
; ---------------------------------------------------------------------------

loc_12344:
		movem.l	a4-a6,-(sp)
		bsr.w	SonicKnux_DoLevelCollision
		movem.l	(sp)+,a4-a6
		btst	#Status_InAir,status(a0)
		bne.s	locret_12388
		moveq	#0,d0
		move.w	d0,y_vel(a0)
		move.w	d0,x_vel(a0)
		move.w	d0,ground_vel(a0)
		move.b	d0,object_control(a0)
		move.b	#0,anim(a0)
		move.w	#$100,priority(a0)
		move.b	#2,routine(a0)
		move.b	#2*60,invulnerability_timer(a0)
		move.b	#0,spin_dash_flag(a0)

locret_12388:
		rts
; ---------------------------------------------------------------------------

loc_1238A:
		jmp	(Kill_Character).l
; End of function sub_12318

; ---------------------------------------------------------------------------

loc_12390:
		tst.w	(Debug_mode_flag).w
		beq.s	loc_123AA
		btst	#button_B,(Ctrl_1_pressed).w
		beq.s	loc_123AA
		move.w	#1,(Debug_placement_mode).w
		clr.b	(Ctrl_1_locked).w
		rts
; ---------------------------------------------------------------------------

loc_123AA:
		bsr.w	sub_123C2
		jsr	(MoveSprite_TestGravity).l
		bsr.w	Sonic_RecordPos
		bsr.w	sub_125E0
		jmp	(Draw_Sprite).l

; =============== S U B R O U T I N E =======================================


sub_123C2:
		cmpa.w	#Player_1,a0
		bne.s	loc_123D4
		move.w	(Camera_Y_pos).w,d0
		move.b	#1,(Scroll_lock).w
		bra.s	loc_123DE
; ---------------------------------------------------------------------------

loc_123D4:
		move.w	(Camera_Y_pos).w,d0
		move.b	#1,(Scroll_lock_P2).w

loc_123DE:
		move.b	#0,spin_dash_flag(a0)
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_123FA
		subi.w	#$10,d0
		cmp.w	y_pos(a0),d0
		bge.w	loc_12410
		bra.w	locret_124C6
; ---------------------------------------------------------------------------

loc_123FA:
		addi.w	#$100,d0
		tst.w	(Competition_mode).w
		beq.s	loc_12408
		subi.w	#$70,d0

loc_12408:
		cmp.w	y_pos(a0),d0
		bge.w	locret_124C6

loc_12410:
		tst.w	(Competition_mode).w
		bne.w	loc_124C8
		cmpi.b	#1,character_id(a0)
		bne.s	loc_12432
		cmpi.w	#2,(Player_mode).w
		beq.s	loc_12432
		move.b	#2,routine(a0)
		bra.w	sub_13ECA
; ---------------------------------------------------------------------------

loc_12432:
		move.b	#8,routine(a0)
		move.w	#60,$3E(a0)
		move.b	#0,(Respawn_table_keep).w
		addq.b	#1,(Update_HUD_life_count).w
		subq.b	#1,(Life_count).w
		bne.s	loc_12498
		move.w	#0,$3E(a0)
		move.l	#Obj_GameOver,(Reserved_object_3).w
		move.l	#Obj_GameOver,(Dynamic_object_RAM).w
		move.b	#0,(Reserved_object_3+mapping_frame).w
		move.b	#1,(Dynamic_object_RAM+mapping_frame).w
		move.w	a0,(Reserved_object_3+objoff_3E).w
		clr.b	(Time_over_flag).w

loc_12478:
		clr.b	(Update_HUD_timer).w
		clr.b	(Update_HUD_timer_P2).w
		move.b	#8,routine(a0)
		move.w	#mus_GameOver,d0
		jsr	(Play_Music).l
		moveq	#PLCID_03,d0
		jmp	(Load_PLC_2).l
; ---------------------------------------------------------------------------

loc_12498:
		tst.b	(Time_over_flag).w
		beq.s	locret_124C6
		move.w	#0,$3E(a0)
		move.l	#Obj_GameOver,(Reserved_object_3).w
		move.l	#Obj_GameOver,(Dynamic_object_RAM).w
		move.b	#2,(Reserved_object_3+mapping_frame).w
		move.b	#3,(Dynamic_object_RAM+mapping_frame).w
		move.w	a0,(Reserved_object_3+objoff_3E).w
		bra.s	loc_12478
; ---------------------------------------------------------------------------

locret_124C6:
		rts
; ---------------------------------------------------------------------------

loc_124C8:
		move.b	#2,routine(a0)
		cmpa.w	#Player_1,a0
		bne.s	loc_12502
		move.b	#0,(Scroll_lock).w
		move.w	(Saved_X_pos).w,x_pos(a0)
		move.w	(Saved_Y_pos).w,y_pos(a0)
		move.w	(Saved_art_tile).w,art_tile(a0)
		move.w	(Saved_solid_bits).w,top_solid_bit(a0)
		clr.w	(Ring_count).w
		clr.b	(Extra_life_flags).w
		move.b	#1,(Competition_lap_count_flag).w	; disable the lap count flag, however, later on this value is reset to 0 in Obj_2PGoalMarker
		bra.s	loc_1252A
; ---------------------------------------------------------------------------

loc_12502:
		move.b	#0,(Scroll_lock_P2).w
		move.w	(Saved2_X_pos).w,x_pos(a0)
		move.w	(Saved2_Y_pos).w,y_pos(a0)
		move.w	(Saved2_art_tile).w,art_tile(a0)
		move.w	(Saved2_solid_bits).w,top_solid_bit(a0)
		clr.w	(Ring_count_P2).w
		move.b	#1,(Competition_lap_count_flag_P2).w	; disable the lap count flag, however, later on this value is reset to 0 in Obj_2PGoalMarker

loc_1252A:
		move.b	#0,object_control(a0)
		move.b	#5,anim(a0)
		move.w	#0,x_vel(a0)
		move.w	#0,y_vel(a0)
		move.w	#0,ground_vel(a0)
		move.b	#2,status(a0)
		move.w	#0,move_lock(a0)
		move.w	#0,spin_dash_counter(a0)
		clr.b	speed_shoes_timer(a0)
		lea	(Character_Speeds).l,a1
		moveq	#0,d0
		move.b	character_id(a0),d0
		lsl.w	#3,d0
		lea	(a1,d0.w),a1
		move.w	(a1)+,Max_speed-Max_speed(a4)
		move.w	(a1)+,Acceleration-Max_speed(a4)
		move.w	(a1)+,Deceleration-Max_speed(a4)
		rts
; End of function sub_123C2

; ---------------------------------------------------------------------------

loc_1257C:
		tst.w	$3E(a0)
		beq.s	locret_1258E
		subq.w	#1,$3E(a0)
		bne.s	locret_1258E
		move.w	#1,(Restart_level_flag).w

locret_1258E:
		rts
; ---------------------------------------------------------------------------

loc_12590:
		tst.w	(H_scroll_amount).w
		bne.s	loc_125A2
		tst.w	(V_scroll_amount).w
		bne.s	loc_125A2
		move.b	#2,routine(a0)

loc_125A2:
		bsr.w	sub_125E0
		jmp	(Draw_Sprite).l
; ---------------------------------------------------------------------------

loc_125AC:
		tst.w	(Debug_mode_flag).w
		beq.s	loc_125C6
		btst	#button_B,(Ctrl_1_pressed).w
		beq.s	loc_125C6
		move.w	#1,(Debug_placement_mode).w
		clr.b	(Ctrl_1_locked).w
		rts
; ---------------------------------------------------------------------------

loc_125C6:
		jsr	(MoveSprite_TestGravity2).l
		addi.w	#$10,y_vel(a0)
		bsr.w	Sonic_RecordPos
		bsr.w	sub_125E0
		jmp	(Draw_Sprite).l

; =============== S U B R O U T I N E =======================================


sub_125E0:
		tst.w	(Competition_mode).w
		bne.s	loc_125F8
		bsr.s	Animate_Sonic
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_125F4
		eori.b	#2,render_flags(a0)

loc_125F4:
		bra.w	Sonic_Load_PLC
; ---------------------------------------------------------------------------

loc_125F8:
		bsr.w	Animate_SonicKnuckles_2P
		bra.w	SonicKnuckles2P_Load_PLC
; End of function sub_125E0


; =============== S U B R O U T I N E =======================================


Animate_Sonic:
		lea	(AniSonic).l,a1
		tst.b	(Super_Sonic_Knux_flag).w
		beq.s	loc_12612
		lea	(AniSuperSonic).l,a1

loc_12612:
		moveq	#0,d0
		move.b	anim(a0),d0
		cmp.b	prev_anim(a0),d0
		beq.s	loc_12634
		move.b	d0,prev_anim(a0)
		move.b	#0,anim_frame(a0)
		move.b	#0,anim_frame_timer(a0)
		bclr	#Status_Push,status(a0)

loc_12634:
		add.w	d0,d0
		adda.w	(a1,d0.w),a1
		move.b	(a1),d0
		bmi.s	loc_126A4
		move.b	status(a0),d1
		andi.b	#1,d1
		andi.b	#$FC,render_flags(a0)
		or.b	d1,render_flags(a0)
		subq.b	#1,anim_frame_timer(a0)
		bpl.s	locret_12672
		move.b	d0,anim_frame_timer(a0)

loc_1265A:
		moveq	#0,d1
		move.b	anim_frame(a0),d1
		move.b	1(a1,d1.w),d0
		cmpi.b	#$FC,d0
		bhs.s	loc_12674

loc_1266A:
		move.b	d0,mapping_frame(a0)
		addq.b	#1,anim_frame(a0)

locret_12672:
		rts
; ---------------------------------------------------------------------------

loc_12674:
		addq.b	#1,d0
		bne.s	loc_12684
		move.b	#0,anim_frame(a0)
		move.b	1(a1),d0
		bra.s	loc_1266A
; ---------------------------------------------------------------------------

loc_12684:
		addq.b	#1,d0
		bne.s	loc_12698
		move.b	2(a1,d1.w),d0
		sub.b	d0,anim_frame(a0)
		sub.b	d0,d1
		move.b	1(a1,d1.w),d0
		bra.s	loc_1266A
; ---------------------------------------------------------------------------

loc_12698:
		addq.b	#1,d0
		bne.s	locret_126A2
		move.b	2(a1,d1.w),anim(a0)

locret_126A2:
		rts
; ---------------------------------------------------------------------------

loc_126A4:
		addq.b	#1,d0
		bne.w	loc_12A2A
		moveq	#0,d0
		tst.b	flip_type(a0)
		bmi.w	Anim_Tumble
		move.b	flip_angle(a0),d0
		bne.w	Anim_Tumble
		moveq	#0,d1
		move.b	angle(a0),d0
		bmi.s	loc_126C8
		beq.s	loc_126C8
		subq.b	#1,d0

loc_126C8:
		move.b	status(a0),d2
		andi.b	#1,d2
		bne.s	loc_126D4
		not.b	d0

loc_126D4:
		addi.b	#$10,d0
		bpl.s	loc_126DC
		moveq	#3,d1

loc_126DC:
		andi.b	#$FC,render_flags(a0)
		eor.b	d1,d2
		or.b	d2,render_flags(a0)
		btst	#Status_Push,status(a0)
		bne.w	loc_12A72
		lsr.b	#4,d0
		andi.b	#6,d0
		move.w	ground_vel(a0),d2
		bpl.s	loc_12700
		neg.w	d2

loc_12700:
		tst.b	status_secondary(a0)
		bpl.w	loc_1270A
		add.w	d2,d2

loc_1270A:
		tst.b	(Super_Sonic_Knux_flag).w
		bne.s	loc_12766
		lea	(AniSonic01).l,a1
		cmpi.w	#$600,d2
		bhs.s	loc_12724
		lea	(AniSonic00).l,a1
		add.b	d0,d0

loc_12724:
		add.b	d0,d0
		move.b	d0,d3
		moveq	#0,d1
		move.b	anim_frame(a0),d1
		move.b	1(a1,d1.w),d0
		cmpi.b	#-1,d0
		bne.s	loc_12742
		move.b	#0,anim_frame(a0)
		move.b	1(a1),d0

loc_12742:
		move.b	d0,mapping_frame(a0)
		add.b	d3,mapping_frame(a0)
		subq.b	#1,anim_frame_timer(a0)
		bpl.s	locret_12764
		neg.w	d2
		addi.w	#$800,d2
		bpl.s	loc_1275A
		moveq	#0,d2

loc_1275A:
		lsr.w	#8,d2
		move.b	d2,anim_frame_timer(a0)
		addq.b	#1,anim_frame(a0)

locret_12764:
		rts
; ---------------------------------------------------------------------------

loc_12766:
		lea	(AniSuperSonic01).l,a1
		cmpi.w	#$800,d2
		bhs.s	loc_1277E
		lea	(AniSuperSonic00).l,a1
		add.b	d0,d0
		add.b	d0,d0
		bra.s	loc_12780
; ---------------------------------------------------------------------------

loc_1277E:
		add.b	d0,d0

loc_12780:
		move.b	d0,d3
		moveq	#0,d1
		move.b	anim_frame(a0),d1
		move.b	1(a1,d1.w),d0
		cmpi.b	#-1,d0
		bne.s	loc_1279C
		move.b	#0,anim_frame(a0)
		move.b	1(a1),d0

loc_1279C:
		move.b	d0,mapping_frame(a0)
		add.b	d3,mapping_frame(a0)
		subq.b	#1,anim_frame_timer(a0)
		bpl.s	locret_127BE
		neg.w	d2
		addi.w	#$800,d2
		bpl.s	loc_127B4
		moveq	#0,d2

loc_127B4:
		lsr.w	#8,d2
		move.b	d2,anim_frame_timer(a0)
		addq.b	#1,anim_frame(a0)

locret_127BE:
		rts
; ---------------------------------------------------------------------------

;loc_127C0:
Anim_Tumble:
		move.b	flip_type(a0),d1
		andi.w	#$7F,d1
		bne.w	loc_12872
		move.b	flip_angle(a0),d0
		moveq	#0,d1
		move.b	status(a0),d2
		andi.b	#1,d2
		bne.s	Anim_TumbleLeft
		andi.b	#$FC,render_flags(a0)
		tst.b	flip_type(a0)
		bpl.s	loc_12806
		cmpi.b	#$B,(Current_zone).w	; is this DEZ?
		beq.s	loc_1280A		; if so, branch
		cmpi.b	#4,(Current_zone).w	; is this FBZ?
		beq.s	loc_1280A		; if so, branch
		ori.b	#2,render_flags(a0)
		neg.b	d0
		addi.b	#$8F,d0
		bra.s	loc_1280A
; ---------------------------------------------------------------------------

loc_12806:
		addi.b	#$B,d0

loc_1280A:
		divu.w	#$16,d0
		addi.b	#$31,d0
		move.b	d0,mapping_frame(a0)
		move.b	#0,anim_frame_timer(a0)
		rts
; ---------------------------------------------------------------------------

;loc_1281E:
Anim_TumbleLeft:
		andi.b	#$FC,render_flags(a0)
		tst.b	flip_type(a0)
		bpl.s	loc_1284E
		cmpi.b	#4,(Current_zone).w	; is this FBZ?
		beq.s	loc_12842		; if so, branch
		cmpi.b	#$B,(Current_zone).w	; is this DEZ?
		beq.s	loc_12842		; if so, branch
		cmpi.b	#7,(Current_zone).w	; is this MHZ?
		bne.s	loc_1284E		; if not, branch

loc_12842:
		ori.b	#1,render_flags(a0)
		addi.b	#$B,d0
		bra.s	loc_1285A
; ---------------------------------------------------------------------------

loc_1284E:
		ori.b	#3,render_flags(a0)
		neg.b	d0
		addi.b	#$8F,d0

loc_1285A:
		divu.w	#$16,d0
		addi.b	#$31,d0
		move.b	d0,mapping_frame(a0)
		move.b	#0,anim_frame_timer(a0)
		rts
; ---------------------------------------------------------------------------
byte_1286E:
		dc.b    0, $3D, $49, $49
		even
; ---------------------------------------------------------------------------

loc_12872:
		move.b	byte_1286E(pc,d1.w),d3
		cmpi.b	#1,d1
		bne.s	loc_128CA
		move.b	flip_angle(a0),d0
		moveq	#0,d1
		move.b	status(a0),d2
		andi.b	#1,d2
		bne.s	loc_128A8
		andi.b	#$FC,render_flags(a0)
		addi.b	#-8,d0
		divu.w	#$16,d0
		add.b	d3,d0
		move.b	d0,mapping_frame(a0)
		move.b	#0,anim_frame_timer(a0)
		rts
; ---------------------------------------------------------------------------

loc_128A8:
		andi.b	#$FC,render_flags(a0)
		ori.b	#1,render_flags(a0)
		addi.b	#-8,d0
		divu.w	#$16,d0
		add.b	d3,d0
		move.b	d0,mapping_frame(a0)
		move.b	#0,anim_frame_timer(a0)
		rts
; ---------------------------------------------------------------------------

loc_128CA:
		cmpi.b	#2,d1
		bne.s	loc_12920
		move.b	flip_angle(a0),d0
		moveq	#0,d1
		move.b	status(a0),d2
		andi.b	#1,d2
		bne.s	loc_128FC
		andi.b	#$FC,render_flags(a0)
		addi.b	#$B,d0
		divu.w	#$16,d0
		add.b	d3,d0
		move.b	d0,mapping_frame(a0)
		move.b	#0,anim_frame_timer(a0)
		rts
; ---------------------------------------------------------------------------

loc_128FC:
		andi.b	#$FC,render_flags(a0)
		ori.b	#3,render_flags(a0)
		neg.b	d0
		addi.b	#$8F,d0
		divu.w	#$16,d0
		add.b	d3,d0
		move.b	d0,mapping_frame(a0)
		move.b	#0,anim_frame_timer(a0)
		rts
; ---------------------------------------------------------------------------

loc_12920:
		cmpi.b	#3,d1
		bne.s	loc_1297C
		move.b	flip_angle(a0),d0
		moveq	#0,d1
		move.b	status(a0),d2
		andi.b	#1,d2
		bne.s	loc_1295A
		andi.b	#$FC,render_flags(a0)
		ori.b	#2,render_flags(a0)
		neg.b	d0
		addi.b	#$8F,d0
		divu.w	#$16,d0
		add.b	d3,d0
		move.b	d0,mapping_frame(a0)
		move.b	#0,anim_frame_timer(a0)
		rts
; ---------------------------------------------------------------------------

loc_1295A:
		andi.b	#$FC,render_flags(a0)
		ori.b	#1,render_flags(a0)
		addi.b	#$B,d0
		divu.w	#$16,d0
		add.b	d3,d0
		move.b	d0,mapping_frame(a0)
		move.b	#0,anim_frame_timer(a0)
		rts
; ---------------------------------------------------------------------------

loc_1297C:
		cmpi.b	#4,d1
		bne.s	loc_129F6
		move.b	flip_angle(a0),d0
		moveq	#0,d1
		move.b	status(a0),d2
		andi.b	#1,d2
		bne.s	loc_129BC
		andi.b	#$FC,render_flags(a0)
		tst.b	flip_type(a0)
		bpl.s	loc_129A4
		addi.b	#$B,d0
		bra.s	loc_129A8
; ---------------------------------------------------------------------------

loc_129A4:
		addi.b	#$B,d0

loc_129A8:
		divu.w	#$16,d0
		addi.b	#$31,d0
		move.b	d0,mapping_frame(a0)
		move.b	#0,anim_frame_timer(a0)
		rts
; ---------------------------------------------------------------------------

loc_129BC:
		andi.b	#$FC,render_flags(a0)
		tst.b	flip_type(a0)
		bpl.s	loc_129D6
		ori.b	#3,render_flags(a0)
		neg.b	d0
		addi.b	#$8F,d0
		bra.s	loc_129E2
; ---------------------------------------------------------------------------

loc_129D6:
		ori.b	#3,render_flags(a0)
		neg.b	d0
		addi.b	#$8F,d0

loc_129E2:
		divu.w	#$16,d0
		addi.b	#$31,d0
		move.b	d0,mapping_frame(a0)
		move.b	#0,anim_frame_timer(a0)
		rts
; ---------------------------------------------------------------------------

loc_129F6:
		move.b	flip_angle(a0),d0
		andi.b	#$FC,render_flags(a0)
		moveq	#0,d1
		move.b	status(a0),d2
		andi.b	#1,d2
		beq.s	loc_12A12
		ori.b	#1,render_flags(a0)

loc_12A12:
		addi.b	#$B,d0
		divu.w	#$16,d0
		addi.b	#$31,d0
		move.b	d0,mapping_frame(a0)
		move.b	#0,anim_frame_timer(a0)
		rts
; ---------------------------------------------------------------------------

loc_12A2A:
		move.b	status(a0),d1
		andi.b	#1,d1
		andi.b	#$FC,render_flags(a0)
		or.b	d1,render_flags(a0)
		subq.b	#1,anim_frame_timer(a0)
		bpl.w	locret_12672
		move.w	ground_vel(a0),d2
		bpl.s	loc_12A4C
		neg.w	d2

loc_12A4C:
		lea	(AniSonic03).l,a1
		cmpi.w	#$600,d2
		bhs.s	loc_12A5E
		lea	(AniSonic02).l,a1

loc_12A5E:
		neg.w	d2
		addi.w	#$400,d2
		bpl.s	loc_12A68
		moveq	#0,d2

loc_12A68:
		lsr.w	#8,d2
		move.b	d2,anim_frame_timer(a0)
		bra.w	loc_1265A
; ---------------------------------------------------------------------------

loc_12A72:
		subq.b	#1,anim_frame_timer(a0)
		bpl.w	locret_12672
		move.w	ground_vel(a0),d2
		bmi.s	loc_12A82
		neg.w	d2

loc_12A82:
		addi.w	#$800,d2
		bpl.s	loc_12A8A
		moveq	#0,d2

loc_12A8A:
		lsr.w	#6,d2
		move.b	d2,anim_frame_timer(a0)
		lea	(AniSonic04).l,a1
		tst.b	(Super_Sonic_Knux_flag).w
		beq.s	loc_12AA2
		lea	(AniSuperSonic04).l,a1

loc_12AA2:
		bra.w	loc_1265A
; End of function Animate_Sonic

; ---------------------------------------------------------------------------
AniSonic:
		include "General/Sprites/Sonic/Anim - Sonic.asm"

; =============== S U B R O U T I N E =======================================


Sonic_Load_PLC:
		moveq	#0,d0
		move.b	mapping_frame(a0),d0

Sonic_Load_PLC2:
		cmp.b	(Player_prev_frame).w,d0
		beq.s	locret_12D20
		move.b	d0,(Player_prev_frame).w
		lea	(PLC_Sonic).l,a2
		tst.b	(Super_Sonic_Knux_flag).w
		beq.s	loc_12CD6
		lea	(PLC_SuperSonic).l,a2

loc_12CD6:
		add.w	d0,d0
		adda.w	(a2,d0.w),a2
		move.w	(a2)+,d5
		subq.w	#1,d5
		bmi.s	locret_12D20
		move.w	#tiles_to_bytes(ArtTile_Player_1),d4
		move.l	#ArtUnc_Sonic,d6
		cmpi.w	#2*$DA,d0
		blo.s	loc_12CF8
		move.l	#ArtUnc_Sonic_Extra,d6

loc_12CF8:
		moveq	#0,d1
		move.w	(a2)+,d1
		move.w	d1,d3
		lsr.w	#8,d3
		andi.w	#$F0,d3
		addi.w	#$10,d3
		andi.w	#$FFF,d1
		lsl.l	#5,d1
		add.l	d6,d1
		move.w	d4,d2
		add.w	d3,d4
		add.w	d3,d4
		jsr	(Add_To_DMA_Queue).l
		dbf	d5,loc_12CF8

locret_12D20:
		rts
; End of function Sonic_Load_PLC


; =============== S U B R O U T I N E =======================================


Perform_Player_DPLC:
		tst.b	character_id(a1)
		beq.s	Sonic_Load_PLC2
		cmpi.b	#1,character_id(a1)
		beq.w	Tails_Load_PLC2
		bra.w	Knuckles_Load_PLC2
; End of function Perform_Player_DPLC


; =============== S U B R O U T I N E =======================================


Animate_SonicKnuckles_2P:
		lea	(AniSonic2P).l,a1
		tst.b	character_id(a0)
		beq.s	loc_12D48
		lea	(AniKnuckles2P).l,a1

loc_12D48:
		moveq	#0,d0
		move.b	anim(a0),d0
		cmp.b	prev_anim(a0),d0
		beq.s	loc_12D6A
		move.b	d0,prev_anim(a0)
		move.b	#0,anim_frame(a0)
		move.b	#0,anim_frame_timer(a0)
		bclr	#Status_Push,status(a0)

loc_12D6A:
		add.w	d0,d0
		adda.w	(a1,d0.w),a1
		move.b	(a1),d0
		bmi.s	loc_12DDA
		move.b	status(a0),d1
		andi.b	#1,d1
		andi.b	#$FC,render_flags(a0)
		or.b	d1,render_flags(a0)
		subq.b	#1,anim_frame_timer(a0)
		bpl.s	locret_12DA8
		move.b	d0,anim_frame_timer(a0)

loc_12D90:
		moveq	#0,d1
		move.b	anim_frame(a0),d1
		move.b	1(a1,d1.w),d0
		cmpi.b	#$FC,d0
		bhs.s	loc_12DAA

loc_12DA0:
		move.b	d0,mapping_frame(a0)
		addq.b	#1,anim_frame(a0)

locret_12DA8:
		rts
; ---------------------------------------------------------------------------

loc_12DAA:
		addq.b	#1,d0
		bne.s	loc_12DBA
		move.b	#0,anim_frame(a0)
		move.b	1(a1),d0
		bra.s	loc_12DA0
; ---------------------------------------------------------------------------

loc_12DBA:
		addq.b	#1,d0
		bne.s	loc_12DCE
		move.b	2(a1,d1.w),d0
		sub.b	d0,anim_frame(a0)
		sub.b	d0,d1
		move.b	1(a1,d1.w),d0
		bra.s	loc_12DA0
; ---------------------------------------------------------------------------

loc_12DCE:
		addq.b	#1,d0
		bne.s	locret_12DD8
		move.b	2(a1,d1.w),anim(a0)

locret_12DD8:
		rts
; ---------------------------------------------------------------------------

loc_12DDA:
		addq.b	#1,d0
		bne.w	loc_12EF4
		moveq	#0,d0
		move.b	flip_angle(a0),d0
		bne.w	loc_12E8E
		moveq	#0,d1
		move.b	angle(a0),d0
		bmi.s	loc_12DF6
		beq.s	loc_12DF6
		subq.b	#1,d0

loc_12DF6:
		move.b	status(a0),d2
		andi.b	#1,d2
		bne.s	loc_12E02
		not.b	d0

loc_12E02:
		addi.b	#$10,d0
		bpl.s	loc_12E0A
		moveq	#3,d1

loc_12E0A:
		andi.b	#$FC,render_flags(a0)
		eor.b	d1,d2
		or.b	d2,render_flags(a0)
		btst	#Status_Push,status(a0)
		bne.w	loc_12F3C
		lsr.b	#5,d0
		andi.b	#3,d0
		move.w	ground_vel(a0),d2
		bpl.s	loc_12E2E
		neg.w	d2

loc_12E2E:
		tst.b	status_secondary(a0)
		bpl.w	loc_12E38
		add.w	d2,d2

loc_12E38:
		move.b	d0,d3
		lea	(AniSonic2P01).l,a1
		cmpi.w	#$600,d2
		bhs.s	loc_12E4E
		lea	(AniSonic2P00).l,a1
		add.b	d0,d0

loc_12E4E:
		add.b	d0,d3
		moveq	#0,d1
		move.b	anim_frame(a0),d1
		move.b	1(a1,d1.w),d0
		cmpi.b	#-1,d0
		bne.s	loc_12E6A
		move.b	#0,anim_frame(a0)
		move.b	1(a1),d0

loc_12E6A:
		move.b	d0,mapping_frame(a0)
		add.b	d3,mapping_frame(a0)
		subq.b	#1,anim_frame_timer(a0)
		bpl.s	locret_12E8C
		neg.w	d2
		addi.w	#$800,d2
		bpl.s	loc_12E82
		moveq	#0,d2

loc_12E82:
		lsr.w	#8,d2
		move.b	d2,anim_frame_timer(a0)
		addq.b	#1,anim_frame(a0)

locret_12E8C:
		rts
; ---------------------------------------------------------------------------

loc_12E8E:
		move.b	flip_angle(a0),d0
		moveq	#0,d1
		move.b	status(a0),d2
		andi.b	#1,d2
		bne.s	loc_12EBC
		andi.b	#$FC,render_flags(a0)
		addi.b	#$16,d0
		divu.w	#$2C,d0
		addi.b	#$15,d0
		move.b	d0,mapping_frame(a0)
		move.b	#0,anim_frame_timer(a0)
		rts
; ---------------------------------------------------------------------------

loc_12EBC:
		andi.b	#$FC,render_flags(a0)
		tst.b	flip_type(a0)
		bpl.s	loc_12ED4
		ori.b	#1,render_flags(a0)
		addi.b	#$16,d0
		bra.s	loc_12EE0
; ---------------------------------------------------------------------------

loc_12ED4:
		ori.b	#3,render_flags(a0)
		neg.b	d0
		addi.b	#$9A,d0

loc_12EE0:
		divu.w	#$2C,d0
		addi.b	#$15,d0
		move.b	d0,mapping_frame(a0)
		move.b	#0,anim_frame_timer(a0)
		rts
; ---------------------------------------------------------------------------

loc_12EF4:
		subq.b	#1,anim_frame_timer(a0)
		bpl.w	locret_12DA8
		move.w	ground_vel(a0),d2
		bpl.s	loc_12F04
		neg.w	d2

loc_12F04:
		lea	(AniSonic2P03).l,a1
		cmpi.w	#$600,d2
		bhs.s	loc_12F16
		lea	(AniSonic2P02).l,a1

loc_12F16:
		neg.w	d2
		addi.w	#$400,d2
		bpl.s	loc_12F20
		moveq	#0,d2

loc_12F20:
		lsr.w	#8,d2
		move.b	d2,anim_frame_timer(a0)
		move.b	status(a0),d1
		andi.b	#1,d1
		andi.b	#$FC,render_flags(a0)
		or.b	d1,render_flags(a0)
		bra.w	loc_12D90
; ---------------------------------------------------------------------------

loc_12F3C:
		subq.b	#1,anim_frame_timer(a0)
		bpl.w	locret_12DA8
		move.w	ground_vel(a0),d2
		bmi.s	loc_12F4C
		neg.w	d2

loc_12F4C:
		addi.w	#$800,d2
		bpl.s	loc_12F54
		moveq	#0,d2

loc_12F54:
		lsr.w	#6,d2
		lea	(AniSonic2P04).l,a1
		tst.b	character_id(a0)
		beq.s	loc_12F6A
		lea	(AniKnuckles2P04).l,a1
		lsr.w	#2,d2

loc_12F6A:
		move.b	d2,anim_frame_timer(a0)
		move.b	status(a0),d1
		andi.b	#1,d1
		andi.b	#$FC,render_flags(a0)
		or.b	d1,render_flags(a0)
		bra.w	loc_12D90
; End of function Animate_SonicKnuckles_2P

; ---------------------------------------------------------------------------
AniSonic2P:
		include "General/Sprites/Sonic/Anim - Sonic Knuckles 2P.asm"

; =============== S U B R O U T I N E =======================================


SonicKnuckles2P_Load_PLC:
		moveq	#0,d0
		move.b	mapping_frame(a0),d0
		lea	(PLC_Sonic2P).l,a2
		move.l	#ArtUnc_Sonic2P,d6
		tst.b	character_id(a0)
		beq.s	loc_130BE
		lea	(PLC_Knuckles2P).l,a2
		move.l	#ArtUnc_Knuckles2P,d6

loc_130BE:
		add.w	d0,d0
		adda.w	(a2,d0.w),a2
		move.w	(a2)+,d5
		subq.w	#1,d5
		bmi.s	locret_13100
		move.w	#tiles_to_bytes(ArtTile_Player_1),d4
		cmpa.w	#Player_1,a0
		beq.s	loc_130D8
		move.w	#tiles_to_bytes(ArtTile_Player_2),d4

loc_130D8:
		moveq	#0,d1
		move.w	(a2)+,d1
		move.w	d1,d3
		lsr.w	#8,d3
		andi.w	#$F0,d3
		addi.w	#$10,d3
		andi.w	#$FFF,d1
		lsl.l	#5,d1
		add.l	d6,d1
		move.w	d4,d2
		add.w	d3,d4
		add.w	d3,d4
		jsr	(Add_To_DMA_Queue).l
		dbf	d5,loc_130D8

locret_13100:
		rts
; End of function SonicKnuckles2P_Load_PLC

; ---------------------------------------------------------------------------

Obj_Tails2P:
		cmpa.w	#Player_1,a0
		bne.s	loc_13130
		lea	(Max_speed).w,a4
		lea	(Distance_from_top).w,a5
		lea	(Dust).w,a6
		move.b	(Player_2+character_id).w,d0
		cmp.b	character_id(a0),d0
		bne.s	loc_13124
		bchg	#3,render_flags(a0)

loc_13124:
		tst.w	(Debug_placement_mode).w
		beq.s	loc_1314C
		jmp	(DebugMode).l
; ---------------------------------------------------------------------------

loc_13130:
		lea	(Max_speed_P2).w,a4
		lea	(Distance_from_top_P2).w,a5
		lea	(Dust_P2).w,a6
		move.b	(Player_1+character_id).w,d0
		cmp.b	character_id(a0),d0
		bne.s	loc_1314C
		bchg	#4,render_flags(a0)

loc_1314C:
		moveq	#0,d0
		move.b	routine(a0),d0
		move.w	Tails2P_Index(pc,d0.w),d1
		jmp	Tails2P_Index(pc,d1.w)
; ---------------------------------------------------------------------------
Tails2P_Index:
		dc.w loc_13166-Tails2P_Index
		dc.w loc_13274-Tails2P_Index
		dc.w loc_1569C-Tails2P_Index
		dc.w loc_1578E-Tails2P_Index
		dc.w loc_157E0-Tails2P_Index
		dc.w loc_157F4-Tails2P_Index
; ---------------------------------------------------------------------------

loc_13166:
		addq.b	#2,routine(a0)
		move.b	#$B,y_radius(a0)
		move.b	#5,x_radius(a0)
		move.b	#$B,default_y_radius(a0)
		move.b	#5,default_x_radius(a0)
		move.l	#Map_Tails2P,mappings(a0)
		move.w	#$100,priority(a0)
		move.b	#$C,width_pixels(a0)
		move.b	#$C,height_pixels(a0)
		move.b	#$84,render_flags(a0)
		move.b	#1,character_id(a0)
		lea	(Character_Speeds).l,a1
		moveq	#0,d0
		move.b	character_id(a0),d0
		lsl.w	#3,d0
		lea	(a1,d0.w),a1
		move.w	(a1)+,Max_speed_P2-Max_speed_P2(a4)
		move.w	(a1)+,Acceleration_P2-Max_speed_P2(a4)
		move.w	(a1)+,Deceleration_P2-Max_speed_P2(a4)
		tst.b	(Last_star_post_hit).w
		bne.w	loc_13250
		move.b	#$C,top_solid_bit(a0)
		move.b	#$D,lrb_solid_bit(a0)
		cmpa.w	#Player_1,a0
		bne.s	loc_13218
		move.w	#make_art_tile(ArtTile_Player_1,0,0),art_tile(a0)
		cmpi.b	#$12,(Current_zone).w
		bne.s	loc_131F2
		ori.w	#high_priority,art_tile(a0)

loc_131F2:
		move.w	x_pos(a0),(Saved_X_pos).w
		move.w	y_pos(a0),(Saved_Y_pos).w
		move.w	art_tile(a0),(Saved_art_tile).w
		move.w	top_solid_bit(a0),(Saved_solid_bits).w
		move.l	#Obj_Tails2P_Tail,(Tails_tails_2P).w
		move.w	a0,(Tails_tails_2P+$30).w
		bra.s	loc_13250
; ---------------------------------------------------------------------------

loc_13218:
		move.w	#make_art_tile(ArtTile_Player_2,0,0),art_tile(a0)
		cmpi.b	#$12,(Current_zone).w
		bne.s	loc_1322C
		ori.w	#high_priority,art_tile(a0)

loc_1322C:
		move.w	x_pos(a0),(Saved2_X_pos).w
		move.w	y_pos(a0),(Saved2_Y_pos).w
		move.w	art_tile(a0),(Saved2_art_tile).w
		move.w	top_solid_bit(a0),(Saved2_solid_bits).w
		move.l	#Obj_Tails2P_Tail,(Tails_tails).w
		move.w	a0,(Tails_tails+$30).w

loc_13250:
		move.b	#0,flips_remaining(a0)
		move.b	#4,flip_speed(a0)
		move.b	#30,air_left(a0)
		move.w	#0,(Tails_CPU_routine).w
		move.w	#10*60,(Tails_CPU_idle_timer).w
		move.w	#0,(Tails_CPU_flight_timer).w

loc_13274:
		tst.w	(Debug_mode_flag).w
		beq.s	loc_13294
		cmpa.w	#Player_1,a0
		bne.s	loc_13294
		btst	#button_B,(Ctrl_1_pressed).w
		beq.s	loc_13294
		move.w	#1,(Debug_placement_mode).w
		clr.b	(Ctrl_1_locked).w
		rts
; ---------------------------------------------------------------------------

loc_13294:
		cmpa.w	#Player_1,a0
		bne.s	loc_132B4
		move.w	(Ctrl_1_logical).w,(Ctrl_2_logical).w
		tst.b	(Ctrl_1_locked).w
		bne.s	loc_132C0
		move.w	(Ctrl_1).w,(Ctrl_2_logical).w
		move.w	(Ctrl_1).w,(Ctrl_1_logical).w
		bra.s	loc_132C0
; ---------------------------------------------------------------------------

loc_132B4:
		tst.b	(Ctrl_2_locked).w
		bne.s	loc_132C0
		move.w	(Ctrl_2).w,(Ctrl_2_logical).w

loc_132C0:
		bsr.w	Tails_Display
		btst	#0,object_control(a0)
		bne.s	loc_132DE
		moveq	#0,d0
		move.b	status(a0),d0
		andi.w	#6,d0
		move.w	off_1332E(pc,d0.w),d1
		jsr	off_1332E(pc,d1.w)

loc_132DE:
		cmpi.w	#-$100,(Camera_min_Y_pos).w
		bne.s	loc_132EE
		move.w	(Screen_Y_wrap_value).w,d0
		and.w	d0,y_pos(a0)

loc_132EE:
		move.w	(Screen_X_wrap_value).w,d0
		and.w	d0,x_pos(a0)
		addi.w	#$400,x_pos(a0)
		bsr.w	Sonic_RecordPos
		move.b	(Primary_Angle).w,next_tilt(a0)
		move.b	(Secondary_Angle).w,tilt(a0)
		btst	#1,object_control(a0)
		bne.s	loc_1331C
		bsr.w	Animate_Tails2P
		bsr.w	Tails2P_Load_PLC

loc_1331C:
		move.b	object_control(a0),d0
		andi.b	#$A0,d0
		bne.s	locret_1332C
		jsr	(TouchResponse_CompetitionMode).l

locret_1332C:
		rts
; ---------------------------------------------------------------------------
off_1332E:
		dc.w loc_13336-off_1332E
		dc.w loc_1335A-off_1332E
		dc.w loc_1346A-off_1332E
		dc.w loc_1348C-off_1332E
; ---------------------------------------------------------------------------

loc_13336:
		bsr.w	sub_13520
		bsr.w	Tails_Jump
		bsr.w	Player_SlopeResist
		bsr.w	Tails_InputAcceleration_Path
		bsr.w	sub_134BA
		jsr	(MoveSprite2).l
		bsr.w	Player_AnglePos
		bsr.w	Player_SlopeRepel
		rts
; ---------------------------------------------------------------------------

loc_1335A:
		tst.b	double_jump_flag(a0)
		bne.s	loc_1338E
		bsr.w	Tails_JumpHeight
		bsr.w	Tails_InputAcceleration_Freespace
		jsr	(MoveSprite).l
		btst	#Status_Underwater,status(a0)
		beq.s	loc_1337C
		subi.w	#$28,y_vel(a0)

loc_1337C:
		bsr.w	Player_JumpAngle
		movem.l	a4-a6,-(sp)
		bsr.w	Tails_DoLevelCollision
		movem.l	(sp)+,a4-a6
		rts
; ---------------------------------------------------------------------------

loc_1338E:
		bsr.w	sub_133AE
		bsr.w	Tails_InputAcceleration_Freespace
		jsr	(MoveSprite2).l
		bsr.w	Player_JumpAngle
		movem.l	a4-a6,-(sp)
		bsr.w	Tails_DoLevelCollision
		movem.l	(sp)+,a4-a6
		rts

; =============== S U B R O U T I N E =======================================


sub_133AE:
		move.b	(Level_frame_counter+1).w,d0
		andi.b	#1,d0
		beq.s	loc_133C2
		tst.b	double_jump_property(a0)
		beq.s	loc_133C2
		subq.b	#1,double_jump_property(a0)

loc_133C2:
		cmpi.b	#1,double_jump_flag(a0)
		beq.s	loc_133EC
		cmpi.w	#-$100,y_vel(a0)
		blt.s	loc_133E4
		subi.w	#$20,y_vel(a0)
		addq.b	#1,double_jump_flag(a0)
		cmpi.b	#$20,double_jump_flag(a0)
		bne.s	loc_133EA

loc_133E4:
		move.b	#1,double_jump_flag(a0)

loc_133EA:
		bra.s	loc_1341E
; ---------------------------------------------------------------------------

loc_133EC:
		move.b	(Ctrl_2_pressed_logical).w,d0
		andi.b	#button_A_mask|button_B_mask|button_C_mask,d0
		beq.s	loc_13418
		cmpi.w	#-$100,y_vel(a0)
		blt.s	loc_13418
		tst.b	double_jump_property(a0)
		beq.s	loc_13418
		btst	#Status_Underwater,status(a0)
		beq.s	loc_13412
		tst.b	(Flying_carrying_Sonic_flag).w
		bne.s	loc_13418

loc_13412:
		move.b	#2,double_jump_flag(a0)

loc_13418:
		addi.w	#8,y_vel(a0)

loc_1341E:
		move.w	(Camera_min_Y_pos).w,d0
		addi.w	#$10,d0
		cmp.w	y_pos(a0),d0
		blt.s	loc_13438
		tst.w	y_vel(a0)
		bpl.s	loc_13438
		move.w	#0,y_vel(a0)

loc_13438:
		tst.b	double_jump_property(a0)
		bne.s	loc_13454
		move.b	(Level_frame_counter+1).w,d0
		addq.b	#8,d0
		andi.b	#$F,d0
		bne.s	locret_13452
		moveq	#signextendB(sfx_FlyTired),d0
		jsr	(Play_SFX).l

locret_13452:
		rts
; ---------------------------------------------------------------------------

loc_13454:
		move.b	(Level_frame_counter+1).w,d0
		addq.b	#8,d0
		andi.b	#$F,d0
		bne.s	locret_13468
		moveq	#signextendB(sfx_Flying),d0
		jsr	(Play_SFX).l

locret_13468:
		rts
; End of function sub_133AE

; ---------------------------------------------------------------------------

loc_1346A:
		tst.b	spin_dash_flag(a0)
		bne.s	loc_13474
		bsr.w	Tails_Jump

loc_13474:
		bsr.w	Player_RollRepel
		bsr.w	Tails_RollSpeed
		jsr	(MoveSprite2).l
		bsr.w	Player_AnglePos
		bsr.w	Player_SlopeRepel
		rts
; ---------------------------------------------------------------------------

loc_1348C:
		bsr.w	Tails_JumpHeight
		bsr.w	Tails_InputAcceleration_Freespace
		jsr	(MoveSprite).l
		btst	#Status_Underwater,status(a0)
		beq.s	loc_134A8
		subi.w	#$28,y_vel(a0)

loc_134A8:
		bsr.w	Player_JumpAngle
		movem.l	a4-a6,-(sp)
		bsr.w	Tails_DoLevelCollision
		movem.l	(sp)+,a4-a6
		rts

; =============== S U B R O U T I N E =======================================


sub_134BA:
		tst.b	status_secondary(a0)
		bmi.s	locret_134E0
		move.w	ground_vel(a0),d0
		bpl.s	loc_134C8
		neg.w	d0

loc_134C8:
		cmpi.w	#$80,d0
		blo.s	locret_134E0
		move.b	(Ctrl_2_held_logical).w,d0
		andi.b	#button_left_mask|button_right_mask,d0
		bne.s	locret_134E0
		btst	#button_down,(Ctrl_2_held_logical).w
		bne.s	loc_134E2

locret_134E0:
		rts
; ---------------------------------------------------------------------------

loc_134E2:
		btst	#Status_Roll,status(a0)
		beq.s	loc_134EC
		rts
; ---------------------------------------------------------------------------

loc_134EC:
		bset	#Status_Roll,status(a0)
		move.b	#7,y_radius(a0)
		move.b	#3,x_radius(a0)
		move.b	#2,anim(a0)
		addq.w	#4,y_pos(a0)
		move.w	#sfx_Roll,d0
		jsr	(Play_SFX).l
		tst.w	ground_vel(a0)
		bne.s	locret_1351E
		move.w	#$200,ground_vel(a0)

locret_1351E:
		rts
; End of function sub_134BA


; =============== S U B R O U T I N E =======================================


sub_13520:
		tst.b	spin_dash_flag(a0)
		bne.s	loc_13570
		cmpi.b	#8,anim(a0)
		bne.s	locret_1356E
		move.b	(Ctrl_2_pressed_logical).w,d0
		andi.b	#button_A_mask|button_B_mask|button_C_mask,d0
		beq.w	locret_1356E
		move.b	#9,anim(a0)
		move.w	#signextendB(sfx_Spindash),d0
		jsr	(Play_SFX).l
		addq.l	#4,sp
		move.b	#1,spin_dash_flag(a0)
		move.w	#0,spin_dash_counter(a0)
		cmpi.b	#12,air_left(a0)
		blo.s	loc_13566
		move.b	#2,anim(a6)

loc_13566:
		bsr.w	Tails_Check_Screen_Boundaries
		bsr.w	Player_AnglePos

locret_1356E:
		rts
; ---------------------------------------------------------------------------

loc_13570:
		move.b	(Ctrl_2_held_logical).w,d0
		btst	#button_down,d0
		bne.w	loc_13600
		move.b	#7,y_radius(a0)
		move.b	#3,x_radius(a0)
		move.b	#2,anim(a0)
		addq.w	#4,y_pos(a0)
		move.b	#0,spin_dash_flag(a0)
		moveq	#0,d0
		move.b	spin_dash_counter(a0),d0
		add.w	d0,d0
		move.w	word_135EE(pc,d0.w),ground_vel(a0)
		move.w	ground_vel(a0),d0
		subi.w	#$800,d0
		add.w	d0,d0
		andi.w	#$1F00,d0
		neg.w	d0
		addi.w	#$2000,d0
		lea	(H_scroll_frame_offset).w,a1
		cmpa.w	#Player_1,a0
		beq.s	loc_135C8
		lea	(H_scroll_frame_offset_P2).w,a1

loc_135C8:
		move.w	d0,(a1)
		btst	#Status_Facing,status(a0)
		beq.s	loc_135D6
		neg.w	ground_vel(a0)

loc_135D6:
		bset	#Status_Roll,status(a0)
		move.b	#0,anim(a6)
		move.w	#signextendB(sfx_Dash),d0
		jsr	(Play_SFX).l
		bra.s	loc_13648
; ---------------------------------------------------------------------------
word_135EE:
		dc.w   $800
		dc.w   $880
		dc.w   $900
		dc.w   $980
		dc.w   $A00
		dc.w   $A80
		dc.w   $B00
		dc.w   $B80
		dc.w   $C00
; ---------------------------------------------------------------------------

loc_13600:
		tst.w	spin_dash_counter(a0)
		beq.s	loc_13618
		move.w	spin_dash_counter(a0),d0
		lsr.w	#5,d0
		sub.w	d0,spin_dash_counter(a0)
		bcc.s	loc_13618
		move.w	#0,spin_dash_counter(a0)

loc_13618:
		move.b	(Ctrl_2_pressed_logical).w,d0
		andi.b	#button_A_mask|button_B_mask|button_C_mask,d0
		beq.w	loc_13648
		move.w	#9<<8,anim(a0)	; and prev_anim
		move.w	#signextendB(sfx_Spindash),d0
		jsr	(Play_SFX).l
		addi.w	#$200,spin_dash_counter(a0)
		cmpi.w	#$800,spin_dash_counter(a0)
		blo.s	loc_13648
		move.w	#$800,spin_dash_counter(a0)

loc_13648:
		addq.l	#4,sp
		cmpi.w	#$60,(a5)
		beq.s	loc_13656
		bcc.s	loc_13654
		addq.w	#4,(a5)

loc_13654:
		subq.w	#2,(a5)

loc_13656:
		bsr.w	Player_AnglePos
		rts
; End of function sub_13520

; ---------------------------------------------------------------------------

Obj_Tails:
		lea	(Max_speed_P2).w,a4
		lea	(Distance_from_top_P2).w,a5
		lea	(Dust_P2).w,a6
		cmpi.w	#2,(Player_mode).w
		bne.s	Tails_Normal
		tst.w	(Debug_placement_mode).w
		beq.s	Tails_Normal
		cmpi.b	#1,(Debug_placement_type).w
		beq.s	loc_136A8
		btst	#button_B,(Ctrl_1_pressed).w
		beq.s	loc_1368C
		move.w	#0,(Debug_placement_mode).w

loc_1368C:
		addq.b	#1,mapping_frame(a0)
		cmpi.b	#$FB,mapping_frame(a0)
		blo.s	loc_1369E
		move.b	#0,mapping_frame(a0)

loc_1369E:
		bsr.w	Tails_Load_PLC
		jmp	(Draw_Sprite).l
; ---------------------------------------------------------------------------

loc_136A8:
		jmp	(DebugMode).l
; ---------------------------------------------------------------------------

Tails_Normal:
		moveq	#0,d0
		move.b	routine(a0),d0
		move.w	Tails_Index(pc,d0.w),d1
		jmp	Tails_Index(pc,d1.w)
; ---------------------------------------------------------------------------
Tails_Index:
		dc.w Tails_Init-Tails_Index
		dc.w Tails_Control-Tails_Index
		dc.w loc_1569C-Tails_Index
		dc.w loc_1578E-Tails_Index
		dc.w loc_157E0-Tails_Index
		dc.w loc_157F4-Tails_Index
		dc.w loc_15810-Tails_Index
; ---------------------------------------------------------------------------

Tails_Init:
		addq.b	#2,routine(a0)
		move.b	#$F,y_radius(a0)
		move.b	#9,x_radius(a0)
		move.b	#$F,default_y_radius(a0)
		move.b	#9,default_x_radius(a0)
		move.l	#Map_Tails,mappings(a0)
		move.w	#$100,priority(a0)
		move.b	#$18,width_pixels(a0)
		move.b	#$18,height_pixels(a0)
		move.b	#$84,render_flags(a0)
		move.b	#1,character_id(a0)
		move.w	#$600,Max_speed_P2-Max_speed_P2(a4)
		move.w	#$C,Acceleration_P2-Max_speed_P2(a4)
		move.w	#$80,Deceleration_P2-Max_speed_P2(a4)
		cmpi.w	#2,(Player_mode).w
		bne.s	loc_1375E
		tst.b	(Last_star_post_hit).w
		bne.s	Tails_Init_Continued
		move.w	#make_art_tile(ArtTile_Player_2,0,0),art_tile(a0)
		move.b	#$C,top_solid_bit(a0)
		move.b	#$D,lrb_solid_bit(a0)
		cmpi.b	#2,(Special_bonus_entry_flag).w
		beq.s	Tails_Init_Continued
		move.w	x_pos(a0),(Saved_X_pos).w
		move.w	y_pos(a0),(Saved_Y_pos).w
		move.w	art_tile(a0),(Saved_art_tile).w
		move.w	top_solid_bit(a0),(Saved_solid_bits).w
		bra.s	Tails_Init_Continued
; ---------------------------------------------------------------------------

loc_1375E:
		move.w	#make_art_tile(ArtTile_Player_2,0,0),art_tile(a0)
		move.w	(Player_1+top_solid_bit).w,top_solid_bit(a0)
		tst.w	(Player_1+art_tile).w
		bpl.s	Tails_Init_Continued
		ori.w	#high_priority,art_tile(a0)

Tails_Init_Continued:
		move.b	#0,flips_remaining(a0)
		move.b	#4,flip_speed(a0)
		move.b	#0,(Super_Tails_flag).w
		move.b	#30,air_left(a0)
		cmpi.w	#$20,(Tails_CPU_routine).w
		beq.s	loc_137A4
		cmpi.w	#$12,(Tails_CPU_routine).w
		beq.s	loc_137A4
		move.w	#0,(Tails_CPU_routine).w

loc_137A4:
		move.w	#0,(Tails_CPU_idle_timer).w
		move.w	#0,(Tails_CPU_flight_timer).w
		move.l	#Obj_Tails_Tail,(Tails_tails).w
		move.w	a0,(Tails_tails+$30).w
		move.b	(Last_star_post_hit).w,(Tails_CPU_star_post_flag).w
		rts
; ---------------------------------------------------------------------------

Tails_Control:
		cmpi.w	#2,(Player_mode).w
		bne.s	loc_13808
		tst.w	(Debug_mode_flag).w
		beq.s	loc_13808
		bclr	#button_A,(Ctrl_1_pressed).w
		beq.s	loc_137E0
		eori.b	#1,(Reverse_gravity_flag).w

loc_137E0:
		btst	#button_B,(Ctrl_1_pressed).w
		beq.s	loc_13808
		move.w	#1,(Debug_placement_mode).w
		clr.b	(Ctrl_1_locked).w
		btst	#button_C,(Ctrl_1_held).w
		beq.s	locret_13806
		move.w	#2,(Debug_placement_mode).w
		move.b	#0,anim(a0)

locret_13806:
		rts
; ---------------------------------------------------------------------------

loc_13808:
		cmpa.w	#Player_1,a0
		bne.s	loc_13830
		move.w	(Ctrl_1_logical).w,(Ctrl_2_logical).w
		tst.b	(Ctrl_1_locked).w
		bne.s	loc_1384A
		move.w	(Ctrl_1).w,(Ctrl_2_logical).w
		move.w	(Ctrl_1).w,(Ctrl_1_logical).w
		cmpi.w	#$1A,(Tails_CPU_routine).w
		bhs.s	loc_13840
		bra.s	loc_1384A
; ---------------------------------------------------------------------------

loc_13830:
		tst.b	(Ctrl_2_locked).w
		beq.s	loc_1383A
		bpl.s	loc_13840
		bra.s	loc_1384A
; ---------------------------------------------------------------------------

loc_1383A:
		move.w	(Ctrl_2).w,(Ctrl_2_logical).w

loc_13840:
		tst.w	(Competition_mode).w
		bne.s	loc_1384A
		bsr.w	Tails_CPU_Control

loc_1384A:
		btst	#0,object_control(a0)
		beq.s	loc_13872
		move.b	#0,double_jump_flag(a0)
		tst.b	(Flying_carrying_Sonic_flag).w
		beq.s	loc_1388C
		lea	(Player_1).w,a1
		clr.b	object_control(a1)
		bset	#Status_InAir,status(a1)
		clr.w	(Flying_carrying_Sonic_flag).w
		bra.s	loc_1388C
; ---------------------------------------------------------------------------

loc_13872:
		movem.l	a4-a6,-(sp)
		moveq	#0,d0
		move.b	status(a0),d0
		andi.w	#6,d0
		move.w	Tails_Modes(pc,d0.w),d1
		jsr	Tails_Modes(pc,d1.w)
		movem.l	(sp)+,a4-a6

loc_1388C:
		cmpi.w	#-$100,(Camera_min_Y_pos).w
		bne.s	loc_1389C
		move.w	(Screen_Y_wrap_value).w,d0
		and.w	d0,y_pos(a0)

loc_1389C:
		bsr.s	Tails_Display
		bsr.w	Tails_Super
		bsr.w	Sonic_RecordPos
		bsr.w	Tails_Water
		move.b	(Primary_Angle).w,next_tilt(a0)
		move.b	(Secondary_Angle).w,tilt(a0)
		tst.b	(WindTunnel_flag_P2).w
		beq.s	loc_138C8
		tst.b	anim(a0)
		bne.s	loc_138C8
		move.b	prev_anim(a0),anim(a0)

loc_138C8:
		btst	#1,object_control(a0)
		bne.s	loc_138E4
		bsr.w	Animate_Tails
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_138E0
		eori.b	#2,render_flags(a0)

loc_138E0:
		bsr.w	Tails_Load_PLC

loc_138E4:
		move.b	object_control(a0),d0
		andi.b	#$A0,d0
		bne.s	locret_138F4
		jsr	(TouchResponse).l

locret_138F4:
		rts
; ---------------------------------------------------------------------------
Tails_Modes:
		dc.w Tails_Stand_Path-Tails_Modes
		dc.w Tails_Stand_Freespace-Tails_Modes
		dc.w Tails_Spin_Path-Tails_Modes
		dc.w Tails_Spin_Freespace-Tails_Modes
; ---------------------------------------------------------------------------

Tails_Display:
		move.b	invulnerability_timer(a0),d0
		beq.s	loc_1390C
		subq.b	#1,invulnerability_timer(a0)
		lsr.b	#3,d0
		bcc.s	loc_13912

loc_1390C:
		jsr	(Draw_Sprite).l

loc_13912:
		btst	#Status_Invincible,status_secondary(a0)
		beq.s	loc_1394E
		tst.b	invincibility_timer(a0)
		beq.s	loc_1394E
		move.b	(Level_frame_counter+1).w,d0
		andi.b	#7,d0
		bne.s	loc_1394E
		subq.b	#1,invincibility_timer(a0)
		bne.s	loc_1394E
		tst.b	(Boss_flag).w
		bne.s	loc_13948
		cmpi.b	#12,air_left(a0)
		blo.s	loc_13948
		move.w	(Current_music).w,d0
		jsr	(Play_Music).l

loc_13948:
		bclr	#Status_Invincible,status_secondary(a0)

loc_1394E:
		btst	#Status_SpeedShoes,status_secondary(a0)
		beq.s	locret_139A6
		tst.b	speed_shoes_timer(a0)
		beq.s	locret_139A6
		move.b	(Level_frame_counter+1).w,d0
		andi.b	#7,d0
		bne.s	locret_139A6
		subq.b	#1,speed_shoes_timer(a0)
		bne.s	locret_139A6
		tst.w	(Competition_mode).w
		bne.s	loc_139A8
		move.w	#$600,Max_speed_P2-Max_speed_P2(a4)
		move.w	#$C,Acceleration_P2-Max_speed_P2(a4)
		move.w	#$80,Deceleration_P2-Max_speed_P2(a4)
		tst.b	(Super_Tails_flag).w
		beq.s	loc_13998
		move.w	#$800,Max_speed_P2-Max_speed_P2(a4)
		move.w	#$18,Acceleration_P2-Max_speed_P2(a4)
		move.w	#$C0,Deceleration_P2-Max_speed_P2(a4)

loc_13998:
		bclr	#Status_SpeedShoes,status_secondary(a0)
		moveq	#0,d0
		jmp	(Change_Music_Tempo).l
; ---------------------------------------------------------------------------

locret_139A6:
		rts
; ---------------------------------------------------------------------------

loc_139A8:
		lea	(Character_Speeds).l,a1
		moveq	#0,d0
		move.b	character_id(a0),d0
		lsl.w	#3,d0
		lea	(a1,d0.w),a1
		move.w	(a1)+,Max_speed_P2-Max_speed_P2(a4)
		move.w	(a1)+,Acceleration_P2-Max_speed_P2(a4)
		move.w	(a1)+,Deceleration_P2-Max_speed_P2(a4)
		bclr	#Status_SpeedShoes,status_secondary(a0)
		rts

; =============== S U B R O U T I N E =======================================


Tails_CPU_Control:
		move.b	(Ctrl_2_held_logical).w,d0
		andi.b	#button_up_mask|button_down_mask|button_left_mask|button_right_mask|button_B_mask|button_C_mask|button_A_mask,d0
		beq.s	loc_139DC
		move.w	#10*60,(Tails_CPU_idle_timer).w

loc_139DC:
		lea	(Player_1).w,a1
		move.w	(Tails_CPU_routine).w,d0
		move.w	Tails_CPU_Control_Index(pc,d0.w),d0
		jmp	Tails_CPU_Control_Index(pc,d0.w)
; End of function Tails_CPU_Control

; ---------------------------------------------------------------------------
Tails_CPU_Control_Index:
		dc.w loc_13A10-Tails_CPU_Control_Index
		dc.w Tails_Catch_Up_Flying-Tails_CPU_Control_Index
		dc.w Tails_FlySwim_Unknown-Tails_CPU_Control_Index
		dc.w loc_13D4A-Tails_CPU_Control_Index
		dc.w loc_13F40-Tails_CPU_Control_Index
		dc.w locret_13FC0-Tails_CPU_Control_Index
		dc.w loc_13FC2-Tails_CPU_Control_Index
		dc.w loc_13FFA-Tails_CPU_Control_Index
		dc.w loc_1408A-Tails_CPU_Control_Index
		dc.w loc_140C6-Tails_CPU_Control_Index
		dc.w loc_140CE-Tails_CPU_Control_Index
		dc.w loc_14106-Tails_CPU_Control_Index
		dc.w loc_1414C-Tails_CPU_Control_Index
		dc.w loc_141F2-Tails_CPU_Control_Index
		dc.w loc_1421C-Tails_CPU_Control_Index
		dc.w loc_14254-Tails_CPU_Control_Index
		dc.w loc_1425C-Tails_CPU_Control_Index
		dc.w loc_14286-Tails_CPU_Control_Index
; ---------------------------------------------------------------------------

loc_13A10:
		tst.b	(Tails_CPU_star_post_flag).w
		bne.w	loc_13AF4
		cmpi.w	#0,(Current_zone_and_act).w
		bne.s	loc_13A32
		bsr.w	sub_13ECA
		move.w	#$A,(Tails_CPU_routine).w
		move.b	#$83,object_control(a0)
		rts
; ---------------------------------------------------------------------------

loc_13A32:
		cmpi.w	#$100,(Current_zone_and_act).w
		beq.w	loc_13B12
		cmpi.w	#$200,(Current_zone_and_act).w
		beq.w	loc_13B12
		cmpi.w	#$300,(Current_zone_and_act).w
		bne.s	loc_13A74
		move.w	#$18,x_pos(a0)
		move.w	#$600,y_pos(a0)

loc_13A5A:
		move.w	#0,(Tails_CPU_idle_timer).w
		move.w	#0,(Tails_CPU_flight_timer).w
		move.b	#2,status(a0)
		move.w	#$C,(Tails_CPU_routine).w
		rts
; ---------------------------------------------------------------------------

loc_13A74:
		cmpi.w	#$500,(Current_zone_and_act).w
		bne.s	loc_13A8E
		bsr.w	sub_13ECA
		move.w	#$A,(Tails_CPU_routine).w
		move.b	#$83,object_control(a0)
		rts
; ---------------------------------------------------------------------------

loc_13A8E:
		cmpi.w	#$600,(Current_zone_and_act).w
		beq.w	loc_13B12
		cmpi.w	#$700,(Current_zone_and_act).w
		bne.s	loc_13AB4
		tst.w	(SK_alone_flag).w
		bne.s	loc_13AB4
		move.w	#$D8,x_pos(a0)
		move.w	#$500,y_pos(a0)
		bra.s	loc_13A5A
; ---------------------------------------------------------------------------

loc_13AB4:
		cmpi.w	#$800,(Current_zone_and_act).w
		beq.w	loc_13B18
		cmpi.w	#$900,(Current_zone_and_act).w
		beq.w	loc_13B12
		cmpi.w	#$A00,(Current_zone_and_act).w
		bne.s	loc_13AE2
		bsr.w	sub_13ECA
		move.w	#$A,(Tails_CPU_routine).w
		move.b	#$83,object_control(a0)
		rts
; ---------------------------------------------------------------------------

loc_13AE2:
		cmpi.w	#$1600,(Current_zone_and_act).w
		beq.w	loc_13B12
		cmpi.b	#$17,(Current_zone).w
		beq.s	loc_13B18

loc_13AF4:
		move.b	#0,anim(a0)
		move.w	#0,x_vel(a0)
		move.w	#0,y_vel(a0)
		move.w	#0,ground_vel(a0)
		move.b	#0,status(a0)

loc_13B12:
		move.b	#0,object_control(a0)

loc_13B18:
		move.w	#6,(Tails_CPU_routine).w
		move.w	#0,(Tails_CPU_flight_timer).w
		rts
; ---------------------------------------------------------------------------

Tails_Catch_Up_Flying:
		move.b	(Ctrl_2_logical).w,d0
		andi.b	#button_A_mask|button_B_mask|button_C_mask|button_start_mask,d0
		bne.s	loc_13B50
		move.w	(Level_frame_counter).w,d0
		andi.w	#$3F,d0
		bne.w	locret_13BF6
		tst.b	object_control(a1)
		bmi.w	locret_13BF6
		move.b	status(a1),d0
		andi.b	#$80,d0
		bne.w	locret_13BF6

loc_13B50:
		move.w	#4,(Tails_CPU_routine).w
		move.w	x_pos(a1),d0
		move.w	d0,x_pos(a0)
		move.w	d0,(Tails_CPU_target_X).w
		move.w	y_pos(a1),d0
		move.w	d0,(Tails_CPU_target_Y).w
		subi.w	#$C0,d0
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_13B78
		addi.w	#2*$C0,d0

loc_13B78:
		move.w	d0,y_pos(a0)
		ori.w	#high_priority,art_tile(a0)
		move.w	#$100,priority(a0)
		moveq	#0,d0
		move.w	d0,x_vel(a0)
		move.w	d0,y_vel(a0)
		move.w	d0,ground_vel(a0)
		move.b	d0,flip_type(a0)
		move.b	d0,double_jump_flag(a0)
		move.b	#2,status(a0)
		move.b	#30,air_left(a0)
		move.b	#$81,object_control(a0)
		move.b	d0,flips_remaining(a0)
		move.b	d0,flip_speed(a0)
		move.w	d0,move_lock(a0)
		move.b	d0,invulnerability_timer(a0)
		move.b	d0,invincibility_timer(a0)
		move.b	d0,speed_shoes_timer(a0)
		move.b	d0,status_tertiary(a0)
		move.b	d0,scroll_delay_counter(a0)
		move.w	d0,next_tilt(a0)	; and tilt
		move.b	d0,stick_to_convex(a0)
		move.b	d0,spin_dash_flag(a0)
		move.b	d0,spin_dash_flag(a0)
		move.w	d0,spin_dash_counter(a0)
		move.b	d0,jumping(a0)
		move.b	d0,$41(a0)
		move.b	#(8*60)/2,double_jump_property(a0)
		bsr.w	Tails_Set_Flying_Animation

locret_13BF6:
		rts
; ---------------------------------------------------------------------------

Tails_FlySwim_Unknown:
		tst.b	render_flags(a0)
		bmi.s	loc_13C3A
		addq.w	#1,(Tails_CPU_flight_timer).w
		cmpi.w	#5*60,(Tails_CPU_flight_timer).w
		blo.s	loc_13C50
		move.w	#0,(Tails_CPU_flight_timer).w
		move.w	#2,(Tails_CPU_routine).w
		move.b	#$81,object_control(a0)
		move.b	#1<<Status_InAir,status(a0)
		move.w	#0,x_pos(a0)
		move.w	#0,y_pos(a0)
		move.b	#(8*60)/2,double_jump_property(a0)
		bsr.w	Tails_Set_Flying_Animation
		rts
; ---------------------------------------------------------------------------

loc_13C3A:
		move.b	#(8*60)/2,double_jump_property(a0)
		ori.b	#1<<Status_InAir,status(a0)
		bsr.w	Tails_Set_Flying_Animation
		move.w	#0,(Tails_CPU_flight_timer).w

loc_13C50:
		lea	(Pos_table).w,a2
		move.w	#$10,d2
		lsl.b	#2,d2
		addq.b	#4,d2
		move.w	(Pos_table_index).w,d3
		sub.b	d2,d3
		move.w	(a2,d3.w),(Tails_CPU_target_X).w
		move.w	2(a2,d3.w),(Tails_CPU_target_Y).w
		move.w	x_pos(a0),d0
		sub.w	(Tails_CPU_target_X).w,d0
		beq.s	loc_13CBE
		move.w	d0,d2
		bpl.s	loc_13C7E
		neg.w	d2

loc_13C7E:
		lsr.w	#4,d2
		cmpi.w	#$C,d2
		blo.s	loc_13C88
		moveq	#$C,d2

loc_13C88:
		move.b	x_vel(a1),d1
		bpl.s	loc_13C90
		neg.b	d1

loc_13C90:
		add.b	d1,d2
		addq.w	#1,d2
		tst.w	d0
		bmi.s	loc_13CAA
		bset	#Status_Facing,status(a0)
		cmp.w	d0,d2
		blo.s	loc_13CA6
		move.w	d0,d2
		moveq	#0,d0

loc_13CA6:
		neg.w	d2
		bra.s	loc_13CBA
; ---------------------------------------------------------------------------

loc_13CAA:
		bclr	#Status_Facing,status(a0)
		neg.w	d0
		cmp.w	d0,d2
		blo.s	loc_13CBA
		move.b	d0,d2
		moveq	#0,d0

loc_13CBA:
		add.w	d2,x_pos(a0)

loc_13CBE:
		moveq	#1,d2
		move.w	y_pos(a0),d1
		sub.w	(Tails_CPU_target_Y).w,d1
		beq.s	loc_13CD2
		bmi.s	loc_13CCE
		neg.w	d2

loc_13CCE:
		add.w	d2,y_pos(a0)

loc_13CD2:
		lea	(Stat_table).w,a2
		move.b	2(a2,d3.w),d2
		andi.b	#$80,d2
		bne.s	loc_13D42
		or.w	d0,d1
		bne.s	loc_13D42
		cmpi.b	#6,(Player_1+routine).w
		bhs.s	loc_13D42
		move.w	#6,(Tails_CPU_routine).w
		move.b	#0,object_control(a0)
		move.b	#0,anim(a0)
		move.w	#0,x_vel(a0)
		move.w	#0,y_vel(a0)
		move.w	#0,ground_vel(a0)
		andi.b	#1<<Status_Underwater,status(a0)
		ori.b	#1<<Status_InAir,status(a0)
		move.w	#0,move_lock(a0)
		andi.w	#drawing_mask,art_tile(a0)
		tst.b	art_tile(a1)
		bpl.s	loc_13D34
		ori.w	#high_priority,art_tile(a0)

loc_13D34:
		move.b	top_solid_bit(a1),top_solid_bit(a0)
		move.b	lrb_solid_bit(a1),lrb_solid_bit(a0)
		rts
; ---------------------------------------------------------------------------

loc_13D42:
		move.b	#$81,object_control(a0)
		rts
; ---------------------------------------------------------------------------

loc_13D4A:
		cmpi.b	#6,(Player_1+routine).w
		blo.s	loc_13D78
		move.w	#4,(Tails_CPU_routine).w
		move.b	#0,spin_dash_flag(a0)
		move.w	#0,spin_dash_counter(a0)
		move.b	#$81,object_control(a0)
		move.b	#1<<Status_InAir,status(a0)
		move.b	#$20,anim(a0)
		rts
; ---------------------------------------------------------------------------

loc_13D78:
		bsr.w	sub_13EFC
		tst.w	(Tails_CPU_idle_timer).w
		bne.w	loc_13EBE
		tst.b	object_control(a0)
		bmi.w	loc_13EBE
		tst.b	status_tertiary(a1)
		bmi.w	loc_13EBE
		tst.w	move_lock(a0)
		beq.s	loc_13DA6
		tst.w	ground_vel(a0)
		bne.s	loc_13DA6
		move.w	#8,(Tails_CPU_routine).w

loc_13DA6:
		lea	(Pos_table).w,a2
		move.w	#$10,d1
		lsl.b	#2,d1
		addq.b	#4,d1
		move.w	(Pos_table_index).w,d0
		sub.b	d1,d0
		move.w	(a2,d0.w),d2
		btst	#Status_OnObj,status(a1)
		bne.s	loc_13DD0
		cmpi.w	#$400,ground_vel(a1)
		bge.s	loc_13DD0
		subi.w	#$20,d2

loc_13DD0:
		move.w	2(a2,d0.w),d3
		lea	(Stat_table).w,a2
		move.w	(a2,d0.w),d1
		move.b	2(a2,d0.w),d4
		move.w	d1,d0
		btst	#Status_Push,status(a0)
		beq.s	loc_13DF2
		btst	#5,d4
		beq.w	loc_13E9C

loc_13DF2:
		sub.w	x_pos(a0),d2
		beq.s	loc_13E50
		bpl.s	loc_13E26
		neg.w	d2
		cmpi.w	#$30,d2
		blo.s	loc_13E0A
		andi.w	#$F3F3,d1
		ori.w	#$404,d1

loc_13E0A:
		tst.w	ground_vel(a0)
		beq.s	loc_13E64
		btst	#Status_Facing,status(a0)
		beq.s	loc_13E64
		btst	#0,object_control(a0)
		bne.s	loc_13E64
		subq.w	#1,x_pos(a0)
		bra.s	loc_13E64
; ---------------------------------------------------------------------------

loc_13E26:
		cmpi.w	#$30,d2
		blo.s	loc_13E34
		andi.w	#$F3F3,d1
		ori.w	#$808,d1

loc_13E34:
		tst.w	ground_vel(a0)
		beq.s	loc_13E64
		btst	#Status_Facing,status(a0)
		bne.s	loc_13E64
		btst	#0,object_control(a0)
		bne.s	loc_13E64
		addq.w	#1,x_pos(a0)
		bra.s	loc_13E64
; ---------------------------------------------------------------------------

loc_13E50:
		bclr	#Status_Facing,status(a0)
		move.b	d4,d0
		andi.b	#1,d0
		beq.s	loc_13E64
		bset	#Status_Facing,status(a0)

loc_13E64:
		tst.b	(Tails_CPU_auto_jump_flag).w
		beq.s	loc_13E7C
		ori.w	#((button_A_mask|button_B_mask|button_C_mask)<<8)|0,d1
		btst	#Status_InAir,status(a0)
		bne.s	loc_13EB8
		move.b	#0,(Tails_CPU_auto_jump_flag).w

loc_13E7C:
		move.w	(Level_frame_counter).w,d0
		andi.w	#$FF,d0
		beq.s	loc_13E8C
		cmpi.w	#$40,d2
		bhs.s	loc_13EB8

loc_13E8C:
		sub.w	y_pos(a0),d3
		beq.s	loc_13EB8
		bpl.s	loc_13EB8
		neg.w	d3
		cmpi.w	#$20,d3
		blo.s	loc_13EB8

loc_13E9C:
		move.b	(Level_frame_counter+1).w,d0
		andi.b	#$3F,d0
		bne.s	loc_13EB8
		cmpi.b	#8,anim(a0)
		beq.s	loc_13EB8
		ori.w	#((button_A_mask|button_B_mask|button_C_mask)<<8)|(button_A_mask|button_B_mask|button_C_mask),d1
		move.b	#1,(Tails_CPU_auto_jump_flag).w

loc_13EB8:
		move.w	d1,(Ctrl_2_logical).w
		rts
; ---------------------------------------------------------------------------

loc_13EBE:
		tst.w	(Tails_CPU_idle_timer).w
		beq.s	locret_13EC8
		subq.w	#1,(Tails_CPU_idle_timer).w

locret_13EC8:
		rts

; =============== S U B R O U T I N E =======================================


sub_13ECA:
		move.w	#0,(Tails_CPU_idle_timer).w
		move.w	#0,(Tails_CPU_flight_timer).w
		move.w	#2,(Tails_CPU_routine).w
		move.b	#$81,object_control(a0)
		move.b	#1<<Status_InAir,status(a0)
		move.w	#$7F00,x_pos(a0)
		move.w	#0,y_pos(a0)
		move.b	#0,double_jump_flag(a0)
		rts
; End of function sub_13ECA


; =============== S U B R O U T I N E =======================================


sub_13EFC:
		tst.b	render_flags(a0)
		bmi.s	loc_13F28
		btst	#Status_OnObj,status(a0)
		beq.s	loc_13F18
		moveq	#0,d0
		movea.w	interact(a0),a3
		move.w	(Tails_CPU_interact).w,d0
		cmp.w	(a3),d0
		bne.s	loc_13F24

loc_13F18:
		addq.w	#1,(Tails_CPU_flight_timer).w
		cmpi.w	#5*60,(Tails_CPU_flight_timer).w
		blo.s	loc_13F2E

loc_13F24:
		bra.w	sub_13ECA
; ---------------------------------------------------------------------------

loc_13F28:
		move.w	#0,(Tails_CPU_flight_timer).w

loc_13F2E:
		btst	#Status_OnObj,status(a0)
		beq.s	locret_13F3E
		movea.w	interact(a0),a3
		move.w	(a3),(Tails_CPU_interact).w

locret_13F3E:
		rts
; End of function sub_13EFC

; ---------------------------------------------------------------------------

loc_13F40:
		bsr.w	sub_13EFC
		tst.w	(Tails_CPU_idle_timer).w
		bne.w	locret_13FBE
		tst.w	move_lock(a0)
		bne.s	locret_13FBE
		tst.b	spin_dash_flag(a0)
		bne.s	loc_13F94
		tst.w	ground_vel(a0)
		bne.s	locret_13FBE
		bclr	#Status_Facing,status(a0)
		move.w	x_pos(a0),d0
		sub.w	x_pos(a1),d0
		bcs.s	loc_13F74
		bset	#Status_Facing,status(a0)

loc_13F74:
		move.w	#(button_down_mask<<8)|button_down_mask,(Ctrl_2_logical).w
		move.b	(Level_frame_counter+1).w,d0
		andi.b	#$7F,d0
		beq.s	loc_13FA4
		cmpi.b	#8,anim(a0)
		bne.s	locret_13FBE
		move.w	#((button_A_mask|button_B_mask|button_C_mask|button_down_mask)<<8)|(button_A_mask|button_B_mask|button_C_mask|button_down_mask),(Ctrl_2_logical).w
		rts
; ---------------------------------------------------------------------------

loc_13F94:
		move.w	#(button_down_mask<<8)|button_down_mask,(Ctrl_2_logical).w
		move.b	(Level_frame_counter+1).w,d0
		andi.b	#$7F,d0
		bne.s	loc_13FB2

loc_13FA4:
		move.w	#(0<<8)|0,(Ctrl_2_logical).w
		move.w	#6,(Tails_CPU_routine).w
		rts
; ---------------------------------------------------------------------------

loc_13FB2:
		andi.b	#$1F,d0
		bne.s	locret_13FBE
		ori.w	#((button_A_mask|button_B_mask|button_C_mask)<<8)|(button_A_mask|button_B_mask|button_C_mask),(Ctrl_2_logical).w

locret_13FBE:
		rts
; ---------------------------------------------------------------------------

locret_13FC0:
		rts
; ---------------------------------------------------------------------------

loc_13FC2:
		move.b	#1,double_jump_flag(a0)
		move.b	#(8*60)/2,double_jump_property(a0)
		move.b	#1<<Status_InAir,status(a0)
		move.w	#$100,x_vel(a0)
		move.w	#0,y_vel(a0)
		move.w	#0,ground_vel(a0)
		lea	(Player_1).w,a1
		bsr.w	sub_1459E
		move.b	#1,(Flying_carrying_Sonic_flag).w
		move.w	#$E,(Tails_CPU_routine).w

loc_13FFA:
		move.w	#0,(Tails_CPU_idle_timer).w
		move.w	#0,(Ctrl_2_logical).w
		move.b	(Level_frame_counter+1).w,d0
		andi.b	#$1F,d0
		bne.s	loc_14016
		ori.w	#(button_right_mask<<8)|button_right_mask,(Ctrl_2_logical).w

loc_14016:
		lea	(Flying_carrying_Sonic_flag).w,a2
		lea	(Player_1).w,a1
		btst	#Status_InAir,status(a1)
		bne.s	loc_14082
		move.w	#6,(Tails_CPU_routine).w
		move.b	#0,object_control(a0)
		move.b	#0,anim(a0)
		move.w	#0,x_vel(a0)
		move.w	#0,y_vel(a0)
		move.w	#0,ground_vel(a0)
		move.b	#1<<Status_InAir,status(a0)
		move.w	#0,move_lock(a0)
		andi.w	#drawing_mask,art_tile(a0)
		tst.b	art_tile(a1)
		bpl.s	loc_14068
		ori.w	#high_priority,art_tile(a0)

loc_14068:
		move.b	top_solid_bit(a1),top_solid_bit(a0)
		move.b	lrb_solid_bit(a1),lrb_solid_bit(a0)
		cmpi.w	#1,(Player_mode).w
		bne.s	loc_14082
		move.w	#$10,(Tails_CPU_routine).w

loc_14082:
		move.w	(Ctrl_1).w,d0
		bra.w	Tails_Carry_Sonic
; ---------------------------------------------------------------------------

loc_1408A:
		move.w	#0,(Tails_CPU_idle_timer).w
		move.b	#(8*60)/2,double_jump_property(a0)
		move.w	#(0<<8)|0,(Ctrl_2_logical).w
		move.b	(Level_frame_counter+1).w,d0
		andi.b	#$F,d0
		bne.s	loc_140AC
		ori.w	#((button_A_mask|button_B_mask|button_C_mask|button_right_mask)<<8)|(button_A_mask|button_B_mask|button_C_mask|button_right_mask),(Ctrl_2_logical).w

loc_140AC:
		tst.b	render_flags(a0)
		bmi.s	locret_140C4
		moveq	#0,d0
		move.l	d0,(a0)
		move.w	d0,x_pos(a0)
		move.w	d0,y_pos(a0)
		move.w	#$A,(Tails_CPU_routine).w

locret_140C4:
		rts
; ---------------------------------------------------------------------------

loc_140C6:
		move.w	#(0<<8)|0,(Ctrl_2_logical).w
		rts
; ---------------------------------------------------------------------------

loc_140CE:
		move.b	#1,double_jump_flag(a0)
		move.b	#(8*60)/2,double_jump_property(a0)
		move.b	#1<<Status_InAir,status(a0)
		move.w	#0,x_vel(a0)
		move.w	#0,y_vel(a0)
		move.w	#0,ground_vel(a0)
		lea	(Player_1).w,a1
		bsr.w	sub_1459E
		move.b	#1,(Flying_carrying_Sonic_flag).w
		move.w	#$16,(Tails_CPU_routine).w

loc_14106:
		move.w	#0,(Tails_CPU_idle_timer).w
		move.b	#(8*60)/2,double_jump_property(a0)
		move.w	#0,(Ctrl_2_logical).w
		move.b	(Level_frame_counter+1).w,d0
		andi.b	#7,d0
		bne.s	loc_14128
		ori.w	#((button_A_mask|button_B_mask|button_C_mask)<<8)|(button_A_mask|button_B_mask|button_C_mask),(Ctrl_2_logical).w

loc_14128:
		move.w	(Camera_Y_pos).w,d0
		addi.w	#$90,d0
		cmp.w	y_pos(a0),d0
		blo.s	loc_1413C
		move.w	#$18,(Tails_CPU_routine).w

loc_1413C:
		lea	(Flying_carrying_Sonic_flag).w,a2
		lea	(Player_1).w,a1
		move.w	(Ctrl_1).w,d0
		bra.w	Tails_Carry_Sonic
; ---------------------------------------------------------------------------

loc_1414C:
		move.b	#(8*60)/2,double_jump_property(a0)
		tst.w	(Tails_CPU_idle_timer).w
		beq.s	loc_14164
		tst.b	(Flying_carrying_Sonic_flag).w
		bne.w	loc_141E2
		bra.w	loc_142E2
; ---------------------------------------------------------------------------

loc_14164:
		move.w	#(0<<8)|0,(Ctrl_2_logical).w
		tst.b	(Flying_carrying_Sonic_flag).w
		beq.w	loc_142E2
		clr.b	(_unkFAAC).w
		btst	#button_down,(Ctrl_1_held).w
		beq.s	loc_14198
		addq.b	#1,(Tails_CPU_auto_fly_timer).w
		cmpi.b	#$C0,(Tails_CPU_auto_fly_timer).w
		blo.s	loc_141D2
		move.b	#0,(Tails_CPU_auto_fly_timer).w
		ori.w	#((button_A_mask|button_B_mask|button_C_mask)<<8)|(button_A_mask|button_B_mask|button_C_mask),(Ctrl_2_logical).w
		bra.s	loc_141D2
; ---------------------------------------------------------------------------

loc_14198:
		btst	#button_up,(Ctrl_1_held).w
		beq.s	loc_141BA
		addq.b	#1,(Tails_CPU_auto_fly_timer).w
		cmpi.b	#$20,(Tails_CPU_auto_fly_timer).w
		blo.s	loc_141D2
		move.b	#0,(Tails_CPU_auto_fly_timer).w
		ori.w	#((button_A_mask|button_B_mask|button_C_mask)<<8)|(button_A_mask|button_B_mask|button_C_mask),(Ctrl_2_logical).w
		bra.s	loc_141D2
; ---------------------------------------------------------------------------

loc_141BA:
		addq.b	#1,(Tails_CPU_auto_fly_timer).w
		cmpi.b	#$58,(Tails_CPU_auto_fly_timer).w
		blo.s	loc_141D2
		move.b	#0,(Tails_CPU_auto_fly_timer).w
		ori.w	#((button_A_mask|button_B_mask|button_C_mask)<<8)|(button_A_mask|button_B_mask|button_C_mask),(Ctrl_2_logical).w

loc_141D2:
		move.b	(Ctrl_1).w,d0
		andi.b	#button_left_mask|button_right_mask,d0
		or.b	(Ctrl_2_logical).w,d0
		move.b	d0,(Ctrl_2_logical).w

loc_141E2:
		lea	(Flying_carrying_Sonic_flag).w,a2
		lea	(Player_1).w,a1
		move.w	(Ctrl_1).w,d0
		bra.w	Tails_Carry_Sonic
; ---------------------------------------------------------------------------

loc_141F2:
		move.b	#1,double_jump_flag(a0)
		move.b	#(8*60)/2,double_jump_property(a0)
		move.b	#1<<Status_InAir,status(a0)
		move.w	#0,x_vel(a0)
		move.w	#0,y_vel(a0)
		move.w	#0,ground_vel(a0)
		move.w	#$1C,(Tails_CPU_routine).w

loc_1421C:
		move.w	#0,(Tails_CPU_idle_timer).w
		move.b	#(8*60)/2,double_jump_property(a0)
		move.w	#0,(Ctrl_2_logical).w
		move.b	(Level_frame_counter+1).w,d0
		andi.b	#7,d0
		bne.s	loc_1423E
		ori.w	#((button_A_mask|button_B_mask|button_C_mask)<<8)|(button_A_mask|button_B_mask|button_C_mask),(Ctrl_2_logical).w

loc_1423E:
		move.w	(Camera_Y_pos).w,d0
		addi.w	#$90,d0
		cmp.w	y_pos(a0),d0
		blo.s	locret_14252
		move.w	#$1E,(Tails_CPU_routine).w

locret_14252:
		rts
; ---------------------------------------------------------------------------

loc_14254:
		move.b	#(8*60)/2,double_jump_property(a0)
		rts
; ---------------------------------------------------------------------------

loc_1425C:
		move.b	#1,double_jump_flag(a0)
		move.b	#(8*60)/2,double_jump_property(a0)
		move.b	#2,status(a0)
		move.w	#$100,x_vel(a0)
		move.w	#0,y_vel(a0)
		move.w	#0,ground_vel(a0)
		move.w	#$22,(Tails_CPU_routine).w

loc_14286:
		move.w	#0,(Tails_CPU_idle_timer).w
		move.w	#(0<<8)|0,(Ctrl_2_logical).w
		move.b	(Level_frame_counter+1).w,d0
		andi.b	#$1F,d0
		bne.s	loc_142A2
		ori.w	#(button_right_mask<<8)|button_right_mask,(Ctrl_2_logical).w

loc_142A2:
		btst	#Status_InAir,status(a0)
		bne.s	locret_142E0
		move.w	#6,(Tails_CPU_routine).w
		move.b	#0,object_control(a0)
		move.b	#0,anim(a0)
		move.w	#0,x_vel(a0)
		move.w	#0,y_vel(a0)
		move.w	#0,ground_vel(a0)
		move.b	#1<<Status_InAir,status(a0)
		move.w	#0,move_lock(a0)
		andi.w	#drawing_mask,art_tile(a0)

locret_142E0:
		rts
; ---------------------------------------------------------------------------

loc_142E2:
		tst.b	(_unkFAAC).w
		bne.s	loc_14362
		lea	(Player_1).w,a1
		tst.b	render_flags(a1)
		bpl.s	loc_14330
		tst.w	(Tails_CPU_idle_timer).w
		bne.w	loc_143AA
		cmpi.w	#$300,y_vel(a1)
		bge.s	loc_14330
		move.w	#0,x_vel(a0)
		move.w	#(0<<8)|0,(Ctrl_2_logical).w
		cmpi.w	#$200,y_vel(a0)
		bge.s	loc_14328
		addq.b	#1,(Tails_CPU_auto_fly_timer).w
		cmpi.b	#$58,(Tails_CPU_auto_fly_timer).w
		blo.s	loc_1432E
		move.b	#0,(Tails_CPU_auto_fly_timer).w

loc_14328:
		ori.w	#((button_A_mask|button_B_mask|button_C_mask)<<8)|(button_A_mask|button_B_mask|button_C_mask),(Ctrl_2_logical).w

loc_1432E:
		bra.s	loc_143AA
; ---------------------------------------------------------------------------

loc_14330:
		st	(_unkFAAC).w
		move.w	y_pos(a1),d1
		sub.w	y_pos(a0),d1
		bpl.s	loc_14340
		neg.w	d1

loc_14340:
		lsr.w	#2,d1
		move.w	d1,d2
		lsr.w	#1,d2
		add.w	d2,d1
		move.w	d1,(Camera_stored_min_X_pos).w
		move.w	x_pos(a1),d1
		sub.w	x_pos(a0),d1
		bpl.s	loc_14358
		neg.w	d1

loc_14358:
		lsr.w	#2,d1
		move.w	d1,(Camera_stored_max_X_pos).w
		bra.w	loc_143AA
; ---------------------------------------------------------------------------

loc_14362:
		move.w	#(0<<8)|0,(Ctrl_2_logical).w
		lea	(Player_1).w,a1
		move.w	x_pos(a0),d0
		move.w	y_pos(a0),d1
		subi.w	#$10,d1
		move.w	(Camera_stored_max_X_pos).w,d2
		bclr	#Status_Facing,status(a0)
		cmp.w	x_pos(a1),d0
		blo.s	loc_14390
		bset	#Status_Facing,status(a0)
		neg.w	d2

loc_14390:
		add.w	d2,x_vel(a0)
		cmp.w	y_pos(a1),d1
		bhs.s	loc_143AA
		move.w	(Camera_stored_min_X_pos).w,d2
		cmp.w	y_pos(a1),d1
		blo.s	loc_143A6
		neg.w	d2

loc_143A6:
		add.w	d2,y_vel(a0)

loc_143AA:
		lea	(Flying_carrying_Sonic_flag).w,a2
		lea	(Player_1).w,a1
		move.w	(Ctrl_1).w,d0
		bra.w	Tails_Carry_Sonic

; =============== S U B R O U T I N E =======================================


Tails_Carry_Sonic:
		tst.b	(a2)
		beq.w	loc_14534
		cmpi.b	#4,routine(a1)
		bhs.w	loc_14466
		btst	#Status_InAir,status(a1)
		beq.w	loc_1445A
		move.w	(_unkF744).w,d1
		cmp.w	x_vel(a1),d1
		bne.s	loc_1445A
		move.w	(_unkF74C).w,d1
		cmp.w	y_vel(a1),d1
		bne.s	loc_14460
		tst.b	object_control(a1)
		bmi.s	loc_1446A
		andi.b	#button_A_mask|button_B_mask|button_C_mask,d0
		beq.w	loc_14474
		clr.b	object_control(a1)
		clr.b	(a2)
		move.b	#$12,1(a2)
		andi.w	#(button_up_mask|button_down_mask|button_left_mask|button_right_mask)<<8,d0
		beq.w	loc_14410
		move.b	#$3C,1(a2)

loc_14410:
		btst	#button_left+8,d0
		beq.s	loc_1441C
		move.w	#-$200,x_vel(a1)

loc_1441C:
		btst	#button_right+8,d0
		beq.s	loc_14428
		move.w	#$200,x_vel(a1)

loc_14428:
		move.w	#-$380,y_vel(a1)
		bset	#Status_InAir,status(a1)
		move.b	#1,jumping(a1)
		move.b	#$E,y_radius(a1)
		move.b	#7,x_radius(a1)
		move.b	#2,anim(a1)
		bset	#Status_Roll,status(a1)
		bclr	#Status_RollJump,status(a1)
		rts
; ---------------------------------------------------------------------------

loc_1445A:
		move.w	#-$100,y_vel(a1)

loc_14460:
		move.b	#0,jumping(a1)

loc_14466:
		clr.b	object_control(a1)

loc_1446A:
		clr.b	(a2)
		move.b	#$3C,1(a2)
		rts
; ---------------------------------------------------------------------------

loc_14474:
		move.w	x_pos(a0),x_pos(a1)
		move.w	y_pos(a0),y_pos(a1)
		addi.w	#$1C,y_pos(a1)
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_14492
		subi.w	#2*$1C,y_pos(a1)

loc_14492:
		andi.b	#$FC,render_flags(a1)
		andi.b	#$FE,status(a1)
		move.b	status(a0),d0
		andi.b	#1,d0
		or.b	d0,render_flags(a1)
		or.b	d0,status(a1)
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_144BA
		eori.b	#2,render_flags(a1)

loc_144BA:
		subq.b	#1,anim_frame_timer(a1)
		bpl.s	loc_144F8
		move.b	#$B,anim_frame_timer(a1)
		moveq	#0,d1
		move.b	anim_frame(a1),d1
		addq.b	#1,anim_frame(a1)
		move.b	AniRaw_Tails_Carry(pc,d1.w),d0
		cmpi.b	#-1,d0
		bne.s	loc_144E4
		move.b	#0,anim_frame(a1)
		move.b	AniRaw_Tails_Carry(pc),d0

loc_144E4:
		move.b	d0,mapping_frame(a1)
		moveq	#0,d0
		move.b	mapping_frame(a1),d0
		move.l	a2,-(sp)
		jsr	(Perform_Player_DPLC).l
		movea.l	(sp)+,a2

loc_144F8:
		move.w	x_vel(a0),(Player_1+x_vel).w
		move.w	x_vel(a0),(_unkF744).w
		move.w	y_vel(a0),(Player_1+y_vel).w
		move.w	y_vel(a0),(_unkF74C).w
		movem.l	d0-a6,-(sp)
		lea	(Player_1).w,a0
		bsr.w	SonicKnux_DoLevelCollision
		movem.l	(sp)+,d0-a6
		rts
; ---------------------------------------------------------------------------
AniRaw_Tails_Carry:
		dc.b  $91, $91, $90, $90, $90, $90, $90, $90, $92, $92, $92, $92, $92, $92, $91, $91, $FF
		even
; ---------------------------------------------------------------------------

loc_14534:
		tst.b	1(a2)
		beq.s	loc_14542
		subq.b	#1,1(a2)
		bne.w	locret_1459C

loc_14542:
		move.w	x_pos(a1),d0
		sub.w	x_pos(a0),d0
		addi.w	#$10,d0
		cmpi.w	#$20,d0
		bhs.w	locret_1459C
		move.w	y_pos(a1),d1
		sub.w	y_pos(a0),d1
		subi.w	#$20,d1
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_1456C
		addi.w	#$50,d1

loc_1456C:
		cmpi.w	#$10,d1
		bhs.w	locret_1459C
		tst.b	object_control(a1)
		bne.s	locret_1459C
		cmpi.b	#4,routine(a1)
		bhs.s	locret_1459C
		tst.w	(Debug_placement_mode).w
		bne.s	locret_1459C
		tst.b	spin_dash_flag(a1)
		bne.s	locret_1459C
		bsr.s	sub_1459E
		moveq	#signextendB(sfx_Grab),d0
		jsr	(Play_SFX).l
		move.b	#1,(a2)

locret_1459C:
		rts
; End of function Tails_Carry_Sonic


; =============== S U B R O U T I N E =======================================


sub_1459E:
		clr.w	x_vel(a1)
		clr.w	y_vel(a1)
		clr.w	ground_vel(a1)
		clr.w	angle(a1)
		move.w	x_pos(a0),x_pos(a1)
		move.w	y_pos(a0),y_pos(a1)
		addi.w	#$1C,y_pos(a1)
		move.w	#$22<<8,anim(a1)	; and prev_anim
		move.b	#0,anim_frame_timer(a1)
		move.b	#0,anim_frame(a1)
		move.b	#3,object_control(a1)
		bset	#Status_InAir,status(a1)
		bclr	#Status_RollJump,status(a1)
		move.b	#0,spin_dash_flag(a1)
		andi.b	#$FC,render_flags(a1)
		andi.b	#$FE,status(a1)
		move.b	status(a0),d0
		andi.b	#1,d0
		or.b	d0,render_flags(a1)
		or.b	d0,status(a1)
		move.w	x_vel(a0),(_unkF744).w
		move.w	x_vel(a0),x_vel(a1)
		move.w	y_vel(a0),(_unkF74C).w
		move.w	y_vel(a0),y_vel(a1)
		tst.b	(Reverse_gravity_flag).w
		beq.s	locret_14630
		subi.w	#$38,y_pos(a1)
		eori.b	#2,render_flags(a1)

locret_14630:
		rts
; End of function sub_1459E


; =============== S U B R O U T I N E =======================================


Tails_Water:
		tst.b	(Water_flag).w
		bne.s	loc_1463A

locret_14638:
		rts
; ---------------------------------------------------------------------------

loc_1463A:
		move.w	(Water_level).w,d0
		cmp.w	y_pos(a0),d0
		bge.s	loc_146BA
		bset	#Status_Underwater,status(a0)
		bne.s	locret_14638
		addq.b	#1,(Water_entered_counter).w
		movea.l	a0,a1
		bsr.w	Player_ResetAirTimer
		move.l	#Obj_AirCountdown,(Breathing_bubbles_P2).w
		move.b	#$81,(Breathing_bubbles_P2+subtype).w
		move.l	a0,(Breathing_bubbles_P2+$40).w
		move.w	#$300,Max_speed-Max_speed(a4)
		move.w	#6,Acceleration-Max_speed(a4)
		move.w	#$40,Deceleration-Max_speed(a4)
		tst.b	(Super_Tails_flag).w
		beq.s	loc_1468E
		move.w	#$400,Max_speed-Max_speed(a4)
		move.w	#$C,Acceleration-Max_speed(a4)
		move.w	#$60,Deceleration-Max_speed(a4)

loc_1468E:
		cmpi.w	#4,(Tails_CPU_routine).w
		beq.s	loc_1469C
		tst.b	object_control(a0)
		bne.s	locret_14638

loc_1469C:
		asr	x_vel(a0)
		asr	y_vel(a0)
		asr	y_vel(a0)
		beq.s	locret_14638
		move.w	#1<<8,anim(a6)	; and prev_anim
		move.w	#sfx_Splash,d0
		jmp	(Play_SFX).l
; ---------------------------------------------------------------------------

loc_146BA:
		bclr	#Status_Underwater,status(a0)
		beq.w	locret_14638
		addq.b	#1,(Water_entered_counter).w
		movea.l	a0,a1
		bsr.w	Player_ResetAirTimer
		move.w	#$600,Max_speed-Max_speed(a4)
		move.w	#$C,Acceleration-Max_speed(a4)
		move.w	#$80,Deceleration-Max_speed(a4)
		tst.b	(Super_Tails_flag).w
		beq.s	loc_146F4
		move.w	#$800,Max_speed-Max_speed(a4)
		move.w	#$18,Acceleration-Max_speed(a4)
		move.w	#$C0,Deceleration-Max_speed(a4)

loc_146F4:
		cmpi.b	#4,routine(a0)
		beq.s	loc_14718
		cmpi.w	#4,(Tails_CPU_routine).w
		beq.s	loc_1470A
		tst.b	object_control(a0)
		bne.s	loc_14718

loc_1470A:
		move.w	y_vel(a0),d0
		cmpi.w	#-$400,d0
		blt.s	loc_14718
		asl	y_vel(a0)

loc_14718:
		cmpi.b	#$1C,anim(a0)
		beq.w	locret_14638
		tst.w	y_vel(a0)
		beq.w	locret_14638
		move.w	#1<<8,anim(a6)	; and prev_anim
		cmpi.w	#-$1000,y_vel(a0)
		bgt.s	loc_1473E
		move.w	#-$1000,y_vel(a0)

loc_1473E:
		move.w	#sfx_Splash,d0
		jmp	(Play_SFX).l
; End of function Tails_Water

; ---------------------------------------------------------------------------

Tails_Stand_Path:
		tst.b	(Flying_carrying_Sonic_flag).w
		beq.s	loc_14760
		lea	(Player_1).w,a1
		clr.b	object_control(a1)
		bset	#Status_InAir,status(a1)
		clr.w	(Flying_carrying_Sonic_flag).w

loc_14760:
		bsr.w	Tails_Spindash
		bsr.w	Tails_Jump
		bsr.w	Player_SlopeResist
		bsr.w	Tails_InputAcceleration_Path
		bsr.w	Tails_Roll
		bsr.w	Tails_Check_Screen_Boundaries
		jsr	(MoveSprite_TestGravity2).l
		bsr.w	Call_Player_AnglePos
		bsr.w	Player_SlopeRepel
		tst.b	(Background_collision_flag).w
		beq.s	locret_147B6
		bsr.w	sub_F846
		tst.w	d1
		bmi.w	Kill_Character
		movem.l	a4-a6,-(sp)
		bsr.w	CheckLeftWallDist
		tst.w	d1
		bpl.s	loc_147A6
		sub.w	d1,x_pos(a0)

loc_147A6:
		bsr.w	CheckRightWallDist
		tst.w	d1
		bpl.s	loc_147B2
		add.w	d1,x_pos(a0)

loc_147B2:
		movem.l	(sp)+,a4-a6

locret_147B6:
		rts
; ---------------------------------------------------------------------------

Tails_Stand_Freespace:
		tst.b	double_jump_flag(a0)
		bne.s	Tails_FlyingSwimming
		bsr.w	Tails_JumpHeight
		bsr.w	Tails_InputAcceleration_Freespace
		bsr.w	Tails_Check_Screen_Boundaries
		jsr	(MoveSprite_TestGravity).l
		btst	#Status_Underwater,status(a0)
		beq.s	loc_147DE
		subi.w	#$28,y_vel(a0)

loc_147DE:
		bsr.w	Player_JumpAngle
		bsr.w	Tails_DoLevelCollision
		rts
; ---------------------------------------------------------------------------

Tails_FlyingSwimming:
		bsr.w	Tails_Move_FlySwim
		bsr.w	Tails_InputAcceleration_Freespace
		bsr.w	Tails_Check_Screen_Boundaries
		jsr	(MoveSprite_TestGravity2).l
		bsr.w	Player_JumpAngle
		movem.l	a4-a6,-(sp)
		bsr.w	Tails_DoLevelCollision
		movem.l	(sp)+,a4-a6
		tst.w	(Player_mode).w
		bne.s	locret_14820
		lea	(Flying_carrying_Sonic_flag).w,a2
		lea	(Player_1).w,a1
		move.w	(Ctrl_1).w,d0
		bsr.w	Tails_Carry_Sonic

locret_14820:
		rts

; =============== S U B R O U T I N E =======================================


Tails_Move_FlySwim:
		move.b	(Level_frame_counter+1).w,d0
		andi.b	#1,d0
		beq.s	loc_14836
		tst.b	double_jump_property(a0)
		beq.s	loc_14836
		subq.b	#1,double_jump_property(a0)

loc_14836:
		cmpi.b	#1,double_jump_flag(a0)
		beq.s	loc_14860
		cmpi.w	#-$100,y_vel(a0)
		blt.s	loc_14858
		subi.w	#$20,y_vel(a0)
		addq.b	#1,double_jump_flag(a0)
		cmpi.b	#$20,double_jump_flag(a0)
		bne.s	loc_1485E

loc_14858:
		move.b	#1,double_jump_flag(a0)

loc_1485E:
		bra.s	loc_14892
; ---------------------------------------------------------------------------

loc_14860:
		move.b	(Ctrl_2_pressed_logical).w,d0
		andi.b	#button_A_mask|button_B_mask|button_C_mask,d0
		beq.s	loc_1488C
		cmpi.w	#-$100,y_vel(a0)
		blt.s	loc_1488C
		tst.b	double_jump_property(a0)
		beq.s	loc_1488C
		btst	#Status_Underwater,status(a0)
		beq.s	loc_14886
		tst.b	(Flying_carrying_Sonic_flag).w
		bne.s	loc_1488C

loc_14886:
		move.b	#2,double_jump_flag(a0)

loc_1488C:
		addi.w	#8,y_vel(a0)

loc_14892:
		move.w	(Camera_min_Y_pos).w,d0
		addi.w	#$10,d0
		cmp.w	y_pos(a0),d0
		blt.s	Tails_Set_Flying_Animation
		tst.w	y_vel(a0)
		bpl.s	Tails_Set_Flying_Animation
		move.w	#0,y_vel(a0)
; End of function Tails_Move_FlySwim


; =============== S U B R O U T I N E =======================================


Tails_Set_Flying_Animation:
		btst	#Status_Underwater,status(a0)
		bne.s	loc_14914
		moveq	#$20,d0
		tst.w	(Competition_mode).w
		bne.s	loc_148F4
		tst.w	y_vel(a0)
		bpl.s	loc_148C4
		moveq	#$21,d0

loc_148C4:
		tst.b	(Flying_carrying_Sonic_flag).w
		beq.s	loc_148CC
		addq.b	#2,d0

loc_148CC:
		tst.b	double_jump_property(a0)
		bne.s	loc_148F4
		moveq	#$24,d0
		move.b	d0,anim(a0)
		tst.b	render_flags(a0)
		bpl.s	locret_148F2
		move.b	(Level_frame_counter+1).w,d0
		addq.b	#8,d0
		andi.b	#$F,d0
		bne.s	locret_148F2
		moveq	#signextendB(sfx_FlyTired),d0
		jsr	(Play_SFX).l

locret_148F2:
		rts
; ---------------------------------------------------------------------------

loc_148F4:
		move.b	d0,anim(a0)
		tst.b	render_flags(a0)
		bpl.s	locret_14912
		move.b	(Level_frame_counter+1).w,d0
		addq.b	#8,d0
		andi.b	#$F,d0
		bne.s	locret_14912
		moveq	#signextendB(sfx_Flying),d0
		jsr	(Play_SFX).l

locret_14912:
		rts
; ---------------------------------------------------------------------------

loc_14914:
		moveq	#$25,d0
		tst.w	y_vel(a0)
		bpl.s	loc_1491E
		moveq	#$26,d0

loc_1491E:
		tst.b	(Flying_carrying_Sonic_flag).w
		beq.s	loc_14926
		moveq	#$27,d0

loc_14926:
		tst.b	double_jump_property(a0)
		bne.s	loc_1492E
		moveq	#$28,d0

loc_1492E:
		move.b	d0,anim(a0)
		rts
; End of function Tails_Set_Flying_Animation

; ---------------------------------------------------------------------------

Tails_Spin_Path:
		tst.b	(Flying_carrying_Sonic_flag).w
		beq.s	loc_1494C
		lea	(Player_1).w,a1
		clr.b	object_control(a1)
		bset	#Status_InAir,status(a1)
		clr.w	(Flying_carrying_Sonic_flag).w

loc_1494C:
		tst.b	spin_dash_flag(a0)
		bne.s	loc_14956
		bsr.w	Tails_Jump

loc_14956:
		bsr.w	Player_RollRepel
		bsr.w	Tails_RollSpeed
		bsr.w	Tails_Check_Screen_Boundaries
		jsr	(MoveSprite_TestGravity2).l
		bsr.w	Call_Player_AnglePos
		bsr.w	Player_SlopeRepel
		tst.b	(Background_collision_flag).w
		beq.s	locret_149A0
		bsr.w	sub_F846
		tst.w	d1
		bmi.w	Kill_Character
		movem.l	a4-a6,-(sp)
		bsr.w	CheckLeftWallDist
		tst.w	d1
		bpl.s	loc_14990
		sub.w	d1,x_pos(a0)

loc_14990:
		bsr.w	CheckRightWallDist
		tst.w	d1
		bpl.s	loc_1499C
		add.w	d1,x_pos(a0)

loc_1499C:
		movem.l	(sp)+,a4-a6

locret_149A0:
		rts
; ---------------------------------------------------------------------------

Tails_Spin_Freespace:
		tst.b	(Flying_carrying_Sonic_flag).w
		beq.s	loc_149BA
		lea	(Player_1).w,a1
		clr.b	object_control(a1)
		bset	#Status_InAir,status(a1)
		clr.w	(Flying_carrying_Sonic_flag).w

loc_149BA:
		bsr.w	Tails_JumpHeight
		bsr.w	Tails_InputAcceleration_Freespace
		bsr.w	Tails_Check_Screen_Boundaries
		jsr	(MoveSprite_TestGravity).l
		btst	#Status_Underwater,status(a0)
		beq.s	loc_149DA
		subi.w	#$28,y_vel(a0)

loc_149DA:
		bsr.w	Player_JumpAngle
		bsr.w	Tails_DoLevelCollision
		rts

; =============== S U B R O U T I N E =======================================


Tails_InputAcceleration_Path:
		move.w	Max_speed_P2-Max_speed_P2(a4),d6
		move.w	Acceleration_P2-Max_speed_P2(a4),d5
		move.w	Deceleration_P2-Max_speed_P2(a4),d4
		tst.b	status_secondary(a0)
		bmi.w	loc_14B5C
		tst.w	move_lock(a0)
		bne.w	loc_14B14
		btst	#button_left,(Ctrl_2_held_logical).w
		beq.s	loc_14A0A
		bsr.w	sub_14C20

loc_14A0A:
		btst	#button_right,(Ctrl_2_logical).w
		beq.s	loc_14A16
		bsr.w	sub_14CAC

loc_14A16:
		move.b	angle(a0),d0
		addi.b	#$20,d0
		andi.b	#$C0,d0
		bne.w	loc_14B14
		tst.w	ground_vel(a0)
		bne.w	loc_14B14
		bclr	#Status_Push,status(a0)
		move.b	#5,anim(a0)
		btst	#Status_OnObj,status(a0)
		beq.s	loc_14A6C
		movea.w	interact(a0),a1
		tst.b	status(a1)
		bmi.s	loc_14AA0
		moveq	#0,d1
		move.b	width_pixels(a1),d1
		move.w	d1,d2
		add.w	d2,d2
		subq.w	#4,d2
		add.w	x_pos(a0),d1
		sub.w	x_pos(a1),d1
		cmpi.w	#4,d1
		blt.s	loc_14A92
		cmp.w	d2,d1
		bge.s	loc_14A82
		bra.s	loc_14AA0
; ---------------------------------------------------------------------------

loc_14A6C:
		move.w	x_pos(a0),d3
		bsr.w	ChooseChkFloorEdge
		cmpi.w	#$C,d1
		blt.s	loc_14AA0
		cmpi.b	#3,next_tilt(a0)
		bne.s	loc_14A8A

loc_14A82:
		bclr	#Status_Facing,status(a0)
		bra.s	loc_14A98
; ---------------------------------------------------------------------------

loc_14A8A:
		cmpi.b	#3,tilt(a0)
		bne.s	loc_14AA0

loc_14A92:
		bset	#Status_Facing,status(a0)

loc_14A98:
		move.b	#6,anim(a0)
		bra.s	loc_14B14
; ---------------------------------------------------------------------------

loc_14AA0:
		btst	#button_down,(Ctrl_2_held_logical).w
		beq.s	loc_14ADA
		move.b	#8,anim(a0)
		addq.b	#1,scroll_delay_counter(a0)
		cmpi.b	#2*60,scroll_delay_counter(a0)
		blo.s	loc_14B1A
		move.b	#2*60,scroll_delay_counter(a0)
		tst.b	(Reverse_gravity_flag).w
		bne.s	loc_14AD0
		cmpi.w	#8,(a5)
		beq.s	loc_14B26
		subq.w	#2,(a5)
		bra.s	loc_14B26
; ---------------------------------------------------------------------------

loc_14AD0:
		cmpi.w	#$D8,(a5)
		beq.s	loc_14B26
		addq.w	#2,(a5)
		bra.s	loc_14B26
; ---------------------------------------------------------------------------

loc_14ADA:
		btst	#button_up,(Ctrl_2_logical).w
		beq.s	loc_14B14
		move.b	#7,anim(a0)
		addq.b	#1,scroll_delay_counter(a0)
		cmpi.b	#2*60,scroll_delay_counter(a0)
		blo.s	loc_14B1A
		move.b	#2*60,scroll_delay_counter(a0)
		tst.b	(Reverse_gravity_flag).w
		bne.s	loc_14B0A
		cmpi.w	#$C8,(a5)
		beq.s	loc_14B26
		addq.w	#2,(a5)
		bra.s	loc_14B26
; ---------------------------------------------------------------------------

loc_14B0A:
		cmpi.w	#$18,(a5)
		beq.s	loc_14B26
		subq.w	#2,(a5)
		bra.s	loc_14B26
; ---------------------------------------------------------------------------

loc_14B14:
		move.b	#0,scroll_delay_counter(a0)

loc_14B1A:
		cmpi.w	#$60,(a5)
		beq.s	loc_14B26
		bcc.s	loc_14B24
		addq.w	#4,(a5)

loc_14B24:
		subq.w	#2,(a5)

loc_14B26:
		tst.b	(Super_Tails_flag).w
		beq.s	loc_14B30
		move.w	#$C,d5

loc_14B30:
		move.b	(Ctrl_2_held_logical).w,d0
		andi.b	#button_left_mask|button_right_mask,d0
		bne.s	loc_14B5C
		move.w	ground_vel(a0),d0
		beq.s	loc_14B5C
		bmi.s	loc_14B50
		sub.w	d5,d0
		bcc.s	loc_14B4A
		move.w	#0,d0

loc_14B4A:
		move.w	d0,ground_vel(a0)
		bra.s	loc_14B5C
; ---------------------------------------------------------------------------

loc_14B50:
		add.w	d5,d0
		bcc.s	loc_14B58
		move.w	#0,d0

loc_14B58:
		move.w	d0,ground_vel(a0)

loc_14B5C:
		move.b	angle(a0),d0
		jsr	(GetSineCosine).l
		muls.w	ground_vel(a0),d1
		asr.l	#8,d1
		move.w	d1,x_vel(a0)
		muls.w	ground_vel(a0),d0
		asr.l	#8,d0
		move.w	d0,y_vel(a0)

loc_14B7A:
		btst	#6,object_control(a0)
		bne.w	locret_14C1E
		move.b	angle(a0),d0
		andi.b	#$3F,d0
		beq.s	loc_14B9A
		move.b	angle(a0),d0
		addi.b	#$40,d0
		bmi.w	locret_14C1E

loc_14B9A:
		move.b	#$40,d1
		tst.w	ground_vel(a0)
		beq.s	locret_14C1E
		bmi.s	loc_14BA8
		neg.w	d1

loc_14BA8:
		move.b	angle(a0),d0
		add.b	d1,d0
		move.w	d0,-(sp)
		bsr.w	sub_F61C
		move.w	(sp)+,d0
		tst.w	d1
		bpl.s	locret_14C1E
		asl.w	#8,d1
		cmpi.b	#8,(Current_zone).w
		bne.s	loc_14BCA
		tst.b	d0
		bpl.s	loc_14BCA
		subq.b	#1,d0

loc_14BCA:
		addi.b	#$20,d0
		andi.b	#$C0,d0
		beq.s	loc_14C1A
		cmpi.b	#$40,d0
		beq.s	loc_14C00
		cmpi.b	#$80,d0
		beq.s	loc_14BFA
		add.w	d1,x_vel(a0)
		move.w	#0,ground_vel(a0)
		btst	#Status_Facing,status(a0)
		bne.s	locret_14BF8
		bset	#Status_Push,status(a0)

locret_14BF8:
		rts
; ---------------------------------------------------------------------------

loc_14BFA:
		sub.w	d1,y_vel(a0)
		rts
; ---------------------------------------------------------------------------

loc_14C00:
		sub.w	d1,x_vel(a0)
		move.w	#0,ground_vel(a0)
		btst	#Status_Facing,status(a0)
		beq.s	locret_14BF8
		bset	#Status_Push,status(a0)
		rts
; ---------------------------------------------------------------------------

loc_14C1A:
		add.w	d1,y_vel(a0)

locret_14C1E:
		rts
; End of function Tails_InputAcceleration_Path


; =============== S U B R O U T I N E =======================================


sub_14C20:
		move.w	ground_vel(a0),d0
		beq.s	loc_14C28
		bpl.s	loc_14C5A

loc_14C28:
		bset	#Status_Facing,status(a0)
		bne.s	loc_14C3C
		bclr	#Status_Push,status(a0)
		move.b	#1,prev_anim(a0)

loc_14C3C:
		sub.w	d5,d0
		move.w	d6,d1
		neg.w	d1
		cmp.w	d1,d0
		bgt.s	loc_14C4E
		add.w	d5,d0
		cmp.w	d1,d0
		ble.s	loc_14C4E
		move.w	d1,d0

loc_14C4E:
		move.w	d0,ground_vel(a0)
		move.b	#0,anim(a0)
		rts
; ---------------------------------------------------------------------------

loc_14C5A:
		sub.w	d4,d0
		bcc.s	loc_14C62
		move.w	#-$80,d0

loc_14C62:
		move.w	d0,ground_vel(a0)
	if FixBugs
		move.b	angle(a0),d1
		addi.b	#$20,d1
		andi.b	#$C0,d1
	else
		; These three instructions partially overwrite the inertia value in
		; 'd0'! This causes the character to trigger their skidding
		; animation at different speeds depending on whether they're going
		; right or left. To fix this, make these instructions use 'd1'
		; instead.
		move.b	angle(a0),d0
		addi.b	#$20,d0
		andi.b	#$C0,d0
	endif
		bne.s	locret_14CAA
		cmpi.w	#$400,d0
		blt.s	locret_14CAA
		tst.b	flip_type(a0)
		bmi.s	locret_14CAA
		move.w	#sfx_Skid,d0
		jsr	(Play_SFX).l
		move.b	#$D,anim(a0)
		bclr	#Status_Facing,status(a0)
		cmpi.b	#12,air_left(a0)
		blo.s	locret_14CAA
		move.b	#6,routine(a6)
		move.b	#$15,mapping_frame(a6)

locret_14CAA:
		rts
; End of function sub_14C20


; =============== S U B R O U T I N E =======================================


sub_14CAC:
		move.w	ground_vel(a0),d0
		bmi.s	loc_14CE0
		bclr	#Status_Facing,status(a0)
		beq.s	loc_14CC6
		bclr	#Status_Push,status(a0)
		move.b	#1,prev_anim(a0)

loc_14CC6:
		add.w	d5,d0
		cmp.w	d6,d0
		blt.s	loc_14CD4
		sub.w	d5,d0
		cmp.w	d6,d0
		bge.s	loc_14CD4
		move.w	d6,d0

loc_14CD4:
		move.w	d0,ground_vel(a0)
		move.b	#0,anim(a0)
		rts
; ---------------------------------------------------------------------------

loc_14CE0:
		add.w	d4,d0
		bcc.s	loc_14CE8
		move.w	#$80,d0

loc_14CE8:
		move.w	d0,ground_vel(a0)
	if FixBugs
		move.b	angle(a0),d1
		addi.b	#$20,d1
		andi.b	#$C0,d1
	else
		; These three instructions partially overwrite the inertia value in
		; 'd0'! This causes the character to trigger their skidding
		; animation at different speeds depending on whether they're going
		; right or left. To fix this, make these instructions use 'd1'
		; instead.
		move.b	angle(a0),d0
		addi.b	#$20,d0
		andi.b	#$C0,d0
	endif
		bne.s	locret_14D30
		cmpi.w	#-$400,d0
		bgt.s	locret_14D30
		tst.b	flip_type(a0)
		bmi.s	locret_14D30
		move.w	#sfx_Skid,d0
		jsr	(Play_SFX).l
		move.b	#$D,anim(a0)
		bset	#Status_Facing,status(a0)
		cmpi.b	#12,air_left(a0)
		blo.s	locret_14D30
		move.b	#6,routine(a6)
		move.b	#$15,mapping_frame(a6)

locret_14D30:
		rts
; End of function sub_14CAC


; =============== S U B R O U T I N E =======================================


Tails_RollSpeed:
		move.w	Max_speed_P2-Max_speed_P2(a4),d6
		asl.w	#1,d6
		move.w	Acceleration_P2-Max_speed_P2(a4),d5
		asr.w	#1,d5
		tst.b	(Super_Tails_flag).w
		beq.s	loc_14D46
		move.w	#6,d5

loc_14D46:
		move.w	#$20,d4
		tst.b	spin_dash_flag(a0)
		bmi.w	loc_14DF0
		tst.b	status_secondary(a0)
		bmi.w	loc_14DF0
		tst.w	move_lock(a0)
		bne.s	loc_14D78
		btst	#button_left,(Ctrl_2_held_logical).w
		beq.s	loc_14D6C
		bsr.w	sub_14E32

loc_14D6C:
		btst	#button_right,(Ctrl_2_held_logical).w
		beq.s	loc_14D78
		bsr.w	sub_14E56

loc_14D78:
		move.w	ground_vel(a0),d0
		beq.s	loc_14D9A
		bmi.s	loc_14D8E
		sub.w	d5,d0
		bcc.s	loc_14D88
		move.w	#0,d0

loc_14D88:
		move.w	d0,ground_vel(a0)
		bra.s	loc_14D9A
; ---------------------------------------------------------------------------

loc_14D8E:
		add.w	d5,d0
		bcc.s	loc_14D96
		move.w	#0,d0

loc_14D96:
		move.w	d0,ground_vel(a0)

loc_14D9A:
		move.w	ground_vel(a0),d0
		bpl.s	loc_14DA2
		neg.w	d0

loc_14DA2:
		cmpi.w	#$80,d0
		bhs.s	loc_14DF0
		tst.b	spin_dash_flag(a0)
		bne.s	loc_14DDE
		bclr	#Status_Roll,status(a0)
		move.b	y_radius(a0),d0
		move.b	default_y_radius(a0),y_radius(a0)
		move.b	default_x_radius(a0),x_radius(a0)
		move.b	#5,anim(a0)
		sub.b	default_y_radius(a0),d0
		ext.w	d0
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_14DD8
		neg.w	d0

loc_14DD8:
		add.w	d0,y_pos(a0)
		bra.s	loc_14DF0
; ---------------------------------------------------------------------------

loc_14DDE:
		move.w	#$400,ground_vel(a0)
		btst	#Status_Facing,status(a0)
		beq.s	loc_14DF0
		neg.w	ground_vel(a0)

loc_14DF0:
		cmpi.w	#$60,(a5)
		beq.s	loc_14DFC
		bcc.s	loc_14DFA
		addq.w	#4,(a5)

loc_14DFA:
		subq.w	#2,(a5)

loc_14DFC:
		move.b	angle(a0),d0
		jsr	(GetSineCosine).l
		muls.w	ground_vel(a0),d0
		asr.l	#8,d0
		move.w	d0,y_vel(a0)
		muls.w	ground_vel(a0),d1
		asr.l	#8,d1
		cmpi.w	#$1000,d1
		ble.s	loc_14E20
		move.w	#$1000,d1

loc_14E20:
		cmpi.w	#-$1000,d1
		bge.s	loc_14E2A
		move.w	#-$1000,d1

loc_14E2A:
		move.w	d1,x_vel(a0)
		bra.w	loc_14B7A
; End of function Tails_RollSpeed


; =============== S U B R O U T I N E =======================================


sub_14E32:
		move.w	ground_vel(a0),d0
		beq.s	loc_14E3A
		bpl.s	loc_14E48

loc_14E3A:
		bset	#Status_Facing,status(a0)
		move.b	#2,anim(a0)
		rts
; ---------------------------------------------------------------------------

loc_14E48:
		sub.w	d4,d0
		bcc.s	loc_14E50
		move.w	#-$80,d0

loc_14E50:
		move.w	d0,ground_vel(a0)
		rts
; End of function sub_14E32


; =============== S U B R O U T I N E =======================================


sub_14E56:
		move.w	ground_vel(a0),d0
		bmi.s	loc_14E6A
		bclr	#Status_Facing,status(a0)
		move.b	#2,anim(a0)
		rts
; ---------------------------------------------------------------------------

loc_14E6A:
		add.w	d4,d0
		bcc.s	loc_14E72
		move.w	#$80,d0

loc_14E72:
		move.w	d0,ground_vel(a0)
		rts
; End of function sub_14E56


; =============== S U B R O U T I N E =======================================


Tails_InputAcceleration_Freespace:
		move.w	Max_speed_P2-Max_speed_P2(a4),d6
		move.w	Acceleration_P2-Max_speed_P2(a4),d5
		asl.w	#1,d5
		btst	#Status_RollJump,status(a0)
		bne.s	loc_14ECC
		move.w	x_vel(a0),d0
		btst	#button_left,(Ctrl_2_held_logical).w
		beq.s	loc_14EAC
		bset	#Status_Facing,status(a0)
		sub.w	d5,d0
		move.w	d6,d1
		neg.w	d1
		cmp.w	d1,d0
		bgt.s	loc_14EAC
		add.w	d5,d0
		cmp.w	d1,d0
		ble.s	loc_14EAC
		move.w	d1,d0

loc_14EAC:
		btst	#button_right,(Ctrl_2_held_logical).w
		beq.s	loc_14EC8
		bclr	#Status_Facing,status(a0)
		add.w	d5,d0
		cmp.w	d6,d0
		blt.s	loc_14EC8
		sub.w	d5,d0
		cmp.w	d6,d0
		bge.s	loc_14EC8
		move.w	d6,d0

loc_14EC8:
		move.w	d0,x_vel(a0)

loc_14ECC:
		cmpi.w	#$60,(a5)
		beq.s	loc_14ED8
		bcc.s	loc_14ED6
		addq.w	#4,(a5)

loc_14ED6:
		subq.w	#2,(a5)

loc_14ED8:
		cmpi.w	#-$400,y_vel(a0)
		blo.s	locret_14F06
		move.w	x_vel(a0),d0
		move.w	d0,d1
		asr.w	#5,d1
		beq.s	locret_14F06
		bmi.s	loc_14EFA
		sub.w	d1,d0
		bcc.s	loc_14EF4
		move.w	#0,d0

loc_14EF4:
		move.w	d0,x_vel(a0)
		rts
; ---------------------------------------------------------------------------

loc_14EFA:
		sub.w	d1,d0
		bcs.s	loc_14F02
		move.w	#0,d0

loc_14F02:
		move.w	d0,x_vel(a0)

locret_14F06:
		rts
; End of function Tails_InputAcceleration_Freespace


; =============== S U B R O U T I N E =======================================


Tails_Check_Screen_Boundaries:
		move.l	x_pos(a0),d1
		move.w	x_vel(a0),d0
		ext.l	d0
		asl.l	#8,d0
		add.l	d0,d1
		swap	d1
		move.w	(Camera_min_X_pos).w,d0
		addi.w	#$10,d0
		cmp.w	d1,d0
		bhi.s	loc_14F5C
		move.w	(Camera_max_X_pos).w,d0
		addi.w	#$128,d0
		cmp.w	d1,d0
		blo.s	loc_14F5C

loc_14F30:
		tst.b	(Disable_death_plane).w
		bne.s	locret_14F4A
		tst.b	(Reverse_gravity_flag).w
		bne.s	loc_14F4C
		move.w	(Camera_max_Y_pos).w,d0
		addi.w	#$E0,d0
		cmp.w	y_pos(a0),d0
		blt.s	loc_14F56

locret_14F4A:
		rts
; ---------------------------------------------------------------------------

loc_14F4C:
		move.w	(Camera_min_Y_pos).w,d0
		cmp.w	y_pos(a0),d0
		blt.s	locret_14F4A

loc_14F56:
		jmp	(Kill_Character).l
; ---------------------------------------------------------------------------

loc_14F5C:
		move.w	d0,x_pos(a0)
		move.w	#0,2+x_pos(a0)
		move.w	#0,x_vel(a0)
		move.w	#0,ground_vel(a0)
		bra.s	loc_14F30
; End of function Tails_Check_Screen_Boundaries


; =============== S U B R O U T I N E =======================================


Tails_Roll:
		tst.b	status_secondary(a0)
		bmi.s	locret_14FA8
		move.b	(Ctrl_2_held_logical).w,d0
		andi.b	#button_left_mask|button_right_mask,d0
		bne.s	locret_14FA8
		btst	#button_down,(Ctrl_2_held_logical).w
		beq.s	loc_14FAA
		move.w	ground_vel(a0),d0
		bpl.s	loc_14F94
		neg.w	d0

loc_14F94:
		cmpi.w	#$100,d0
		bhs.s	loc_14FBA
		btst	#Status_OnObj,status(a0)
		bne.s	locret_14FA8
		move.b	#8,anim(a0)

locret_14FA8:
		rts
; ---------------------------------------------------------------------------

loc_14FAA:
		cmpi.b	#8,anim(a0)
		bne.s	locret_14FA8
		move.b	#0,anim(a0)
		rts
; ---------------------------------------------------------------------------

loc_14FBA:
		btst	#Status_Roll,status(a0)
		beq.s	loc_14FC4
		rts
; ---------------------------------------------------------------------------

loc_14FC4:
		bset	#Status_Roll,status(a0)
		move.b	#$E,y_radius(a0)
		move.b	#7,x_radius(a0)
		move.b	#2,anim(a0)
		addq.w	#1,y_pos(a0)
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_14FEA
		subq.w	#2,y_pos(a0)

loc_14FEA:
		move.w	#sfx_Roll,d0
		jsr	(Play_SFX).l
		tst.w	ground_vel(a0)
		bne.s	locret_15000
		move.w	#$200,ground_vel(a0)

locret_15000:
		rts
; End of function Tails_Roll


; =============== S U B R O U T I N E =======================================


Tails_Jump:
		move.b	(Ctrl_2_pressed_logical).w,d0
		andi.b	#button_A_mask|button_B_mask|button_C_mask,d0
		beq.w	locret_150D0
		moveq	#0,d0
		move.b	angle(a0),d0
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_15024
		addi.b	#$40,d0
		neg.b	d0
		subi.b	#$40,d0

loc_15024:
		addi.b	#$80,d0
		movem.l	a4-a6,-(sp)
		bsr.w	CalcRoomOverHead
		movem.l	(sp)+,a4-a6
		cmpi.w	#6,d1
		blt.w	locret_150D0
		move.w	#$680,d2
		btst	#Status_Underwater,status(a0)
		beq.s	loc_1504C
		move.w	#$380,d2

loc_1504C:
		moveq	#0,d0
		move.b	angle(a0),d0
		subi.b	#$40,d0
		jsr	(GetSineCosine).l
		muls.w	d2,d1
		asr.l	#8,d1
		add.w	d1,x_vel(a0)
		muls.w	d2,d0
		asr.l	#8,d0
		add.w	d0,y_vel(a0)
		bset	#Status_InAir,status(a0)
		bclr	#Status_Push,status(a0)
		addq.l	#4,sp
		move.b	#1,jumping(a0)
		clr.b	stick_to_convex(a0)
		move.w	#sfx_Jump,d0
		jsr	(Play_SFX).l
		move.b	default_y_radius(a0),y_radius(a0)
		move.b	default_x_radius(a0),x_radius(a0)
		btst	#Status_Roll,status(a0)
		bne.s	loc_150D2
		move.b	#$E,y_radius(a0)
		move.b	#7,x_radius(a0)
		move.b	#2,anim(a0)
		bset	#Status_Roll,status(a0)
		move.b	y_radius(a0),d0
		sub.b	default_y_radius(a0),d0
		ext.w	d0
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_150CC
		neg.w	d0

loc_150CC:
		sub.w	d0,y_pos(a0)

locret_150D0:
		rts
; ---------------------------------------------------------------------------

loc_150D2:
		bset	#Status_RollJump,status(a0)
		rts
; End of function Tails_Jump


; =============== S U B R O U T I N E =======================================


Tails_JumpHeight:
		tst.b	jumping(a0)
		beq.s	loc_15106
		move.w	#-$400,d1
		btst	#Status_Underwater,status(a0)
		beq.s	loc_150F0
		move.w	#-$200,d1

loc_150F0:
		cmp.w	y_vel(a0),d1
		ble.s	Tails_Test_For_Flight
		move.b	(Ctrl_2_held_logical).w,d0
		andi.b	#button_A_mask|button_B_mask|button_C_mask,d0
		bne.s	locret_15104
		move.w	d1,y_vel(a0)

locret_15104:
		rts
; ---------------------------------------------------------------------------

loc_15106:
		tst.b	spin_dash_flag(a0)
		bne.s	locret_1511A
		cmpi.w	#-$FC0,y_vel(a0)
		bge.s	locret_1511A
		move.w	#-$FC0,y_vel(a0)

locret_1511A:
		rts
; ---------------------------------------------------------------------------

Tails_Test_For_Flight:
		tst.b	double_jump_flag(a0)
		bne.w	locret_151A2
		move.b	(Ctrl_2_pressed_logical).w,d0
		andi.b	#button_A_mask|button_B_mask|button_C_mask,d0
		beq.w	locret_151A2
		cmpi.w	#2,(Player_mode).w
		bne.s	loc_15156
		tst.b	(Super_Tails_flag).w
		bne.s	loc_1515C
		cmpi.b	#7,(Super_emerald_count).w
		blo.s	loc_1515C
		cmpi.w	#50,(Ring_count).w
		blo.s	loc_1515C
		tst.b	(Update_HUD_timer).w
		bne.s	Tails_Transform
		bra.s	loc_1515C
; ---------------------------------------------------------------------------

loc_15156:
		tst.w	(Tails_CPU_idle_timer).w
		beq.s	locret_151A2

loc_1515C:
		btst	#Status_Roll,status(a0)
		beq.s	loc_1518C
		bclr	#Status_Roll,status(a0)
		move.b	y_radius(a0),d1
		move.b	default_y_radius(a0),y_radius(a0)
		move.b	default_x_radius(a0),x_radius(a0)
		sub.b	default_y_radius(a0),d1
		ext.w	d1
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_15188
		neg.w	d0

loc_15188:
		add.w	d1,y_pos(a0)

loc_1518C:
		bclr	#Status_RollJump,status(a0)
		move.b	#1,double_jump_flag(a0)
		move.b	#(8*60)/2,double_jump_property(a0)
		bsr.w	Tails_Set_Flying_Animation

locret_151A2:
		rts
; ---------------------------------------------------------------------------

Tails_Transform:
		move.b	#1,(Super_palette_status).w	; set Super/Hyper palette status to 'fading'
		move.b	#$F,(Palette_timer).w
		move.b	#1,(Super_Tails_flag).w			; set flag to Super Tails
		move.w	#60,(Super_frame_count).w
		move.b	#$81,object_control(a0)
		move.b	#$29,anim(a0)				; enter 'transformation' animation
		move.l	#Obj_SuperTailsBirds,(Invincibility_stars).w	; load Super Flickies object
		move.w	#$800,Max_speed_P2-Max_speed_P2(a4)
		move.w	#$18,Acceleration_P2-Max_speed_P2(a4)
		move.w	#$C0,Deceleration_P2-Max_speed_P2(a4)
		move.b	#0,invincibility_timer(a0)
		bset	#Status_Invincible,status_secondary(a0)
		moveq	#signextendB(sfx_SuperTransform),d0
		jsr	(Play_SFX).l
		moveq	#signextendB(mus_Invincibility),d0		; play invincibility theme
		jmp	(Play_Music).l
; End of function Tails_JumpHeight


; =============== S U B R O U T I N E =======================================


Tails_Spindash:
		tst.b	spin_dash_flag(a0)
		bne.s	loc_1527C
		cmpi.b	#8,anim(a0)
		bne.s	locret_1527A
		move.b	(Ctrl_2_pressed_logical).w,d0
		andi.b	#button_A_mask|button_B_mask|button_C_mask,d0
		beq.w	locret_1527A
		move.b	#9,anim(a0)
		move.w	#signextendB(sfx_Spindash),d0
		jsr	(Play_SFX).l
		addq.l	#4,sp
		move.b	#1,spin_dash_flag(a0)
		move.w	#0,spin_dash_counter(a0)
		cmpi.b	#12,air_left(a0)
		blo.s	loc_15242
		move.b	#2,anim(a6)

loc_15242:
		bsr.w	Tails_Check_Screen_Boundaries
		bsr.w	Call_Player_AnglePos
		tst.b	(Background_collision_flag).w
		beq.s	locret_1527A
		bsr.w	sub_F846
		tst.w	d1
		bmi.w	Kill_Character
		movem.l	a4-a6,-(sp)
		bsr.w	CheckLeftWallDist
		tst.w	d1
		bpl.s	loc_1526A
		sub.w	d1,x_pos(a0)

loc_1526A:
		bsr.w	CheckRightWallDist
		tst.w	d1
		bpl.s	loc_15276
		add.w	d1,x_pos(a0)

loc_15276:
		movem.l	(sp)+,a4-a6

locret_1527A:
		rts
; ---------------------------------------------------------------------------

loc_1527C:
		move.b	(Ctrl_2_held_logical).w,d0
		btst	#button_down,d0
		bne.w	loc_15332
		move.b	#$E,y_radius(a0)
		move.b	#7,x_radius(a0)
		move.b	#2,anim(a0)
		addq.w	#1,y_pos(a0)
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_152A8
		subq.w	#2,y_pos(a0)

loc_152A8:
		move.b	#0,spin_dash_flag(a0)
		moveq	#0,d0
		move.b	spin_dash_counter(a0),d0
		add.w	d0,d0
		move.w	word_1530E(pc,d0.w),ground_vel(a0)
		tst.b	(Super_Tails_flag).w
		beq.s	loc_152C8
		move.w	word_15320(pc,d0.w),ground_vel(a0)

loc_152C8:
		move.w	ground_vel(a0),d0
		subi.w	#$800,d0
		add.w	d0,d0
		andi.w	#$1F00,d0
		neg.w	d0
		addi.w	#$2000,d0
		lea	(H_scroll_frame_offset).w,a1
		cmpa.w	#Player_1,a0
		beq.s	loc_152EA
		lea	(H_scroll_frame_offset_P2).w,a1

loc_152EA:
		move.w	d0,(a1)
		btst	#Status_Facing,status(a0)
		beq.s	loc_152F8
		neg.w	ground_vel(a0)

loc_152F8:
		bset	#Status_Roll,status(a0)
		move.b	#0,anim(a6)
		moveq	#signextendB(sfx_Dash),d0
		jsr	(Play_SFX).l
		bra.s	loc_1537A
; ---------------------------------------------------------------------------
word_1530E:
		dc.w   $800
		dc.w   $880
		dc.w   $900
		dc.w   $980
		dc.w   $A00
		dc.w   $A80
		dc.w   $B00
		dc.w   $B80
		dc.w   $C00
word_15320:
		dc.w   $A00
		dc.w   $A80
		dc.w   $B00
		dc.w   $B80
		dc.w   $C00
		dc.w   $C80
		dc.w   $D00
		dc.w   $D80
		dc.w   $E00
; ---------------------------------------------------------------------------

loc_15332:
		tst.w	spin_dash_counter(a0)
		beq.s	loc_1534A
		move.w	spin_dash_counter(a0),d0
		lsr.w	#5,d0
		sub.w	d0,spin_dash_counter(a0)
		bcc.s	loc_1534A
		move.w	#0,spin_dash_counter(a0)

loc_1534A:
		move.b	(Ctrl_2_pressed_logical).w,d0
		andi.b	#button_A_mask|button_B_mask|button_C_mask,d0
		beq.w	loc_1537A
		move.w	#9<<8,anim(a0)	; and prev_anim
		move.w	#signextendB(sfx_Spindash),d0
		jsr	(Play_SFX).l
		addi.w	#$200,spin_dash_counter(a0)
		cmpi.w	#$800,spin_dash_counter(a0)
		blo.s	loc_1537A
		move.w	#$800,spin_dash_counter(a0)

loc_1537A:
		addq.l	#4,sp
		cmpi.w	#$60,(a5)
		beq.s	loc_15388
		bcc.s	loc_15386
		addq.w	#4,(a5)

loc_15386:
		subq.w	#2,(a5)

loc_15388:
		bsr.w	Tails_Check_Screen_Boundaries
		bsr.w	Call_Player_AnglePos
		tst.b	(Background_collision_flag).w
		beq.s	locret_153C0
		bsr.w	sub_F846
		tst.w	d1
		bmi.w	Kill_Character
		movem.l	a4-a6,-(sp)
		bsr.w	CheckLeftWallDist
		tst.w	d1
		bpl.s	loc_153B0
		sub.w	d1,x_pos(a0)

loc_153B0:
		bsr.w	CheckRightWallDist
		tst.w	d1
		bpl.s	loc_153BC
		add.w	d1,x_pos(a0)

loc_153BC:
		movem.l	(sp)+,a4-a6

locret_153C0:
		rts
; End of function Tails_Spindash


; =============== S U B R O U T I N E =======================================


Tails_DoLevelCollision:
		move.l	(Primary_collision_addr).w,(Collision_addr).w
		cmpi.b	#$C,top_solid_bit(a0)
		beq.s	loc_153D6
		move.l	(Secondary_collision_addr).w,(Collision_addr).w

loc_153D6:
		move.b	lrb_solid_bit(a0),d5
		move.w	x_vel(a0),d1
		move.w	y_vel(a0),d2
		jsr	(GetArcTan).l
		subi.b	#$20,d0
		andi.b	#$C0,d0
		cmpi.b	#$40,d0
		beq.w	loc_154AC
		cmpi.b	#$80,d0
		beq.w	loc_15538
		cmpi.b	#$C0,d0
		beq.w	loc_1559C
		bsr.w	CheckLeftWallDist
		tst.w	d1
		bpl.s	loc_1541A
		sub.w	d1,x_pos(a0)
		move.w	#0,x_vel(a0)

loc_1541A:
		bsr.w	CheckRightWallDist
		tst.w	d1
		bpl.s	loc_1542C
		add.w	d1,x_pos(a0)
		move.w	#0,x_vel(a0)

loc_1542C:
		bsr.w	sub_11FD6
		tst.w	d1
		bpl.s	locret_154AA
		move.b	y_vel(a0),d2
		addq.b	#8,d2
		neg.b	d2
		cmp.b	d2,d1
		bge.s	loc_15444
		cmp.b	d2,d0
		blt.s	locret_154AA

loc_15444:
		move.b	d3,angle(a0)
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_15450
		neg.w	d1

loc_15450:
		add.w	d1,y_pos(a0)
		move.b	d3,d0
		addi.b	#$20,d0
		andi.b	#$40,d0
		bne.s	loc_15484
		move.b	d3,d0
		addi.b	#$10,d0
		andi.b	#$20,d0
		beq.s	loc_15472
		asr	y_vel(a0)
		bra.s	loc_15498
; ---------------------------------------------------------------------------

loc_15472:
		move.w	#0,y_vel(a0)
		move.w	x_vel(a0),ground_vel(a0)
		bsr.w	Tails_TouchFloor_Check_Spindash
		rts
; ---------------------------------------------------------------------------

loc_15484:
		move.w	#0,x_vel(a0)
		cmpi.w	#$FC0,y_vel(a0)
		ble.s	loc_15498
		move.w	#$FC0,y_vel(a0)

loc_15498:
		bsr.w	Tails_TouchFloor_Check_Spindash
		move.w	y_vel(a0),ground_vel(a0)
		tst.b	d3
		bpl.s	locret_154AA
		neg.w	ground_vel(a0)

locret_154AA:
		rts
; ---------------------------------------------------------------------------

loc_154AC:
		bsr.w	CheckLeftWallDist
		tst.w	d1
		bpl.s	loc_154C4
		sub.w	d1,x_pos(a0)
		move.w	#0,x_vel(a0)
		move.w	y_vel(a0),ground_vel(a0)

loc_154C4:
		bsr.w	sub_11FEE
		tst.w	d1
		bpl.s	loc_15502
		neg.w	d1
		cmpi.w	#$14,d1
		bhs.s	loc_154EE
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_154DC
		neg.w	d1

loc_154DC:
		add.w	d1,y_pos(a0)
		tst.w	y_vel(a0)
		bpl.s	locret_154EC
		move.w	#0,y_vel(a0)

locret_154EC:
		rts
; ---------------------------------------------------------------------------

loc_154EE:
		bsr.w	CheckRightWallDist
		tst.w	d1
		bpl.s	locret_15500
		add.w	d1,x_pos(a0)
		move.w	#0,x_vel(a0)

locret_15500:
		rts
; ---------------------------------------------------------------------------

loc_15502:
		tst.b	(WindTunnel_flag_P2).w
		bne.s	loc_1550E
		tst.w	y_vel(a0)
		bmi.s	locret_15536

loc_1550E:
		bsr.w	sub_11FD6
		tst.w	d1
		bpl.s	locret_15536
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_1551E
		neg.w	d1

loc_1551E:
		add.w	d1,y_pos(a0)
		move.b	d3,angle(a0)
		move.w	#0,y_vel(a0)
		move.w	x_vel(a0),ground_vel(a0)
		bsr.w	Tails_TouchFloor_Check_Spindash

locret_15536:
		rts
; ---------------------------------------------------------------------------

loc_15538:
		bsr.w	CheckLeftWallDist
		tst.w	d1
		bpl.s	loc_1554A
		sub.w	d1,x_pos(a0)
		move.w	#0,x_vel(a0)

loc_1554A:
		bsr.w	CheckRightWallDist
		tst.w	d1
		bpl.s	loc_1555C
		add.w	d1,x_pos(a0)
		move.w	#0,x_vel(a0)

loc_1555C:
		bsr.w	sub_11FEE
		tst.w	d1
		bpl.s	locret_1559A
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_1556C
		neg.w	d1

loc_1556C:
		sub.w	d1,y_pos(a0)
		move.b	d3,d0
		addi.b	#$20,d0
		andi.b	#$40,d0
		bne.s	loc_15584
		move.w	#0,y_vel(a0)
		rts
; ---------------------------------------------------------------------------

loc_15584:
		move.b	d3,angle(a0)
		bsr.w	Tails_TouchFloor_Check_Spindash
		move.w	y_vel(a0),ground_vel(a0)
		tst.b	d3
		bpl.s	locret_1559A
		neg.w	ground_vel(a0)

locret_1559A:
		rts
; ---------------------------------------------------------------------------

loc_1559C:
		bsr.w	CheckRightWallDist
		tst.w	d1
		bpl.s	loc_155B4
		add.w	d1,x_pos(a0)
		move.w	#0,x_vel(a0)
		move.w	y_vel(a0),ground_vel(a0)

loc_155B4:
		bsr.w	sub_11FEE
		tst.w	d1
		bpl.s	loc_155D6
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_155C4
		neg.w	d1

loc_155C4:
		sub.w	d1,y_pos(a0)
		tst.w	y_vel(a0)
		bpl.s	locret_155D4
		move.w	#0,y_vel(a0)

locret_155D4:
		rts
; ---------------------------------------------------------------------------

loc_155D6:
		tst.b	(WindTunnel_flag_P2).w
		bne.s	loc_155E2
		tst.w	y_vel(a0)
		bmi.s	locret_1560A

loc_155E2:
		bsr.w	sub_11FD6
		tst.w	d1
		bpl.s	locret_1560A
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_155F2
		neg.w	d1

loc_155F2:
		add.w	d1,y_pos(a0)
		move.b	d3,angle(a0)
		move.w	#0,y_vel(a0)
		move.w	x_vel(a0),ground_vel(a0)
		bsr.w	Tails_TouchFloor_Check_Spindash

locret_1560A:
		rts
; End of function Tails_DoLevelCollision


; =============== S U B R O U T I N E =======================================


Tails_TouchFloor_Check_Spindash:
		tst.b	spin_dash_flag(a0)
		bne.s	loc_1565E
		move.b	#0,anim(a0)
; End of function Tails_TouchFloor_Check_Spindash


; =============== S U B R O U T I N E =======================================


Tails_TouchFloor:
		move.b	y_radius(a0),d0
		move.b	default_y_radius(a0),y_radius(a0)
		move.b	default_x_radius(a0),x_radius(a0)
		btst	#Status_Roll,status(a0)
		beq.s	loc_1565E
		bclr	#Status_Roll,status(a0)
		move.b	#0,anim(a0)
		sub.b	default_y_radius(a0),d0
		ext.w	d0
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_1564A
		neg.w	d0

loc_1564A:
		move.w	d0,-(sp)
		move.b	angle(a0),d0
		addi.b	#$40,d0
		bpl.s	loc_15658
		neg.w	(sp)

loc_15658:
		move.w	(sp)+,d0
		add.w	d0,y_pos(a0)

loc_1565E:
		bclr	#Status_InAir,status(a0)
		bclr	#Status_Push,status(a0)
		bclr	#Status_RollJump,status(a0)
		move.b	#0,jumping(a0)
		move.w	#0,(Chain_bonus_counter).w
		move.b	#0,flip_angle(a0)
		move.b	#0,flip_type(a0)
		move.b	#0,flips_remaining(a0)
		move.b	#0,scroll_delay_counter(a0)
		move.b	#0,double_jump_flag(a0)
		rts
; End of function Tails_TouchFloor

; ---------------------------------------------------------------------------

loc_1569C:
		cmpi.w	#2,(Player_mode).w
		bne.s	loc_156BE
		tst.w	(Debug_mode_flag).w
		beq.s	loc_156BE
		btst	#button_B,(Ctrl_1_pressed).w
		beq.s	loc_156BE
		move.w	#1,(Debug_placement_mode).w
		clr.b	(Ctrl_1_locked).w
		rts
; ---------------------------------------------------------------------------

loc_156BE:
		tst.b	(Flying_carrying_Sonic_flag).w
		beq.s	loc_156D6
		lea	(Player_1).w,a1
		clr.b	object_control(a1)
		bset	#Status_InAir,status(a1)
		clr.w	(Flying_carrying_Sonic_flag).w

loc_156D6:
		jsr	(MoveSprite_TestGravity2).l
		addi.w	#$30,y_vel(a0)
		btst	#Status_Underwater,status(a0)
		beq.s	loc_156F0
		subi.w	#$20,y_vel(a0)

loc_156F0:
		cmpi.w	#-$100,(Camera_min_Y_pos).w
		bne.s	loc_15700
		move.w	(Screen_Y_wrap_value).w,d0
		and.w	d0,y_pos(a0)

loc_15700:
		bsr.w	sub_15716
		bsr.w	Tails_Check_Screen_Boundaries
		bsr.w	Sonic_RecordPos
		bsr.w	sub_15842
		jmp	(Draw_Sprite).l

; =============== S U B R O U T I N E =======================================


sub_15716:
		tst.b	(Disable_death_plane).w
		bne.s	loc_15742
		tst.b	(Reverse_gravity_flag).w
		bne.s	loc_15734
		move.w	(Camera_max_Y_pos).w,d0
		addi.w	#$E0,d0
		cmp.w	y_pos(a0),d0
		blt.w	loc_15788
		bra.s	loc_15742
; ---------------------------------------------------------------------------

loc_15734:
		move.w	(Camera_min_Y_pos).w,d0
		cmp.w	y_pos(a0),d0
		blt.s	loc_15742
		bra.w	loc_15788
; ---------------------------------------------------------------------------

loc_15742:
		movem.l	a4-a6,-(sp)
		bsr.w	Tails_DoLevelCollision
		movem.l	(sp)+,a4-a6
		btst	#Status_InAir,status(a0)
		bne.s	locret_15786
		moveq	#0,d0
		move.w	d0,y_vel(a0)
		move.w	d0,x_vel(a0)
		move.w	d0,ground_vel(a0)
		move.b	d0,object_control(a0)
		move.b	#0,anim(a0)
		move.w	#$100,priority(a0)
		move.b	#2,routine(a0)
		move.b	#2*60,invulnerability_timer(a0)
		move.b	#0,spin_dash_flag(a0)

locret_15786:
		rts
; ---------------------------------------------------------------------------

loc_15788:
		jmp	(Kill_Character).l
; End of function sub_15716

; ---------------------------------------------------------------------------

loc_1578E:
		cmpi.w	#2,(Player_mode).w
		bne.s	loc_157B0
		tst.w	(Debug_mode_flag).w
		beq.s	loc_157B0
		btst	#button_B,(Ctrl_1_pressed).w
		beq.s	loc_157B0
		move.w	#1,(Debug_placement_mode).w
		clr.b	(Ctrl_1_locked).w
		rts
; ---------------------------------------------------------------------------

loc_157B0:
		tst.b	(Flying_carrying_Sonic_flag).w
		beq.s	loc_157C8
		lea	(Player_1).w,a1
		clr.b	object_control(a1)
		bset	#Status_InAir,status(a1)
		clr.w	(Flying_carrying_Sonic_flag).w

loc_157C8:
		bsr.w	sub_123C2
		jsr	(MoveSprite_TestGravity).l
		bsr.w	Sonic_RecordPos
		bsr.w	sub_15842
		jmp	(Draw_Sprite).l
; ---------------------------------------------------------------------------

loc_157E0:
		tst.w	$3E(a0)
		beq.s	locret_157F2
		subq.w	#1,$3E(a0)
		bne.s	locret_157F2
		move.w	#1,(Restart_level_flag).w

locret_157F2:
		rts
; ---------------------------------------------------------------------------

loc_157F4:
		tst.w	(H_scroll_amount_P2).w
		bne.s	loc_15806
		tst.w	(V_scroll_amount_P2).w
		bne.s	loc_15806
		move.b	#2,routine(a0)

loc_15806:
		bsr.w	sub_15842
		jmp	(Draw_Sprite).l
; ---------------------------------------------------------------------------

loc_15810:
		tst.b	(Flying_carrying_Sonic_flag).w
		beq.s	loc_15828
		lea	(Player_1).w,a1
		clr.b	object_control(a1)
		bset	#Status_InAir,status(a1)
		clr.w	(Flying_carrying_Sonic_flag).w

loc_15828:
		jsr	(MoveSprite_TestGravity2).l
		addi.w	#$10,y_vel(a0)
		bsr.w	Sonic_RecordPos
		bsr.w	sub_15842
		jmp	(Draw_Sprite).l

; =============== S U B R O U T I N E =======================================


sub_15842:
		tst.w	(Competition_mode).w
		bne.s	loc_1585A
		bsr.s	Animate_Tails
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_15856
		eori.b	#2,render_flags(a0)

loc_15856:
		bra.w	Tails_Load_PLC
; ---------------------------------------------------------------------------

loc_1585A:
		bsr.w	Animate_Tails2P
		bra.w	Tails2P_Load_PLC
; End of function sub_15842


; =============== S U B R O U T I N E =======================================


Animate_Tails:
		lea	(AniTails).l,a1

Animate_Tails_Part2:
		moveq	#0,d0
		move.b	anim(a0),d0
		cmp.b	prev_anim(a0),d0
		beq.s	loc_1588A
		move.b	d0,prev_anim(a0)
		move.b	#0,anim_frame(a0)
		move.b	#0,anim_frame_timer(a0)
		bclr	#Status_Push,status(a0)

loc_1588A:
		add.w	d0,d0
		adda.w	(a1,d0.w),a1
		move.b	(a1),d0
		bmi.s	loc_158FA
		move.b	status(a0),d1
		andi.b	#1,d1
		andi.b	#$FC,render_flags(a0)
		or.b	d1,render_flags(a0)
		subq.b	#1,anim_frame_timer(a0)
		bpl.s	locret_158C8
		move.b	d0,anim_frame_timer(a0)
; End of function Animate_Tails


; =============== S U B R O U T I N E =======================================


sub_158B0:
		moveq	#0,d1
		move.b	anim_frame(a0),d1
		move.b	1(a1,d1.w),d0
		cmpi.b	#$FC,d0
		bhs.s	loc_158CA

loc_158C0:
		move.b	d0,mapping_frame(a0)
		addq.b	#1,anim_frame(a0)

locret_158C8:
		rts
; ---------------------------------------------------------------------------

loc_158CA:
		addq.b	#1,d0
		bne.s	loc_158DA
		move.b	#0,anim_frame(a0)
		move.b	1(a1),d0
		bra.s	loc_158C0
; ---------------------------------------------------------------------------

loc_158DA:
		addq.b	#1,d0
		bne.s	loc_158EE
		move.b	2(a1,d1.w),d0
		sub.b	d0,anim_frame(a0)
		sub.b	d0,d1
		move.b	1(a1,d1.w),d0
		bra.s	loc_158C0
; ---------------------------------------------------------------------------

loc_158EE:
		addq.b	#1,d0
		bne.s	locret_158F8
		move.b	2(a1,d1.w),anim(a0)

locret_158F8:
		rts
; End of function sub_158B0

; ---------------------------------------------------------------------------

loc_158FA:
		addq.b	#1,d0
		bne.w	loc_159C8
		moveq	#0,d0
		tst.b	flip_type(a0)
		bmi.w	Anim_Tumble
		move.b	flip_angle(a0),d0
		bne.w	Anim_Tumble
		moveq	#0,d1
		move.b	angle(a0),d0
		bmi.s	loc_1591E
		beq.s	loc_1591E
		subq.b	#1,d0

loc_1591E:
		move.b	status(a0),d2
		andi.b	#1,d2
		bne.s	loc_1592A
		not.b	d0

loc_1592A:
		addi.b	#$10,d0
		bpl.s	loc_15932
		moveq	#3,d1

loc_15932:
		andi.b	#$FC,render_flags(a0)
		eor.b	d1,d2
		or.b	d2,render_flags(a0)
		btst	#Status_Push,status(a0)
		bne.w	loc_15A14
		lsr.b	#4,d0
		andi.b	#6,d0
		move.w	ground_vel(a0),d2
		bpl.s	loc_15956
		neg.w	d2

loc_15956:
		tst.b	status_secondary(a0)
		bpl.w	loc_15960
		add.w	d2,d2

loc_15960:
		move.b	d0,d3
		add.b	d3,d3
		add.b	d3,d3
		lea	(AniTails00).l,a1
		cmpi.w	#$600,d2
		blo.s	loc_1598A
		lea	(AniTails01).l,a1
		move.b	d0,d3
		add.b	d3,d3
		cmpi.w	#$700,d2
		blo.s	loc_1598A
		lea	(AniTails1F).l,a1
		move.b	d0,d3

loc_1598A:
		moveq	#0,d1
		move.b	anim_frame(a0),d1
		move.b	1(a1,d1.w),d0
		cmpi.b	#-1,d0
		bne.s	loc_159A4
		move.b	#0,anim_frame(a0)
		move.b	1(a1),d0

loc_159A4:
		move.b	d0,mapping_frame(a0)
		add.b	d3,mapping_frame(a0)
		subq.b	#1,anim_frame_timer(a0)
		bpl.s	locret_159C6
		neg.w	d2
		addi.w	#$800,d2
		bpl.s	loc_159BC
		moveq	#0,d2

loc_159BC:
		lsr.w	#8,d2
		move.b	d2,anim_frame_timer(a0)
		addq.b	#1,anim_frame(a0)

locret_159C6:
		rts
; ---------------------------------------------------------------------------

loc_159C8:
		addq.b	#1,d0
		bne.s	loc_15A3C
		move.b	status(a0),d1
		andi.b	#1,d1
		andi.b	#$FC,render_flags(a0)
		or.b	d1,render_flags(a0)
		subq.b	#1,anim_frame_timer(a0)
		bpl.w	locret_158C8
		move.w	ground_vel(a0),d2
		bpl.s	loc_159EE
		neg.w	d2

loc_159EE:
		lea	(AniTails03).l,a1
		cmpi.w	#$600,d2
		bhs.s	loc_15A00
		lea	(AniTails02).l,a1

loc_15A00:
		neg.w	d2
		addi.w	#$400,d2
		bpl.s	loc_15A0A
		moveq	#0,d2

loc_15A0A:
		lsr.w	#8,d2
		move.b	d2,anim_frame_timer(a0)
		bra.w	sub_158B0
; ---------------------------------------------------------------------------

loc_15A14:
		subq.b	#1,anim_frame_timer(a0)
		bpl.w	locret_158C8
		move.w	ground_vel(a0),d2
		bmi.s	loc_15A24
		neg.w	d2

loc_15A24:
		addi.w	#$800,d2
		bpl.s	loc_15A2C
		moveq	#0,d2

loc_15A2C:
		lsr.w	#6,d2
		move.b	d2,anim_frame_timer(a0)
		lea	(AniTails04).l,a1
		bra.w	sub_158B0
; ---------------------------------------------------------------------------

loc_15A3C:
		subq.b	#1,anim_frame_timer(a0)
		bpl.w	locret_158C8
		move.w	x_vel(a2),d1
		move.w	y_vel(a2),d2
		jsr	(GetArcTan).l
		cmpi.b	#$15,(Current_zone).w
		bne.s	loc_15A5E
		add.b	(Stat_table).w,d0

loc_15A5E:
		moveq	#0,d1
		move.b	status(a0),d2
		andi.b	#1,d2
		bne.s	loc_15A6E
		not.b	d0
		bra.s	loc_15A72
; ---------------------------------------------------------------------------

loc_15A6E:
		addi.b	#$80,d0

loc_15A72:
		addi.b	#$10,d0
		bpl.s	loc_15A7A
		moveq	#3,d1

loc_15A7A:
		andi.b	#$FC,render_flags(a0)
		eor.b	d1,d2
		or.b	d2,render_flags(a0)
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_15A92
		eori.b	#2,render_flags(a0)

loc_15A92:
		lsr.b	#3,d0
		andi.b	#$C,d0
		move.b	d0,d3
		lea	(AniTails_Tail03).l,a1
		move.b	#3,anim_frame_timer(a0)
		bsr.w	sub_158B0
		add.b	d3,mapping_frame(a0)
		rts
; ---------------------------------------------------------------------------
AniTails:
		include "General/Sprites/Tails/Anim - Tails.asm"
; ---------------------------------------------------------------------------

Tails_Tail_Load_PLC:
		moveq	#0,d0
		move.b	mapping_frame(a0),d0
		cmp.b	(Player_prev_frame_P2_tail).w,d0
		beq.w	locret_15CCE
		move.b	d0,(Player_prev_frame_P2_tail).w
		lea	(PLC_Tails_Tail).l,a2
		add.w	d0,d0
		adda.w	(a2,d0.w),a2
		move.w	(a2)+,d5
		subq.w	#1,d5
		bmi.s	locret_15CCE
		move.w	#tiles_to_bytes(ArtTile_Player_2_Tail),d4
		move.l	#ArtUnc_Tails_Tail,d6
		bra.s	loc_15CA6

; =============== S U B R O U T I N E =======================================


Tails_Load_PLC:
		moveq	#0,d0
		move.b	mapping_frame(a0),d0

Tails_Load_PLC2:
		cmp.b	(Player_prev_frame_P2).w,d0
		beq.s	locret_15CCE
		move.b	d0,(Player_prev_frame_P2).w
		lea	(PLC_Tails).l,a2
		add.w	d0,d0
		adda.w	(a2,d0.w),a2
		move.w	(a2)+,d5
		subq.w	#1,d5
		bmi.s	locret_15CCE
		move.w	#tiles_to_bytes(ArtTile_Player_2),d4
		move.l	#ArtUnc_Tails,d6
		cmpi.w	#2*$D1,d0
		blo.s	loc_15CA6
		move.l	#ArtUnc_Tails_Extra,d6

loc_15CA6:
		moveq	#0,d1
		move.w	(a2)+,d1
		move.w	d1,d3
		lsr.w	#8,d3
		andi.w	#$F0,d3
		addi.w	#$10,d3
		andi.w	#$FFF,d1
		lsl.l	#5,d1
		add.l	d6,d1
		move.w	d4,d2
		add.w	d3,d4
		add.w	d3,d4
		jsr	(Add_To_DMA_Queue).l
		dbf	d5,loc_15CA6

locret_15CCE:
		rts
; End of function Tails_Load_PLC


; =============== S U B R O U T I N E =======================================


Animate_Tails2P:
		lea	(AniTails2P).l,a1

Animate_Tails_Tail2P:
		moveq	#0,d0
		move.b	anim(a0),d0
		cmp.b	prev_anim(a0),d0
		beq.s	loc_15CF8
		move.b	d0,prev_anim(a0)
		move.b	#0,anim_frame(a0)
		move.b	#0,anim_frame_timer(a0)
		bclr	#Status_Push,status(a0)

loc_15CF8:
		add.w	d0,d0
		adda.w	(a1,d0.w),a1
		move.b	(a1),d0
		bmi.s	loc_15D68
		move.b	status(a0),d1
		andi.b	#1,d1
		andi.b	#$FC,render_flags(a0)
		or.b	d1,render_flags(a0)
		subq.b	#1,anim_frame_timer(a0)
		bpl.s	locret_15D36
		move.b	d0,anim_frame_timer(a0)
; End of function Animate_Tails2P


; =============== S U B R O U T I N E =======================================


sub_15D1E:
		moveq	#0,d1
		move.b	anim_frame(a0),d1
		move.b	1(a1,d1.w),d0
		cmpi.b	#$F0,d0
		bhs.s	loc_15D38

loc_15D2E:
		move.b	d0,mapping_frame(a0)
		addq.b	#1,anim_frame(a0)

locret_15D36:
		rts
; ---------------------------------------------------------------------------

loc_15D38:
		addq.b	#1,d0
		bne.s	loc_15D48
		move.b	#0,anim_frame(a0)
		move.b	1(a1),d0
		bra.s	loc_15D2E
; ---------------------------------------------------------------------------

loc_15D48:
		addq.b	#1,d0
		bne.s	loc_15D5C
		move.b	2(a1,d1.w),d0
		sub.b	d0,anim_frame(a0)
		sub.b	d0,d1
		move.b	1(a1,d1.w),d0
		bra.s	loc_15D2E
; ---------------------------------------------------------------------------

loc_15D5C:
		addq.b	#1,d0
		bne.s	locret_15D66
		move.b	2(a1,d1.w),anim(a0)

locret_15D66:
		rts
; End of function sub_15D1E

; ---------------------------------------------------------------------------

loc_15D68:
		addq.b	#1,d0
		bne.w	loc_15E82
		moveq	#0,d0
		move.b	flip_angle(a0),d0
		bne.w	loc_15E1C
		moveq	#0,d1
		move.b	angle(a0),d0
		bmi.s	loc_15D84
		beq.s	loc_15D84
		subq.b	#1,d0

loc_15D84:
		move.b	status(a0),d2
		andi.b	#1,d2
		bne.s	loc_15D90
		not.b	d0

loc_15D90:
		addi.b	#$10,d0
		bpl.s	loc_15D98
		moveq	#3,d1

loc_15D98:
		andi.b	#$FC,render_flags(a0)
		eor.b	d1,d2
		or.b	d2,render_flags(a0)
		btst	#Status_Push,status(a0)
		bne.w	loc_15ECE
		lsr.b	#5,d0
		andi.b	#3,d0
		move.w	ground_vel(a0),d2
		bpl.s	loc_15DBC
		neg.w	d2

loc_15DBC:
		tst.b	status_secondary(a0)
		bpl.w	loc_15DC6
		add.w	d2,d2

loc_15DC6:
		move.b	d0,d3
		lea	(AniTails2P01).l,a1
		cmpi.w	#$600,d2
		bhs.s	loc_15DDC
		lea	(AniTails2P00).l,a1
		add.b	d0,d0

loc_15DDC:
		add.b	d0,d3
		moveq	#0,d1
		move.b	anim_frame(a0),d1
		move.b	1(a1,d1.w),d0
		cmpi.b	#-1,d0
		bne.s	loc_15DF8
		move.b	#0,anim_frame(a0)
		move.b	1(a1),d0

loc_15DF8:
		move.b	d0,mapping_frame(a0)
		add.b	d3,mapping_frame(a0)
		subq.b	#1,anim_frame_timer(a0)
		bpl.s	locret_15E1A
		neg.w	d2
		addi.w	#$800,d2
		bpl.s	loc_15E10
		moveq	#0,d2

loc_15E10:
		lsr.w	#8,d2
		move.b	d2,anim_frame_timer(a0)
		addq.b	#1,anim_frame(a0)

locret_15E1A:
		rts
; ---------------------------------------------------------------------------

loc_15E1C:
		move.b	flip_angle(a0),d0
		moveq	#0,d1
		move.b	status(a0),d2
		andi.b	#1,d2
		bne.s	loc_15E4A
		andi.b	#$FC,render_flags(a0)
		addi.b	#$16,d0
		divu.w	#$2C,d0
		addi.b	#$15,d0
		move.b	d0,mapping_frame(a0)
		move.b	#0,anim_frame_timer(a0)
		rts
; ---------------------------------------------------------------------------

loc_15E4A:
		andi.b	#$FC,render_flags(a0)
		tst.b	flip_type(a0)
		bpl.s	loc_15E62
		ori.b	#1,render_flags(a0)
		addi.b	#$16,d0
		bra.s	loc_15E6E
; ---------------------------------------------------------------------------

loc_15E62:
		ori.b	#3,render_flags(a0)
		neg.b	d0
		addi.b	#$9A,d0

loc_15E6E:
		divu.w	#$2C,d0
		addi.b	#$15,d0
		move.b	d0,mapping_frame(a0)
		move.b	#0,anim_frame_timer(a0)
		rts
; ---------------------------------------------------------------------------

loc_15E82:
		subq.b	#1,anim_frame_timer(a0)
		bpl.w	locret_15D36
		addq.b	#1,d0
		bne.s	loc_15F08
		move.w	ground_vel(a0),d2
		bpl.s	loc_15E96
		neg.w	d2

loc_15E96:
		lea	(AniTails2P03).l,a1
		cmpi.w	#$600,d2
		bhs.s	loc_15EA8
		lea	(AniTails2P02).l,a1

loc_15EA8:
		neg.w	d2
		addi.w	#$400,d2
		bpl.s	loc_15EB2
		moveq	#0,d2

loc_15EB2:
		lsr.w	#8,d2
		move.b	d2,anim_frame_timer(a0)
		move.b	status(a0),d1
		andi.b	#1,d1
		andi.b	#$FC,render_flags(a0)
		or.b	d1,render_flags(a0)
		bra.w	sub_15D1E
; ---------------------------------------------------------------------------

loc_15ECE:
		subq.b	#1,anim_frame_timer(a0)
		bpl.w	locret_15D36
		move.w	ground_vel(a0),d2
		bmi.s	loc_15EDE
		neg.w	d2

loc_15EDE:
		addi.w	#$800,d2
		bpl.s	loc_15EE6
		moveq	#0,d2

loc_15EE6:
		lsr.w	#6,d2
		move.b	d2,anim_frame_timer(a0)
		lea	(AniTails2P04).l,a1
		move.b	status(a0),d1
		andi.b	#1,d1
		andi.b	#$FC,render_flags(a0)
		or.b	d1,render_flags(a0)
		bra.w	sub_15D1E
; ---------------------------------------------------------------------------

loc_15F08:
		move.w	x_vel(a2),d1
		move.w	y_vel(a2),d2
		jsr	(GetArcTan).l
		moveq	#0,d1
		move.b	status(a0),d2
		andi.b	#1,d2
		bne.s	loc_15F26
		not.b	d0
		bra.s	loc_15F2A
; ---------------------------------------------------------------------------

loc_15F26:
		addi.b	#$80,d0

loc_15F2A:
		addi.b	#$10,d0
		bpl.s	loc_15F32
		moveq	#3,d1

loc_15F32:
		andi.b	#$FC,render_flags(a0)
		eor.b	d1,d2
		or.b	d2,render_flags(a0)
		lsr.b	#5,d0
		andi.b	#3,d0
		move.b	d0,d3
		add.b	d0,d0
		add.b	d0,d3
		lea	(AniTails2P_Tail03).l,a1
		move.b	#3,anim_frame_timer(a0)
		bsr.w	sub_15D1E
		add.b	d3,mapping_frame(a0)
		rts
; ---------------------------------------------------------------------------
AniTails2P:
		include "General/Sprites/Tails/Anim - Tails 2P.asm"

; =============== S U B R O U T I N E =======================================


Tails2P_Tail_Load_PLC:
		moveq	#0,d0
		move.b	mapping_frame(a0),d0
		lea	(DPLC_Tails2P_Tail).l,a2
		add.w	d0,d0
		adda.w	(a2,d0.w),a2
		move.w	(a2)+,d5
		subq.w	#1,d5
		bmi.s	locret_160A4
		move.l	#ArtUnc_Tails2P_Tail,d6
		move.w	#tiles_to_bytes(ArtTile_Player_2_Tail),d4
		cmpa.w	#Tails_tails,a0
		beq.s	loc_1607C
		move.w	#tiles_to_bytes(ArtTile_Player_1+$10),d4
		bra.s	loc_1607C
; End of function Tails2P_Tail_Load_PLC


; =============== S U B R O U T I N E =======================================


Tails2P_Load_PLC:
		moveq	#0,d0
		move.b	mapping_frame(a0),d0
		lea	(PLC_Tails2P).l,a2
		add.w	d0,d0
		adda.w	(a2,d0.w),a2
		move.w	(a2)+,d5
		subq.w	#1,d5
		bmi.s	locret_160A4
		move.l	#ArtUnc_Tails2P,d6
		move.w	#tiles_to_bytes(ArtTile_Player_1),d4
		cmpa.w	#Player_1,a0
		beq.s	loc_1607C
		move.w	#tiles_to_bytes(ArtTile_Player_2),d4

loc_1607C:
		moveq	#0,d1
		move.w	(a2)+,d1
		move.w	d1,d3
		lsr.w	#8,d3
		andi.w	#$F0,d3
		addi.w	#$10,d3
		andi.w	#$FFF,d1
		lsl.l	#5,d1
		add.l	d6,d1
		move.w	d4,d2
		add.w	d3,d4
		add.w	d3,d4
		jsr	(Add_To_DMA_Queue).l
		dbf	d5,loc_1607C

locret_160A4:
		rts
; End of function Tails2P_Load_PLC

; ---------------------------------------------------------------------------

Obj_Tails_Tail:
		; Init
		move.l	#Map_Tails_Tail,mappings(a0)
		move.w	#make_art_tile(ArtTile_Player_2_Tail,0,0),art_tile(a0)
		move.w	#$100,priority(a0)
		move.b	#$18,width_pixels(a0)
		move.b	#$18,height_pixels(a0)
		move.b	#4,render_flags(a0)
		move.l	#Obj_Tails_Tail_Main,(a0)

Obj_Tails_Tail_Main:
		; Here, several SSTs are inherited from the parent, normally Tails
		movea.w	$30(a0),a2	; Is Parent in S2
		move.b	angle(a2),angle(a0)
		move.b	status(a2),status(a0)
		move.w	x_pos(a2),x_pos(a0)
		move.w	y_pos(a2),y_pos(a0)
		move.w	priority(a2),priority(a0)
		andi.w	#drawing_mask,art_tile(a0)
		tst.w	art_tile(a2)
		bpl.s	loc_16106
		ori.w	#high_priority,art_tile(a0)

loc_16106:
		moveq	#0,d0
		move.b	anim(a2),d0
		btst	#Status_Push,status(a2)
		beq.s	loc_1612C
		tst.b	(WindTunnel_flag_P2).w
		bne.s	loc_1612C
		; This is checking if parent (Tails) is in its pushing animation
		cmpi.b	#$A9,mapping_frame(a2)
		blo.s	loc_1612C
		cmpi.b	#$AC,mapping_frame(a2)
		bhi.s	loc_1612C
		moveq	#4,d0

loc_1612C:
		cmp.b	objoff_34(a0),d0	; Has the input parent anim changed since last check?
		beq.s	loc_1613C		; If not, branch and skip setting a matching Tails' Tails anim
		move.b	d0,objoff_34(a0)	; Store d0 for the above comparison
		move.b	Obj_Tails_Tail_AniSelection(pc,d0.w),anim(a0)	; Load anim relative to parent's

loc_1613C:
		lea	(AniTails_Tail).l,a1
		bsr.w	Animate_Tails_Part2
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_1615A
		cmpi.b	#3,anim(a0)		; Is this the Directional animation?
		beq.s	loc_1615A		; If so, skip the mirroring
		eori.b	#2,render_flags(a0)	; Reverse the vertical mirror render flag bit (on if off beforehand and vice versa)

loc_1615A:
		bsr.w	Tails_Tail_Load_PLC
		jmp	(Draw_Sprite).l
; ---------------------------------------------------------------------------
; animation master script table for the tails
; chooses which animation script to run depending on what Tails is doing

Obj_Tails_Tail_AniSelection:
		dc.b 0,0	; TailsAni_Walk,Run	->
		dc.b 3		; TailsAni_Roll		-> Directional
		dc.b 3		; TailsAni_Roll2	-> Directional
		dc.b 9		; TailsAni_Push		-> Pushing
		dc.b 1		; TailsAni_Wait		-> Swish
		dc.b 0		; TailsAni_Balance	-> Blank
		dc.b 2		; TailsAni_LookUp	-> Flick
		dc.b 1		; TailsAni_Duck		-> Swish
		dc.b 7		; TailsAni_Spindash	-> Spindash
		dc.b 0,0,0	; TailsAni_Dummy1,2,3	->
		dc.b 8		; TailsAni_Stop		-> Skidding
		dc.b 0,0	; TailsAni_Float,2	->
		dc.b 0		; TailsAni_Spring	->
		dc.b 0		; TailsAni_Hang		->
		dc.b 0		;
		dc.b 0		; TailsAni_Victory	->
		dc.b $A		; TailsAni_Hang2	-> Hanging
		dc.b 0		; TailsAni_Bubble	->
		dc.b 0,0,0	; TailsAni_Death,2,3	->
		dc.b 0		; TailsAni_Slide2?	->
		dc.b 0,0	; TailsAni_Hurt,Slide	->
		dc.b 0		; TailsAni_Blank	->
		dc.b 0,0	; TailsAni_Dummy4,5	->
		dc.b 0		; TailsAni_HaulAss	->
		dc.b $B,$C	; TailsAni_Fly,2	-> Fly1,2
		dc.b $B		; TailsAni_Carry	-> Fly1
		dc.b $C		; TailsAni_Ascend	-> Fly2
		dc.b $B		; TailsAni_Tired	-> Fly1
		dc.b 0,0	; TailsAni_Swim,2	->
		dc.b 0		; TailsAni_Tired2	->
		dc.b 0		; TailsAni_Tired3	->
		dc.b 0
		dc.b 0
		dc.b 0
		dc.b 0
		dc.b 0
		dc.b 0
		dc.b 0
		dc.b 0
		dc.b 0
		even
AniTails_Tail:
		include "General/Sprites/Tails/Anim - Tails Tail.asm"
; ---------------------------------------------------------------------------

Obj_Tails2P_Tail:
		move.l	#Map_Tails2P_Tail,mappings(a0)
		move.w	#make_art_tile(ArtTile_Player_2_Tail,0,0),art_tile(a0)
		cmpa.w	#Tails_tails,a0
		beq.s	loc_16214
		move.w	#make_art_tile(ArtTile_Player_1+$10,0,0),art_tile(a0)

loc_16214:
		move.w	#$100,priority(a0)
		move.b	#$18,width_pixels(a0)
		move.b	#$18,height_pixels(a0)
		move.b	#4,render_flags(a0)
		move.l	#loc_16232,(a0)

loc_16232:
		movea.w	$30(a0),a2
		move.b	angle(a2),angle(a0)
		move.b	status(a2),status(a0)
		move.w	x_pos(a2),x_pos(a0)
		move.w	y_pos(a2),y_pos(a0)
		move.w	priority(a2),priority(a0)
		andi.w	#drawing_mask,art_tile(a0)
		tst.w	art_tile(a2)
		bpl.s	loc_16266
		ori.w	#high_priority,art_tile(a0)

loc_16266:
		moveq	#0,d0
		move.b	anim(a2),d0
		btst	#Status_Push,status(a2)
		beq.s	loc_1627C
		cmpi.b	#5,d0
		beq.s	loc_1627C
		moveq	#4,d0

loc_1627C:
		cmp.b	$34(a0),d0
		beq.s	loc_1628C
		move.b	d0,$34(a0)
		move.b	byte_162A0(pc,d0.w),anim(a0)

loc_1628C:
		lea	(AniTails2P_Tail).l,a1
		bsr.w	Animate_Tails_Tail2P
		bsr.w	Tails2P_Tail_Load_PLC
		jmp	(Draw_Sprite).l
; ---------------------------------------------------------------------------
byte_162A0:
		dc.b 0,0
		dc.b 3
		dc.b 3
		dc.b 0
		dc.b 1
		dc.b 1
		dc.b 1
		dc.b 1
		dc.b 0
		dc.b 1,1,1
		dc.b 0
		dc.b 0,0
		dc.b 0
		dc.b 0
		dc.b 0
		dc.b 0
		dc.b 0
		dc.b 0
		dc.b 0,0,0
		dc.b 0
		dc.b 0,0
		dc.b 0
		dc.b 0,0
		dc.b 0
		dc.b 0,0
		even
AniTails2P_Tail:
		include "General/Sprites/Tails/Anim - Tails 2P Tail.asm"
; ---------------------------------------------------------------------------

; Original MGZ2 boss-transition object omitted here.

Obj_Knuckles:
		lea	(Max_speed).w,a4
		lea	(Distance_from_top).w,a5
		lea	(Dust).w,a6
		tst.w	(Debug_placement_mode).w
		beq.s	Knuckles_Normal
		cmpi.b	#1,(Debug_placement_type).w
		beq.s	loc_16488
		btst	#button_B,(Ctrl_1_pressed).w
		beq.s	loc_1646C
		move.w	#0,(Debug_placement_mode).w

loc_1646C:
		addq.b	#1,mapping_frame(a0)
		cmpi.b	#$FB,mapping_frame(a0)
		blo.s	loc_1647E
		move.b	#0,mapping_frame(a0)

loc_1647E:
		bsr.w	Knuckles_Load_PLC
		jmp	(Draw_Sprite).l
; ---------------------------------------------------------------------------

loc_16488:
		jmp	(DebugMode).l
; ---------------------------------------------------------------------------

Knuckles_Normal:
		moveq	#0,d0
		move.b	routine(a0),d0
		move.w	Knuckles_Index(pc,d0.w),d1
		jmp	Knuckles_Index(pc,d1.w)
; ---------------------------------------------------------------------------
Knuckles_Index:
		dc.w Knuckles_Init-Knuckles_Index
		dc.w Knuckles_Control-Knuckles_Index
		dc.w loc_17BB6-Knuckles_Index
		dc.w loc_17C88-Knuckles_Index
		dc.w loc_17CBA-Knuckles_Index
		dc.w loc_17CCE-Knuckles_Index
		dc.w loc_17CEA-Knuckles_Index
; ---------------------------------------------------------------------------

Knuckles_Init:
		addq.b	#2,routine(a0)
		move.b	#$13,y_radius(a0)
		move.b	#9,x_radius(a0)
		move.b	#$13,default_y_radius(a0)
		move.b	#9,default_x_radius(a0)
		move.l	#Map_Knuckles,mappings(a0)
		move.w	#$100,priority(a0)
		move.b	#$18,width_pixels(a0)
		move.b	#$18,height_pixels(a0)
		move.b	#4,render_flags(a0)
		move.b	#2,character_id(a0)
		move.w	#$600,Max_speed-Max_speed(a4)
		move.w	#$C,Acceleration-Max_speed(a4)
		move.w	#$80,Deceleration-Max_speed(a4)
		tst.b	(Last_star_post_hit).w
		bne.s	Knuckles_Init_Continued
		move.w	#make_art_tile(ArtTile_Player_1,0,0),art_tile(a0)
		move.b	#$C,top_solid_bit(a0)
		move.b	#$D,lrb_solid_bit(a0)
		cmpi.b	#2,(Special_bonus_entry_flag).w
		beq.s	Knuckles_Init_Continued
		move.w	x_pos(a0),(Saved_X_pos).w
		move.w	y_pos(a0),(Saved_Y_pos).w
		move.w	art_tile(a0),(Saved_art_tile).w
		move.w	top_solid_bit(a0),(Saved_solid_bits).w

Knuckles_Init_Continued:
		move.b	#0,flips_remaining(a0)
		move.b	#4,flip_speed(a0)
		move.b	#0,(Super_Sonic_Knux_flag).w
		move.b	#30,air_left(a0)
		subi.w	#$20,x_pos(a0)
		addi.w	#4,y_pos(a0)
		jsr	(Reset_Player_Position_Array).l
		addi.w	#$20,x_pos(a0)
		subi.w	#4,y_pos(a0)
		rts
; ---------------------------------------------------------------------------

Knuckles_Control:
		tst.w	(Debug_mode_flag).w
		beq.s	loc_165A2
		bclr	#button_A,(Ctrl_1_pressed).w
		beq.s	loc_16580
		eori.b	#1,(Reverse_gravity_flag).w

loc_16580:
		btst	#button_B,(Ctrl_1_pressed).w
		beq.s	loc_165A2
		move.w	#1,(Debug_placement_mode).w
		clr.b	(Ctrl_1_locked).w
		btst	#button_C,(Ctrl_1_held).w
		beq.s	locret_165A0
		move.w	#2,(Debug_placement_mode).w

locret_165A0:
		rts
; ---------------------------------------------------------------------------

loc_165A2:
		tst.b	(Ctrl_1_locked).w
		bne.s	loc_165AE
		move.w	(Ctrl_1).w,(Ctrl_1_logical).w

loc_165AE:
		btst	#0,object_control(a0)
		beq.s	loc_165BE
		move.b	#0,double_jump_flag(a0)
		bra.s	loc_165D8
; ---------------------------------------------------------------------------

loc_165BE:
		movem.l	a4-a6,-(sp)
		moveq	#0,d0
		move.b	status(a0),d0
		andi.w	#6,d0
		move.w	Knux_Modes(pc,d0.w),d1
		jsr	Knux_Modes(pc,d1.w)
		movem.l	(sp)+,a4-a6

loc_165D8:
		cmpi.w	#-$100,(Camera_min_Y_pos).w
		bne.s	loc_165E8
		move.w	(Screen_Y_wrap_value).w,d0
		and.w	d0,y_pos(a0)

loc_165E8:
		bsr.s	Knuckles_Display
		bsr.w	SonicKnux_SuperHyper
		bsr.w	Sonic_RecordPos
		bsr.w	Knuckles_Water
		move.b	(Primary_Angle).w,next_tilt(a0)
		move.b	(Secondary_Angle).w,tilt(a0)
		tst.b	(WindTunnel_flag).w
		beq.s	loc_16614
		tst.b	anim(a0)
		bne.s	loc_16614
		move.b	prev_anim(a0),anim(a0)

loc_16614:
		btst	#1,object_control(a0)
		bne.s	loc_16630
		bsr.w	Animate_Knuckles
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_1662C
		eori.b	#2,render_flags(a0)

loc_1662C:
		bsr.w	Knuckles_Load_PLC

loc_16630:
		move.b	object_control(a0),d0
		andi.b	#$A0,d0
		bne.s	locret_16640
		jsr	(TouchResponse).l

locret_16640:
		rts
; ---------------------------------------------------------------------------
Knux_Modes:
		dc.w Knux_Stand_Path-Knux_Modes
		dc.w Knux_Stand_Freespace-Knux_Modes
		dc.w Knux_Spin_Path-Knux_Modes
		dc.w Knux_Spin_Freespace-Knux_Modes

; =============== S U B R O U T I N E =======================================


Knuckles_Display:
		move.b	invulnerability_timer(a0),d0
		beq.s	loc_16658
		subq.b	#1,invulnerability_timer(a0)
		lsr.b	#3,d0
		bcc.s	loc_1665E

loc_16658:
		jsr	(Draw_Sprite).l

loc_1665E:
		btst	#Status_Invincible,status_secondary(a0)
		beq.s	loc_1669A
		tst.b	invincibility_timer(a0)
		beq.s	loc_1669A
		move.b	(Level_frame_counter+1).w,d0
		andi.b	#7,d0
		bne.s	loc_1669A
		subq.b	#1,invincibility_timer(a0)
		bne.s	loc_1669A
		tst.b	(Boss_flag).w
		bne.s	loc_16694
		cmpi.b	#12,air_left(a0)
		blo.s	loc_16694
		move.w	(Current_music).w,d0
		jsr	(Play_Music).l

loc_16694:
		bclr	#Status_Invincible,status_secondary(a0)

loc_1669A:
		btst	#Status_SpeedShoes,status_secondary(a0)
		beq.s	locret_166EC
		tst.b	speed_shoes_timer(a0)
		beq.s	locret_166EC
		move.b	(Level_frame_counter+1).w,d0
		andi.b	#7,d0
		bne.s	locret_166EC
		subq.b	#1,speed_shoes_timer(a0)
		bne.s	locret_166EC
		move.w	#$600,Max_speed-Max_speed(a4)
		move.w	#$C,Acceleration-Max_speed(a4)
		move.w	#$80,Deceleration-Max_speed(a4)
		tst.b	(Super_Sonic_Knux_flag).w
		beq.s	loc_166DE
		move.w	#$800,Max_speed-Max_speed(a4)
		move.w	#$18,Acceleration-Max_speed(a4)
		move.w	#$C0,Deceleration-Max_speed(a4)

loc_166DE:
		bclr	#Status_SpeedShoes,status_secondary(a0)
		moveq	#0,d0
		jmp	(Change_Music_Tempo).l
; ---------------------------------------------------------------------------

locret_166EC:
		rts
; End of function Knuckles_Display


; =============== S U B R O U T I N E =======================================


Knuckles_Water:
		tst.b	(Water_flag).w
		bne.s	loc_166F6

locret_166F4:
		rts
; ---------------------------------------------------------------------------

loc_166F6:
		move.w	(Water_level).w,d0
		cmp.w	y_pos(a0),d0
		bge.s	loc_1676E
		bset	#Status_Underwater,status(a0)
		bne.s	locret_166F4
		addq.b	#1,(Water_entered_counter).w
		movea.l	a0,a1
		bsr.w	Player_ResetAirTimer
		move.l	#Obj_AirCountdown,(Breathing_bubbles).w
		move.b	#$81,(Breathing_bubbles+subtype).w
		move.l	a0,(Breathing_bubbles+$40).w
		move.w	#$300,Max_speed-Max_speed(a4)
		move.w	#6,Acceleration-Max_speed(a4)
		move.w	#$40,Deceleration-Max_speed(a4)
		tst.b	(Super_Sonic_Knux_flag).w
		beq.s	loc_1674A
		move.w	#$400,Max_speed-Max_speed(a4)
		move.w	#$C,Acceleration-Max_speed(a4)
		move.w	#$60,Deceleration-Max_speed(a4)

loc_1674A:
		tst.b	object_control(a0)
		bne.s	locret_166F4
		asr	x_vel(a0)
		asr	y_vel(a0)
		asr	y_vel(a0)
		beq.s	locret_166F4
		move.w	#1<<8,anim(a6)	; and prev_anim
		move.w	#sfx_Splash,d0
		jmp	(Play_SFX).l
; ---------------------------------------------------------------------------

loc_1676E:
		bclr	#Status_Underwater,status(a0)
		beq.w	locret_166F4
		addq.b	#1,(Water_entered_counter).w
		movea.l	a0,a1
		bsr.w	Player_ResetAirTimer
		move.w	#$600,Max_speed-Max_speed(a4)
		move.w	#$C,Acceleration-Max_speed(a4)
		move.w	#$80,Deceleration-Max_speed(a4)
		tst.b	(Super_Sonic_Knux_flag).w
		beq.s	loc_167A8
		move.w	#$800,Max_speed-Max_speed(a4)
		move.w	#$18,Acceleration-Max_speed(a4)
		move.w	#$C0,Deceleration-Max_speed(a4)

loc_167A8:
		cmpi.b	#4,routine(a0)
		beq.s	loc_167C4
		tst.b	object_control(a0)
		bne.s	loc_167C4
		move.w	y_vel(a0),d0
		cmpi.w	#-$400,d0
		blt.s	loc_167C4
		asl	y_vel(a0)

loc_167C4:
		cmpi.b	#$1C,anim(a0)
		beq.w	locret_166F4
		tst.w	y_vel(a0)
		beq.w	locret_166F4
		move.w	#1<<8,anim(a6)	; and prev_anim
		cmpi.w	#-$1000,y_vel(a0)
		bgt.s	loc_167EA
		move.w	#-$1000,y_vel(a0)

loc_167EA:
		move.w	#sfx_Splash,d0
		jmp	(Play_SFX).l
; End of function Knuckles_Water

; ---------------------------------------------------------------------------

Knux_Stand_Path:
		bsr.w	SonicKnux_Spindash
		bsr.w	Knux_Jump
		bsr.w	Player_SlopeResist
		bsr.w	Knux_InputAcceleration_Path
		bsr.w	SonicKnux_Roll
		bsr.w	Player_LevelBound
		jsr	(MoveSprite_TestGravity2).l
		bsr.w	Call_Player_AnglePos
		bsr.w	Player_SlopeRepel
		tst.b	(Background_collision_flag).w
		beq.s	locret_1684A
		bsr.w	sub_F846
		tst.w	d1
		bmi.w	Kill_Character
		movem.l	a4-a6,-(sp)
		bsr.w	CheckLeftWallDist
		tst.w	d1
		bpl.s	loc_1683A
		sub.w	d1,x_pos(a0)

loc_1683A:
		bsr.w	CheckRightWallDist
		tst.w	d1
		bpl.s	loc_16846
		add.w	d1,x_pos(a0)

loc_16846:
		movem.l	(sp)+,a4-a6

locret_1684A:
		rts
; ---------------------------------------------------------------------------

Knux_Stand_Freespace:
		tst.b	double_jump_flag(a0)
		bne.s	Knux_Glide_Freespace
		bsr.w	Knux_JumpHeight
		bsr.w	Knux_ChgJumpDir
		bsr.w	Player_LevelBound
		jsr	(MoveSprite_TestGravity).l
		btst	#Status_Underwater,status(a0)
		beq.s	loc_16872
		subi.w	#$28,y_vel(a0)

loc_16872:
		bsr.w	Player_JumpAngle
		bsr.w	SonicKnux_DoLevelCollision
		rts
; ---------------------------------------------------------------------------

Knux_Glide_Freespace:
		bsr.w	Knuckles_Move_Glide
		bsr.w	Player_LevelBound
		jsr	(MoveSprite_TestGravity2).l
		bsr.w	Knuckles_Glide

locret_1688E:
		rts

; =============== S U B R O U T I N E =======================================


Knuckles_Glide:
		move.b	double_jump_flag(a0),d0
		beq.s	locret_1688E
		cmpi.b	#2,d0
		beq.w	Knuckles_Fall_From_Glide
		cmpi.b	#3,d0
		beq.w	Knuckles_Sliding
		cmpi.b	#4,d0
		beq.w	Knuckles_Wall_Climb
		cmpi.b	#5,d0
		beq.w	Knuckles_Climb_Ledge

		; This function updates 'Gliding_collision_flags'.
		bsr.w	Knux_DoLevelCollision_CheckRet

		btst	#Status_InAir,(Gliding_collision_flags).w
		beq.s	Knux_Gliding_HitFloor

		btst	#Status_Push,(Gliding_collision_flags).w
		bne.w	Knuckles_Gliding_HitWall

		move.b	(Ctrl_1_logical).w,d0
		andi.b	#button_A_mask|button_B_mask|button_C_mask,d0
		bne.s	.continueGliding

		; The player has let go of the jump button, so exit the gliding state
		; and enter the falling state.
		move.b	#2,double_jump_flag(a0)
		move.b	#$21,anim(a0)
		bclr	#Status_Facing,status(a0)
		tst.w	x_vel(a0)
		bpl.s	.skip1
		bset	#Status_Facing,status(a0)

.skip1:
		; Divide Knuckles' X velocity by 4.
		asr.w	x_vel(a0)
		asr.w	x_vel(a0)

		move.b	default_y_radius(a0),y_radius(a0)
		move.b	default_x_radius(a0),x_radius(a0)

		rts
; ---------------------------------------------------------------------------
; loc_1690A:
.continueGliding:
		bra.w	Knuckles_Set_Gliding_Animation
; ---------------------------------------------------------------------------

Knux_Gliding_HitFloor:
		bclr	#Status_Facing,status(a0)
		tst.w	x_vel(a0)
		bpl.s	+
		bset	#Status_Facing,status(a0)

+
		move.b	angle(a0),d0
		addi.b	#$20,d0
		andi.b	#$C0,d0
		beq.s	loc_1693E

		move.w	ground_vel(a0),x_vel(a0)
		move.w	#0,y_vel(a0)

		bra.w	Knux_TouchFloor
; ---------------------------------------------------------------------------

loc_1693E:
		move.b	#3,double_jump_flag(a0)
		move.b	#$CC,mapping_frame(a0)
		move.b	#$7F,anim_frame_timer(a0)
		move.b	#0,anim_frame(a0)

		; The drowning countdown uses the dust clouds' VRAM, so don't create
		; dust if Knuckles is drowning.
		cmpi.b	#12,air_left(a0)
		blo.s	+
		; Create dust clouds.
		move.b	#6,routine(a6)
		move.b	#$15,mapping_frame(a6)

+
		rts
; ---------------------------------------------------------------------------

Knuckles_Gliding_HitWall:
		tst.b	(Disable_wall_grab).w
		bmi.w	.fail

		move.b	lrb_solid_bit(a0),d5
		move.b	double_jump_property(a0),d0
		addi.b	#$40,d0
		bpl.s	.right

;.left:
		bset	#Status_Facing,status(a0)

		bsr.w	CheckLeftCeilingDist
		or.w	d0,d1
		bne.s	.checkFloorLeft

		addq.w	#1,x_pos(a0)
		bra.s	.success

.right:
		bclr	#Status_Facing,status(a0)

		bsr.w	CheckRightCeilingDist
		or.w	d0,d1
		bne.w	.checkFloorRight
; loc_169A6:
.success:
		moveq	#signextendB(sfx_Grab),d0

		; If Hyper Knuckles glides into a wall at a high-enough
		; speed, then make the screen shake and harm all enemies
		; on-screen.
		tst.b	(Super_Sonic_Knux_flag).w
		bpl.s	.noQuake

		cmpi.w	#$480,ground_vel(a0)
		blo.s	.noQuake

		move.w	#$14,(Glide_screen_shake).w
		bsr.w	HyperAttackTouchResponse
		moveq	#signextendB(sfx_Thump),d0
; loc_169C2:
.noQuake:
		jsr	(Play_SFX).l
		move.w	#0,ground_vel(a0)
		move.w	#0,x_vel(a0)
		move.w	#0,y_vel(a0)
		move.b	#4,double_jump_flag(a0)
		move.b	#$B7,mapping_frame(a0)
		move.b	#$7F,anim_frame_timer(a0)
		move.b	#0,anim_frame(a0)
		move.b	#3,double_jump_property(a0)
		; 'x_pos+2' holds the X coordinate that Knuckles was at when he first
		; latched onto the wall.
		move.w	x_pos(a0),x_pos+2(a0)
		rts
; ---------------------------------------------------------------------------
; loc_16A00:
.checkFloorLeft:
		; This adds the Y radius to the X coordinate...
		; This appears to be a bug, but, luckily, the X and Y radius are both
		; 10, so this is harmless.
		move.w	x_pos(a0),d3
		move.b	y_radius(a0),d0
		ext.w	d0
		sub.w	d0,d3
		subq.w	#1,d3

		tst.b	(Reverse_gravity_flag).w
		bne.s	.reverseGravity
; loc_16A14:
.checkFloorCommon:
		move.w	y_pos(a0),d2
		subi.w	#11,d2
		jsr	(ChkFloorEdge_Part3).l

		tst.w	d1
		bmi.s	.fail
		cmpi.w	#12,d1
		bhs.s	.fail
		add.w	d1,y_pos(a0)
		bra.w	.success
; ---------------------------------------------------------------------------
; loc_16A34:
.reverseGravity:
		move.w	y_pos(a0),d2
		addi.w	#11,d2
		eori.w	#$F,d2
		jsr	(ChkFloorEdge_ReverseGravity_Part2).l

		tst.w	d1
		bmi.s	.fail
		cmpi.w	#12,d1
		bhs.s	.fail
		sub.w	d1,y_pos(a0)
		bra.w	.success
; ---------------------------------------------------------------------------
; loc_16A58:
.checkFloorRight:
		; This adds the Y radius to the X coordinate...
		; This appears to be a bug, but, luckily, the X and Y radius are both
		; 10, so this is harmless.
		move.w	x_pos(a0),d3
		move.b	y_radius(a0),d0
		ext.w	d0
		add.w	d0,d3
		addq.w	#1,d3

		tst.b	(Reverse_gravity_flag).w
		bne.s	Knuckles_Gliding_HitWall.reverseGravity

		bra.s	.checkFloorCommon
; ---------------------------------------------------------------------------
; loc_16A6E:
.fail:
		move.b	#2,double_jump_flag(a0)
		move.b	#$21,anim(a0)
		move.b	default_y_radius(a0),y_radius(a0)
		move.b	default_x_radius(a0),x_radius(a0)
		bset	#Status_InAir,(Gliding_collision_flags).w
		rts
; ---------------------------------------------------------------------------

Knuckles_Fall_From_Glide:
		bsr.w	Knux_ChgJumpDir

		; Apply gravity.
		addi.w	#$38,y_vel(a0)

		; Fall slower when underwater.
		btst	#Status_Underwater,status(a0)
		beq.s	.skip1
		subi.w	#$28,y_vel(a0)

.skip1:
		; This function updates 'Gliding_collision_flags'.
		bsr.w	Knux_DoLevelCollision_CheckRet

		btst	#Status_InAir,(Gliding_collision_flags).w
		bne.s	.return

		; Knuckles has touched the ground.
		move.w	#0,ground_vel(a0)
		move.w	#0,x_vel(a0)
		move.w	#0,y_vel(a0)

		move.b	y_radius(a0),d0
		sub.b	default_y_radius(a0),d0
		ext.w	d0
		tst.b	(Reverse_gravity_flag).w
		beq.s	.skip2
		neg.w	d0

.skip2:
		add.w	d0,y_pos(a0)

		moveq	#signextendB(sfx_GlideLand),d0
		jsr	(Play_SFX).l

		move.b	angle(a0),d0
		addi.b	#$20,d0
		andi.b	#$C0,d0
		beq.s	.skip3
		bra.w	Knux_TouchFloor

.skip3:
		bsr.w	Knux_TouchFloor
		move.w	#$F,move_lock(a0)
		move.b	#$23,anim(a0)
; locret_16B04:
.return:
		rts
; ---------------------------------------------------------------------------

Knuckles_Sliding:
		move.b	(Ctrl_1_logical).w,d0
		andi.b	#button_A_mask|button_B_mask|button_C_mask,d0
		beq.s	.getUp

		tst.w	x_vel(a0)
		bpl.s	.goingRight

;.goingLeft:
		addi.w	#$20,x_vel(a0)
		bmi.s	.continueSliding2

		bra.s	.getUp
; ---------------------------------------------------------------------------
; loc_16B20:
.continueSliding2:
		bra.s	.continueSliding
; ---------------------------------------------------------------------------
; loc_16B22:
.goingRight:
		subi.w	#$20,x_vel(a0)
		bpl.s	.continueSliding
; loc_16B2A:
.getUp:
		move.w	#0,ground_vel(a0)
		move.w	#0,x_vel(a0)
		move.w	#0,y_vel(a0)

		move.b	y_radius(a0),d0
		sub.b	default_y_radius(a0),d0
		ext.w	d0
		tst.b	(Reverse_gravity_flag).w
		beq.s	.skip1
		neg.w	d0

.skip1:
		add.w	d0,y_pos(a0)

		bsr.w	Knux_TouchFloor

		move.w	#$F,move_lock(a0)
		move.b	#$22,anim(a0)

		rts
; ---------------------------------------------------------------------------
; loc_16B64:
.continueSliding:
		bsr.w	Knux_DoLevelCollision_CheckRet

		; Get distance from floor in 'd1', and angle of floor in 'd3'.
		bsr.w	sub_11FD6

		; If the distance from the floor is suddenly really high, then
		; Knuckles must have slid off a ledge, so make him enter his falling
		; state.
		cmpi.w	#14,d1
		bge.s	.fail

		tst.b	(Reverse_gravity_flag).w
		beq.s	.skip2
		neg.w	d1

.skip2:
		add.w	d1,y_pos(a0)
		move.b	d3,angle(a0)

		; Play the sliding sound every 8 frames.
		move.b	(Level_frame_counter+1).w,d0
		andi.b	#7,d0
		bne.s	.skip3

		moveq	#signextendB(sfx_GroundSlide),d0
		jsr	(Play_SFX).l
.skip3:
		rts
; ---------------------------------------------------------------------------
; loc_16B96:
.fail:
		move.b	#2,double_jump_flag(a0)
		move.b	#$21,anim(a0)

		move.b	default_y_radius(a0),y_radius(a0)
		move.b	default_x_radius(a0),x_radius(a0)

		bset	#Status_InAir,(Gliding_collision_flags).w
		rts
; ---------------------------------------------------------------------------

Knuckles_Wall_Climb:
		tst.b	(Disable_wall_grab).w
		bmi.w	Knuckles_LetGoOfWall

		; If Knuckles' X coordinate is no longer the same as when he first
		; latched onto the wall, then detach him from the wall. This is
		; probably intended to detach Knuckles from the wall if something
		; physically pushes him away from it.
		move.w	x_pos(a0),d0
		cmp.w	x_pos+2(a0),d0
		bne.w	Knuckles_LetGoOfWall

		; If an object is now carrying Knuckles, then detach him from the
		; wall.
		btst	#Status_OnObj,status(a0)
		bne.w	Knuckles_LetGoOfWall

		move.w	#0,ground_vel(a0)
		move.w	#0,x_vel(a0)
		move.w	#0,y_vel(a0)

		move.l	(Primary_collision_addr).w,(Collision_addr).w
		cmpi.b	#$D,lrb_solid_bit(a0)
		beq.s	+
		move.l	(Secondary_collision_addr).w,(Collision_addr).w
+
		move.b	lrb_solid_bit(a0),d5

		moveq	#0,d1	; Climbing animation delta: make the animation pause.

		btst	#button_up,(Ctrl_1_logical).w
		beq.w	.notClimbingUp

;.climbingUp:
		tst.b	(Reverse_gravity_flag).w
		bne.w	.climbingUp_ReverseGravity

		; Get Knuckles' distance from the wall in 'd1'.
		move.w	y_pos(a0),d2
		subi.w	#11,d2
		bsr.w	GetDistanceFromWall

		; If the wall is far away from Knuckles, then we must have reached a
		; ledge, so make Knuckles climb up onto it.
		cmpi.w	#4,d1
		bge.w	Knuckles_ClimbUp

		; If Knuckles has encountered a small dip in the wall, then make him
		; stop.
		tst.w	d1
		bne.w	.notMoving

		; Get Knuckles' distance from the ceiling in 'd1'.
		move.b	lrb_solid_bit(a0),d5
		move.w	y_pos(a0),d2
		subq.w	#8,d2
		move.w	x_pos(a0),d3
		bsr.w	CheckCeilingDist_WithRadius

		; Check if Knuckles has room above him.
		tst.w	d1
		bpl.s	.moveUp

		; Knuckles is bumping into the ceiling, so push him out.
		sub.w	d1,y_pos(a0)

		moveq	#1,d1	; Climbing animation delta: make the animation play forwards.
		bra.w	.finishMoving
; ---------------------------------------------------------------------------
; loc_16C4C:
.moveUp:
		subq.w	#1,y_pos(a0)

		; Super Knuckles and Hyper Knuckles climb walls faster.
		tst.b	(Super_Sonic_Knux_flag).w
		beq.s	.notSuperOrHyper1
		subq.w	#1,y_pos(a0)

.notSuperOrHyper1:
		moveq	#1,d1	; Climbing animation delta: make the animation play forwards.

		; Don't let Knuckles climb through the level's upper boundary.
		move.w	(Camera_min_Y_pos).w,d0

		; If the level wraps vertically, then don't bother with any of this.
		cmpi.w	#-$100,d0
		beq.w	.finishMoving

		; Check if Knuckles is over the level's top boundary.
		addi.w	#16,d0
		cmp.w	y_pos(a0),d0
		ble.w	.finishMoving

		; Knuckles is climbing over the level's top boundary: push him back
		; down.
		move.w	d0,y_pos(a0)
		bra.w	.finishMoving
; ---------------------------------------------------------------------------
; loc_16C7C:
.climbingDown_ReverseGravity:
		; Knuckles is climbing down.

		; ...I'm not sure what this code is for.
		cmpi.b	#$BD,mapping_frame(a0)
		bne.s	.skip3
		move.b	#$B7,mapping_frame(a0)
		subq.w	#3,y_pos(a0)
		subq.w	#3,x_pos(a0)
		btst	#Status_Facing,status(a0)
		beq.s	.skip3
		addq.w	#3*2,x_pos(a0)

.skip3:
		; Get Knuckles' distance from the wall in 'd1'.
		move.w	y_pos(a0),d2
		subi.w	#11,d2
		bsr.w	GetDistanceFromWall

		; If Knuckles is no longer against the wall (he has climbed off the
		; bottom of it) then make him let go.
		tst.w	d1
		bne.w	Knuckles_LetGoOfWall

		; Get Knuckles' distance from the floor in 'd1'.
		move.b	top_solid_bit(a0),d5
		move.w	y_pos(a0),d2
		subi.w	#9,d2
		move.w	x_pos(a0),d3
		bsr.w	CheckCeilingDist_WithRadius

		; Check if Knuckles has room below him.
		tst.w	d1
		bpl.s	.moveDown_ReverseGravity

		; Knuckles has reached the floor.
		sub.w	d1,y_pos(a0)
		move.b	(Primary_Angle).w,d0
		addi.b	#$40,d0
		neg.b	d0
		subi.b	#$40,d0
		move.b	d0,angle(a0)

		move.w	#0,ground_vel(a0)
		move.w	#0,x_vel(a0)
		move.w	#0,y_vel(a0)

		bsr.w	Knux_TouchFloor

		move.b	#5,anim(a0)

		rts
; ---------------------------------------------------------------------------
; loc_16CFC:
.moveDown_ReverseGravity:
		subq.w	#1,y_pos(a0)

		; Super Knuckles and Hyper Knuckles climb walls faster.
		tst.b	(Super_Sonic_Knux_flag).w
		beq.s	.notSuperOrHyper2
		subq.w	#1,y_pos(a0)

.notSuperOrHyper2:
		moveq	#-1,d1	; Climbing animation delta: make the animation play backwards.
		bra.w	.finishMoving
; ---------------------------------------------------------------------------
; loc_16D10:
.notClimbingUp:
		btst	#button_down,(Ctrl_1_logical).w
		beq.w	.finishMoving

;.climbingDown:
		tst.b	(Reverse_gravity_flag).w
		bne.w	.climbingDown_ReverseGravity

		; ...I'm not sure what this code is for.
		cmpi.b	#$BD,mapping_frame(a0)
		bne.s	.skip4
		move.b	#$B7,mapping_frame(a0)
		addq.w	#3,y_pos(a0)
		subq.w	#3,x_pos(a0)
		btst	#Status_Facing,status(a0)
		beq.s	.skip4
		addq.w	#3*2,x_pos(a0)

.skip4:
		; Get Knuckles' distance from the wall in 'd1'.
		move.w	y_pos(a0),d2
		addi.w	#11,d2
		bsr.w	GetDistanceFromWall

		; If Knuckles is no longer against the wall (he has climbed off the
		; bottom of it) then make him let go.
		tst.w	d1
		bne.w	Knuckles_LetGoOfWall

		; Get Knuckles' distance from the floor in 'd1'.
		move.b	top_solid_bit(a0),d5
		move.w	y_pos(a0),d2
		addi.w	#9,d2
		move.w	x_pos(a0),d3
		bsr.w	sub_F828

		; Check if Knuckles has room below him.
		tst.w	d1
		bpl.s	.moveDown
; loc_16D6E:
.reachedFloor:
		; Knuckles has reached the floor.
		add.w	d1,y_pos(a0)
		move.b	(Primary_Angle).w,angle(a0)

		move.w	#0,ground_vel(a0)
		move.w	#0,x_vel(a0)
		move.w	#0,y_vel(a0)

		bsr.w	Knux_TouchFloor

		move.b	#5,anim(a0)

		rts
; ---------------------------------------------------------------------------
; loc_16D96:
.moveDown:
		addq.w	#1,y_pos(a0)

		; Super Knuckles and Hyper Knuckles climb walls faster.
		tst.b	(Super_Sonic_Knux_flag).w
		beq.s	.notSuperOrHyper3
		addq.w	#1,y_pos(a0)

.notSuperOrHyper3:
		moveq	#-1,d1	; Climbing animation delta: make the animation play backwards.
		bra.s	.finishMoving
; ---------------------------------------------------------------------------
; loc_16DA8:
.climbingUp_ReverseGravity:
		; Get Knuckles' distance from the wall in 'd1'.
		move.w	y_pos(a0),d2
		addi.w	#11,d2
		bsr.w	GetDistanceFromWall

		; If the wall is far away from Knuckles, then we must have reached a
		; ledge, so make Knuckles climb up onto it.
		cmpi.w	#4,d1
		bge.w	Knuckles_ClimbUp

		; If Knuckles has encountered a small dip in the wall, then make him
		; stop.
		tst.w	d1
		bne.w	.notMoving

		; Get Knuckles' distance from the ceiling in 'd1'.
		move.b	lrb_solid_bit(a0),d5
		move.w	y_pos(a0),d2
		addq.w	#8,d2
		move.w	x_pos(a0),d3
		bsr.w	sub_F828

		; Check if Knuckles has room above him.
		tst.w	d1
		bpl.s	.moveUp_ReverseGravity

		; Knuckles is bumping into the ceiling, so push him out.
		add.w	d1,y_pos(a0)

		moveq	#1,d1	; Climbing animation delta: make the animation play forwards.
		bra.w	.finishMoving
; ---------------------------------------------------------------------------
; loc_16DE2:
.moveUp_ReverseGravity:
		addq.w	#1,y_pos(a0)

		; Super Knuckles and Hyper Knuckles climb walls faster.
		tst.b	(Super_Sonic_Knux_flag).w
		beq.s	.notSuperOrHyper4
		addq.w	#1,y_pos(a0)

.notSuperOrHyper4:
		moveq	#1,d1	; Climbing animation delta: make the animation play forwards.

		; Don't let Knuckles climb through the level's upper boundary.

		; If the level wraps vertically, then don't bother with any of this.
		cmpi.w	#-$100,(Camera_min_Y_pos).w
		beq.w	.finishMoving

		; Check if Knuckles is over the level's top boundary.
		move.w	(Camera_max_Y_pos).w,d0
		addi.w	#$D0,d0
		cmp.w	y_pos(a0),d0
		bge.w	.finishMoving

		; Knuckles is climbing over the level's top boundary: push him back
		; down.
		move.w	d0,y_pos(a0)
; loc_16E10:
.finishMoving:
		; This block of code was not here in KiS2.
		; This code detaches Knuckles from the wall if there is
		; ground directly below him. Note that this code specifically
		; does not run if the player is holding up or down: this is
		; because similar code already runs if either of those
		; buttons are being held. Presumably, this check was added so
		; that Knuckles would properly detach from the wall if a
		; rising floor (think Marble Garden Zone Act 2) came up from
		; under him. With that said, KiS2 lacks this logic, and yet
		; Knuckles seems to detach from the wall in Hill Top Zone's
		; rising wall section just fine, so I'm not sure whether this
		; code was ever actually needed in the first place.
		move.b	(Ctrl_1_held_logical).w,d0
		andi.b	#button_up_mask|button_down_mask,d0
		bne.s	.isMovingUpOrDown

		; Get Knuckles' distance from the floor in 'd1'.
		move.b	top_solid_bit(a0),d5
		move.w	y_pos(a0),d2
		addi.w	#9,d2
		move.w	x_pos(a0),d3
	if FixBugs
		; move d1 to the stack pointer to fix the bug where Knuckles
		; resets to his first frame when the player is not holding up or down.
		move.w	d1,-(sp)
	endif
		bsr.w	sub_F828

	if FixBugs
		; move sub_F828's return value to a register that we don't need
		move.w	d1,d0

		; move the original d1 value from stack back to d1.
		move.w	(sp)+,d1

		; Check if Knuckles has room below him.
		tst.w	d0
	else
		; Bug: 'd1' has been overwritten by 'sub_F828', but the code
		; after this needs it for updating Knuckles' animation. This
		; bug is the reason why Knuckles resets to his first climbing
		; frame when the player is not holding up or down.

		; Check if Knuckles has room below him.
		tst.w	d1
	endif
		bmi.w	.reachedFloor

.isMovingUpOrDown:
		; If Knuckles has not moved, skip this.
		tst.w	d1
		beq.s	.notMoving

		; Only animate every 4 frames.
		subq.b	#1,double_jump_property(a0)
		bpl.s	.notMoving
		move.b	#3,double_jump_property(a0)

		; Add delta to animation frame.
		add.b	mapping_frame(a0),d1

	; Make the animation loop.
		cmpi.b	#$B7,d1
		bhs.s	.noLoop1
		move.b	#$BC,d1

.noLoop1:
		cmpi.b	#$BC,d1
		bls.s	.noLoop2
		move.b	#$B7,d1

.noLoop2:
		; Apply the frame.
		move.b	d1,mapping_frame(a0)
; loc_16E60:
.notMoving:
		move.b	#$20,anim_frame_timer(a0)
		move.b	#0,anim_frame(a0)

		move.w	(Ctrl_1_logical).w,d0
		andi.w	#button_A_mask|button_B_mask|button_C_mask,d0
		beq.s	.hasNotJumped

		; Knuckles has jumped off the wall.
		move.w	#-$380,y_vel(a0)
		move.w	#$400,x_vel(a0)

		bchg	#Status_Facing,status(a0)
		bne.s	.goingRight
		neg.w	x_vel(a0)

.goingRight:
		bset	#Status_InAir,status(a0)
		move.b	#1,jumping(a0)

		move.b	#$E,y_radius(a0)
		move.b	#7,x_radius(a0)

		move.b	#2,anim(a0)
		bset	#Status_Roll,status(a0)
		move.b	#0,double_jump_flag(a0)
; locret_16EB8:
.hasNotJumped:
		rts
; ---------------------------------------------------------------------------
; loc_16EBA:
Knuckles_ClimbUp:
		move.b	#5,double_jump_flag(a0)

		cmpi.b	#$BD,mapping_frame(a0)
		beq.s	+

		move.b	#0,double_jump_property(a0)
		bsr.s	Knuckles_DoLedgeClimbingAnimation
+
		rts
; ---------------------------------------------------------------------------
; loc_16ED2:
Knuckles_LetGoOfWall:
		move.b	#2,double_jump_flag(a0)

		move.w	#($21<<8)|$21,anim(a0)	; and prev_anim
		move.b	#$CB,mapping_frame(a0)
		move.b	#7,anim_frame_timer(a0)
		move.b	#1,anim_frame(a0)

		move.b	default_y_radius(a0),y_radius(a0)
		move.b	default_x_radius(a0),x_radius(a0)

		rts
; End of function Knuckles_Glide


; =============== S U B R O U T I N E =======================================

; sub_16EFE:
Knuckles_DoLedgeClimbingAnimation:
		moveq	#0,d0
		move.b	double_jump_property(a0),d0
		lea	Knuckles_ClimbLedge_Frames(pc,d0.w),a1

		move.b	(a1)+,mapping_frame(a0)

		move.b	(a1)+,d0
		ext.w	d0
		btst	#Status_Facing,status(a0)
		beq.s	+
		neg.w	d0

+
		add.w	d0,x_pos(a0)

		move.b	(a1)+,d1
		ext.w	d1
		tst.b	(Reverse_gravity_flag).w
		beq.s	+
		neg.w	d1

+
		add.w	d1,y_pos(a0)

		move.b	(a1)+,anim_frame_timer(a0)

		addq.b	#4,double_jump_property(a0)
		move.b	#0,anim_frame(a0)
		rts
; End of function Knuckles_DoLedgeClimbingAnimation

; ---------------------------------------------------------------------------
; Strangely, the last frame uses frame $D2. It will never be seen, however,
; because it is immediately overwritten by Knuckles' waiting animation.

Knuckles_ClimbLedge_Frames:
	; mapping_frame, x_pos, y_pos, anim_frame_timer
	dc.b  $BD,    3,   -3,    6
	dc.b  $BE,    8,  -10,    6
	dc.b  $BF,   -8,  -12,    6
	dc.b  $D2,    8,   -5,    6
Knuckles_ClimbLedge_Frames_End:

; =============== S U B R O U T I N E =======================================

; sub_16F4E:
GetDistanceFromWall:
		move.b	lrb_solid_bit(a0),d5
		btst	#Status_Facing,status(a0)
		bne.s	.facingLeft

;.facingRight:
		move.w	x_pos(a0),d3
		bra.w	loc_FAA4
; ---------------------------------------------------------------------------
; loc_16F62:
.facingLeft:
		move.w	x_pos(a0),d3
		subq.w	#1,d3
		bra.w	loc_FDC8
; End of function GetDistanceFromWall

; ---------------------------------------------------------------------------

Knuckles_Climb_Ledge:
		tst.b	anim_frame_timer(a0)
		bne.s	locret_16FA6

		bsr.w	Knuckles_DoLedgeClimbingAnimation

		; Have we reached the end of the ledge-climbing animation?
		cmpi.b	#Knuckles_ClimbLedge_Frames_End-Knuckles_ClimbLedge_Frames,double_jump_property(a0)
		bne.s	locret_16FA6

		; Yes.
		move.w	#0,ground_vel(a0)
		move.w	#0,x_vel(a0)
		move.w	#0,y_vel(a0)

		btst	#Status_Facing,status(a0)
		beq.s	+
		subq.w	#1,x_pos(a0)
+
		bsr.w	Knux_TouchFloor
		move.b	#5,anim(a0)

locret_16FA6:
		rts

; =============== S U B R O U T I N E =======================================


Knuckles_Set_Gliding_Animation:
		move.b	#$20,anim_frame_timer(a0)
		move.b	#0,anim_frame(a0)
		move.w	#($20<<8)|$20,anim(a0)	; and prev_anim
		bclr	#Status_Push,status(a0)
		bclr	#Status_Facing,status(a0)

		; Update Knuckles' frame, depending on where he's facing.
		moveq	#0,d0
		move.b	double_jump_property(a0),d0
		addi.b	#$10,d0
		lsr.w	#5,d0
		move.b	RawAni_Knuckles_GlideTurn(pc,d0.w),d1
		move.b	d1,mapping_frame(a0)
		cmpi.b	#$C4,d1
		bne.s	+
		bset	#Status_Facing,status(a0)
		move.b	#$C0,mapping_frame(a0)

+
		rts
; End of function Knuckles_Set_Gliding_Animation

; ---------------------------------------------------------------------------
RawAni_Knuckles_GlideTurn:
		dc.b  $C0
		dc.b  $C1
		dc.b  $C2
		dc.b  $C3
		dc.b  $C4
		dc.b  $C3
		dc.b  $C2
		dc.b  $C1
		even

; =============== S U B R O U T I N E =======================================


Knuckles_Move_Glide:
		cmpi.b	#1,double_jump_flag(a0)
		bne.w	.doNotKillspeed

		move.w	ground_vel(a0),d0
		cmpi.w	#$400,d0
		bhs.s	.mediumSpeed

;.lowSpeed:
		; Increase Knuckles' speed.
		addq.w	#8,d0
		bra.s	.applySpeed
; ---------------------------------------------------------------------------
; loc_1700E:
.mediumSpeed:
		; If Knuckles is at his speed limit, then don't increase his speed.
		cmpi.w	#$1800,d0
		bhs.s	.applySpeed

		; If Knuckles is turning, then don't increase his speed either.
		move.b	double_jump_property(a0),d1
		andi.b	#$7F,d1
		bne.s	.applySpeed

		; Increase Knuckles' speed.
		addq.w	#4,d0

		; Super Knuckles and Hyper Knuckles glide faster.
		tst.b	(Super_Sonic_Knux_flag).w
		beq.s	.applySpeed
		addq.w	#8,d0
; loc_17028:
.applySpeed:
		move.w	d0,ground_vel(a0)

		move.b	double_jump_property(a0),d0
		btst	#button_left,(Ctrl_1_logical).w
		beq.s	.notHoldingLeft

;.holdingLeft:
		; Playing is holding left.
		cmpi.b	#$80,d0
		beq.s	.notHoldingLeft
		tst.b	d0
		bpl.s	.doNotNegate1
		neg.b	d0

.doNotNegate1:
		addq.b	#2,d0
		bra.s	.setNewTurningValue
; ---------------------------------------------------------------------------
; loc_17048:
.notHoldingLeft:
		btst	#button_right,(Ctrl_1_logical).w
		beq.s	.notHoldingRight

;.holdingRight:
		; Playing is holding right.
		tst.b	d0
		beq.s	.notHoldingRight
		bmi.s	.doNotNegate2
		neg.b	d0

.doNotNegate2:
		addq.b	#2,d0
		bra.s	.setNewTurningValue
; ---------------------------------------------------------------------------
; loc_1705C:
.notHoldingRight:
		move.b	d0,d1
		andi.b	#$7F,d1
		beq.s	.setNewTurningValue
		addq.b	#2,d0
; loc_17066:
.setNewTurningValue:
		move.b	d0,double_jump_property(a0)

		move.b	double_jump_property(a0),d0
		jsr	(GetSineCosine).l
		muls.w	ground_vel(a0),d1
		asr.l	#8,d1
		move.w	d1,x_vel(a0)

		; Is Knuckles is falling at a high speed, then create a parachute
		; effect, where gliding makes Knuckles fall slower.
		cmpi.w	#$80,y_vel(a0)
		blt.s	.fallingSlow
		subi.w	#$20,y_vel(a0)
		bra.s	.fallingFast
; ---------------------------------------------------------------------------
; loc_1708E:
.fallingSlow:
		; Apply gravity.
		addi.w	#$20,y_vel(a0)
; loc_17094:
.fallingFast:
		; If Knuckles is above the level's top boundary, then kill his
		; horizontal speed.
		move.w	(Camera_min_Y_pos).w,d0
		cmpi.w	#-$100,d0
		beq.w	.doNotKillspeed

		addi.w	#$10,d0
		cmp.w	y_pos(a0),d0
		ble.w	.doNotKillspeed

		asr.w	x_vel(a0)
		asr.w	ground_vel(a0)
; loc_170B4:
.doNotKillspeed:
		cmpi.w	#$60,(a5)
		beq.s	.doNotModifyBias
		bhs.s	.goUp
		addq.w	#2*2,(a5)

.goUp:
		subq.w	#2,(a5)
; locret_170C0:
.doNotModifyBias:
		rts
; End of function Knuckles_Move_Glide

; ---------------------------------------------------------------------------

Knux_Spin_Path:
		tst.b	spin_dash_flag(a0)
		bne.s	loc_170CC
		bsr.w	Knux_Jump

loc_170CC:
		bsr.w	Player_RollRepel
		bsr.w	Knux_RollSpeed
		bsr.w	Player_LevelBound
		jsr	(MoveSprite_TestGravity2).l
		bsr.w	Call_Player_AnglePos
		bsr.w	Player_SlopeRepel
		tst.b	(Background_collision_flag).w
		beq.s	locret_17116
		bsr.w	sub_F846
		tst.w	d1
		bmi.w	Kill_Character
		movem.l	a4-a6,-(sp)
		bsr.w	CheckLeftWallDist
		tst.w	d1
		bpl.s	loc_17106
		sub.w	d1,x_pos(a0)

loc_17106:
		bsr.w	CheckRightWallDist
		tst.w	d1
		bpl.s	loc_17112
		add.w	d1,x_pos(a0)

loc_17112:
		movem.l	(sp)+,a4-a6

locret_17116:
		rts
; ---------------------------------------------------------------------------

Knux_Spin_Freespace:
		bsr.w	Knux_JumpHeight
		bsr.w	Knux_ChgJumpDir
		bsr.w	Player_LevelBound
		jsr	(MoveSprite_TestGravity).l
		btst	#Status_Underwater,status(a0)
		beq.s	loc_17138
		subi.w	#$28,y_vel(a0)

loc_17138:
		bsr.w	Player_JumpAngle
		bsr.w	SonicKnux_DoLevelCollision
		rts

; =============== S U B R O U T I N E =======================================


Knux_InputAcceleration_Path:
		move.w	Max_speed-Max_speed(a4),d6
		move.w	Acceleration-Max_speed(a4),d5
		move.w	Deceleration-Max_speed(a4),d4
		tst.b	status_secondary(a0)
		bmi.w	loc_17364
		tst.w	move_lock(a0)
		bne.w	loc_1731C
		btst	#button_left,(Ctrl_1_held_logical).w
		beq.s	loc_17168
		bsr.w	sub_17428

loc_17168:
		btst	#button_right,(Ctrl_1_held_logical).w
		beq.s	loc_17174
		bsr.w	sub_174B4

loc_17174:
		move.b	angle(a0),d0
		addi.b	#$20,d0
		andi.b	#$C0,d0
		bne.w	loc_1731C
		tst.w	ground_vel(a0)
		bne.w	loc_1731C
		bclr	#Status_Push,status(a0)
		move.b	#5,anim(a0)
		btst	#Status_OnObj,status(a0)
		beq.w	loc_1722C
		movea.w	interact(a0),a1
		tst.b	status(a1)
		bmi.w	loc_172A8
		moveq	#0,d1
		move.b	width_pixels(a1),d1
		move.w	d1,d2
		add.w	d2,d2
		subq.w	#2,d2
		add.w	x_pos(a0),d1
		sub.w	x_pos(a1),d1
		cmpi.w	#2,d1
		blt.s	loc_171FE
		cmp.w	d2,d1
		bge.s	loc_171D0
		bra.w	loc_172A8
; ---------------------------------------------------------------------------

loc_171D0:
		btst	#Status_Facing,status(a0)
		bne.s	loc_171E2
		move.b	#6,anim(a0)
		bra.w	loc_1731C
; ---------------------------------------------------------------------------

loc_171E2:
		bclr	#Status_Facing,status(a0)
		move.b	#0,anim_frame_timer(a0)
		move.b	#4,anim_frame(a0)
		move.w	#(6<<8)|6,anim(a0)	; and prev_anim
		bra.w	loc_1731C
; ---------------------------------------------------------------------------

loc_171FE:
		btst	#Status_Facing,status(a0)
		beq.s	loc_17210
		move.b	#6,anim(a0)
		bra.w	loc_1731C
; ---------------------------------------------------------------------------

loc_17210:
		bset	#Status_Facing,status(a0)
		move.b	#0,anim_frame_timer(a0)
		move.b	#4,anim_frame(a0)
		move.w	#(6<<8)|6,anim(a0)	; and prev_anim
		bra.w	loc_1731C
; ---------------------------------------------------------------------------

loc_1722C:
		move.w	x_pos(a0),d3
		bsr.w	ChooseChkFloorEdge
		cmpi.w	#$C,d1
		blt.w	loc_172A8
		cmpi.b	#3,next_tilt(a0)
		bne.s	loc_17272
		btst	#Status_Facing,status(a0)
		bne.s	loc_17256
		move.b	#6,anim(a0)
		bra.w	loc_1731C
; ---------------------------------------------------------------------------

loc_17256:
		bclr	#Status_Facing,status(a0)
		move.b	#0,anim_frame_timer(a0)
		move.b	#4,anim_frame(a0)
		move.w	#(6<<8)|6,anim(a0)	; and prev_anim
		bra.w	loc_1731C
; ---------------------------------------------------------------------------

loc_17272:
		cmpi.b	#3,tilt(a0)
		bne.s	loc_172A8
		btst	#Status_Facing,status(a0)
		beq.s	loc_1728C
		move.b	#6,anim(a0)
		bra.w	loc_1731C
; ---------------------------------------------------------------------------

loc_1728C:
		bset	#Status_Facing,status(a0)
		move.b	#0,anim_frame_timer(a0)
		move.b	#4,anim_frame(a0)
		move.w	#(6<<8)|6,anim(a0)	; and prev_anim
		bra.w	loc_1731C
; ---------------------------------------------------------------------------

loc_172A8:
		btst	#button_down,(Ctrl_1_held_logical).w
		beq.s	loc_172E2
		move.b	#8,anim(a0)
		addq.b	#1,scroll_delay_counter(a0)
		cmpi.b	#2*60,scroll_delay_counter(a0)
		blo.s	loc_17322
		move.b	#2*60,scroll_delay_counter(a0)
		tst.b	(Reverse_gravity_flag).w
		bne.s	loc_172D8
		cmpi.w	#8,(a5)
		beq.s	loc_1732E
		subq.w	#2,(a5)
		bra.s	loc_1732E
; ---------------------------------------------------------------------------

loc_172D8:
		cmpi.w	#$D8,(a5)
		beq.s	loc_1732E
		addq.w	#2,(a5)
		bra.s	loc_1732E
; ---------------------------------------------------------------------------

loc_172E2:
		btst	#button_up,(Ctrl_1_logical).w
		beq.s	loc_1731C
		move.b	#7,anim(a0)
		addq.b	#1,scroll_delay_counter(a0)
		cmpi.b	#2*60,scroll_delay_counter(a0)
		blo.s	loc_17322
		move.b	#2*60,scroll_delay_counter(a0)
		tst.b	(Reverse_gravity_flag).w
		bne.s	loc_17312
		cmpi.w	#$C8,(a5)
		beq.s	loc_1732E
		addq.w	#2,(a5)
		bra.s	loc_1732E
; ---------------------------------------------------------------------------

loc_17312:
		cmpi.w	#$18,(a5)
		beq.s	loc_1732E
		subq.w	#2,(a5)
		bra.s	loc_1732E
; ---------------------------------------------------------------------------

loc_1731C:
		move.b	#0,scroll_delay_counter(a0)

loc_17322:
		cmpi.w	#$60,(a5)
		beq.s	loc_1732E
		bcc.s	loc_1732C
		addq.w	#4,(a5)

loc_1732C:
		subq.w	#2,(a5)

loc_1732E:
		tst.b	(Super_Sonic_Knux_flag).w
		beq.s	loc_17338
		move.w	#$C,d5

loc_17338:
		move.b	(Ctrl_1_logical).w,d0
		andi.b	#button_left_mask|button_right_mask,d0
		bne.s	loc_17364
		move.w	ground_vel(a0),d0
		beq.s	loc_17364
		bmi.s	loc_17358
		sub.w	d5,d0
		bcc.s	loc_17352
		move.w	#0,d0

loc_17352:
		move.w	d0,ground_vel(a0)
		bra.s	loc_17364
; ---------------------------------------------------------------------------

loc_17358:
		add.w	d5,d0
		bcc.s	loc_17360
		move.w	#0,d0

loc_17360:
		move.w	d0,ground_vel(a0)

loc_17364:
		move.b	angle(a0),d0
		jsr	(GetSineCosine).l
		muls.w	ground_vel(a0),d1
		asr.l	#8,d1
		move.w	d1,x_vel(a0)
		muls.w	ground_vel(a0),d0
		asr.l	#8,d0
		move.w	d0,y_vel(a0)

loc_17382:
		btst	#6,object_control(a0)
		bne.w	locret_17426
		move.b	angle(a0),d0
		andi.b	#$3F,d0
		beq.s	loc_173A2
		move.b	angle(a0),d0
		addi.b	#$40,d0
		bmi.w	locret_17426

loc_173A2:
		move.b	#$40,d1
		tst.w	ground_vel(a0)
		beq.s	locret_17426
		bmi.s	loc_173B0
		neg.w	d1

loc_173B0:
		move.b	angle(a0),d0
		add.b	d1,d0
		move.w	d0,-(sp)
		bsr.w	sub_F61C
		move.w	(sp)+,d0
		tst.w	d1
		bpl.s	locret_17426
		asl.w	#8,d1
		cmpi.b	#8,(Current_zone).w
		bne.s	loc_173D2
		tst.b	d0
		bpl.s	loc_173D2
		subq.b	#1,d0

loc_173D2:
		addi.b	#$20,d0
		andi.b	#$C0,d0
		beq.s	loc_17422
		cmpi.b	#$40,d0
		beq.s	loc_17408
		cmpi.b	#$80,d0
		beq.s	loc_17402
		add.w	d1,x_vel(a0)
		move.w	#0,ground_vel(a0)
		btst	#Status_Facing,status(a0)
		bne.s	locret_17400
		bset	#Status_Push,status(a0)

locret_17400:
		rts
; ---------------------------------------------------------------------------

loc_17402:
		sub.w	d1,y_vel(a0)
		rts
; ---------------------------------------------------------------------------

loc_17408:
		sub.w	d1,x_vel(a0)
		move.w	#0,ground_vel(a0)
		btst	#Status_Facing,status(a0)
		beq.s	locret_17400
		bset	#Status_Push,status(a0)
		rts
; ---------------------------------------------------------------------------

loc_17422:
		add.w	d1,y_vel(a0)

locret_17426:
		rts
; End of function Knux_InputAcceleration_Path


; =============== S U B R O U T I N E =======================================


sub_17428:
		move.w	ground_vel(a0),d0
		beq.s	loc_17430
		bpl.s	loc_17462

loc_17430:
		bset	#Status_Facing,status(a0)
		bne.s	loc_17444
		bclr	#Status_Push,status(a0)
		move.b	#1,prev_anim(a0)

loc_17444:
		sub.w	d5,d0
		move.w	d6,d1
		neg.w	d1
		cmp.w	d1,d0
		bgt.s	loc_17456
		add.w	d5,d0
		cmp.w	d1,d0
		ble.s	loc_17456
		move.w	d1,d0

loc_17456:
		move.w	d0,ground_vel(a0)
		move.b	#0,anim(a0)
		rts
; ---------------------------------------------------------------------------

loc_17462:
		sub.w	d4,d0
		bcc.s	loc_1746A
		move.w	#-$80,d0

loc_1746A:
		move.w	d0,ground_vel(a0)
	if FixBugs
		move.b	angle(a0),d1
		addi.b	#$20,d1
		andi.b	#$C0,d1
	else
		; These three instructions partially overwrite the inertia value in
		; 'd0'! This causes the character to trigger their skidding
		; animation at different speeds depending on whether they're going
		; right or left. To fix this, make these instructions use 'd1'
		; instead.
		move.b	angle(a0),d0
		addi.b	#$20,d0
		andi.b	#$C0,d0
	endif
		bne.s	locret_174B2
		cmpi.w	#$400,d0
		blt.s	locret_174B2
		tst.b	flip_type(a0)
		bmi.s	locret_174B2
		move.w	#sfx_Skid,d0
		jsr	(Play_SFX).l
		move.b	#$D,anim(a0)
		bclr	#Status_Facing,status(a0)
		cmpi.b	#12,air_left(a0)
		blo.s	locret_174B2
		move.b	#6,routine(a6)
		move.b	#$15,mapping_frame(a6)

locret_174B2:
		rts
; End of function sub_17428


; =============== S U B R O U T I N E =======================================


sub_174B4:
		move.w	ground_vel(a0),d0
		bmi.s	loc_174E8
		bclr	#Status_Facing,status(a0)
		beq.s	loc_174CE
		bclr	#Status_Push,status(a0)
		move.b	#1,prev_anim(a0)

loc_174CE:
		add.w	d5,d0
		cmp.w	d6,d0
		blt.s	loc_174DC
		sub.w	d5,d0
		cmp.w	d6,d0
		bge.s	loc_174DC
		move.w	d6,d0

loc_174DC:
		move.w	d0,ground_vel(a0)
		move.b	#0,anim(a0)
		rts
; ---------------------------------------------------------------------------

loc_174E8:
		add.w	d4,d0
		bcc.s	loc_174F0
		move.w	#$80,d0

loc_174F0:
		move.w	d0,ground_vel(a0)
	if FixBugs
		move.b	angle(a0),d1
		addi.b	#$20,d1
		andi.b	#$C0,d1
	else
		; These three instructions partially overwrite the inertia value in
		; 'd0'! This causes the character to trigger their skidding
		; animation at different speeds depending on whether they're going
		; right or left. To fix this, make these instructions use 'd1'
		; instead.
		move.b	angle(a0),d0
		addi.b	#$20,d0
		andi.b	#$C0,d0
	endif
		bne.s	locret_17538
		cmpi.w	#-$400,d0
		bgt.s	locret_17538
		tst.b	flip_type(a0)
		bmi.s	locret_17538
		move.w	#sfx_Skid,d0
		jsr	(Play_SFX).l
		move.b	#$D,anim(a0)
		bset	#Status_Facing,status(a0)
		cmpi.b	#12,air_left(a0)
		blo.s	locret_17538
		move.b	#6,routine(a6)
		move.b	#$15,mapping_frame(a6)

locret_17538:
		rts
; End of function sub_174B4


; =============== S U B R O U T I N E =======================================


Knux_RollSpeed:
		move.w	Max_speed-Max_speed(a4),d6
		asl.w	#1,d6
		move.w	Acceleration-Max_speed(a4),d5
		asr.w	#1,d5
		tst.b	(Super_Sonic_Knux_flag).w
		beq.s	loc_1754E
		move.w	#6,d5

loc_1754E:
		move.w	#$20,d4
		tst.b	spin_dash_flag(a0)
		bmi.w	loc_175F8
		tst.b	status_secondary(a0)
		bmi.w	loc_175F8
		tst.w	move_lock(a0)
		bne.s	loc_17580
		btst	#button_left,(Ctrl_1_held_logical).w
		beq.s	loc_17574
		bsr.w	sub_1763A

loc_17574:
		btst	#button_right,(Ctrl_1_held_logical).w
		beq.s	loc_17580
		bsr.w	sub_1765E

loc_17580:
		move.w	ground_vel(a0),d0
		beq.s	loc_175A2
		bmi.s	loc_17596
		sub.w	d5,d0
		bcc.s	loc_17590
		move.w	#0,d0

loc_17590:
		move.w	d0,ground_vel(a0)
		bra.s	loc_175A2
; ---------------------------------------------------------------------------

loc_17596:
		add.w	d5,d0
		bcc.s	loc_1759E
		move.w	#0,d0

loc_1759E:
		move.w	d0,ground_vel(a0)

loc_175A2:
		move.w	ground_vel(a0),d0
		bpl.s	loc_175AA
		neg.w	d0

loc_175AA:
		cmpi.w	#$80,d0
		bhs.s	loc_175F8
		tst.b	spin_dash_flag(a0)
		bne.s	loc_175E6
		bclr	#Status_Roll,status(a0)
		move.b	y_radius(a0),d0
		move.b	default_y_radius(a0),y_radius(a0)
		move.b	default_x_radius(a0),x_radius(a0)
		move.b	#5,anim(a0)
		sub.b	default_y_radius(a0),d0
		ext.w	d0
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_175E0
		neg.w	d0

loc_175E0:
		add.w	d0,y_pos(a0)
		bra.s	loc_175F8
; ---------------------------------------------------------------------------

loc_175E6:
		move.w	#$400,ground_vel(a0)
		btst	#Status_Facing,status(a0)
		beq.s	loc_175F8
		neg.w	ground_vel(a0)

loc_175F8:
		cmpi.w	#$60,(a5)
		beq.s	loc_17604
		bcc.s	loc_17602
		addq.w	#4,(a5)

loc_17602:
		subq.w	#2,(a5)

loc_17604:
		move.b	angle(a0),d0
		jsr	(GetSineCosine).l
		muls.w	ground_vel(a0),d0
		asr.l	#8,d0
		move.w	d0,y_vel(a0)
		muls.w	ground_vel(a0),d1
		asr.l	#8,d1
		cmpi.w	#$1000,d1
		ble.s	loc_17628
		move.w	#$1000,d1

loc_17628:
		cmpi.w	#-$1000,d1
		bge.s	loc_17632
		move.w	#-$1000,d1

loc_17632:
		move.w	d1,x_vel(a0)
		bra.w	loc_17382
; End of function Knux_RollSpeed


; =============== S U B R O U T I N E =======================================


sub_1763A:
		move.w	ground_vel(a0),d0
		beq.s	loc_17642
		bpl.s	loc_17650

loc_17642:
		bset	#Status_Facing,status(a0)
		move.b	#2,anim(a0)
		rts
; ---------------------------------------------------------------------------

loc_17650:
		sub.w	d4,d0
		bcc.s	loc_17658
		move.w	#-$80,d0

loc_17658:
		move.w	d0,ground_vel(a0)
		rts
; End of function sub_1763A


; =============== S U B R O U T I N E =======================================


sub_1765E:
		move.w	ground_vel(a0),d0
		bmi.s	loc_17672
		bclr	#Status_Facing,status(a0)
		move.b	#2,anim(a0)
		rts
; ---------------------------------------------------------------------------

loc_17672:
		add.w	d4,d0
		bcc.s	loc_1767A
		move.w	#$80,d0

loc_1767A:
		move.w	d0,ground_vel(a0)
		rts
; End of function sub_1765E


; =============== S U B R O U T I N E =======================================

; sub_17680:
Knux_ChgJumpDir:
		move.w	Max_speed-Max_speed(a4),d6
		move.w	Acceleration-Max_speed(a4),d5
		asl.w	#1,d5
		btst	#Status_RollJump,status(a0)
		bne.s	loc_176D4
		move.w	x_vel(a0),d0
		btst	#button_left,(Ctrl_1_held_logical).w
		beq.s	loc_176B4
		bset	#Status_Facing,status(a0)
		sub.w	d5,d0
		move.w	d6,d1
		neg.w	d1
		cmp.w	d1,d0
		bgt.s	loc_176B4
		add.w	d5,d0
		cmp.w	d1,d0
		ble.s	loc_176B4
		move.w	d1,d0

loc_176B4:
		btst	#button_right,(Ctrl_1_held_logical).w
		beq.s	loc_176D0
		bclr	#Status_Facing,status(a0)
		add.w	d5,d0
		cmp.w	d6,d0
		blt.s	loc_176D0
		sub.w	d5,d0
		cmp.w	d6,d0
		bge.s	loc_176D0
		move.w	d6,d0

loc_176D0:
		move.w	d0,x_vel(a0)

loc_176D4:
		cmpi.w	#$60,(a5)
		beq.s	loc_176E0
		bcc.s	loc_176DE
		addq.w	#4,(a5)

loc_176DE:
		subq.w	#2,(a5)

loc_176E0:
		cmpi.w	#-$400,y_vel(a0)
		blo.s	locret_1770E
		move.w	x_vel(a0),d0
		move.w	d0,d1
		asr.w	#5,d1
		beq.s	locret_1770E
		bmi.s	loc_17702
		sub.w	d1,d0
		bcc.s	loc_176FC
		move.w	#0,d0

loc_176FC:
		move.w	d0,x_vel(a0)
		rts
; ---------------------------------------------------------------------------

loc_17702:
		sub.w	d1,d0
		bcs.s	loc_1770A
		move.w	#0,d0

loc_1770A:
		move.w	d0,x_vel(a0)

locret_1770E:
		rts
; End of function Knux_ChgJumpDir


; =============== S U B R O U T I N E =======================================


Knux_Jump:
		move.b	(Ctrl_1_pressed_logical).w,d0
		andi.b	#button_A_mask|button_B_mask|button_C_mask,d0
		beq.w	locret_177E0
		moveq	#0,d0
		move.b	angle(a0),d0
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_17732
		addi.b	#$40,d0
		neg.b	d0
		subi.b	#$40,d0

loc_17732:
		addi.b	#$80,d0
		movem.l	a4-a6,-(sp)
		jsr	(CalcRoomOverHead).l
		movem.l	(sp)+,a4-a6
		cmpi.w	#6,d1
		blt.w	locret_177E0
		move.w	#$600,d2
		btst	#Status_Underwater,status(a0)
		beq.s	loc_1775C
		move.w	#$300,d2

loc_1775C:
		moveq	#0,d0
		move.b	angle(a0),d0
		subi.b	#$40,d0
		jsr	(GetSineCosine).l
		muls.w	d2,d1
		asr.l	#8,d1
		add.w	d1,x_vel(a0)
		muls.w	d2,d0
		asr.l	#8,d0
		add.w	d0,y_vel(a0)
		bset	#Status_InAir,status(a0)
		bclr	#Status_Push,status(a0)
		addq.l	#4,sp
		move.b	#1,jumping(a0)
		clr.b	stick_to_convex(a0)
		move.w	#sfx_Jump,d0
		jsr	(Play_SFX).l
		move.b	default_y_radius(a0),y_radius(a0)
		move.b	default_x_radius(a0),x_radius(a0)
		btst	#Status_Roll,status(a0)
		bne.s	loc_177E2
		move.b	#$E,y_radius(a0)
		move.b	#7,x_radius(a0)
		move.b	#2,anim(a0)
		bset	#Status_Roll,status(a0)
		move.b	y_radius(a0),d0
		sub.b	default_y_radius(a0),d0
		ext.w	d0
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_177DC
		neg.w	d0

loc_177DC:
		sub.w	d0,y_pos(a0)

locret_177E0:
		rts
; ---------------------------------------------------------------------------

loc_177E2:
		bset	#Status_RollJump,status(a0)
		rts
; End of function Knux_Jump


; =============== S U B R O U T I N E =======================================


Knux_JumpHeight:
		tst.b	jumping(a0)
		beq.s	loc_17818
		move.w	#-$400,d1
		btst	#Status_Underwater,status(a0)
		beq.s	loc_17800
		move.w	#-$200,d1

loc_17800:
		cmp.w	y_vel(a0),d1
		ble.w	Knux_Test_For_Glide
		move.b	(Ctrl_1_held_logical).w,d0
		andi.b	#button_A_mask|button_B_mask|button_C_mask,d0
		bne.s	locret_17816
		move.w	d1,y_vel(a0)

locret_17816:
		rts
; ---------------------------------------------------------------------------

loc_17818:
		tst.b	spin_dash_flag(a0)
		bne.s	locret_1782C
		cmpi.w	#-$FC0,y_vel(a0)
		bge.s	locret_1782C
		move.w	#-$FC0,y_vel(a0)

locret_1782C:
		rts
; ---------------------------------------------------------------------------

Knux_Test_For_Glide:
		tst.b	double_jump_flag(a0)
		bne.w	locret_178CC
		move.b	(Ctrl_1_pressed_logical).w,d0
		andi.b	#button_A_mask|button_B_mask|button_C_mask,d0
		beq.w	locret_178CC
		tst.b	(Super_Sonic_Knux_flag).w
		bne.s	loc_1786C
		cmpi.b	#7,(Super_emerald_count).w
		bhs.s	loc_1785E
		cmpi.b	#7,(Chaos_emerald_count).w
		blo.s	loc_1786C
		tst.b	(Emeralds_converted_flag).w
		bne.s	loc_1786C

loc_1785E:
		cmpi.w	#50,(Ring_count).w
		blo.s	loc_1786C
		tst.b	(Update_HUD_timer).w
		bne.s	Knux_Transform

loc_1786C:
		bclr	#Status_Roll,status(a0)
		move.b	#$A,y_radius(a0)
		move.b	#$A,x_radius(a0)
		bclr	#Status_RollJump,status(a0)
		move.b	#1,double_jump_flag(a0)
		addi.w	#$200,y_vel(a0)
		bpl.s	loc_17898
		move.w	#0,y_vel(a0)

loc_17898:
		moveq	#0,d1
		move.w	#$400,d0
		move.w	d0,ground_vel(a0)
		btst	#Status_Facing,status(a0)
		beq.s	loc_178AE
		neg.w	d0
		moveq	#-$80,d1

loc_178AE:
		move.w	d0,x_vel(a0)
		move.b	d1,double_jump_property(a0)
		move.w	#0,angle(a0)
		move.b	#0,(Gliding_collision_flags).w
		bset	#Status_InAir,(Gliding_collision_flags).w
		bsr.w	Knuckles_Set_Gliding_Animation

locret_178CC:
		rts
; ---------------------------------------------------------------------------

Knux_Transform:
		move.b	#1,(Super_palette_status).w	; set Super/Hyper palette status to 'fading'
		move.b	#$F,(Palette_timer).w
		move.w	#60,(Super_frame_count).w
		move.b	#$81,object_control(a0)
		move.b	#$1F,anim(a0)				; enter 'transformation' animation
		cmpi.b	#7,(Super_emerald_count).w		; does Knuckles have all 7 Super Emeralds?
		blo.s	.super					; if not, turn Super

		move.b	#-1,(Super_Sonic_Knux_flag).w		; set flag to Hyper Knuckles
		move.l	#Obj_HyperSonicKnux_Trail,(Super_stars).w	; load After-Images object
		bra.s	.continued
; ---------------------------------------------------------------------------

	.super:
		move.b	#1,(Super_Sonic_Knux_flag).w		; set flag to Super Knuckles
		move.l	#Obj_SuperSonicKnux_Stars,(Super_stars).w	; load Super Stars object

	.continued:
		move.w	#$800,Max_speed-Max_speed(a4)
		move.w	#$18,Acceleration-Max_speed(a4)
		move.w	#$C0,Deceleration-Max_speed(a4)
		move.b	#0,invincibility_timer(a0)
		bset	#Status_Invincible,status_secondary(a0)
		moveq	#signextendB(sfx_SuperTransform),d0
		jsr	(Play_SFX).l
		moveq	#signextendB(mus_Invincibility),d0		; play invincibility theme
		jmp	(Play_Music).l
; End of function Knux_JumpHeight


; =============== S U B R O U T I N E =======================================


Knux_DoLevelCollision_CheckRet:
		move.l	(Primary_collision_addr).w,(Collision_addr).w
		cmpi.b	#$C,top_solid_bit(a0)
		beq.s	loc_17952
		move.l	(Secondary_collision_addr).w,(Collision_addr).w

loc_17952:
		move.b	lrb_solid_bit(a0),d5
		move.w	x_vel(a0),d1
		move.w	y_vel(a0),d2
		jsr	(GetArcTan).l
		subi.b	#$20,d0
		andi.b	#$C0,d0
		cmpi.b	#$40,d0
		beq.w	loc_179DA
		cmpi.b	#$80,d0
		beq.w	loc_17A62
		cmpi.b	#$C0,d0
		beq.w	loc_17AB0
		bsr.w	CheckLeftWallDist
		tst.w	d1
		bpl.s	loc_1799C
		sub.w	d1,x_pos(a0)
		move.w	#0,x_vel(a0)
		bset	#Status_Push,(Gliding_collision_flags).w

loc_1799C:
		bsr.w	CheckRightWallDist
		tst.w	d1
		bpl.s	loc_179B4
		add.w	d1,x_pos(a0)
		move.w	#0,x_vel(a0)
		bset	#Status_Push,(Gliding_collision_flags).w

loc_179B4:
		bsr.w	sub_11FD6
		tst.w	d1
		bpl.s	locret_179D8
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_179C4
		neg.w	d1

loc_179C4:
		add.w	d1,y_pos(a0)
		move.b	d3,angle(a0)
		move.w	#0,y_vel(a0)
		bclr	#Status_InAir,(Gliding_collision_flags).w

locret_179D8:
		rts
; ---------------------------------------------------------------------------

loc_179DA:
		bsr.w	CheckLeftWallDist
		tst.w	d1
		bpl.s	loc_179F2
		sub.w	d1,x_pos(a0)
		move.w	#0,x_vel(a0)
		bset	#Status_Push,(Gliding_collision_flags).w

loc_179F2:
		bsr.w	sub_11FEE
		tst.w	d1
		bpl.s	loc_17A36
		neg.w	d1
		cmpi.w	#$14,d1
		bhs.s	loc_17A1C
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_17A0A
		neg.w	d1

loc_17A0A:
		add.w	d1,y_pos(a0)
		tst.w	y_vel(a0)
		bpl.s	locret_17A1A
		move.w	#0,y_vel(a0)

locret_17A1A:
		rts
; ---------------------------------------------------------------------------

loc_17A1C:
		bsr.w	CheckRightWallDist
		tst.w	d1
		bpl.s	locret_17A34
		add.w	d1,x_pos(a0)
		move.w	#0,x_vel(a0)
		bset	#Status_Push,(Gliding_collision_flags).w

locret_17A34:
		rts
; ---------------------------------------------------------------------------

loc_17A36:
		tst.w	y_vel(a0)
		bmi.s	locret_17A60
		bsr.w	sub_11FD6
		tst.w	d1
		bpl.s	locret_17A60
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_17A4C
		neg.w	d1

loc_17A4C:
		add.w	d1,y_pos(a0)
		move.b	d3,angle(a0)
		move.w	#0,y_vel(a0)
		bclr	#Status_InAir,(Gliding_collision_flags).w

locret_17A60:
		rts
; ---------------------------------------------------------------------------

loc_17A62:
		bsr.w	CheckLeftWallDist
		tst.w	d1
		bpl.s	loc_17A7A
		sub.w	d1,x_pos(a0)
		move.w	#0,x_vel(a0)
		bset	#Status_Push,(Gliding_collision_flags).w

loc_17A7A:
		jsr	(CheckRightWallDist).l
		tst.w	d1
		bpl.s	loc_17A94
		add.w	d1,x_pos(a0)
		move.w	#0,x_vel(a0)
		bset	#Status_Push,(Gliding_collision_flags).w

loc_17A94:
		bsr.w	sub_11FEE
		tst.w	d1
		bpl.s	locret_17AAE
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_17AA4
		neg.w	d1

loc_17AA4:
		sub.w	d1,y_pos(a0)
		move.w	#0,y_vel(a0)

locret_17AAE:
		rts
; ---------------------------------------------------------------------------

loc_17AB0:
		jsr	(CheckRightWallDist).l
		tst.w	d1
		bpl.s	loc_17ACA
		add.w	d1,x_pos(a0)
		move.w	#0,x_vel(a0)
		bset	#Status_Push,(Gliding_collision_flags).w

loc_17ACA:
		bsr.w	sub_11FEE
		tst.w	d1
		bpl.s	loc_17AEC
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_17ADA
		neg.w	d1

loc_17ADA:
		sub.w	d1,y_pos(a0)
		tst.w	y_vel(a0)
		bpl.s	locret_17AEA
		move.w	#0,y_vel(a0)

locret_17AEA:
		rts
; ---------------------------------------------------------------------------

loc_17AEC:
		tst.w	y_vel(a0)
		bmi.s	locret_17B16
		bsr.w	sub_11FD6
		tst.w	d1
		bpl.s	locret_17B16
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_17B02
		neg.w	d1

loc_17B02:
		add.w	d1,y_pos(a0)
		move.b	d3,angle(a0)
		move.w	#0,y_vel(a0)
		bclr	#Status_InAir,(Gliding_collision_flags).w

locret_17B16:
		rts
; End of function Knux_DoLevelCollision_CheckRet

; ---------------------------------------------------------------------------
; unused/dead code

Knux_TouchFloor_Check_Spindash:
		tst.b	spin_dash_flag(a0)
		bne.s	loc_17B6A
		move.b	#0,anim(a0)
; End of function Knux_TouchFloor_Check_Spindash


; =============== S U B R O U T I N E =======================================


Knux_TouchFloor:
		move.b	y_radius(a0),d0
		move.b	default_y_radius(a0),y_radius(a0)
		move.b	default_x_radius(a0),x_radius(a0)
		btst	#Status_Roll,status(a0)
		beq.s	loc_17B6A
		bclr	#Status_Roll,status(a0)
		move.b	#0,anim(a0)
		sub.b	default_y_radius(a0),d0
		ext.w	d0
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_17B56
		neg.w	d0

loc_17B56:
		move.w	d0,-(sp)
		move.b	angle(a0),d0
		addi.b	#$40,d0
		bpl.s	loc_17B64
		neg.w	(sp)

loc_17B64:
		move.w	(sp)+,d0
		add.w	d0,y_pos(a0)

loc_17B6A:
		bclr	#Status_InAir,status(a0)
		bclr	#Status_Push,status(a0)
		bclr	#Status_RollJump,status(a0)
		move.b	#0,jumping(a0)
		move.w	#0,(Chain_bonus_counter).w
		move.b	#0,flip_angle(a0)
		move.b	#0,flip_type(a0)
		move.b	#0,flips_remaining(a0)
		move.b	#0,scroll_delay_counter(a0)
		move.b	#0,double_jump_flag(a0)
		cmpi.b	#$20,anim(a0)
		blo.s	locret_17BB4
		move.b	#0,anim(a0)

locret_17BB4:
		rts
; End of function Knux_TouchFloor

; ---------------------------------------------------------------------------

loc_17BB6:
		tst.w	(Debug_mode_flag).w
		beq.s	loc_17BD0
		btst	#button_B,(Ctrl_1_pressed).w
		beq.s	loc_17BD0
		move.w	#1,(Debug_placement_mode).w
		clr.b	(Ctrl_1_locked).w
		rts
; ---------------------------------------------------------------------------

loc_17BD0:
		jsr	(MoveSprite_TestGravity2).l
		addi.w	#$30,y_vel(a0)
		btst	#Status_Underwater,status(a0)
		beq.s	loc_17BEA
		subi.w	#$20,y_vel(a0)

loc_17BEA:
		cmpi.w	#-$100,(Camera_min_Y_pos).w
		bne.s	loc_17BFA
		move.w	(Screen_Y_wrap_value).w,d0
		and.w	d0,y_pos(a0)

loc_17BFA:
		bsr.w	sub_17C10
		bsr.w	Player_LevelBound
		bsr.w	Sonic_RecordPos
		bsr.w	sub_17D1E
		jmp	(Draw_Sprite).l

; =============== S U B R O U T I N E =======================================


sub_17C10:
		tst.b	(Disable_death_plane).w
		bne.s	loc_17C3C
		tst.b	(Reverse_gravity_flag).w
		bne.s	loc_17C2E
		move.w	(Camera_max_Y_pos).w,d0
		addi.w	#$E0,d0
		cmp.w	y_pos(a0),d0
		blt.w	loc_17C82
		bra.s	loc_17C3C
; ---------------------------------------------------------------------------

loc_17C2E:
		move.w	(Camera_min_Y_pos).w,d0
		cmp.w	y_pos(a0),d0
		blt.s	loc_17C3C
		bra.w	loc_17C82
; ---------------------------------------------------------------------------

loc_17C3C:
		movem.l	a4-a6,-(sp)
		bsr.w	SonicKnux_DoLevelCollision
		movem.l	(sp)+,a4-a6
		btst	#Status_InAir,status(a0)
		bne.s	locret_17C80
		moveq	#0,d0
		move.w	d0,y_vel(a0)
		move.w	d0,x_vel(a0)
		move.w	d0,ground_vel(a0)
		move.b	d0,object_control(a0)
		move.b	#0,anim(a0)
		move.w	#$100,priority(a0)
		move.b	#2,routine(a0)
		move.b	#2*60,invulnerability_timer(a0)
		move.b	#0,spin_dash_flag(a0)

locret_17C80:
		rts
; ---------------------------------------------------------------------------

loc_17C82:
		jmp	(Kill_Character).l
; End of function sub_17C10

; ---------------------------------------------------------------------------

loc_17C88:
		tst.w	(Debug_mode_flag).w
		beq.s	loc_17CA2
		btst	#button_B,(Ctrl_1_pressed).w
		beq.s	loc_17CA2
		move.w	#1,(Debug_placement_mode).w
		clr.b	(Ctrl_1_locked).w
		rts
; ---------------------------------------------------------------------------

loc_17CA2:
		bsr.w	sub_123C2
		jsr	(MoveSprite_TestGravity).l
		bsr.w	Sonic_RecordPos
		bsr.w	sub_17D1E
		jmp	(Draw_Sprite).l
; ---------------------------------------------------------------------------

loc_17CBA:
		tst.w	$3E(a0)
		beq.s	locret_17CCC
		subq.w	#1,$3E(a0)
		bne.s	locret_17CCC
		move.w	#1,(Restart_level_flag).w

locret_17CCC:
		rts
; ---------------------------------------------------------------------------

loc_17CCE:
		tst.w	(H_scroll_amount).w
		bne.s	loc_17CE0
		tst.w	(V_scroll_amount).w
		bne.s	loc_17CE0
		move.b	#2,routine(a0)

loc_17CE0:
		bsr.w	sub_17D1E
		jmp	(Draw_Sprite).l
; ---------------------------------------------------------------------------

loc_17CEA:
		tst.w	(Debug_mode_flag).w
		beq.s	loc_17D04
		btst	#button_B,(Ctrl_1_pressed).w
		beq.s	loc_17D04
		move.w	#1,(Debug_placement_mode).w
		clr.b	(Ctrl_1_locked).w
		rts
; ---------------------------------------------------------------------------

loc_17D04:
		jsr	(MoveSprite_TestGravity2).l
		addi.w	#$10,y_vel(a0)
		bsr.w	Sonic_RecordPos
		bsr.w	sub_17D1E
		jmp	(Draw_Sprite).l

; =============== S U B R O U T I N E =======================================


sub_17D1E:
		bsr.s	Animate_Knuckles
		tst.b	(Reverse_gravity_flag).w
		beq.s	loc_17D2C
		eori.b	#2,render_flags(a0)

loc_17D2C:
		bra.w	Knuckles_Load_PLC
; End of function sub_17D1E


; =============== S U B R O U T I N E =======================================


Animate_Knuckles:
		lea	(AniKnuckles).l,a1
		moveq	#0,d0
		move.b	anim(a0),d0
		cmp.b	prev_anim(a0),d0
		beq.s	loc_17D58
		move.b	d0,prev_anim(a0)
		move.b	#0,anim_frame(a0)
		move.b	#0,anim_frame_timer(a0)
		bclr	#Status_Push,status(a0)

loc_17D58:
		add.w	d0,d0
		adda.w	(a1,d0.w),a1
		move.b	(a1),d0
		bmi.s	loc_17DC8
		move.b	status(a0),d1
		andi.b	#1,d1
		andi.b	#$FC,render_flags(a0)
		or.b	d1,render_flags(a0)
		subq.b	#1,anim_frame_timer(a0)
		bpl.s	locret_17D96
		move.b	d0,anim_frame_timer(a0)

loc_17D7E:
		moveq	#0,d1
		move.b	anim_frame(a0),d1
		move.b	1(a1,d1.w),d0
		cmpi.b	#$FC,d0
		bhs.s	loc_17D98

loc_17D8E:
		move.b	d0,mapping_frame(a0)
		addq.b	#1,anim_frame(a0)

locret_17D96:
		rts
; ---------------------------------------------------------------------------

loc_17D98:
		addq.b	#1,d0
		bne.s	loc_17DA8
		move.b	#0,anim_frame(a0)
		move.b	1(a1),d0
		bra.s	loc_17D8E
; ---------------------------------------------------------------------------

loc_17DA8:
		addq.b	#1,d0
		bne.s	loc_17DBC
		move.b	2(a1,d1.w),d0
		sub.b	d0,anim_frame(a0)
		sub.b	d0,d1
		move.b	1(a1,d1.w),d0
		bra.s	loc_17D8E
; ---------------------------------------------------------------------------

loc_17DBC:
		addq.b	#1,d0
		bne.s	locret_17DC6
		move.b	2(a1,d1.w),anim(a0)

locret_17DC6:
		rts
; ---------------------------------------------------------------------------

loc_17DC8:
		addq.b	#1,d0
		bne.w	loc_17E84
		moveq	#0,d0
		tst.b	flip_type(a0)
		bmi.w	Anim_Tumble
		move.b	flip_angle(a0),d0
		bne.w	Anim_Tumble
		moveq	#0,d1
		move.b	angle(a0),d0
		bmi.s	loc_17DEC
		beq.s	loc_17DEC
		subq.b	#1,d0

loc_17DEC:
		move.b	status(a0),d2
		andi.b	#1,d2
		bne.s	loc_17DF8
		not.b	d0

loc_17DF8:
		addi.b	#$10,d0
		bpl.s	loc_17E00
		moveq	#3,d1

loc_17E00:
		andi.b	#$FC,render_flags(a0)
		eor.b	d1,d2
		or.b	d2,render_flags(a0)
		btst	#Status_Push,status(a0)
		bne.w	loc_17ECC
		lsr.b	#4,d0
		andi.b	#6,d0
		move.w	ground_vel(a0),d2
		bpl.s	loc_17E24
		neg.w	d2

loc_17E24:
		tst.b	status_secondary(a0)
		bpl.w	loc_17E2E
		add.w	d2,d2

loc_17E2E:
		lea	(AniKnuckles01).l,a1
		cmpi.w	#$600,d2
		bhs.s	loc_17E42
		lea	(AniKnuckles00).l,a1
		add.b	d0,d0

loc_17E42:
		add.b	d0,d0
		move.b	d0,d3
		moveq	#0,d1
		move.b	anim_frame(a0),d1
		move.b	1(a1,d1.w),d0
		cmpi.b	#-1,d0
		bne.s	loc_17E60
		move.b	#0,anim_frame(a0)
		move.b	1(a1),d0

loc_17E60:
		move.b	d0,mapping_frame(a0)
		add.b	d3,mapping_frame(a0)
		subq.b	#1,anim_frame_timer(a0)
		bpl.s	locret_17E82
		neg.w	d2
		addi.w	#$800,d2
		bpl.s	loc_17E78
		moveq	#0,d2

loc_17E78:
		lsr.w	#8,d2
		move.b	d2,anim_frame_timer(a0)
		addq.b	#1,anim_frame(a0)

locret_17E82:
		rts
; ---------------------------------------------------------------------------

loc_17E84:
		move.b	status(a0),d1
		andi.b	#1,d1
		andi.b	#$FC,render_flags(a0)
		or.b	d1,render_flags(a0)
		subq.b	#1,anim_frame_timer(a0)
		bpl.w	locret_17D96
		move.w	ground_vel(a0),d2
		bpl.s	loc_17EA6
		neg.w	d2

loc_17EA6:
		lea	(AniKnuckles03).l,a1
		cmpi.w	#$600,d2
		bhs.s	loc_17EB8
		lea	(AniKnuckles02).l,a1

loc_17EB8:
		neg.w	d2
		addi.w	#$400,d2
		bpl.s	loc_17EC2
		moveq	#0,d2

loc_17EC2:
		lsr.w	#8,d2
		move.b	d2,anim_frame_timer(a0)
		bra.w	loc_17D7E
; ---------------------------------------------------------------------------

loc_17ECC:
		subq.b	#1,anim_frame_timer(a0)
		bpl.w	locret_17D96
		move.w	ground_vel(a0),d2
		bmi.s	loc_17EDC
		neg.w	d2

loc_17EDC:
		addi.w	#$800,d2
		bpl.s	loc_17EE4
		moveq	#0,d2

loc_17EE4:
		lsr.w	#8,d2
		move.b	d2,anim_frame_timer(a0)
		lea	(AniKnuckles04).l,a1
		bra.w	loc_17D7E
; End of function Animate_Knuckles

; ---------------------------------------------------------------------------
AniKnuckles:
		include "General/Sprites/Knuckles/Anim - Knuckles.asm"

; =============== S U B R O U T I N E =======================================


Knuckles_Load_PLC:
		moveq	#0,d0
		move.b	mapping_frame(a0),d0

Knuckles_Load_PLC2:
		cmp.b	(Player_prev_frame).w,d0
		beq.s	locret_18162
		move.b	d0,(Player_prev_frame).w
		move.w	#tiles_to_bytes(ArtTile_Player_1),d4

loc_18122:
		lea	(PLC_Knuckles).l,a2
		add.w	d0,d0
		adda.w	(a2,d0.w),a2
		move.w	(a2)+,d5
		subq.w	#1,d5
		bmi.s	locret_18162
		move.l	#ArtUnc_Knux,d6

loc_1813A:
		moveq	#0,d1
		move.w	(a2)+,d1
		move.w	d1,d3
		lsr.w	#8,d3
		andi.w	#$F0,d3
		addi.w	#$10,d3
		andi.w	#$FFF,d1
		lsl.l	#5,d1
		add.l	d6,d1
		move.w	d4,d2
		add.w	d3,d4
		add.w	d3,d4
		jsr	(Add_To_DMA_Queue).l
		dbf	d5,loc_1813A

locret_18162:
		rts
; End of function Knuckles_Load_PLC

; ---------------------------------------------------------------------------
