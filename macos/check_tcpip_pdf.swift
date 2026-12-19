// Copyright 2026 Yvan Janssens
// SPDX-License-Identifier: Apache-2.0

import Foundation
import PDFKit

// Regression smoke test for a private/local copy of IBM GG24-3442-02.
// Its reference PDF contains these strings in deeply nested sections; the
// original TOC-only export lacked them. Do not distribute the IBM book.
func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

guard CommandLine.arguments.count == 2 else {
    fail("Usage: swift macos/check_tcpip_pdf.swift exported-tcpip.pdf")
}
guard let pdf = PDFDocument(url: URL(fileURLWithPath: CommandLine.arguments[1])),
      pdf.pageCount > 0 else {
    fail("Cannot reopen the exported PDF.")
}

func normalized(_ text: String) -> String {
    text.lowercased().replacingOccurrences(of: "[^a-z0-9]", with: "",
        options: .regularExpression)
}

let expected = ["Help for 3270 Keyboard Mapping", "Display VT Keyboard Map", "PAGESCROLL"]
var hits: [String: Int] = [:]
for index in 0..<pdf.pageCount {
    guard let page = pdf.page(at: index) else { fail("Missing PDF page.") }
    let text = normalized(page.string ?? "")
    for phrase in expected where hits[phrase] == nil {
        if text.contains(normalized(phrase)) { hits[phrase] = index + 1 }
    }
}
for phrase in expected {
    if let page = hits[phrase] {
        print("Found \(phrase) on PDF page \(page).")
    }
}
let missing = expected.filter { hits[$0] == nil }
if !missing.isEmpty {
    fail("Missing expected reference material: " + missing.joined(separator: ", "))
}
print("TCP/IP nested-topic regression check passed.")
