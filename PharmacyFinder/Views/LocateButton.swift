import SwiftUI

/// The round button. Large at the start, and small once there are results.
struct LocateButton: View {
    let isLocating: Bool
    let isCompact: Bool
    let screen: CGSize
    let isWide: Bool
    let shapes: Namespace.ID
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    /// Grows with the text size, so the label keeps fitting inside the circle.
    @ScaledMetric(relativeTo: .headline) private var textFit: CGFloat = 104

    /// 30% of a phone's width, or 20% of a wide screen's, within sensible limits.
    private var diameter: CGFloat {
        if isCompact { return 48 }
        let share = isWide ? min(max(144, screen.width * 0.2), screen.height * 0.45) : screen.width * 0.3
        return min(max(share, textFit), screen.width * 0.75)
    }

    var body: some View {
        Button {
            if !isLocating { action() }
        } label: {
            if isCompact {
                let layout = typeSize.isAccessibilitySize
                    ? AnyLayout(HStackLayout(spacing: 12))
                    : AnyLayout(VStackLayout(spacing: 5))
                layout {
                    // Short for the button's full name. VoiceOver reads the full one.
                    Text(Strings.useLocationShort).font(.caption.weight(.semibold))
                    circle
                }
                .contentShape(.rect)
            } else {
                circle.contentShape(.circle)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isLocating ? Strings.locating : Strings.useLocation)
        .accessibilityInputLabels([Strings.useLocation, Strings.useLocationShort])
        .accessibilityIdentifier("locate")
    }

    private var circle: some View {
        VStack(spacing: diameter * 0.06) {
            LocateIcon().frame(width: iconSize, height: iconSize)
            if !isCompact {
                Text(isLocating ? Strings.locating : Strings.useLocation)
                    .font(isWide ? .title2.weight(.semibold) : .headline)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: diameter * 0.8)
            }
        }
        .foregroundStyle(Color.onBrand)
        .frame(width: diameter, height: diameter)
        .background {
            Circle()
                .fill(Color.brand)
                .shadow(color: .black.opacity(0.2), radius: 6, y: 3)
                .background { if isLocating && !reduceMotion { WaitingRing() } }
                .matchedGeometryEffect(id: "locate", in: shapes)
        }
    }

    private var iconSize: CGFloat { isCompact ? 24 : diameter * 0.28 }
}

/// Spreads out from the button while the location is being found.
private struct WaitingRing: View {
    @State private var isSpread = false

    var body: some View {
        Circle()
            .fill(Color.brand)
            .scaleEffect(isSpread ? 1.6 : 1)
            .opacity(isSpread ? 0 : 0.5)
            .animation(.easeOut(duration: 1.2).repeatForever(autoreverses: false), value: isSpread)
            .onAppear { isSpread = true }
    }
}

/// The same crosshair as the web app, drawn on a 24-point grid.
private struct LocateIcon: View {
    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 24, y: size.height / 24)
            var lines = Path()
            lines.addEllipse(in: CGRect(x: 5.5, y: 5.5, width: 13, height: 13))
            for (from, to) in [((12, 2), (12, 5.5)), ((12, 18.5), (12, 22)), ((2, 12), (5.5, 12)), ((18.5, 12), (22, 12))]
                as [((Double, Double), (Double, Double))] {
                lines.move(to: CGPoint(x: from.0, y: from.1))
                lines.addLine(to: CGPoint(x: to.0, y: to.1))
            }
            context.stroke(lines, with: .foreground, style: StrokeStyle(lineWidth: 2, lineCap: .round))
            context.fill(Path(ellipseIn: CGRect(x: 10, y: 10, width: 4, height: 4)), with: .foreground)
        }
        .accessibilityHidden(true)
    }
}
