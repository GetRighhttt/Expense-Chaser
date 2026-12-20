//
//  ReceiptAmount.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import Foundation

/// A possible positive USD amount, retaining its receipt context for explicit user confirmation.
struct ReceiptAmount: Identifiable, Equatable, Sendable {
    enum Kind: Int, Sendable {
        case total, price, subtotal, tax, tip, payment, change
    }
    let id: String
    let cents: Int
    let context: String
    let kind: Kind
}

/// Extracts monetary candidates without choosing the largest number or inventing receipt metadata.
enum ReceiptAmountRules {
    /// Returns totals first, preserving source order within each kind. Multiple candidates require a choice.
    /// Dates, percentages, negative amounts, and explicitly non-USD lines are excluded.
    static func candidates(in lines: [String]) -> [ReceiptAmount] {
        guard !containsUnsupportedCurrency(in: lines) else { return [] }

        let pattern =
            #"(?<![A-Za-z0-9$.,:/-])(?:(USD|US\$|\$)\s*)?((?:[0-9]{1,3}(?:,[0-9]{3})+(?:\.[0-9]{2})?)|(?:[0-9]+[.,][0-9]{2})|(?:[0-9]+))(?![0-9.,:/]|\s*%)"#
        guard let expression = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else {
            return []
        }

        let result = lines.prefix(200).enumerated().flatMap { lineIndex, raw in
            candidates(in: raw, lineIndex: lineIndex, expression: expression)
        }
        return result.sorted {
            if $0.kind.rawValue != $1.kind.rawValue { return $0.kind.rawValue < $1.kind.rawValue }
            let lhs = $0.id.split(separator: ":").compactMap { Int($0) }
            let rhs = $1.id.split(separator: ":").compactMap { Int($0) }
            return lhs.lexicographicallyPrecedes(rhs)
        }
    }

    /// Rejects explicit non-USD currency markers anywhere in a scan, including a separate currency header.
    static func containsUnsupportedCurrency(in lines: [String]) -> Bool {
        lines.prefix(200).contains { raw in
            let line = String(raw.prefix(240))
            let otherSymbol = line.unicodeScalars.contains {
                $0.properties.generalCategory == .currencySymbol && $0.value != 36
            }
            return otherSymbol
                || matches(
                    #"\b(EUR|GBP|CAD|AUD|NZD|JPY|CHF|INR|CNY|BRL|MXN|SEK|NOK|DKK|PLN|ZAR|KRW|HKD|SGD|THB|TRY|RUB|ILS|AED|SAR)\b|(?:CA|C|A|AU|NZ|HK|SG|R)\$"#,
                    in: line)
        }
    }

    /// Uses original token positions so rejected tokens do not renumber later candidates.
    private static func candidates(
        in raw: String, lineIndex: Int, expression: NSRegularExpression
    ) -> [ReceiptAmount] {
        let line = String(raw.prefix(240)).trimmingCharacters(in: .whitespacesAndNewlines)
        guard
            !matches(
                #"^\s*(DATE|TIME|TEL|PHONE|CARD|VISA|MASTERCARD|AMEX|AUTH|INVOICE|ORDER|LOYALTY)\b"#,
                in: line),
            !matches(#"\b(REFUND|DISCOUNT|COUPON|SAVINGS)\b"#, in: line)
        else {
            return []
        }

        let kind = kind(in: line)
        return expression.matches(in: line, range: NSRange(line.startIndex..., in: line))
            .enumerated().compactMap { tokenIndex, match in
                guard let cents = cents(in: match, line: line) else { return nil }
                return ReceiptAmount(
                    id: "\(lineIndex):\(tokenIndex)", cents: cents, context: line, kind: kind)
            }
    }

    /// Requires a currency marker or decimal amount and rejects negative or parenthesized tokens.
    private static func cents(in match: NSTextCheckingResult, line: String) -> Int? {
        guard let range = Range(match.range(at: 2), in: line) else { return nil }

        let token = String(line[range])
        let markedCurrency = match.range(at: 1).location != NSNotFound
        let explicitDecimal = matches(#"[.,][0-9]{2}$"#, in: token)
        let prefix = String(line[..<range.lowerBound])
            .replacingOccurrences(
                of: #"(?:USD|US\$|\$)\s*$"#, with: "",
                options: [.regularExpression, .caseInsensitive]
            )
            .trimmingCharacters(in: .whitespaces)
        let suffix = line[range.upperBound...].trimmingCharacters(in: .whitespaces)
        guard
            markedCurrency || explicitDecimal,
            !prefix.hasSuffix("-"),
            !prefix.hasSuffix("("),
            !suffix.hasPrefix("-")
        else {
            return nil
        }

        let normalized: String
        if token.contains(".") {
            normalized = token.replacingOccurrences(of: ",", with: "")
        } else if token.contains(","), explicitDecimal {
            normalized = token.replacingOccurrences(of: ",", with: ".")
        } else {
            normalized = token.replacingOccurrences(of: ",", with: "")
        }
        return ExpenseRules.cents(from: normalized, locale: Locale(identifier: "en_US_POSIX"))
    }

    private static func kind(in line: String) -> ReceiptAmount.Kind {
        if matches(#"\bSUB\s*TOTAL\b"#, in: line) { return .subtotal }
        if matches(#"\b(TOTAL|AMOUNT DUE|BALANCE DUE|AMOUNT PAYABLE)\b"#, in: line) { return .total }
        if matches(#"\bTAX\b"#, in: line) { return .tax }
        if matches(#"\b(TIP|GRATUITY)\b"#, in: line) { return .tip }
        if matches(#"\bCHANGE\b"#, in: line) { return .change }
        if matches(#"\b(CASH|TENDERED|PAYMENT|PAID)\b"#, in: line) { return .payment }
        return .price
    }

    private static func matches(_ pattern: String, in text: String) -> Bool {
        text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }
}
