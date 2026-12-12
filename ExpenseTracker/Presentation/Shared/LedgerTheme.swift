//
//  LedgerTheme.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import SwiftUI

enum LedgerTheme {
    static let forest = Color(red: 0.13, green: 0.29, blue: 0.23)
    static let copper = Color(
        uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.87, green: 0.58, blue: 0.38, alpha: 1)
                : UIColor(red: 0.65, green: 0.32, blue: 0.18, alpha: 1)
        })
    static let cream = Color(
        uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.07, green: 0.10, blue: 0.09, alpha: 1)
                : UIColor(red: 0.97, green: 0.96, blue: 0.92, alpha: 1)
        })
    static let accent = Color(
        uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.68, green: 0.84, blue: 0.70, alpha: 1)
                : UIColor(red: 0.13, green: 0.29, blue: 0.23, alpha: 1)
        })
}

extension ExpenseCategory {
    var title: String { rawValue.capitalized }
    var symbol: String {
        switch self {
        case .food: "fork.knife"
        case .shopping: "bag"
        case .transport: "tram.fill"
        case .home: "house"
        case .leisure: "sparkles"
        case .other: "ellipsis"
        }
    }

    var color: Color {
        switch self {
        case .food: LedgerTheme.copper
        case .shopping: .purple
        case .transport: .blue
        case .home: LedgerTheme.accent
        case .leisure: .orange
        case .other: .secondary
        }
    }
}

struct PennyView: View {
    var size: CGFloat = 64
    var body: some View {
        ZStack {
            Circle().fill(
                LinearGradient(
                    colors: [
                        Color(red: 0.96, green: 0.70, blue: 0.44), LedgerTheme.copper,
                        Color(red: 0.40, green: 0.17, blue: 0.08),
                    ], startPoint: .topLeading, endPoint: .bottomTrailing))
            Circle().strokeBorder(.white.opacity(0.38), lineWidth: size * 0.025).padding(size * 0.07)
            VStack(spacing: 0) {
                Text("ONE").font(.system(size: size * 0.105, weight: .bold, design: .serif)).tracking(
                    size * 0.025)
                Text("1¢").font(.system(size: size * 0.40, weight: .semibold, design: .serif))
                Text("PENNY").font(.system(size: size * 0.09, weight: .bold, design: .serif)).tracking(
                    size * 0.02)
            }.foregroundStyle(Color(red: 0.30, green: 0.12, blue: 0.05))
        }
        .frame(width: size, height: size)
        .shadow(color: LedgerTheme.copper.opacity(0.22), radius: size * 0.1, y: size * 0.08)
        .accessibilityHidden(true)
    }
}

struct LedgerPrimaryButton: View {
    let title: String
    var symbol = "arrow.right"
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack {
                Text(title)
                Spacer()
                Image(systemName: symbol)
            }
            .font(.headline).padding(20).foregroundStyle(.white)
            .background(LedgerTheme.forest, in: RoundedRectangle(cornerRadius: 22))
        }.buttonStyle(.plain)
    }
}

struct MonthHeader: View {
    @Bindable var model: LedgerViewModel
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("MONTH").font(.caption2.weight(.semibold)).foregroundStyle(Color.secondary)
                        Spacer()
                        monthControls
                    }
                    Text(model.month.formatted(.dateTime.month(.abbreviated).year()))
                        .font(.title2.weight(.semibold)).fontDesign(.serif)
                }
            } else {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("YOUR LEDGER").font(.caption2.weight(.bold)).tracking(3).foregroundStyle(
                            Color.secondary)
                        Text(model.month.formatted(.dateTime.month(.wide).year())).font(
                            .title2.weight(.semibold)
                        ).fontDesign(.serif)
                    }
                    Spacer()
                    monthControls
                }
            }
        }.foregroundStyle(LedgerTheme.accent)
    }
    private var monthControls: some View {
        HStack(spacing: 0) {
            if model.previousMonth != nil {
                Button {
                    model.goToPreviousMonth()
                } label: {
                    Image(systemName: "chevron.left").frame(minWidth: 44, minHeight: 44)
                }.buttonStyle(.plain).accessibilityLabel("Previous month")
            }
            if model.nextMonth != nil {
                Button {
                    model.goToNextMonth()
                } label: {
                    Image(systemName: "chevron.right").frame(minWidth: 44, minHeight: 44)
                }.buttonStyle(.plain).accessibilityLabel("Next month")
            }
        }
    }
}

struct ExpenseRow: View {
    let expense: Expense
    let model: LedgerViewModel
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: expense.category.symbol).font(.headline).foregroundStyle(
                expense.category.color
            )
            .frame(width: 44, height: 44).background(
                expense.category.color.opacity(0.10), in: RoundedRectangle(cornerRadius: 15))
            VStack(alignment: .leading, spacing: 4) {
                Text(expense.title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                Text(
                    model.isPlanned(expense)
                        ? "Planned · \(expense.place?.name ?? expense.category.title)"
                        : (expense.place?.name ?? expense.category.title)
                ).font(.caption).foregroundStyle(
                    .secondary)
            }
            Spacer(minLength: 8)
            Text(model.money(expense.cents)).font(.subheadline.weight(.semibold)).monospacedDigit()
                .foregroundStyle(.primary)
        }.padding(.vertical, 7).contentShape(Rectangle())
    }
}
