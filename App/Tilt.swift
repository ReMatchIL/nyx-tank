import CoreMotion
import Foundation

/// How far the phone leans to a side, -1 to 1, without the shaking.
final class Tilt {
    private let motion = CMMotionManager()
    private var smooth: CGFloat = 0

    func start() {
        guard motion.isDeviceMotionAvailable, !motion.isDeviceMotionActive else { return }
        motion.deviceMotionUpdateInterval = 1 / 60
        motion.startDeviceMotionUpdates()
    }

    func stop() { motion.stopDeviceMotionUpdates() }

    /// Asked once for every frame.
    func now() -> CGFloat {
        let x = motion.deviceMotion.map { CGFloat($0.gravity.x) } ?? 0
        smooth += (min(1, max(-1, x * 1.4)) - smooth) * 0.08
        return smooth
    }
}
