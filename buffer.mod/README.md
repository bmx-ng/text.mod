# Text.Buffer

Use `TTextBuffer` to edit large documents without copying all the text on
every keystroke. You can look up lines by offset, replace ranges and keep
earlier versions for undo. The module uses BRL.StringBuilder and has no
graphics or MaxUI dependency.

## Replace a line

The following edit preserves the line ending between the first two lines.
The snapshot keeps the previous wording even after two edits.

```blitzmax
SuperStrict
Framework BRL.StandardIO
Import Text.Buffer

Local doc:TTextBuffer = New TTextBuffer("one~r~ntwo")
Local saved:TTextBuffer = doc.Snapshot()
doc.Replace(doc.LineStart(1), doc.LineEnd(1), "three")
doc.Insert(doc.Length(), "~nfour")
Print doc.Line(1)      ' three
Print saved.Line(1)    ' two
```

## Coordinates and edits

* `Length()` counts UTF-16 code units. `CharAt(pos)` returns a single unit. Callers choose grapheme boundaries when editing user-visible characters.
* `Read(first,last)`, `Replace(first,last,text)` and `Remove(first,last)` exclude the end. `Insert(pos,text)` accepts offsets through the document length. Invalid ranges throw before mutation.
* `LineCount()` includes the final empty line after a terminator. Empty text has one line. `LineStart(index)` and `LineEnd(index)` delimit the content returned by `Line(index)`, excluding CR, LF and CRLF. `LineAt(pos)` accepts the end offset. Both units of a CRLF belong to the preceding line, even at a piece boundary.
* `PreferredNewline()` selects CRLF if present, otherwise CR if present, otherwise LF. Edits preserve the supplied text literally.
* `Snapshot()` shares the immutable root in constant time. Pass `Snapshot(False)` to omit the cached flat string from long-lived undo entries. Each buffer can be edited independently. Use a separate snapshot for each reader. A buffer's read caches are mutable.
* `ToString()` materialises and caches a complete string until the next edit. Prefer range reads for interactive use.

## Compare a document with a snapshot

Save a snapshot before the edit, then use [Text.Diff](../diff.mod/README.md)
when you need a review. This example starts with an empty editor.

```blitzmax
SuperStrict
Framework BRL.StandardIO
Import Text.Buffer
Import Text.Diff

Local doc:TTextBuffer = New TTextBuffer
Local original:TTextBuffer = doc.Snapshot(False)
doc.Insert(0, "Welcome")
Local review:TLineDiff = DiffText(original.ToString(), doc.ToString())
Print original.LineCount()     ' 1
Print review.additions         ' 1
Print review.modifications     ' 0
```

An empty buffer has one line so the caret can sit at line 0, offset 0.
`DiffText` treats empty input as zero lines, so the first line is an addition.
Passing two arrays of lines to `DiffLines` instead preserves every array entry,
including an explicit empty string.

For undo, keep the snapshot and restore it by assigning `doc = original.Snapshot(False)`.
That leaves the saved version available for another restore. For background
comparisons, take the snapshots on the editing thread and pass them to the
worker. Build full strings on the worker if they are needed.

## Storage

An AVL tree joins immutable pieces referencing original or inserted strings. Leaves index line endings within at most 4,096 units. Branches cache length, height, piece count and line break totals with CRLF seam correction. Edits split and join trees, reconstructing the affected paths. Adjacent typing can coalesce into pieces up to 256 units. `Height()` and `PieceCount()` expose the current structure.

For P pieces, offset and line lookups cost O(log P) with bounded leaf work. Replacing a range costs O(log P + inserted length) plus bounded leaf work. Reading a range also pays for the output. A small surviving piece can keep its original source string alive. Long-lived snapshots also retain shared history. To compact explicitly, construct a new buffer from the current string and release older snapshots.

## Tests and measurements

From this module directory, run `bmk makeapp -r -t console -x tests/pieces.bmx`
to execute [pieces](tests/pieces.bmx) for differential checks against a plain string, mixed line endings, UTF-16 boundaries, snapshots and adversarial edits.

Build [buffer_benchmark](examples/buffer_benchmark.bmx) as a release console application. Each size runs three times with a fixed seed. It measures construction, 20,000 random two-unit insertions, 200,000 line/offset round trips, 20,000 two-unit deletions at the middle and 20,000 single-unit appends. The workloads run consecutively on the same buffer. Operation times are batch means in microseconds. Construction uses a millisecond clock so small inputs may show zero. Input generation and snapshot verification are outside the timed batches.
