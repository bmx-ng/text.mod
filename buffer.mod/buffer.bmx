SuperStrict

Rem
bbdoc: Edit text by UTF-16 offset or logical line and keep independent snapshots.
about: Use #TTextBuffer for range edits and line lookups without rebuilding the entire document.
The module preserves line endings and requires no UI framework.
End Rem
Module Text.Buffer
ModuleInfo "Version: 0.01"
ModuleInfo "License: BSD-3-Clause"

Import BRL.StringBuilder

Private

' A leaf refers to an immutable source range. Branches cache totals for
' both children. Published nodes are never mutated, including during rotations.
Type TPiece
	Field lhs:TPiece, rhs:TPiece
	Field source:String, base:Int, stops:Int[]
	Field units:Int, breaks:Int, height:Int=1, pieces:Int=1
	Field startsLF:Int, endsCR:Int, hasCR:Int, hasPair:Int

	Function FromText:TPiece(value:String, first:Int, last:Int)
		If first=last Then Return Null
		If last-first>4096 Then
			Local mid:Int=first+(last-first)/2
			Return Branch(FromText(value,first,mid),FromText(value,mid,last))
		End If
		Local n:TPiece=New TPiece
		n.source=value
		n.base=first
		n.units=last-first
		n.startsLF=value[first]=10
		n.endsCR=value[last-1]=13
		For Local i:Int=first Until last
			If value[i]<>10 And value[i]<>13 Then Continue
			If value[i]=13 Then
				n.hasCR=True
				If i+1<last And value[i+1]=10 Then
					n.hasPair=True
					i:+1
				End If
			End If
			If n.breaks=n.stops.Length Then n.stops=n.stops[..Max(4,n.breaks*2)]
			n.stops[n.breaks]=i+1-first
			n.breaks:+1
		Next
		Return n
	End Function

	Function Branch:TPiece(a:TPiece,b:TPiece)
		Local n:TPiece=New TPiece
		n.lhs=a
		n.rhs=b
		n.units=a.units+b.units
		n.height=1+Max(a.height,b.height)
		n.pieces=a.pieces+b.pieces
		n.startsLF=a.startsLF
		n.endsCR=b.endsCR
		n.hasCR=a.hasCR Or b.hasCR
		n.hasPair=a.hasPair Or b.hasPair Or (a.endsCR And b.startsLF)
		n.breaks=a.breaks+b.breaks-(a.endsCR And b.startsLF)
		Return n
	End Function

	Function Balance:TPiece(a:TPiece,b:TPiece)
		If a.height>b.height+1 Then
			If a.lhs.height>=a.rhs.height Then Return Branch(a.lhs,Branch(a.rhs,b))
			Return Branch(Branch(a.lhs,a.rhs.lhs),Branch(a.rhs.rhs,b))
		Else If b.height>a.height+1 Then
			If b.rhs.height>=b.lhs.height Then Return Branch(Branch(a,b.lhs),b.rhs)
			Return Branch(Branch(a,b.lhs.lhs),Branch(b.lhs.rhs,b.rhs))
		End If
		Return Branch(a,b)
	End Function

	Function Join:TPiece(a:TPiece,b:TPiece)
		If Not a Then Return b
		If Not b Then Return a
		If a.height>b.height+1 Then Return Balance(a.lhs,Join(a.rhs,b))
		If b.height>a.height+1 Then Return Balance(Join(a,b.lhs),b.rhs)
		Return Branch(a,b)
	End Function

	Function Split(n:TPiece,pos:Int,a:TPiece Var,b:TPiece Var)
		If Not pos Then
			a=Null
			b=n
		Else If pos=n.units Then
			a=n
			b=Null
		Else If Not n.lhs Then
			a=FromText(n.source,n.base,n.base+pos)
			b=FromText(n.source,n.base+pos,n.base+n.units)
		Else If pos<n.lhs.units Then
			Split(n.lhs,pos,a,b)
			b=Join(b,n.rhs)
		Else
			Split(n.rhs,pos-n.lhs.units,a,b)
			a=Join(n.lhs,a)
		End If
	End Function

	' Bound the copying cost of typing while avoiding one leaf per key.
	Function AppendPiece:TPiece(a:TPiece,b:TPiece)
		If Not a Or Not b Or b.units>=256 Then Return Join(a,b)
		Local tail:TPiece=a
		While tail.rhs
			tail=tail.rhs
		Wend
		If tail.units+b.units>256 Then Return Join(a,b)
		Local prefix:TPiece, discard:TPiece
		Split(a,a.units-tail.units,prefix,discard)
		Local value:String=tail.source[tail.base..tail.base+tail.units]+b.source[b.base..b.base+b.units]
		Return Join(prefix,FromText(value,0,value.Length))
	End Function

	Method Collect(out:TStringBuilder,first:Int,last:Int)
		If Not lhs Then
			out.Append(source[base+first..base+last])
			Return
		End If
		If first<lhs.units Then lhs.Collect(out,first,Min(last,lhs.units))
		If last>lhs.units Then rhs.Collect(out,Max(0,first-lhs.units),last-lhs.units)
	End Method

	' At a seam the LF owns the combined break. Ignore the trailing
	' CR in the left subtree even when the requested offset lies between them.
	Method BreaksBefore:Int(pos:Int,followingLF:Int)
		If pos=units Then Return breaks-(endsCR And followingLF)
		If lhs Then
			If pos<=lhs.units Then Return lhs.BreaksBefore(pos,rhs.startsLF)
			Return lhs.breaks-(lhs.endsCR And rhs.startsLF)+rhs.BreaksBefore(pos-lhs.units,followingLF)
		End If
		Local lo:Int,hi:Int=breaks
		While lo<hi
			Local mid:Int=(lo+hi)/2
			If stops[mid]<=pos Then lo=mid+1 Else hi=mid
		Wend
		Return lo
	End Method

	Method AfterBreak:Int(number:Int)
		If Not lhs Then Return stops[number-1]
		Local leftCount:Int=lhs.breaks-(lhs.endsCR And rhs.startsLF)
		If number<=leftCount Then Return lhs.AfterBreak(number)
		Return lhs.units+rhs.AfterBreak(number-leftCount)
	End Method
End Type

Public

Rem
bbdoc: An editable document backed by a balanced tree of immutable text pieces.
about: Offsets and line numbers start at zero. Ranges include the first offset and exclude the
last. Invalid ranges, offsets and line indices raise a String exception. Use a separate snapshot
for each concurrent reader because even reads can update a buffer's caches.
End Rem
Type TTextBuffer
	Private
	Field root:TPiece
	Field flat:String
	Field cached:TPiece, before:Int

	Method CheckRange(first:Int,last:Int)
		If first<0 Or last<first Or last>Length() Then Throw "Text.Buffer: invalid range"
	End Method

	Public
	Rem
	bbdoc: Creates a buffer without converting line endings.
	param: Initial text, or an empty string for a new document.
	End Rem
	Method New(value:String="")
		root=TPiece.FromText(value,0,value.Length)
		flat=value
	End Method

	Rem
	bbdoc: Measures the document, including line endings.
	returns: Number of UTF-16 code units. This is also the offset for appending text.
	End Rem
	Method Length:Int()
		If root Then Return root.units
	End Method

	Rem
	bbdoc: Counts logical lines, treating CRLF as one break.
	returns: Number of breaks plus one. An empty buffer has one line and a final break adds an empty line.
	End Rem
	Method LineCount:Int()
		If root Then Return root.breaks+1
		Return 1
	End Method

	Rem
	bbdoc: Chooses a line ending for new text without modifying the buffer.
	returns: CRLF if present anywhere, otherwise CR if present, otherwise LF.
	End Rem
	Method PreferredNewline:String()
		If root And root.hasPair Then Return "~r~n"
		If root And root.hasCR Then Return "~r"
		Return "~n"
	End Method

	Rem
	bbdoc: Counts the pieces currently storing the text.
	returns: Number of leaves in the tree, or zero for an empty buffer.
	about: Use this for diagnostics. Edits can split or combine pieces without changing the line
	count.
	End Rem
	Method PieceCount:Int()
		If root Then Return root.pieces
	End Method

	Rem
	bbdoc: Reports the height of the piece tree for diagnostics.
	returns: Zero for empty text, one for a single piece, or the number of levels in the tree.
	End Rem
	Method Height:Int()
		If root Then Return root.height
	End Method

	Rem
	bbdoc: Takes an independently editable snapshot in constant time.
	param: True to retain the complete string if already cached. Pass False for long-lived undo entries.
	returns: A new buffer sharing the current immutable pieces.
	about: Edits to either buffer leave the other unchanged. Old snapshots keep their pieces and
	backing strings alive until released. Taking a snapshot does not materialise the text.
	End Rem
	Method Snapshot:TTextBuffer(keepCache:Int=True)
		Local copy:TTextBuffer=New TTextBuffer
		copy.root=root
		If keepCache Then copy.flat=flat
		Return copy
	End Method

	Rem
	bbdoc: Replaces a range while preserving the rest of the document.
	param: First UTF-16 offset to replace.
	param: Exclusive end offset, from @first through Length().
	param: Literal replacement text. An empty string removes the range.
	about: Equal offsets insert text. Invalid ranges and results larger than the maximum Int length
	raise a String exception before mutation.
	End Rem
	Method Replace(first:Int,last:Int,value:String)
		CheckRange(first,last)
		If first=last And Not value Then Return
		If value.Length>$7fffffff-(Length()-(last-first)) Then Throw "Text.Buffer: size overflow"
		Local a:TPiece,b:TPiece,discard:TPiece,rest:TPiece
		TPiece.Split(root,first,a,rest)
		TPiece.Split(rest,last-first,discard,b)
		root=TPiece.Join(TPiece.AppendPiece(a,TPiece.FromText(value,0,value.Length)),b)
		cached=Null
		flat=""
	End Method

	Rem
	bbdoc: Inserts text at a UTF-16 offset.
	param: Insertion offset from zero through Length().
	param: Text to insert, including any desired line endings.
	End Rem
	Method Insert(pos:Int,value:String)
		Replace(pos,pos,value)
	End Method

	Rem
	bbdoc: Removes a range of text.
	param: First UTF-16 offset to remove.
	param: Exclusive end offset, from @first through Length().
	End Rem
	Method Remove(first:Int,last:Int)
		Replace(first,last,"")
	End Method

	Rem
	bbdoc: Reads one UTF-16 code unit.
	param: Offset from zero to Length() minus one.
	returns: Numeric code unit at @pos, which may be half of a surrogate pair.
	about: Choose grapheme boundaries separately when editing user-visible characters.
	End Rem
	Method CharAt:Int(pos:Int)
		If pos<0 Or pos>=Length() Then Throw "Text.Buffer: invalid offset"
		Local n:TPiece=root
		While n.lhs
			If pos<n.lhs.units Then
				n=n.lhs
			Else
				pos:-n.lhs.units
				n=n.rhs
			End If
		Wend
		Return n.source[n.base+pos]
	End Method

	Rem
	bbdoc: Reads only the requested range.
	param: First UTF-16 offset to include.
	param: Exclusive end offset, from @first through Length().
	returns: Text between the offsets, or an empty string if they are equal.
	End Rem
	Method Read:String(first:Int,last:Int)
		CheckRange(first,last)
		If first=last Then Return ""
		If flat Then Return flat[first..last]
		Local n:TPiece=root
		While n.lhs
			If last<=n.lhs.units Then
				n=n.lhs
			Else If first>=n.lhs.units Then
				first:-n.lhs.units
				last:-n.lhs.units
				n=n.rhs
			Else
				Local out:TStringBuilder=New TStringBuilder(last-first)
				n.Collect(out,first,last)
				Return out.ToString()
			End If
		Wend
		Return n.source[n.base+first..n.base+last]
	End Method

	Rem
	bbdoc: Finds the logical line containing an offset.
	param: UTF-16 offset from zero through Length(). The end offset selects the last line.
	returns: Zero-based line index. Both code units of a CRLF belong to the preceding line.
	End Rem
	Method LineAt:Int(pos:Int)
		CheckRange(pos,pos)
		If root Then Return root.BreaksBefore(pos,False)
	End Method

	Rem
	bbdoc: Locates the beginning of a logical line.
	param: Zero-based line index less than LineCount().
	returns: UTF-16 offset of the first position on the line.
	End Rem
	Method LineStart:Int(index:Int)
		If index<0 Or index>=LineCount() Then Throw "Text.Buffer: invalid line"
		If index Then Return root.AfterBreak(index)
	End Method

	Rem
	bbdoc: Locates the end of the line content, excluding its terminator.
	param: Zero-based line index less than LineCount().
	returns: Exclusive UTF-16 end offset, equal to Length() on the final line.
	End Rem
	Method LineEnd:Int(index:Int)
		If index=LineCount()-1 Then Return Length()
		If index<0 Then Throw "Text.Buffer: invalid line"
		Local finish:Int=LineStart(index+1)-1
		If finish>0 And CharAt(finish)=10 And CharAt(finish-1)=13 Then finish:-1
		Return finish
	End Method

	Rem
	bbdoc: Reads one logical line.
	param: Zero-based line index less than LineCount().
	returns: Line content without its CR, LF or CRLF terminator.
	End Rem
	Method Line:String(index:Int)
		' Sequential readers can consume the interior of a leaf directly.
		' Leave both seams to the general path for spanning lines and CRLF.
		If index<0 Or index>=LineCount() Then Throw "Text.Buffer: invalid line"
		If Not root Then Return ""
		If Not cached Or index<before Or index>=before+cached.breaks Then
			cached=root
			before=0
			While cached.lhs
				Local count:Int=cached.lhs.breaks-(cached.lhs.endsCR And cached.rhs.startsLF)
				If index<before+count Then
					cached=cached.lhs
				Else
					before:+count
					cached=cached.rhs
				End If
			Wend
		End If
		Local i:Int=index-before
		If i>0 And i<cached.breaks-1 Then
			Local first:Int=cached.base+cached.stops[i-1]
			Local last:Int=cached.base+cached.stops[i]-1
			If last>first And cached.source[last-1]=13 Then last:-1
			Return cached.source[first..last]
		End If
		Return Read(LineStart(index),LineEnd(index))
	End Method

	Rem
	bbdoc: Materialises the full document and caches it until the next edit.
	returns: Complete text with the original and inserted line endings intact.
	about: Prefer Read or Line for small portions of a large document.
	End Rem
	Method ToString:String() Override
		If Not flat And root Then flat=Read(0,root.units)
		Return flat
	End Method
End Type
