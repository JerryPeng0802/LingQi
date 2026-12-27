import CoreGraphics
import Foundation

extension Brush {
    func hairBack(_ p: Pose, _ rig: Actor.Rig) {
        let h = p.headCenter
        group(h.x, h.y, angle: p.tilt*0.32) {
            c.concatenate(CGAffineTransform(a: 1,b: 0,c: p.hair/222 - 0.29*p.peek,d: 1,tx: 0,ty: 0))
            grad("M -42 -6 C -44 -63 39 -72 44 -9 C 49 50 43 95 68 136 C 86 170 74 209 53 217 Q 64 201 59 191 C 56 216 43 232 26 234 L 33 217 Q 3 234 -26 225 L -21 232 Q -55 220 -61 185 Q -62 206 -51 212 C -87 202 -82 157 -64 130 C -41 93 -49 31 -42 -6 Z",rig.hair,"127276",ink,1.8)
            path("M 23 -22 C 49 29 27 65 60 131 C 70 154 72 178 61 194 C 66 159 42 143 37 113 Q 29 167 49 192 C 1 157 22 41 23 -22 Z","285363")
            path("M -38 -11 C -59 33 -29 84 -62 137 C -83 169 -78 194 -64 202 C -81 168 -53 156 -49 125 Q -51 161 -36 170 C -61 116 -15 45 -38 -11 Z","356374")
            path("M 38 -19 C 54 45 28 68 66 128 C 85 159 91 191 70 203 M -42 26 C -41 101 -58 111 -76 152 Q -84 175 -79 186",nil,rig.hair,1.25)
            path("M 50 106 Q 85 171 65 192 M -62 148 Q -81 190 -59 205",nil,"66B1AA",1)
        }
    }

    func face(_ p: Pose, _ rig: Actor.Rig) {
        let h = p.headCenter
        group(h.x, h.y, angle:p.tilt) {
            grad("M -43 9 C -54 -60 38 -68 43 -10 Q 49 18 37 42 L 27 24 L -19 30 L -36 44 Z", "376478", rig.hair)
            for side in [-1.0,1.0] {
                group(0,0,sx:side) {
                    oval(31,10,6,8,skin,rose)
                    path("M 34 14 L 35 23",nil,gold,1.6)
                    star(35,25,3.7,gold)
                }
            }
            group(p.head*2.9, p.read*1.45) {
                grad("M -33 -5 C -32 -43 30 -46 32 -6 Q 34 18 24 25 Q 9 37 0 37 Q -9 37 -23 26 Q -33 20 -33 -5 Z","F4BCAD","FFEFDA","8E575A",1.2)
                path("M -31 6 L -31 -22 L -4 -33 L 28 -21 L 30 3 Q 16 -1 11 -11 Q 12 -5 15 -1 Q 0 -5 -6 -17 Q -9 -2 -22 7 L -20 -3 Z","E9A89A")
                group(p.head*1.6, p.read*1.45) {
                    for side in [-1.0,1.0] {
                        group(14.8*side, 7, sx:side) {
                            group(alpha: 0.23 + 0.28*max(0,p.smile)) {
                                oval(4,10,7,3.5,"F38682")
                            }
                            group(0,-10.2-p.surprise*2.3,angle:0.12*p.smile) {
                                path("M -7 0 Q -1 -4 6 -2",nil,"855B56",1.5)
                            }
                            if p.eyelids > 0.31 {
                                group(0,1,sy:max(0.12,p.eyelids * (0.90 + p.surprise*0.22) - 0.19*p.read)) {
                                    let socket = "M -8 1 C -7 -7 3 -8 8 -4 Q 9 8 0 7 Q -7 7 -8 1 Z"
                                    path(socket,"FFFCF2")
                                    c.saveGState(); c.addPath(shape(socket)); c.clip()
                                    group(p.gazeX*side*2.85, p.gazeY*2.05) {
                                        oval(0,0,5.7,7.7,"15465B")
                                        oval(0,2,4.7,4.9,"26A8A2")
                                        oval(0,-1,3.5,5.3,"14273F")
                                        oval(-1.8*side,-2.8,1.95,2.05,"FFFFFF")
                                        oval(2.5*side,3.6,0.95,0.95,"FFF7BE")
                                    }
                                    c.restoreGState()
                                    path("M -8 1 C -8 -4 -1 -8 7 -6 L 11 -8 L 8 -3 C 5 -5 -4 -6 -8 1 Z",ink,ink,0.85)
                                    path("M 5 6 Q 8 5 8 3",nil,"915D62",0.95)
                                }
                            } else {
                                path("M -7 2 Q 1 6 8 0 L 10 -1",nil,ink,2.25)
                                path("M 6 2 L 10 2",nil,ink,1.1)
                            }
                        }
                    }
                    path("M 0 13 L -0.8 15 L 0.8 15.4",nil,"DB9780",0.85)
                    if p.surprise > 0.62 {
                        oval(0,23,1.95,p.surprise*2.2,"A3545C")
                    } else {
                        let mouth = CGMutablePath()
                        mouth.move(to: .init(x:-4.1,y:22))
                        mouth.addQuadCurve(to:.init(x:4.1,y:21.7),control:.init(x:0,y:23.2+p.smile*4.7))
                        paint(mouth,nil,"9F5359",1.25)
                    }
                }
            }
            // Fringe and hair ornament rotate with the skull. Side locks lag.
            grad("M -43 8 Q -51 -43 -10 -47 C 4 -51 40 -46 43 -11 Q 46 14 32 28 L 25 -2 Q 14 -5 10 -17 Q 8 -9 17 -3 Q 3 -5 -5 -23 Q -8 -5 -22 3 L -18 -9 Q -27 2 -34 15 L -36 27 Z","315C6E",rig.hair,ink,1.3)
            path("M -40 -10 Q -37 -36 -10 -40 Q -25 -36 -31 -19 L -31 -25 L -36 -15 Z M -22 -28 Q -10 -46 8 -39 Q -3 -38 -13 -27 L -11 -32 Z M 5 -39 Q 28 -39 35 -20 Q 22 -34 5 -39 Z","497F88")
            path("M -42 -6 Q -30 -19 -24 -17 L -28 -13 L -21 -15 L -25 -10 L -33 -8 L -31 -11 Z M 15 -22 L 24 -20 L 21 -23 L 33 -18 L 26 -18 L 28 -15 Z","71A7A4")
            path("M -9 -44 Q -15 -54 -26 -52 Q -16 -60 -6 -46 M -8 -46 Q -6 -57 2 -57",nil,rig.hair,1.75)
            for side in [-1.0,1.0] {
                group(0,0,sx:side) {
                    c.concatenate(.init(a:1,b:0,c:p.hair*side/190,d:1,tx:0,ty:0))
                    grad("M 31 -10 Q 40 5 35 33 Q 33 54 42 70 Q 27 63 29 32 L 26 42 Q 28 11 25 -4 Z",rig.hair,"43848A",ink,1)
                    path("M 33 5 Q 29 40 36 59",nil,"71ADA9",0.9)
                }
            }
            group(35,-11,angle:0.24) {
                path("M 1 0 Q 0 -11 -11 -12 Q -11 -4 1 0 Q 11 -3 11 -12 Q 1 -11 1 0 Z","E6A84F",ink,0.8)
                star(0,0,6.2,rig.accent); oval(0,0,1.8,1.8,"FFFCEA")
                path("M 3 3 Q 11 9 7 20",nil,rig.accent,1.1)
                oval(7,20,2.15,3.25,"80E1CF",ink,0.6)
            }
        }
    }
}
