//
//  PlacesView.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import MapKit
import SwiftUI

private struct PlaceSummary: Identifiable {
    let id: String
    let place: ExpensePlace
    let expenses: [Expense]
    var cents: Int { ExpenseRules.total(expenses) }

    static func grouped(_ expenses: [Expense]) -> [PlaceSummary] {
        let located = expenses.filter { $0.place != nil }
        return Dictionary(grouping: located) { expense in
            guard let place = expense.place else { return "" }

            return "\(place.latitude),\(place.longitude)"
        }.compactMap { id, expenses in
            guard let place = expenses.first?.place else { return nil }

            return PlaceSummary(id: id, place: place, expenses: expenses)
        }.sorted { $0.cents > $1.cents }
    }
}

struct PlacesView: View {
    @Bindable var model: LedgerViewModel
    @State private var position: MapCameraPosition = .automatic
    @State private var selected: PlaceSummary?
    @State private var list = false
    private var located: [Expense] {
        model.visibleExpenses.filter { !model.isPlanned($0) && $0.place != nil }
    }
    private var summaries: [PlaceSummary] {
        PlaceSummary.grouped(model.visibleExpenses.filter { !model.isPlanned($0) })
    }
    private var missing: Int { model.visibleExpenses.filter { !model.isPlanned($0) }.count - located.count }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 10) {
                MonthHeader(model: model)
                HStack {
                    Text(
                        "\(located.count) \(located.count == 1 ? "purchase" : "purchases") · \(summaries.count) \(summaries.count == 1 ? "place" : "places")"
                    ).font(
                        .subheadline.weight(.medium))
                    Spacer()
                    Button {
                        list.toggle()
                    } label: {
                        Image(systemName: list ? "map" : "list.bullet").frame(width: 44, height: 44)
                    }.accessibilityLabel(list ? "Show map" : "Show list")
                }
                if !model.query.isEmpty || model.category != nil {
                    Button("Clear activity filters") {
                        model.query = ""
                        model.category = nil
                    }
                    .font(.caption).frame(maxWidth: .infinity, alignment: .leading)
                }
            }.padding(.horizontal, 24).padding(.top, 12)
            if list {
                List(summaries) { summary in
                    Button {
                        selected = summary
                    } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Label(summary.place.name, systemImage: "mappin.and.ellipse")
                                Spacer()
                                Text(model.money(summary.cents)).monospacedDigit()
                            }
                            Text("\(summary.expenses.count) purchases").font(.caption).foregroundStyle(
                                .secondary)
                        }.foregroundStyle(.primary).padding(.vertical, 8)
                    }
                }.listStyle(.plain)
            } else if located.isEmpty {
                ContentUnavailableView(
                    "Every purchase has a place", systemImage: "map",
                    description: Text(
                        "Add an optional merchant location when recording an expense. Your purchases will appear here."
                    ))
            } else {
                Map(position: $position) {
                    ForEach(summaries) { summary in
                        Annotation(
                            summary.place.name,
                            coordinate: CLLocationCoordinate2D(
                                latitude: summary.place.latitude, longitude: summary.place.longitude)
                        ) {
                            Button {
                                selected = summary
                            } label: {
                                HStack(spacing: 5) {
                                    Image(
                                        systemName: selected?.id == summary.id
                                            ? "checkmark.circle.fill" : "mappin")
                                    Text(model.money(summary.cents))
                                    if summary.expenses.count > 1 { Text("· \(summary.expenses.count)") }
                                }.font(.caption.weight(.semibold)).foregroundStyle(.white).padding(12)
                                    .background(
                                        selected?.id == summary.id ? LedgerTheme.copper : LedgerTheme.forest,
                                        in: Capsule()
                                    )
                                    .overlay(
                                        Capsule().stroke(
                                            .white, lineWidth: selected?.id == summary.id ? 3 : 2)
                                    )
                                    .shadow(radius: 3, y: 2)
                            }.buttonStyle(.plain)
                                .accessibilityLabel(
                                    "\(summary.expenses.count) purchases, \(model.money(summary.cents)), at \(summary.place.name)"
                                )
                                .accessibilityAddTraits(selected?.id == summary.id ? [.isSelected] : [])
                        }
                    }
                }.mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
                    .overlay(alignment: .topTrailing) {
                        Button {
                            fitPurchases()
                        } label: {
                            Image(systemName: "arrow.up.left.and.arrow.down.right").padding(14).background(
                                .regularMaterial, in: Circle())
                        }.padding().accessibilityLabel("Fit all purchases")
                    }
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("\(model.money(ExpenseRules.total(located))) mapped").font(
                    .subheadline.weight(.semibold))
                Text(
                    missing > 0
                        ? "\(missing) expenses without a place stay in your ledger."
                        : "Locations are added by you. No background tracking."
                )
                .font(.caption).foregroundStyle(.secondary)
            }.frame(maxWidth: .infinity, alignment: .leading).padding(20).background(LedgerTheme.cream)
        }.background(LedgerTheme.cream).navigationTitle("Places").navigationBarTitleDisplayMode(.inline)
            .onAppear { fitPurchases() }
            .onChange(of: model.referenceDate) { _, _ in fitPurchases() }
            .onChange(of: model.visibleExpenses) { _, _ in fitPurchases() }
            .sheet(item: $selected) { summary in
                NavigationStack {
                    List {
                        Section {
                            Text(summary.place.name).font(.title2).fontDesign(.serif)
                            LabeledContent("Spent here", value: model.money(summary.cents))
                            Button("Open in Apple Maps", systemImage: "arrow.up.right.square") {
                                let item = MKMapItem(
                                    placemark: MKPlacemark(
                                        coordinate: CLLocationCoordinate2D(
                                            latitude: summary.place.latitude,
                                            longitude: summary.place.longitude)))
                                item.name = summary.place.name
                                item.openInMaps()
                            }
                        }
                        Section("Purchases") {
                            ForEach(summary.expenses) { expense in
                                VStack(alignment: .leading, spacing: 4) {
                                    ExpenseRow(expense: expense, model: model)
                                    Text(expense.date.formatted(date: .abbreviated, time: .omitted)).font(
                                        .caption
                                    ).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }.navigationTitle("Purchase details").navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) { Button("Done") { selected = nil } }
                        }
                }.presentationDetents([.medium, .large])
            }
    }

    private func fitPurchases() {
        let places = summaries.map(\.place)
        guard let first = places.first else {
            position = .automatic
            return
        }

        let latitudes = places.map(\.latitude)
        let longitudes = places.map(\.longitude)
        let minLatitude = latitudes.min() ?? first.latitude
        let maxLatitude = latitudes.max() ?? first.latitude
        let minLongitude = longitudes.min() ?? first.longitude
        let maxLongitude = longitudes.max() ?? first.longitude
        guard maxLongitude - minLongitude < 180 else {
            position = .automatic
            return
        }
        position = .region(
            MKCoordinateRegion(
                center: CLLocationCoordinate2D(
                    latitude: (minLatitude + maxLatitude) / 2, longitude: (minLongitude + maxLongitude) / 2),
                span: MKCoordinateSpan(
                    latitudeDelta: min(170, max(0.008, (maxLatitude - minLatitude) * 1.5)),
                    longitudeDelta: min(350, max(0.008, (maxLongitude - minLongitude) * 1.5)))
            ))
    }

}

struct PlaceSearchView: View {
    var onSelect: (ExpensePlace) -> Void
    @State private var model = PlaceSearchViewModel()
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            List {
                if model.searching { ProgressView("Finding places…") }
                if let error = model.error {
                    Text(error).foregroundStyle(.secondary)
                    Button("Try again") { Task { await model.searchPlaces() } }
                }
                ForEach(model.results) { result in
                    Button {
                        onSelect(result.place)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(result.title).foregroundStyle(.primary)
                            Text(result.subtitle).font(.caption).foregroundStyle(.secondary)
                        }.padding(.vertical, 6)
                    }
                }
                if !model.searching && model.results.isEmpty && model.error == nil {
                    Text(
                        model.query.isEmpty
                            ? "Search a merchant and city, such as ‘coffee in Miami’. No location permission needed."
                            : "No places found. Try a merchant name and city."
                    ).font(.subheadline).foregroundStyle(.secondary)
                }
            }.searchable(text: $model.query, prompt: "Merchant and city")
                .task(id: model.query) { await model.searchPlaces() }
                .onDisappear { model.cancel() }
                .navigationTitle("Add a place").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }
}
