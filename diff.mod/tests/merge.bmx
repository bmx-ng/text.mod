SuperStrict
Framework Text.Diff
Import BRL.StandardIO

Function Check(ok:Int, message:String)
	If Not ok Then Throw message
End Function

Function Candidate:String(base:String, a:String, b:String, conflicts:Int, preferRight:Int = False)
	Local diff:TThreeWayDiff = DiffThreeWay(base, a, b)
	Check(conflicts < 0 Or diff.conflicts = conflicts, "Conflict count for " + base + " / " + a + " / " + b + " got " + diff.conflicts)
	Local left:String[] = DiffSplitLines(a), right:String[] = DiffSplitLines(b), lines:String[]
	Local x:Int, y:Int, z:Int
	For Local r:SMergeRegion = EachIn diff.regions
		Check(r.leftStart = x And r.rightStart = y And r.baseStart = z, "Continuous ranges")
		x :+ r.leftCount
		y :+ r.rightCount
		z :+ r.baseCount
		If r.kind = EMergeKind.RightOnly Or (r.kind = EMergeKind.Conflict And preferRight) Then
			lines :+ right[r.rightStart..y]
		Else
			lines :+ left[r.leftStart..x]
		End If
	Next
	Check(x = left.Length And y = right.Length And z = DiffSplitLines(base).Length, "Complete coverage")
	Return "~n".Join(lines)
End Function

Check(Candidate("a~nb", "A~nb", "a~nB",0) = "A~nB", "Adjacent replacements")
Check(Candidate("a~nb~nc","A~nB~nc","a~nB~nC",0) = "A~nB~nC","Shared middle change")
Check(Candidate("a~nb","a~nx~nb","a~nB",0) = "a~nx~nB","Insertion and replacement")
Check(Candidate("a~nb","a~nb~n","a~nB",0) = "a~nB~n","Final newline")
Check(Candidate("a~nb","a~nx~nb","a~ny~nb",1) = "a~nx~nb","Same gap conflict")
Check(Candidate("a~nb","a~nx~nb","a~nx~nb",0) = "a~nx~nb","Identical insertion")
Check(Candidate("a~nb~nc","a~nc","a~nB~nc",1,True) = "a~nB~nc","Delete versus edit")
Check(Candidate("a~nb~nc~nd","a~nd","a~nb~nx~nc~nd",1) = "a~nd","Interior insertion")
Check(Candidate("","x","y",1,True) = "y","Empty ancestor")
Check(Candidate("abc","","",0) = "","Both delete")
Check(Candidate("","","",0) = "","All empty")
' Enumerate short documents with repeated lines. Swapping sides should
' swap the conflict preference, with no change to shared output.
Function Sample:String(code:Int)
	Local lines:String[]
	While code > 1
		lines :+ [String(code & 1)]
		code :Shr 1
	Wend
	Return "~n".Join(lines)
End Function

For Local i:Int = 1 Until 16
	For Local j:Int = 1 Until 16
		Local base:String = Sample(i), a:String = Sample(j)
		Check(Candidate(base, base, a,0) = a, "Unchanged left")
		Check(Candidate(base, a, base,0) = a, "Unchanged right")
		Check(Candidate(base, a, a,0) = a, "Shared edit")
		For Local k:Int = 1 Until 16
			Local b:String = Sample(k)
			Check(Candidate(base,a,b,-1) = Candidate(base,b,a,-1,True), "Symmetry")
		Next
	Next
Next
Print "Three-way range checks passed"
