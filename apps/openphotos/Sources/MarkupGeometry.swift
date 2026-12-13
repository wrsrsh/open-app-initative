import SwiftUI

extension AnnotationMark {
    func bounds(_ size:CGSize)->CGRect {
        guard let anchor=points.last?.pixel(in:size) else {return .zero}
        if let picture,let bitmap=UIImage(data:picture) {
            let scale=size.width*0.22*(thickness/4)/max(1,max(bitmap.size.width,bitmap.size.height))
            let w=bitmap.size.width*scale,h=bitmap.size.height*scale
            return CGRect(x:anchor.x-w/2,y:anchor.y-h/2,width:w,height:h)
        }
        if kind == .text || kind == .sticker {
            let font=UIFont.systemFont(ofSize:textSize(size),weight:.semibold)
            let dimensions=(text as NSString).size(withAttributes:[.font:font])
            return CGRect(x:anchor.x-dimensions.width/2,y:anchor.y-dimensions.height/2,width:dimensions.width,height:dimensions.height)
        }
        return path(size).boundingRect
    }
    func contains(_ point:CGPoint,in size:CGSize)->Bool {
        if [.pen,.marker,.signature,.arrow].contains(kind) {
            let hit=path(size).cgPath.copy(strokingWithWidth:max(22,lineWidth(size)),lineCap:.round,lineJoin:.round,miterLimit:2)
            return hit.contains(point)
        }
        return bounds(size).insetBy(dx:-9,dy:-9).contains(point)
    }
    func moving(by translation:CGSize,in size:CGSize)->Self {
        let rect=bounds(size)
        let dx=min(max(translation.width,-rect.minX),max(0,size.width-rect.maxX))
        let dy=min(max(translation.height,-rect.minY),max(0,size.height-rect.maxY))
        var changed=self
        changed.points=points.map { q in
            let p=q.pixel(in:size)
            return Point(CGPoint(x:p.x+dx,y:p.y+dy),in:size)
        }
        return changed
    }
    func resized(by factor:Double,in size:CGSize) -> Self {
        var changed=self
        if kind == .text || kind == .sticker {
            changed.thickness=max(kind == .text ? 3:1,min(18,thickness*factor))
        } else {
            let box=bounds(size)
            let center=CGPoint(x:box.midX,y:box.midY)
            let multiplier=max(0.08,min(factor,
                2*min(center.x,size.width-center.x)/max(box.width,1),
                2*min(center.y,size.height-center.y)/max(box.height,1)))
            changed.points=points.map { value in
                let point=value.pixel(in:size)
                return Point(CGPoint(x:center.x+(point.x-center.x)*multiplier,y:center.y+(point.y-center.y)*multiplier),in:size)
            }
        }
        return changed
    }
    func draw(in context:inout GraphicsContext,on base:UIImage?,size:CGSize) {
        if let picture,let image=UIImage(data:picture) {
            context.draw(Image(uiImage:image),in:bounds(size))
        } else if kind == .text || kind == .sticker,let last=points.last {
            let label=Text(text).font(.system(size:textSize(size),weight:.semibold)).foregroundColor(color)
            context.draw(label,at:last.pixel(in:size))
        } else {
            let shape=path(size)
            if kind == .loupe,let base {
                var glass=context
                glass.clip(to:shape)
                glass.draw(Image(uiImage:base),in:magnifiedImageRect(size))
            }
            if solid == true {context.fill(shape,with:.color(color))}
            context.stroke(shape,with:.color(color),style:StrokeStyle(lineWidth:lineWidth(size),lineCap:.round,lineJoin:.round))
        }
    }
}

struct SignatureDraft:View {
    @Environment(\.dismiss) private var dismiss
    @State private var strokes=[[CGPoint]]()
    @State private var active=[CGPoint]()
    let commit:([[CGPoint]])->Void
    var body:some View {
        NavigationStack {
            VStack(spacing:16) {
                Spacer(minLength:0)
                Canvas { context,size in
                    var guide=Path()
                    guide.move(to:CGPoint(x:8,y:size.height*0.72))
                    guide.addLine(to:CGPoint(x:size.width-8,y:size.height*0.72))
                    context.stroke(guide,with:.color(.secondary),style:StrokeStyle(lineWidth:0.6,dash:[5,3]))
                    for stroke in strokes+[active] where !stroke.isEmpty {
                        var path=Path()
                        path.move(to:stroke[0])
                        for point in stroke.dropFirst() {path.addLine(to:point)}
                        context.stroke(path,with:.color(.primary),style:StrokeStyle(lineWidth:2.25,lineCap:.round,lineJoin:.round))
                    }
                }.background(Color(uiColor:.secondarySystemGroupedBackground),in:.rect(cornerRadius:19))
                    .clipShape(.rect(cornerRadius:19)).frame(maxHeight:260)
                    .contentShape(.rect).accessibilityElement().accessibilityLabel("Draw a signature").accessibilityIdentifier("signature.pad")
                    .gesture(DragGesture(minimumDistance:0).onChanged{value in
                        if active.isEmpty {active.append(value.startLocation)}
                        active.append(value.location)
                    }.onEnded{_ in
                        if active.count>1 {strokes.append(active)}
                        active.removeAll(keepingCapacity:true)
                    })
                HStack {
                    Button("Undo",systemImage:"arrow.uturn.backward") {_=strokes.popLast()}
                        .labelStyle(.iconOnly).disabled(strokes.isEmpty)
                    Spacer()
                    Text("Sign using your finger").font(.subheadline).foregroundStyle(.secondary)
                    Spacer()
                    Button("Clear") {strokes.removeAll()}.disabled(strokes.isEmpty)
                }.padding(.horizontal,8)
                Text("This signature is saved only in the edit you apply.").font(.footnote).foregroundStyle(.secondary)
                Spacer(minLength:0)
            }
            .padding().background(Color(uiColor:.systemGroupedBackground))
            .navigationTitle("Add Signature").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction){Button(role:.cancel){dismiss()}}
                ToolbarItem(placement:.confirmationAction) {
                    Button(role:.confirm) {commit(strokes);dismiss()}
                        .disabled(strokes.isEmpty).accessibilityIdentifier("signature.done")
                }
            }
        }
    }
}
