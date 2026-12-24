import SwiftUI

/// The one screen. The map lies behind everything, and the panels are arranged over it.
///
/// It has two layouts: a start with a large round button, and results with everything smaller.
struct FinderScreen: View {
    private static let answersID = "answers"

    let finder: Finder

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Namespace private var shapes
    @FocusState private var focus: SearchField?
    @AccessibilityFocusState private var isAnswerFocused: Bool
    @State private var query = ""
    @State private var showsResults = false
    /// The part of the screen where the map can be seen.
    @State private var gap = CGRect.zero

    private var isSearching: Bool { focus != nil }

    var body: some View {
        GeometryReader { screen in
            // iPads, and phones on their side, where stacked panels would leave no room for the map.
            let isWide = screen.size.width >= 700 || (screen.size.width >= 560 && screen.size.width > screen.size.height)
            // With very large text the panels need the whole screen, so the map scrolls with them.
            let isMapInline = typeSize.isAccessibilitySize && !isWide && showsResults

            ZStack {
                if isMapInline {
                    Color.page.ignoresSafeArea()
                } else {
                    backdrop.ignoresSafeArea()
                }

                switch finder.data {
                case .loading:
                    ProgressView(Strings.loading).padding(24).panel()
                case .failed:
                    LoadFailure { Task { await finder.load() } }
                case .ready(let data) where data.pharmacies.isEmpty:
                    Text(Strings.empty).padding(24).panel()
                case .ready(let data):
                    if !showsResults {
                        startLayout(data, screen: screen, isWide: isWide)
                    } else if isWide {
                        wideResults(data, height: screen.size.height)
                    } else if isMapInline {
                        largeTextResults(data)
                    } else {
                        phoneResults(data, screen: screen)
                    }
                }
            }
        }
        .background(Color.page)
        .foregroundStyle(Color.ink)
        .tint(Color.brand)
        .task { await finder.load() }
        .onChange(of: finder.answerCount) { presentAnswer() }
        .onChange(of: isSearching) { if !isSearching { updateLayout() } }
        .onChange(of: finder.isLocating) {
            if finder.isLocating { announce(Strings.locating) }
        }
        .onChange(of: finder.problem) {
            if let problem = finder.problem { announce(Strings.explain(problem)) }
        }
    }

    // MARK: Layouts

    @ViewBuilder private var backdrop: some View {
        #if DEBUG
            // The accessibility audit reports the town names that Apple draws on the map as missing text.
            // The tests take the map away for that one check, so that it can cover all of our own text.
            if ProcessInfo.processInfo.arguments.contains("-without-map") {
                Color.page
            } else {
                map
            }
        #else
            map
        #endif
    }

    private var map: some View {
        PharmacyMap(finder: finder, gap: gap, isActive: showsResults, onTap: endSearch)
    }

    private func startLayout(_ data: AppData, screen: GeometryProxy, isWide: Bool) -> some View {
        // Surfaces reach the screen's edges, and their content stays clear of the clock and home bar.
        let homeBar = isSearching ? 0 : screen.safeAreaInsets.bottom
        return ScrollView {
            VStack(spacing: 0) {
                VStack(spacing: 10) {
                    Text(Strings.title)
                        .font((isSearching ? Font.title2 : .largeTitle).bold())
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    if !isSearching { Text(Strings.intro) }
                }
                .multilineTextAlignment(.center)
                .padding(.horizontal, 20)
                .padding(.top, screen.safeAreaInsets.top + 16)
                .padding(.bottom, isSearching ? 24 : 48)
                .frame(maxWidth: .infinity)
                .background {
                    // Solid behind the words, however tall they are, then a fade into the map.
                    VStack(spacing: 0) {
                        Color.page
                        LinearGradient(
                            colors: [.page, .page.opacity(0)], startPoint: .top, endPoint: .bottom
                        )
                        .frame(height: 44)
                    }
                }

                // While someone types, the keyboard needs the room that the button takes.
                if !isSearching {
                    Spacer(minLength: 12)
                    LocateButton(
                        isLocating: finder.isLocating, isCompact: false, screen: screen.size,
                        isWide: isWide, shapes: shapes, action: locate)
                    Spacer(minLength: 24)
                }

                VStack(alignment: .leading, spacing: 14) {
                    ProblemNotice(problem: finder.problem)
                    searchField(data, isCompact: false)
                    if !isSearching { DataNote(snapshotDate: data.snapshotDate) }
                }
                .padding(20)
                .padding(.bottom, isWide ? 0 : homeBar)
                .frame(maxWidth: isWide ? 480 : .infinity)
                .panel(isFloating: isWide)
                .padding(.bottom, isWide ? 24 + homeBar : 0)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { panel in
                    if isSearching { return }
                    // Keeps Apple's map credit above the panel.
                    gap = isWide ? .zero : CGRect(x: 0, y: 0, width: panel.width, height: max(panel.minY, 0))
                }

                if isSearching { Spacer(minLength: 0) }
            }
            .frame(maxWidth: .infinity, minHeight: screen.size.height + screen.safeAreaInsets.top + homeBar)
        }
        .scrollBounceBehavior(.basedOnSize)
        .plainScrollEdges()
        .scrollDismissesKeyboard(.interactively)
        .ignoresSafeArea(.container, edges: .vertical)
    }

    private func phoneResults(_ data: AppData, screen: GeometryProxy) -> some View {
        let height = screen.size.height
        // The list scrolls to the screen's edge, and its end stays above the home bar.
        let homeBar = isSearching ? 0 : screen.safeAreaInsets.bottom
        return VStack(spacing: 0) {
            FittingScrollView(maxHeight: isSearching ? height : height * 0.45) { controls(data) }
                .background { Color.surface.ignoresSafeArea().shadow(color: .black.opacity(0.15), radius: 6) }
                .zIndex(1)
            if isSearching {
                Spacer(minLength: 0)
            } else {
                mapGap.frame(minHeight: 170)
                FittingScrollView(maxHeight: height * 0.5 + homeBar, scrollsTo: finder.openID) {
                    answers(data).padding(.bottom, homeBar)
                }
                .panel(isFloating: false)
            }
        }
        .ignoresSafeArea(.container, edges: .bottom)
    }

    private func wideResults(_ data: AppData, height: CGFloat) -> some View {
        HStack(spacing: 0) {
            FittingScrollView(maxHeight: height - 24, scrollsTo: finder.openID) {
                controls(data)
                if !isSearching {
                    Divider().overlay(Color.line)
                    answers(data)
                }
            }
            .frame(width: 400)
            .panel(isFloating: true)
            .padding(12)
            .frame(maxHeight: .infinity, alignment: .top)
            mapGap
        }
    }

    private func largeTextResults(_ data: AppData) -> some View {
        ScrollViewReader { scroller in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    controls(data)
                    if !isSearching {
                        answers(data).id(Self.answersID)
                        PharmacyMap(finder: finder, gap: nil, isActive: true, onTap: endSearch)
                            .frame(height: 320)
                    }
                }
                .background(Color.surface)
            }
            .onChange(of: finder.openID) {
                if let id = finder.openID { scroller.scrollTo(id) }
            }
            .plainScrollEdges()
            // The controls fill the screen at this size, so go straight to the answer.
            .onChange(of: finder.answerCount, initial: true) {
                scroller.scrollTo(Self.answersID, anchor: .top)
            }
        }
    }

    // MARK: Pieces

    private func controls(_ data: AppData) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(Strings.title)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            ProblemNotice(problem: finder.problem)
            // Side by side, or stacked when the text is too large for that.
            let row = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
                : AnyLayout(HStackLayout(alignment: .top, spacing: 14))
            row {
                LocateButton(
                    isLocating: finder.isLocating, isCompact: true, screen: .zero,
                    isWide: false, shapes: shapes, action: locate)
                searchField(data, isCompact: true)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func answers(_ data: AppData) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if let origin = finder.origin {
                ResultsList(
                    origin: origin, results: finder.results, openID: finder.openID,
                    isAnswerFocused: $isAnswerFocused,
                    onToggle: { id in animate { finder.toggle(id) } })
            }
            DataNote(snapshotDate: data.snapshotDate)
                .padding(.horizontal, 20)
                .padding(.vertical, 8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func searchField(_ data: AppData, isCompact: Bool) -> some View {
        if let places = data.places {
            PlaceSearch(
                places: places, isCompact: isCompact, query: $query, focus: $focus,
                onChoose: { place in
                    finder.choose(place)
                    // At once, or the start screen shows for a moment between typing and results.
                    updateLayout()
                })
        } else {
            Text(Strings.placesFailed)
        }
    }

    /// An empty area that lets touches through to the map and reports where it is.
    private var mapGap: some View {
        Color.clear
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .allowsHitTesting(false)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { area in
                // The panels settle over a few layout passes. Changes made during those passes do not
                // restart the map's task, so this waits for the pass to finish.
                Task { gap = area }
            }
    }

    // MARK: Actions

    private func locate() {
        Task { await finder.locate() }
    }

    private func endSearch() {
        focus = nil
    }

    private func animate(_ change: () -> Void) {
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.35), change)
    }

    /// The layout waits until typing ends, so a slow location never takes the keyboard away.
    private func updateLayout() {
        animate { showsResults = finder.origin != nil }
    }

    /// Moves VoiceOver to the answer. If someone is typing, it only says the answer.
    private func presentAnswer() {
        guard let origin = finder.origin else { return }
        if isSearching {
            announce(answerSummary(origin: origin, results: finder.results))
            return
        }
        updateLayout()
        Task {
            // The heading has to be on screen before it can take focus.
            try? await Task.sleep(for: .milliseconds(600))
            isAnswerFocused = true
        }
    }

    private func announce(_ message: String) {
        AccessibilityNotification.Announcement(message).post()
    }
}

private struct LoadFailure: View {
    let onRetry: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(Strings.loadFailed)
            Button(Strings.retry, action: onRetry).buttonStyle(.brandCapsule)
        }
        .padding(24)
        .panel()
    }
}

private struct ProblemNotice: View {
    let problem: LocationProblem?

    var body: some View {
        if let problem {
            VStack(alignment: .leading, spacing: 4) {
                Text(Strings.explain(problem))
                if problem == .denied, let settings = URL(string: UIApplication.openSettingsURLString) {
                    Link(destination: settings) {
                        Text(Strings.openSettings)
                            .fontWeight(.semibold)
                            .underline()
                            .frame(minHeight: 44)
                    }
                }
            }
            .notice()
        }
    }
}
