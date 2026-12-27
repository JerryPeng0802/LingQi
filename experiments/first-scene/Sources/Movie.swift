import AVFoundation
import CoreGraphics
import Foundation

/// A side-by-side replay from the actual simulation, without screen capture.
func movie(_ actor: Actor, dir: URL) throws {
    let name = dir.appendingPathComponent("first-scene.mp4")
    let fresh = dir.appendingPathComponent(UUID().uuidString + ".mp4")
    let writer = try AVAssetWriter(outputURL:fresh,fileType:.mp4)
    let width = 1440, height = 1080, hz = 30
    let input = AVAssetWriterInput(mediaType:.video,outputSettings:[
        AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey:width, AVVideoHeightKey:height,
        AVVideoCompressionPropertiesKey:[AVVideoAverageBitRateKey: 4_500_000]
    ])
    let adapter = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput:input,sourcePixelBufferAttributes:[
        kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_32BGRA,
        kCVPixelBufferWidthKey as String:width,kCVPixelBufferHeightKey as String:height,
        kCVPixelBufferCGImageCompatibilityKey as String:true, kCVPixelBufferCGBitmapContextCompatibilityKey as String:true
    ])
    func problem() -> Error { writer.error ?? CocoaError(.fileWriteUnknown) }
    writer.add(input)
    guard writer.startWriting() else { throw problem() }
    writer.startSession(atSourceTime:.zero)
    guard let pool = adapter.pixelBufferPool else { throw problem() }
    var tapes = [Playback(actor,outcome:.reading),Playback(actor,outcome:.completed)]
    var motions = [Motion(),Motion()]
    let length = 10
    for i in 0..<(length*hz) {
        try autoreleasepool {
            let deadline = ProcessInfo.processInfo.systemUptime + 15
            while !input.isReadyForMoreMediaData {
                guard writer.status == .writing, ProcessInfo.processInfo.systemUptime < deadline else { throw problem() }
                Thread.sleep(forTimeInterval:0.004)
            }
            var buffer: CVPixelBuffer?
            guard CVPixelBufferPoolCreatePixelBuffer(nil,pool,&buffer) == kCVReturnSuccess,
                  let pixel = buffer else { throw problem() }
            CVPixelBufferLockBaseAddress(pixel,[])
            let ctx = CGContext(data:CVPixelBufferGetBaseAddress(pixel),width:width,height:height,
                bitsPerComponent:8,bytesPerRow:CVPixelBufferGetBytesPerRow(pixel),
                space:CGColorSpace(name:CGColorSpace.sRGB)!,
                bitmapInfo:CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue)!
            ctx.translateBy(x:0,y:CGFloat(height)); ctx.scaleBy(x:1.5,y:-1.5)
            let b = Brush(ctx), t = Double(i) / Double(hz)
            b.fillRect(0,0,960,720,"F9F6EF")
            b.fillRect(480,84,480,529,"E8F1ED")
            b.fillRect(0,84,480,529,"F5ECDD")
            b.fillRect(0,82,960,2,"203946")
            b.label("灵栖   /   同一次打断，两种结局",x:39,y:51,size:25,weight:"Semibold")
            b.label("V0.1     ·     替身实验     /     模拟任务",x:921 - 246,y:49,size:16,weight:"Medium",fill:"38635F")
            for k in 0...1 {
                tapes[k].advance(to:t); motions[k].update(tapes[k].scene)
                let x = 240.0 + 480*Double(k), pose = motions[k].pose
                let title: String
                if t < 4 { title = "阅读中" }
                else if k == 0 { title = t < 7.21 ? "任务仍在继续" : "接着读刚才那一行" }
                else { title = t < 7.21 ? "任务已完成，等她回应" : "合上书，汇报结果" }
                b.label(title,x:x,y:123,size:18,weight:"Medium",fill:k == 0 ? "825230" : "20635E",centered:true)
                b.oval(x,581,69,6,k == 0 ? "E5D7C3" : "D0E3DC")
                b.group(x-129,146,sx:0.86,sy:0.86) {
                    b.character(pose,actor)
                    let pulse = max(0,1-abs(t-1.6)/0.3)
                    if pulse > 0 {
                        b.group(132,207,alpha:pulse) {
                            b.paint(CGPath(ellipseIn:CGRect(x:-19,y:-19,width:38,height:38),transform:nil),nil,"FFF2A0",2.5)
                            b.oval(0,0,5,5,"FFF5C9")
                        }
                    }
                    if (2.88...3.54).contains(t) {
                        let v = (t - 2.88)/0.66
                        b.group(150-23*cos(v*2 * .pi),47,alpha:sin(.pi*v)) {
                            b.oval(0,0,8,8,"FFF4CC","AF7044",1)
                        }
                    }
                }
            }
            let notes = [(0.0,"书页上的视线在移动"),(1.6,"轻戳一下，她先停手，再抬眼"),
                         (3.1,"摸摸头，等她放松下来"),(4.35,"停留 2.5 秒，工作进度不会打断她"),
                         (6.85,"按最新任务状态收尾"),(7.21,"左边继续读，右边直接合书")]
            b.label(notes.last(where:{$0.0 <= t})!.1,x:40,y:667,size:20,weight:"Medium")
            b.label(String(format:"%05.2f s",t),x:816,y:667,size:19,fill:"34635D",face:"Menlo")
            b.fillRect(40,690,880,4,"DBE2DB"); b.fillRect(40,690,880*t/Double(length),4,"347872")
            CVPixelBufferUnlockBaseAddress(pixel,[])
            guard adapter.append(pixel,withPresentationTime:CMTime(value:CMTimeValue(i),timescale:CMTimeScale(hz))) else { throw problem() }
        }
    }
    input.markAsFinished()
    let done = DispatchSemaphore(value:0)
    writer.finishWriting { done.signal() }
    guard done.wait(timeout:.now()+30) == .success, writer.status == .completed else { throw problem() }
    if FileManager.default.fileExists(atPath:name.path) {
        _ = try FileManager.default.replaceItemAt(name,withItemAt:fresh)
    } else { try FileManager.default.moveItem(at:fresh,to:name) }
    print("PASS movie / \(length * hz) H.264 frames @ \(hz) Hz → \(name.path)")
}
