import Foundation

private let appLocale = Locale(identifier: "en_GB")

/// 87 -> "90 m", 1234 -> "1.2 km", 24400 -> "24 km". For display only, never for ordering.
func formatDistance(_ metres: Double) -> String {
    distanceText(metres, metre: "m", kilometre: "km")
}

/// The same distance with its unit written out, so VoiceOver never has to guess what "m" means.
func spokenDistance(_ metres: Double) -> String {
    distanceText(metres, metre: "metres", kilometre: "kilometres")
}

private func distanceText(_ metres: Double, metre: String, kilometre: String) -> String {
    let tens = Int((metres / 10).rounded()) * 10
    if tens < 10 { return "under 10 \(metre)" }
    if tens < 1000 { return "\(tens) \(metre)" }
    let kilometres = metres / 1000
    let number = kilometres.formatted(
        .number
            .precision(.fractionLength(kilometres < 9.95 ? 1 : 0))
            .rounded(rule: .toNearestOrAwayFromZero)
            .locale(appLocale)
    )
    return "\(number) \(kilometre)"
}

/// "22 December 2026". The dataset's date has no time, so it is read and shown in UTC.
func formatDate(_ date: Date) -> String {
    var style = Date.FormatStyle(date: .long, time: .omitted, locale: appLocale)
    style.timeZone = .gmt
    return date.formatted(style)
}
