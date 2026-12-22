import SwiftUI

/// Past this, a gap in the data is as likely as a real gap between pharmacies.
private let farAwayMetres = 10_000.0

private extension Pharmacy {
    var displayName: String { name ?? Strings.unnamed }

    /// Says when the street is missing, and never invents one.
    var address: String {
        let town = [postcode, city].compactMap(\.self).joined(separator: " ")
        return [street ?? Strings.noAddress, town].filter { !$0.isEmpty }.joined(separator: ", ")
    }

    /// Only the pharmacy goes in the link. The person's own location is never sent.
    var directionsURL: URL {
        URL(string: "https://www.google.com/maps/dir/?api=1&destination=\(coordinates.latitude),\(coordinates.longitude)")!
    }
}

/// What VoiceOver says after a search: the answer, then any reason to doubt it.
func answerSummary(origin: Origin, results: [RankedPharmacy]) -> String {
    guard let nearest = results.first else { return "" }
    var parts = [Strings.announce(nearest.pharmacy.displayName, spokenDistance(nearest.distance))]
    if nearest.distance > farAwayMetres { parts.append(Strings.farAway) }
    if let accuracy = origin.accuracy, results.isTooCloseToCall(accuracy: accuracy) {
        parts.append(Strings.tooClose(spokenDistance(accuracy)))
    }
    return parts.joined(separator: " ")
}

struct ResultsList: View {
    let origin: Origin
    let results: [RankedPharmacy]
    let openID: String?
    @AccessibilityFocusState.Binding var isAnswerFocused: Bool
    let onToggle: (String) -> Void

    private var heading: String {
        switch origin {
        case .device: Strings.nearestToYou
        case .place(let place): Strings.nearestTo(place.label)
        }
    }

    private var isFar: Bool { (results.first?.distance ?? 0) > farAwayMetres }
    /// The location's accuracy, when it leaves doubt about which pharmacy is nearest.
    private var doubtfulAccuracy: Double? {
        origin.accuracy.flatMap { results.isTooCloseToCall(accuracy: $0) ? $0 : nil }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(heading)
                .font(.headline)
                .foregroundStyle(Color.muted)
                // Focus lands here, so VoiceOver says the answer straight away.
                .accessibilityValue(answerSummary(origin: origin, results: results))
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($isAnswerFocused)
                .accessibilityIdentifier("answer")
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 6)

            if isFar { farAwayNotice }
            if let doubtfulAccuracy {
                Text(Strings.tooClose(formatDistance(doubtfulAccuracy)))
                    .font(.subheadline)
                    .notice()
                    .padding(.horizontal, 20)
                    .padding(.vertical, 6)
            }

            ForEach(results) { result in
                ResultRow(result: result, isOpen: result.id == openID) { onToggle(result.id) }
                    .id(result.id)
                Divider().overlay(Color.line)
            }

            Text(footnote)
                .font(.subheadline)
                .foregroundStyle(Color.muted)
                .padding(.horizontal, 20)
                .padding(.top, 12)
        }
    }

    private var farAwayNotice: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(origin.accuracy == nil ? Strings.farAway : "\(Strings.farAway) \(Strings.farAwayAbroad)")
            Link(destination: URL(string: "https://www.apteekki.fi/")!) {
                Text(Strings.officialSearch)
                    .fontWeight(.semibold)
                    .underline()
                    .multilineTextAlignment(.leading)
                    .frame(minHeight: 44)
            }
        }
        .font(.subheadline)
        .notice()
        .padding(.horizontal, 20)
        .padding(.vertical, 6)
    }

    private var footnote: String {
        guard let accuracy = origin.accuracy, doubtfulAccuracy == nil else { return Strings.straightLine }
        return "\(Strings.straightLine) \(Strings.accuracy(formatDistance(accuracy)))"
    }
}

private struct ResultRow: View {
    let result: RankedPharmacy
    let isOpen: Bool
    let onToggle: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: onToggle) {
                let row = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                    : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 16))
                row {
                    Text(result.pharmacy.displayName)
                        .font(isOpen ? .title3.bold() : .body.weight(.semibold))
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(formatDistance(result.distance))
                        .font(isOpen ? .title.bold() : .body)
                        .monospacedDigit()
                        .foregroundStyle(isOpen ? Color.brand : Color.ink)
                        .fixedSize()
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .frame(minHeight: 48)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(result.pharmacy.displayName), \(spokenDistance(result.distance))")
            .accessibilityValue(isOpen ? Strings.expanded : Strings.collapsed)

            if isOpen {
                details
                    .padding(.horizontal, 20)
                    .padding(.bottom, 16)
                    .transition(.opacity)
            }
        }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(result.pharmacy.address)
            Text(Strings.hours)
                .font(.subheadline)
                .foregroundStyle(Color.muted)
            Link(destination: result.pharmacy.directionsURL) {
                HStack(spacing: 8) {
                    Text(Strings.directions).multilineTextAlignment(.leading)
                    Image(systemName: "arrow.up.right").imageScale(.small)
                }
            }
            .buttonStyle(.brandCapsule)
            .accessibilityLabel(Strings.directions(to: result.pharmacy.displayName))
            .accessibilityInputLabels([Strings.directions])
            .accessibilityHint(Strings.leavesApp)
            .accessibilityIdentifier("directions")
            .padding(.top, 8)
        }
    }
}
