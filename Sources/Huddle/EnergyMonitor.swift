import Foundation
import Darwin
import IOKit.ps

/// Measures how much energy and processor time Huddle itself uses, from the same counters
/// Activity Monitor reads. Samples once a minute and keeps the last hour.
final class EnergyMonitor: ObservableObject {
    struct Reading { var date: Date; var energyJ: Double; var cpuS: Double; var wakeups: UInt64 }

    @Published private(set) var sinceLaunchJ = 0.0
    @Published private(set) var cpuSeconds = 0.0
    /// Average power over the last hour (or since launch if shorter), in milliwatts.
    @Published private(set) var averageMilliwatts = 0.0
    @Published private(set) var wakeupsPerMinute = 0.0
    /// "the last hour", or "the last 12 minutes" while Huddle has run for less than an hour.
    @Published private(set) var windowText = "the last hour"
    @Published private(set) var onBattery = EnergyMonitor.isOnBattery()

    private var history: [Reading] = []
    private var timer: Timer?
    private let launched = Date()

    init() {
        sample()
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in self?.sample() }
        timer?.tolerance = 10
    }

    enum Rating: String { case veryLow = "Very low", low = "Low", moderate = "Moderate", high = "High" }
    var rating: Rating {
        switch averageMilliwatts {
        case ..<5: return .veryLow
        case ..<50: return .low
        case ..<250: return .moderate
        default: return .high
        }
    }

    func sample() {
        guard let now = Self.read() else { return }
        history.append(now)
        history.removeAll { now.date.timeIntervalSince($0.date) > 3600 }
        sinceLaunchJ = now.energyJ
        cpuSeconds = now.cpuS
        onBattery = Self.isOnBattery()
        // Compare with the oldest reading in the last hour; with only one reading, use launch.
        let first = history.count > 1 ? history[0] : Reading(date: launched, energyJ: 0, cpuS: 0, wakeups: 0)
        let span = max(now.date.timeIntervalSince(first.date), 1)
        averageMilliwatts = (now.energyJ - first.energyJ) / span * 1000
        let mins = Int(span / 60)
        windowText = mins >= 59 ? "the last hour" : mins <= 1 ? "the last minute" : "the last \(mins) minutes"
        wakeupsPerMinute = Double(now.wakeups &- first.wakeups) / span * 60
    }

    private static func read() -> Reading? {
        var info = rusage_info_v6()
        let ok = withUnsafeMutablePointer(to: &info) { p in
            p.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                proc_pid_rusage(getpid(), RUSAGE_INFO_V6, $0)
            }
        }
        guard ok == 0 else { return nil }
        var tb = mach_timebase_info()
        mach_timebase_info(&tb)
        let cpu = Double(info.ri_user_time + info.ri_system_time) * Double(tb.numer) / Double(tb.denom) / 1e9
        return Reading(date: Date(), energyJ: Double(info.ri_energy_nj) / 1e9, cpuS: cpu,
                       wakeups: info.ri_pkg_idle_wkups + info.ri_interrupt_wkups)
    }

    static func isOnBattery() -> Bool {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let type = IOPSGetProvidingPowerSourceType(blob)?.takeUnretainedValue() as String? else { return false }
        return type == kIOPSBatteryPowerValue
    }
}
