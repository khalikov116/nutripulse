import Foundation
#if canImport(CoreMotion)
import CoreMotion
#endif

enum PedometerService {
    static var isAvailable: Bool {
        #if canImport(CoreMotion)
        CMPedometer.isStepCountingAvailable()
        #else
        false
        #endif
    }

    static func fetchTodaySteps() async -> Int? {
        #if canImport(CoreMotion)
        guard CMPedometer.isStepCountingAvailable() else { return nil }
        let start = Calendar.current.startOfDay(for: Date())
        let now = Date()
        let pedometer = CMPedometer()
        return await withCheckedContinuation { continuation in
            pedometer.queryPedometerData(from: start, to: now) { data, _ in
                if let steps = data?.numberOfSteps.intValue {
                    continuation.resume(returning: max(0, steps))
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
        #else
        return nil
        #endif
    }
}
