# Text.Diff

Compare two strings or two arrays of lines without a UI or filesystem dependency. The module wraps the Diff Template Library (DTL) and returns BlitzMax values. It uses exact UTF-16 line contents, including whitespace, tabs and embedded NULs.

```blitzmax
SuperStrict
Framework Text.Diff
Import BRL.StandardIO

Local diff:TLineDiff = DiffText("a~nb~nc", "a~nB~nc~nd")
For Local block:SDiffChange = EachIn diff.changes
    Print "At original index " + block.before + " replace " + block.beforeCount + " lines with " + block.afterCount
Next
```

- `DiffText` accepts CR, LF and CRLF as line separators. A final separator adds a trailing empty line. The empty document contains zero lines. Use `DiffSplitLines` to get the same indexing.
- `DiffLines(before, after)` compares arrays as given. A third argument can supply a function taking two zero-based line indices and returning whether the matched lines have equivalent metadata. Returning false marks that row modified without changing the text alignment.
- `rows` lists aligned `SDiffLine` values. The `before` and `after` indices are zero-based, with -1 for a gap. Each row has an `EDiffKind` of Equal, Added, Removed or Modified. Adjacent deletions and insertions are paired in order. The totals `additions`, `removals` and `modifications` count these displayed rows.
- `changes` groups contiguous changed rows, starting at `row` for `count` rows. Each block has two source spans given by `before`, `beforeCount`, `after` and `afterCount`. A zero-length span indicates an insertion point. Each row's `change` is the index of its block or -1 for equal rows.
- `TLineDiff.EditScript(before, after)` returns the underlying operations on line arrays. Consume an original line for -1, both for 0 and a new line for +1.

Comparisons run synchronously. DTL uses the Wu–Manber–Myers–Miller sequence comparison algorithm. Time and working memory depend on how different the inputs are. The native adapter interns lines as integer tokens and releases the engine before returning.

Run `bmk makeapp -r -t console -x tests/lines.bmx` from this directory. See [the example](examples/example_01.bmx) and [DTL licence](dtl/COPYING).
