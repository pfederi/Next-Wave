import SwiftUI

/// The Foil Mates entry for a station: the nearby-docks row when Foil Mates
/// knows docks near it, the plain Foil Mates banner when their data isn't
/// available (no API key, network or server error), otherwise nothing.
/// Respects the "Show Foil Mates Docks" setting.
struct FoilMatesStationEntry: View {
    let station: Lake.Station
    @EnvironmentObject var appSettings: AppSettings
    @State private var state: LoadState = .loading

    enum LoadState: Equatable {
        case loading
        case loaded([FoilDock])
        case unavailable
    }

    private struct LoadKey: Equatable {
        let stationID: String
        let enabled: Bool
    }

    var body: some View {
        content
            .task(id: LoadKey(stationID: station.id, enabled: appSettings.showFoilMatesDocks)) {
                await load()
            }
    }

    @ViewBuilder
    private var content: some View {
        if appSettings.showFoilMatesDocks, case .loaded(let docks) = state, !docks.isEmpty {
            FoilMatesDocksCard(docks: docks, stationName: station.name)
                .padding(.top, 8)
        } else if appSettings.showFoilMatesDocks, state == .unavailable {
            FoilMatesPromoBanner()
                .padding(.top, 8)
        } else {
            // Keeps a view in the hierarchy so `.task` runs while nothing is shown.
            Color.clear.frame(height: 0)
        }
    }

    private func load() async {
        state = .loading
        guard appSettings.showFoilMatesDocks else { return }
        guard let coordinates = station.coordinates else {
            state = .loaded([])
            return
        }
        do {
            let docks = try await FoilDocksAPI.shared.nearbyDocks(latitude: coordinates.latitude,
                                                                   longitude: coordinates.longitude)
            state = .loaded(docks)
        } catch is CancellationError {
            // Station changed or view went away; the next task sets the state.
        } catch let error as URLError where error.code == .cancelled {
        } catch {
            print("⚠️ [FoilDocks] Failed to load docks for \(station.name): \(error)")
            state = .unavailable
        }
    }
}

/// One compact line below the station button: small Foil Mates icon, a short
/// label and a trailing glyph. Shared by the docks entry and the banner.
private struct FoilMatesCompactRow: View {
    let title: String
    let detail: String
    let trailingSystemImage: String

    var body: some View {
        HStack(spacing: 10) {
            Image("foilmates_icon")
                .resizable()
                .scaledToFit()
                .frame(width: 24, height: 24)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .accessibilityHidden(true)

            HStack(spacing: 0) {
                Text(title)
                    .fontWeight(.semibold)
                    .layoutPriority(1)
                Text(" · \(detail)")
                    .foregroundColor(Color("text-color").opacity(0.7))
            }
            .font(.subheadline)
            .foregroundColor(Color("text-color"))
            .lineLimit(1)

            Spacer(minLength: 4)

            Image(systemName: trailingSystemImage)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Color("text-color").opacity(0.6))
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 40)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color("text-color").opacity(0.06))
        )
        // 40 pt visible, 44 pt tap target
        .padding(.vertical, 2)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// Entry for a station with docks nearby: "3 foil docks nearby · closest 280 m".
/// Tapping it opens a sheet listing the docks, each deep-linking into Foil Mates.
struct FoilMatesDocksCard: View {
    let docks: [FoilDock]
    let stationName: String
    @State private var showingSheet = false

    private var countLabel: String {
        docks.count == 1 ? "1 foil dock nearby" : "\(docks.count) foil docks nearby"
    }

    var body: some View {
        Button(action: { showingSheet = true }) {
            FoilMatesCompactRow(
                title: countLabel,
                detail: docks.first.map { "closest \($0.formattedDistance)" } ?? "Foil Mates",
                trailingSystemImage: "chevron.right"
            )
        }
        .buttonStyle(.plain)
        .padding(.horizontal)
        .accessibilityHint("Shows nearby pumpfoil docks from Foil Mates")
        .sheet(isPresented: $showingSheet) {
            FoilMatesDocksSheet(docks: docks, stationName: stationName)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }
}

/// Shown in place of the docks entry when Foil Mates' dock data isn't available:
/// opens the Foil Mates app, or the App Store when it isn't installed.
struct FoilMatesPromoBanner: View {
    @Environment(\.openURL) private var openURL

    private func openFoilMates() {
        openURL(FoilDock.appURL) { opened in
            if !opened { openURL(FoilDock.appStoreURL) }
        }
    }

    var body: some View {
        Button(action: openFoilMates) {
            FoilMatesCompactRow(
                title: "Find nearby docks",
                detail: "Foil Mates",
                trailingSystemImage: "arrow.up.right"
            )
        }
        .buttonStyle(.plain)
        .padding(.horizontal)
        .accessibilityHint("Opens the Foil Mates app")
    }
}

struct FoilMatesDocksSheet: View {
    let docks: [FoilDock]
    let stationName: String
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 12) {
                    Image("foilmates_icon")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 40, height: 40)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 3) {
                        Text("Foil docks nearby")
                            .font(.title3.bold())
                            .foregroundColor(Color("text-color"))
                        Text("Near \(stationName) · from the Foil Mates community")
                            .font(.footnote)
                            .foregroundColor(Color("text-color").opacity(0.7))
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

                ForEach(docks) { dock in
                    Button(action: { open(dock) }) {
                        FoilDockRow(dock: dock)
                    }
                    .buttonStyle(.plain)
                }

                Label("You can hide this in Settings › Display Options", systemImage: "gearshape")
                    .font(.footnote)
                    .foregroundColor(Color("text-color").opacity(0.7))
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
            }
            .padding(.horizontal, 16)
            .padding(.top, 20)
            .padding(.bottom, 24)
        }
        .background(Color("background-color"))
    }

    private func open(_ dock: FoilDock) {
        guard let url = dock.spotURL else { return }
        openURL(url)
    }
}

private struct FoilDockRow: View {
    let dock: FoilDock

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(dock.name)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(Color("text-color"))
                Spacer()
                Text(dock.formattedDistance)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.accentColor)
            }

            if !dock.featureLabels.isEmpty {
                FlowLayout(spacing: 6) {
                    ForEach(dock.featureLabels, id: \.self) { label in
                        Text(label)
                            .font(.caption)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.blue.opacity(0.1))
                            .foregroundColor(Color("text-color"))
                            .cornerRadius(10)
                    }
                }
            }

            HStack(spacing: 5) {
                Text("Open in Foil Mates")
                Image(systemName: "arrow.up.right.square")
            }
            .font(.subheadline)
            .foregroundColor(.blue)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color(.systemBackground))
                .shadow(color: Color.black.opacity(0.06), radius: 2, x: 0, y: 1)
        )
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the spot in Foil Mates")
    }
}

/// Wraps its children onto new lines when they don't fit the width.
private struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, widest: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > maxWidth {
                y += rowHeight + spacing
                x = 0
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: widest, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                y += rowHeight + spacing
                x = bounds.minX
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
