//
//  BundledDocumentView.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import SwiftUI

/// Displays bundled policy and license documents offline with readable headings and inline links.
///
/// Documents contain static app information. Loading stays local to this renderer and does not
/// access the user's ledger or require a network connection.
struct BundledDocumentView: View {
    let title: String
    let resource: String

    private var paragraphs: [String]? {
        guard
            let url = Bundle.main.url(forResource: resource, withExtension: "md"),
            let text = try? String(contentsOf: url, encoding: .utf8)
        else {
            return nil
        }

        return text.components(separatedBy: "\n\n").filter { !$0.isEmpty }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let paragraphs {
                    ForEach(Array(paragraphs.enumerated()), id: \.offset) { _, paragraph in
                        if paragraph.hasPrefix("#") {
                            Text(paragraph.drop(while: { $0 == "#" || $0 == " " }))
                                .font(.headline)
                                .accessibilityAddTraits(.isHeader)
                        } else {
                            Text(.init(paragraph)).font(.body)
                        }
                    }
                } else {
                    Text("This document couldn’t be opened. Contact support for a copy.")
                    if let email = URL(string: "mailto:stefanbusiness95@gmail.com") {
                        Link("stefanbusiness95@gmail.com", destination: email)
                    }
                }
            }.frame(maxWidth: .infinity, alignment: .leading).padding(24)
        }
        .textSelection(.enabled)
        .background(LedgerTheme.cream)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
