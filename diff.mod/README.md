# Text.Diff

Compare two strings or two arrays of lines without a UI or filesystem dependency. The module wraps the Diff Template Library (DTL) and returns BlitzMax values. It uses exact UTF-16 line contents, including whitespace, tabs and embedded NULs.

## Find changed lines

Use `DiffText` to compare documents. Use `DiffLines` if you already have
arrays of lines or need to compare presentation as well as text.

```blitzmax
SuperStrict
Framework Text.Diff
Import BRL.StandardIO

Local diff:TLineDiff = DiffText("a~nb~nc", "a~nB~nc~nd")
For Local block:SDiffChange = EachIn diff.changes
    Print "At original index " + block.before + " replace " + block.beforeCount + " lines with " + block.afterCount
Next
```

The first block replaces `b` with `B` at index 1. The second inserts `d`
at index 3, just past the end of the original. Use `block.before` and
`block.after` for source lookups. Use `block.row` to position a selection
in a side-by-side viewer. These indices can differ after an insertion.

- `DiffText` accepts CR, LF and CRLF as line separators. A final separator adds a trailing empty line. The empty document contains zero lines. Use `DiffSplitLines` to get the same indexing.
- `DiffLines(before, after)` compares arrays as given. A third argument can supply a function taking two zero-based line indices and returning whether the matched lines have equivalent metadata. Returning false marks that row modified without changing the text alignment.
- `rows` lists aligned `SDiffLine` values. The `before` and `after` indices are zero-based, with -1 for a gap. Each row has an `EDiffKind` of Equal, Added, Removed or Modified. Adjacent deletions and insertions are paired in order. The totals `additions`, `removals` and `modifications` count these displayed rows.
- `changes` groups contiguous changed rows, starting at `row` for `count` rows. Each block has two source spans given by `before`, `beforeCount`, `after` and `afterCount`. A zero-length span indicates an insertion point. Each row's `change` is the index of its block or -1 for equal rows.
- `TLineDiff.EditScript(before, after)` returns the underlying operations on line arrays. Consume an original line for -1, both for 0 and a new line for +1.

## Intraline ranges

`DiffSpans(before, after, beforeBreaks, afterBreaks)` compares the tokens between successive boundary flags. Each boundary map is a byte array of length `text.Length + 1` with nonzero entries at token boundaries. Both ends are implicit. Use identical segmentation rules on both sides. For example, use `Text.Unibreak` for Unicode grapheme clusters or substitute `UnibreakWordBreaks` for whole words.

```blitzmax
SuperStrict
Framework Text.Diff
Import Text.Unibreak
Import BRL.StandardIO

Local a:String = "red cats", b:String = "red cars"
Local spans:SDiffSpan[] = DiffSpans(a, b, UnibreakGraphemeBreaks(a), UnibreakGraphemeBreaks(b))
For Local span:SDiffSpan = EachIn spans
    Print a[span.before..span.before + span.beforeLength] + " -> " + b[span.after..span.after + span.afterLength]
Next
```

The example prints `t -> r`. Using word boundaries instead produces
`cats -> cars`. Supply a boundary map of exactly `text.Length + 1` bytes
even for empty text. An incorrect length raises a String exception.

Each span covers a contiguous edit with zero-based UTF-16 offsets and lengths. An insertion has `beforeLength = 0`, a removal has `afterLength = 0` and a replacement has nonzero lengths on both sides. `kind` is Added, Removed or Modified respectively. Unchanged tokens separate edits. The line comparison API does not import a Unicode provider.

## Three-way comparisons

`DiffThreeWay(ancestor, left, right)` compares two versions against a common ancestor. Use `New TThreeWayDiff(ancestorLines, leftLines, rightLines)` for arrays such as words or custom tokens. Three optional equality callbacks can compare metadata for equal tokens, in ancestor–left, ancestor–right and left–right order.

The ordered `regions` partition all three inputs. Each `SMergeRegion` has zero-based `baseStart`, `leftStart`, `rightStart` offsets and corresponding `baseCount`, `leftCount`, `rightCount` lengths. A zero count describes a gap. To compose a result, choose the indicated source span for each `EMergeKind`.

| Kind | Source |
| --- | --- |
| Unchanged | Either side |
| LeftOnly | Left |
| RightOnly | Right |
| Identical | Either side, once |
| Conflict | Ask for a decision or compare more finely |

`conflicts` counts conflicting regions. Regions can be adjacent. The algorithm walks both edit scripts in ancestor order. Edits to neighbouring ranges are independent. Competing insertions at the same position and edits inside a deleted range overlap. No conflict marker strings are generated.

### Combine independent edits

In this example the two revisions edit adjacent lines. The left revision
changes the title and the right changes the colour. The program refuses
to publish a partial result if any region needs manual resolution.

```blitzmax
SuperStrict
Framework BRL.StandardIO
Import Text.Diff

Local original:String[] = ["Title", "Blue"]
Local left:String[] = ["Heading", "Blue"]
Local right:String[] = ["Title", "Green"]
Local review:TThreeWayDiff = New TThreeWayDiff(original, left, right)
If review.conflicts Then Throw "Resolve conflicting regions before merging"

Local merged:String[]
For Local region:SMergeRegion = EachIn review.regions
    If region.kind = EMergeKind.RightOnly Then
        merged :+ right[region.rightStart..region.rightStart + region.rightCount]
    Else
        merged :+ left[region.leftStart..region.leftStart + region.leftCount]
    End If
Next
Print "~n".Join(merged)
```

This prints `Heading` followed by `Green`. When both versions change the
same line, compare the conflicting region again using word or grapheme
arrays if you need finer resolution. Choose the output line ending when
joining the result. Splitting a document discards the separator style.

## Running comparisons

Comparisons run synchronously. DTL uses the Wu–Manber–Myers–Miller sequence comparison algorithm. Time and working memory depend on how different the inputs are. The native adapter interns lines as integer tokens and releases the engine before returning.

For an editor, compare immutable strings or [buffer snapshots](../buffer.mod/README.md)
on a worker and check that the document is still current before displaying
the result.

Run both checks from this module directory. The line tests use Text.Unibreak.

```sh
bmk makeapp -r -t console -x tests/lines.bmx
bmk makeapp -r -t console -x tests/merge.bmx
```

See the [console example](examples/example_01.bmx) and [DTL licence](dtl/COPYING).
