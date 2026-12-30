SuperStrict

Import Text.Expat

Import "source.bmx"

Extern

	Rem
	bbdoc: Creates a native context using Graphviz defaults. Use TGVGraphviz for the bundled plugins.
	returns: A context to release with #gvFreeContext.
	End Rem
	Function gvContext:Byte Ptr()

	Rem
	bbdoc: Creates a native context with the bundled plugins.
	returns: A context to release with #gvFreeContext.
	End Rem
	Function bmx_gvc_new:Byte Ptr()

	Rem
	bbdoc: Closes a native context after its layouts have been released.
	param: Owned context handle. Never pass a borrowed TGVGraphviz handle.
	returns: The Graphviz error count.
	End Rem
	Function gvFreeContext:Int(handle:Byte Ptr)

	Rem
	bbdoc: Parses DOT into a native graph. Prefer TAGraph.FromString for automatic cleanup.
	param: Null-terminated UTF-8 DOT source.
	returns: A graph to close with the C function agclose, or Null on failure.
	End Rem
	Function agmemread:Byte Ptr(text:Byte Ptr)

	Rem
	bbdoc: Tests whether a native graph is directed.
	param: Open native graph handle.
	returns: Non-zero if the graph is directed, otherwise zero.
	End Rem
	Function agisdirected:Int(g:Byte Ptr)

	Rem
	bbdoc: Tests whether a native graph is undirected.
	param: Open native graph handle.
	returns: Non-zero if the graph is undirected, otherwise zero.
	End Rem
	Function agisundirected:Int(g:Byte Ptr)

	Rem
	bbdoc: Tests whether a native graph disallows parallel edges.
	param: Open native graph handle.
	returns: Non-zero if the graph disallows parallel edges, otherwise zero.
	End Rem
	Function agisstrict:Int(g:Byte Ptr)

	Rem
	bbdoc: Tests whether a native graph disallows parallel edges and self-loops.
	param: Open native graph handle.
	returns: Non-zero if the graph disallows parallel edges and self-loops, otherwise zero.
	End Rem
	Function agissimple:Int(g:Byte Ptr)

	Rem
	bbdoc: Modifies a native graph before layout. Use TAGraph.Unflatten for managed graphs.
	param: Open native graph handle.
	param: True to include outgoing edges to chain nodes when staggering leaves.
	param: Maximum stagger in ranks, or zero to disable staggering.
	param: Maximum invisible edges per chain of isolated nodes, or zero to disable chaining.
	End Rem
	Function bmx_graphviz_unflatten(g:Byte Ptr, doFans:Int, maxMinlen:Int, chainLimit:Int)

	Rem
	bbdoc: Computes a native layout. Release it with the C function gvFreeLayout before closing the graph.
	param: Native Graphviz context.
	param: Open native graph handle.
	param: Null-terminated layout engine name.
	returns: Zero on success or a non-zero error code.
	End Rem
	Function gvLayout:Int(gvc:Byte Ptr, g:Byte Ptr, layout:Byte Ptr)

	Rem
	bbdoc: Renders a native layout into a newly allocated buffer.
	param: Native Graphviz context.
	param: Graph laid out by this context.
	param: Null-terminated output format name.
	param: Address of a pointer that receives the buffer. Release it with #gvFreeRenderData.
	param: Receives the number of bytes written.
	returns: Zero on success or a non-zero error code.
	End Rem
	Function gvRenderData:Int(gvc:Byte Ptr, g:Byte Ptr, format:Byte Ptr, data:Byte Ptr Ptr, length:Size_T Var)

	Rem
	bbdoc: Releases a native render buffer.
	param: Buffer returned by #gvRenderData.
	End Rem
	Function gvFreeRenderData(data:Byte Ptr)
End Extern
