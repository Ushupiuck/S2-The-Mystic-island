; ---------------------------------------------------------------------------
; Blue Spheres board core (MD 68000). Used by the perspective scene.
; Original loop traversal adapted from S3&K (sonicretro/skdisasm, 5ce792968973).
; a6 points to a caller-owned BSph_StateSize-byte work area; no SST or VDP use.
; The scene must call TouchCell only on a fresh grounded contact.
; ---------------------------------------------------------------------------

; d0.w = stage index 0..13 (Chaos 0..6, Super 7..13), a6 = state. Returns d0=0 or -1 (invalid index).
; Clobbers d1-d3/a0-a1. Layout source: $400 cells + four big-endian words.
BlueSpheres_LoadBoard:
		cmpi.w	#BSph_StageCount,d0
		bhs.s	.invalid
		moveq	#0,d1
		move.w	d0,d1
		lsl.w	#2,d1
		lea	BlueSpheres_LayoutIndex(pc),a0
		movea.l	(a0,d1.w),a0
		lea	BSph_Board(a6),a1
		moveq	#0,d2
		move.w	#$400-1,d1
.copy:
		move.b	(a0)+,d3
		move.b	d3,(a1)+
		cmpi.b	#2,d3
		bne.s	.next
		addq.w	#1,d2
.next:
		dbf	d1,.copy
		move.w	d2,BSph_BlueLeft(a6)
		move.w	(a0)+,BSph_Angle(a6)
		move.w	(a0)+,BSph_X(a6)
		move.w	(a0)+,BSph_Y(a6)
		move.w	(a0)+,BSph_RingsLeft(a6)
		clr.w	BSph_Rings(a6)
		clr.b	BSph_Cleared(a6)
		clr.b	BSph_Failed(a6)
		clr.w	BSph_Difficulty(a6)
		moveq	#0,d0
		rts
.invalid:
		moveq	#-1,d0
		rts

; d0.w = linear cell index (wraps to 10 bits); a6 = state.
; Returns d0 = contacted item (0 empty, 1 red, 2 blue, 3 bumper,
; 4 ring, 5 yellow); d1 = 1 only when a blue loop becomes rings.
; Clobbers d2-d6/a1-a5. Caller handles bounce, jump, sound and presentation.
BlueSpheres_TouchCell:
		moveq	#0,d1
		moveq	#0,d2
		tst.b	BSph_Cleared(a6)
		bne.s	.empty
		tst.b	BSph_Failed(a6)
		bne.s	.empty
		andi.w	#$3FF,d0
		lea	BSph_Board(a6),a1
		adda.w	d0,a1
		move.b	(a1),d2
		cmpi.b	#2,d2
		beq.s	.blue
		cmpi.b	#1,d2
		bne.s	.notRed
		st	BSph_Failed(a6)
.notRed:
		cmpi.b	#4,d2
		bne.s	.return
		clr.b	(a1)
		addq.w	#1,BSph_Rings(a6)
		tst.w	BSph_RingsLeft(a6)
		beq.s	.return
		subq.w	#1,BSph_RingsLeft(a6)
.return:
		move.l	d2,d0
		rts
.empty:
		moveq	#0,d0
		rts
.blue:
		bsr.w	BlueSpheres_Decrement
		move.b	#$A,(a1)
		bsr.w	BlueSpheres_ConvertLoop
		move.b	#1,(a1)
		tst.w	d1
		beq.s	.blueDone
		move.b	#4,(a1)
		moveq	#1,d1
.blueDone:
		moveq	#2,d0
		rts

; Preserves all registers, including the loop traversal's d0/d1.
BlueSpheres_Decrement:
		tst.w	BSph_BlueLeft(a6)
		beq.s	.return
		subq.w	#1,BSph_BlueLeft(a6)
		bne.s	.return
		st	BSph_Cleared(a6)
.return:
		rts


; d0.l = zero-based original level number ($00000000-$07FFFFFF).
; a6 = work record. Builds the original four mirrored 16x16 sections.
; No cartridge lock-on, title screen or save-code dependency.
BlueSpheres_GenerateBoard:
		andi.l	#$7FFFFFF,d0
		move.l	d0,BSph_LevelNumber(a6)
		move.l	d0,d7
		move.w	d0,d2
		andi.w	#$7F,d2
		move.b	d2,BSph_QuadrantIDs(a6)
		moveq	#127,d1
		bsr.w	BlueSpheres_LevelRemainder
		mulu.w	#3,d0
		addq.w	#1,d0
		divu.w	#127,d0
		swap	d0
		move.b	d0,BSph_QuadrantIDs+1(a6)
		move.l	d7,d0
		moveq	#126,d1
		bsr.w	BlueSpheres_LevelRemainder
		mulu.w	#5,d0
		addq.w	#2,d0
		divu.w	#126,d0
		swap	d0
		move.b	d0,BSph_QuadrantIDs+2(a6)
		move.l	d7,d0
		moveq	#125,d1
		bsr.w	BlueSpheres_LevelRemainder
		mulu.w	#7,d0
		addq.w	#3,d0
		divu.w	#125,d0
		swap	d0
		move.b	d0,BSph_QuadrantIDs+3(a6)
		clr.w	BSph_BlueLeft(a6)
		clr.w	BSph_RingsLeft(a6)
		clr.w	BSph_Rings(a6)
		clr.w	BSph_Difficulty(a6)
		clr.b	BSph_Cleared(a6)
		clr.b	BSph_Failed(a6)
		move.w	#$4000,BSph_Angle(a6)
		move.w	#$1000,BSph_X(a6)
		move.w	#$300,BSph_Y(a6)
		lea	(BlueSpheres_Quadrants).l,a0
		lea	BlueSpheres_QuadrantTransforms(pc),a2
		lea	BSph_QuadrantIDs(a6),a4
		moveq	#3,d7
.quadrant:
		moveq	#0,d0
		move.b	(a4)+,d0
		moveq	#0,d1
		move.b	(a0,d0.w),d1
		add.w	d1,BSph_RingsLeft(a6)
		lea	$80(a0),a1
		move.b	(a1,d0.w),d1
		add.w	d1,BSph_Difficulty(a6)
		lsl.w	#8,d0
		lea	$100(a0),a1
		adda.w	d0,a1
		move.w	(a2)+,d3	; source column step
		move.w	(a2)+,d4	; first source cell
		move.w	(a2)+,d5	; source row step
		move.w	(a2)+,d0	; destination cell
		lea	BSph_Board(a6),a3
		adda.w	d0,a3
		moveq	#15,d6
.row:
		move.w	d4,d2
		moveq	#15,d1
.cell:
		move.b	(a1,d2.w),d0
		move.b	d0,(a3)+
		cmpi.b	#2,d0
		bne.s	.next
		addq.w	#1,BSph_BlueLeft(a6)
.next:
		add.w	d3,d2
		dbf	d1,.cell
		lea	$10(a3),a3
		add.w	d5,d4
		dbf	d6,.row
		dbf	d7,.quadrant
		rts

; d0.l modulo d1.w, without overflowing DIVU's 16-bit quotient.
; First divide the high word, then the low word plus that remainder.
BlueSpheres_LevelRemainder:
		move.l	d0,d2
		clr.w	d0
		swap	d0
		divu.w	d1,d0
		move.w	d2,d0
		divu.w	d1,d0
		swap	d0
		andi.l	#$FFFF,d0
		rts

BlueSpheres_QuadrantTransforms:
		dc.w 1,0,$10,0
		dc.w -1,$F,$10,$10
		dc.w 1,$F0,-$10,$200
		dc.w -1,$FF,-$10,$210

BlueSpheres_LayoutIndex:
		dc.l	BlueSpheres_Layout1
		dc.l	BlueSpheres_Layout2
		dc.l	BlueSpheres_Layout3
		dc.l	BlueSpheres_Layout4
		dc.l	BlueSpheres_Layout5
		dc.l	BlueSpheres_Layout6
		dc.l	BlueSpheres_Layout7
		dc.l	BlueSpheres_Super1
		dc.l	BlueSpheres_Super2
		dc.l	BlueSpheres_Super3
		dc.l	BlueSpheres_Super4
		dc.l	BlueSpheres_Super5
		dc.l	BlueSpheres_Super6
		dc.l	BlueSpheres_Super7
BlueSpheres_LayoutIndex_End:

BlueSpheres_ConvertLoop:
		lea	BSph_Board(a6),a2
		move.l	a1,d5
		sub.l	a2,d5						; position index = position address - start address
		bsr.w	BSph_Find_Red_Sphere_Loop				; returns ring queue end in a5
		moveq	#0,d6
		move.l	a5,d1						; ring queue end (from BSph_Find_Red_Sphere_Loop)
		lea	BSph_RingQueue(a6),a4		; ring queue start
		sub.l	a4,d1						; remaining entries count = end - start
		beq.w	BSph_locret_9F42					; if empty queue, return 0

; For each ring in the queue, find its blue sphere neighbors, then
; turn those blue spheres into rings, and add those positions
; to the queue
BSph_Blue_To_Ring_Next_Ring_B:
		move.w	(a4)+,d5					; read ring from queue
		lea	(BSph_SStage_8_Directions).l,a3			; load directions table
		move.w	#8-1,d0

BSph_Blue_To_Ring_Next_Direction_B:						; Loop[neighbors of ring]
		move.w	(a3)+,d2					; 	get next direction
		add.w	d5,d2						; 	neighbor = ring + direction
		andi.w	#$3FF,d2					; 	truncate to map size
		cmpi.b	#2,(a2,d2.w)					; 	If the neighbor is Blue
		bne.w	BSph_Blue_To_Ring_Continue_B
		bsr.w	BlueSpheres_Decrement
		move.b	#4,(a2,d2.w)					;		Change to ring
		move.w	d2,(a5)+					; 		Add to queue
		addq.w	#2,d1						; 		increment remaining entries count

BSph_Blue_To_Ring_Continue_B:
		dbf	d0,BSph_Blue_To_Ring_Next_Direction_B		; Loop[neighbors of ring]:end
		subq.w	#2,d1						; decrement remaining entries count
		bne.w	BSph_Blue_To_Ring_Next_Ring_B			; If more rings in queue, get next ring
		move.l	a5,d1						; reset queue end
		lea	BSph_RingQueue(a6),a4		; reset queue start
		sub.l	a4,d1						; reset remaining entries count
		beq.w	BSph_locret_9F42					; if empty queue (how?), return 0

; For each ring in the queue, find its red sphere neighbors, then
; turn those red spheres into rings
BSph_Blue_To_Ring_Next_Ring_R:
		move.w	(a4)+,d5					; read ring from queue
		lea	(BSph_SStage_8_Directions).l,a3			; load directions table
		move.w	#8-1,d0

BSph_Blue_To_Ring_Next_Direction_R:						; Loop[neighbors of ring]
		move.w	(a3)+,d2					; 	get next direction
		add.w	d5,d2						; 	neighbor = ring + direction
		andi.w	#$3FF,d2					; 	truncate to map size
		cmpi.b	#1,(a2,d2.w)					; 	If the current neighbor is Red
		bne.w	BSph_Blue_To_Ring_Continue_R
		move.b	#4,(a2,d2.w)					; 		Change to ring

BSph_Blue_To_Ring_Continue_R:
		dbf	d0,BSph_Blue_To_Ring_Next_Direction_R		; Loop[neighbors or ring]:end
		subq.w	#2,d1						; decrement remaining entries count
		bne.w	BSph_Blue_To_Ring_Next_Ring_R
		moveq	#1,d1						; Return 1

BSph_locret_9F42:
		rts
; End of function BlueSpheres_ConvertLoop


; =============== S U B R O U T I N E =======================================

; Arguments
;	d5: Index in Map Of Touched Sphere
;	a2: Address of the Special Stage Map
; Mutates
;	d0-d4/d6/a3-a5
; Returns:
;	a5: 1 past the end of ring queue
;
; First checks if the touched sphere has any blue sphere neighbors,
; while also turning any touched neighbors into red spheres.
; If there are none, return early
;
; Next check if the contiguous vertical and horizontal span
; of spheres and rings starting from the touched sphere is
; at least 3 spheres long each.
; Otherwise, return early
;
; Then use a depth first search traversal algorithm to walk
; a path of red spheres to find valid loops. For each loop
; try to find an enclosed blue sphere. If one is found,
; turn it into a ring, and add its index to the ring queue
; and increment the queue pointer.
BSph_Find_Red_Sphere_Loop:
		lea	BSph_RingQueue(a6),a5		; Load special stage map pointer
		lea	(BSph_SStage_8_Directions).l,a3			; Load directions pointer
		moveq	#0,d2						; Blue sphere counter
		move.w	#8-1,d0

BSph_Red_Loop_Check_Neighbors:						; Loop[neighbors of touched]
		move.w	(a3)+,d1					; 	get next direction
		add.w	d5,d1						; 	neighbor = touched + direction
		andi.w	#$3FF,d1					; 	truncate to map size
		cmpi.b	#$A,(a2,d1.w)					; 	If neighbor is $A (TOUCHED)
		bne.w	BSph_loc_9F6A
		move.b	#1,(a2,d1.w)					;		change to RedSphere

BSph_loc_9F6A:
		cmpi.b	#2,(a2,d1.w)					; 	If neighbor is Blue
		bne.w	BSph_loc_9F74
		addq.w	#1,d2						;		increment count

BSph_loc_9F74:
		dbf	d0,BSph_Red_Loop_Check_Neighbors			; Loop[neighbors of touched]:end
		tst.w	d2						; If there are no blue sphere neighbors
		beq.w	BSph_locret_A076					;	return
		moveq	#0,d2						; Horizontal span length
		move.w	d5,d1						; scanning index
		moveq	#$10-1,d3

BSph_Red_Loop_Count_Horizontal_Left:						; Loop[left until empty (max 16)]
		addq.w	#1,d2						;	increment horizontal span length
		addi.w	#-1,d1						;	move index left
		andi.w	#$3FF,d1
		tst.b	(a2,d1.w)					;	If index is empty (map[index] == 0)
		beq.w	BSph_loc_9F94					;		break
		dbf	d3,BSph_Red_Loop_Count_Horizontal_Left		; Loop[left until empty (max 16)]:end

BSph_loc_9F94:
		move.w	d5,d1						; scanning index
		moveq	#$10-1,d3

BSph_Red_Loop_Count_Horizontal_Right:					; Loop[right until empty (max 16)]
		addq.w	#1,d2						;	increment horizontal span length
		addi.w	#1,d1						;	move index right
		andi.w	#$3FF,d1
		tst.b	(a2,d1.w)					;	If index is empty (map[index] == 0)
		beq.w	BSph_loc_9FA8					;		break
		dbf	d3,BSph_Red_Loop_Count_Horizontal_Right		; Loop[right until empty (max 16)]:end

BSph_loc_9FA8:
		cmpi.w	#4,d2						; If horizontal span is less than 3 (< 4 because touched is double counted)
		blo.w	BSph_locret_A076					; 	then return
		moveq	#0,d2						; Vertical span length
		move.w	d5,d1						; scanning index
		moveq	#$10-1,d3

BSph_Red_Loop_Count_Vertically_Up:						; Loop[up until empty (max 16)]
		addq.w	#1,d2						;	increment vertical span length
		addi.w	#-$20,d1					;	move index up
		andi.w	#$3FF,d1
		tst.b	(a2,d1.w)					;	If index is empty (map[index] == 0)
		beq.w	BSph_loc_9FC6					;		break
		dbf	d3,BSph_Red_Loop_Count_Vertically_Up			; Loop[up until empty (max 16)]:end

BSph_loc_9FC6:
		move.w	d5,d1						; scanning index
		moveq	#$10-1,d3

BSph_Red_Loop_Count_Vertically_Down:						; Loop[down until empty (max 16)]
		addq.w	#1,d2						;	increment vertical span length
		addi.w	#$20,d1						;	move index up
		andi.w	#$3FF,d1
		tst.b	(a2,d1.w)					;	If index is empty (map[index] == 0)
		beq.w	BSph_loc_9FDA					;		break
		dbf	d3,BSph_Red_Loop_Count_Vertically_Down		; Loop[down until empty (max 16)]:end

BSph_loc_9FDA:
		cmpi.w	#4,d2						; If vertical span is less than 3 (< 4 because touched is double counted)
		blo.w	BSph_locret_A076					; 	then return
		lea	BSph_LoopStack(a6),a4
		lea	(BSph_SStage_4_Directions).l,a3			; Load Directions Pointer
		moveq	#0,d6						; Walk Stack Size
		moveq	#0,d3						; Direction Index Lower Bound
		moveq	#6,d4						; Direction Index
		add.w	d3,d4
		move.w	d5,d0						; Current Walk Position

BSph_Red_Loop_Find_Next:
		move.w	(a3,d4.w),d1					; Next Direction = directions[direction index]
		add.w	d0,d1						; Next Candidate = current position + next direction
		andi.w	#$3FF,d1					; truncate to map size
		move.b	(a2,d1.w),d2					; load map entry at candidate position
		cmpi.b	#$8A,d2						; If candidate sphere is $8A (Processed + Touched)
		beq.w	BSph_Red_Loop_Processes_Loop				; 	Loop found. Process Loop
		cmpi.b	#1,d2						; If candidate is not a Red Sphere
		bne.w	BSph_Red_Loop_Decrement				; 	Decrement direction Index
		cmpi.w	#2,d6						; If walk stack size < 2
		blo.w	BSph_Red_Loop_Push_Stack				; 	Push current state to walk stack
		move.w	d1,d2
		sub.w	-6(a4),d2					; Difference between candidate position and position at walk_stack[-2]
		cmpi.w	#-1,d2						; If the difference is one square away in any direction
		beq.w	BSph_Red_Loop_Decrement				;	Candidate is not part of the loop. Decrement direction Index
		cmpi.w	#1,d2						; Else Push current state to walk stack
		beq.w	BSph_Red_Loop_Decrement
		cmpi.w	#$20,d2						; [S-1] -> [Current]
		beq.w	BSph_Red_Loop_Decrement				;   ^          V
		cmpi.w	#-$20,d2					; [S-2]	   [Candidate]
		beq.w	BSph_Red_Loop_Decrement

BSph_Red_Loop_Push_Stack:
		ori.b	#$80,(a2,d0.w)					; Mark current position as being processed
		move.b	d3,(a4)+					; Push direction index to walk stack
		move.b	d4,(a4)+					; Push direction index lower bound to walk stack
		move.w	d0,(a4)+					; Push current position to walk stack
		addq.w	#1,d6						; Increment walk stack size

		; For subsequent steps of a walk, you don't want the next position to consider making a complete
		; 180 degree turn. The following code is used to limit the new position's range of movement directions.
		; It's done by defining the lower bound index as one less than the current direction (looping to index 3 if -1),
		; 	and by defining the upper bound index as two more than the new lower bound,
		;
		; As an example, given that the 4-way direction table is [L, U, R, D, L, U],
		; let's say the direction from current to candidate is Right (index 2).
		; Then the new lower bound index would be 1, and the new upper bound would be 3
		; which is the range [U, R, D], which excludes going LEFT i.e. turning 180 degrees
		;
		; These offsets are multiplied by 2 as each direction is 2 bytes long
		move.w	d4,d3
		subq.w	#2,d3
		andi.w	#6,d3						; lower_bound = (index - 2) & 6
		move.w	#4,d4
		add.w	d3,d4						; index = 4 + lower_bound
		move.w	d1,d0						; current position = candidate position
		bra.w	BSph_Red_Loop_Find_Next
; ---------------------------------------------------------------------------

BSph_Red_Loop_Decrement:
		subq.w	#2,d4						; Decrement direction index
		cmp.w	d3,d4						; If index >= lower bound,
		bge.w	BSph_Red_Loop_Find_Next				; 	check next candidate
									; Else this position is done, pop the stack to get previous

BSph_Red_Loop_Pop_Stack:
		tst.w	d6
		beq.w	BSph_locret_A076
		moveq	#0,d3
		moveq	#0,d4
		move.w	-(a4),d0					; Pop current position from walk stack
		move.b	-(a4),d4					; Pop direction index from walk stack
		move.b	-(a4),d3					; Pop direction index lower bound from walk stack
		subq.w	#1,d6						; Decrement walk stack size
		bcs.w	BSph_locret_A076					; If walk stack was empty,
									; 	No more loops to find. Return
		andi.b	#$7F,(a2,d0.w)					; Unmark current position as being processed
		subq.w	#2,d4						; Decrement direction index
		cmp.w	d3,d4						; If index >= lower bound,
		bge.w	BSph_Red_Loop_Find_Next				; 	check next candidate
		bra.w	BSph_Red_Loop_Pop_Stack				; Else this position is done, pop the stack to get previous
; ---------------------------------------------------------------------------

BSph_locret_A076:
		rts
; ---------------------------------------------------------------------------

; Once a loop has been detected, this code finds which direction
; is "inside" the loop, and checks if there is a blue sphere
; which would then be turned into a ring, and whose position
; is added to the ring queue.

; To find the "inside" direction, rewalk the red sphere path
; keeping track of the direction of each step.
; Once you find a direction that is different from the initial direction,
; then apply that directional offset to either the touched
; sphere, or the first step of the walk, depending on if the
; touched sphere is at a corner.

;	[R] [R] [R]	[T]<[R] [R]
;	 		 V
;	[T]>[B] [R]	[R]>[B] [R]
;	 V		 V
;	[R] [B] [R]	[R] [B] [R]
;	 V		 V
;	[R]>[R] [R]	[R]>[R] [R]

BSph_Red_Loop_Processes_Loop:
		cmpi.w	#3,d6
		blo.w	BSph_Red_Loop_Decrement
		movem.l	d0/d3-d4/d6/a4,-(sp)
		sub.w	d5,d0						; Direction (start -> last walk)
		move.w	d0,d4
		neg.w	d4						; Final Direction of loop (last walk -> start)
		lea	BSph_LoopStack+6(a6),a4	; &WalkPath[1].position
		move.w	(a4),d2						; Second Position of Path
		sub.w	d5,d2						; Initial direction
		move.w	d5,d3						; Walk position head (starts at touched)
		subq.w	#1,d6				; bounded number of remaining path entries

BSph_Red_Loop_Walk_Forward:
		tst.w	d6
		ble.w	BSph_Red_Loop_Return_To_DFS
		subq.w	#1,d6
		move.w	(a4)+,d0					; Next step of walk (starts at second)
		addq.w	#2,a4
		sub.w	d3,d0						; Direction from walk position to next step
		cmp.w	d2,d0						; If next direction != initial direction
		bne.w	BSph_Red_Loop_Direction_Changed			; 	break
		add.w	d0,d3						; Otherwise move walk position forward
		bra.w	BSph_Red_Loop_Walk_Forward
; ---------------------------------------------------------------------------

BSph_Red_Loop_Direction_Changed:
									; Corner Check
		cmp.w	d4,d0						; If new direction != final direction
		beq.w	BSph_Red_Loop_Blue_Check
		cmp.w	d4,d2						; and initial direction != final direction
		beq.w	BSph_Red_Loop_Blue_Check
		add.w	d2,d0						; add initial direction to new direction

BSph_Red_Loop_Blue_Check:
		add.w	d5,d0						; Sphere to check (touched position + new direction)
		andi.w	#$3FF,d0
		cmpi.b	#2,(a2,d0.w)					; If checked sphere is Blue
		beq.w	BSph_Red_Loop_Blue_To_Ring				;	Turn into ring
		bra.w	BSph_Red_Loop_Return_To_DFS
; ---------------------------------------------------------------------------

BSph_Red_Loop_Blue_To_Ring:
		bsr.w	BlueSpheres_Decrement
		move.b	#4,(a2,d0.w)					; Turn blue sphere into a ring
		move.w	d0,(a5)+					; and add ring position to ring queue

BSph_Red_Loop_Return_To_DFS:
		movem.l	(sp)+,d0/d3-d4/d6/a4
		bra.w	BSph_Red_Loop_Decrement
; End of function BSph_Find_Red_Sphere_Loop

; ---------------------------------------------------------------------------
; Original standalone Blue Sphere 12-digit password format.
; S3&K 5ce792968973: loc_4D36A, sub_4D488, sub_4D5A0,
; loc_4D240/loc_4D268. No scene, object or campaign state dependency.
;
; Encode: d0.l zero-based level, d1.b nonzero progress flag.
; Returns d0.w:d1.l = unsigned 48-bit decimal-code value, clobbers d2-d4.
BlueSpheres_EncodeCode:
		move.l	d0,d3
		andi.l	#$7FFFFFF,d3
		moveq	#0,d2
		tst.b	d1
		beq.s	.checksum
		moveq	#1,d2
.checksum:
		move.l	d3,d1
		tst.b	d2
		beq.s	.hash
		addi.l	#$7654321,d1
.hash:
		andi.l	#$7FFFFFF,d1
		bsr.w	BlueSpheres_CodeChecksum
		moveq	#0,d0
		move.w	d4,d0
		andi.w	#$3F,d0
		tst.b	d2
		beq.s	.scramble
		ori.w	#$40,d0
.scramble:
		eori.w	#$55,d0
		move.l	d3,d1
		addi.l	#$1234567,d1
		andi.l	#$7FFFFFF,d1
		swap	d1
		lsl.w	#5,d4
		andi.w	#$F800,d4
		or.w	d4,d1
		swap	d1
		ror.l	#6,d1
		eori.l	#$AAAAAAAA,d1
		rts

; Decode d0.w:d1.l. Returns d0.l level or -1 on bad checksum,
; d1.l = 0 (normal) or 1 (progress mode). Clobbers d2-d4.
BlueSpheres_DecodeCode:
		eori.w	#$55,d0
		move.w	d0,d2
		andi.w	#$3F,d0
		eori.l	#$AAAAAAAA,d1
		rol.l	#6,d1
		swap	d1
		move.w	d1,d3
		andi.w	#$F800,d3
		lsr.w	#5,d3
		or.w	d0,d3
		andi.w	#$7FF,d3
		swap	d1
		subi.l	#$1234567,d1
		andi.w	#$40,d2
		beq.s	.hash
		addi.l	#$7654321,d1
.hash:
		andi.l	#$7FFFFFF,d1
		bsr.s	BlueSpheres_CodeChecksum
		andi.w	#$7FF,d4
		cmp.w	d4,d3
		bne.s	.invalid
		move.l	d1,d0
		moveq	#0,d1
		tst.w	d2
		beq.s	.return
		subi.l	#$7654321,d0
		andi.l	#$7FFFFFF,d0
		moveq	#1,d1
.return:
		rts
.invalid:
		moveq	#-1,d0
		moveq	#0,d1
		rts

; d1.l = adjusted level. Return original two-word checksum in d4.w.
BlueSpheres_CodeChecksum:
		move.l	d1,d4
		swap	d4
		lsr.w	#1,d4
		bcc.s	.low
		eori.w	#$8810,d4
.low:
		eor.w	d1,d4
		lsr.w	#1,d4
		bcc.s	.return
		eori.w	#$8810,d4
.return:
		rts

; d0.w:d1.l = code; a0 = 12 output digit bytes (not ASCII).
; Leading zeroes preserved. Clobbers d0-d4/d6/a0/a2.
BlueSpheres_CodeToDigits:
		lea	BlueSpheres_CodePowers(pc),a2
		moveq	#11,d6
.digit:
		moveq	#0,d4
		move.w	(a2)+,d2
		move.l	(a2)+,d3
.subtract:
		sub.l	d3,d1
		subx.w	d2,d0
		bcs.s	.restore
		addq.b	#1,d4
		bra.s	.subtract
.restore:
		add.l	d3,d1
		addx.w	d2,d0
		move.b	d4,(a0)+
		dbf	d6,.digit
		rts

; a0 = 12 input digit bytes; d0.w:d1.l = code, d0.l=-1 on invalid digit.
; Clobbers d2-d4/d6/a0/a2. A valid 12-digit value fits in 48 bits.
BlueSpheres_DigitsToCode:
		moveq	#0,d0
		moveq	#0,d1
		lea	BlueSpheres_CodePowers(pc),a2
		moveq	#11,d6
.digit:
		moveq	#0,d4
		move.b	(a0)+,d4
		cmpi.b	#9,d4
		bhi.s	.invalid
		move.w	(a2)+,d2
		move.l	(a2)+,d3
		subq.w	#1,d4
		bmi.s	.next
.add:
		add.l	d3,d1
		addx.w	d2,d0
		dbf	d4,.add
.next:
		dbf	d6,.digit
		rts
.invalid:
		moveq	#-1,d0
		rts

BlueSpheres_CodePowers:
		dc.w $17
		dc.l $4876E800
		dc.w 2
		dc.l $540BE400
		dc.w 0
		dc.l 1000000000
		dc.w 0
		dc.l 100000000
		dc.w 0
		dc.l 10000000
		dc.w 0
		dc.l 1000000
		dc.w 0
		dc.l 100000
		dc.w 0
		dc.l 10000
		dc.w 0
		dc.l 1000
		dc.w 0
		dc.l 100
		dc.w 0
		dc.l 10
		dc.w 0
		dc.l 1

; ---------------------------------------------------------------------------
BSph_SStage_8_Directions:
		dc.w   -$21
		dc.w   -$20
		dc.w   -$1F
		dc.w     -1
		dc.w      1
		dc.w    $1F
		dc.w    $20
		dc.w    $21
BSph_SStage_4_Directions:
		dc.w     -1
		dc.w   -$20
		dc.w      1
		dc.w    $20
		dc.w     -1
		dc.w   -$20
		even
BlueSpheres_Layout1:	binclude "Bonus & Special Stages/Blue Spheres/1.bin"
		even
BlueSpheres_Layout2:	binclude "Bonus & Special Stages/Blue Spheres/2.bin"
		even
BlueSpheres_Layout3:	binclude "Bonus & Special Stages/Blue Spheres/3.bin"
		even
BlueSpheres_Layout4:	binclude "Bonus & Special Stages/Blue Spheres/4.bin"
		even
BlueSpheres_Layout5:	binclude "Bonus & Special Stages/Blue Spheres/5.bin"
		even
BlueSpheres_Layout6:	binclude "Bonus & Special Stages/Blue Spheres/6.bin"
		even
BlueSpheres_Layout7:	binclude "Bonus & Special Stages/Blue Spheres/7.bin"
		even
BlueSpheres_Super1:	binclude "Bonus & Special Stages/Blue Spheres/Super 1.bin"
		even
BlueSpheres_Super2:	binclude "Bonus & Special Stages/Blue Spheres/Super 2.bin"
		even
BlueSpheres_Super3:	binclude "Bonus & Special Stages/Blue Spheres/Super 3.bin"
		even
BlueSpheres_Super4:	binclude "Bonus & Special Stages/Blue Spheres/Super 4.bin"
		even
BlueSpheres_Super5:	binclude "Bonus & Special Stages/Blue Spheres/Super 5.bin"
		even
BlueSpheres_Super6:	binclude "Bonus & Special Stages/Blue Spheres/Super 6.bin"
		even
BlueSpheres_Super7:	binclude "Bonus & Special Stages/Blue Spheres/Super 7.bin"
		even
BlueSpheres_Quadrants:	binclude "Bonus & Special Stages/Blue Spheres/Quadrants.bin"
		even
