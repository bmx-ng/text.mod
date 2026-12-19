SuperStrict
Framework Text.Diff
Import BRL.StandardIO

Local diff:TLineDiff = DiffText("one~ntwo~nthree", "one~nTWO~nthree~nfour")
For Local block:SDiffChange = EachIn diff.changes
	Print "At row " + (block.row + 1) + " replace " + block.beforeCount + " lines with " + block.afterCount
Next
