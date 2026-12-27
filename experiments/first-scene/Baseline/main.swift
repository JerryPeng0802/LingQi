import Foundation
let meter = Meter()
let seconds = Int(CommandLine.arguments.last ?? "") ?? 600
let start = ProcessInfo.processInfo.systemUptime
for i in 1...seconds {
    Thread.sleep(forTimeInterval: max(0, start + Double(i) - ProcessInfo.processInfo.systemUptime))
    meter.sample()
}
print(meter.finish(name: "baseline", frames: 0))
