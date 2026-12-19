Public

Enum EMergeKind
	Unchanged
	LeftOnly
	RightOnly
	Identical
	Conflict
End Enum

' Contiguous ranges in the three inputs. A zero count denotes a gap.
Struct SMergeRegion
	Field kind:EMergeKind
	Field baseStart:Int, baseCount:Int
	Field leftStart:Int, leftCount:Int
	Field rightStart:Int, rightCount:Int
End Struct

Type TThreeWayDiff
	Field ReadOnly regions:SMergeRegion[]
	Field ReadOnly conflicts:Int

	Method New(ancestor:String[], left:String[], right:String[], baseLeft:Closure<Int(i:Int,j:Int)> = Null, baseRight:Closure<Int(i:Int,j:Int)> = Null, leftRight:Closure<Int(i:Int,j:Int)> = Null)
		Local a:SDiffChange[] = MergeEdits(DiffLines(ancestor, left, baseLeft))
		Local b:SDiffChange[] = MergeEdits(DiffLines(ancestor, right, baseRight))
		Local output:SMergeRegion[] = New SMergeRegion[2*(a.Length+b.Length)+1]
		Local n:Int, i:Int, j:Int, pos:Int, x:Int, y:Int
		While i < a.Length Or j < b.Length Or pos < ancestor.Length
			Local start:Int = ancestor.Length
			If i < a.Length Then start = Min(start, a[i].before)
			If j < b.Length Then start = Min(start, b[j].before)
			Local finish:Int = start, di:Int, dj:Int, oldI:Int = i, oldJ:Int = j
			Local region:SMergeRegion
			If start > pos Then
				region.kind = EMergeKind.Unchanged
			Else
				' Insertions at the same gap compete. An insertion on the edge
				' of a replacement stays independent of the replacement.
				Local gap:Int = (i < a.Length And a[i].before = start And Not a[i].beforeCount) Or (j < b.Length And b[j].before = start And Not b[j].beforeCount)
				Repeat
					Local prevI:Int = i, prevJ:Int = j
					If i < a.Length And (a[i].before < finish Or (a[i].before = start And (Not gap Or Not a[i].beforeCount))) Then
						finish = Max(finish, a[i].before + a[i].beforeCount)
						di :+ a[i].afterCount - a[i].beforeCount
						i :+ 1
					End If
					If j < b.Length And (b[j].before < finish Or (b[j].before = start And (Not gap Or Not b[j].beforeCount))) Then
						finish = Max(finish, b[j].before + b[j].beforeCount)
						dj :+ b[j].afterCount - b[j].beforeCount
						j :+ 1
					End If
					If i = prevI And j = prevJ Then Exit
				Forever
				If i = oldI Then
					region.kind = EMergeKind.RightOnly
				Else If j = oldJ Then
					region.kind = EMergeKind.LeftOnly
				Else
					region.kind = EMergeKind.Conflict
					If di = dj Then
						Local same:Int = True
						For Local k:Int = 0 Until finish-pos+di
							If left[x+k] <> right[y+k] Or (leftRight And Not leftRight(x+k,y+k)) Then
								same = False
								Exit
							End If
						Next
						If same Then region.kind = EMergeKind.Identical
					End If
					If region.kind = EMergeKind.Conflict Then conflicts :+ 1
				End If
			End If
			region.baseStart = pos
			region.baseCount = finish-pos
			region.leftStart = x
			region.leftCount = finish-pos+di
			region.rightStart = y
			region.rightCount = finish-pos+dj
			output[n] = region
			n :+ 1
			x :+ region.leftCount
			y :+ region.rightCount
			pos = finish
		Wend
		regions = output[..n]
	End Method
End Type

Function DiffThreeWay:TThreeWayDiff(ancestor:String, left:String, right:String)
	Return New TThreeWayDiff(DiffSplitLines(ancestor), DiffSplitLines(left), DiffSplitLines(right))
End Function

Private
' Separate adjacent one-for-one substitutions. A shared change on one
' line should not make independent edits on its neighbours conflict.
Function MergeEdits:SDiffChange[](diff:TLineDiff)
	Local edits:SDiffChange[] = New SDiffChange[diff.rows.Length]
	Local n:Int
	For Local block:SDiffChange = EachIn diff.changes
		If block.beforeCount = block.afterCount And block.beforeCount > 1 Then
			For Local i:Int = 0 Until block.beforeCount
				edits[n].before = block.before+i
				edits[n].after = block.after+i
				edits[n].beforeCount = 1
				edits[n].afterCount = 1
				n :+ 1
			Next
		Else
			edits[n] = block
			n :+ 1
		End If
	Next
	Return edits[..n]
End Function
