import SwiftUI

/// Original field-guide plates rendered at the card's actual display scale.
struct FinchPlate: View {
    var body: some View {
        Canvas { context,size in
            context.scaleBy(x:size.width/920,y:size.height/708)
            context.fill(Path(CGRect(x:0,y:0,width:920,height:708)),with:.color(.white))
            for index in 0..<4 {
                var layer = context
                layer.translateBy(x:index%2 == 0 ? 43 : 499,y:index < 2 ? 25 : 340)
                bird(&layer,index:index)
                let labels = ["1.  Strong seed bill","2.  Rounded seed bill","3.  Slender ground bill","4.  Fine probing bill"]
                let caption = Text(labels[index]).font(.system(size:19,design:.serif).italic()).foregroundStyle(.black)
                layer.draw(caption,at:CGPoint(x:36,y:297),anchor:.leading)
            }
        }
        .aspectRatio(920/708,contentMode:.fit)
        .accessibilityLabel("Four original illustrations of finches with different beak shapes")
    }

    private func bird(_ context: inout GraphicsContext, index: Int) {
        let colors: [[Color]] = [
            [Color(white:0.12),Color(white:0.27),Color(white:0.08)],
            [Color(red:0.26,green:0.23,blue:0.22),Color(white:0.10),Color(white:0.31)],
            [Color(red:0.28,green:0.30,blue:0.24),Color(red:0.48,green:0.44,blue:0.30),Color(red:0.79,green:0.72,blue:0.48)],
            [Color(red:0.39,green:0.38,blue:0.22),Color(red:0.53,green:0.56,blue:0.31),Color(red:0.93,green:0.80,blue:0.30)]
        ]
        let dark = Color(red:0.08,green:0.08,blue:0.072)
        let pale = Color(red:0.99,green:0.91,blue:0.70)
        let palette = colors[index]
        var head = Path()
        head.move(to:CGPoint(x:104,y:132))
        head.addCurve(to:CGPoint(x:258,y:24),control1:CGPoint(x:116,y:70),control2:CGPoint(x:180,y:18))
        head.addCurve(to:CGPoint(x:386,y:134),control1:CGPoint(x:328,y:29),control2:CGPoint(x:365,y:71))
        head.addCurve(to:CGPoint(x:326,y:242),control1:CGPoint(x:351,y:151),control2:CGPoint(x:337,y:202))
        head.addCurve(to:CGPoint(x:190,y:265),control1:CGPoint(x:286,y:222),control2:CGPoint(x:215,y:246))
        head.addCurve(to:CGPoint(x:104,y:132),control1:CGPoint(x:181,y:206),control2:CGPoint(x:109,y:202))
        context.fill(head,with:.linearGradient(Gradient(colors:palette),startPoint:CGPoint(x:252,y:20),endPoint:CGPoint(x:236,y:247)))
        context.stroke(head,with:.color(dark.opacity(0.74)),lineWidth:1.4)
        var feather = context
        feather.clip(to:head)
        var seed = UInt64(index+98)
        func jitter(_ limit: Double) -> Double {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Double(seed >> 32) / 4_294_967_296 * limit
        }
        for _ in 0..<1400 {
            let x = 96+jitter(295), y = 20+jitter(249)
            let angle = atan2(y-98,x-163)+0.2+jitter(0.42)
            let length = 6+jitter(31)
            var strand = Path()
            strand.move(to:CGPoint(x:x,y:y))
            strand.addLine(to:CGPoint(x:x+cos(angle)*length,y:y+sin(angle)*length))
            let tint = jitter(1) < 0.57 ? dark : pale
            feather.stroke(strand,with:.color(tint.opacity(0.05+jitter(0.25))),lineWidth:0.5+jitter(2))
        }
        let depth = [69.0,50.0,31.0,24.0][index]
        let tip = CGPoint(x:[9.0,30.0,17.0,2.0][index],y:163+Double(index)*5)
        var bill = Path()
        bill.move(to:tip)
        bill.addQuadCurve(to:CGPoint(x:129,y:150-depth),control:CGPoint(x:59,y:144-depth*0.94))
        bill.addQuadCurve(to:CGPoint(x:158,y:144),control:CGPoint(x:149,y:122))
        bill.addQuadCurve(to:CGPoint(x:128,y:154+depth),control:CGPoint(x:158,y:185))
        bill.addQuadCurve(to:tip,control:CGPoint(x:71,y:166+depth*0.37))
        context.fill(bill,with:.linearGradient(Gradient(colors:[dark,Color(red:0.58,green:0.46,blue:0.32),pale,dark]),
                                               startPoint:CGPoint(x:74,y:126-depth*0.6),endPoint:CGPoint(x:82,y:161+depth)))
        context.stroke(bill,with:.color(dark),lineWidth:2)
        var nib = context
        nib.clip(to:bill)
        for _ in 0..<101 {
            var stroke = Path()
            let t = jitter(depth*2)
            stroke.move(to:tip)
            stroke.addQuadCurve(to:CGPoint(x:163,y:153-depth+t),control:CGPoint(x:60,y:118-depth*0.24+t*0.46))
            nib.stroke(stroke,with:.color(dark.opacity(jitter(0.43))),lineWidth:0.9)
        }
        var seam = Path()
        seam.move(to:tip)
        seam.addQuadCurve(to:CGPoint(x:156,y:150),control:CGPoint(x:75,y:131))
        context.stroke(seam,with:.color(dark),lineWidth:4)
        let x = 232.0-Double(index)*4
        context.fill(Path(ellipseIn:CGRect(x:x-24,y:78,width:52,height:46)),with:.color(dark.opacity(0.47)))
        context.fill(Path(ellipseIn:CGRect(x:x-16,y:81,width:40,height:39)),with:.color(pale.opacity(0.88)))
        context.fill(Path(ellipseIn:CGRect(x:x-14,y:83,width:36,height:35)),with:.color(dark))
        context.fill(Path(ellipseIn:CGRect(x:x-9,y:87,width:9,height:8)),with:.color(.white))
        context.fill(Path(ellipseIn:CGRect(x:x+11,y:107,width:4,height:4)),with:.color(.white.opacity(0.75)))
        context.fill(Path(ellipseIn:CGRect(x:114,y:119,width:21,height:6)),with:.color(dark))
    }
}

struct MeasurementPlate: View {
    private let rows = [
        ["Bill length","14.1", "10.6"],["Bill depth","10.7", "6.3"],["Bill width","9.2", "5.8"],
        ["Head length","30.4","24.1"],["Wing chord","75.0","64.0"],["Tail length","48.1","43.5"]
    ]

    var body: some View {
        GeometryReader { geo in
            let zoom = min(geo.size.width/540,geo.size.height/382)
            VStack(alignment:.leading,spacing:12) {
                Text("**Table 1**    Field study of two feeding strategies")
                    .font(.system(size:18,weight:.medium))
                Divider().overlay(Color.black)
                Grid(alignment:.leading,horizontalSpacing:36,verticalSpacing:8) {
                    GridRow {
                        Text("Trait (mm)").frame(width:166,alignment:.leading)
                        Text("Seed bill").frame(width:100,alignment:.leading)
                        Text("Fine bill").frame(width:99,alignment:.leading)
                    }.italic()
                    Divider()
                    ForEach(rows,id:\.self) { row in
                        GridRow {
                            Text(row[0])
                            Text(row[1])
                            Text(row[2])
                        }
                    }
                }
                .font(.system(size:18)).monospacedDigit()
                Divider().overlay(Color.black)
                Text("Illustrative measurements for the field notebook.")
                    .font(.system(size:15,design:.serif)).italic()
            }
            .foregroundStyle(.black)
            .padding(24)
            .frame(width:540,height:382,alignment:.topLeading)
            .scaleEffect(zoom,anchor:.topLeading)
        }.background(.white).aspectRatio(540/382,contentMode:.fit)
    }
}

struct FieldPaper: View {
    private let paragraphs = [
        "A short, deep beak and a narrow one can look equally effective in a sketch. The contrast becomes apparent when each bird begins to feed. On the edge of the path the larger finches rested briefly on stones before collecting and opening seeds.",
        "We drew each profile in the order it appeared. A field sketch records the apparent angle of the mandible, the position of the eye and the slope of the forehead. Repeated observations are essential because perspective alone can change the apparent outline.",
        "For the next visit, mark the dominant plants in each feeding patch. Record the sizes of the available seeds and the time spent opening each one. Keep a separate count for insects taken near the water.",
        "This notebook is an invitation to observe. The sample measurements illustrate a method of comparison and do not describe a surveyed population."
    ]
    var body: some View {
        GeometryReader { geo in
            let zoom = min(geo.size.width/500,geo.size.height/645)
            VStack(alignment:.leading,spacing:15) {
                Text("FIELD NOTES      /      NATURAL HISTORY").font(.system(size:9,weight:.semibold)).tracking(2)
                Divider()
                Text("Foraging along the shore").font(.system(size:28,weight:.bold,design:.serif))
                Text("Observations on the shape and use of a finch’s bill")
                    .font(.system(size:15,design:.serif)).italic()
                Divider()
                HStack(alignment:.top,spacing:18) {
                    ForEach(0..<2,id:\.self) { column in
                        VStack(alignment:.leading,spacing:12) {
                            Text(column == 0 ? "1    Habitat" : "2    Next steps").bold()
                            Text(paragraphs[column*2])
                            if column == 1 { FinchPlate().frame(height:119) }
                            Text(paragraphs[column*2+1])
                        }.frame(width:208,alignment:.leading)
                    }
                }
                .font(.system(size:12,design:.serif)).lineSpacing(2)
                Spacer()
                Divider()
                Text("Coastal survey        •        Notebook 01").font(.system(size:10))
            }
            .padding(30).foregroundStyle(.black)
            .frame(width:500,height:645,alignment:.topLeading)
            .scaleEffect(zoom,anchor:.topLeading)
        }.background(.white).aspectRatio(500/645,contentMode:.fit)
    }
}
