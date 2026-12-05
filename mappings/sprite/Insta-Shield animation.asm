; Imported from skdisasm 5ce792968973cdf6a5b4858a01d28af9d9f151b7.
Ani_InstaShield:
		dc.w .sequence1-Ani_InstaShield
		dc.w .sequence2-Ani_InstaShield
.sequence1:	dc.b  $1F,   6, $FF
.sequence2:	dc.b    0,   0,   1,   2,   3,   4,   5,   6,   6,   6,   6,   6,   6,   6,   7, $FD,   0
		even
