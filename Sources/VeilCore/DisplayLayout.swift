import Foundation
import CoreGraphics

public enum DisplayLayout {
    public static func union(of frames: [CGRect]) -> CGRect? {
        let valid = frames.filter { !$0.isEmpty && !$0.isInfinite && !$0.isNull }
        guard let first = valid.first else { return nil }
        return valid.dropFirst().reduce(first) { $0.union($1) }
    }
    /// Convert a point inside a display to the shared scene's bottom-left coordinates.
    public static func scenePoint(local: CGPoint, display: CGRect, world: CGRect) -> CGPoint {
        CGPoint(x: local.x + display.minX - world.minX, y: local.y + display.minY - world.minY)
    }
}
