# BOO-to-PDF fidelity research and decision log

Started 2026-12-19 on the fork's `feature/macos-batch-pdf` branch.
This is a living engineering record for the IBM manual conversion project,
not a specification of the BOO format.

## Goal and scope

Produce faithful, readable, searchable PDFs of the local IBM manual
collection for preservation and everyday reference, using Geist on an Intel
MacBook Pro. Keep original BOO files untouched. The direct export is a
one-time conversion utility, but any proven improvements to decoding and
document semantics should be useful to other Geist consumers as well.

Keep the feature branch independent of `main`; do not merge without explicit
approval. Preserve normal reader behavior and existing export paths. Do not
commit third-party BOO files, reference PDFs, screenshots, full traces or
converted manuals. Only the existing redistributable `packet.boo` fixture
may be used in repository tests requiring a real BOO file.

## Decisions (2026-12-19)

| ID | Decision | Rationale |
| --- | --- | --- |
| D01 | Reuse the native macOS reader's `GBBookPrintJob` and PDFKit for direct PDF export. | Small, practical proof of concept; avoid maintaining a second rendering engine. |
| D02 | Preserve all indexed source topics, not just entries in the published TOC. | Nested topics can contain essential material. |
| D03 | Keep source-defined text figures, frame rules, anchors and captions associated in semantic HTML. | A figure is a document structure, not just coincidentally adjacent rendered text. |
| D04 | **Investigate the source before further pagination-specific corrections.** | PDF consumers must not reconstruct semantics that may already be encoded in BOO or discarded upstream. |
| D05 | Treat original IBM hardcopy PDFs and BookManager display output as separate reference types. | They may derive from the same authoring source through different publication paths; printed page layout is not automatically present in BOO. |
| D06 | Establish fidelity first, then choose reasonable print presentation. | Readability, intact content and source geometry outrank matching the original PDF page count exactly. |
| D07 | Maintain this log as work progresses; promote only verified byte-level format findings to [the canonical BOO specification](boo-spec/boo-spec.adoc). | Keep evidence, decisions, hypotheses and outstanding questions distinct. |

D04 supersedes the proposed next step of detecting individual terminal
screens from horizontal border characters in the macOS PDF paginator. Do
not implement that approach without reconsidering it after the source
investigation. If source records have no explicit screen-level semantics,
a presentation-only heuristic may be considered separately, with evidence
of its limitations and approval before adoption.

## Working baseline

The feature branch already has a functioning single-book export, with
selectable text, generated contents, coverage of unlisted topics, wide-page
handling, and graphical figure protection.

- Commit `2bf3df79eb2f5a707af6d4570b2b4cdc932538ed` includes all indexed
  topics, including those omitted from the published TOC.
- Commit `fb7b7a37f88085ee1c34a3438db003a57d8874b6` introduces the V5 text
  figure grouping. It wraps the existing figure anchor, frame rules, body
  and caption in native HTML. The underlying IR and Markdown fallback are
  unchanged. The paginator protects page-sized text figures but allows
  taller text figures to break rather than shrinking them to a single page.
- V5 is the retained baseline, not a completed fidelity fix. Do not discard
  the working export or introduce new PDF workarounds while investigating.

### Prior test results

Results reported by the Mac user unless explicitly marked as visual review.

| Test | Result |
| --- | --- |
| packet V2 | 296 pages (125 portrait, 171 landscape); wide example found |
| packet V3 | 298 pages (125 portrait, 173 landscape); audio-frequency graphic and caption together on PDF page 23 |
| Ten local IBM BOO manuals | 10/10 exported successfully; no warnings reported |
| GG24-3442-02 source catalog | 262 indexed topics, 194 TOC entries, 68 unlisted topics included |
| GG24-3442-02 V4 | All three nested-topic checks passed |
| GG24-3442-02 V5 | All three nested-topic checks passed |

The V5 HTML renderer synthetic checks and portable pagination and topic
coverage checks passed in the development environment. The native build and
V5 PDF smoke check were run on the Intel Mac; a full CTest run was not
verified in the development environment. Re-run the packet graphical
regression on subsequent source/rendering changes.

## Reproducible comparison: GG24-3442-02

The private BOO and supplied IBM reference PDF, plus V4/V5 exports, were
available for local visual inspection. The SHA-256 values identify the exact
files reviewed; none of these files should be checked into Git.

| Local filename | SHA-256 |
| --- | --- |
| `GG24-3442-02.boo` | `7996606d33afce00ee871d5b651e1cfaa8942a13839c4e8429b3ad1f54e37a1d` |
| `GG24-3442-02.pdf` (reference) | `47d601acbb1d123bd893fe06ac1de1260b5381420fd4c7559c9e2bf84e2da93f` |
| `geist-tcpip-v4.pdf` | `562b6597f813c25b08bb302cb7c59d1358d24396ae780a8e9e1e50421411a489` |
| `geist-tcpip-v5.pdf` | `c8b766819db1b3fb97cf0da1c09783f20951bc3ec705d29cb7fe1f0679467e20` |

### Observations from the actual PDFs

All page numbers are one-based PDF page positions, not footer page numbers.
Page counts and orientations were measured from the PDFs; selected pages
were rasterized and visually inspected.

| | IBM reference | V4 | V5 |
| --- | ---: | ---: | ---: |
| Pages | 324 | 826 | 849 |
| Portrait | 324 | 250 | 250 |
| Landscape | 0 | 576 | 599 |
| Figure 80, first screen begins | 123 | 303 | 313 |
| Figure 81, first screen begins | 125 | 310 | 320 |

- Figure 80 (Default Keyboard Mapping, heading 4.3.2.1): the IBM reference
  shows three screens together on PDF page 123 (printed page 99).
  V5 spans PDF pages 313-316, with page breaks through individual screens;
  the caption is on page 316. The first screen has the same visible
  mid-screen break in V4 (page 303) and V5.
- Figure 81 (Display VTxxx Keyboard Map, heading 4.3.3.1): the IBM reference
  shows two screens on PDF page 125 (printed page 101). V5 spans pages
  320-322, with the caption on page 322. Figure 82 (continuation) also spans
  multiple pages in V5.
- V5 preserves visible fixed-column alignment in these examples, but adds
  23 pages overall compared with V4. A changed page count alone is neither
  proof of improvement nor proof of missing content.
- The PDFKit smoke check reported the following first text hits. These
  locate regression strings, not necessarily their visibly painted
  positions: clipped source PDF text can still be returned by extractors.
  Visual comparison remains necessary.

| PDFKit smoke check phrase | V4 | V5 |
| --- | ---: | ---: |
| Help for 3270 Keyboard Mapping | 303 | 313 |
| Display VT Keyboard Map | 310 | 320 |
| PAGESCROLL | 237 | 247 |

### What source code and the existing specification establish

- The published specification already identifies `SRFIG<id>` and
  `SREFIG` as figure boundaries, `CZ OFF FIG` and other reflow controls,
  display-line framing, `CFONT` column spans, and box-drawing glyphs.
  See [markup](boo-spec/markup.adoc), [logical controls](boo-spec/logical-controls.adoc)
  and [encoding](boo-spec/encoding.adoc). These are not new discoveries from
  GG24-3442-02.
- The source figure IR (`src/geist/detail/ir/figure_block_ir.hpp`) already
  models source spans, preformatted lines, cells, optional frame rules and
  captions.
- `src/lowering/figure_document_lowering.cpp` lowers a verbatim figure to
  separate anchor, optional frame rule, preformatted body, optional frame
  rule and caption blocks. V5 restores their association in
  `src/render/document_html_renderer.cpp` using the exact semantic origin
  labels from this lowering; it does not recover internal screen structure.
- `doc/html-styling.css` and `macos/BookPrintJob.mm` introduce web/print
  presentation choices, including monospace metrics, spacing, width-based
  orientation and page slicing. These must be distinguished from encoded
  BOO geometry.

This evidence does **not** establish that the BOO contains original
hardcopy font sizes, page boundaries, keep-together directives or explicit
terminal-screen divisions. The cause of the divergence from the printed
reference remains open.

## Research backlog (next work, in order)

| ID | Question / investigation | Evidence required |
| --- | --- | --- |
| R01 | What exactly does Figure 80 encode? | Verified topic/figure IDs; physical byte offsets, logical records, segments, token ranges, decoded controls and source display-line geometry for all three screens and caption. |
| R02 | Are the screens explicitly delimited, or only drawn in a single figure? | Compare source control sequences between and within screens, including blank lines, glyph junctions, nested regions and record boundaries. Include Figure 81/82 and contrasting examples. |
| R03 | Are there source display dimensions, font metrics, hardcopy or keep-together attributes? | Record book/topic properties, relevant controls and their observed values; distinguish column/style codes from physical typography. |
| R04 | Where is source information retained, transformed or lost? | Follow physical bytes through container records, layout/cells, figure source IR, DocumentIR, HTML and WebKit geometry. Record first divergent stage and demonstrate whether it is a defect or deliberate softcopy convention. |
| R05 | How does an actual IBM BookManager reader display this book? | Obtain a working reader (or a reliable BookServer view of the same edition) and compare structural regions, rows, style and width. If unavailable, record the limitation rather than treating PDF as a softcopy oracle. |
| R06 | Are the observed behaviors general? | Check other locally owned manuals, single and multi-screen figures, picture figures, rules, lists and ordinary preformatted examples. Record counterexamples. |
| R07 | What changes are justified? | Review findings, identify the earliest failing stage, and choose narrowly scoped changes; write failing regression tests before fixing. If no source information exists, agree on a consumer-side presentation policy separately. |

All R-items are open. In particular, do not infer a lost control merely
from the fact that a hardcopy PDF groups screens differently.

## R05 research update: independent IBM readers (2026-12-19)

IBM still lists original BookManager packages in its
[public download directory](https://public.dhe.ibm.com/ps/products/bookmanager/tools/).
These are candidate reference implementations, not yet tested locally.

| Candidate | Package in IBM directory | Published platform / role |
| --- | --- | --- |
| IBM Softcopy Reader 4.0 | [ilrjava.exe](https://public.dhe.ibm.com/ps/products/bookmanager/tools/ilrjava.exe) | Windows XP SP3, 7 or 10; Java-based reader |
| IBM Softcopy Reader for Linux | [ilrjaval.tgz](https://public.dhe.ibm.com/ps/products/bookmanager/tools/ilrjaval.tgz) | Linux distribution from 2007; investigate architecture and runtime requirements before installation |
| IBM Library Reader 2.0.2 | [ilrwinen.exe](https://public.dhe.ibm.com/ps/products/bookmanager/tools/ilrwinen.exe) | Windows 3.1, 95, 98, NT or 2000 |
| IBM Library Reader/2 | [ios2pen1.exe](https://public.dhe.ibm.com/ps/products/bookmanager/tools/ios2pen1.exe), [ios2pen2.exe](https://public.dhe.ibm.com/ps/products/bookmanager/tools/ios2pen2.exe) | OS/2 |
| IBM Library Reader for DOS | [idospenu.exe](https://public.dhe.ibm.com/ps/products/bookmanager/tools/idospenu.exe) | DOS |

IBM's [Softcopy Reader product documentation](https://www.ibm.com/support/pages/ibm-softcopy-reader)
advertises whole-book printing, while its
[z/OS V1R12 Information Roadmap](https://publibfp.boulder.ibm.com/epubs/pdf/e0z2c1b0.pdf)
recommends printing only selected topics from BOO for hardcopy quality,
rather than treating BOO printout as equivalent to the separately produced
PDF. The two statements are compatible: availability of a print function
does not establish print fidelity. See IBM's
[Windows 4.0 installation prerequisites](https://www.ibm.com/support/pages/ibm-softcopy-reader-windows-v40-0)
and [older Windows reader documentation](https://www.ibm.com/support/pages/ibm-library-reader-windows)
for supported historical environments.

Proposed first experiment: install Softcopy Reader 4.0 in an isolated
Windows 10 VM (IBM lists it as supported), open the exact private
GG24-3442-02 BOO, record the software version and display settings, inspect
Figures 80-82 interactively, then print the topics and try whole-book print
to a PDF printer. Compare row geometry, the figure/caption relationship,
content coverage, image support, selectable text, and pagination against
Geist and the IBM reference PDF. Use a read-only copy of the source and
avoid exposing an unsupported guest to the internet. Record the results
before considering batch automation. The downloads were located and
listed, not executed or validated; this proposal awaits local testing.

Another lead is Kevin Bowling's [boo2pdf](https://github.com/kev009/boo2pdf).
Its [original project description](https://ps-2.kev009.com/boo2pdf/)
states that it used IBM's Linux Softcopy Reader libraries to produce HTML
and images, then HTMLDOC for PDF creation. This is a potentially useful
independent BOO decoding reference and batch-conversion starting point,
not an independent print-layout implementation. The old web service is
discontinued; the author reports missing legacy image conversions and
incomplete internal-link/heading handling. The
[ArchiveTeam format entry](https://fileformats.archiveteam.org/wiki/IBM_BookManager_book)
notes the dependency on 32-bit Linux native libraries. The original
project also identifies IBM's Book Graphics Conversion Utility
(TransMogrifier) as an option for older graphics. Do not modify archival
BOO originals with it; investigate separately on copies if needed.
The wrapper's present buildability and compatibility are unverified.

R05 remains open: finding software is not the same as establishing a
working reference, and neither IBM softcopy printout nor HTMLDOC output
should be assumed to reproduce IBM's original hardcopy layout.


## LSSM Bookreader 1.0 alternative evaluation (2026-12-20)

Joe pointed out the new [Large Scale Systems Museum Bookreader release](https://www.lssmuseum.org/software/bookreader).
The supplied source archive matches the published SHA-256:
`22085907d94f41cc740707741004f6c8443dbe7b464c4c25d53ae3c8367f067d`.
Its BSD-licensed C implementation includes headless `boo2pdf`, `boo2text`
and `boo2dump`. PDF output is native Cairo/Pango with outline, internal
links, native bitmap/GDF and GIF support; GTK is not needed for the tools.
The included BOO-FORMAT.md claims comparison against IBM Softcopy Reader 3.7
on 4,700+ real books, not independently reproduced here. The release archive
does not contain the test directory referenced in the README.

Revised project priority agreed in discussion: completeness, meaning,
searchability, and reliable batch processing matter more than original
pagination, typography or visual polish. Keep BOO as archival master; PDF
is an access derivative. No decision to switch converters until sample
PDFs are verified.

**Executed checks:** manually compiled unmodified C decoder and CLI sources
for boo2text and boo2dump (GCC, no GUI/PDF dependencies). Both ran on the
same private TCP/IP BOO identified by hash above. Raw text and structured
dump returned exit 0 with no diagnostic stderr; topics 0..262 (0 is book
metadata) were emitted. A small C audit using boo_topic_lines and
boo_word_errors found 262 nonempty book topics, 26,918 raw display/control
lines, zero topic failures and zero unknown-token errors. Both text and
structured dump contain all three previous regression strings; topic IDs
4.3.2.1, 4.3.3.1 and 4.2.4.1 are confirmed. The picture scan returned
22 complete native bitmap decodes, 0 partial/failed/other and no vectors,
and the structured dump contains 22 nonzero-image blocks. These checks
demonstrate decoder coverage for a single book, not accuracy of PDF paint.
Full make tools failed in the development environment for missing Cairo,
Pango, GLib and GdkPixbuf development headers; no LSSM PDF has been verified.

**Source review cautions:** boo_open rejects versions other than 1.2 and
code pages other than 500. Unknown tokens increment boo_word_errors but
are skipped; CLI PDF rendering continues past a null topic loader without
reporting it, and failed standalone picture rendering may leave only the
caption. The format document states that some GDF orders (e.g. arcs,
patterns, line styles) are skipped. PDF preformatted text shrinks to fit
portrait US Letter within a 4-9 point range, and is still pageable by line;
very wide examples may exceed the width at its minimum font size. Keep
optional heuristic table reconstruction disabled initially. Success return
code alone is insufficient for a content-conservation guarantee.

**Proposed next experiment:** build tools on Ubuntu with build-essential,
pkg-config, libcairo2-dev, libpango1.0-dev, libgdk-pixbuf-2.0-dev,
libglib2.0-dev, using make tools. Run build/boo2pdf on GG24-3442-02 with
a fresh output path, compare the PDF with Geist V5 and the reference, then
test old and graphics-heavy books and the redistributable packet fixture.
Use boo2dump --scan-pictures and decoder diagnostics; inspect geometry and
text extraction, not merely return status. If satisfactory, choose a
resumable validated batch workflow on Linux; retain Geist as a fallback
and independent comparison. No third-party code or book data committed.


### First LSSM PDF result (2026-12-20)

Pete supplied the PDF produced locally from the same TCP/IP test manual
(GG24-3442-02); he reported very fast conversion, without a measured elapsed
time. PDF SHA-256: 2821c661f8e14bbc1ed4b541e2bdf99a43941e15b8a56869a6277608152cc2c7.
Independent PyMuPDF inspection of the supplied derivative and IBM reference:

| Metric | IBM reference | Geist V5 | LSSM 1.0 |
| --- | ---: | ---: | ---: |
| Pages | 324 | 849 | 318 |
| Portrait pages | 324 | 250 | 318 |
| Landscape pages | 0 | 599 | 0 |
| File size | 1,173,024 B | ~19 MB | 1,606,371 B |
| Outline entries | 213 | not measured here | 262 |

LSSM has extractable text on every page, 1,561 internal link annotations
with in-range destination pages, and 22 page-image references across 20
pages, consistent with the earlier 22 decoded bitmap blocks. The reference
also has images on 20 pages but uses 54 references, so reference counts are
not a direct image-content comparison. No extracted text block bbox exceeded
the page boundary by more than one point. This is a geometry check, not
proof of absence of clipping or overlap. Outline count is consistent with
262 source topics but does not by itself establish correct topic coverage.
All three previous regression strings are present: PAGESCROLL on PDF page
109, Help for 3270 Keyboard Mapping on page 124, and Display VT Keyboard Map
on pages 126-127. Rendered pages 124-127 visually show readable fixed-width
screen examples and Figure 80/81 captions, with some screen frames split
across page boundaries. This is acceptable for the revised access goal;
we have not performed exhaustive character/graphics equivalence testing.

**Recommendation:** promote LSSM to leading candidate for the one-time
collection conversion, not yet an approved replacement. Repeat the earlier
10-book test, include older formats and graphics-heavy/unsupported cases,
and measure conversion times, decoder diagnostics, topic/image coverage,
searchable text and PDF geometry before collection-wide processing. Keep
original BOO files and Geist available for independent comparison and
fallback. No functional changes or manual data committed.


### Collection-wide LSSM batch results (2026-12-20)

Pete elected to run the unmodified 1.0 CLI tools over the collection on
TrueNAS, outside the original synced source directory, before broad
fidelity validation. The Python batch wrapper captured per-book stdout,
stderr, exit codes, picture scan counters, SHA-256 hashes, output sizes,
PDF page counts where pdfinfo was available, and resumable JSON/CSV audits.
Concurrency was increased from one to eight and then sixteen independent
book jobs (no changes to the LSSM decoder). Four supplied CSV reports were
reviewed, keyed by source filename and taking the latest row. Final report
20261220T214830.689297Z.csv contains all 20,374 unique source names; 5,772
were resumed/skipped and are included in these status totals:

- 20,340 OK; 25 REVIEW; 9 FAILED; no conflicts. 20,365 PDFs published
  (99.956% of inputs); OK is not proof of content fidelity.
- Source bytes: 24,825,606,144; output PDF bytes: 44,831,374,626.
  9,808,119 counted pages across 20,360 PDFs; five initial PDFs lack
  pdfinfo measurements. Median counted PDF 282 pages, largest 8,929.
- Picture scans: 399,877 complete bitmaps, one partial (SX41-9868-00),
  zero completely failed bitmaps, 21,018 decoded vectors, 26 failed vector
  decodes, 16 other picture entries. Seven books failed the scan entirely.
  These are decoder resource counts, not proof of PDF paint completeness.
- 13 revisions of SC34-3164 (-04 through -16) each have two failed vectors.
  Six other-format warnings may be benign (S85F-1676-00, SH19-4054-00,
  SH45-5543-01, SH45-5544-01, SH45-5565-01, SH45-5584-01).
- Five review rows stem solely from pdfinfo being unavailable at the time
  of the initial test; validate published PDFs without reconversion.
- Seven conversion failures also fail the independent scan (exit 1 for
  both, ~7-8 ms conversion), suggesting an early decoder/opening issue;
  two SX33-6104 revisions (-30 and -31) pass the picture scan but fail PDF
  export after ~17 s. Exact causes require their per-book stderr logs.

Next: review individual logs, check the five initial PDFs, investigate one
representative SC34-3164 revision and the partial bitmap, then sample paired
original IBM PDFs by publication/revision, including typical, very small
and very large documents, and graphics/table-heavy examples. There are 64
one-page outputs, which may be legitimate but merit a sample. The converted
collection remains an access derivative; retain original BOO files. No
manuals or reports containing private collection data are committed here.


### Failure log review (2026-12-20)

All nine failed conversion logs supplied and inspected. Seven (GC09-1281-02,
GC09-1331-00, GC34-5071-01, SA38-0092-00, SA38-0098-00, SC09-1264-03,
SC34-5072-01) report `unsupported book format version` in both commands.
In LSSM 1.0 src/core/boo.c, boo_open compares root+0x10 against bytes
40 f1 4b f2 (EBCDIC space + 1.2); the actual values in these seven inputs
are not known yet. Do not bypass the version check; examine source headers
and determine layout compatibility first. Two books SX33-6104-30 and -31
report `PDF error: input string not valid UTF-8` from Cairo, with successful
picture scans and zero picture resources. Source review: src/core/pdf.c
uses clean_text/g_utf8_make_valid for text layouts but passes book metadata
and topic outline titles directly to Cairo. These are possible sites of
invalid UTF-8, not confirmed root causes. Need the two source books to
reproduce and locate the offending string; no sanitizing or render-only
fix before determining whether a decoding defect is responsible.

Recommendation: preserve the nine BOOs, check for paired original PDFs,
inspect header bytes and reproduce UTF-8 errors separately. No code changes.


### Targeted fidelity sample (2026-12-20)

Ten deliberately selected batch derivatives and their corresponding BOOs
were supplied. Nine matching original PDFs were included; SH12-2231-00's
original PDF was absent. All ten source and derivative SHA-256 hashes
matched the final CSV. The unmodified LSSM 1.0 C decoder was independently
run on every topic, and its boo_topic_info title (or ID fallback) compared
sequentially against PyMuPDF outline entries. All 10,832 topics decoded
with zero reported unknown dictionary tokens or failed topic reads; every
outline title matched in sequence and destination page was in range.
This checks topic/index structure, not complete body semantics.

| Publication | Reference pages | LSSM batch pages | Topics | Source 5-word phrase coverage (screening) |
| --- | ---: | ---: | ---: | ---: |
| SC41-5801-04 | 1 | 1 | 1 | 100% |
| SA41-3137-00 | 73 | 61 | 27 | 90.52% |
| SC21-8077-02 | 436 | 411 | 395 | 92.63% |
| GG24-3442-02 | 324 | 308 | 262 | 92.67% |
| SC33-0328-01 | 311 | 640 | 861 | 90.42% |
| SC34-3164-12 | 82 | 122 | 93 | 87.66% |
| GC28-1757-09 | 700 | 677 | 1628 | 93.24% |
| SC26-9944-07 | 1266 | 1168 | 675 | 97.97% |
| SH12-2231-00 | not supplied | 550 | 1055 | 93.01% |
| SC34-4815-01 | 618 | 7018 | 5835 | 91.77% |

Phrase coverage is a heuristic only: Poppler pdftotext output, title/footer
and digit-only lines stripped from derivative, NFKC/casefold, join
line-ending hyphens, tokenize alphanumeric words; compare unique adjacent
5-word tuples from raw boo2text display lines (prefix L: with following
space) against derivative extraction. It ignores headings/control records
and punctuation; counts cannot be interpreted as percent text retained.
Reference-PDF phrase coverage varied from 65.50% to 94.78%, partly due to
printed index page references, table reading order, OCR/figure text, bullets
and other format differences. Specific missing phrase examples were checked.

Visual findings (physical PDF page numbers):
- One-page SC41-5801-04 really is a reference redirect; body preserved,
  printed copyright line not shown in derivative (present in BOO metadata).
- SA41-3137-00 reference p33 / derivative p29: sampled cable chart preserved.
- GG24-3442-02 reference pp123,125 / derivative pp120-123: readable 3270/VT
  screen examples, page breaks differ. Batch pagination differs from first
  locally supplied 318-page derivative (308 here); no assumption of identity.
- SC33-0328-01 reference p28 / derivative p29: sampled bar graph recognizable.
  Reference p29 / derivative p32 Figure 4 pie chart is rendered as angular
  polygons, with overlapping labels and title clipped. This is a confirmed
  graphics fidelity defect despite all 251 vector decodes recorded as OK;
  likely related to documented unsupported GDF orders (arcs/patterns), not
  yet isolated at byte level. Seven derivative pages have text block bbox
  beyond the page by >1 point; none found in the other nine derivatives.
- SC34-3164-12 failed native vector IDs 108/109, both have GIF aliases
  (271/284 bytes); reference p55 / derivative p83 icons visible, so warning
  does not prove omission. Sample table reference p4 / derivative p12
  preserves column relationships.
- GC28-1757-09 reference p60 / derivative p56 nested JCL example legible;
  SC26-9944-07 reference p674 / derivative p616 CREATE TABLE authorization
  content matches in inspected excerpt. Examples not exhaustively verified.
- SC34-4815-01 reference p601 / derivative p7002 Common Abend Codes screen
  visually present but raster in derivative; source is PICTURE 3. This
  explains missing search phrases that were extractable in reference; text
  only consumers may miss content unless they can inspect/OCR pictures.
  Topic pagination rather than lost topics accounts for much of the
  extreme page inflation; not a complete duplication audit.
- Some genuine source hyphens disappear in derivative text (take-back ->
  takeback, expected-length -> expectedlength, in-stream -> instream);
  one apparent missing For in a CL paragraph is present in PyMuPDF text
  blocks but moved by Poppler extraction order. Preserve original source
  and check critical code/syntax against original. No exhaustive textual
  identity or numerical validation claim.

Recommendation: useful for search and research, not certified replacements
for original PDF/BOO. Prefer original PDFs where available, keep BOO
archive, inspect original/source for high-stakes exact commands or vector
charts; optional OCR for image-only information if needed. Defer fixes to
actual research needs, report reproducible GDF issue to LSSM if desired.
No code or private manual data committed.

## Reproduction procedure

On the Mac, keep the existing working CMake configuration and build the
native reader and source investigation tools:

```sh
git checkout feature/macos-batch-pdf
git pull --ff-only
cmake --build build --target geist-boo-reader booinfo bootoc bootrace boorender -j 4
```

Use private local input and scratch output only. Candidate topic IDs from
the rendered headings are 4.3.2.1 and 4.3.3.1; confirm IDs with the TOC or
indexed-topic information before using them in trace commands.

```sh
book="/Volumes/Hobby/Computer Collection/IBM/AS400/POCManuals/GG24-3442-02.boo"
work=$(mktemp -d /tmp/geist-source-research.XXXXXX)
build/booinfo "$book" > "$work/book-info.txt"
build/bootoc "$book" > "$work/toc.txt"
# Replace with a confirmed topic ID if needed.
topic=4.3.2.1
build/bootrace "$book" "$topic" --all > "$work/figure80-source.txt"
build/boorender "$book" "$topic" --trace > "$work/figure80-trace.tsv"
build/boorender "$book" "$topic" --html > "$work/figure80.html"
```

The rendered-output trace is currently limited to TOC topics. If the target
is unlisted or any tool declines it, record that limitation and use the
indexed source/record diagnostic path rather than substituting a different
topic silently. Keep the exact command, revision, input hash, and any
warnings with local research results.

Existing export tests (use unique filenames; the exporter never overwrites):

```sh
reader="build/macos/Geist BOO Reader.app/Contents/MacOS/Geist BOO Reader"
"$reader" --export-pdf "$book" "$work/tcpip.pdf"
swift macos/check_tcpip_pdf.swift "$work/tcpip.pdf"
"$reader" --export-pdf tests/fixtures/packet.boo "$work/packet.pdf"
swift macos/check_packet_pdf.swift "$work/packet.pdf"
```

## Process for each subsequent change

1. Add a dated finding here with affected research ID, input identity,
   exact source location, reproduction command, observations and confidence.
   Explicitly identify which conclusions are inferred or still unresolved.
2. Locate the earliest stage responsible; distinguish a parsing/semantic
   defect from a missing format feature, CSS effect or output-only policy.
3. If there is a verified format discovery, update the canonical spec with
   minimal byte-level evidence (offsets, values, interpretation). Keep
   implementation decisions and uncertain hypotheses in this log.
4. Before a fix, create a synthetic test reproducing the source behavior
   and show that it fails against the old code. Keep existing tests and
   source provenance intact. Test unrelated figures, links, Markdown,
   HTML, topic coverage and the native reader as applicable.
5. Record the chosen change, rejected alternatives, test results, residual
   limitations and commit ID. If a check cannot run, explicitly mark it
   unverified. A PDF visual comparison is needed to claim a visual fix.
6. Commit and push each distinct workload to the feature branch only.
   Do not start collection-wide conversion until representative fidelity
   checks and remaining limitations have been reviewed.

## Change history

- 2026-12-19: Initial record of the V4/V5 baseline and source-first decision.
  Documentation only; no parser, renderer or PDF changes in this workload.
- 2026-12-19: Recorded R05 candidate original IBM readers, official printing
  documentation, and the historical IBM-library-based conversion lead.
  Reference software discovery only; no installation or functional changes.

- 2026-12-20: Recorded revised fidelity priorities and LSSM Bookreader 1.0
  decoder tests, compatibility and silent-loss risks; PDF comparison pending.
- 2026-12-20: First supplied LSSM TCP/IP PDF compared with reference and
  Geist V5; promising candidate, collection-wide conversion still pending.

- 2026-12-20: Reviewed completed LSSM collection batch audit; 20,365 PDFs
  published, targeted exception review and paired fidelity tests pending.

- 2026-12-20: All nine conversion failure logs reviewed; seven format
  version rejections and two Cairo UTF-8 failures, source investigation pending.

- 2026-12-20: Targeted fidelity audit on ten derivatives and nine references;
  strong topic coverage, confirmed vector pie rendering and text/search caveats.
