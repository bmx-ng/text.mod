# text.mod

Text utilities for BlitzMax NG.

## Editing and comparing documents

* [Text.Buffer](buffer.mod/README.md) edits large documents by line or
  UTF-16 offset and creates inexpensive snapshots for undo or background work.
* [Text.Diff](diff.mod/README.md) aligns two versions, finds changes within
  lines and classifies edits against a common ancestor for three-way merging.

These modules can be used independently. To review edits to a buffer, keep
a snapshot and compare it with the revised document using `DiffText`.
