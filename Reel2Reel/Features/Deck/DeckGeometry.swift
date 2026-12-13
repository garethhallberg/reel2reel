import CoreGraphics
import Foundation

/// Where everything sits on the deck plate, and the tape path between the reels. Pure maths, unit tested.
struct DeckGeometry: Equatable {
    let size: CGSize
    let reelDiameter: CGFloat
    let leftReel: CGPoint
    let rightReel: CGPoint
    let guideRadius: CGFloat = 13
    let leftGuide: CGPoint
    let rightGuide: CGPoint
    let tapeY: CGFloat
    let headOrigins: [CGFloat]
    let headWidth: CGFloat = 38
    let capstan: CGPoint
    let pinchRoller: CGPoint
    let leftPivot: CGPoint
    let rightPivot: CGPoint

    init(size: CGSize) {
        self.size = size
        reelDiameter = min(300, size.height * 0.66)
        let r = reelDiameter / 2
        let inset: CGFloat = 50, top: CGFloat = 30
        leftReel = CGPoint(x: inset + r, y: top + r)
        rightReel = CGPoint(x: size.width - inset - r, y: top + r)

        let guideY = size.height * 0.68
        let roller: CGFloat = 13
        leftGuide = CGPoint(x: leftReel.x + r * 1.34, y: guideY)
        rightGuide = CGPoint(x: rightReel.x - r * 1.34, y: guideY)
        tapeY = guideY + roller

        let mid = size.width / 2
        headOrigins = [mid - 92, mid - 34, mid + 24]
        capstan = CGPoint(x: mid + 160, y: tapeY + 8)
        pinchRoller = CGPoint(x: mid + 160, y: tapeY - 19)
        leftPivot = CGPoint(x: leftGuide.x - 65, y: size.height - 50)
        rightPivot = CGPoint(x: rightGuide.x + 65, y: size.height - 50)
    }

    var reelRadius: CGFloat { reelDiameter / 2 }

    /// Tape leaving the supply pack for the left guide roller.
    func supplyTangent(packRadius: CGFloat) -> (CGPoint, CGPoint)? {
        Self.tangents(leftReel, packRadius, leftGuide, guideRadius).first {
            $0.0.x > leftReel.x + packRadius * 0.3 && $0.1.x < leftGuide.x
        }
    }

    /// Tape leaving the right guide roller for the take-up pack.
    func takeUpTangent(packRadius: CGFloat) -> (CGPoint, CGPoint)? {
        Self.tangents(rightGuide, guideRadius, rightReel, packRadius).first {
            $0.0.x > rightGuide.x && $0.1.x < rightReel.x - packRadius * 0.2
        }
    }

    /// Every line touching both circles (outer and crossed), as point pairs.
    static func tangents(_ c1: CGPoint, _ r1: CGFloat, _ c2: CGPoint, _ r2: CGFloat) -> [(CGPoint, CGPoint)] {
        let dx = c2.x - c1.x, dy = c2.y - c1.y
        let distance = hypot(dx, dy)
        guard distance > 0 else { return [] }
        let phi = atan2(dy, dx)
        var result: [(CGPoint, CGPoint)] = []
        for s1: CGFloat in [1, -1] {
            for s2: CGFloat in [1, -1] {
                let a = r1 * s1, b = r2 * s2
                let v = (b - a) / distance
                guard abs(v) <= 1 else { continue }
                for sign: CGFloat in [1, -1] {
                    let theta = phi + sign * acos(v)
                    let n = CGPoint(x: cos(theta), y: sin(theta))
                    result.append((CGPoint(x: c1.x - a * n.x, y: c1.y - a * n.y),
                                   CGPoint(x: c2.x - b * n.x, y: c2.y - b * n.y)))
                }
            }
        }
        return result
    }

    /// Reel rotation for a tape position. Constant tape speed means a thin pack spins faster.
    static func reelAngle(position: TimeInterval, packRadius: CGFloat, tapeSpeed: CGFloat = 200) -> Double {
        guard packRadius > 0 else { return 0 }
        let radians = Double(tapeSpeed) * position / Double(packRadius)
        return (radians * 180 / .pi).truncatingRemainder(dividingBy: 360)
    }

    static func == (lhs: DeckGeometry, rhs: DeckGeometry) -> Bool { lhs.size == rhs.size }
}
