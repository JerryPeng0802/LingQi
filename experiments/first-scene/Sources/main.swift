import AppKit

func fail(_ text: String) -> Never {
    FileHandle.standardError.write(Data((text + "\n").utf8)); exit(2)
}
let args = Array(CommandLine.arguments.dropFirst())
let fallback = URL(fileURLWithPath:CommandLine.arguments[0]).standardizedFileURL
    .deletingLastPathComponent().appendingPathComponent("actors.json")
let url = Bundle.main.url(forResource:"actors",withExtension:"json") ?? fallback
guard let actors = try? Actor.read(url) else { fail("无法读取测试清单 \(url.path)，请在项目根目录运行 make build。") }
var demo: Job?, seconds: Int?
if let flag = args.first {
    guard args.count == 2 else { fail("LingQi [--demo reading|completed|approval|cancelled | --profile 秒数 | --preview 输出目录]") }
    switch flag {
    case "--demo":
        guard let mode = Job(rawValue:args[1]) else { fail("未知结局") }
        demo = mode
    case "--profile":
        guard let n = Int(args[1]), (1...3600).contains(n) else { fail("每段采样范围为 1–3600 秒") }
        seconds = n
    case "--preview":
        do { try preview(actors,to:URL(fileURLWithPath:args[1],isDirectory:true)) }
        catch { fail("生成失败 \(error)") }
        exit(0)
    default: fail("未知参数 \(flag)")
    }
}
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let host = Desktop(actors:actors,demo:demo,profile:seconds)
app.delegate = host
app.run()
