SuperStrict
Framework BRL.StandardIO
Import Text.Buffer
Import BRL.StringBuilder

Const edits:Int=20000

Function Trial(value:String,lines:Int,pass:Int)
	Local start:Int=MilliSecs()
	Local b:TTextBuffer=New TTextBuffer(value)
	Local load:Int=MilliSecs()-start
	Local saved:TTextBuffer=b.Snapshot()
	Local seed:UInt=42
	start=MilliSecs()
	For Local i:Int=0 Until edits
		seed=seed*1664525+1013904223
		Local pos:Int=Int(seed Mod UInt(b.Length()+1))
		b.Insert(pos,"x~n")
	Next
	Local insertTime:Int=MilliSecs()-start
	If b.LineCount()<>lines+edits Then Throw "Insert count"
	Local height:Int=b.Height(), pieces:Int=b.PieceCount()
	Local checksum:Long
	start=MilliSecs()
	For Local i:Int=0 Until edits*10
		seed=seed*1664525+1013904223
		Local line:Int=Int(seed Mod UInt(b.LineCount()))
		Local offset:Int=b.LineStart(line)
		If b.LineAt(offset)<>line Then Throw "Round trip"
		checksum:+offset
	Next
	Local seekTime:Int=MilliSecs()-start
	start=MilliSecs()
	For Local i:Int=0 Until edits
		Local pos:Int=b.Length()/2
		b.Remove(pos,pos+2)
	Next
	Local removeTime:Int=MilliSecs()-start
	If saved.Length()<>b.Length() Or saved.LineCount()<>lines Or saved.ToString()<>value Then Throw "Snapshot"
	start=MilliSecs()
	For Local i:Int=0 Until edits
		b.Insert(b.Length(),"z")
	Next
	Local typingTime:Int=MilliSecs()-start
	If b.Length()<>value.Length+edits Then Throw "Typing"
	Print lines+","+pass+","+load+","+Double(insertTime)*1000/edits+","+Double(seekTime)*100/(edits)+","+Double(removeTime)*1000/edits+","+Double(typingTime)*1000/edits+","+height+","+pieces+","+checksum
End Function

Print "lines,trial,load_ms,random_insert_us,line_roundtrip_us,mid_delete_us,typing_us,height_after_inserts,pieces_after_inserts,checksum"
For Local count:Int=EachIn [1000,10000,100000,1000000]
	Local builder:TStringBuilder=New TStringBuilder
	For Local i:Int=0 Until count
		If i Then builder.Append("~n")
		builder.Append("Local n000000"+i+":Int = 12345")
	Next
	Local value:String=builder.ToString()
	For Local pass:Int=1 To 3
		GCCollect()
		Trial(value,count,pass)
	Next
Next
