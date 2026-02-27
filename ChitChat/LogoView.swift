import SwiftUI

struct LogoView: View {
    var body: some View {
        ZStack {
            // Background badge
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(LinearGradient(colors: [Color.blue.opacity(0.85), Color.purple.opacity(0.85)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.15), lineWidth: 1)
                )

            // Speech bubbles forming a chat motif
            ZStack {
                // Left bubble
                Bubble()
                    .fill(.white)
                    .frame(width: 44, height: 36)
                    .offset(x: -18, y: -4)
                    .shadow(color: .black.opacity(0.1), radius: 3, x: 0, y: 2)

                // Right bubble
                Bubble(flip: true)
                    .fill(Color.white.opacity(0.9))
                    .frame(width: 44, height: 36)
                    .offset(x: 18, y: 8)
                    .shadow(color: .black.opacity(0.08), radius: 3, x: 0, y: 2)

                // Pen nib overlay to hint writing/coach
                PenNib()
                    .fill(LinearGradient(colors: [Color.indigo, Color.blue], startPoint: .top, endPoint: .bottom), style: FillStyle(eoFill: true, antialiased: true))
                    .frame(width: 26, height: 26)
                    .offset(y: -2)
                    .shadow(color: .black.opacity(0.12), radius: 3, x: 0, y: 2)
            }
            .padding(18)
        }
        .frame(width: 120, height: 120)
        .accessibilityLabel("Write&Learn")
    }
}

private struct Bubble: Shape {
    var flip: Bool = false

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let r = min(rect.width, rect.height) / 4
        let bubbleRect = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height - r)
        path.addRoundedRect(in: bubbleRect, cornerSize: CGSize(width: r, height: r))

        let tailWidth = r
        let tailHeight = r
        let tailX = flip ? bubbleRect.maxX - tailWidth * 1.2 : bubbleRect.minX + tailWidth * 0.2
        let tailY = bubbleRect.maxY

        path.move(to: CGPoint(x: tailX, y: tailY))
        path.addLine(to: CGPoint(x: tailX + (flip ? -tailWidth * 0.6 : tailWidth * 0.6), y: tailY + tailHeight))
        path.addLine(to: CGPoint(x: tailX + (flip ? -tailWidth * 1.2 : tailWidth * 1.2), y: tailY))
        path.closeSubpath()

        return path
    }
}

private struct PenNib: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height

        // Simple diamond-like nib
        path.move(to: CGPoint(x: w * 0.5, y: 0))
        path.addLine(to: CGPoint(x: w, y: h * 0.5))
        path.addLine(to: CGPoint(x: w * 0.5, y: h))
        path.addLine(to: CGPoint(x: 0, y: h * 0.5))
        path.closeSubpath()

        // Hole of nib
        let holeRect = CGRect(x: w * 0.42, y: h * 0.32, width: w * 0.16, height: h * 0.36)
        path.addEllipse(in: holeRect)

        return path
    }
}

#Preview {
    VStack(spacing: 16) {
        LogoView()
        Text("Write&Learn").font(.title2).bold()
    }
    .padding()
}

