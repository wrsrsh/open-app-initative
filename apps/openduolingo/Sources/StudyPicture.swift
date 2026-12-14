import Foundation

/// Flat-print illustrations use the same 120 × 100 drawing space at every size.
/// The coordinates are independent of emoji fonts and speech settings.
struct StudyPicture {
    enum Shape: Equatable {
        case ellipse
        case rect(Double)
        case polygon([CGPoint])
        case line([CGPoint], Double)
    }

    struct Mark: Equatable {
        let shape: Shape
        let center: CGPoint
        let size: CGSize
        let degrees: Double
        let ink: Int
    }

    let subject: Int
    private(set) var marks: [Mark] = []

    init(phraseID: Int) {
        let chapter = phraseID / 10
        // Show the subject of a longer phrase, including when it differs
        // from the first word taught in that lesson.
        let examples = [[1, 0], [10, 14], [21, 20], [30, 33], [43, 44], [51, 50]]
        let offset = phraseID % 10
        if examples.indices.contains(chapter), (5...6).contains(offset) {
            subject = examples[chapter][offset - 5]
        } else { subject = phraseID }
        oval(60, 89, 75, 9, 0xE5EDF3)
        switch subject {
        case 0, 3: cup(tea: subject == 3)
        case 1: loaf()
        case 2: drop()
        case 4: milk()
        case 10...14: fruit()
        case 20, 21, 24: pet()
        case 22: fish()
        case 23: bird()
        case 30, 33: transit()
        case 31: car()
        case 32: bicycle()
        case 34: flight()
        case 40...44: outside()
        case 50...54: home()
        default: break
        }
    }

    private mutating func oval(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ ink: Int, _ turn: Double = 0) {
        marks.append(Mark(shape: .ellipse, center: CGPoint(x: x, y: y), size: CGSize(width: w, height: h),
                          degrees: turn, ink: ink))
    }

    private mutating func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double,
                              _ ink: Int, _ turn: Double = 0) {
        marks.append(Mark(shape: .rect(r), center: CGPoint(x: x, y: y), size: CGSize(width: w, height: h),
                          degrees: turn, ink: ink))
    }

    private mutating func trace(_ ink: Int, _ width: Double, _ xy: Double...) {
        precondition(xy.count.isMultiple(of: 2))
        let points = stride(from: 0, to: xy.count, by: 2).map { i in CGPoint(x: xy[i], y: xy[i+1]) }
        marks.append(Mark(shape: width == 0 ? .polygon(points) : .line(points, width),
                          center: .zero, size: .zero, degrees: 0, ink: ink))
    }

    private mutating func cup(tea: Bool) {
        let edge = tea ? 0x009985 : 0x476BC0
        let face = tea ? 0x1CC5A1 : 0x58B8F1
        oval(58, 82, 91, 14, edge)
        oval(58, 79, 91, 13, 0xD1E9F5)
        oval(58, 79, 67, 7, 0x92B4DB)
        oval(88, 52, 33, 34, edge)
        oval(88, 50, 20, 21, 0xFFFFFF)
        box(53, 56, 64, 51, 21, edge)
        box(51, 52, 60, 47, 19, face)
        box(53, 40, 64, 17, 4, face)
        oval(53, 32, 64, 16, 0xE5F6FF)
        oval(53, 33, 54, 11, tea ? 0x9FBC32 : 0x864632)
        oval(49, 34, 40, 6, tea ? 0xD2E069 : 0xAD6140)
        box(30, 54, 5, 15, 2.5, tea ? 0x83E2CA : 0xA8DEFF)
        if tea {
            trace(0xFFFCDE, 2, 63, 33, 73, 39, 73, 49)
            box(73, 57, 15, 17, 3, 0xFFDD7B)
            oval(73, 57, 7, 5, 0xE29A2A, -35)
        } else {
            oval(55, 55, 19, 12, 0x73473A, -34)
            trace(0xE8AD82, 1.8, 49, 60, 56, 56, 61, 50)
        }
        trace(0xA5C2CD, 3, 43, 19, 40, 13, 44, 7)
        trace(0xA5C2CD, 3, 58, 19, 55, 13, 59, 6)
    }

    private mutating func loaf() {
        box(61, 54, 95, 35, 17.5, 0xC56325, -35)
        box(58, 48, 95, 34, 17, 0xF5982B, -35)
        box(55, 44, 88, 25, 12, 0xFFBE45, -35)
        for (x, y) in [(Double(34), Double(58)), (51,46), (68,34), (85,22)] {
            oval(x, y, 11, 21, 0xE78426, -54)
            oval(x-2, y-2, 8, 17, 0xFFF0B5, -54)
        }
        oval(31, 75, 5, 3, 0xFADF8E, -33)
        oval(78, 53, 4, 3, 0xFADF8E, -33)
    }

    private mutating func drop() {
        oval(60, 58, 62, 61, 0x1E97DB)
        trace(0x1E97DB, 0, 29, 56, 34, 42, 60, 7, 85, 40, 91, 56)
        oval(57, 54, 55, 53, 0x3BBFFA)
        trace(0x3BBFFA, 0, 31, 49, 36, 39, 60, 7, 80, 47)
        oval(46, 46, 10, 20, 0xBEF3FF, 28)
        oval(44, 61, 6, 6, 0xBEF3FF)
        oval(67, 73, 19, 6, 0x74D1F5, -26)
    }

    private mutating func milk() {
        box(59, 15, 51, 14, 3, 0x438DE0)
        trace(0x74CEEF, 0, 21, 39, 34, 18, 85, 18, 99, 39)
        trace(0x395AAF, 0, 75, 39, 85, 18, 99, 39)
        box(60, 61, 78, 52, 4, 0xB3D9F4)
        box(48, 61, 54, 52, 4, 0xECF6FF)
        box(48, 80, 54, 13, 4, 0x3DA5EF)
        box(87, 80, 24, 13, 4, 0x396BBD)
        oval(44, 27, 21, 10, 0xFFFFFF)
        oval(44, 25, 21, 8, 0xDDE8F1)
        oval(48, 57, 28, 22, 0xFFFFFF)
        oval(41, 49, 11, 8, 0x273345)
        oval(54, 50, 9, 8, 0x273345)
        oval(48, 63, 20, 11, 0xFFADA5)
        for x in [Double(44), 52] { oval(x, 63, 3, 4, 0x823D38) }
    }

    private mutating func fruit() {
        switch subject {
        case 10:
            oval(60, 60, 68, 56, 0xDA3649)
            oval(47, 53, 46, 61, 0xFF5260, -16)
            oval(74, 55, 45, 62, 0xFA4550, 16)
            oval(39, 41, 9, 17, 0xFFA49D, 28)
        case 11:
            oval(60, 60, 70, 57, 0x8AB238)
            oval(56, 57, 63, 55, 0xB7D93D)
            oval(60, 38, 37, 48, 0xB7D93D)
            oval(39, 56, 9, 16, 0xF5F79B, 25)
            oval(72, 70, 4, 4, 0x82AD32)
            oval(80, 62, 4, 4, 0x82AD32)
        case 12:
            oval(60, 56, 76, 66, 0xEB7F1F)
            oval(56, 53, 69, 61, 0xFFAC23)
            oval(37, 42, 9, 16, 0xFFE281, 31)
            oval(70, 68, 5, 5, 0xE9891F)
            oval(78, 60, 4, 4, 0xE9891F)
            oval(66, 60, 3, 3, 0xE9891F)
        case 13:
            for row in 0...2 {
                let y = 37 + Double(row) * 19
                for index in 0..<(3-row) {
                    let x = 36 + Double(row) * 12 + Double(index) * 24
                    oval(x, y, 29, 28, 0x6738B7)
                    oval(x-2, y-2, 25, 23, 0x9556DC)
                    oval(x-6, y-5, 8, 6, 0xD592F7, -33)
                }
            }
        default:
            trace(0xEBA81C, 0, 21, 47, 39, 58, 62, 57, 76, 42, 81, 14, 95, 20, 99, 44,
                  88, 70, 64, 84, 42, 83, 28, 71)
            trace(0xFFE75F, 0, 21, 47, 39, 53, 59, 50, 72, 39, 81, 14, 90, 20, 88, 46,
                  77, 65, 60, 75, 38, 72, 27, 64)
            trace(0xFFF4B1, 5, 36, 61, 57, 61, 71, 53)
            box(87, 15, 13, 11, 3, 0x805938, 16)
            oval(23, 50, 8, 9, 0x805938)
            return
        }
        box(60, 19, 6, 19, 3, 0x955735, -17)
        oval(74, 16, 24, 12, 0x3AA652, -29)
    }

    private mutating func pet() {
        let rabbit = subject == 24
        let cat = subject == 21
        let face = rabbit ? 0xDAE6F3 : cat ? 0xFFB44F : 0xE99D5C
        let shadow = rabbit ? 0xAFC3DE : cat ? 0xD18632 : 0xA45F39
        for sign in [Double(-1), 1] {
            if rabbit {
                oval(60 + sign*15, 30, 21, 49, shadow, sign*14)
                oval(60 + sign*15, 28, 19, 47, face, sign*14)
                oval(60 + sign*15, 26, 10, 30, 0xFF9AA7, sign*14)
            } else if cat {
                trace(face, 0, 60 + sign*35, 41, 60 + sign*33, 11, 60 + sign*8, 30)
                trace(0xEF7463, 0, 60 + sign*29, 36, 60 + sign*28, 21, 60 + sign*17, 30)
            } else {
                oval(60 + sign*31, 42, 28, 55, shadow, sign*28)
            }
        }
        oval(60, 58, 76, 62, shadow)
        oval(60, 54, 76, 62, face)
        if !cat && !rabbit { oval(43, 47, 30, 31, 0xFFF0D6) }
        for sign in [Double(-1), 1] {
            oval(60 + sign*15, 49, 8, 11, 0x26334B)
            oval(59 + sign*15, 47, 3, 3, 0xFFFFFF)
            oval(60 + sign*24, 60, 9, 5, 0xF3978D)
            oval(60 + sign*7, 68, 18, 15, 0xFFF9EA)
            if cat {
                trace(0x794526, 1.9, 60 + sign*25, 65, 60 + sign*45, 62)
                trace(0x794526, 1.9, 60 + sign*25, 70, 60 + sign*44, 74)
            }
        }
        if cat {
            box(60, 30, 6, 14, 3, shadow)
            box(48, 30, 5, 10, 2, shadow, -17)
            box(72, 30, 5, 10, 2, shadow, 17)
        }
        oval(60, 61, 12, 8, rabbit ? 0xEB7586 : 0x363B4E)
        trace(0x363B4E, 2, 54, 69, 57, 70, 60, 68, 63, 70, 66, 69)
    }

    private mutating func fish() {
        trace(0xF3832C, 0, 80, 50, 108, 29, 108, 74)
        trace(0xFFBE37, 0, 37, 37, 61, 14, 72, 39)
        oval(51, 51, 79, 53, 0xF3832C)
        oval(49, 47, 73, 46, 0xFFA32A)
        box(50, 51, 12, 50, 6, 0xFFF6D2)
        box(72, 51, 9, 40, 4, 0xFFF6D2)
        oval(33, 45, 18, 18, 0xFFFFFF)
        oval(30, 45, 9, 11, 0x273A52)
        oval(58, 61, 21, 12, 0xE5632A, 23)
        oval(18, 22, 8, 8, 0x79D5FA)
        oval(10, 11, 5, 5, 0x79D5FA)
    }

    private mutating func bird() {
        trace(0xED8423, 5, 55, 70, 55, 86, 47, 86)
        trace(0xED8423, 5, 67, 70, 67, 86, 59, 86)
        trace(0x3B68C3, 0, 71, 50, 108, 39, 84, 66)
        oval(57, 55, 68, 49, 0x3996EE)
        oval(45, 33, 47, 47, 0x3996EE)
        oval(47, 58, 39, 32, 0x92DEFF)
        oval(71, 53, 35, 23, 0x335BB1, -21)
        oval(36, 30, 10, 11, 0x203450)
        oval(34, 28, 3, 4, 0xFFFFFF)
        trace(0xFFBA33, 0, 23, 32, 9, 39, 26, 45)
    }

    private mutating func transit() {
        let train = subject == 30
        if train {
            trace(0x7B8DA2, 5, 39, 72, 26, 90)
            trace(0x7B8DA2, 5, 81, 72, 94, 90)
            trace(0x91A9BD, 4, 32, 84, 88, 84)
        } else {
            for x in [Double(40), 80] { box(x, 81, 14, 16, 4, 0x364858) }
            box(60, 38, 99, 15, 6, 0xF99925)
        }
        box(60, 46, 78, 74, 16, train ? 0x3472B3 : 0xDC7228)
        box(60, 42, 78, 69, 16, train ? 0x64BFF4 : 0xFFBC30)
        box(60, 38, 64, 29, 8, 0x173B67)
        box(60, 39, 60, 24, 6, 0x386792)
        trace(0x578DB2, 0, 32, 48, 45, 28, 58, 28, 43, 48)
        box(60, 37, 3, 26, 1, 0x173B67)
        box(60, 16, 30, 7, 3, 0xF8F9F5)
        box(60, 64, 74, 4, 2, train ? 0x3975BB : 0xEA8E1B)
        for x in [Double(35), 85] { oval(x, 64, 12, 12, 0xFFFBD9) }
    }

    private mutating func wheel(_ x: Double, _ y: Double, _ r: Double) {
        oval(x, y, r*2, r*2, 0x293951)
        oval(x, y, r*1.27, r*1.27, 0xCBD7DF)
        oval(x, y, r/2, r/2, 0x72839A)
    }

    private mutating func car() {
        box(61, 42, 64, 43, 18, 0xF34753)
        box(61, 41, 49, 29, 10, 0xB4E5F8)
        box(61, 41, 5, 29, 1, 0xF34753)
        box(60, 60, 102, 34, 11, 0xC13249)
        box(60, 57, 102, 29, 11, 0xFE5462)
        box(16, 56, 13, 8, 3, 0xFFF7C9)
        box(105, 56, 9, 7, 2, 0xECC72A)
        wheel(32, 74, 15)
        wheel(87, 74, 15)
    }

    private mutating func bicycle() {
        for x in [Double(28), 92] {
            oval(x, 67, 43, 43, 0x314056)
            oval(x, 67, 33, 33, 0xFFFFFF)
        }
        trace(0x098B7D, 5, 28, 67, 45, 38, 82, 38, 60, 67, 28, 67)
        trace(0x20BC9C, 6, 60, 67, 39, 24)
        trace(0x20BC9C, 6, 92, 67, 78, 19)
        trace(0x273855, 5, 78, 20, 89, 20, 89, 24)
        box(38, 24, 24, 8, 4, 0x293951)
        oval(60, 67, 12, 12, 0xFFAA26)
        trace(0x45536D, 3, 59, 67, 64, 76, 69, 76)
    }

    private mutating func flight() {
        trace(0x4599DB, 0, 63, 55, 50, 83, 39, 90, 39, 54, 16, 45, 10, 31, 28, 30, 38, 38)
        box(62, 46, 103, 22, 11, 0x3D6FA6, -26)
        box(61, 42, 103, 19, 9, 0x8BCEFB, -26)
        trace(0x3073B9, 0, 61, 39, 40, 18, 51, 12, 81, 29)
        trace(0x64BDF4, 0, 49, 55, 68, 82, 82, 77, 75, 40)
        for i in 0..<3 { oval(77 + Double(i)*8, 35 - Double(i)*4, 5, 5, 0x254362) }
    }

    private mutating func outside() {
        switch subject {
        case 40:
            oval(89, 27, 30, 30, 0xFFC24A)
            trace(0xA7CDE4, 0, 31, 83, 78, 30, 113, 83)
            trace(0x7298CF, 0, 5, 83, 48, 11, 94, 83)
            trace(0x496BA9, 0, 48, 11, 42, 83, 94, 83)
            trace(0xE6F9FF, 0, 48, 11, 29, 43, 44, 39, 51, 46, 57, 36, 65, 38)
            box(59, 82, 108, 9, 4, 0x7FCA74)
        case 41:
            box(60, 71, 16, 36, 5, 0x9B5D3B)
            oval(50, 43, 74, 51, 0x46A256)
            oval(83, 43, 46, 51, 0x2F8F51)
            oval(60, 32, 56, 54, 0x82CF4B)
            oval(38, 41, 42, 43, 0x82CF4B)
            trace(0x9B5D3B, 5, 38, 49, 60, 68, 81, 42)
            box(60, 58, 6, 45, 3, 0x9B5D3B)
            oval(46, 24, 19, 9, 0xC9E879, -28)
        case 42:
            box(60, 66, 8, 47, 4, 0x2D9D79)
            oval(41, 70, 44, 20, 0x39BC76, 39)
            oval(77, 75, 39, 17, 0x7BC957, -38)
            oval(60, 32, 39, 53, 0xE54165)
            oval(48, 35, 26, 56, 0xFF7781, -38)
            oval(71, 36, 28, 56, 0xFF5263, 39)
        case 43:
            for i in 0..<8 {
                let t = Double(i) * Double.pi / 4
                box(60 + cos(t)*38, 47 + sin(t)*38, 12, 6, 3, 0xFFAB25, Double(i)*45)
            }
            oval(60, 48, 54, 54, 0xFFA91D)
            oval(60, 45, 54, 52, 0xFFD541)
            oval(49, 32, 16, 8, 0xFFEFA4, -34)
        default:
            oval(56, 46, 72, 76, 0xFFAC25)
            oval(54, 43, 70, 70, 0xFFDF64)
            oval(76, 31, 62, 61, 0xFFFFFF)
            oval(37, 53, 8, 9, 0xF8C347)
            oval(47, 65, 5, 5, 0xF8C347)
            trace(0xECA031, 0, 73, 23, 77, 34, 87, 38, 77, 42, 73, 53, 68, 42, 58, 38, 68, 34)
            oval(95, 22, 8, 8, 0xFFCD4D)
        }
    }

    private mutating func home() {
        switch subject {
        case 50:
            box(60, 50, 65, 79, 9, 0x204E9E)
            box(62, 77, 57, 13, 5, 0xFFF2D2)
            box(59, 40, 63, 63, 8, 0x3187D4)
            box(66, 39, 49, 61, 7, 0x5DB6FA)
            box(63, 26, 33, 9, 3, 0xD7F0FF)
            box(64, 39, 18, 4, 2, 0xD7F0FF)
            trace(0xFF6867, 0, 68, 75, 81, 75, 81, 92, 75, 87, 68, 92)
        case 51:
            box(64, 53, 79, 16, 5, 0xD8871B, -44)
            box(62, 50, 79, 15, 4, 0xFFC534, -44)
            box(34, 78, 21, 9, 3, 0xE58A16, 44)
            box(46, 68, 22, 9, 3, 0xF3A620, 44)
            oval(81, 33, 49, 49, 0xE58A16)
            oval(81, 29, 48, 46, 0xFFD652)
            oval(83, 29, 21, 21, 0xB76F15)
            oval(83, 31, 20, 20, 0xFFFFFF)
        case 52:
            for x in [Double(36), 84] {
                box(x, 69, 10, 40, 4, 0x934D34)
                box(x, 37, 9, 57, 4, 0xAB6431)
            }
            box(60, 22, 65, 27, 6, 0xDC8745)
            box(60, 19, 65, 22, 6, 0xF5AD61)
            box(60, 56, 70, 14, 5, 0xAF5838)
            box(60, 51, 72, 11, 5, 0xE79545)
        case 53:
            box(18, 57, 12, 59, 5, 0x945736)
            box(102, 69, 12, 36, 5, 0x945736)
            box(60, 70, 90, 13, 6, 0xC9814F)
            box(60, 55, 77, 25, 7, 0xA7CEFF)
            box(36, 44, 28, 16, 7, 0xF0F4FF)
            box(74, 51, 46, 28, 6, 0x517ADA)
            box(57, 51, 13, 29, 3, 0x70BFFA)
        default:
            box(60, 48, 62, 82, 4, 0x914933)
            box(60, 51, 50, 75, 2, 0xDA7C46)
            box(60, 51, 40, 63, 3, 0xB05A39)
            box(60, 51, 32, 56, 3, 0xE79250)
            oval(73, 54, 13, 13, 0x915335)
            oval(73, 52, 13, 13, 0xFFD344)
            box(60, 88, 71, 6, 2, 0x9B5535)
        }
    }
}

extension StudyPicture {
    /// Distinct subjects for the five practice tiles, independent of vocabulary IDs.
    init(practice: ExtraMode) {
        subject = -1 - (ExtraMode.allCases.firstIndex(of: practice) ?? 0)
        oval(60, 89, 80, 9, 0xE6EFF4)
        switch practice {
        case .add:
            // A small slate and a golden addition key.
            box(67, 48, 65, 71, 11, 0x2861B8, -7)
            box(66, 44, 65, 71, 11, 0x32B6FF, -7)
            box(64, 28, 51, 22, 6, 0x197FC5, -7)
            box(64, 27, 47, 17, 5, 0xDBF6FF, -7)
            trace(0x3076B6, 3, 74, 19, 81, 18, 78, 29)
            trace(0x3076B6, 3, 69, 21, 70, 29)
            for row in 0..<2 {
                for col in 0..<3 {
                    let x = 51.0 + Double(col) * 17 + Double(row) * 2
                    let y = 53.0 - Double(col) * 2 + Double(row) * 16
                    box(x, y + 2, 13, 11, 3, 0x2268B6, -7)
                    box(x, y, 13, 11, 3, 0xFFFFFF, -7)
                }
            }
            box(37, 65, 42, 42, 11, 0xE9900A, 9)
            box(37, 61, 42, 42, 11, 0xFFBD29, 9)
            box(37, 61, 26, 7, 3.5, 0xFFFFFF, 9)
            box(37, 61, 7, 26, 3.5, 0xFFFFFF, 9)
        case .sequence:
            // A trail of pebbles in groups of one, two and three.
            trace(0xB8E07B, 9, 25, 65, 56, 27, 91, 61)
            trailCounter(25, 65, 0x55C858, 0x279F4F)
            trailCounter(56, 27, 0x12C59E, 0x009976)
            trailCounter(91, 61, 0x16ABEB, 0x197CB7)
            oval(25, 65, 9, 9, 0xFFFFFF)
            oval(51, 30, 7, 7, 0xFFFFFF)
            oval(61, 23, 7, 7, 0xFFFFFF)
            oval(85, 55, 6, 6, 0xFFFFFF)
            oval(91, 61, 6, 6, 0xFFFFFF)
            oval(97, 67, 6, 6, 0xFFFFFF)
            trace(0x77D33B, 4, 17, 37, 22, 27, 32, 23)
            trace(0x77D33B, 4, 24, 20, 32, 23, 29, 31)
        case .price:
            // Notes tucked into a wallet with a bright, round coin.
            box(62, 39, 74, 45, 5, 0x1DA75C, 23)
            box(62, 39, 67, 38, 4, 0x99E76E, 23)
            oval(62, 39, 26, 26, 0x1DA75C)
            box(52, 41, 71, 43, 6, 0x15996C, -14)
            box(52, 41, 65, 37, 4, 0xCEF9A8, -14)
            oval(52, 42, 26, 26, 0x27BA76)
            box(54, 64, 82, 46, 8, 0x4951AD)
            box(54, 59, 82, 46, 8, 0x738CF4)
            box(80, 60, 37, 22, 6, 0x4951AD)
            oval(73, 60, 8, 8, 0xAECFFF)
            oval(87, 71, 43, 43, 0xD89015)
            oval(87, 68, 43, 43, 0xFFC138)
            oval(87, 68, 33, 33, 0xFFE78A)
            oval(87, 68, 27, 27, 0xFFBA24)
            trace(0xFFFBE1, 4, 82, 65, 87, 60, 87, 76)
        case .grid:
            // Nine colored tiles with one open position.
            box(60, 52, 82, 82, 12, 0x7253B6)
            box(60, 48, 82, 82, 12, 0xA377EF)
            for row in 0..<3 {
                for col in 0..<3 {
                    let x = 35.0 + 25 * Double(col)
                    let y = 23.0 + 25 * Double(row)
                    let middle = row == 1 && col == 1
                    let ink = middle ? 0x7253B6 : (row + col).isMultiple(of: 2) ? 0x88DDF7 : 0xFFFFFF
                    box(x, y, 21, 21, 5, ink)
                }
            }
            trace(0xFFFFFF, 2.8, 56, 45, 58, 42, 62, 42, 64, 45, 60, 49)
            oval(60, 54, 3, 3, 0xFFFFFF)
        case .music:
            for n in 0..<5 {
                let y = 24.0 + Double(n) * 12
                trace(0xD6C7F4, 3, 13, y, 107, y)
            }
            oval(35, 72, 33, 24, 0x8A4BD1, -23)
            oval(80, 61, 33, 24, 0x8A4BD1, -23)
            trace(0x8A4BD1, 6, 48, 68, 48, 28, 93, 17, 93, 57)
            box(70, 25, 51, 13, 3, 0xB171F7, -14)
        }
    }

    private mutating func trailCounter(_ x: Double, _ y: Double, _ face: Int, _ shadow: Int) {
        oval(x, y + 4, 38, 38, shadow)
        oval(x, y, 38, 38, face)
    }
}
