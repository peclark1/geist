# Geist BOO Reader for macOS

This AppKit reader is a separate consumer of `libgeist`. It uses Objective-C++
to call the public C++ API and WebKit to display the same HTML and stylesheet
as the Qt reader. It builds only on macOS and does not need Qt.

## Build

```sh
cmake -S . -B build -DGEIST_BUILD_MAC_READER=ON
cmake --build build --target geist-boo-reader
```

The app is `build/macos/Geist BOO Reader.app`, with bundle identifier
`gent.cyber.geist-viewer`. `GEIST_BUILD_MAC_READER` accepts `AUTO` (the
default), `ON`, and `OFF`. The native target is included by default on macOS
and never added on other platforms. The build copies libpng and giflib and
their licence texts into the app, rewrites their Mach-O imports, and signs the
local bundle ad hoc. `LICENSE` and `THIRD-PARTY-NOTICES`, which carries the
acknowledgement for the Hershey font data inside libgeist, are bundle
resources. The system supplies AppKit, WebKit, and zlib.

Each open book has its own window, contents tree, URL handler, and WebKit
history. The app menu's Settings window controls the font family and contents
and topic sizes for all windows. The toolbar search scans all topics in the
current book; clearing it restores the contents tree.
File > Print Book renders every topic as paginated pages, puts the cover and
title pages first, replaces the BOO contents topic with a table of contents
showing the printed page numbers, and numbers every page after the cover and
title. Wide fixed-layout topics use landscape pages to preserve their columns.
The book is prepared before the system print dialog opens; large books may
take time.

## Experimental direct PDF export (local development build)

The native reader also accepts an explicit terminal-only mode that prepares
one book using the same `GBBookPrintJob` as File > Print Book, then writes the
PDF with PDFKit instead of opening the print dialog. It does not open the
normal reader window. Run the actual bundle executable in a logged-in macOS
desktop session, rather than using `open` or running via SSH:

```sh
reader="build/macos/Geist BOO Reader.app/Contents/MacOS/Geist BOO Reader"
"$reader" --export-pdf tests/fixtures/packet.boo /tmp/geist-packet.pdf
open /tmp/geist-packet.pdf
```

The output directory must already exist. Existing output files are never
overwritten. The initial paper size is US Letter, with landscape pages for
wide topics as in the existing print job. The command returns 0 on success,
1 on conversion or output errors, and 2 for incorrect arguments. A degraded
book is reported as a warning; review the resulting PDF for missing material.
The built-in print job supplies pagination, graphics supported by libgeist,
and a contents list with page numbers. Direct export does not add PDF
bookmarks or change the existing print job's hyperlink behavior.

Smoke test: verify that Preview opens the output, the page count matches the
terminal report, text can be selected, and the contents, illustrations and
wide fixed-layout pages are readable. Run the command again with the same
output to check that it fails without replacing the PDF; try a nonexistent
input and confirm it exits nonzero without producing an output file.
Open the app normally to confirm that interactive printing still works.

The packet fixture also exercises a known wide preformatted example (the
"Audio filtering and high-speed packet" box). After exporting it, run:

```sh
swift macos/check_packet_pdf.swift /tmp/geist-packet.pdf
```

The check should report both portrait and landscape pages and find that
example on a landscape page. It also rasterizes the page containing the
VHF/UHF LMR audio frequency figure caption and checks for the figure's red,
green and blue elements on that same page. In Preview, inspect the entire box including
its right border and final words; a PDF text check alone cannot verify
visual clipping. Compare the new page count and blank-page frequency with
the earlier 335-page portrait-only export, and check the printed contents
page numbers against the actual numbered pages. The print job now measures
the content extent before pagination, so unused viewport space should not
produce additional pages. It fails instead of knowingly capturing an
unsettled or excessively wide layout.

Graphical figures and their captions, and text figures that fit at the
normal width scale, are treated as protected page regions. If a protected
figure crosses a planned page break, it moves to the next page or is fitted
on the current page. Oversized graphical figures may be scaled, without
changing the scale of ordinary text pages. Oversized text figures remain
pageable rather than being excessively shrunk. A source capture that splits
a protected figure across PDF pages fails rather than silently exporting a
fragmented protected figure.

For the fork's source-fidelity investigation, baseline measurements, agreed
decisions, and research workflow, see the living
[BOO-to-PDF research and decision log](../doc/boo-pdf-research.md).

The framework-independent pagination regression test can be run with any
C++17 compiler (including the macOS command-line tools):

```sh
c++ -std=c++17 macos/check_print_pagination.cpp -o /tmp/geist-check-pagination
/tmp/geist-check-pagination
```

Full-book printing and direct PDF export enumerate the complete indexed
source topic catalog in record order, rather than treating the published
table of contents as a complete inventory. Nested topics omitted from the
TOC are included in the output and its regenerated contents. Any TOC-only
entries are retained at the end; the original CONTENTS topic is still
replaced by the page-numbered generated list. Normal reader navigation uses
the original TOC. The export log reports both catalog counts and the number
of unlisted topics included.

Run the portable catalog regression test with:

```sh
c++ -std=c++17 macos/check_print_topic_order.cpp -o /tmp/geist-check-topics
/tmp/geist-check-topics
```

If you have a local copy of IBM publication GG24-3442-02, the following
fixture-specific smoke check looks for reference material that was missing
in the TOC-only export:

```sh
swift macos/check_tcpip_pdf.swift /tmp/exported-tcpip.pdf
```

The IBM book is not a repository test fixture and should not be committed.
A successful check still does not prove full source rendering fidelity.

This is a single-book proof of concept, not a batch manager. It uses the
local ad-hoc, unsandboxed development build; the App Store sandbox would
require a separate user-granted output access design.

## Universal build

Configure the same `build/` directory with
`-DCMAKE_OSX_ARCHITECTURES="arm64;x86_64"` and rebuild. CMake must discover
universal libpng and giflib binaries for both architectures; the bundling
step fails if either copied library lacks a requested architecture. A normal
single-architecture Homebrew installation does not supply the opposite slice.
Check every binary with `lipo -archs` before distribution.

## Experimental release DMG

The release workflow builds the native reader on `macos-15`, with both
architectures and a macOS 13.0 Ventura deployment target. It builds the
existing libpng and giflib dependencies as checksum-pinned universal static
libraries, includes their licences, and uses system zlib. No Homebrew runtime
is required. `macos/build_release_dependencies.sh` prepares this dependency
prefix outside the checkout. The normal CMake build does not download it.

The independent **macOS universal DMG** Actions workflow can be dispatched
for preflight artifacts without creating a release. Tag-triggered releases
attach the experimental DMG and SHA-256 checksum and append the warning in
`macos/RELEASE-NOTES.txt` to the release notes. Existing tags are not moved.
These 0.x builds are ad-hoc signed, not Developer ID signed or notarized;
Gatekeeper may block them. The DMG includes instructions for the per-app
Privacy & Security override, without disabling Gatekeeper globally.

CI verifies both Mach-O slices, deployment minimums, system-only imports,
the bundle signature and DMG integrity. It runs the test suite natively and
Intel CLI smoke tests under Rosetta. This does not prove Ventura runtime
compatibility: users must test opening, navigation, search and printing on
Ventura before that compatibility is considered verified.

## Mac App Store preparation

Register the explicit App ID `gent.cyber.geist-viewer` in the Apple Developer
account, then create the matching App Store Connect app record. This repo
already supplies the bundle identity, document type, icon, App Sandbox
entitlements, and read-only access to files selected with the open panel.
The sandbox also permits outgoing connections, which the system WebKit
processes need to launch even for the reader's local book URLs.
For a distribution build, configure with:

```sh
cmake -S . -B build -DGEIST_BUILD_MAC_READER=ON \
  -DGEIST_MAC_SANDBOX=ON \
  -DGEIST_MAC_SIGN_IDENTITY="<distribution identity>" \
  -DGEIST_MAC_PROVISIONING_PROFILE="<profile path>"
cmake --build build --target geist-boo-reader
codesign --verify --strict --deep --verbose=2 "build/macos/Geist BOO Reader.app"
```

The identity and profile come from the developer account and are not stored
in this repository. Test the sandboxed build with books opened through the
app's open panel. Packaging and upload to App Store Connect remain separate
release steps; the repository does not use an Apple account during ordinary
builds.
