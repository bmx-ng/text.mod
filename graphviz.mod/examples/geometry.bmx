SuperStrict
Framework BRL.StandardIO
Import Text.Graphviz

Local context:TGVGraphviz = New TGVGraphviz
Local graph:TAGraph = TAGraph.FromString("digraph { rankdir=LR; Draft -> Review [id=submit]; Review -> Draft [id=revise] }")
Local view:TGVGeometry
Try
	If Not graph Or context.Layout(graph, "dot") <> 0 Then Throw "Cannot lay out workflow"
	view = graph.Geometry()
Finally
	If graph Then graph.Free()
	context.Free()
End Try

' Convert from Graphviz points to a top-left origin at 96 pixels per inch.
Const scale:Double = 96.0 / 72.0
For Local node:TGVNodeGeometry = EachIn view.nodes
	Local x:Double = (node.x - node.width/2 - view.minX) * scale
	Local y:Double = (view.maxY - node.y - node.height/2) * scale
	Print node.name + " rectangle " + x + ", " + y + "  " + node.width*scale + " x " + node.height*scale
Next

For Local edge:TGVEdgeGeometry = EachIn view.edges
	Print edge.id + " (" + edge.source + " -> " + edge.target + ")"
	For Local path:TGVBezier = EachIn edge.splines
		Local xy:Double[] = path.points
		If Not xy.Length Then Continue
		Print "  Move to " + (xy[0]-view.minX)*scale + ", " + (view.maxY-xy[1])*scale
		For Local i:Int = 2 Until xy.Length Step 6
			Print "  Cubic via " + (xy[i]-view.minX)*scale + ", " + (view.maxY-xy[i+1])*scale + ..
				" and " + (xy[i+2]-view.minX)*scale + ", " + (view.maxY-xy[i+3])*scale + ..
				" to " + (xy[i+4]-view.minX)*scale + ", " + (view.maxY-xy[i+5])*scale
		Next
		If path.hasEndArrow Then Print "  Arrow tip " + (path.endX-view.minX)*scale + ", " + (view.maxY-path.endY)*scale
	Next
Next
