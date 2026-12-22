import MapKit
import SwiftUI

/// Apple's map with a faint dot for every pharmacy and a pin for each result.
///
/// The list holds everything the map shows, so the pins are hidden from VoiceOver.
struct PharmacyMap: View {
    let finder: Finder
    /// Where the map can be seen between the panels. Nil when nothing covers it.
    let gap: CGRect?
    /// Before there is a result the map is only a backdrop.
    let isActive: Bool
    let onTap: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var camera = MapCameraPosition.rect(Self.overview)
    @State private var lastSeen = LastSeen(rect: Self.overview)
    @State private var dotLayer = DotLayer(covering: Self.overview, width: 400)
    @State private var frame = CGRect.zero

    /// Southern and central Finland, where most pharmacies are.
    private static let overview = MKMapRect(
        origin: MKMapPoint(CLLocationCoordinate2D(latitude: 66.6, longitude: 19.6)),
        size: MKMapSize()
    ).union(
        MKMapRect(
            origin: MKMapPoint(CLLocationCoordinate2D(latitude: 59.4, longitude: 31.6)),
            size: MKMapSize()))

    var body: some View {
        MapReader { reader in
            Map(position: $camera, interactionModes: interaction) {
                ForEach(dots) { pharmacy in
                    MapCircle(center: pharmacy.coordinates.forMapKit, radius: dotLayer.radius)
                        .foregroundStyle(Color.brand.opacity(0.8))
                }
                if isActive, let origin = finder.origin {
                    Annotation("", coordinate: origin.coordinates.forMapKit) { OriginDot() }
                    ForEach(finder.results) { result in
                        Annotation("", coordinate: result.pharmacy.coordinates.forMapKit, anchor: .bottom) {
                            PharmacyPin(
                                finder: finder, id: result.id,
                                pulse: result.id == finder.results.first?.id ? finder.answerCount : nil
                            ) {
                                onTap()
                                withAnimation(reduceMotion ? nil : .smooth) { finder.open(result.id) }
                            }
                        }
                    }
                }
            }
            .mapStyle(.standard(emphasis: .muted, pointsOfInterest: .excludingAll))
            .mapControls {}
            .safeAreaPadding(insets)
            // Margins that slide along with the panels would throw off the fit below.
            .animation(nil, value: insets)
            .onMapCameraChange(frequency: .onEnd) { context in
                lastSeen.rect = context.rect
                let updated = dotLayer.updated(for: context.rect, width: mapWidth)
                if updated != dotLayer { dotLayer = updated }
            }
            // A way to move the map without dragging.
            .onTapGesture { point in
                onTap()
                guard isActive, let centre = reader.convert(point, from: .local) else { return }
                move(to: lastSeen.rect.centred(on: MKMapPoint(centre)))
            }
        }
        .allowsHitTesting(isActive)
        .accessibilityHidden(!isActive)
        .overlay(alignment: .topTrailing) {
            if isActive {
                ZoomButtons { factor in move(to: lastSeen.rect.scaled(by: factor)) }
                    .padding(insets)
                    .padding(12)
            }
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame = $0 }
        .onChange(of: finder.openID) {
            // Someone may have moved the map away from the pharmacy they open in the list.
            guard let fit, let open = finder.results.first(where: { $0.id == finder.openID }) else { return }
            if !lastSeen.rect.contains(MKMapPoint(open.pharmacy.coordinates.forMapKit)) { move(to: fit) }
        }
        .task(id: fit) {
            guard let fit else { return }
            // The map has to take in its new margins first, or it fits the pins to the old ones.
            try? await Task.sleep(for: .milliseconds(150))
            if !Task.isCancelled { move(to: fit) }
        }
    }

    /// In the scrolling large-text layout, a one-finger drag must keep scrolling the page.
    private var interaction: MapInteractionModes {
        guard isActive else { return [] }
        return gap == nil ? [.zoom] : [.pan, .zoom]
    }

    private var mapWidth: Double { frame.width - insets.leading - insets.trailing }

    private var insets: EdgeInsets {
        guard let gap, !gap.isEmpty, !frame.isEmpty else { return EdgeInsets() }
        return EdgeInsets(
            top: max(0, gap.minY - frame.minY), leading: max(0, gap.minX - frame.minX),
            bottom: max(0, frame.maxY - gap.maxY), trailing: max(0, frame.maxX - gap.maxX))
    }

    /// Shows where we measured from, the sensible neighbours and whatever is selected.
    private var fit: MKMapRect? {
        guard isActive, let origin = finder.origin else { return nil }
        let open = finder.results.first { $0.id == finder.openID }
        let shown = finder.results.fittingOneView + [open].compactMap(\.self)
        return MapFit.rect(
            showing: [origin.coordinates] + shown.map(\.pharmacy.coordinates),
            in: (gap ?? frame).size)
    }

    private func move(to rect: MKMapRect) {
        // Going closer, dots sized for the wide view would swell into blobs, so shrink them first.
        if rect.width < lastSeen.rect.width { dotLayer = DotLayer(covering: rect, width: mapWidth) }
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.9)) { camera = .rect(rect) }
    }

    private var dots: [Pharmacy] {
        (finder.loaded?.pharmacies ?? []).filter {
            dotLayer.area.contains(MKMapPoint($0.coordinates.forMapKit))
        }
    }
}

/// Remembers what the map shows. It is a class so that writing to it does not redraw the view:
/// a redraw changes the map, which reports its position again, and so on without end.
@MainActor
private final class LastSeen {
    var rect: MKMapRect

    init(rect: MKMapRect) { self.rect = rect }
}

extension MKMapRect: @retroactive Equatable {
    public static func == (a: MKMapRect, b: MKMapRect) -> Bool { MKMapRectEqualToRect(a, b) }
}

private extension MKMapRect {
    func centred(on point: MKMapPoint) -> MKMapRect {
        MKMapRect(x: point.x - width / 2, y: point.y - height / 2, width: width, height: height)
    }

    func scaled(by factor: Double) -> MKMapRect {
        insetBy(dx: width * (1 - factor) / 2, dy: height * (1 - factor) / 2)
    }
}

/// Where the distances are measured from.
private struct OriginDot: View {
    var body: some View {
        Circle()
            .fill(Color.you)
            .frame(width: 12, height: 12)
            .padding(4)
            .background(.white, in: .circle)
            .shadow(radius: 2)
            .accessibilityHidden(true)
    }
}

/// Edward's pin. The open result's pin is larger, and the nearest one pulses.
private struct PharmacyPin: View {
    /// The pin looks up the open result itself. The map does not redraw a pin
    /// when a value that was passed in changes.
    let finder: Finder
    let id: Pharmacy.ID
    /// Changes with each answer to start the pulse again. Nil for all but the nearest.
    let pulse: Int?
    let onTap: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: onTap) {
            Image(.pin)
                .resizable()
                .scaledToFit()
                .frame(height: 56)
                .scaleEffect(finder.openID == id ? 1 : 0.65, anchor: .bottom)
                .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
        }
        .buttonStyle(.plain)
        .background(alignment: .bottom) {
            if let pulse, !reduceMotion {
                Pulse().id(pulse).offset(y: 32)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Three beats, then still. WCAG 2.2.2 asks for a pause control on motion past 5 seconds.
private struct Pulse: View {
    @State private var isSpread = false

    var body: some View {
        Circle()
            .fill(Color.brand)
            .frame(width: 64, height: 64)
            .scaleEffect(isSpread ? 1 : 0.25)
            .opacity(isSpread ? 0 : 0.45)
            .animation(.easeOut(duration: 1.6).repeatCount(3, autoreverses: false), value: isSpread)
            .onAppear { isSpread = true }
            .allowsHitTesting(false)
    }
}

private struct ZoomButtons: View {
    let onZoom: (_ factor: Double) -> Void

    var body: some View {
        VStack(spacing: 8) {
            button(Strings.zoomIn, symbol: "plus", factor: 0.5)
            button(Strings.zoomOut, symbol: "minus", factor: 2)
        }
    }

    private func button(_ label: String, symbol: String, factor: Double) -> some View {
        Button {
            onZoom(factor)
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Color.ink)
                .frame(width: 44, height: 44)
                .background(Color.surface, in: .circle)
                .overlay { Circle().strokeBorder(Color.field) }
                .shadow(color: .black.opacity(0.15), radius: 3)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
