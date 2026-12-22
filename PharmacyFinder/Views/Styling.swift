import SwiftUI

extension View {
    /// From iOS 26, scroll views blur and tint their edges, which washes out text on our solid panels.
    @ViewBuilder
    func plainScrollEdges() -> some View {
        if #available(iOS 26, *) { scrollEdgeEffectHidden() } else { self }
    }

    /// A solid surface over the map. Rounded on every side when it floats, or only at the top.
    func panel(isFloating: Bool = true) -> some View {
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: 20, bottomLeadingRadius: isFloating ? 20 : 0,
            bottomTrailingRadius: isFloating ? 20 : 0, topTrailingRadius: 20)
        return clipShape(shape)
            .background {
                shape.fill(Color.surface)
                    .shadow(color: .black.opacity(0.15), radius: 8)
            }
    }

    /// A highlighted message.
    func notice() -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(Color.notice, in: .rect(cornerRadius: 10))
    }
}

struct BrandCapsuleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .fontWeight(.semibold)
            .foregroundStyle(Color.onBrand)
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .frame(minHeight: 44)
            .background(Color.brand, in: .rect(cornerRadius: 24))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

extension ButtonStyle where Self == BrandCapsuleStyle {
    static var brandCapsule: BrandCapsuleStyle { BrandCapsuleStyle() }
}

/// As tall as its content, up to a limit. Past that it scrolls.
struct FittingScrollView<Content: View>: View {
    let maxHeight: CGFloat
    /// Keeps this row in view when it changes.
    var scrollsTo: String?
    @ViewBuilder let content: Content
    @State private var contentHeight: CGFloat?

    var body: some View {
        ScrollViewReader { scroller in
            ScrollView {
                VStack(spacing: 0) { content }
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
            .plainScrollEdges()
            .frame(height: min(contentHeight ?? maxHeight, maxHeight))
            .onChange(of: scrollsTo) {
                guard let scrollsTo else { return }
                withAnimation { scroller.scrollTo(scrollsTo) }
            }
        }
    }
}
