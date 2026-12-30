# Text.Graphviz

Use the bundled Graphviz engines to lay out a graph described in DOT. Choose
`dot` for a ranked workflow or dependency graph, or `neato` for a spring
layout. You can render an [SVG](examples/example_01.bmx) or use the
[geometry directly](examples/geometry.bmx) in a diagram editor. Neither
requires MaxUI, a Graphviz executable or a parser for Graphviz output.

## Bundled version

Text.Graphviz 1.04 embeds [Graphviz 16.1.3](https://gitlab.com/graphviz/graphviz/-/releases/16.1.3)
under the [Eclipse Public License 2.0](graphviz/COPYING). The BlitzMax API
is unchanged. Rebuild applications that statically link the module.
If you call the C API directly, the output length passed to `gvRenderData`
is now a `Size_T`. The bundled plugins use Graphviz plugin ABI 8.

Layout coordinates can change between releases, even with a fixed seed.
Save node positions separately if an application must preserve a particular
arrangement. Use `nop2` for routing nodes with specified positions.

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

## Unicode labels

Supply labels as ordinary BlitzMax strings. Graphviz measures a whole text
span containing non-ASCII characters with DirectWrite on Windows, Pango
on Linux or the existing Quartz engine on macOS. This lets the system
shape mixed scripts, combine accents and find fallback fonts. Windows and
Linux retain the bundled metrics for ASCII-only spans.

Linux loads `libpangocairo-1.0.so.0` at runtime. No display server or Pango
development headers are required. If native measurement is unavailable,
Graphviz estimates advances per Unicode character. This fallback cannot
shape complex scripts. Install fonts covering your labels on the machine
performing the layout. SVG viewers may substitute different fonts.

For custom rendering, measure the label in your own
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

For a force-directed layout, choose an adjustment strategy with the DOT
`overlap` attribute. For example, this graph uses `sfdp` with up to 250
Prism iterations.

```blitzmax
SuperStrict
Framework BRL.StandardIO
Import Text.Graphviz

Local context:TGVGraphviz = New TGVGraphviz
Local graph:TAGraph = TAGraph.FromString("""
    graph {
        graph [overlap=prism250, sep="+4"]
        node [shape=box]
        Editor -- {Parser Preview History}
        Parser -- {Diagnostics Index}
    }
    """)
Try
    If Not graph Or context.Layout(graph, "sfdp") <> 0 Then Throw "Layout failed"
    Print context.ToSvg(graph)
Finally
    If graph Then graph.Free()
    context.Free()
End Try
```

| DOT value | Behaviour |
| --- | --- |
| `prism` | Adjust neighbouring nodes to reduce overlaps, with up to 1000 refinement passes. |
| `prismN` | Limit refinement to N passes. `prism0` requests initial scaling only. |
| `scale` | Expand the entire layout uniformly, preserving relative placement. |
| `voronoi` or `false` | Use the existing Voronoi cell adjustment in this bundled build. |
| `true` | Allow overlaps. |

Prism uses the Delaunay neighbours found during Graphviz's Voronoi sweep.
No additional triangulation library is needed. It is useful when uniform
scaling leaves large empty spaces, at the cost of extra layout time.
Try `neato` or `sfdp` to compare strategies. Ranked engines such as `dot`
have their own spacing rules. A limited iteration budget may leave
intersections. Shrinking the distances between centres while keeping labels
at their original size can also reintroduce overlap.

## Compare layout performance

Build [tests/benchmark.bmx](tests/benchmark.bmx) in release mode and
redirect its CSV output to a file. Run it several times on the same machine.
Each row times DOT construction, parsing, placement, geometry extraction
and graph cleanup. Edge routing is disabled. Patterns 0, 1 and 2 are a
branching tree, a star and a chain with cross-links. The largest cases
use 384 nodes with `neato` and `sfdp`.

The `pairs` column counts intersecting boxes in Graphviz coordinates.
The `fitted_pairs` column counts intersections after scaling the centres
into a 1200 by 700 area while retaining original box sizes. This illustrates
what happens when a view is too small, before any UI-specific adjustment.
Overlap counting is outside the timed section.
