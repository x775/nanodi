import SwiftUI

/// A single line of text that scrolls horizontally when it is wider than the
/// space available, so the whole string can be read. Text that fits is shown
/// statically, left-aligned. We use Core Animation to scroll the text. The
/// animation is automatically paused by the system whenever closed.
struct MarqueeText: View {
    let text: String
    var font: Font = .body
    var color: Color = .primary

    private let speed: CGFloat = 30
    private let trailingGap: CGFloat = 12
    private let endDelay: Double = 1.2

    @State private var textWidth: CGFloat = 0
    @State private var containerWidth: CGFloat = 0
    @State private var offset: CGFloat = 0

    private var overflow: CGFloat { textWidth - containerWidth }

    var body: some View {
        // Hidden base: defines the line height and fills the allotted width,
        // but stays compressible so it never forces the layout wider.
        Text(text)
            .font(font)
            .lineLimit(1)
            .hidden()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                GeometryReader { proxy in
                    Color.clear
                        .onAppear { containerWidth = proxy.size.width }
                        .onChange(of: proxy.size.width) { _, w in containerWidth = w }
                }
            }
            .overlay(alignment: .leading) {
                // Visible, full-width copy that actually scrolls. As an overlay
                // it has no effect on the size of the view above.
                Text(text)
                    .font(font)
                    .foregroundStyle(color)
                    .lineLimit(1)
                    .fixedSize()
                    .background {
                        GeometryReader { proxy in
                            Color.clear
                                .onAppear { textWidth = proxy.size.width }
                                .onChange(of: proxy.size.width) { _, w in textWidth = w }
                        }
                    }
                    .offset(x: offset)
            }
            .clipped()
            .onChange(of: text) { restart() }
            .onChange(of: overflow) { restart() }
            .onAppear { restart() }
    }

    private func restart() {
        // Snap back to the start, cancelling any animation in flight.
        withAnimation(.linear(duration: 0)) { offset = 0 }

        // Nothing to do when the text already fits.
        guard overflow > 1, containerWidth > 0 else { return }

        let distance = overflow + trailingGap
        let duration = max(Double(distance / speed), 2)
        withAnimation(
            .easeInOut(duration: duration)
                .delay(endDelay)
                .repeatForever(autoreverses: true)
        ) {
            offset = -distance
        }
    }
}
