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
bbdoc: Line comparisons using the Diff Template Library.
End Rem
Module Text.Diff

ModuleInfo "Version: 1.01"
ModuleInfo "License: BSD"
ModuleInfo "Copyright: dtl - 2015 Tatsuhiko Kubo <cubicdaiya@gmail.com>"

Import BRL.Blitz
Import "dtl/dtl/*.hpp"
Import "glue.cpp"

Enum EDiffKind
	Equal
	Added
	Removed
	Modified
End Enum

' Zero-based input line numbers. A gap on either side is -1.
Struct SDiffLine
	Field before:Int, after:Int
	Field kind:EDiffKind
	Field change:Int
End Struct

' A contiguous changed block. Empty spans identify insertion points.
Struct SDiffChange
	Field row:Int, count:Int
	Field before:Int, beforeCount:Int
	Field after:Int, afterCount:Int
End Struct

Type TLineDiff
	Field ReadOnly rows:SDiffLine[], changes:SDiffChange[]
	Field ReadOnly additions:Int, removals:Int, modifications:Int

	' sameStyle can distinguish equal text with different presentation.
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

	' Consume a line on the left (-1), both (0) or right (+1).
	Function EditScript:Int[](a:String[], b:String[])
		Return bmx_text_diff_lines(a, b)
	End Function
End Type

Function DiffLines:TLineDiff(before:String[], after:String[], sameStyle:Closure<Int(left:Int, right:Int)> = Null)
	Return New TLineDiff(before, after, sameStyle)
End Function

Function DiffText:TLineDiff(before:String, after:String)
	Return DiffLines(DiffSplitLines(before), DiffSplitLines(after))
End Function

Function DiffSplitLines:String[](value:String)
	If Not value Then Return Null
	Return value.Replace("~r~n", "~n").Replace("~r", "~n").Split("~n")
End Function

' UTF-16 offsets and lengths within the two strings. For an insertion
' or removal the empty side points to the corresponding caret position.
Struct SDiffSpan
	Field before:Int, beforeLength:Int
	Field after:Int, afterLength:Int
	Field kind:EDiffKind
End Struct

' Supply word, grapheme or custom token boundaries (one flag per UTF-16
' offset). The caller chooses the segmentation provider.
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
