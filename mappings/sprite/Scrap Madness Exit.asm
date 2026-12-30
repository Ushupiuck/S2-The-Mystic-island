; MD sprite mappings adapted from s1disasm AS, SBZ2 objects 82 and 83.
Map_SMZEggman:
		dc.w	.stand-Map_SMZEggman
		dc.w	.laugh1-Map_SMZEggman
		dc.w	.laugh2-Map_SMZEggman
		dc.w	.jump1-Map_SMZEggman
		dc.w	.jump2-Map_SMZEggman
.stand:
		dc.w	3
		dc.b	-4,$0
		dc.w	$8F,-24
		dc.b	-24,$E
		dc.w	$0,-16
		dc.b	0,$F
		dc.w	$6F,-16
.laugh1:
		dc.w	4
		dc.b	-24,$D
		dc.w	$E,-16
		dc.b	-24,$E
		dc.w	$0,-16
		dc.b	0,$F
		dc.w	$6F,-16
		dc.b	-4,$0
		dc.w	$8F,-24
.laugh2:
		dc.w	4
		dc.b	-23,$D
		dc.w	$E,-16
		dc.b	-23,$E
		dc.w	$0,-16
		dc.b	1,$F
		dc.w	$7F,-16
		dc.b	-3,$0
		dc.w	$8F,-24
.jump1:
		dc.w	4
		dc.b	-12,$F
		dc.w	$820,-16
		dc.b	-11,$4
		dc.w	$830,16
		dc.b	8,$9
		dc.w	$84E,-16
		dc.b	-20,$E
		dc.w	$0,-16
.jump2:
		dc.w	4
		dc.b	-16,$F
		dc.w	$820,-16
		dc.b	-15,$4
		dc.w	$830,16
		dc.b	8,$6
		dc.w	$83E,-8
		dc.b	-24,$E
		dc.w	$0,-16

; The remaining blocks share a centered mapping and one collision surface.
SMZFloorRow macro count
		dc.w	count
SMZFloorOffset set -(count)*16
		rept	count
		dc.b	-16,$F
		dc.w	0,SMZFloorOffset
SMZFloorOffset set SMZFloorOffset+32
		endr
		endm
Map_SMZFloor:
		dc.w	SMZFloorRow_8-Map_SMZFloor
		dc.w	SMZFloorRow_7-Map_SMZFloor
		dc.w	SMZFloorRow_6-Map_SMZFloor
		dc.w	SMZFloorRow_5-Map_SMZFloor
		dc.w	SMZFloorRow_4-Map_SMZFloor
		dc.w	SMZFloorRow_3-Map_SMZFloor
		dc.w	SMZFloorRow_2-Map_SMZFloor
		dc.w	SMZFloorRow_1-Map_SMZFloor
SMZFloorRow_8:		SMZFloorRow 8
SMZFloorRow_7:		SMZFloorRow 7
SMZFloorRow_6:		SMZFloorRow 6
SMZFloorRow_5:		SMZFloorRow 5
SMZFloorRow_4:		SMZFloorRow 4
SMZFloorRow_3:		SMZFloorRow 3
SMZFloorRow_2:		SMZFloorRow 2
SMZFloorRow_1:		SMZFloorRow 1

Map_SMZFragment:
		dc.w	.part0-Map_SMZFragment
		dc.w	.part1-Map_SMZFragment
		dc.w	.part2-Map_SMZFragment
		dc.w	.part3-Map_SMZFragment
.part0:		dc.w	2
		dc.b	-8,1
		dc.w	0,-8
		dc.b	-8,1
		dc.w	4,0
.part1:		dc.w	2
		dc.b	-8,1
		dc.w	8,-8
		dc.b	-8,1
		dc.w	12,0
.part2:		dc.w	2
		dc.b	-8,1
		dc.w	2,-8
		dc.b	-8,1
		dc.w	6,0
.part3:		dc.w	2
		dc.b	-8,1
		dc.w	10,-8
		dc.b	-8,1
		dc.w	14,0
