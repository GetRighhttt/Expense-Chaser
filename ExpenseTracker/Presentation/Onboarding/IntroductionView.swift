//
//  IntroductionView.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import SwiftUI

struct IntroductionView: View {
    let onFinish: () -> Void
    @State private var page = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private let pages: [(eyebrow: String, title: String, copy: String, symbol: String)] = [
        (
            "EVERY PENNY, A LITTLE CLEARER", "Small spends.\nBig picture.",
            "A thoughtful little home for your everyday expenses. No account. Just you and your ledger.",
            "leaf"
        ),
        (
            "FIND YOUR RHYTHM", "See your month\ntake shape.",
            "Follow spending through your calendar and discover the patterns behind your purchases.",
            "calendar"
        ),
        (
            "A PLACE FOR EVERY PURCHASE", "Remember more\nthan the amount.",
            "Connect a purchase to a place. Explore your spending with maps and charts that tell your story.",
            "map"
        ),
    ]
    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    HStack {
                        HStack(spacing: 8) {
                            PennyView(size: 28)
                            if !dynamicTypeSize.isAccessibilitySize {
                                Text("Expense Tracker").font(.subheadline.weight(.semibold)).fontDesign(
                                    .serif)
                            }
                        }
                        Spacer()
                        Button("Skip", action: onFinish).font(.subheadline).frame(minWidth: 44, minHeight: 44)
                    }
                    illustration.dynamicTypeSize(.medium).frame(height: min(geometry.size.height * 0.40, 320))
                        .frame(
                            maxWidth: .infinity)
                    VStack(alignment: .leading, spacing: 14) {
                        Text(pages[page].eyebrow).font(.caption2.weight(.bold)).tracking(2).foregroundStyle(
                            LedgerTheme.copper)
                        Text(pages[page].title).font(.system(.largeTitle, design: .serif, weight: .medium))
                            .fixedSize(horizontal: false, vertical: true)
                        Text(pages[page].copy).font(.body).foregroundStyle(.secondary).lineSpacing(4)
                            .fixedSize(
                                horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    HStack(spacing: 7) {
                        ForEach(0..<pages.count, id: \.self) { index in
                            Capsule().fill(
                                index == page ? LedgerTheme.accent : LedgerTheme.accent.opacity(0.18)
                            )
                            .frame(width: index == page ? 26 : 7, height: 7)
                        }
                        Spacer()
                        Text("\(page + 1) / \(pages.count)").font(.caption).monospacedDigit().foregroundStyle(
                            .secondary)
                    }.accessibilityElement(children: .ignore).accessibilityLabel(
                        "Page \(page + 1) of \(pages.count)")
                    LedgerPrimaryButton(title: page == 2 ? "Start tracking" : "Take a look") {
                        if page < 2 {
                            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) { page += 1 }
                        } else {
                            onFinish()
                        }
                    }
                }.padding(28).frame(minHeight: geometry.size.height)
            }
        }.background(LedgerTheme.cream).foregroundStyle(.primary)
    }
    private var illustration: some View {
        ZStack {
            Circle().fill(LedgerTheme.accent.opacity(0.05)).frame(width: 270, height: 270)
            Circle().stroke(
                LedgerTheme.copper.opacity(0.16), style: StrokeStyle(lineWidth: 1, dash: [4, 7])
            ).frame(width: 230, height: 230)
            RoundedRectangle(cornerRadius: 25).fill(LedgerTheme.forest).frame(width: 190, height: 210)
                .rotationEffect(.degrees(-10))
            VStack(alignment: .leading, spacing: 17) {
                HStack {
                    Image(systemName: pages[page].symbol)
                    Spacer()
                    Text("YOUR LEDGER").font(.system(size: 9, weight: .bold)).tracking(1)
                }
                Text(page == 0 ? "$24.50" : page == 1 ? "A little clarity." : "Here & there.").font(
                    .system(size: 25, weight: .medium, design: .serif))
                ForEach(0..<3) { index in
                    HStack {
                        Circle().fill(LedgerTheme.copper.opacity(0.2)).frame(width: 22, height: 22)
                        Capsule().fill(LedgerTheme.accent.opacity(0.12)).frame(
                            width: CGFloat(65 - index * 10), height: 5)
                        Spacer()
                        Circle().fill(LedgerTheme.copper).frame(width: 4, height: 4)
                    }
                }
            }.foregroundStyle(LedgerTheme.forest).padding(23).frame(width: 200, height: 220).background(
                Color(red: 0.99, green: 0.98, blue: 0.94), in: RoundedRectangle(cornerRadius: 25)
            ).rotationEffect(.degrees(8)).shadow(color: .black.opacity(0.09), radius: 18, y: 10)
            PennyView(size: 78).rotationEffect(.degrees(-15)).offset(x: 93, y: 93)
            Image(systemName: "sparkle").font(.title).foregroundStyle(LedgerTheme.copper).offset(
                x: -113, y: -103)
        }.accessibilityHidden(true)
    }
}
