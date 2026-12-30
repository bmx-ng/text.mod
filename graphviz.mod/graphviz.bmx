SuperStrict

Rem
bbdoc: Text/Graphviz
End Rem
Module Text.Graphviz

ModuleInfo "Version: 1.04"
ModuleInfo "License: Eclipse Public License 2.0"
ModuleInfo "Copyright: AT&T Research"
ModuleInfo "Copyright: Wrapper - 2024 Bruce A Henderson"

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
bbdoc: A Graphviz context.
about: Call Free after use. A context can manage layouts for several graphs.
End Rem
Type TGVGraphviz

	Rem
	bbdoc: Borrowed native context pointer. Do not free it directly.
	End Rem
	Field gvcPtr:Byte Ptr

	Internal
	Field active:TGVActiveLayout

	Method ReleaseEntry(entry:TGVActiveLayout)
		If Not entry Or Not entry.graph Then Return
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
	bbdoc: Calculates a new layout, releasing any previous layout of this graph.
	param: graph Open graph to lay out.
	param: layout Engine name such as "dot" or "neato".
	returns: Zero on success, or a non-zero status on failure.
	End Rem
	Method Layout:Int(graph:TAGraph, layout:String)
		If Not gvcPtr Or Not graph Or Not graph.graphPtr Or Not layout Then Return -1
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
	param: graph Graph to release. Layouts owned by other contexts are unaffected.
	End Rem
	Method FreeLayout(graph:TAGraph)
		If graph And graph.owner = Self Then graph.FreeLayout()
	End Method

	Rem
	bbdoc: Converts the graph to SVG.
	param: graph Graph with an active layout owned by this context.
	returns: The SVG document, or an empty string on failure.
	End Rem
	Method ToSvg:String(graph:TAGraph)
		Return RenderToString(graph, "svg")
	End Method

	Rem
	bbdoc: Produces output in the DOT language.
	about: It reproduces the input, along with layout information for the graph. In particular, a bb attribute is attached to the graph,
	specifying the bounding box of the drawing. If the graph has a label, its position is specified by the lp attribute.

	Each node gets pos, width and the record rectangles are given in the rects attribute. If the node is a polygon and the vertices
	attribute is defined, this attribute contains the vertices of the node.

	Every edge is assigned a pos attribute, and if the edge has a label, the label position is given in lp.
	param: graph Graph with an active layout owned by this context.
	returns: The DOT text, or an empty string on failure.
	End Rem
	Method ToDot:String(graph:TAGraph)
		Return RenderToString(graph, "dot")
	End Method

	Rem
	bbdoc: Produces output in the DOT language.
	about: It extends the @dot format by providing much more detailed information about how graph components are drawn.
	It relies on additional attributes for nodes, edges and graphs.
	param: graph Graph with an active layout owned by this context.
	returns: The xdot text, or an empty string on failure.
	End Rem
	Method ToXDot:String(graph:TAGraph)
		Return RenderToString(graph, "xdot")
	End Method

	Rem
	bbdoc: Produces a pretty printed version of the input, without layout coordinates. Call Layout before rendering.
	param: graph Graph with an active layout owned by this context.
	returns: The formatted DOT, or an empty string on failure.
	End Rem
	Method Prettify:String(graph:TAGraph)
		Return RenderToString(graph, "canon")
	End Method

	Rem
	bbdoc: Produces output in JSON format that contains the same information produced by #ToDot
	about: Assumes the graph has been processed by one of the layout algorithms.
	param: graph Graph with an active layout owned by this context.
	returns: The JSON text, or an empty string on failure.
	End Rem
	Method ToJson0:String(graph:TAGraph)
		Return RenderToString(graph, "json0")
	End Method

	Rem
	bbdoc: Produces output in JSON format that contains the same information produced by #ToXDot
	about: Assumes the graph has been processed by one of the layout algorithms.
	param: graph Graph with an active layout owned by this context.
	returns: The JSON text, or an empty string on failure.
	End Rem
	Method ToJson:String(graph:TAGraph)
		Return RenderToString(graph, "json")
	End Method

	Rem
	bbdoc: Produces JSON output similar to #ToJson0, except it only uses the content of the graph on input.
	about: Call Layout before rendering. Only xdot information from the original input is included.
	param: graph Graph with an active layout owned by this context.
	returns: The JSON text, or an empty string on failure.
	End Rem
	Method ToDotJson:String(graph:TAGraph)
		Return RenderToString(graph, "dot_json")
	End Method

	Rem
	bbdoc: Produces JSON output similar to #ToJson, except it only uses the content of the graph on input.
	about: Call Layout before rendering. Only xdot information from the original input is included.
	param: graph Graph with an active layout owned by this context.
	returns: The JSON text, or an empty string on failure.
	End Rem
	Method ToXDotJson:String(graph:TAGraph)
		Return RenderToString(graph, "xdot_json")
	End Method

	Rem
	bbdoc: Produces output using a simple, line-based language.
	param: graph Graph with an active layout owned by this context.
	returns: The plain layout text, or an empty string on failure.
	End Rem
	Method ToPlain:String(graph:TAGraph)
		Return RenderToString(graph, "plain")
	End Method

	Rem
	bbdoc: Produces output using a simple, line-based language.
	about: On edges, it also provides port names on head and tail nodes when applicable.
	see https://graphviz.org/docs/outputs/plain/
	param: graph Graph with an active layout owned by this context.
	returns: The plain layout text with port names, or an empty string on failure.
	End Rem
	Method ToPlainExt:String(graph:TAGraph)
		Return RenderToString(graph, "plain-ext")
	End Method

	Rem
	bbdoc: Produces output in the form of a text string.
	param: graph Graph with an active layout owned by this context.
	param: format Graphviz text output format.
	returns: Rendered UTF-8 text, or an empty string if unavailable.
	End Rem
	Method RenderToString:String(graph:TAGraph, format:String)
		Local res:Int
		If Not graph Or Not graph.graphPtr Or Not format Then Return Null
		' The bundled gvRenderJobs requires a layout even for canon and dot_json.
		If Not graph.HasLayout() Or graph.owner <> Self Then Return Null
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
				If length > $7fffffff Then Return Null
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
		If gvcPtr
			While active
				ReleaseEntry(active)
			Wend
			gvFreeContext(gvcPtr)
			gvcPtr = Null
		End If
	End Method

	Method Delete()
		Free()
	End Method

End Type

Rem
bbdoc: A Graphviz graph.
about: A graph is the fundamental data structure representing a set of nodes 
and the connections (edges) between them. It may be directed or undirected, and 
can contain attributes that influence layout, style, and labeling. In addition to 
nodes and edges, graphs can also include subgraphs and clusters to group related 
elements, helping to produce clear and visually informative diagrams when rendered 
by Graphviz.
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
		If owner Then owner.ReleaseEntry(entry)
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

	Method Delete()
		Free()
	End Method

	Rem
	bbdoc: Looks up a laid-out node without copying the entire graph.
	param: name DOT node name, not the display label.
	returns: A detached snapshot, or Null if the node or layout is absent.
	End Rem
	Method NodeGeometry:TGVNodeGeometry(name:String)
		If Not HasLayout() Then Return Null
		Local t:Byte Ptr = name.ToUtf8String()
		Local node:Byte Ptr = agnode(graphPtr, t, False)
		MemFree(t)
		If node Then Return GVNode(node)
		Return Null
	End Method

	Rem
	bbdoc: Copies bounds, node positions and edge routes directly from the current layout.
	returns: A detached snapshot in points, or Null if no layout is active.
	End Rem
	Method Geometry:TGVGeometry()
		If Not HasLayout() Then Return Null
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
	param: text Graph definition in DOT syntax.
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
	bbdoc: Returns #True if the graph is directed.
	End Rem
	Method IsDirected:Int()
		If graphPtr
			Return agisdirected(graphPtr)
		End If
		Return False
	End Method

	Rem
	bbdoc: Returns #True if the graph is undirected.
	End Rem
	Method IsUndirected:Int()
		If graphPtr
			Return agisundirected(graphPtr)
		End If
		Return False
	End Method

	Rem
	bbdoc: Returns #True if the graph is a strict graph.
	End Rem
	Method IsStrict:Int()
		If graphPtr
			Return agisstrict(graphPtr)
		End If
		Return False
	End Method

	Rem
	bbdoc: Returns #True if the graph is strict with no loops.
	End Rem
	Method IsSimple:Int()
		If graphPtr
			Return agissimple(graphPtr)
		End If
		Return False
	End Method

	Rem
	bbdoc: Used to improve the aspect ratio of graphs having many leaves or disconnected nodes.
	param: maxMinlen Maximum minimum length for leaf edges.
	param: doFans Also adjust chains of nodes with a single incoming and outgoing edge.
	param: chainLimit Maximum length of chains joining isolated nodes.
	about: This discards the current layout. The usual layout for such a graph is generally very wide or tall.
	Unflatten inserts invisible edges or adjusts the minlen on edges to improve layout compaction.
	End Rem
	Method Unflatten(maxMinlen:Int = 0, doFans:Int = False, chainLimit:Int = 0)
		If graphPtr
			FreeLayout()
			bmx_graphviz_unflatten(graphPtr, doFans, maxMinlen, chainLimit)
		End If
	End Method

End Type
