import SwiftUI

extension Color {
    init(rose hex: Int) {
        self.init(.sRGB, red:Double((hex>>16)&255)/255, green:Double((hex>>8)&255)/255, blue:Double(hex&255)/255)
    }
    static let rose = Color(rose:0xff5478)
    static let raspberry = Color(rose:0xd93861)
    static let lagoon = Color(rose:0x00a9a7)
    static let journalBlue = Color(rose:0x36b5ed)
    static let lavender = Color(rose:0x9a77ee)
    static let night = Color(rose:0x302052)
    static let paper = Color(uiColor:UIColor { trait in
        trait.userInterfaceStyle == .dark ? UIColor(white:0.133,alpha:1) : .white
    })
    static let cloud = Color(uiColor:UIColor { trait in
        trait.userInterfaceStyle == .dark ? UIColor(white:0.078,alpha:1) : UIColor(white:0.945,alpha:1)
    })
    static let raisedPaper = Color(uiColor:UIColor { trait in
        trait.userInterfaceStyle == .dark ? UIColor(white:0.14,alpha:1) : .white
    })
    static let quiet = Color.primary.opacity(0.055)
}

struct PetalMark: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        func pt(_ a: CGFloat,_ b: CGFloat) -> CGPoint {
            CGPoint(x:rect.minX+w*a, y:rect.minY+h*b)
        }
        var p = Path()
        p.move(to:pt(0.46,0))
        p.addCurve(to:pt(0.86,0.64),control1:pt(0.71,0.2),control2:pt(0.88,0.42))
        p.addCurve(to:pt(0.2,0.89),control1:pt(0.84,0.99),control2:pt(0.5,1.11))
        p.addCurve(to:pt(0.35,0.37),control1:pt(0.02,0.75),control2:pt(0.12,0.48))
        p.addQuadCurve(to:pt(0.46,0),control:pt(0.53,0.25))
        p.closeSubpath()
        p.move(to:pt(0.39,0.79))
        p.addQuadCurve(to:pt(0.60,0.30),control:pt(0.25,0.64))
        p.addCurve(to:pt(0.39,0.79),control1:pt(0.89,0.62),control2:pt(0.59,0.95))
        p.closeSubpath()
        return p
    }
}

struct FloWordmark: View {
    var large = false
    var body: some View {
        HStack(spacing: large ? 5 : 1) {
            Text("Flo").font(.system(size:large ? 52 : 22,weight:.heavy,design:.serif)).italic()
            PetalMark().fill(style: FillStyle(eoFill:true)).frame(width: large ? 52:22,height:large ? 52:22)
                .rotationEffect(.degrees(22))
        }
        .foregroundStyle(Color.rose)
        .accessibilityElement(children:.ignore).accessibilityLabel("OpenFlo")
    }
}

struct Bloom: View {
    var shade: Color = .rose
    var petals = 6
    var body: some View {
        GeometryReader { proxy in
            let size = min(proxy.size.width, proxy.size.height)
            ZStack {
                ForEach(0..<petals,id:\.self) { i in
                    Capsule().fill(shade.opacity(i.isMultiple(of:2) ? 0.96 : 0.82))
                        .frame(width:size * 0.24,height:size * 0.45)
                        .offset(y:-size * 0.265)
                        .rotationEffect(.degrees(360*Double(i)/Double(petals)))
                }
                Circle().fill(Color(rose:0x351e31)).frame(width:size*0.21)
            }.frame(width:size,height:size)
        }.aspectRatio(1,contentMode:.fit).accessibilityHidden(true)
    }
}
struct Garden: View {
    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Color(rose:0xf7f6f4)
                ForEach(0..<13,id:\.self) { i in
                    let x:[Double] = [0.04,0.12,0.54,0.90,1.01,0.08,0.77,0.14,0.48,0.92,0.79,0.39,0.13]
                    let y:[Double] = [0.08,0.12,0.21,0.10,0.32,0.44,0.79,0.92,0.87,0.92,0.95,0.83,0.78]
                    Bloom(shade:[Color.rose, Color(rose:0xffc491), Color(rose:0xe6d6d1)][i%3],petals:i%2==0 ? 5:6)
                        .frame(width:i%3==0 ? 53:31)
                        .rotationEffect(.degrees(41*Double(i)))
                        .position(x:proxy.size.width*x[i], y:proxy.size.height*y[i])
                }
            }.clipped()
        }.ignoresSafeArea().accessibilityHidden(true)
    }
}

struct Wave: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to:.zero)
        p.addLine(to:CGPoint(x:rect.maxX,y:0))
        p.addLine(to:CGPoint(x:rect.maxX,y:rect.maxY*0.97))
        p.addCurve(to:CGPoint(x:0,y:rect.maxY*0.82),
                   control1:CGPoint(x:rect.width*0.53,y:rect.maxY*1.11),
                   control2:CGPoint(x:rect.width*0.13,y:rect.maxY*0.78))
        p.closeSubpath()
        return p
    }
}

struct ChargeGraphic: View {
    var value: Int
    var size: CGFloat = 105
    var night = false
    var body: some View {
        let fill: Color = value < 30 ? .rose : value < 60 ? Color(rose:0xffc451) : Color(rose:0xb8de4d)
        ZStack {
            Ellipse().fill(.black.opacity(0.09)).frame(width:size*0.93, height:size*0.09).offset(y:size*0.62)
            RoundedRectangle(cornerRadius:size*0.045).fill(Color(rose:0xd9dfe3).gradient)
                .frame(width:size*0.34,height:size*0.15).offset(y:-size*0.50)
            RoundedRectangle(cornerRadius:size*0.12)
                .fill(LinearGradient(colors:[.white,Color(rose:0xe2e6e8)],startPoint:.topLeading,endPoint:.bottomTrailing))
                .overlay(alignment:.bottom) {
                    Rectangle().fill(fill.gradient).frame(height:size*CGFloat(max(0,min(100,value)))/100)
                }
                .overlay {
                    VStack(spacing:1) {
                        Image(systemName:night ? "moon.stars.fill" : "bolt.heart.fill")
                            .font(.system(size:size*0.29,weight:.bold))
                        Text("\(value)%").font(.system(size:size*0.195,weight:.black,design:.rounded))
                    }.foregroundStyle(Color(rose:0x3a3040))
                }
                .frame(width:size*0.72,height:size)
                .clipShape(.rect(cornerRadius:size*0.12))
                .overlay(RoundedRectangle(cornerRadius:size*0.12).stroke(.white.opacity(0.85),lineWidth:3))
                .shadow(color:.black.opacity(0.11),radius:7,y:5)
        }
        .frame(width:size*1.23,height:size*1.42)
        .accessibilityElement(children:.ignore).accessibilityLabel("Energy \(value) percent")
    }
}

struct SoftIcon: View {
    let symbol: String
    var color: Color = .rose
    var size: CGFloat = 44
    var solid = false
    var body: some View {
        Image(systemName:symbol)
            .font(.system(size:size*0.42,weight:.semibold))
            .foregroundStyle(solid ? Color.white:color)
            .frame(width:size,height:size)
            .background(solid ? color : color.opacity(0.13),in:Circle())
            .accessibilityHidden(true)
    }
}
struct Avatar: View {
    @EnvironmentObject var journal: Journal
    var size: CGFloat = 32
    var body: some View {
        let index = min(max(journal.prefs.avatar,0),PrivateAvatar.faces.count-1)
        let swatch = min(max(journal.prefs.backdrop ?? 0,0),PrivateAvatar.colors.count-1)
        ZStack {
            Circle().fill(PrivateAvatar.colors[swatch])
            if let image = journal.profileImage {
                Image(uiImage:image).resizable().scaledToFill().frame(width:size,height:size).clipShape(.circle)
            } else {
                Text(PrivateAvatar.faces[index]).font(.system(size:size*0.69))
            }
        }
        .frame(width:size,height:size)
        .accessibilityLabel("Profile")
    }
}

struct FloAction: View {
    let title: String
    var id: String = ""
    var color: Color = .rose
    var enabled: Bool = true
    var compact = false
    let action: () -> Void
    init(_ title: String, id: String = "", color: Color = .rose, enabled: Bool = true,
         compact: Bool = false, action: @escaping () -> Void) {
        self.title=title; self.id=id; self.color=color; self.enabled=enabled; self.compact=compact; self.action=action
    }
    var body: some View {
        Button(action:action) {
            Text(title).font(.system(size: compact ? 16:17, weight:.semibold))
                .lineLimit(2).minimumScaleFactor(0.75)
                .padding(.horizontal, compact ? 25:14)
                .frame(maxWidth:compact ? nil : .infinity,minHeight:compact ? 43:48)
                .foregroundStyle(.white).background(color.opacity(enabled ? 1 : 0.32),in:Capsule())
        }.buttonStyle(.plain).disabled(!enabled).accessibilityIdentifier(id.isEmpty ? title:id)
    }
}

struct CircleButton: View {
    var symbol: String
    var label: String
    var id: String
    var action: () -> Void
    init(_ symbol: String, _ label: String, id: String = "", action: @escaping () -> Void) {
        self.symbol=symbol;self.label=label;self.id=id;self.action=action
    }
    var body: some View {
        Button(action:action) {
            Image(systemName:symbol).font(.system(size:20,weight:.medium))
                .frame(width:42,height:42).contentShape(.circle)
        }.buttonStyle(.plain).accessibilityLabel(label).accessibilityIdentifier(id.isEmpty ? label:id)
    }
}
struct CloseFlo: View {
    @Environment(\.dismiss) var dismiss
    var id: String = "flo-close"
    var body: some View {
        CircleButton("xmark","Close",id:id){ dismiss() }
    }
}

struct JournalCard<Content:View>: View {
    var color: Color = .raisedPaper
    var inset: CGFloat = 16
    var alignment: HorizontalAlignment = .leading
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(alignment:alignment,spacing:14) { content() }
            .frame(maxWidth:.infinity,alignment:alignment == .leading ? .leading : .center)
            .padding(inset).background(color,in:.rect(cornerRadius:15,style:.continuous))
    }
}
struct MoreRow: View {
    var title: String
    var value = ""
    var icon: String?
    var color: Color = .rose
    var body: some View {
        HStack(spacing:10) {
            if let icon { SoftIcon(symbol:icon,color:color,size:32,solid:true) }
            Text(title).font(.system(size:16,weight:.medium)).foregroundStyle(.primary)
            Spacer(minLength:6)
            if !value.isEmpty { Text(value).font(.subheadline).foregroundStyle(.secondary).lineLimit(2).multilineTextAlignment(.trailing) }
            Image(systemName:"chevron.right").font(.system(size:13,weight:.semibold)).foregroundStyle(.tertiary)
        }.frame(minHeight:32).contentShape(.rect)
    }
}
struct InlineSearch: View {
    @Binding var query: String
    var prompt = "Search"
    var id = "flo-search"
    var body: some View {
        HStack(spacing:6) {
            Image(systemName:"magnifyingglass").foregroundStyle(.secondary)
            TextField(prompt,text:$query).autocorrectionDisabled().textInputAutocapitalization(.never)
                .submitLabel(.search).accessibilityIdentifier(id)
            if !query.isEmpty {
                Button {query=""} label:{Image(systemName:"xmark.circle.fill").foregroundStyle(.secondary)}.accessibilityLabel("Clear")
            }
        }.font(.system(size:16)).padding(.horizontal,10).padding(.vertical,8).background(Color.quiet,in:Capsule())
    }
}

struct ChipLayout: Layout {
    var gap: CGFloat = 7
    private func positions(_ limit: CGFloat, _ views: Subviews) -> ([CGPoint],CGSize) {
        var points = [CGPoint]()
        var x: CGFloat = 0, y: CGFloat = 0, line: CGFloat = 0, used: CGFloat = 0
        for view in views {
            let size = view.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > limit {
                y += line + gap
                x = 0
                line = 0
            }
            points.append(CGPoint(x:x,y:y))
            x += size.width + gap
            used = max(used,x-gap)
            line = max(line,size.height)
        }
        return (points,CGSize(width:limit.isFinite ? limit:used,height:y+line))
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        positions(proposal.width ?? .infinity,subviews).1
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let origins = positions(bounds.width,subviews).0
        for (point,view) in zip(origins,subviews) {
            view.place(at:CGPoint(x:bounds.minX+point.x,y:bounds.minY+point.y),proposal:.unspecified)
        }
    }
}

struct FlowHeader: View {
    var title: String
    var trailing = ""
    var right: (() -> Void)?
    var body: some View {
        HStack {
            CloseFlo()
            Spacer()
            if !trailing.isEmpty, let right {
                Button(trailing,action:right).fontWeight(.semibold).padding(.trailing,14)
            }
        }
        .overlay { Text(title).font(.headline).lineLimit(1).frame(maxWidth:210) }
        .frame(height:52)
    }
}

extension View {
    func floHeading(_ size: CGFloat = 23) -> some View {
        font(.system(size:size,weight:.bold,design:.rounded)).tracking(-0.35)
    }
    func selectedTrait(_ active: Bool) -> some View {
        accessibilityAddTraits(active ? [.isSelected] : [])
    }
    func floWidth() -> some View {
        frame(maxWidth:580).frame(maxWidth:.infinity)
    }
}
