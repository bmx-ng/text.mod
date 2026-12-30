SuperStrict

Rem
bbdoc: Text/Graphviz
about: Parse a DOT graph with TAGraph.FromString and lay it out with TGVGraphviz.Layout.
Use TAGraph.Geometry to draw it yourself or TGVGraphviz.ToSvg to export it.
End Rem
Module Text.Graphviz

ModuleInfo "Version: 1.04"
ModuleInfo "License: Eclipse Public License 2.0"
ModuleInfo "Copyright: AT&T Research"
ModuleInfo "Copyright: Wrapper - 2024-2026 Bruce A Henderson"

ModuleInfo "History: 1.04 Graphviz 16.1.3"
ModuleInfo "History: 1.03 Unicode label metrics on Windows and Linux"
ModuleInfo "History: 1.02 Prism overlap removal using Voronoi neighbours"
ModuleInfo "History: 1.01 Layout snapshots and graph and layout cleanup"
ModuleInfo "History: 1.00 Initial Release"
ModuleInfo "History: Graphviz 12.2.1"

Import "common.bmx"

'
' Renamed tree_map() to gv_tree_map() to avoid conflict with BlitzMax's tree_map() function.
'

Include "geometry.bmx"

Private

' Track native layouts without retaining their TAGraph wrappers.
Type TGVActiveLayout
	Field graph:Byte Ptr
	Field following:TGVActiveLayout
End Type

Public
Rem
bbdoc: A Graphviz context for laying out and rendering graphs.
about: One context can lay out several graphs. Render each graph with the context that last laid it out.
Call #Free when finished to release its layouts and native resources.
End Rem
Type TGVGraphviz

	Rem
	bbdoc: Borrowed native context pointer. Do not free it directly.
	End Rem
	Field gvcPtr:Byte Ptr

	Internal
	Field active:TGVActiveLayout

	Method ReleaseEntry(entry:TGVActiveLayout)
		If Not entry Or Not entry.graph Then
			Return
		End If

		If active = entry Then
			active = entry.following
		Else
			Local previous:TGVActiveLayout = active
			While previous.following <> entry
				previous = previous.following
			Wend

			previous.following = entry.following
		End If

		gvFreeLayout(gvcPtr, entry.graph)
		entry.graph = Null
		entry.following = Null
	End Method

	Public
	Rem
	bbdoc: Creates a context with the bundled Graphviz plugins.
	End Rem
	Method New()
		gvcPtr = bmx_gvc_new()
	End Method

	Rem
	bbdoc: Calculates node positions and edge routes.
	about: Starting a new layout discards the previous one, even if the new engine fails.
	param: Open graph to lay out.
	param: Layout engine name. Try "dot" for hierarchies or "neato" for undirected networks.
	returns: Zero on success, or a non-zero status on failure.
	End Rem
	Method Layout:Int(graph:TAGraph, layout:String)
		If Not gvcPtr Or Not graph Or Not graph.graphPtr Or Not layout Then
			Return -1
		End If

		graph.FreeLayout()
		Local t:Byte Ptr = layout.ToUtf8String()
		Local res:Int = gvLayout(gvcPtr, graph.graphPtr, t)
		MemFree(t)
		If res Then
			' An engine override in DOT can fail after binding graph records.
			gvFreeLayout(gvcPtr, graph.graphPtr)
			Return res
		End If

		Local entry:TGVActiveLayout = New TGVActiveLayout
		entry.graph = graph.graphPtr
		entry.following = active
		active = entry
		graph.owner = Self
		graph.entry = entry
		Return 0
	End Method

	Rem
	bbdoc: Frees this context's layout of a graph while keeping its DOT data.
	param: Graph whose layout should be discarded. Layouts owned by other contexts are unaffected.
	End Rem
	Method FreeLayout(graph:TAGraph)
		If graph And graph.owner = Self Then
			graph.FreeLayout()
		End If
	End Method

	Rem
	bbdoc: Converts the graph to SVG.
	param: Graph with an active layout owned by this context.
	returns: The SVG document, or an empty string on failure.
	End Rem
	Method ToSvg:String(graph:TAGraph)
		Return RenderToString(graph, "svg")
	End Method

	Rem
	bbdoc: Exports DOT with layout attributes for graph bounds, node positions, edge routes and label positions.
	param: Graph with an active layout owned by this context.
	returns: The DOT text, or an empty string on failure.
	End Rem
	Method ToDot:String(graph:TAGraph)
		Return RenderToString(graph, "dot")
	End Method

	Rem
	bbdoc: Exports DOT with additional xdot drawing instructions for shapes, text and styles.
	param: Graph with an active layout owned by this context.
	returns: The xdot text, or an empty string on failure.
	End Rem
	Method ToXDot:String(graph:TAGraph)
		Return RenderToString(graph, "xdot")
	End Method

	Rem
	bbdoc: Formats the graph as canonical DOT without generating layout attributes.
	param: Graph with an active layout owned by this context.
	returns: The formatted DOT, or an empty string on failure.
	End Rem
	Method Prettify:String(graph:TAGraph)
		Return RenderToString(graph, "canon")
	End Method

	Rem
	bbdoc: Exports the layout attributes of #ToDot as JSON.
	param: Graph with an active layout owned by this context.
	returns: The JSON text, or an empty string on failure.
	End Rem
	Method ToJson0:String(graph:TAGraph)
		Return RenderToString(graph, "json0")
	End Method

	Rem
	bbdoc: Exports the drawing instructions of #ToXDot as structured JSON.
	param: Graph with an active layout owned by this context.
	returns: The JSON text, or an empty string on failure.
	End Rem
	Method ToJson:String(graph:TAGraph)
		Return RenderToString(graph, "json")
	End Method

	Rem
	bbdoc: Exports the current graph attributes as JSON without generating new layout attributes.
	param: Graph with an active layout owned by this context.
	returns: The JSON text, or an empty string on failure.
	End Rem
	Method ToDotJson:String(graph:TAGraph)
		Return RenderToString(graph, "dot_json")
	End Method

	Rem
	bbdoc: Exports existing xdot attributes as structured JSON without generating new drawing instructions.
	param: Graph with an active layout owned by this context.
	returns: The JSON text, or an empty string on failure.
	End Rem
	Method ToXDotJson:String(graph:TAGraph)
		Return RenderToString(graph, "xdot_json")
	End Method

	Rem
	bbdoc: Exports a line per graph, node and edge, with coordinates and dimensions in inches.
	param: Graph with an active layout owned by this context.
	returns: The plain layout text, or an empty string on failure.
	End Rem
	Method ToPlain:String(graph:TAGraph)
		Return RenderToString(graph, "plain")
	End Method

	Rem
	bbdoc: Extends #ToPlain with port names at the ends of edges where specified.
	param: Graph with an active layout owned by this context.
	returns: The plain layout text with port names, or an empty string on failure.
	End Rem
	Method ToPlainExt:String(graph:TAGraph)
		Return RenderToString(graph, "plain-ext")
	End Method

	Rem
	bbdoc: Renders a laid-out graph in the specified text format.
	param: Graph with an active layout owned by this context.
	param: Graphviz text format name, such as "svg", "dot" or "plain".
	returns: Rendered UTF-8 text, or an empty string if unavailable.
	End Rem
	Method RenderToString:String(graph:TAGraph, format:String)
		Local res:Int
		If Not graph Or Not graph.graphPtr Or Not format Then
			Return Null
		End If
		' The bundled gvRenderJobs requires a layout even for canon and dot_json.
		If Not graph.HasLayout() Or graph.owner <> Self Then
			Return Null
		End If

		If gvcPtr Then
			Local s:Byte Ptr
			Local length:Size_T
			Local t:Byte Ptr = format.ToUtf8String()
			res = gvRenderData(gvcPtr, graph.graphPtr, t, Varptr s, length)
			MemFree(t)

			If res <> 0 Then
				Return Null
			End If

			Try
				If length > $7fffffff Then
					Return Null
				End If

				Return String.FromUTF8Bytes(s, Int(length))
			Finally
				gvFreeRenderData(s)
			End Try
		End If

		Return Null
	End Method

	Rem
	bbdoc: Releases all outstanding layouts before closing the context. Graphs remain open and can be laid out again.
	End Rem
	Method Free()
		If gvcPtr Then
			While active
				ReleaseEntry(active)
			Wend

			gvFreeContext(gvcPtr)
			gvcPtr = Null
		End If
	End Method

	Rem
	bbdoc: Releases the context during finalisation. Call #Free to release it sooner.
	End Rem
	Method Delete()
		Free()
	End Method

End Type

Rem
bbdoc: A graph parsed from DOT source.
about: Create a graph with #FromString and pass it to TGVGraphviz.Layout before requesting geometry or rendering.
Use #FreeLayout to discard the layout while keeping the graph, or #Free to release both.
Geometry snapshots remain valid in either case.
End Rem
Type TAGraph

	Rem
	bbdoc: Borrowed native graph pointer. Use Free to close the graph.
	End Rem
	Field graphPtr:Byte Ptr

	Internal
	Field owner:TGVGraphviz
	Field entry:TGVActiveLayout

	Public
	Rem
	bbdoc: Tests for a live layout.
	returns: True after a successful Layout until the graph or its layout is released.
	End Rem
	Method HasLayout:Int()
		Return entry And entry.graph <> Null
	End Method

	Rem
	bbdoc: Discards layout resources while keeping the graph open for another layout.
	End Rem
	Method FreeLayout()
		If owner Then
			owner.ReleaseEntry(entry)
		End If

		owner = Null
		entry = Null
	End Method

	Rem
	bbdoc: Releases the layout and closes the graph. Repeated calls are safe.
	End Rem
	Method Free()
		FreeLayout()
		If graphPtr Then
			agclose(graphPtr)
			graphPtr = Null
		End If
	End Method

	Rem
	bbdoc: Closes the graph during finalisation. Call #Free to close it sooner.
	End Rem
	Method Delete()
		Free()
	End Method

	Rem
	bbdoc: Looks up a laid-out node without copying the entire graph.
	param: DOT node name, not the display label.
	returns: A detached snapshot, or Null if the node or layout is absent.
	End Rem
	Method NodeGeometry:TGVNodeGeometry(name:String)
		If Not HasLayout() Then
			Return Null
		End If

		Local t:Byte Ptr = name.ToUtf8String()
		Local node:Byte Ptr = agnode(graphPtr, t, False)
		MemFree(t)
		If node Then
			Return GVNode(node)
		End If

		Return Null
	End Method

	Rem
	bbdoc: Copies bounds, node positions and edge routes directly from the current layout.
	returns: A detached snapshot in points, or Null if no layout is active.
	End Rem
	Method Geometry:TGVGeometry()
		If Not HasLayout() Then
			Return Null
		End If

		Local result:TGVGeometry = New TGVGeometry
		bmx_gv_bounds(graphPtr, result.minX, result.minY, result.maxX, result.maxY)
		result.nodes = New TGVNodeGeometry[agnnodes(graphPtr)]
		result.edges = New TGVEdgeGeometry[agnedges(graphPtr)]
		Local n:Byte Ptr = agfstnode(graphPtr)
		Local i:Int, j:Int
		While n
			Local node:TGVNodeGeometry = GVNode(n)
			result.nodes[i] = node
			i :+ 1
			Local e:Byte Ptr = agfstout(graphPtr, n)
			While e
				result.edges[j] = GVEdge(e, node.name)
				j :+ 1
				e = agnxtout(graphPtr, e)
			Wend

			n = agnxtnode(graphPtr, n)
		Wend

		Return result
	End Method

	Rem
	bbdoc: Creates a new graph from a string.
	param: Graph definition in DOT syntax.
	returns: An open graph, or Null if parsing fails.
	End Rem
	Function FromString:TAGraph(text:String)
		Local g:TAGraph = New TAGraph
		Local t:Byte Ptr = text.ToUtf8String()
		g.graphPtr = agmemread(t)
		MemFree(t)
		If Not g.graphPtr Then
			Return Null
		End If

		Return g
	End Function

	Rem
	bbdoc: Tests whether the graph is directed.
	returns: True if the open graph is directed, otherwise False.
	End Rem
	Method IsDirected:Int()
		If graphPtr Then
			Return agisdirected(graphPtr)
		End If

		Return False
	End Method

	Rem
	bbdoc: Tests whether the graph is undirected.
	returns: True if the open graph is undirected, otherwise False.
	End Rem
	Method IsUndirected:Int()
		If graphPtr Then
			Return agisundirected(graphPtr)
		End If

		Return False
	End Method

	Rem
	bbdoc: Tests whether the graph disallows parallel edges.
	returns: True if the open graph disallows parallel edges, otherwise False.
	End Rem
	Method IsStrict:Int()
		If graphPtr Then
			Return agisstrict(graphPtr)
		End If

		Return False
	End Method

	Rem
	bbdoc: Tests whether the graph disallows both parallel edges and self-loops.
	returns: True if the open graph disallows both parallel edges and self-loops, otherwise False.
	End Rem
	Method IsSimple:Int()
		If graphPtr Then
			Return agissimple(graphPtr)
		End If

		Return False
	End Method

	Rem
	bbdoc: Staggers leaves and links isolated nodes to make wide or tall graphs more compact.
	about: This modifies the graph and discards its layout. Call it before laying out the graph with "dot".
	param: Upper limit for staggered leaf edge lengths in ranks. Zero disables staggering.
	param: Set to True to stagger outgoing edges to nodes with one incoming and one outgoing edge too.
	param: Maximum number of invisible edges per chain of isolated nodes. Zero leaves isolated nodes alone.
	End Rem
	Method Unflatten(maxMinlen:Int = 0, doFans:Int = False, chainLimit:Int = 0)
		If graphPtr Then
			FreeLayout()
			bmx_graphviz_unflatten(graphPtr, doFans, maxMinlen, chainLimit)
		End If
	End Method

End Type
