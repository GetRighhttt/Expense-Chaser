//
//  PlaceSearchViewModel.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import MapKit
import Observation

@MainActor @Observable
final class PlaceSearchViewModel {
    struct Result: Identifiable {
        let id = UUID()
        let title: String
        let subtitle: String
        let place: ExpensePlace
    }

    var query = ""
    private(set) var results: [Result] = []
    private(set) var searching = false
    private(set) var error: String?
    private var search: MKLocalSearch?
    private var generation = UUID()

    func searchPlaces() async {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        search?.cancel()
        let requestID = UUID()
        generation = requestID
        results = []
        error = nil

        guard !term.isEmpty else {
            searching = false
            return
        }

        searching = true
        defer { if generation == requestID { searching = false } }

        do {
            try await Task.sleep(for: .milliseconds(350))
            try Task.checkCancellation()

            let request = MKLocalSearch.Request()
            request.naturalLanguageQuery = term
            request.resultTypes = .pointOfInterest
            let search = MKLocalSearch(request: request)
            self.search = search

            let response = try await search.start()
            try Task.checkCancellation()
            guard generation == requestID else { return }

            results = response.mapItems.map { item in
                let coordinate = item.placemark.coordinate
                return Result(
                    title: item.name ?? term, subtitle: item.placemark.title ?? "",
                    place: ExpensePlace(
                        name: item.name ?? term, latitude: coordinate.latitude,
                        longitude: coordinate.longitude)
                )
            }
        } catch {
            guard !Task.isCancelled, generation == requestID else { return }
            self.error = "Places couldn’t be loaded. Check your connection and try again."
        }
    }

    func cancel() {
        search?.cancel()
        generation = UUID()
        searching = false
    }
}
