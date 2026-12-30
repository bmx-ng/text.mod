Public
Rem
bbdoc: A snapshot of a laid-out graph in points (72 points per inch).
about: X increases to the right and Y increases upwards. For a top-left origin use x - minX and maxY - y. The snapshot remains usable after the graph and context are freed.
End Rem
Type TGVGeometry
	Rem
	bbdoc: Left edge of the layout in points.
	End Rem
	Field minX:Double

	Rem
	bbdoc: Bottom edge of the layout in points.
	End Rem
	Field minY:Double

	Rem
	bbdoc: Right edge of the layout in points.
	End Rem
	Field maxX:Double

	Rem
	bbdoc: Top edge of the layout in points.
	End Rem
	Field maxY:Double

	Rem
	bbdoc: Nodes in Graphviz traversal order, including isolated nodes.
	End Rem
	Field nodes:TGVNodeGeometry[]

	Rem
	bbdoc: Edges grouped by source node. Use the DOT id attribute to identify parallel edges.
	End Rem
	Field edges:TGVEdgeGeometry[]
End Type

Rem
bbdoc: Node identity, centre and dimensions in points.
End Rem
Type TGVNodeGeometry
	Rem
	bbdoc: DOT node name, independent of the display label.
	End Rem
	Field name:String

	Rem
	bbdoc: DOT id attribute, or an empty string if absent.
	End Rem
	Field id:String

	Rem
	bbdoc: Raw label attribute, which may include Graphviz escapes.
	End Rem
	Field label:String

	Rem
	bbdoc: X coordinate of the node centre in points.
	End Rem
	Field x:Double

	Rem
	bbdoc: Y coordinate of the node centre in points.
	End Rem
	Field y:Double

	Rem
	bbdoc: Width of the laid-out node in points.
	End Rem
	Field width:Double

	Rem
	bbdoc: Height of the laid-out node in points.
	End Rem
	Field height:Double
End Type

Rem
bbdoc: Endpoints, label and routed paths of a single edge.
about: For undirected edges, #source and #target reflect the order stored by Graphviz.
End Rem
Type TGVEdgeGeometry
	Rem
	bbdoc: DOT name of the tail node.
	End Rem
	Field source:String

	Rem
	bbdoc: DOT name of the head node.
	End Rem
	Field target:String

	Rem
	bbdoc: DOT id attribute, or an empty string if absent.
	End Rem
	Field id:String

	Rem
	bbdoc: Raw DOT label attribute.
	End Rem
	Field label:String

	Rem
	bbdoc: True when Graphviz positioned the main edge label.
	End Rem
	Field hasLabelPosition:Int

	Rem
	bbdoc: X coordinate of the label centre in points. Use only when #hasLabelPosition is True.
	End Rem
	Field labelX:Double

	Rem
	bbdoc: Y coordinate of the label centre in points. Use only when #hasLabelPosition is True.
	End Rem
	Field labelY:Double

	Rem
	bbdoc: Separate paths for this edge. Empty when Graphviz omitted routing.
	End Rem
	Field splines:TGVBezier[]
End Type

Rem
bbdoc: A routed path of connected cubic Bézier segments in points.
about: Start at the first coordinate pair in #points. Each subsequent group of three pairs gives two control points and the next endpoint. Arrow tips are separate from the clipped curve.
End Rem
Type TGVBezier
	Rem
	bbdoc: Alternating X and Y coordinates, starting with the first endpoint.
	End Rem
	Field points:Double[]

	Rem
	bbdoc: True when there is a tail arrow.
	End Rem
	Field hasStartArrow:Int

	Rem
	bbdoc: X coordinate of the tail arrow tip in points. Use only when #hasStartArrow is True.
	End Rem
	Field startX:Double

	Rem
	bbdoc: Y coordinate of the tail arrow tip in points. Use only when #hasStartArrow is True.
	End Rem
	Field startY:Double

	Rem
	bbdoc: True when there is a head arrow.
	End Rem
	Field hasEndArrow:Int

	Rem
	bbdoc: X coordinate of the head arrow tip in points. Use only when #hasEndArrow is True.
	End Rem
	Field endX:Double

	Rem
	bbdoc: Y coordinate of the head arrow tip in points. Use only when #hasEndArrow is True.
	End Rem
	Field endY:Double
End Type

Private
Extern
	Function agclose:Int(g:Byte Ptr)
	Function gvFreeLayout:Int(gvc:Byte Ptr, g:Byte Ptr)
	Function agnnodes:Int(g:Byte Ptr)
	Function agnedges:Int(g:Byte Ptr)
	Function agnode:Byte Ptr(g:Byte Ptr, name:Byte Ptr, createFlag:Int)
	Function agfstnode:Byte Ptr(g:Byte Ptr)
	Function agnxtnode:Byte Ptr(g:Byte Ptr, n:Byte Ptr)
	Function agfstout:Byte Ptr(g:Byte Ptr, n:Byte Ptr)
	Function agnxtout:Byte Ptr(g:Byte Ptr, e:Byte Ptr)
	Function agnameof:Byte Ptr(obj:Byte Ptr)
	Function bmx_gv_bounds(g:Byte Ptr, x0:Double Var, y0:Double Var, x1:Double Var, y1:Double Var)
	Function bmx_gv_node(n:Byte Ptr, x:Double Var, y:Double Var, w:Double Var, h:Double Var)
	Function bmx_gv_id:Byte Ptr(obj:Byte Ptr)
	Function bmx_gv_label:Byte Ptr(obj:Byte Ptr)
	Function bmx_gv_head:Byte Ptr(e:Byte Ptr)
	Function bmx_gv_edge_label:Int(e:Byte Ptr, x:Double Var, y:Double Var)
	Function bmx_gv_route_count:Size_T(e:Byte Ptr)
	Function bmx_gv_route:Size_T(e:Byte Ptr, i:Size_T, hasStart:Int Var, sx:Double Var, sy:Double Var, hasEnd:Int Var, ex:Double Var, ey:Double Var)
	Function bmx_gv_route_points(e:Byte Ptr, i:Size_T, xy:Double Ptr)
End Extern

Function GVString:String(value:Byte Ptr)
	If value Then
		Return String.FromUTF8String(value)
	End If

	Return ""
End Function

Function GVNode:TGVNodeGeometry(n:Byte Ptr)
	Local node:TGVNodeGeometry = New TGVNodeGeometry
	node.name = GVString(agnameof(n))
	node.id = GVString(bmx_gv_id(n))
	node.label = GVString(bmx_gv_label(n))
	bmx_gv_node(n, node.x, node.y, node.width, node.height)
	Return node
End Function

Function GVEdge:TGVEdgeGeometry(e:Byte Ptr, source:String)
	Local edge:TGVEdgeGeometry = New TGVEdgeGeometry
	edge.source = source
	edge.target = GVString(bmx_gv_head(e))
	edge.id = GVString(bmx_gv_id(e))
	edge.label = GVString(bmx_gv_label(e))
	edge.hasLabelPosition = bmx_gv_edge_label(e, edge.labelX, edge.labelY)
	edge.splines = New TGVBezier[Int(bmx_gv_route_count(e))]
	For Local i:Int = 0 Until edge.splines.Length
		Local path:TGVBezier = New TGVBezier
		Local count:Size_T = bmx_gv_route(e, Size_T(i), path.hasStartArrow, path.startX, path.startY, path.hasEndArrow, path.endX, path.endY)
		path.points = New Double[Int(count) * 2]
		If count Then
			bmx_gv_route_points(e, Size_T(i), Varptr path.points[0])
		End If

		edge.splines[i] = path
	Next

	Return edge
End Function
