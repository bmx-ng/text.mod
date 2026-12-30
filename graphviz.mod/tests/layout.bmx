SuperStrict
Framework BRL.StandardIO
Import Text.Graphviz

Function Check(condition:Int, message:String)
	If Not condition Then Throw message
End Function

Local ctx:TGVGraphviz = New TGVGraphviz
Local g:TAGraph = TAGraph.FromString("""
	digraph G {
		rankdir=LR
		node [shape=box fixedsize=true width=1 height=0.5]
		A [id=start label=From]
		A -> B [id=forward dir=both label=Flow]
		A -> B [id=second]
		B -> B [id=loop]
		"東京"
	}
	""")
Check(g And g.IsDirected() And Not g.HasLayout(), "parse")
Check(Not g.Geometry() And Not g.NodeGeometry("A"), "before layout")
Check(ctx.Layout(g, "dot") = 0 And g.HasLayout(), "dot")
Local view:TGVGeometry = g.Geometry()
Check(view.nodes.Length = 3 And view.edges.Length = 3, "counts")
Local a:TGVNodeGeometry = g.NodeGeometry("A")
Local b:TGVNodeGeometry = g.NodeGeometry("B")
Check(a.name = "A" And a.id = "start" And a.label = "From" And a.x < b.x, "identity and orientation")
Check(a.width = 72 And a.height = 36, "node dimensions in points")
Check(g.NodeGeometry("東京") And Not g.NodeGeometry("unknown"), "UTF-8 lookup")
Check(g.Geometry().nodes.Length = 3, "lookup does not insert")
For Local node:TGVNodeGeometry = EachIn view.nodes
	Check(node.x >= view.minX And node.x <= view.maxX And node.y >= view.minY And node.y <= view.maxY, "bounds")
Next
Local seen:Int
For Local edge:TGVEdgeGeometry = EachIn view.edges
	Check(edge.target = "B" And edge.splines.Length > 0, "edge route")
	For Local path:TGVBezier = EachIn edge.splines
		Check(path.points.Length >= 8 And (path.points.Length - 2) Mod 6 = 0, "cubic control points")
		Check(path.hasEndArrow, "head arrow")
		Select edge.id
			Case "forward"
				Check(edge.label = "Flow" And edge.hasLabelPosition And edge.labelX > a.x, "edge label")
				Check(path.hasStartArrow And path.startX < path.endX, "tail arrow")
				Check(path.points[0] > path.startX And path.points[path.points.Length-2] < path.endX, "clipped spline")
				seen :| 1
			Case "second"
				Check(Not path.hasStartArrow And edge.source = "A", "parallel")
				seen :| 2
			Case "loop"
				Check(edge.source = "B", "self-loop")
				seen :| 4
		End Select
	Next
Next
Check(seen = 7, "edge ids")
Local plain:String = ctx.ToPlain(g)
Local matched:Int
For Local line:String = EachIn plain.Split("~n")
	If Not line.StartsWith("node A ") Then Continue
	Local parts:String[] = line.Split(" ")
	Check(Abs(Double(parts[2])*72-a.x) < 0.01 And Abs(Double(parts[3])*72-a.y) < 0.01, "plain node centre")
	matched = True
Next
Check(matched And ctx.ToSvg(g).Contains("<svg"), "render")
ctx.FreeLayout(g)
g.FreeLayout()
Check(Not g.HasLayout() And Not g.Geometry() And g.IsDirected(), "release layout only")
Check(Not ctx.ToSvg(g) And Not ctx.Prettify(g), "no rendering after release")
Local undirected:TAGraph = TAGraph.FromString("graph G { a -- b; c -- a }")
Check(ctx.Layout(undirected, "neato") = 0, "neato")
Local undirectedView:TGVGeometry = undirected.Geometry()
Check(undirectedView.edges.Length = 2 And Not undirectedView.edges[0].splines[0].hasEndArrow, "undirected")
For Local i:Int = 0 Until 100
	Local engine:String = "dot"
	If i Mod 2 Then engine = "neato"
	Check(ctx.Layout(g, engine) = 0 And g.Geometry().edges.Length = 3, "repeat")
Next
undirected.Free()
undirected.Free()
Check(Not undirected.HasLayout() And Not undirected.Geometry() And Not ctx.ToSvg(undirected), "closed graph")
Check(ctx.Layout(undirected, "dot") <> 0 And ctx.Layout(Null, "dot") <> 0, "invalid input")
Local other:TGVGraphviz = New TGVGraphviz
other.FreeLayout(g)
Check(g.HasLayout() And Not other.ToSvg(g), "foreign context")
Check(other.Layout(g, "dot") = 0, "move layout")
ctx.Free()
ctx.Free()
Check(g.HasLayout() And ctx.Layout(g, "dot") <> 0, "old context closed")
Local bare:TAGraph = TAGraph.FromString("digraph {splines=none; a -> b}")
Check(other.Layout(bare, "dot") = 0 And bare.Geometry().edges[0].splines.Length = 0, "no routes")
other.Free()
Check(Not g.HasLayout() And Not bare.HasLayout() And g.IsDirected(), "context releases all layouts")
bare.Free()
Local last:TGVGraphviz = New TGVGraphviz
Check(last.Layout(g, "dot") = 0, "reuse after context cleanup")
g.Unflatten(2)
Check(Not g.HasLayout(), "mutation invalidates layout")
Check(last.Layout(g, "dot") = 0, "layout after mutation")
g.Free()
last.Free()
Check(view.nodes[0].name = "A" And view.edges[0].splines[0].points.Length >= 8, "snapshot lifetime")
Local empty:TAGraph = TAGraph.FromString("digraph {}")
Local finalContext:TGVGraphviz = New TGVGraphviz
Check(finalContext.Layout(empty, "dot") = 0 And Not empty.Geometry().nodes.Length, "empty graph")
empty.Free()
Local wide:TAGraph = TAGraph.FromString("graph { graph [overlap=scale]; node [shape=box fixedsize=true width=3 height=1]; a -- b -- c -- d -- a; a -- c }")
Check(finalContext.Layout(wide, "sfdp") = 0, "sfdp scale")
Local boxes:TGVNodeGeometry[] = wide.Geometry().nodes
For Local i:Int = 0 Until boxes.Length
	For Local j:Int = 0 Until i
		Check(Abs(boxes[i].x-boxes[j].x) >= 216 Or Abs(boxes[i].y-boxes[j].y) >= 72, "scale avoids intersecting boxes")
	Next
Next
wide.Free()
finalContext.Free()
Print "Graphviz layout checks passed"
