//
//  TreeOfLifeIcon.swift
//  Apollio
//
//  Created by Zainab Nooh on 31/12/2026.
//

import SwiftUI

/// A simple silhouette of Bahrain's Tree of Life: a wide, flat canopy on low, spreading branches.
/// Used for the Heritage Keeper badge. Fill it with any colour.
struct TreeOfLifeIcon: Shape {
    /// Width divided by height.
    static let aspectRatio: CGFloat = 1.3

    var layoutDirectionBehavior: LayoutDirectionBehavior { .fixed }

    func path(in rect: CGRect) -> Path {
        // Drawn on a 130 × 100 grid.
        let scale = min(rect.width / 130, rect.height / 100)
        let origin = CGPoint(x: rect.midX - 65 * scale, y: rect.midY - 50 * scale)
        return Self.tree.applying(CGAffineTransform(a: scale, b: 0, c: 0, d: scale, tx: origin.x, ty: origin.y))
    }

    private static let tree: Path = {
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

        // Trunk, wider at the ground.
        var tree = Path { path in
            path.move(to: point(48, 100))
            path.addQuadCurve(to: point(59, 66), control: point(59, 92))
            path.addLine(to: point(71, 66))
            path.addQuadCurve(to: point(84, 100), control: point(71, 92))
            path.closeSubpath()
        }

        // Branches: from the trunk out to the canopy, thinner towards the ends.
        let branches: [(from: CGPoint, control: CGPoint, to: CGPoint, width: CGFloat)] = [
            (point(63, 74), point(44, 62), point(20, 44), 7),
            (point(67, 74), point(86, 62), point(110, 44), 7),
            (point(63, 70), point(54, 50), point(46, 30), 6),
            (point(67, 70), point(76, 50), point(85, 30), 6)
        ]
        for branch in branches {
            let line = Path { path in
                path.move(to: branch.from)
                path.addQuadCurve(to: branch.to, control: branch.control)
            }
            tree = tree.union(line.strokedPath(StrokeStyle(lineWidth: branch.width, lineCap: .round)))
        }

        // Canopy: low, wide clumps, with a flat underside so the branches stay visible.
        let clumps = [
            CGRect(x: 0, y: 24, width: 46, height: 22), CGRect(x: 84, y: 24, width: 46, height: 22),
            CGRect(x: 14, y: 9, width: 52, height: 26), CGRect(x: 64, y: 9, width: 52, height: 26),
            CGRect(x: 38, y: 0, width: 54, height: 28)
        ]
        for clump in clumps { tree = tree.union(Path(ellipseIn: clump)) }
        return tree
    }()
}

#Preview {
    TreeOfLifeIcon()
        .fill(.white)
        .frame(width: 260, height: 200)
        .padding(40)
        .background(Color.bahrainRed)
}
