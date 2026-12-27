' Copyright (c) 2026 Bruce A Henderson
' All rights reserved.
'
' Redistribution and use in source and binary forms, with or without
' modification, are permitted provided that the following conditions are met:
'     * Redistributions of source code must retain the above copyright
'       notice, this list of conditions and the following disclaimer.
'     * Redistributions in binary form must reproduce the above copyright
'       notice, this list of conditions and the following disclaimer in the
'       documentation and/or other materials provided with the distribution.
'     * Neither the name of the copyright holder nor the
'       names of its contributors may be used to endorse or promote products
'       derived from this software without specific prior written permission.
'
' THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDER ``AS IS'' AND ANY
' EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
' WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
' DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER BE LIABLE FOR ANY
' DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
' (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
' LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND
' ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
' (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
' SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
'
SuperStrict

Rem
bbdoc: Compare text by line or by caller-defined tokens using the Diff Template Library.
about: Use #DiffText for aligned lines, #DiffSpans for edits within a line and #DiffThreeWay to
classify changes against a common ancestor. Comparisons run synchronously.
End Rem
Module Text.Diff

ModuleInfo "Version: 1.01"
ModuleInfo "License: BSD"
ModuleInfo "Copyright: dtl - 2015 Tatsuhiko Kubo <cubicdaiya@gmail.com>"

Import BRL.Blitz
Import "dtl/dtl/*.hpp"
Import "glue.cpp"

Rem
bbdoc: Classification of an aligned row or a changed text span.
End Rem
Enum EDiffKind
	Rem
	bbdoc: Both inputs match, including any supplied metadata comparison.
	End Rem
	Equal
	Rem
	bbdoc: Only the revised input contributes text or a line.
	End Rem
	Added
	Rem
	bbdoc: Only the original input contributes text or a line.
	End Rem
	Removed
	Rem
	bbdoc: A replacement or a metadata difference between aligned lines.
	End Rem
	Modified
End Enum

Rem
bbdoc: One display row aligning the original and revised line arrays.
End Rem
Struct SDiffLine
	Rem
	bbdoc: Zero-based original and revised line indices. A missing side has index -1.
	End Rem
	Field before:Int, after:Int
	Rem
	bbdoc: Relationship between the aligned lines.
	End Rem
	Field kind:EDiffKind
	Rem
	bbdoc: Index into the comparison's changes array, or -1 for an equal row.
	End Rem
	Field change:Int
End Struct

Rem
bbdoc: A contiguous run of changed rows with the corresponding input ranges.
about: For a replacement, replace beforeCount original lines at before with afterCount revised
lines at after. A zero count denotes an insertion point, including at the end of an input.
End Rem
Struct SDiffChange
	Rem
	bbdoc: Zero-based first display row and number of rows in the block.
	End Rem
	Field row:Int, count:Int
	Rem
	bbdoc: Start index and line count in the original input.
	End Rem
	Field before:Int, beforeCount:Int
	Rem
	bbdoc: Start index and line count in the revised input.
	End Rem
	Field after:Int, afterCount:Int
End Struct

Rem
bbdoc: Aligned rows, change blocks and row counts for a two-way comparison.
about: Keep the input arrays to look up the text referenced by the result. Within an edit,
removals and additions are paired in order as modified rows.
End Rem
Type TLineDiff
	Rem
	bbdoc: Display rows in order and their contiguous change blocks.
	End Rem
	Field ReadOnly rows:SDiffLine[], changes:SDiffChange[]
	Rem
	bbdoc: Counts of added, removed and modified display rows. Each paired replacement counts as one modification.
	End Rem
	Field ReadOnly additions:Int, removals:Int, modifications:Int

	Rem
	bbdoc: Compares two line arrays and builds the display alignment.
	param: Original lines in document order.
	param: Revised lines in document order.
	param: Optional predicate called with original and revised indices of matching text. False marks the row modified.
	End Rem
	Method New(a:String[], b:String[], sameStyle:Closure<Int(left:Int, right:Int)> = Null)
		Local script:Int[] = EditScript(a, b)
		Local aligned:SDiffLine[] = New SDiffLine[script.Length]
		Local blocks:SDiffChange[] = New SDiffChange[(script.Length + 1) / 2]
		Local i:Int, j:Int, pos:Int, n:Int, groups:Int
		While pos < script.Length
			Local left:Int = i, right:Int = j, equal:Int
			If script[pos] = 0 Then
				equal = Not sameStyle Or sameStyle(i, j)
				i :+ 1
				j :+ 1
				pos :+ 1
			Else
				' DTL can interleave additions and removals in a replacement.
				While pos < script.Length And script[pos] <> 0
					If script[pos] < 0 Then i :+ 1 Else j :+ 1
					pos :+ 1
				Wend
			End If
			If Not equal And (Not n Or aligned[n-1].change = -1) Then
				blocks[groups].row = n
				blocks[groups].before = left
				blocks[groups].after = right
				groups :+ 1
			End If
			While left < i Or right < j
				Local item:SDiffLine
				item.before = -1
				item.after = -1
				item.change = -1
				If left < i Then
					item.before = left
					left :+ 1
				End If
				If right < j Then
					item.after = right
					right :+ 1
				End If
				If equal Then
					item.kind = EDiffKind.Equal
				Else
					item.change = groups - 1
					blocks[item.change].count :+ 1
					If item.before >= 0 Then blocks[item.change].beforeCount :+ 1
					If item.after >= 0 Then blocks[item.change].afterCount :+ 1
					If item.before < 0 Then
						item.kind = EDiffKind.Added
						additions :+ 1
					Else If item.after < 0 Then
						item.kind = EDiffKind.Removed
						removals :+ 1
					Else
						item.kind = EDiffKind.Modified
						modifications :+ 1
					End If
				End If
				aligned[n] = item
				n :+ 1
			Wend
		Wend
		rows = aligned[..n]
		changes = blocks[..groups]
	End Method

	Rem
	bbdoc: Computes the text-only edit script before pairing replacements.
	param: Original line array.
	param: Revised line array.
	returns: Operations in order. A value of -1 consumes an original line, 0 consumes both and 1 consumes a revised line.
	End Rem
	Function EditScript:Int[](a:String[], b:String[])
		Return bmx_text_diff_lines(a, b)
	End Function
End Type

Rem
bbdoc: Compares two arrays as supplied, preserving whitespace and empty entries.
param: Original lines.
param: Revised lines.
param: Optional predicate for equal text, receiving original and revised indices. False marks a metadata change without realigning lines.
returns: Aligned rows, change blocks and display counts.
End Rem
Function DiffLines:TLineDiff(before:String[], after:String[], sameStyle:Closure<Int(left:Int, right:Int)> = Null)
	Return New TLineDiff(before, after, sameStyle)
End Function

Rem
bbdoc: Compares documents by logical line, ignoring differences in line ending style.
param: Original document.
param: Revised document.
returns: A comparison indexed into the arrays produced by #DiffSplitLines.
about: A final line ending contributes an empty line, so adding or removing it is a change.
End Rem
Function DiffText:TLineDiff(before:String, after:String)
	Return DiffLines(DiffSplitLines(before), DiffSplitLines(after))
End Function

Rem
bbdoc: Splits text at CR, LF or CRLF for line comparisons.
param: Document to split.
returns: Lines without terminators, including an empty line after a final terminator. Empty input returns a zero-length array.
End Rem
Function DiffSplitLines:String[](value:String)
	If Not value Then Return Null
	Return value.Replace("~r~n", "~n").Replace("~r", "~n").Split("~n")
End Function

Rem
bbdoc: One contiguous intraline edit in zero-based UTF-16 coordinates.
about: A zero length marks the caret position on the empty side of an insertion or deletion.
End Rem
Struct SDiffSpan
	Rem
	bbdoc: Start offset and length in the original string.
	End Rem
	Field before:Int, beforeLength:Int
	Rem
	bbdoc: Start offset and length in the revised string.
	End Rem
	Field after:Int, afterLength:Int
	Rem
	bbdoc: Added for an insertion, Removed for a deletion or Modified for a replacement.
	End Rem
	Field kind:EDiffKind
End Struct

Rem
bbdoc: Finds changed spans between two strings using the supplied token boundaries.
param: Original string.
param: Revised string.
param: Boundary flags for the original string, one byte per UTF-16 offset including the end.
param: Boundary flags for the revised string, using the same segmentation rules.
returns: Changed ranges in input order, separated by unchanged tokens.
about: A nonzero flag starts a token. Both ends are implicit, but each array must have exactly its
string length plus one entries or a String exception is raised. Use grapheme boundaries for
character highlighting or word boundaries for larger units.
End Rem
Function DiffSpans:SDiffSpan[](before:String, after:String, beforeBreaks:Byte[], afterBreaks:Byte[])
	Local a:TDiffTokens = New TDiffTokens(before, beforeBreaks)
	Local b:TDiffTokens = New TDiffTokens(after, afterBreaks)
	Local script:Int[] = TLineDiff.EditScript(a.tokens, b.tokens)
	Local result:SDiffSpan[] = New SDiffSpan[(script.Length+1)/2]
	Local i:Int, j:Int, pos:Int, count:Int
	While pos < script.Length
		If Not script[pos] Then
			i :+ 1
			j :+ 1
			pos :+ 1
			Continue
		End If
		Local span:SDiffSpan
		span.before = a.offsets[i]
		span.after = b.offsets[j]
		While pos < script.Length And script[pos]
			If script[pos] < 0 Then i :+ 1 Else j :+ 1
			pos :+ 1
		Wend
		span.beforeLength = a.offsets[i] - span.before
		span.afterLength = b.offsets[j] - span.after
		If Not span.beforeLength Then
			span.kind = EDiffKind.Added
		Else If Not span.afterLength Then
			span.kind = EDiffKind.Removed
		Else
			span.kind = EDiffKind.Modified
		End If
		result[count] = span
		count :+ 1
	Wend
	Return result[..count]
End Function

Private
Type TDiffTokens
	Field tokens:String[], offsets:Int[]

	Method New(value:String, breaks:Byte[])
		If breaks.Length <> value.Length + 1 Then Throw "Expected one boundary flag per UTF-16 offset"
		Local n:Int
		For Local i:Int = 1 To value.Length
			If i = value.Length Or breaks[i] Then n :+ 1
		Next
		tokens = New String[n]
		offsets = New Int[n+1]
		Local k:Int
		For Local i:Int = 1 To value.Length
			If i < value.Length And Not breaks[i] Then Continue
			tokens[k] = value[offsets[k]..i]
			k :+ 1
			offsets[k] = i
		Next
	End Method
End Type

Extern "C"
	Function bmx_text_diff_lines:Int[](before:String[], after:String[])
End Extern

Include "merge.bmx"
