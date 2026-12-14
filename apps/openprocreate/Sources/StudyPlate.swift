import Foundation

/// Three independently paintable planes for each original study. All coordinates are
/// in a 1000-unit-wide drawing, so the same marks can be replayed for thumbnails and print.
final class StudyPlate {
    typealias Point = (Double, Double)
    typealias Draw = (_ path: [Point], _ rgb: Int, _ lineWidth: Double, _ alpha: Double) -> Void
    let draw: Draw
    var seed: UInt64 = 98123

    init(_ draw: @escaping Draw) { self.draw = draw }

    private func random(_ range: ClosedRange<Double>) -> Double {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        let t = Double(seed >> 32) / 4_294_967_296.0
        return range.lowerBound + t * (range.upperBound - range.lowerBound)
    }

    private func pick(_ colors: [Int]) -> Int { colors[Int(random(0...Double(colors.count)))] }
    private func shape(_ c: Int, _ points: [Point], _ alpha: Double = 1) { draw(points, c, 0, alpha) }
    private func line(_ c: Int, _ width: Double, _ p: [Point], _ alpha: Double = 1) { draw(p, c, width, alpha) }
    private func rect(_ c: Int, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ a: Double = 1) {
        shape(c, [(x,y), (x+w,y), (x+w,y+h), (x,y+h)], a)
    }

    private func oval(_ c: Int, _ x: Double, _ y: Double, _ rx: Double, _ ry: Double,
                      _ angle: Double = 0, _ alpha: Double = 1) {
        let count = max(rx, ry) > 40 ? 54 : 16
        let co = cos(angle), si = sin(angle)
        var path: [Point] = []
        for n in 0..<count {
            let a = Double(n) * .pi * 2 / Double(count)
            let dx = cos(a) * rx, dy = sin(a) * ry
            path.append((x + dx * co - dy * si, y + dx * si + dy * co))
        }
        shape(c, path, alpha)
    }

    private func wash(_ c1: Int, _ c2: Int, _ start: Double, _ end: Double) {
        let top = Pigment(c1), bottom = Pigment(c2)
        let spacing = (end - start) / 64
        for n in 0..<64 {
            let color = top.blend(bottom, by: Double(n) / 63)
            let r = Int(color.red * 255), g = Int(color.green * 255), b = Int(color.blue * 255)
            rect((r << 16) + (g << 8) + b, 0, start + Double(n) * spacing, 1000, spacing + 1)
        }
    }

    private func arc(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double,
                     _ start: Double, _ end: Double, count: Int = 50) -> [Point] {
        (0...count).map { i -> Point in
            let a = start + (end - start) * Double(i) / Double(count)
            return (x + rx * cos(a), y + ry * sin(a))
        }
    }

    private func ridgeline(_ color: Int, _ center: Double, _ depth: Double, _ bottom: Double) {
        var points: [Point] = [(0, bottom)]
        var value = center
        for i in 0...100 {
            value += random(-depth...depth) - (value - center) * 0.04
            points.append((Double(i) * 10, value))
        }
        points.append((1000, bottom))
        shape(color, points)
    }

    private func gull(_ x: Double, _ y: Double, _ w: Double, _ color: Int) {
        shape(color, [(x-w,y-w*0.42), (x-w*0.48,y-w*0.43), (x,y-w*0.1),
                      (x+w*0.48,y-w*0.55), (x+w,y-w*0.64), (x+w*0.52,y-w*0.4),
                      (x,y+w*0.11), (x-w*0.59,y-w*0.28)])
    }

    func paint(_ study: Study, plane: Int) {
        seed = 1989 &+ UInt64(plane + 1) &* 17
        switch study {
        case .cove: cove(plane)
        case .crane: cranes(plane)
        case .garden: garden(plane)
        case .city: street(plane)
        case .surf: surf(plane)
        case .arch: arches(plane)
        case .reef: reef(plane)
        case .moon: forest(plane)
        }
        let maxY: Double = study.landscape ? 750 : 1250
        for _ in 0..<400 {
            let x = random(0...1000), y = random(0...maxY)
            line(pick([0xFFFFFF,0x150B3B]), random(0.4...1.6), [(x,y), (x+random(1...11),y-1)], 0.09)
        }
    }

    private func cove(_ p: Int) {
        if p == 0 {
            wash(0x42BBD1, 0xFFEBBD, 0, 380)
            oval(0xFFF6B9, 682, 231, 115, 115)
            for _ in 0..<26 {
                let x = random(0...1000), y = random(30...240)
                line(0xFFF8D7, random(2...12), [(x,y), (x+random(21...190), y-5)], 0.4)
            }
            ridgeline(0x9BA2C0, 323, 10, 383)
            ridgeline(0x547F9E, 346, 6, 388)
            wash(0x4FBDC2, 0x005374, 380, 750)
            for _ in 0..<530 {
                let x = random(0...1000), y = random(383...750)
                let lit = abs(x - 682) < (y - 300) * random(0.10...0.40)
                let color = lit ? pick([0xFFBE64,0xFBE4A6,0xFCA15A]) : pick([0xFFF1D6,0x00B6C9,0x005973])
                line(color, random(0.9...4), [(x,y), (x+random(6...70),y-random(-1...4))], lit ? 0.9 : 0.37)
            }
            for (x,y,w) in [(792.0,98.0,40.0),(854,133,27),(731,145,19),(620,95,14)] { gull(x,y,w,0x103248) }
        } else if p == 1 {
            shape(0x205B57, [(0,50),(80,100),(350,224),(458,364),(530,459),(0,535)])
            for _ in 0..<100 {
                let x = random(0...375)
                oval(pick([0x54854C,0x9BAC41,0x04796F,0x0B4A51]), x, 80+x*0.56+random(-23...48), 20, 27)
            }
            for row in 0...3 {
                for col in 0..<(5+row) {
                    let x = Double(col) * 65 - random(0...34)
                    let y = Double(row)*69 + x*0.28 + random(90...137)
                    let w = random(55...93), h = min(random(73...145), 472 - y)
                    rect(pick([0xFFF3CF,0xFAD594,0xFF845B,0xE9DEB5,0xFFFBDF]),x,y,w,h)
                    shape(pick([0x714765,0xAC5659,0x335E75]),[(x,y),(x+w*0.35,y-20),(x+w*0.35,y+h),(x,y+h)])
                    shape(pick([0xEA4734,0xD43524,0xFB7145]),[(x-5,y),(x+w*0.3,y-23),(x+w-7,y-23),(x+w+6,y+1)])
                    line(0xF9A455, 3, [(x+9,y-6),(x+w-2,y-6)])
                    for a in 0...1 {
                        for b in 0...1 {
                            let wx = x+w*0.44 + Double(a)*w*0.27, wy = y+13+Double(b)*29
                            rect(0x113C57,wx,wy,10,16)
                            rect(0x018B96,wx,wy,4,16)
                        }
                    }
                }
            }
            shape(0x153950, [(0,366),(145,434),(316,448),(493,429),(530,486),(480,510),(100,582),(0,674)])
            for _ in 0..<92 {
                let x = random(0...455), y = 455+(455-x)*0.13+random(-13...21)
                oval(pick([0xFFBE84,0xE9915F,0x9B5449,0xC34E38,0xFAEDC2]),x,y,random(7...42),random(4...13),-0.3)
            }
            for (x,y,h) in [(62.0,370.0,263.0),(310,430,144),(105,427,236),(436,442,101)] {
                oval(0x06434A,x,y-h/2,h*0.08,h/2,0.06)
                oval(0x38744E,x+6,y-h*0.58,h*0.034,h*0.43,0.06)
            }
            for (x,y,h) in [(691.0,596.0,177.0),(896,476,91),(558,407,38)] {
                line(0x203C4D,2.5,[(x,y),(x,y-h)])
                shape(0xFFEDCE,[(x+5,y-h),(x+9,y-h*0.13),(x+h*0.45,y-h*0.13)])
                shape(0xFF6848,[(x-5,y-h*0.83),(x-4,y-h*0.13),(x-h*0.37,y-h*0.13)])
                shape(0x123B56,[(x-h*0.46,y-h*0.09),(x+h*0.54,y-h*0.09),(x+h*0.38,y),(x-h*0.33,y)])
                line(0xFFDF91,4,[(x-h*0.38,y+5),(x+h*0.36,y+4)],0.86)
            }
        } else {
            for _ in 0..<280 {
                let x = random(0...1000)
                let y = 744 - pow(abs(x-520)/520, 3)*153 + random(-33...89)
                oval(pick([0x00263B,0x005C53,0x048067,0x0F3640,0x66882D]),x,y,random(14...48),random(6...17),random(-1.5...1.5))
            }
            for _ in 0..<150 {
                let x = random(0...1000)
                let y = 733 - pow(abs(x-520)/520,3)*153 + random(-41...31)
                let c = pick([0xFE4573,0xB50056,0xF90053,0xFF7785,0xFFB235])
                for _ in 0..<3 { oval(c,x+random(-6...6),y+random(-6...6),random(5...14),6,random(-2...2)) }
            }
        }
    }

    private func cranes(_ p: Int) {
        if p == 0 {
            wash(0xFFE3BC,0xF98966,0,1250)
            oval(0xEA352C,545,494,372,372)
            for n in 1...18 {
                line(0xFFD599,1.7,arc(508,507,370+Double(n)*12,370+Double(n)*12,-2.9,1.57),0.7)
            }
            ridgeline(0xBE5551,940,22,1250)
            ridgeline(0x833B5C,1060,29,1250)
        } else if p == 1 {
            func crane(_ x: Double, _ y: Double, _ s: Double) {
                func fold(_ c: Int, _ points: [Point]) {
                    shape(c,points.map { (x+$0.0*s,y+$0.1*s) })
                }
                fold(0x1F4164, [(-64,-10),(-238,-343),(-25,-160),(117,-56)])
                fold(0x3B7A85, [(-64,-10),(-238,-343),(30,-64)])
                fold(0xFFFBDE, [(-135,-54),(73,-181),(419,-410),(143,-49),(56,50)])
                fold(0x86BAB2, [(419,-410),(56,50),(14,-82)])
                fold(0x123953, [(419,-410),(166,-52),(56,50)])
                fold(0xFDE7C7, [(56,50),(359,97),(161,-41)])
                fold(0x2F7078, [(-125,-70),(56,50),(359,97),(7,104)])
                fold(0xFFF6CE, [(-133,-40),(-235,-186),(-387,-121),(-259,-148),(-182,-41),(-81,63)])
                fold(0x133B58, [(-387,-121),(-250,-160),(-259,-148)])
                fold(0xBE3951, [(-254,-157),(-183,-71),(-135,-54),(-235,-186)])
                fold(0xFFFEF2, [(-183,-71),(14,-82),(56,50),(-58,419),(-112,143)])
                fold(0x9FCDC0, [(-58,419),(-125,-30),(14,-82)])
                fold(0x468E95, [(-58,419),(-183,-71),(-125,-30)])
            }
            crane(500,563,1.12)
            crane(830,880,0.27)
            crane(135,336,0.18)
        } else {
            for i in 0..<37 {
                let y = Double(i) * 6.8
                let curve: [Point] = (0...80).map { tick in
                    let x = Double(tick)*13
                    return (x, 970+y+cos(x*0.006+y*0.002)*126)
                }
                line(i%4 == 0 ? 0xFACA7A : 0xF9946D, 2.3, curve, 0.68)
            }
            for _ in 0..<42 {
                let x = random(30...979), y = random(65...1170)
                if abs(x-500) > 224 { oval(0xFFF6C0,x,y,random(3...8),random(6...24),random(-2...2)) }
            }
        }
    }

    private func garden(_ p: Int) {
        let flowers: [Point] = [(184,416),(380,218),(503,446),(730,358),(814,607),(296,675),(554,638)]
        if p == 0 {
            wash(0x14238A,0x325CDF,0,1100)
            rect(0xF9BC7D, 0,986,1000,265)
            for i in 0..<14 {
                let x = Double(i) * 82
                shape(0xE74445,[(x,986),(x+22,986),(x-94,1251),(x-127,1251)])
            }
            oval(0x752C57,565,1129,400,69,-0.10)
        } else if p == 1 {
            for (x,y) in flowers {
                line(0x68BD6C,11,[(x,y),(x*0.7+150,y+191),(487,943)])
            }
            for _ in 0..<42 {
                let x = random(73...926), y = random(328...900)
                let angle = (x-500)*0.003
                line(0x138677,5,[(500,909),(x,y)])
                oval(pick([0x13856D,0x00A27B,0x81C155,0x1E6A4E]),x,y,28,83,-angle)
                line(0xC5D956,2,[(x-62*sin(angle),y+62*cos(angle)),(x+62*sin(angle),y-62*cos(angle))],0.75)
            }
            oval(0xF6F2D0,496,984,210,182)
            rect(0xF6F2D0,380,807,231,110)
            for i in 0..<8 {
                let x = 492+Double(i-4)*46
                let h = sqrt(1-pow((x-493)/216,2))*162
                line(0x174AD1,13,[(x,984-h),(x+18,984-h*0.6),(x-8,984),(x+13,984+h*0.6),(x,984+h)])
            }
            rect(0xFFCE55,371,794,248,33)
        } else {
            for (x,y) in flowers {
                let s = random(83...141)
                let colors = pick([0,1]) == 0 ? [0xFC6432,0xFFB127,0xFF7539] : [0xFA5577,0xED3542,0xF98C84]
                for n in 0..<7 {
                    let a = Double(n)*(.pi*2/7.0)
                    let dx = x + cos(a)*s*0.46, dy = y + sin(a)*s*0.46
                    oval(pick(colors),dx,dy,s*0.66,s*0.54,a)
                    for _ in 0..<5 {
                        let t = a+random(-0.24...0.24)
                        line(0xFFD578,random(0.9...3.5),[(x,y),(x+cos(t)*s*0.76,y+sin(t)*s*0.76)],0.6)
                    }
                }
                oval(0x321947,x,y,s*0.33,s*0.30)
                for _ in 0..<24 {
                    let a = random(0...6.28)
                    oval(0xFFCB2E,x+s*cos(a)*0.29,y+s*sin(a)*0.29,4,5,a)
                }
            }
        }
    }

    private func street(_ p: Int) {
        if p == 0 {
            wash(0x0C1644,0x934193,0,500)
            oval(0xFFBB83,543,166,92,92)
            for _ in 0..<26 {
                let x = random(0...1000), y = random(136...382), w = random(40...133)
                rect(pick([0x123768,0x044475,0x382666,0x1C2675]),x,y,w,479-y)
                rect(0x1A3374,x+6,y-36,5,36)
                for v in stride(from:y+12,to:462,by:16) {
                    for u in stride(from:x+4,to:x+w-12,by:16) where random(0...1) > 0.32 {
                        rect(pick([0xFFB558,0x65DBFF,0xBF5FA6]),u,v,9,5)
                    }
                }
            }
            wash(0x645391,0x0A174C,451,750)
            for _ in 0..<720 {
                let x = random(0...1000), y = random(458...750)
                let palette = abs(x-550) > 245 ? [0xE84254,0xFFB033] : [0x7062D3,0x00B1E8,0xFFE4A8]
                line(pick(palette),random(1...6),[(x,y),(x+random(1...49),y+random(-3...3))],random(0.22...0.87))
            }
        } else if p == 1 {
            for side in 0...1 {
                for i in 1...5 {
                    let s = Double(i)*0.23
                    let x = side == 0 ? 427-392*s : 664+389*s
                    let y = 456+s*130
                    let w = 202*s, h = (460+Double(i%2)*82)*s
                    rect(0x071938,x-w*0.5,y-h,w,h)
                    rect(pick([0x006EAA,0x822452,0xFF5850]),x-w*0.45,y-h*0.43,w*0.9,h*0.35)
                    for k in 0..<4 {
                        let xx = x-w*0.42+Double(k)*w*0.22
                        rect(pick([0xFFAE44,0xFF7351,0xFFF3A7]),xx,y-h*0.39,w*0.184,h*0.24)
                        rect(0x591346,xx,y-h*0.31,w*0.19,h*0.018)
                    }
                    for k in 0..<6 {
                        let xx = x-w*0.53+Double(k)*w*0.18
                        shape(k%2 == 0 ? 0xFF2346 : 0xFFB066,[(xx,y-h*0.59),(xx+w*0.18,y-h*0.59),
                            (xx+w*0.26,y-h*0.41),(xx+w*0.08,y-h*0.41)])
                    }
                    rect(pick([0xF51660,0x00D1CB,0xFF7249]),x-w*0.34,y-h*0.94,w*0.28,h*0.33)
                    for k in 0...3 {
                        let top = y-h*0.91+Double(k)*h*0.074
                        rect(0xFFF8BA,x-w*0.28,top,w*0.154,h*0.04)
                    }
                }
            }
            for n in 0...1 {
                let path: [Point] = (0...60).map { i in
                    let x = Double(i)*1000/60
                    return (x, 42+Double(n)*117+sin(x*0.00314)*126)
                }
                line(0x060F29,4,path)
                for i in stride(from:1,to:60,by:5) {
                    let (x,y) = path[i]
                    rect(0x021332,x-8,y-3,16,13)
                    oval(0xFE2835,x,y+22,20,23)
                    oval(0xFF9942,x,y+21,13,22)
                    line(0xFFEC73,5,[(x,y+5),(x,y+36)])
                }
            }
        } else {
            for (x,y,s) in [(470.0,526.0,0.52),(734,644,1.2),(275,691,1.72),(600,574,0.73)] {
                oval(0x161431,x,y,58*s,7*s)
                line(0x0A102C,12*s,[(x-13*s,y),(x,y-78*s),(x+14*s,y-4*s)])
                oval(0x0D1333,x,y-87*s,25*s,54*s)
                rect(0xFF7246,x-21*s,y-88*s,6*s,51*s)
                oval(0x101330,x,y-144*s,16*s,21*s)
                let top = y-162*s
                shape(pick([0xFFB531,0xFC3E65,0x61CFFD]),arc(x,top,86*s,48*s,.pi,2 * .pi))
                shape(0xB54250,[(x-52*s,top),(x,top-48*s),(x-14*s,top)],0.65)
            }
            for _ in 0..<240 {
                let x = random(0...1030), y = random(0...750)
                line(0xABE8FB,1.4,[(x,y),(x-12,y+33)],0.25)
            }
        }
    }

    private func surf(_ p: Int) {
        if p == 0 {
            wash(0xEF6C4C,0xFFD187,0,462)
            oval(0xFFE8A9,686,271,157,157)
            for i in 0...10 { gull(random(530...945),random(56...262),Double(i)*3+6,0x182A3D) }
            ridgeline(0x80465B,380,13,476)
            rect(0x036F87,0,423,1000,329)
        } else if p == 1 {
            for i in 0...65 {
                let t = Double(i)/65
                let x = 341 - 70*t, y = 326 + t*23
                let r = 117 + t*208
                let a = 3.45 + 2.2*t
                var path = arc(x,y,r,104+t*132,1.28,a)
                path.append((x+r*cos(a)+28,y+(104+t*132)*sin(a)+40))
                let c = pick([0x005076,0x00A2B1,0x20B7AE,0x005879,0x70DDCB])
                line(c,14,path)
                if i%3 == 0 { line(0xEAF2CF,2,path,0.65) }
            }
            for i in 0..<38 {
                let offset = Double(i)*7
                let points: [Point] = (0...75).map { tick in
                    let x = Double(tick)*14
                    return (x,462+offset+cos((x-70+offset*0.25)/110)*72+cos(x/61)*25)
                }
                line(pick([0x005278,0x017693,0x089CAB,0x30C8BA]),13,points)
            }
        } else {
            for _ in 0..<650 {
                let a = random(2.39...6.29)
                let r = random(260...340)
                let x = 271+r*cos(a), y = 343+sin(a)*r*0.77
                let s = random(1...13)
                oval(pick([0xFFFEDE,0x95EDD5,0xFFFBD1]),x,y,s,s*1.1)
            }
            for j in 0..<9 {
                let y = 494+Double(j)*43
                let curve: [Point] = (0...125).map { i in
                    let x = Double(i)*8
                    return (x,y+cos(x/110+Double(j)*0.22)*73+sin(x/32)*11)
                }
                line(0x0B4261,10,curve)
                line(0xFFEFBB,3,curve)
                for (x,y) in curve where random(0...1) > 0.65 {
                    oval(0xFFFAE2,x,y-random(2...17),random(2...12),random(1...6))
                }
            }
        }
    }

    private func arches(_ p: Int) {
        if p == 0 {
            wash(0x2FAFAF,0xE7F7BE,0,760)
            oval(0xFFF397,655,420,114,114)
            ridgeline(0x447F7D,684,16,794)
            wash(0x01889E,0x83DCC3,745,1050)
            for _ in 0..<190 {
                let x = random(0...1000), y = random(749...1000)
                line(0xFFF1BF,3,[(x,y),(x+random(9...92),y-4)],0.55)
            }
        } else if p == 1 {
            rect(0xFFB772,0,0,1000,185)
            rect(0xF58F5D,0,175,220,818)
            rect(0xFFB772,805,179,205,865)
            let curve = arc(514,463,300,299,.pi,2 * .pi)
            shape(0xFFB772,[(214,71),(814,71)] + curve.reversed())
            line(0xD05B46,45,arc(514,463,317,317,.pi,2 * .pi))
            rect(0xD05B46,175,455,44,522)
            rect(0xD05B46,810,455,44,562)
            rect(0xFFDAA1,0,972,1000,302)
            shape(0xF58662,[(0,972),(236,972),(600,1250),(0,1250)])
            shape(0xF58662,[(848,971),(1000,971),(1000,1180)])
            for i in 0...4 {
                let y = 1010+Double(i)*57
                line(0xBB604C,1.8,[(0,y),(1000,y)],0.65)
            }
        } else {
            oval(0xB65046,355,1123,278,51)
            for _ in 0..<31 {
                let x = random(-43...544), y = random(400...855), a = (x-218)*0.0038
                line(0x194846,7,[(244,919),(x,y)])
                oval(pick([0x0A7360,0x26483D,0x599855,0x18604F]),x,y,random(21...47),random(83...190),-a)
                line(0x99C173,3,[(x-75*sin(a),y+75*cos(a)),(x+75*sin(a),y-75*cos(a))])
            }
            shape(0x164979,[(110,852),(370,852),(330,1128),(157,1128)])
            rect(0x215891,91,832,304,57)
            for n in 0...5 { rect(0xF9D581,166+Double(n)*29,913,8,165) }
            for _ in 0..<7 { gull(random(346...704),random(260...590),random(9...31),0x1C4C5D) }
        }
    }

    private func reef(_ p: Int) {
        if p == 0 {
            wash(0x00C3C2,0x062963,0,1250)
            for _ in 0..<19 {
                let x = random(0...1320)
                shape(0xE0FFF7,[(x,0),(x+random(25...113),0),(x-320,954)],0.09)
            }
            for _ in 0..<137 {
                let x = random(0...1000), y = random(0...1250), r = random(2...17)
                line(0xB4FFF6,2,arc(x,y,r,r,0,2 * .pi,count:14),0.54)
                oval(0xB4FFF6,x-r*0.3,y-r*0.48,r*0.21,r*0.14)
            }
        } else if p == 1 {
            for (x,y,s) in [(394.0,324.0,1.2),(704,785,-0.91),(637,495,-0.54),(217,673,0.49)] {
                let c = s < 0 ? 0xFFD451 : 0xFF633A
                shape(c,[(x-136*s,y),(x-306*s,y-135*s),(x-264*s,y),(x-298*s,y+122*s)])
                shape(0xFE9736,[(x-122*s,y),(x-48*s,y-191*s),(x+104*s,y-80*s)])
                oval(c,x,y,abs(191*s),abs(113*s))
                for i in -1...1 {
                    let xx = x+Double(i)*81*s
                    let h = abs((i == 0 ? 101.0 : 81.0)*s)
                    line(0x5A325C,42*abs(s),[(xx,y-h),(xx-16*s,y),(xx+5*s,y+h)])
                    line(0xFFF1BE,29*abs(s),[(xx,y-h),(xx-16*s,y),(xx+5*s,y+h)])
                }
                oval(0xFFF6CF,x+133*s,y-abs(24*s),abs(24*s),abs(24*s))
                oval(0x092B53,x+139*s,y-abs(25*s),abs(15*s),abs(15*s))
            }
        } else {
            func coral(_ x: Double, _ y: Double, _ direction: Double, _ length: Double, _ depth: Int, _ c: Int) {
                guard depth > 0 else { return }
                let dx = x+cos(direction)*length, dy = y+sin(direction)*length
                line(c,Double(depth)*6,[(x,y),(dx,dy)])
                coral(dx,dy,direction+random(0.24...0.6),length*0.73,depth-1,c)
                coral(dx,dy,direction-random(0.24...0.65),length*0.76,depth-1,c)
            }
            for _ in 0..<24 {
                let x = random(0...1000)
                let length = 75+pow(abs(x-500)/500,1.7)*95
                coral(x,1290,random(-1.94 ... -1.26),length,5,pick([0xF94C67,0xE73970,0xFF8E64,0xFFBE51,0x781867]))
            }
        }
    }

    private func forest(_ p: Int) {
        if p == 0 {
            wash(0x091445,0x885597,0,651)
            for _ in 0..<433 {
                let x = random(0...1000), y = random(0...460)
                let r = random(0.7...2.5)
                oval(0xFFEBB0,x,y,r,r)
            }
            for i in 0...224 {
                let x = Double(i)*4.6, y = 231+cos(x/131)*53+cos(x/70)*42
                line(0x32FFC6,9,[(x,y),(x+57,y-random(92...242))],0.048)
                line(0x52F8D1,9,[(x,y),(x+32,y-89)],0.095)
                line(0xC0FFAF,7,[(x,y),(x+8,y-23)],0.2)
            }
            oval(0xFFE39A,651,261,119,119)
            oval(0xFDF3CC,647,257,114,114)
        } else if p == 1 {
            ridgeline(0x815581,364,18,661)
            ridgeline(0x395186,423,32,665)
            ridgeline(0x1A386D,496,29,697)
            wash(0x26788A,0x081742,533,750)
            for _ in 0..<317 {
                let x = random(0...1000), y = random(535...745)
                let c = abs(x-644) < (y-459)*0.46 ? 0xFFE2A7 : 0x44A4B8
                line(c,random(0.6...3),[(x,y),(x+random(4...72),y+1)],0.44)
            }
        } else {
            shape(0x0D1434,[(0,487),(388,659),(776,736),(1000,675),(1000,750),(0,750)])
            for _ in 0..<84 {
                let x = random(0...1000)
                let y = 757-pow(abs(x-600)/600,2)*252
                let h = random(55...150)+pow(abs(x-600)/520,2)*132
                let color = pick([0x07132D,0x0F2043,0x14315A])
                if abs(x-642) < 130 { continue }
                rect(color,x-3,y-h,7,h+55)
                for n in 0..<7 {
                    let t = Double(n)/7
                    let yy = y-h+h*t
                    let w = h*(0.05+0.13*t)
                    shape(color,[(x,yy-14),(x+w,yy+0.21*h),(x,yy+0.17*h),(x-w,yy+0.21*h)])
                }
            }
            shape(0xF76644,[(334,702),(424,579),(514,702)])
            shape(0xFCA236,[(334,702),(424,579),(429,702)])
            shape(0xFFE798,[(393,702),(424,593),(438,702)])
        }
    }
}
