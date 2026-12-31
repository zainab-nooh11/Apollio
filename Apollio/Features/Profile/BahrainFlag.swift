//
//  BahrainFlag.swift
//  Apollio
//
//  Created by Zainab Nooh on 31/12/2026.
//

import SwiftUI

/// Two waving Bahraini flags on poles crossed behind a round medal, as part of the Bahrain badges.
/// The white side is always beside the pole, so the left flag is the mirror image of the right one.
/// Decorative, so VoiceOver skips it.
struct BahrainFlagPair: View {
    /// The medal's diameter.
    let size: CGFloat

    var body: some View {
        ZStack {
            FlagOnPole(size: size).scaleEffect(x: -1)
            FlagOnPole(size: size)
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

/// The right-hand flag. Drawn upright above the medal's centre, then tilted outwards, so the
/// cloth follows the medal's edge like a laurel branch.
private struct FlagOnPole: View {
    let size: CGFloat

    var body: some View {
        let width = size * 0.42
        let height = width * 0.6
        let bottom = size * 0.53          // the cloth starts just outside the medal
        ZStack {
            Capsule()
                .fill(LinearGradient(colors: [Color(white: 0.85), Color(white: 0.5)], startPoint: .leading, endPoint: .trailing))
                .frame(width: size * 0.035, height: bottom + height + size * (0.04 + 0.62))
                .offset(y: -(bottom + height + size * (0.04 - 0.62)) / 2)
            Circle()
                .fill(Color(white: 0.7))
                .frame(width: size * 0.07)
                .offset(y: -(bottom + height + size * 0.05))
            cloth
                .frame(width: width, height: height)
                .offset(x: width / 2, y: -(bottom + height / 2))
        }
        .rotationEffect(.degrees(40))
    }

    private var cloth: some View {
        ZStack {
            FlagCloth(part: .whole).fill(.white)
            FlagCloth(part: .red).fill(Color.bahrainRed)
            // Soft folds, so the cloth looks like it's moving.
            FlagCloth(part: .whole).fill(LinearGradient(stops: [
                .init(color: .black.opacity(0.10), location: 0),
                .init(color: .clear, location: 0.2),
                .init(color: .black.opacity(0.28), location: 0.5),
                .init(color: .white.opacity(0.22), location: 0.76),
                .init(color: .black.opacity(0.16), location: 1)
            ], startPoint: .leading, endPoint: .trailing))
            // Keeps the white side visible on light backgrounds.
            FlagCloth(part: .whole).stroke(.black.opacity(0.22), lineWidth: 0.5)
        }
    }
}

/// Bahrain's flag (5:3) with a gentle wave: white beside the pole, then red, joined by five white points.
private struct FlagCloth: Shape {
    enum Part { case whole, red }
    let part: Part

    func path(in rect: CGRect) -> Path {
        // A point on the flat flag (0 to 1), moved by the wave. The side on the pole stays still.
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            let wave = sin(x * 2 * .pi) * min(x * 2.5, 1) * rect.height * 0.13
            return CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height - wave)
        }
        let steps = 24
        let points = 5
        var outline: [CGPoint] = []
        let start: CGFloat = part == .whole ? 0 : 0.25
        for step in 0...steps { outline.append(point(start + (1 - start) * CGFloat(step) / CGFloat(steps), 0)) }
        for step in 0...steps { outline.append(point(1 - (1 - start) * CGFloat(step) / CGFloat(steps), 1)) }
        if part == .red {
            // Back up the serrated edge: five white points towards the red.
            for index in (0..<points).reversed() {
                outline.append(point(0.42, (CGFloat(index) + 0.5) / CGFloat(points)))
                outline.append(point(0.25, CGFloat(index) / CGFloat(points)))
            }
        }
        return Path { $0.addLines(outline); $0.closeSubpath() }
    }
}

#Preview {
    BahrainFlagPair(size: 200)
}
