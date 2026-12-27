import Foundation
import Darwin
import IOKit

/// Single-threaded, opt-in sampling for the prototype. No process enumeration.
/// Host GPU samples refer to the first IOAccelerator, including other activity.
/// The registry key is driver-specific. Unsupported measurements stay null.
final class Meter {
    private static func usage() -> rusage_info_v6? {
        var info = rusage_info_v6()
        let status = withUnsafeMutablePointer(to: &info) { buffer in
            buffer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                proc_pid_rusage(getpid(), RUSAGE_INFO_V6, $0)
            }
        }
        return status == 0 ? info : nil
    }

    private static func hostTicks() -> [UInt32]? {
        let port = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, port) }
        var info = host_cpu_load_info_data_t()
        let size = MemoryLayout.size(ofValue: info) / MemoryLayout<integer_t>.stride
        var count = mach_msg_type_number_t(size)
        let status = withUnsafeMutablePointer(to: &info) { buffer in
            buffer.withMemoryRebound(to: integer_t.self, capacity: size) {
                host_statistics(port, HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard status == KERN_SUCCESS, count == size else { return nil }
        let (user, system, idle, nice) = info.cpu_ticks
        return [user, system, idle, nice]
    }

    private static func thermal(_ state: ProcessInfo.ThermalState) -> String {
        switch state {
        case .nominal: return "nominal"
        case .fair: return "fair"
        case .serious: return "serious"
        case .critical: return "critical"
        @unknown default: return "unknown"
        }
    }

    private let gpu = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOAccelerator"))
    private var gpuSum = 0.0
    private var gpuSamples = 0
    private var samples = 0
    private var peak: UInt64?
    private let thermalStart = ProcessInfo.processInfo.thermalState
    private var thermalPeak = ProcessInfo.processInfo.thermalState
    private let hostStart = Meter.hostTicks()
    private let timestamp = Date()
    private let start = ProcessInfo.processInfo.systemUptime
    private let cpuStart = clock_gettime_nsec_np(CLOCK_PROCESS_CPUTIME_ID)
    private let first = Meter.usage()

    init() { peak = first?.ri_phys_footprint }

    deinit { if gpu != 0 { IOObjectRelease(gpu) } }

    func sample() {
        samples += 1
        if let bytes = Self.usage()?.ri_phys_footprint { peak = max(peak ?? 0, bytes) }
        let state = ProcessInfo.processInfo.thermalState
        if state.rawValue > thermalPeak.rawValue { thermalPeak = state }
        guard gpu != 0,
              let stats = IORegistryEntryCreateCFProperty(
                gpu, "PerformanceStatistics" as CFString, kCFAllocatorDefault, 0
              )?.takeRetainedValue() as? NSDictionary,
              let value = (stats["Device Utilization %"] as? NSNumber)?.doubleValue,
              (0...100).contains(value) else { return }
        gpuSum += value
        gpuSamples += 1
    }

    func finish(name: String, frames: Int) -> String {
        let elapsed = max(0.000_001, ProcessInfo.processInfo.systemUptime - start)
        let cpuEnd = clock_gettime_nsec_np(CLOCK_PROCESS_CPUTIME_ID)
        let last = Self.usage()
        let endState = ProcessInfo.processInfo.thermalState
        if endState.rawValue > thermalPeak.rawValue { thermalPeak = endState }
        if let bytes = last?.ri_phys_footprint { peak = max(peak ?? 0, bytes) }

        func rounded(_ number: Double) -> Double { (number * 10_000).rounded() / 10_000 }
        func mib(_ bytes: UInt64?) -> Any {
            guard let bytes else { return NSNull() }
            return rounded(Double(bytes) / 1_048_576)
        }
        var record: [String: Any] = [
            "name": name, "startUTC": ISO8601DateFormatter().string(from: timestamp),
            "elapsedSec": rounded(elapsed), "samples": samples, "renderFrames": frames,
            "renderFPS": rounded(Double(frames) / elapsed),
            "cpuPctOneCore": NSNull(), "hostCpuPct": NSNull(),
            "footprintStartMiB": mib(first?.ri_phys_footprint),
            "footprintEndMiB": mib(last?.ri_phys_footprint), "footprintPeakSampledMiB": mib(peak),
            "thermalStart": Self.thermal(thermalStart), "thermalPeak": Self.thermal(thermalPeak),
            "thermalEnd": Self.thermal(endState),
            "interruptWakeupsPerSec": NSNull(), "ri_energy_nj": NSNull(),
            "hostGpuPctMean": NSNull(), "hostGpuSamples": gpuSamples
        ]
        if cpuStart > 0, cpuEnd >= cpuStart {
            record["cpuPctOneCore"] = rounded(Double(cpuEnd - cpuStart) / 1e9 / elapsed * 100)
        }
        if let first, let last {
            if last.ri_interrupt_wkups >= first.ri_interrupt_wkups {
                record["interruptWakeupsPerSec"] = rounded(
                    Double(last.ri_interrupt_wkups - first.ri_interrupt_wkups) / elapsed)
            }
            // A permanently zero counter cannot establish zero energy.
            if last.ri_energy_nj > first.ri_energy_nj {
                record["ri_energy_nj"] = last.ri_energy_nj - first.ri_energy_nj
            }
        }
        if let before = hostStart, let after = Self.hostTicks() {
            let deltas = zip(after, before).map { Double($0 &- $1) }
            let total = deltas.reduce(0, +)
            if total > 0 { record["hostCpuPct"] = rounded((1 - deltas[2] / total) * 100) }
        }
        if gpuSamples > 0 { record["hostGpuPctMean"] = rounded(gpuSum / Double(gpuSamples)) }
        guard let data = try? JSONSerialization.data(withJSONObject: record, options: [.sortedKeys]) else {
            return #"{"error":"measurement serialization failed"}"#
        }
        return String(decoding: data, as: UTF8.self)
    }
}
