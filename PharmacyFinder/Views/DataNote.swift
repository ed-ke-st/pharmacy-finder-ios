import SwiftUI

/// Where the data comes from, how old it is and what happens to a location.
struct DataNote: View {
    private static let staleAfter: TimeInterval = 92 * 24 * 60 * 60

    let snapshotDate: Date
    @State private var isOpen = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if -snapshotDate.timeIntervalSinceNow > Self.staleAfter { Text(Strings.oldData) }
            DisclosureGroup(isExpanded: $isOpen) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(Strings.dataNote(formatDate(snapshotDate)))
                    Text(Strings.mapPrivacy)
                    credit(Strings.catalogueCredit, "https://www.suomi.fi/")
                    credit(Strings.osmCredit, "https://www.openstreetmap.org/copyright")
                    credit(Strings.placesCredit, "https://www.geonames.org/")
                    credit(Strings.placesLicense, "https://creativecommons.org/licenses/by/4.0/")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } label: {
                Text(Strings.about)
                    .underline()
                    .multilineTextAlignment(.leading)
                    .frame(minHeight: 44)
            }
        }
        .font(.subheadline)
        .foregroundStyle(Color.muted)
        .tint(Color.muted)
    }

    private func credit(_ text: String, _ address: String) -> some View {
        Link(destination: URL(string: address)!) {
            Text(text).underline().multilineTextAlignment(.leading).frame(minHeight: 44)
        }
    }
}
