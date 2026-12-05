; Imported from skdisasm 5ce792968973cdf6a5b4858a01d28af9d9f151b7.
Ani_LightningShield:
		dc.w .sequence1-Ani_LightningShield
		dc.w .sequence2-Ani_LightningShield
		dc.w .sequence3-Ani_LightningShield
.sequence1:	dc.b    1,   0,   0,   1,   1,   2,   2,   3,   3,   4,   4,   5,   5,   6,   6,   7,   7,   8,   8,   9
		dc.b   $A,  $B, $16, $16, $15, $15, $14, $14, $13, $13, $12, $12
		dc.b  $11, $11, $10, $10,  $F,  $F,  $E,  $E,   9,  $A,  $B, $FF
.sequence2:	dc.b    0,  $C,  $D, $17,  $C,  $D, $17,  $C,  $D, $17,  $C,  $D, $17,  $C,  $D, $17,  $C,  $D, $17,  $C
		dc.b   $D, $FC, $FF
.sequence3:	dc.b    3,   0,   1,   2, $FC, $FF
		even
