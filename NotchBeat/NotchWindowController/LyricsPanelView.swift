import SwiftUI

/// Synced lyrics on a Liquid Glass sheet (PRD F3) — the one surface the brief
/// wants to lean into real glass. The current line sits bold and full-size;
/// neighbors are smaller and faded, and the list auto-scrolls with playback.
struct LyricsPanelView: View {
    @ObservedObject var lyrics: LyricsService
    let track: NowPlaying
    let layout: NotchLayout
    var accent: Color = .white

    private var panelShape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(
            bottomLeadingRadius: NotchLayout.panelBottomRadius,
            bottomTrailingRadius: NotchLayout.panelBottomRadius,
            style: .continuous
        )
    }

    var body: some View {
        LiquidGlassPanel(shape: panelShape) {
            ZStack(alignment: .top) {
                VStack(spacing: 0) {
                    Color.clear.frame(height: layout.notchSize.height)
                    body(for: lyrics.state)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                // Black cap over the camera housing so the cutout stays crisp
                // against the translucent glass.
                UnevenRoundedRectangle(bottomLeadingRadius: 10, bottomTrailingRadius: 10, style: .continuous)
                    .fill(.black)
                    .frame(width: layout.notchSize.width + 24, height: layout.notchSize.height)
            }
        }
        .frame(width: layout.lyricsPanelSize.width, height: layout.lyricsPanelSize.height)
        .task(id: track.trackID) { lyrics.load(for: track) }
    }

    @ViewBuilder
    private func body(for state: LyricsService.LoadState) -> some View {
        switch state {
        case .idle, .loading:
            centered {
                ProgressView()
                    .controlSize(.small)
                    .tint(.white)
            }
        case .loaded(.synced(let lines)):
            SyncedLyricsView(lines: lines, track: track, currentColor: accent)
        case .loaded(.plain(let text)):
            PlainLyricsView(text: text)
        case .loaded(.unavailable):
            centered {
                VStack(spacing: 8) {
                    Image(systemName: "music.note.list")
                        .font(.system(size: 22))
                        .foregroundStyle(.white.opacity(0.5))
                    Text("No lyrics found")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.6))
                }
            }
        }
    }

    private func centered<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content().frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Auto-scrolling synced lyrics. A light timer advances the current line off
/// the estimated playback position (interpolated between ~2.5s polls). Shared
/// by the notch lyrics panel and the lock screen (which passes larger fonts);
/// the defaults match the notch's original sizing.
struct SyncedLyricsView: View {
    let lines: [LyricLine]
    let track: NowPlaying
    var currentSize: CGFloat = 16
    var otherSize: CGFloat = 13
    var lineSpacing: CGFloat = 10
    var horizontalPadding: CGFloat = 24
    /// Color of the line currently being sung (album-art accent); default white.
    var currentColor: Color = .white
    /// Round 10: fades lines to transparent as they approach the top/bottom
    /// edges (the lock screen's reference look). Off by default — the notch
    /// panel already clips to its own glass shape and doesn't want this.
    var edgeFade: Bool = false
    /// Round 12: gives empty ("♪" instrumental) lines extra breathing room
    /// above and below, so they read as a deliberate section break instead
    /// of just another cramped row (reference photo). Off by default.
    var expandNoteGaps: Bool = false

    @State private var currentIndex = 0

    private let tick = Timer.publish(every: 0.25, on: .main, in: .common).autoconnect()

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: lineSpacing) {
                    // Breathing room so the first and last lines can still
                    // center under the highlight.
                    Spacer().frame(height: 40)
                    ForEach(lines) { line in
                        lineView(line)
                            .padding(.vertical, expandNoteGaps && line.text.isEmpty ? lineSpacing : 0)
                            .id(line.index)
                    }
                    Spacer().frame(height: 60)
                }
                .padding(.horizontal, horizontalPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .modifier(EdgeFadeMask(enabled: edgeFade))
            .onReceive(tick) { _ in
                let position = track.estimatedProgress(at: Date())
                let index = indexOfLine(at: position)
                guard index != currentIndex else { return }
                currentIndex = index
                withAnimation(.easeInOut(duration: 0.35)) {
                    proxy.scrollTo(index, anchor: .center)
                }
            }
        }
    }

    @ViewBuilder
    private func lineView(_ line: LyricLine) -> some View {
        let isCurrent = line.index == currentIndex
        let distance = abs(line.index - currentIndex)
        Text(line.text.isEmpty ? "♪" : line.text)
            .font(.system(size: isCurrent ? currentSize : otherSize, weight: isCurrent ? .bold : .medium))
            .foregroundStyle(isCurrent ? currentColor : Color.white.opacity(lineOpacity(distance: distance)))
            // Distance blur (reference photo): the immediate neighbor stays
            // crisp, lines two-or-more away blur — only when edgeFade is on.
            .blur(radius: edgeFade && distance >= 2 ? min(CGFloat(distance - 1) * 1.5, 3) : 0)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .animation(.easeInOut(duration: 0.25), value: isCurrent)
    }

    private func lineOpacity(distance: Int) -> Double {
        guard edgeFade else { return 0.38 }
        switch distance {
        case 0: return 1
        case 1: return 0.7
        default: return 0.32
        }
    }

    /// Index of the last line whose timestamp has passed (the line being sung).
    private func indexOfLine(at position: TimeInterval) -> Int {
        var index = 0
        for (i, line) in lines.enumerated() where line.time <= position {
            index = i
        }
        return index
    }
}

/// Unsynced fallback: static, scrollable plain text. Shared by both surfaces.
struct PlainLyricsView: View {
    let text: String
    var fontSize: CGFloat = 13
    var horizontalPadding: CGFloat = 24
    var edgeFade: Bool = false

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            Text(text)
                .font(.system(size: fontSize, weight: .medium))
                .foregroundStyle(.white.opacity(0.75))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, 16)
        }
        .modifier(EdgeFadeMask(enabled: edgeFade))
    }
}

/// Round 10: fades content to transparent at the top/bottom edges of a
/// scrolling container (the lock screen's lyrics look, per reference photo).
/// A no-op when `enabled` is false, so existing callers are unaffected.
private struct EdgeFadeMask: ViewModifier {
    let enabled: Bool

    func body(content: Content) -> some View {
        if enabled {
            content.mask(
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0),
                        .init(color: .black, location: 0.12),
                        .init(color: .black, location: 0.88),
                        .init(color: .clear, location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
        } else {
            content
        }
    }
}
