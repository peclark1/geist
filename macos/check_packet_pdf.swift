// Copyright 2026 Yvan Janssens
// SPDX-License-Identifier: Apache-2.0

import Foundation
import PDFKit

// Regression smoke test for the exported tests/fixtures/packet.boo.
func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

guard CommandLine.arguments.count == 2 else {
    fail("Usage: swift macos/check_packet_pdf.swift exported-packet.pdf")
}
guard let pdf = PDFDocument(url: URL(fileURLWithPath: CommandLine.arguments[1])),
      pdf.pageCount > 0 else {
    fail("Cannot reopen the exported PDF.")
}
var landscape = 0
var portrait = 0
var wideExample = false
for index in 0..<pdf.pageCount {
    guard let page = pdf.page(at: index) else { fail("Missing PDF page.") }
    let bounds = page.bounds(for: .mediaBox)
    if bounds.width > bounds.height {
        landscape += 1
        if page.string?.contains("Audio filtering and high-speed packet") == true {
            wideExample = true
        }
    } else {
        portrait += 1
    }
}
guard landscape > 0 && portrait > 0 else {
    fail("Expected both landscape and portrait pages; got \(landscape) landscape and \(portrait) portrait.")
}
guard wideExample else {
    fail("Expected the known wide audio-filtering example on a landscape page.")
}
print("\(pdf.pageCount) pages: \(portrait) portrait, \(landscape) landscape; wide example found.")
// This is an orientation/text smoke test; visually check the complete right
// edge of the example in Preview, because text extraction can ignore clips.
