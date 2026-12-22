import SwiftUI

/// The large and the small search field. They have separate names, so that the focus
/// cannot pass from one to the other when they swap, which would bring the keyboard back.
enum SearchField {
    case start, compact
}

/// Finds a town or district in the bundled list. Nothing typed here leaves the device.
struct PlaceSearch: View {
    private static let maximumMatches = 6

    let places: [Place]
    /// Hides the hint once there are results.
    let isCompact: Bool
    @Binding var query: String
    @FocusState.Binding var focus: SearchField?
    let onChoose: (Place) -> Void

    private var field: SearchField { isCompact ? .compact : .start }
    private var isSearching: Bool { focus == field }

    @State private var wasSubmittedEmpty = false

    var body: some View {
        // The list is only open while typing. After a choice the field shows the chosen name.
        let matches = isSearching ? places.matching(query) : []
        let shown = matches.prefix(Self.maximumMatches)
        let hasQuery = isSearching && !query.trimmingCharacters(in: .whitespaces).isEmpty

        VStack(alignment: .leading, spacing: 5) {
            Text(isCompact ? Strings.placeShort : Strings.orPlace)
                .font(isCompact ? .caption.weight(.semibold) : .headline)
                .accessibilityHidden(true)
            if !isCompact && !isSearching {
                Text(Strings.placeHint)
                    .font(.subheadline)
                    .foregroundStyle(Color.muted)
                    .accessibilityHidden(true)
                    .padding(.bottom, 6)
            }
            searchBox

            if wasSubmittedEmpty {
                Text(Strings.placeEmpty).font(.subheadline).padding(.top, 6)
            } else if hasQuery && matches.isEmpty {
                Text(Strings.noPlaces).font(.subheadline).padding(.top, 6)
            }
            if !shown.isEmpty { list(shown) }
        }
        .onChange(of: query) { wasSubmittedEmpty = false }
        .task(id: query) {
            guard hasQuery else { return }
            // Waits for a pause in typing, so VoiceOver is not interrupted at every letter.
            try? await Task.sleep(for: .milliseconds(700))
            guard !Task.isCancelled, isSearching else { return }
            let message = matches.isEmpty
                ? Strings.noPlaces
                : Strings.placeMatches(shown: shown.count, total: matches.count)
            AccessibilityNotification.Announcement(message).post()
        }
    }

    private var searchBox: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Color.muted)
                .accessibilityHidden(true)
            TextField(Strings.placeShort, text: $query, prompt: Text(verbatim: ""))
                .focused($focus, equals: field)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.words)
                .onSubmit(submit)
                .frame(minHeight: 48)
                .accessibilityLabel(Strings.placeShort)
                .accessibilityHint(Strings.placeHint)
                .accessibilityIdentifier("place")
            if isSearching && !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Color.muted)
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Strings.clearSearch)
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, 4)
        .background(Color.surface, in: .rect(cornerRadius: 24))
        .overlay { RoundedRectangle(cornerRadius: 24).strokeBorder(Color.field) }
        .contentShape(.rect)
        .onTapGesture { focus = field }
    }

    private func list(_ shown: ArraySlice<Place>) -> some View {
        VStack(spacing: 0) {
            ForEach(shown) { place in
                if place.id != shown.first?.id { Divider().overlay(Color.line) }
                Button {
                    choose(place)
                } label: {
                    Text(place.label)
                        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                        .padding(.horizontal, 16)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(Color.line) }
        .padding(.top, 8)
    }

    private func submit() {
        if let best = places.matching(query).first {
            choose(best)
        } else if query.trimmingCharacters(in: .whitespaces).isEmpty {
            wasSubmittedEmpty = true
            AccessibilityNotification.Announcement(Strings.placeEmpty).post()
        }
    }

    private func choose(_ place: Place) {
        query = place.label
        focus = nil
        onChoose(place)
    }
}
