import Foundation
import ActivityKit
import WidgetKit
import SwiftUI

/// A widget tracks one explicit choice. Only tapping Start requests a new
/// activity. Reopening the app never reverses a Lock Screen dismissal.
@MainActor
final class FlightSurfaceCoordinator: ObservableObject {
    @Published private(set) var current: FlightGlance?
    @Published private(set) var message: String?
    private var initialized = false
    private var generation = 0
    private var updates: Task<Void, Never>?

    func sync(_ item: FlightGlance?, testing: Bool, force: Bool = false) {
        guard !initialized || force || current != item else { return }
        initialized = true
        current = item
        message = nil
        let store: FlightGlance.Storage?
        if testing {
            store = .init(folder: URL.applicationSupportDirectory.appending(path: "FlightStudySurfaces"))
        } else { store = .shared }
        do {
            guard let store else { throw CocoaError(.fileNoSuchFile) }
            try store.write(item)
        } catch { message = "Couldn’t update the shared widget. Check the app group configuration." }
        guard !testing else { return }
        WidgetCenter.shared.reloadTimelines(ofKind: FlightGlance.widgetKind)
        generation += 1
        let token = generation
        let previous = updates
        updates = Task { [weak self] in
            await previous?.value
            guard self?.generation == token else { return }
            for activity in Activity<FlightAttributes>.activities {
                if let item, activity.attributes.id == item.id, !item.finished(Date()) {
                    await activity.update(Self.content(item))
                } else {
                    await activity.end(nil, dismissalPolicy: .immediate)
                }
            }
        }
    }

    private static func content(_ item: FlightGlance) -> ActivityContent<FlightGlance> {
        ActivityContent(state: item, staleDate: min(item.staleDate ?? item.arrival, item.arrival))
    }

    func start(_ item: FlightGlance, testing: Bool) async {
        guard !testing else { message = "Preview only. No Live Activity was started."; return }
        await updates?.value
        guard current?.id == item.id, !item.finished(Date()) else { return }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            message = "Live Activities are unavailable. Enable them in Settings on a supported device."
            return
        }
        if let activity = Activity<FlightAttributes>.activities.first(where: { $0.attributes.id == item.id }) {
            await activity.update(Self.content(item))
            message = "Updated the Live Activity."
            return
        }
        do {
            _ = try Activity<FlightAttributes>.request(attributes: .init(id: item.id), content: Self.content(item), pushType: nil)
            message = "Live Activity started. Updates reflect the last schedule saved in OpenFlighty."
        } catch { message = "Couldn’t start the Live Activity. " + error.localizedDescription }
    }
}

extension FlightLibrary {
    func syncSurfaces(force: Bool = false) {
        let selected = archive.settings.glanceID.flatMap(trip)
        let active: FlightGlance? = selected.flatMap { $0.glance.finished(now) ? nil : $0.glance }
        surfaces.sync(active, testing: testing, force: force)
    }
}
