; Imported from skdisasm 5ce792968973cdf6a5b4858a01d28af9d9f151b7.
Ani_BubbleShield:
		dc.w .sequence1-Ani_BubbleShield
		dc.w .sequence2-Ani_BubbleShield
		dc.w .sequence3-Ani_BubbleShield
.sequence1:	dc.b    1,   0,   9,   0,   9,   0,   9,   1,  $A,   1,  $A,   1,  $A,   2,   9,   2,   9,   2,   9,   3
		dc.b   $A,   3,  $A,   3,  $A,   4,   9,   4,   9,   4,   9,   5,  $A,   5,  $A,   5,  $A,   6,   9,   6
		dc.b    9,   6,   9,   7,  $A,   7,  $A,   7,  $A,   8,   9,   8,   9,   8,   9, $FF
.sequence2:	dc.b    5,   9,  $B,  $B,  $B, $FD,   0
.sequence3:	dc.b    5,  $C,  $C,  $B, $FD,   0
		even
