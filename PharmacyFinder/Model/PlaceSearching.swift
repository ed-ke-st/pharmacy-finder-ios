import Foundation

/// Lower case without accents, so "jarvenpaa" finds Järvenpää and "abo" finds Åbo.
func foldedForSearch(_ text: String) -> String {
    let withoutAccents = text.decomposedStringWithCanonicalMapping.unicodeScalars
        .filter { $0.properties.generalCategory != .nonspacingMark }
    return String(String.UnicodeScalarView(withoutAccents))
        .lowercased()
        .split { $0.isWhitespace || $0 == "," }
        .joined(separator: " ")
}

extension [Place] {
    /// Places matching what the person typed. Exact names come first, followed by prefixes and then other matches.
    /// Within each group the file's order is kept: municipal centres, then largest first.
    func matching(_ query: String) -> [Place] {
        let wanted = foldedForSearch(query)
        guard !wanted.isEmpty else { return [] }
        var exact: [Place] = []
        var starts: [Place] = []
        var contains: [Place] = []
        for place in self {
            if place.searchNames.contains(wanted) {
                exact.append(place)
            } else if place.searchNames.contains(where: { $0.hasPrefix(wanted) }) {
                starts.append(place)
            } else if place.searchNames.contains(where: { $0.contains(wanted) }) {
                contains.append(place)
            }
        }
        return exact + starts + contains
    }
}
