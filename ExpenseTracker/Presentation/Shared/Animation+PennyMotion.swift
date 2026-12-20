//
//  Animation+PennyMotion.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import SwiftUI

extension Animation {
    static let pennySettle = spring(response: 0.55, dampingFraction: 0.68)
}

/// Reuses Currency Converter's counter-rotating coin periods and vertical lift.
struct LoadingPennyMotion {
    let leadingAngle: Double
    let trailingAngle: Double
    let leadingRise: Double
    let trailingRise: Double

    init(date: Date, reduceMotion: Bool) {
        let seconds = date.timeIntervalSinceReferenceDate

        func angle(_ period: Double) -> Double {
            reduceMotion ? 0 : seconds.truncatingRemainder(dividingBy: period) / period * 360
        }

        func rise(_ period: Double, phase: Double) -> Double {
            reduceMotion
                ? 0
                : (1 - cos(seconds.truncatingRemainder(dividingBy: period) / period * 2 * .pi + phase)) * 2
        }
        leadingAngle = angle(1.1)
        trailingAngle = -angle(1.4)
        leadingRise = rise(0.84, phase: 0)
        trailingRise = rise(1.04, phase: .pi)
    }
}

struct CashingView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    var body: some View {
        VStack(spacing: 24) {
            TimelineView(
                .animation(minimumInterval: 1 / 30, paused: reduceMotion || scenePhase != .active)
            ) { context in
                let pose = LoadingPennyMotion(date: context.date, reduceMotion: reduceMotion)
                HStack(spacing: -10) {
                    PennyView().rotation3DEffect(.degrees(pose.leadingAngle), axis: (x: 0, y: 1, z: 0))
                        .offset(y: -pose.leadingRise)
                    PennyView(size: 52).rotation3DEffect(
                        .degrees(pose.trailingAngle), axis: (x: 0, y: 1, z: 0)
                    ).offset(y: -pose.trailingRise)
                }
            }
            Text("Cashing…").font(.title3.weight(.medium)).fontDesign(.serif)
        }.frame(maxWidth: .infinity, maxHeight: .infinity).background(LedgerTheme.cream)
            .accessibilityElement(children: .ignore).accessibilityLabel("Cashing. Loading your ledger.")
    }
}

struct SavedPennyView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expanded = false
    let isEditing: Bool
    var message: String? = nil
    var body: some View {
        VStack(spacing: 12) {
            ZStack {
                if !reduceMotion && !isEditing {
                    ForEach(0..<6) { index in
                        let angle = Double(index) * .pi / 3
                        PennyView(size: 23).offset(
                            x: expanded ? cos(angle) * 65 : 0, y: expanded ? sin(angle) * 60 : 0
                        )
                        .opacity(expanded ? 0 : 1)
                    }
                }
                Image(systemName: "checkmark").font(.title.bold()).foregroundStyle(.white)
                    .frame(width: 64, height: 64).background(LedgerTheme.forest, in: Circle())
                    .scaleEffect(expanded || reduceMotion ? 1 : 0.65)
            }.frame(height: 90)
            Text(message ?? (isEditing ? "Updated" : "Saved")).font(.title3.weight(.semibold)).fontDesign(
                .serif)
        }
        .padding(25).frame(width: 190).background(
            .regularMaterial, in: RoundedRectangle(cornerRadius: 30)
        )
        .shadow(color: .black.opacity(0.12), radius: 25, y: 10)
        .task { withAnimation(reduceMotion ? nil : .pennySettle) { expanded = true } }
        .accessibilityElement(children: .ignore).accessibilityLabel(message ?? "Expense saved")
    }
}
