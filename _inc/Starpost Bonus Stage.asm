; ===========================================================================
; MD CPU: checkpoint entrance to the existing rotating S1 stage. S3&K keeps
; placement consumption and returns without applying death's checkpoint reset.
; CD placement banks remain resident; existing per-era bitsets retain rings.
; The ordinary checkpoint snapshot is left intact for any subsequent death.
; ===========================================================================

; At stage entry, outgoing CD jobs have finished and level RAM is still live.
Starpost_BonusSave:
		tst.b	(Starpost_BonusActive).l
		beq.w	Starpost_BonusRestorePlayers.return
		jsr	(Object_SuspendPlacements).l
		bsr.w	TimeWarp_SaveRings
		move.b	(Current_Timezone).w,(Starpost_BonusEra).l
		move.w	(Current_ZoneAndAct).w,(Starpost_BonusZoneAct).l
		move.w	(v_rings).w,(Starpost_BonusRings).l
		move.b	(v_lifecount).w,(Starpost_BonusLifeFlags).l
		move.l	(v_time).w,(Starpost_BonusTime).l
		jsr	(Player_SizeFlags).l
		move.b	d1,(Starpost_BonusSizeFlags).l
		lea	(f_switch).w,a0
		lea	(Starpost_BonusSwitches).l,a1
		moveq	#3,d0
.switches:
		move.l	(a0)+,(a1)+
		dbf	d0,.switches
		lea	(f_switch_count).w,a0
		moveq	#3,d0
.counts:
		move.l	(a0)+,(a1)+
		dbf	d0,.counts
		lea	(v_player).w,a0
		lea	(Starpost_BonusPlayers).l,a1
		bsr.s	.player
		lea	(v_player2).w,a0
.player:
		move.b	obStatusSecondary(a0),d0
		andi.b	#PlayerPowerup_Mask,d0 ; retain shield kind, invincibility and shoes; no slide lock
		move.b	d0,(a1)+
		clr.b	(a1)+
		move.l	invtime(a0),(a1)+
		rts

; Before selecting destination art, restore the act and era and request the
; CD loader's suspended mode. Entry already released all live placement owners.
Starpost_BonusPrepareReturn:
		tst.b	(Starpost_BonusActive).l
		beq.s	.return
		move.w	(Starpost_BonusZoneAct).l,(Current_ZoneAndAct).w
		move.b	(Starpost_BonusEra).l,(Current_Timezone).w
		move.b	#MCD_ObjectKeep_Suspended,(Respawn_table_keep).w
.return:	rts

; Scene clears erase these channels and reuse the counts as S1 sine scratch.
Starpost_BonusRestoreSwitches:
		tst.b	(Starpost_BonusActive).l
		beq.s	.return
		lea	(Starpost_BonusSwitches).l,a0
		lea	(f_switch).w,a1
		moveq	#3,d0
.switches:
		move.l	(a0)+,(a1)+
		dbf	d0,.switches
		lea	(f_switch_count).w,a1
		moveq	#3,d0
.counts:
		move.l	(a0)+,(a1)+
		dbf	d0,.counts
.return:	rts

; Run after character constructors, before the first playable update. Reuse
; the ordinary shield/speed helpers; keep both players' remaining effect times.
Starpost_BonusRestorePlayers:
		tst.b	(Starpost_BonusActive).l
		beq.s	.return
		lea	(Starpost_BonusPlayers).l,a4
		lea	(v_player).w,a2
		bsr.s	.player
		lea	(v_player2).w,a2
		bsr.s	.player
		move.b	(v_player+obStatusSecondary).w,d0
		or.b	(v_player2+obStatusSecondary).w,d0
		move.b	d0,-(sp)
		btst	#obStatusSecondary_isInvincible,d0
		beq.s	.shoes
		move.l	#Obj35,(v_starsobj+code).w
		move.w	#MusID_Invincible,d0
		jsr	(PlayMusic).l
.shoes:
		move.b	(sp)+,d0
		btst	#obStatusSecondary_hasSpeedShoes,d0
		beq.s	.return
		moveq	#8,d0
		jmp	(ChangeMusicTempo).l
.return:	rts
.player:
		tst.l	code(a2)
		beq.s	.absent
		move.b	(a4),obStatusSecondary(a2)
		move.l	2(a4),invtime(a2)
		jsr	(Player_UpdateSpeed).l
		btst	#obStatusSecondary_hasShield,obStatusSecondary(a2)
		beq.s	.absent
		jsr	(Shield_CreateEffect).l
.absent:
		addq.w	#6,a4
		rts
