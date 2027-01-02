; ---------------------------------------------------------------------------
; Palette descriptor array. IDs are assigned at declaration (S3K-style).
; Descriptors are independent of the destination palette bank.
; ---------------------------------------------------------------------------

palptr	macro	ident,ptr,offset,size
ident		equ (*-PalPointers)/8
		dc.l ptr
		dc.w offset,(size/4)-1
		endm

PalPointers:
ptr_Pal_SegaBG:	palptr	palid_SegaBG, Pal_SegaBG, 0, $80
ptr_Pal_Title:	palptr	palid_Title, Pal_Title, 0, $80
ptr_Pal_LevelSel:	palptr	palid_LevelSel, Pal_LevelSel, 0, $80
ptr_Pal_SonicTails:	palptr	palid_SonicTails, Pal_SonicTails, 0, $20
Pal_Levels:
ptr_Pal_GHZ:	palptr	palid_GHZ, Pal_GHZ, $20, $60
ptr_Pal_LZ:	palptr	palid_LZ, Pal_LZ, $20, $60
ptr_Pal_CPZ:	palptr	palid_CPZ, Pal_CPZ, $20, $60
ptr_Pal_EHZ:	palptr	palid_EHZ, Pal_EHZ, $20, $60
ptr_Pal_HPZ:	palptr	palid_HPZ, Pal_HPZ, $20, $60
ptr_Pal_HTZ1:	palptr	palid_HTZ1, Pal_HTZ, $20, $60
ptr_Pal_Special:	palptr	palid_Special, Pal_Special, 0, $80
ptr_Pal_HPZWater:	palptr	palid_HPZWater, Pal_HPZWater, 0, $80
ptr_Pal_SBZ3:	palptr	palid_SBZ3, Pal_LZ4, $20, $60
ptr_Pal_SBZ3Water:	palptr	palid_SBZ3Water, Pal_LZ4Water, 0, $80
ptr_Pal_HTZ2:	palptr	palid_HTZ2, Pal_HTZ, $20, $60
ptr_Pal_LZSonWater:	palptr	palid_LZSonWater, Pal_HPZSonWat, 0, $20
ptr_Pal_SBZ3SonWat:	palptr	palid_SBZ3SonWat, Pal_SBZSonWat, 0, $20
ptr_Pal_SSResult:	palptr	palid_SSResult, Pal_SSResult, 0, $80
ptr_Pal_Continue:	palptr	palid_Continue, Pal_S1Continue, 0, $40
ptr_Pal_Ending:	palptr	palid_Ending, Pal_S1Ending, 0, $80
ptr_Pal_MTZ:	palptr	palid_MTZ, Pal_MTZ, $20, $60
ptr_Pal_SMZ1:	palptr	palid_SMZ1, Pal_SMZ1, $20, $60
ptr_Pal_SMZ2:	palptr	palid_SMZ2, Pal_SMZ2, $20, $60
ptr_Pal_TitleCard:	palptr	palid_TitleCard, Pal_SonicTails, 0, $40
ptr_Pal_GHZ4Water:	palptr	palid_GHZ4Water, Pal_GHZ4Water, 0, $80
ptr_Pal_MechaSonic:	palptr	palid_MechaSonic, Pal_MechaSonic, $20, $20
ptr_Pal_EHZ2_PP:	palptr	palid_EHZ2_PP, Pal_EHZ2_PP, $20, $60
ptr_Pal_LZWater:	palptr	palid_LZWater, Pal_LZWater, 0, $80
ptr_Pal_MMZ1_Present:	palptr	palid_MMZ1_Present, Pal_MMZ1_Present, $20, $60
ptr_Pal_MMZ1_Past:	palptr	palid_MMZ1_Past, Pal_MMZ1_Past, $20, $60
ptr_Pal_MMZ1_GoodFuture:	palptr	palid_MMZ1_GoodFuture, Pal_MMZ1_GoodFuture, $20, $60
ptr_Pal_MMZ1_BadFuture:	palptr	palid_MMZ1_BadFuture, Pal_MMZ1_BadFuture, $20, $60
ptr_Pal_MMZ2_Present:	palptr	palid_MMZ2_Present, Pal_MMZ2_Present, $20, $60
ptr_Pal_MMZ2_Past:	palptr	palid_MMZ2_Past, Pal_MMZ2_Past, $20, $60
ptr_Pal_MMZ2_GoodFuture:	palptr	palid_MMZ2_GoodFuture, Pal_MMZ2_GoodFuture, $20, $60
ptr_Pal_MMZ2_BadFuture:	palptr	palid_MMZ2_BadFuture, Pal_MMZ2_BadFuture, $20, $60
ptr_Pal_TitleBackground:	palptr	palid_TitleBackground, Pal_TitleBackground, 0, $40
ptr_Pal_TitleForeground:	palptr	palid_TitleForeground, Pal_TitleForeground, $40, $40
ptr_Pal_CPZWater:	palptr	palid_CPZWater, Pal_CPZWater, 0, $80
PalPointers_End:
		if palid_TitleForeground<>37
			fatal "Palette descriptor IDs must preserve the existing order"
		endif
