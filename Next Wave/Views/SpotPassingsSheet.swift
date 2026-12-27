import SwiftUI

/// "Which boats pass here?": the next pass-bys at a spot opened from a link.
struct SpotPassingsSheet: View {
    let spot: SpotLink
    let lakes: [Lake]
    /// Bumped when the same link is opened again while the sheet is up.
    @Binding var reloadToken: Int
    /// The station and the day whose departures to show.
    let onOpenStation: (Lake.Station, Date) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var state: LoadState = .loading
    /// Counts "Try again" and returns to the foreground.
    @State private var retries = 0

    /// A change of any of these loads the pass-bys again.
    private struct LoadID: Equatable {
        let spot: String
        let reloadToken: Int
        let retries: Int
    }

    private enum LoadState {
        case loading
        /// An empty list is shown as "no boats for the rest of today".
        case loaded(PassingsResponse)
        case error
    }

    /// From the app's own stations, so it can always be opened, even without the server.
    private var nearest: (station: Lake.Station, lake: Lake, distance: Double)? {
        NearestStation.find(latitude: spot.latitude, longitude: spot.longitude, in: lakes)
    }

    private var subtitle: String? {
        var lakeName = nearest?.lake.name
        if case .loaded(let response) = state { lakeName = response.lake }
        let station = nearest.map { "nearest station \($0.station.name), \(FoilDock.formatDistance($0.distance))" }
        let parts = [lakeName, station].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                header

                switch state {
                case .loading:
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 32)
                case .loaded(let response) where response.passings.isEmpty:
                    message("No boats pass here for the rest of today.")
                    stationButton
                case .loaded(let response):
                    rows(response.passings)
                    stationButton
                    Text("Times are estimated from the timetable and ship routes.")
                        .font(.footnote)
                        .foregroundColor(Color("text-color").opacity(0.7))
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                case .error:
                    message("Pass-bys aren't available right now")
                    Button("Try again") { retries += 1 }
                        .buttonStyle(.bordered)
                        .controlSize(.large)
                        .frame(maxWidth: .infinity)
                    stationButton
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 20)
            .padding(.bottom, 24)
        }
        .background(Color("background-color"))
        .task(id: LoadID(spot: spot.id, reloadToken: reloadToken, retries: retries)) {
            await load()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active { retries += 1 }
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(spot.title)
                    .font(.title3.bold())
                    .foregroundColor(Color("text-color"))
                if let subtitle {
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundColor(Color("text-color").opacity(0.7))
                }
            }

            Spacer()

            Button(action: { dismiss() }) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 28))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundColor(.secondary)
            }
            .accessibilityLabel("Close")
        }
    }

    private func message(_ text: String) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundColor(Color("text-color"))
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
    }

    private func rows(_ passings: [Passing]) -> some View {
        // Redrawn regularly so a boat that went by gets dimmed while the sheet is open.
        TimelineView(.periodic(from: .now, by: 30)) { context in
            VStack(spacing: 8) {
                ForEach(passings) { passing in
                    PassingRow(passing: passing, now: context.date)
                }
            }
        }
    }

    /// Read when the button is tapped: "tomorrow" depends on the time.
    private var departuresDate: Date {
        guard case .loaded(let response) = state else { return Date() }
        return Passing.departuresDate(for: response.passings, now: Date())
    }

    @ViewBuilder
    private var stationButton: some View {
        if let station = nearest?.station {
            Button(action: { onOpenStation(station, departuresDate) }) {
                Text("Open \(station.name) departures")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
    }

    private func load() async {
        // A list that is already there stays while it is refreshed.
        if case .loaded = state {} else { state = .loading }
        do {
            let response = try await PassingsAPI.shared.passings(latitude: spot.latitude,
                                                                 longitude: spot.longitude)
            state = .loaded(response)
        } catch is CancellationError {
            // The sheet went away.
        } catch let error as URLError where error.code == .cancelled {
        } catch {
            print("⚠️ [Passings] Failed to load pass-bys for \(spot.id): \(error)")
            state = .error
        }
    }
}

private struct PassingRow: View {
    let passing: Passing
    let now: Date

    @ScaledMetric(relativeTo: .subheadline) private var timeWidth: CGFloat = 96

    /// The device's time zone, always 24 h.
    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    /// "10:12", or "10:31–10:33" for a stop with arrival and departure. Tomorrow's
    /// boats are marked as such.
    private var timeLabel: String {
        passing.isTomorrow(now: now) ? "Tomorrow\n\(clockLabel)" : clockLabel
    }

    private var clockLabel: String {
        let format = Self.timeFormatter.string(from:)
        if let arrival = passing.stopsAt?.arrival, let departure = passing.stopsAt?.departure {
            let range = (format(arrival), format(departure))
            if range.0 != range.1 { return "\(range.0)–\(range.1)" }
        }
        return format(passing.time)
    }

    /// A boat still lying at the station will make waves again when it leaves.
    private var isPast: Bool {
        max(passing.time, passing.stopsAt?.departure ?? passing.time) < now
    }

    private var destinationLabel: String {
        let suffix = " (See)"
        let destination = passing.destination
        return "→ " + (destination.hasSuffix(suffix) ? String(destination.dropLast(suffix.count)) : destination)
    }

    private var detail: String {
        let action = passing.stopsAt.map { "stops at \($0.station)" } ?? "passes"
        return "\(FoilDock.formatDistance(passing.distanceM)) from the spot · \(action)"
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(timeLabel)
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .frame(width: timeWidth, alignment: .leading)

            VStack(alignment: .leading, spacing: 3) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        shipText
                        Spacer(minLength: 0)
                        destinationText
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        shipText
                        destinationText
                    }
                }
                Text(detail)
                    .font(.caption)
                    .foregroundColor(Color("text-color").opacity(0.7))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundColor(Color("text-color"))
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color(.systemBackground))
                .shadow(color: Color.black.opacity(0.06), radius: 2, x: 0, y: 1)
        )
        .opacity(isPast ? 0.5 : 1)
        .accessibilityElement(children: .combine)
    }

    private var shipText: some View {
        Text(passing.ship)
            .font(.subheadline.weight(.semibold))
    }

    private var destinationText: some View {
        Text(destinationLabel)
            .font(.subheadline)
    }
}
