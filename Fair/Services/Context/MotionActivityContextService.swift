import CoreMotion
import Foundation

/// iPhone 本机运动协处理器感知的被动活动快照（无需 Apple Watch / HealthKit）。
struct MotionActivityContextSnapshot: Sendable, Equatable {
    let isAvailable: Bool
    /// 近 2.5 小时累计步数（用于判断白天久坐郁滞或适度步行疏通）
    let recentSteps2_5h: Int
    /// 今日 0 点至今累计步数（用于判断今日体力消耗负荷）
    let todaySteps: Int
    let sampledAt: Date

    static let unavailable = MotionActivityContextSnapshot(
        isAvailable: false,
        recentSteps2_5h: 0,
        todaySteps: 0,
        sampledAt: .distantPast
    )

    /// 白天（10:00-20:00）近 2.5 小时几乎未走动，判定为久坐偏沉
    func isSedentaryDaytime(at now: Date = .now) -> Bool {
        guard isAvailable else { return false }
        let hour = Calendar.current.component(.hour, from: now)
        return (10...20).contains(hour) && recentSteps2_5h < 150
    }

    /// 近 2.5 小时有明显步行活动，有助于气机疏通清透
    var hasRecentWalkBoost: Bool {
        isAvailable && recentSteps2_5h >= 1200
    }

    /// 今日步数消耗偏大，自然转向蓄能
    var hasHighDailyLoad: Bool {
        isAvailable && todaySteps >= 12_000
    }
}

private final class PedometerBox: @unchecked Sendable {
    let pedometer = CMPedometer()
}

private final class OnceContinuationBox<T: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<T, Never>?

    init(_ continuation: CheckedContinuation<T, Never>) {
        self.continuation = continuation
    }

    func resumeOnce(returning value: T) {
        lock.lock()
        let active = continuation
        continuation = nil
        lock.unlock()
        active?.resume(returning: value)
    }
}

@MainActor
final class MotionActivityContextService {
    static let shared = MotionActivityContextService()

    private let pedometerBox = PedometerBox()
    private(set) var latestSnapshot: MotionActivityContextSnapshot = .unavailable

    private init() {}

    /// 轻量拉取近 2.5 小时与今日累计步数；在模拟器、未授权或硬件不支持时静默回退 `.unavailable`。
    func refreshActivitySnapshot(now: Date = .now) async -> MotionActivityContextSnapshot {
        guard CMPedometer.isStepCountingAvailable() else {
            latestSnapshot = .unavailable
            return .unavailable
        }

        let authStatus = CMPedometer.authorizationStatus()
        if authStatus == .denied || authStatus == .restricted {
            latestSnapshot = .unavailable
            return .unavailable
        }

        let startOfDay = Calendar.current.startOfDay(for: now)
        let recentStart = max(startOfDay, now.addingTimeInterval(-2.5 * 3600))

        async let recentSteps = queryStepCount(from: recentStart, to: now)
        async let todaySteps = queryStepCount(from: startOfDay, to: now)

        let (recent, today) = await (recentSteps, todaySteps)
        guard let recent, let today else {
            return latestSnapshot
        }

        let snapshot = MotionActivityContextSnapshot(
            isAvailable: true,
            recentSteps2_5h: recent,
            todaySteps: today,
            sampledAt: now
        )
        latestSnapshot = snapshot
        AILog.info("Motion", "本机步数感知更新: 近2.5h \(recent) 步，今日累计 \(today) 步")
        return snapshot
    }

    private nonisolated func queryStepCount(from start: Date, to end: Date) async -> Int? {
        guard end > start else { return 0 }
        let box = pedometerBox

        return await withCheckedContinuation { continuation in
            let once = OnceContinuationBox(continuation)

            box.pedometer.queryPedometerData(from: start, to: end) { data, error in
                if error != nil {
                    once.resumeOnce(returning: nil)
                    return
                }
                once.resumeOnce(returning: data?.numberOfSteps.intValue ?? 0)
            }

            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 3.0) {
                once.resumeOnce(returning: nil)
            }
        }
    }
}
