# Text.Graphviz

Use the bundled Graphviz engines to lay out a graph described in DOT. Choose
`dot` for a ranked workflow or dependency graph, or `neato` for a spring
layout. You can render an [SVG](examples/example_01.bmx) or use the
[geometry directly](examples/geometry.bmx) in a diagram editor. Neither
requires MaxUI, a Graphviz executable or a parser for Graphviz output.

## Read a layout

```blitzmax
SuperStrict
Framework BRL.StandardIO
Import Text.Graphviz

Local context:TGVGraphviz = New TGVGraphviz
Local graph:TAGraph = TAGraph.FromString("digraph { Draft -> Review [id=submit] }")
Local view:TGVGeometry
Try
    If Not graph Then Throw "Invalid DOT"
    If context.Layout(graph, "dot") <> 0 Then Throw "Layout failed"
    view = graph.Geometry()
Finally
    If graph Then graph.Free()
    context.Free()
End Try

For Local node:TGVNodeGeometry = EachIn view.nodes
    Print node.name + " at " + node.x + ", " + node.y
Next
```

For a single node, call `graph.NodeGeometry("Draft")` while the layout is
active. Lookups use the DOT name, so changing the display label has no
effect. Unknown names and missing layouts return Null. Both accessors copy
the geometry. Editing those copies has no effect on the graph.

## Draw nodes and edges

All lengths are in points (72 per inch). X increases to the right and Y
increases upwards. To draw into a top-left viewport, subtract `view.minX`
from each X and subtract each Y from `view.maxY`. Apply the same scale to
both axes, node dimensions, control points and arrow tips. The layout size
is `maxX - minX` by `maxY - minY`, before renderer margins.

* Node positions are centres. Subtract half the width and height from the
  converted centre to place a rectangle.
* Each edge gives the source and target node names. Supply distinct DOT
  `id` attributes to associate parallel edges with application records.
  Traversal order can differ from input order.
* Draw each spline separately. Move to the first X/Y pair, then consume
  six numbers per cubic segment (two controls and one endpoint). A graph
  using `splines=none` can have edges with no paths.
* Draw arrowheads separately using `hasStartArrow` and `hasEndArrow`.
  The stored tips extend beyond the clipped curve. Check `hasLabelPosition`
  before using `labelX` and `labelY`. Labels are raw DOT attributes,
  including any escapes or markup.

If the bundled font metrics lack a character, Graphviz may estimate its
width using a space. For custom rendering, measure the label in your own
font and supply DOT node attributes such as
`shape=box fixedsize=true width=1.5 height=0.5`. DOT takes those dimensions
in inches. The geometry API returns them in points.

## Reuse and cleanup

A context can lay out multiple graphs. Each graph has at most one active
layout. Calling `Layout` again replaces it, including when switching
contexts. Check for a zero result before reading or rendering. Use the
context that owns the current layout for output, including `Prettify`.

* `graph.FreeLayout()` releases the layout and keeps the parsed graph.
  `context.FreeLayout(graph)` does this only for a layout it owns.
  `graph.Unflatten()` also drops the layout before changing the graph.
* `graph.Free()` releases its layout and closes the graph.
* `context.Free()` releases all its layouts before closing the context.
  Open graphs can be laid out again with another context.

Cleanup calls are safe to repeat. Prefer explicit cleanup in a `Finally`
block. The native handles are borrowed. Closing them directly bypasses
the binding's ownership tracking. Keep Graphviz calls serialised.

## Reduce overlap

For force-directed layouts, try `graph [overlap=scale]` in the DOT input.
This expands the layout to separate node boxes while preserving their
relative arrangement. The bundled build supports this option without a
triangulation library. Allow enough space when drawing the result.
Shrinking the distances between centres while keeping labels at their
original size can introduce overlaps again.
