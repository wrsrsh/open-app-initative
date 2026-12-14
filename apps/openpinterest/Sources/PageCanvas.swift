import SwiftUI

struct PageCanvas: View {
    let desk: DiscoveryDesk
    let page: ScrapbookPage
    var selected: UUID?
    var select: ((UUID?) -> Void)?
    var replace: ((Cutout) -> Void)?
    var rendered: [String:UIImage] = [:]

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment:.topLeading) {
                Color(pin:page.background).contentShape(Rectangle()).onTapGesture { select?(nil) }
                ForEach(page.pieces) { piece in
                    ScrapView(desk:desk,piece:piece,size:geo.size,selected:piece.id == selected,
                              select:select,replace:replace,rendered:rendered)
                        .allowsHitTesting(touchable(piece))
                }
            }
            .frame(width:geo.size.width,height:geo.size.height)
            .coordinateSpace(name:"collage-paper")
            .clipped()
        }
    }

    private func touchable(_ piece: Cutout) -> Bool {
        guard select != nil else { return false }
        if case .line = piece.content { return piece.id == selected }
        return true
    }
}

private struct ScrapView: View {
    let desk: DiscoveryDesk
    let piece: Cutout
    let size: CGSize
    let selected: Bool
    var select: ((UUID?) -> Void)?
    var replace: ((Cutout) -> Void)?
    let rendered: [String:UIImage]
    @GestureState private var translation: CGSize = .zero
    @GestureState private var enlargement: CGFloat = 1
    @GestureState private var tilt: Angle = .zero
    private var width: CGFloat { piece.width*size.width }
    private var sizeRatio: CGFloat { size.width/320 }

    var body: some View {
        item
            .overlay {
                if selected {
                    Rectangle().stroke(Color(pin:0x0F8BFA),style:StrokeStyle(lineWidth:1.7,dash:[5,3]))
                        .padding(-4)
                }
            }
            .contentShape(Rectangle())
            .rotationEffect(.degrees(piece.angle)+tilt)
            .scaleEffect(enlargement)
            .position(x:size.width*piece.x+translation.width,y:size.height*piece.y+translation.height)
            .onTapGesture { select?(piece.id) }
            .gesture(drag)
            .simultaneousGesture(magnify)
            .simultaneousGesture(rotation)
            .accessibilityElement(children:.ignore)
            .accessibilityLabel(description)
            .accessibilityAddTraits(selected ? .isSelected : [])
            .accessibilityIdentifier("cutout-"+description)
    }

    private var description: String {
        switch piece.content {
        case .photo(let id): return desk.pin(id)?.title ?? "Photo"
        case .words(let value): return value
        case .line: return "Drawing"
        }
    }

    @ViewBuilder private var item: some View {
        switch piece.content {
        case .photo(let id):
            if let pin = desk.pin(id) {
                let aspect = piece.shape == .circle ? 1.0 : pin.aspect
                Group {
                    if let image = rendered[id] { Image(uiImage:image).resizable().scaledToFill() }
                    else { PinPicture(desk:desk,pin:pin,full:width>420) }
                }
                .frame(width:width,height:width/aspect)
                .clipShape(PaperMask(cut:piece.shape))
            }
        case .words(let words):
            Text(words)
                .font(.system(size:max(6,width*0.164),weight:.black,design:.default))
                .tracking(-0.64*sizeRatio)
                .multilineTextAlignment(.center).foregroundStyle(Color(pin:piece.color))
                .lineLimit(5).minimumScaleFactor(0.31).frame(width:width)
        case .line(let points):
            Path { path in
                let ratio = size.height/size.width
                for (i,point) in points.enumerated() {
                    let p = CGPoint(x:point.x*width,y:point.y*width*ratio)
                    if i == 0 { path.move(to:p) } else { path.addLine(to:p) }
                }
            }
            .stroke(Color(pin:piece.color),style:StrokeStyle(lineWidth:max(1,width*0.014),lineCap:.round,lineJoin:.round))
            .frame(width:width,height:width*size.height/size.width)
        }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance:3,coordinateSpace:.named("collage-paper"))
            .updating($translation) { value,offset,_ in offset = value.translation }
            .onEnded { value in
                var updated = piece
                updated.adjust(x:piece.x+value.translation.width/size.width,
                               y:piece.y+value.translation.height/size.height,
                               width:piece.width,angle:piece.angle)
                replace?(updated)
                select?(piece.id)
            }
    }
    private var magnify: some Gesture {
        MagnifyGesture()
            .updating($enlargement) { value,scale,_ in scale = value.magnification }
            .onEnded { value in
                var updated = piece
                updated.adjust(x:piece.x,y:piece.y,width:piece.width*value.magnification,angle:piece.angle)
                replace?(updated)
                select?(piece.id)
            }
    }
    private var rotation: some Gesture {
        RotateGesture()
            .updating($tilt) { value,angle,_ in angle = value.rotation }
            .onEnded { value in
                var updated = piece
                updated.adjust(x:piece.x,y:piece.y,width:piece.width,angle:piece.angle+value.rotation.degrees)
                replace?(updated)
                select?(piece.id)
            }
    }
}

private struct PaperMask: Shape {
    let cut: ImageShape
    func path(in rect: CGRect) -> Path {
        switch cut {
        case .paper: return Path(rect)
        case .circle: return Path(ellipseIn:rect)
        case .round: return Path(roundedRect:rect,cornerRadius:min(rect.width,rect.height)*0.175)
        case .arch:
            let radius = min(rect.width/2,rect.height*0.52)
            var p = Path()
            p.move(to:CGPoint(x:0,y:rect.height))
            p.addLine(to:CGPoint(x:0,y:radius))
            p.addCurve(to:CGPoint(x:rect.midX,y:0),control1:CGPoint(x:0,y:radius*0.44),
                       control2:CGPoint(x:rect.width*0.22,y:0))
            p.addCurve(to:CGPoint(x:rect.maxX,y:radius),control1:CGPoint(x:rect.width*0.78,y:0),
                       control2:CGPoint(x:rect.maxX,y:radius*0.44))
            p.addLine(to:CGPoint(x:rect.maxX,y:rect.height))
            p.closeSubpath()
            return p
        case .torn:
            var p = Path()
            p.move(to:.zero)
            for i in 1...50 {
                let t = CGFloat(i)/50
                let r = CGFloat((i*379)%17)/480
                p.addLine(to:CGPoint(x:t*rect.width,y:r*rect.height))
            }
            p.addLine(to:CGPoint(x:rect.width,y:rect.height))
            for i in 0...50 {
                let t = CGFloat(i)/50
                let r = CGFloat((i*137)%19)/480
                p.addLine(to:CGPoint(x:(1-t)*rect.width,y:(1-r)*rect.height))
            }
            p.closeSubpath()
            return p
        }
    }
}

struct DrawingInput: View {
    let color: Int
    let finish: ([PaperPoint])->Void
    @State private var points: [PaperPoint] = []
    var body: some View {
        GeometryReader { geo in
            Color.clear
                .contentShape(Rectangle())
                .overlay {
                    Path { path in
                        for (n,point) in points.enumerated() {
                            let p = CGPoint(x:point.x*geo.size.width,y:point.y*geo.size.height)
                            if n == 0 { path.move(to:p) } else { path.addLine(to:p) }
                        }
                    }.stroke(Color(pin:color),style:StrokeStyle(lineWidth:geo.size.width*0.014,lineCap:.round,lineJoin:.round))
                }
                .gesture(DragGesture(minimumDistance:0).onChanged { value in
                    guard points.count < 5000 else { return }
                    let x = min(1,max(0,value.location.x/geo.size.width))
                    let y = min(1,max(0,value.location.y/geo.size.height))
                    points.append(PaperPoint(x:x,y:y))
                }.onEnded { _ in
                    if points.count > 1 { finish(points) }
                    points.removeAll()
                })
        }
    }
}
