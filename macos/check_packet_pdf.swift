// Copyright 2026 Yvan Janssens
// SPDX-License-Identifier: Apache-2.0

import Foundation
import PDFKit
import CoreGraphics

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
var intactFigurePage: Int?

// The known packet figure uses three distinct colors: red axes, green
// Passband label and blue curve. The broken v2 caption page has no green.
// Render the visible page rather than relying on extraction of clipped PDF
// objects. This check is specific to the redistributable packet fixture.
func hasFigureColors(_ page: PDFPage) -> Bool {
    let bounds = page.bounds(for: .mediaBox)
    let width = Int(ceil(bounds.width))
    let height = Int(ceil(bounds.height))
    guard width > 0, height > 0,
          let context = CGContext(data: nil, width: width, height: height,
              bitsPerComponent: 8, bytesPerRow: width * 4,
              space: CGColorSpaceCreateDeviceRGB(),
              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue |
                  CGBitmapInfo.byteOrder32Big.rawValue),
          let data = context.data else { return false }
    context.setFillColor(CGColor(gray: 1, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: CGFloat(width), height: CGFloat(height)))
    page.draw(with: .mediaBox, to: context)
    let bytes = data.assumingMemoryBound(to: UInt8.self)
    var counts = [0, 0, 0]
    for y in 0..<height {
        for x in 0..<width {
            let i = y * context.bytesPerRow + x * 4
            let r = Int(bytes[i]), g = Int(bytes[i+1]), b = Int(bytes[i+2])
            if r > 128 && r > g + 64 && r > b + 64 { counts[0] += 1 }
            if g > 128 && g > r + 64 && g > b + 64 { counts[1] += 1 }
            if b > 128 && b > r + 64 && b > g + 64 { counts[2] += 1 }
        }
    }
    return counts.allSatisfy { $0 > 8 }
}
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

    if let text = page.string {
        let range = (text as NSString).range(of:
            #"Figure\s+1\.\s+VHF/UHF\s+LMR\s+audio\s+frequency\s+range"#,
            options: .regularExpression)
        if range.location != NSNotFound,
           let selection = page.selection(for: range) {
            let captionBounds = selection.bounds(for: page)
            // PDFKit may expose text from a clipped source page, so insist
            // that the caption's actual bounds lie inside the printed area.
            let body = bounds.insetBy(dx: 0, dy: 55)
            if !captionBounds.isEmpty && body.contains(captionBounds) && hasFigureColors(page) {
                intactFigurePage = index + 1
            }
        }
    }
}
guard landscape > 0 && portrait > 0 else {
    fail("Expected both landscape and portrait pages; got \(landscape) landscape and \(portrait) portrait.")
}
guard wideExample else {
    fail("Expected the known wide audio-filtering example on a landscape page.")
}
guard let figurePage = intactFigurePage else {
    fail("Expected the red, green and blue audio-frequency figure together with its visible caption.")
}
print("\(pdf.pageCount) pages: \(portrait) portrait, \(landscape) landscape; wide example found.")
print("Audio-frequency figure and caption found together on PDF page \(figurePage).")
// This is an orientation/text smoke test; visually check the complete right
// edge of the example in Preview, because text extraction can ignore clips.
