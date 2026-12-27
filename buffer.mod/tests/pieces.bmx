SuperStrict
Framework BRL.StandardIO
Import Text.Buffer
Import BRL.StringBuilder

Function Check(ok:Int,msg:String)
	If Not ok Then Throw msg
End Function

Function Verify(b:TTextBuffer,value:String)
	Check(b.Length()=value.Length,"length")
	Local ending:String="~n"
	If value.Contains("~r") Then ending="~r"
	If value.Contains("~r~n") Then ending="~r~n"
	Check(b.PreferredNewline()=ending,"newline")
	Check(b.Read(0,b.Length())=value,"read")
	Local line:Int,start:Int
	For Local i:Int=0 Until value.Length
		Check(b.CharAt(i)=value[i] And b.LineAt(i)=line,"offset "+i)
		If value[i]<>10 And value[i]<>13 Then Continue
		Check(b.LineStart(line)=start And b.LineEnd(line)=i And b.Line(line)=value[start..i],"line "+line)
		If value[i]=13 And i+1<value.Length And value[i+1]=10 Then
			i:+1
			Check(b.LineAt(i)=line,"CRLF")
		End If
		line:+1
		start=i+1
	Next
	Check(b.LineCount()=line+1 And b.LineAt(value.Length)=line And b.Line(line)=value[start..],"last")
	Check(b.ToString()=value,"snapshot text")
End Function

Local b:TTextBuffer=New TTextBuffer
Local text:String
Verify(b,text)
Local seed:UInt=6731
Local samples:String[]=["x","~r","~n","~r~n","","abc","~n~r",Chr(0),Chr($301),Chr($d83d)+Chr($de00)]
For Local i:Int=1 To 4000
	seed=seed*1664525+1013904223
	Local pos:Int=seed Mod UInt(text.Length+1)
	Local finish:Int=Min(text.Length,pos+Int((seed Shr 8) Mod 3))
	Local value:String=samples[(seed Shr 16) Mod UInt(samples.Length)]
	Local old:TTextBuffer=b.Snapshot()
	b.Replace(pos,finish,value)
	Check(old.ToString()=text,"persistent root")
	text=text[..pos]+value+text[finish..]
	Verify(b,text)
Next
Local data:TStringBuilder=New TStringBuilder
For Local i:Int=1 To 8192
	data.Append("a")
Next
text=data.ToString()
b=New TTextBuffer(text[..4095]+"~r~n"+text[4097..])
Verify(b,b.ToString())
b.Insert(4096,"X")
Verify(b,text[..4095]+"~rX~n"+text[4097..])
b.Remove(4096,4097)
Verify(b,text[..4095]+"~r~n"+text[4097..])
For Local i:Int=1 To 20000
	b.Insert(0,"q")
Next
Check(b.Height()<25 And b.LineStart(1)=24097,"balanced front insertion")
b.Remove(0,b.Length())
Verify(b,"")
For Local i:Int=1 To 20000
	b.Insert(b.Length(),"q")
Next
Check(b.PieceCount()<100 And b.Length()=20000,"coalescing")
Local bad:Int
Try
	b.Replace(-1,1,"x")
Catch message:String
	bad=True
End Try
Check(bad And b.Length()=20000,"invalid range")
Local lines:TStringBuilder=New TStringBuilder
For Local i:Int=0 Until 6000
	lines.Append("row "+i+"~r~n")
Next
text=lines.ToString()
b=New TTextBuffer(text)
Local saved:TTextBuffer=b.Snapshot()
b.Insert(4,"extra~n")
Verify(b,text[..4]+"extra~n"+text[4..])
Verify(saved,text)
Local fork:TTextBuffer = saved.Snapshot(False)
fork.Remove(fork.LineStart(1),fork.LineStart(2))
Check(fork.Line(1)="row 2" And saved.Line(1)="row 1","edit snapshot independently")
saved.Insert(saved.Length(),"tail")
Check(fork.Line(fork.LineCount()-1)="" And saved.Line(saved.LineCount()-1)="tail","independent last lines")
Check(fork.ToString()=text[..saved.LineStart(1)]+text[saved.LineStart(2)..],"rebuild uncached snapshot")
Print "Text.Buffer checks passed"
