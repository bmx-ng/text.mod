SuperStrict
Framework Text.Diff
Import BRL.StandardIO
Import Text.Unibreak

Function Check(condition:Int, description:String)
	If Not condition Then Throw description
End Function

' All pairs of binary sequences up to five lines, including repeated lines.
Function Sequence:String[](id:Int)
	Local result:String[]
	While id > 1
		result :+ [String(id & 1)]
		id :Shr 1
	Wend
	Return result
End Function

For Local x:Int = 1 Until 64
	For Local y:Int = 1 Until 64
		Local a:String[] = Sequence(x), b:String[] = Sequence(y)
		Local diff:TLineDiff = DiffLines(a, b)
		Local lengths:Int[6,6]
		For Local p:Int = 1 To a.Length
			For Local q:Int = 1 To b.Length
				If a[p-1] = b[q-1] Then
					lengths[p,q] = lengths[p-1,q-1] + 1
				Else
					lengths[p,q] = Max(lengths[p-1,q], lengths[p,q-1])
				End If
			Next
		Next
		Local i:Int, j:Int, matches:Int, group:Int = -1, changed:Int
		For Local k:Int = 0 Until diff.rows.Length
			Local row:SDiffLine = diff.rows[k]
			If row.kind = EDiffKind.Equal Then
				Check(row.change = -1 And a[i] = b[j], "Common line")
				matches :+ 1
				changed = False
			Else
				If Not changed Then
					group :+ 1
					Check(diff.changes[group].row = k And diff.changes[group].before = i And diff.changes[group].after = j, "Block start")
				End If
				changed = True
				Check(row.change = group And k < diff.changes[group].row + diff.changes[group].count, "Group")
			End If
			If row.before >= 0 Then
				Check(row.before = i, "Original order")
				i :+ 1
			End If
			If row.after >= 0 Then
				Check(row.after = j, "New order")
				j :+ 1
			End If
		Next
		Check(i = a.Length And j = b.Length And group+1 = diff.changes.Length, "Coverage")
		Check(matches = lengths[i,j], "Longest common subsequence")
	Next
Next
Check(DiffText("a~r~nb~r", "a~nb~n").changes.Length = 0, "Line endings")
Check(DiffText("a~n", "a").removals = 1, "Final newline")
Check(DiffText("π" + Chr(0) + "一", "π" + Chr(0) + "二").modifications = 1, "Unicode and NUL")
Local styled:TLineDiff = DiffLines(["a","b"], ["a","b"], Function:Int(i:Int,j:Int)
	Return False
End Function)
Check(styled.changes.Length = 1 And styled.changes[0].beforeCount = 2 And styled.changes[0].afterCount = 2, "Style grouping")
Function CharacterDiff:SDiffSpan[](a:String, b:String)
	Return DiffSpans(a,b,UnibreakGraphemeBreaks(a),UnibreakGraphemeBreaks(b))
End Function

Local spans:SDiffSpan[] = CharacterDiff("cat and dog", "cut and dogs")
Check(spans.Length = 2 And spans[0].kind = EDiffKind.Modified And spans[0].before = 1 And spans[0].beforeLength = 1, "Replacement")
Check(spans[1].kind = EDiffKind.Added And spans[1].before = 11 And spans[1].after = 11 And spans[1].beforeLength = 0, "Insertion")
spans = CharacterDiff("~ta  b", "a b")
Check(spans.Length = 2 And spans[0].kind = EDiffKind.Removed And spans[0].afterLength = 0 And spans[1].beforeLength = 1, "Whitespace")
spans = CharacterDiff("xe" + Chr($301) + "y", "xe" + Chr($300) + "y")
Check(spans.Length = 1 And spans[0].before = 1 And spans[0].beforeLength = 2 And spans[0].afterLength = 2, "Combining marks")
spans = CharacterDiff("a👩‍💻b", "a👩‍🔬b")
Check(spans.Length = 1 And spans[0].before = 1 And spans[0].beforeLength = 5 And spans[0].afterLength = 5, "Emoji sequence")
spans = DiffSpans("red cats", "red cars", UnibreakWordBreaks("red cats"), UnibreakWordBreaks("red cars"))
Check(spans.Length = 1 And spans[0].after = 4 And spans[0].afterLength = 4, "Word replacement")
Check(CharacterDiff("", "abc").Length = 1 And CharacterDiff("", "").Length = 0, "Empty strings")
Check(DiffSplitLines("").Length=0 And DiffSplitLines("~r~n").Length=2, "Empty and terminated input")
Local invalidMap:Int
Try
	DiffSpans("a", "b", New Byte[2], New Byte[1])
Catch problem:String
	invalidMap=True
End Try
Check(invalidMap, "Reject a missing end offset in the boundary map")
Print "Text.Diff checks passed"
