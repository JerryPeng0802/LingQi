import Foundation
import CoreGraphics
import ImageIO
import CoreText

private func png(_ image: CGImage, to url: URL) throws {
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL,"public.png" as CFString,1,nil) else {
        throw CocoaError(.fileWriteUnknown)
    }
    CGImageDestinationAddImage(dest,image,nil)
    if !CGImageDestinationFinalize(dest) { throw CocoaError(.fileWriteUnknown) }
}

extension Brush {
    func label(_ text: String, x: Double, y: Double, size: Double, weight: String = "Regular",
               fill: String = ink, centered: Bool = false, face: String = "PingFangSC") {
        let font = CTFontCreateWithName((face+"-"+weight) as CFString,size,nil)
        let attrs = [kCTFontAttributeName: font as Any,kCTForegroundColorAttributeName:color(fill) as Any] as CFDictionary
        let str = CFAttributedStringCreate(nil,text as CFString,attrs)!
        let line = CTLineCreateWithAttributedString(str)
        let width = CTLineGetTypographicBounds(line,nil,nil,nil)
        c.saveGState()
        c.textMatrix = .identity
        c.translateBy(x:x - (centered ? width/2 : 0),y:y); c.scaleBy(x:1,y:-1); c.textPosition = .zero
        CTLineDraw(line,c)
        c.restoreGState()
    }
    func fillRect(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ hex:String) {
        c.setFillColor(color(hex)); c.fill(CGRect(x:x,y:y,width:w,height:h))
    }
}

func preview(_ actors: [Actor], to dir: URL) throws {
    try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
    let a = actors[0], frame = Surface(scale:2)
    let strip = Surface(size:.init(width:1120,height:544),scale:1.5)
    let b = Brush(strip.ctx)
    b.fillRect(0,0,1120,544,"F7F4EC")
    b.label("灵栖   /   读书时，被打断了一下",x:43,y:52,size:25,weight:"Semibold")
    b.label("LINGQI     0.1     /     离线动作实验",x:847,y:50,size:15,weight:"Medium",fill:"30625F")
    b.fillRect(43,76,1034,1,"C7D7CD")
    let moments = [30,67,115,248]
    var tape = Playback(a,outcome:.completed), motion = Motion()
    for n in 0...250 {
        tape.advance(to:Double(n)/30); motion.update(tape.scene)
        guard let k = moments.firstIndex(of:n) else { continue }
        let x = 164.0 + 264.0 * Double(k)
        b.group(x,81,sx:0.70,sy:0.70) {
            b.group(-150,0) { b.character(motion.pose,a) }
        }
        b.label(["循行阅读","停手，抬眼","轻抚后眯眼","合书，回应结果"][k],x:x,y:476,size:19,weight:"Medium",centered:true)
        b.label(["01.00 s","02.23 s","03.83 s","08.27 s"][k],x:x,y:505,size:14,fill:"276964",centered:true,face:"Menlo")
        frame.render(motion.pose,actor:a)
        precondition(frame.painted(motion.pose.headCenter) && !frame.painted(.init(x:0,y:0)))
    }
    try png(strip.ctx.makeImage()!,to:dir.appendingPathComponent("poses.png"))
    let edgeStrip = Surface(size:.init(width:900,height:550),scale:1)
    let brush = Brush(edgeStrip.ctx)
    brush.fillRect(0,0,900,550,"F7F4EC")
    for (i,time) in [2.06,3.65,4.0].enumerated() {
        var m = Motion(), s = Scene(a)
        let e = Edge(side:i == 2 ? 1 : -1,start:0)
        for n in 0...Int(time*30) { s.advance(to:Double(n)/30); m.update(s,edge:e) }
        frame.render(m.pose,actor:a)
        brush.group(Double(i)*300,0) {
            brush.c.clip(to:CGRect(origin:.zero,size:canvas))
            brush.fillRect(0,0,300,540,i == 1 ? "D9E9E3" : "EEE4CC")
            brush.character(m.pose,a)
        }
        precondition(!frame.painted(.init(x:150,y:475)))
    }
    try png(edgeStrip.ctx.makeImage()!,to:dir.appendingPathComponent("edges.png"))
    print("PASS bitmap / head vs transparent corner, 4 poses, 3 edge samples")
    try movie(a,dir:dir)
}
