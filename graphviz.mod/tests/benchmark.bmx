SuperStrict
Framework BRL.StandardIO
Import Text.Graphviz
Import BRL.System
Import BRL.StringBuilder

Function Layout:TGVGeometry(ctx:TGVGraphviz,engine:String,mode:String,n:Int,pattern:Int)
	Local s:TStringBuilder=New TStringBuilder
	s.Append("graph { graph [start=42 overlap="+mode+" splines=none]; node [shape=box label=~q~q fixedsize=true];")
	For Local i:Int=0 Until n
		s.Append("n"+i+" [width=~q"+(0.75+((i*37) Mod 17)*0.16)+"~q height=~q"+(0.4+((i*13) Mod 5)*0.12)+"~q];")
		If i>0 Then
			Local parent:Int=(i-1)/3
			If pattern=1 Then parent=0
			If pattern=2 Then parent=i-1
			s.Append("n"+parent+" -- n"+i+";")
			If pattern=2 And i>7 Then s.Append("n"+(i-7)+" -- n"+i+";")
		End If
	Next
	s.Append("}")
	Local g:TAGraph=TAGraph.FromString(s.ToString())
	If ctx.Layout(g,engine) Then Throw "failed"
	Local v:TGVGeometry=g.Geometry()
	g.Free()
	Return v
End Function

Local ctx:TGVGraphviz=New TGVGraphviz
Print "engine,pattern,n,method,pairs,width,height,ms,fitted_pairs"
For Local engine:String=EachIn ["dot","neato","sfdp","fdp","osage","circo","twopi"]
	For Local pat:Int=0 To 2
		For Local n:Int=EachIn [32,128,384]
			For Local mode:String=EachIn ["true","scale","prism"]
				If engine<>"neato" And engine<>"sfdp" And (mode<>"scale" Or n>128) Then Continue
				Local start:Int=MilliSecs()
				Local v:TGVGeometry=Layout(ctx,engine,mode,n,pat)
				Local elapsed:Int=MilliSecs()-start
				If Not v Or v.nodes.Length<>n Or v.edges.Length<>(n-1+Max(0,(n-8))*Int(pat=2)) Or v.maxX<=v.minX Or v.maxY<=v.minY Then Throw "geometry"
				Local overlaps:Int,fitted:Int
				Local x0:Double=v.maxX,x1:Double=v.minX,y0:Double=v.maxY,y1:Double=v.minY
				For Local box:TGVNodeGeometry=EachIn v.nodes
					x0=Min(x0,box.x)
					x1=Max(x1,box.x)
					y0=Min(y0,box.y)
					y1=Max(y1,box.y)
				Next
				For Local i:Int=0 Until v.nodes.Length
					Local a:TGVNodeGeometry=v.nodes[i]
					For Local j:Int=0 Until i
						Local b:TGVNodeGeometry=v.nodes[j]
						If 2*Abs(a.x-b.x)<a.width+b.width-0.001 And 2*Abs(a.y-b.y)<a.height+b.height-0.001 Then overlaps:+1
						If 2*Abs(a.x-b.x)*1200/(x1-x0)<a.width+b.width-0.001 And 2*Abs(a.y-b.y)*700/(y1-y0)<a.height+b.height-0.001 Then fitted:+1
					Next
				Next
				Print engine+","+pat+","+n+","+mode+","+overlaps+","+Int(v.maxX-v.minX)+","+Int(v.maxY-v.minY)+","+elapsed+","+fitted
			Next
		Next
	Next
Next
ctx.Free()
