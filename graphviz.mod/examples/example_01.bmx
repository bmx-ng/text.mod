SuperStrict
Framework BRL.StandardIO
Import Text.Graphviz

Local context:TGVGraphviz = New TGVGraphviz
Local graph:TAGraph = TAGraph.FromString("digraph G {Hello->World}")
Try
	If Not graph Or context.Layout(graph, "dot") <> 0 Then Throw "Cannot lay out graph"
	Print context.ToSvg(graph)
Finally
	If graph Then graph.Free()
	context.Free()
End Try
