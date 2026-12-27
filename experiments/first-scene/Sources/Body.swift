import Foundation
import CoreGraphics

extension Brush {
    func character(_ p: Pose, _ actor: Actor) {
        let r = actor.rig
        hairBack(p,r)
        c.saveGState()
        // Close the lower silhouette behind the edge while the head leads.
        let slope = 0.55 * p.peek
        c.concatenate(.init(a:1,b:0,c:-slope,d:1,tx:120*slope,ty:0))
        group(150 + p.shift, 0) {
            group(-16,0,angle:0.026) { boot(far:true) }
            group(17,0,angle:0.009,sx:-1) { boot(far:false) }
            group(p.lean*0.45 + p.peek*7, 206 + p.breathing*0.36) {
                c.concatenate(CGAffineTransform(a:1,b:0,c:p.skirt/170,d:1,tx:0,ty:0))
                skirt(r)
            }
            group(p.lean + p.peek*17, p.breathing,angle: -p.peek*0.018) {
                bodice(p,r)
                let bookY = 220 + (1 - p.book)*45 - 5*p.read
                let bookX = -17*(1-p.book) - 29*p.peek
                let span = 25 + 28*p.book
                let wave = p.guardHand
                let flick = sin(2 * .pi * p.page / 4.8)
                for side in [-1.0,1.0] {
                    group(0,0,sx:side) {
                        let w = side == 1 ? wave : 0
                        let reach = max(0,p.grip*side)
                        let x = mix(mix(span + side*bookX, 67, w), 36, reach)
                        let y = mix(mix(bookY + (side == 1 ? flick*2.0 : 0), 98, w), 177, reach)
                        sleeve(to: CGPoint(x:x, y:y), wave: w, rig: r)
                    }
                }
                group(bookX,bookY,angle: -0.18*(1 - p.book)+0.03*sin(p.page*2.1)) {
                    book(p,span)
                }
                for side in [-1.0,1.0] {
                    group(0,0,sx:side) {
                        let w = side == 1 ? wave : 0
                        let reach = max(0,p.grip*side)
                        let x = mix(mix(span + side*bookX, 67, w), 36, reach)
                        let y = mix(mix(bookY + (side == 1 ? flick*2.0 : 0), 98, w), 177, reach)
                        group(x,y,angle:0.17 - 0.52*w + 0.8*reach) { hand(open:w) }
                    }
                }
            }
        }
        c.restoreGState()
        face(p,r)
        if p.smile > 0.59 {
            group(p.headCenter.x-54,p.headCenter.y-16,alpha:ramp(0.59,0.95,p.smile)) {
                star(-3,-6,5.8,r.accent); star(-14,4,3.8,r.accent)
            }
        }
    }

    func boot(far: Bool) {
        grad("M -16 296 Q -25 368 -15 411 L -9 476 L 7 476 Q 5 438 12 398 Q 20 362 17 296 Z",
             far ? "373345" : "554C5B",far ? "1D283B" : "2D3347")
        path("M -9 373 Q -14 385 -7 433 L -4 456 Q -13 421 -12 394 Z","635A6C")
        grad("M -13 450 Q -5 453 10 448 L 12 476 L 14 491 L 12 501 L 2 501 L 1 495 Q -13 508 -36 505 Q -45 504 -40 495 C -37 487 -19 488 -14 475 Z",
             "554053","282439",ink,1.65)
        path("M -41 499 Q -18 503 1 489 L 13 490 L 13 496 L 3 496 Q -15 509 -40 504 Z",ink)
        path("M -14 454 Q -3 458 10 452 M -14 471 Q -6 475 11 468 M -34 492 L -28 490",nil,"DEA764",1.5)
        path("M -12 459 L -4 464 L -12 467 M -15 478 L -7 482 L -18 484",nil,"AD896B",1.25)
        oval(5,473,2.8,2.8,gold,ink,0.7)
    }

    func skirt(_ rig: Actor.Rig) {
        grad("M -34 4 C -65 29 -52 98 -91 148 Q -66 167 -34 157 Q -6 184 28 159 Q 68 169 90 142 Q 73 113 61 62 Q 51 14 29 3 Z",
             "263441","132A40",ink,1.8)
        path("M -83 143 Q -64 160 -31 149 Q -6 172 26 150 Q 61 161 84 140",nil,rig.accent,1.15)
        grad("M -32 -4 C -44 20 -55 33 -61 74 Q -70 113 -99 132 Q -81 152 -51 146 Q -16 160 10 140 Q 52 157 93 127 C 63 98 71 38 31 -4 Z",
             rig.fabric,"15344A",ink,1.8)
        path("M -25 6 C -42 41 -26 94 -81 141 Q -56 133 -46 124 Q -42 101 -33 79 L -38 112 Q -20 50 -19 9 Z","296872")
        path("M 22 12 C 64 79 37 110 83 131 Q 61 109 56 77 Q 47 27 22 12 Z M -5 9 Q -4 104 -26 145 Q 1 139 6 124 Q -2 90 1 64 Z","255764")
        grad("M -19 4 Q -14 88 -51 145 Q -24 149 11 119 Q 35 96 39 54 Q 42 22 29 3 Z",
             rig.fabric,"207478",ink,1.2)
        path("M 25 16 Q 33 97 -41 140 M -87 131 Q -74 141 -50 138 M 0 136 Q 45 148 83 126",nil,rig.accent,1.35)
        path("M -76 128 Q -48 111 -51 85 M 61 123 Q 23 126 21 98 M 65 126 Q 40 135 31 130",nil,"5C9A9C",1.1)
        for (x,y,d) in [(-30.0,118.0,4.1),(10,91,4),(30,122,3.2),(53,116,5.7),(-71,132,2.6),(-8,83,2.8),(37,135,2),(12,73,2.1),(-11,110,2.2)] {
            star(x,y,d,rig.accent)
        }
        path("M -46 138 Q -15 130 2 103 M 16 114 Q 56 141 78 116",nil,"EFCA84",0.7)
        path("M -31 13 Q -53 53 -76 51 L -71 42 L -82 43 Q -55 39 -43 3 Z","C67B5F",ink,1.2)
        path("M -37 11 Q -37 77 -68 98 L -57 94 L -55 106 Q -28 74 -31 12 Z","E1AB68",ink,1.05)
    }

    func bodice(_ p: Pose, _ r: Actor.Rig) {
        grad("M -13 94 L -12 111 L -33 126 L 0 159 L 31 126 L 12 111 L 13 94 Z","C27470",skin,ink)
        grad("M -16 112 Q -40 116 -50 139 C -51 156 -39 169 -40 182 L -32 211 L 32 211 L 41 178 Q 50 150 47 133 Q 45 121 15 112 L 0 133 Z","FFF4DA","DAC7B8",ink,1.6)
        path("M -37 137 Q -35 180 -21 190 L 19 193 Q 36 174 39 138 L 34 208 L -32 208 Z","D6BFAC")
        grad("M -17 110 L -38 118 L -27 144 L -6 130 L 0 140 L 25 145 L 40 119 L 17 110 L 0 129 Z","FFFCED","EFE0CC",ink,1.25)
        path("M -33 122 L -26 138 L -12 129 M 34 122 L 24 139 L 10 130",nil,"BF9061",0.95)
        path("M -32 185 Q 0 195 33 185 L 34 219 Q 2 225 -35 217 Z",r.fabric,ink,1.6)
        path("M -32 192 Q 1 199 34 192 M -33 213 Q 0 219 32 214",nil,r.accent,1.1)
        path("M -1 134 L -9 162 L 0 157 L 6 167 L 8 134 Z","B94440",ink,1)
        path("M 0 133 C -22 113 -30 132 -17 142 L -1 136 C 13 143 28 141 19 123 Q 10 123 0 133 Z","B8534A",ink,1.15)
        oval(0,133,5.5,6.5,r.accent,ink)
        oval(0,133,3.3,4.3,"287B82")
    }

    func sleeve(to hand: CGPoint, wave: Double, rig: Actor.Rig) {
        let elbow = CGPoint(x:max(57,hand.x+9) + 12*wave, y:215 - 45*wave + (hand.y-215)*0.32)
        func link(_ a: CGPoint, _ b: CGPoint, _ radius: Double, _ end: Double) {
            let len = hypot(b.x-a.x,b.y-a.y)
            group(a.x,a.y,angle:atan2(b.y-a.y,b.x-a.x) - .pi/2) {
                let path = CGMutablePath()
                path.move(to: .init(x:-radius,y:0))
                path.addQuadCurve(to:.init(x:0,y:-radius),control:.init(x:-radius,y:-radius))
                path.addQuadCurve(to:.init(x:radius,y:0),control:.init(x:radius,y:-radius))
                path.addCurve(to:.init(x:end,y:len),control1:.init(x:radius+7,y:len*0.36),control2:.init(x:end+6,y:len*0.88))
                path.addQuadCurve(to:.init(x:-end,y:len),control:.init(x:0,y:len+4.2))
                path.addQuadCurve(to:.init(x:-radius,y:0),control:.init(x:-radius-7,y:len*0.47))
                paint(path,"F9E7CD",ink,1.75)
                let crease = CGMutablePath()
                crease.move(to:.init(x:-radius*0.75,y:0))
                crease.addQuadCurve(to:.init(x:-end*0.45,y:len-1),control:.init(x:-radius-7,y:len*0.52))
                paint(crease,nil,"D5BCAE",4)
            }
        }
        link(.init(x:44,y:136),elbow,15,14)
        link(elbow,hand,14,9)
        group(hand.x,hand.y,angle:atan2(hand.y-elbow.y,hand.x-elbow.x) - .pi/2) {
            path("M -11 0 L -12 -10 Q 0 -8 12 -10 L 11 0 Q 0 5 -11 0 Z",rig.fabric,ink,1.3)
            path("M -10 -3 Q 0 1 10 -3",nil,rig.accent,1)
        }
    }

    func hand(open: Double) {
        group(0,-3,angle: -0.88*(1-open)) {
            path("M -8 4 Q -10 -1 -10 -8 Q -16 -15 -12 -16 L -7 -12 L 6 -12 Q 10 -4 7 3 Q 1 7 -8 4 Z",skin,"9D635B",1)
            for n in 0..<4 {
                let i = Double(n)
                group(-5.8 + i*3.95,-8.5,angle: (i-1.6)*0.095*(0.5+open), sy:0.55 + open*0.63) {
                    let len = [10.0,12.5,11,8][n]
                    let finger = CGMutablePath()
                    finger.move(to:.init(x:-1.98,y:0))
                    finger.addLine(to:.init(x:-1.93,y:-len))
                    finger.addQuadCurve(to:.init(x:1.94,y:-len),control:.init(x:0,y:-len-3.6))
                    finger.addLine(to:.init(x:2,y:0))
                    paint(finger,skin,"AE6F63",0.96)
                }
            }
        }
    }

    func book(_ p: Pose, _ span: Double) {
        let shut = 1 - ramp(0.03, 0.56, p.book)
        group(0,0,sx:span/53,sy:1,alpha:1-shut) {
            path("M -55 -43 Q -24 -43 0 -31 Q 24 -43 55 -43 L 53 14 L 4 25 Q 0 28 -5 25 L -52 14 Z","873944",ink,2)
            for sign in [-1.0,1.0] {
                group(0,0,sx:sign) {
                    grad("M 0 -33 Q 20 -51 47 -49 L 50 -37 L 0 -24 Z","FFF8E2","D8AD70",ink,1)
                    path("M 1 -27 L 51 -39 L 50 11 L 1 23 Z","B14F42","662F38",1)
                    path("M 6 -23 L 46 -33 L 45 7 L 6 17 Z M -1 -31 Q 25 -44 47 -44",nil,"F6CD8A",1.1)
                }
            }
            path("M -4 -28 Q 0 -31 4 -28 L 5 23 Q 0 28 -4 23 Z","87323A",ink,0.8)
            path("M -4 -18 L 4 -18 M -4 16 L 4 16",nil,"F4AD64",1.3)
            star(25,-9,8,gold)
            path("M -30 -40 L -31 -19 L -28 -22 L -24 -19 L -23 -39 Z","2D8581",ink,0.8)
            let phase = (p.page / 4.8).truncatingRemainder(dividingBy:1)
            let turn = ramp(0.73,1,phase)
            let curl = sin(.pi*turn)
            if curl > 0.001 {
                let page = CGMutablePath()
                page.move(to:.init(x:0,y:-32))
                page.addQuadCurve(to:.init(x:46-92*turn,y:-43-14*curl),control:.init(x:12-24*turn,y:-50-19*curl))
                page.addLine(to:.init(x:0,y:-32))
                paint(page,"FFF1D5","B88E64",0.85)
            }
        }
        if shut > 0 {
            group(0,0,sx:span/25,alpha:shut) {
                path("M -26 20 L -26 -47 L 18 -51 L 25 -46 L 25 19 L -21 25 Z","FFE5B1",ink,1.8)
                path("M -25 -42 L 25 -46 L 25 20 L -25 25 Z","A74740",ink,1.6)
                path("M -17 -37 L 20 -40 L 20 15 L -17 19 Z M -22 -42 L -22 24",nil,gold,1)
                star(1,-10,9,gold)
                path("M 8 22 L 8 32 L 11 29 L 14 32 L 14 22 Z","277D7C",ink,0.8)
            }
        }
    }
}
