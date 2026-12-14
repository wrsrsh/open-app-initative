import SwiftUI

private struct BoardPinch {
    let factor: CGFloat
    let anchor: CGPoint
}

private extension CGRect {
    var centerPoint: CGPoint { CGPoint(x:midX,y:midY) }
}

struct BoardDesk: View {
    @Bindable var library: MuseLibrary
    @State private var stable: BoardPosition?
    @GestureState private var pinch: BoardPinch?
    @GestureState private var panning: CGSize = .zero
    @State private var stroke: BoardInk?
    @State private var erased: Set<UUID> = []
    @State private var hideChrome = false
    private var dark: Bool { library.workspace.dark }
    private var drawing: Bool { [.pen,.highlight,.erase].contains(library.tool) }

    var body: some View {
        VStack(spacing:0) {
            // A zoomed card can extend several screens above the desk.
            // Leave the toolbar above both its pixels and its touch targets.
            if !hideChrome { header.zIndex(1) }
            GeometryReader { geo in
                let size = geo.size
                let viewport = window(size:size)
                ZStack {
                    content(viewport)
                    if !hideChrome {
                        bottomBar
                        if library.tool == .connection {
                            Text(library.anchor == nil ? "Tap the first card" : "Tap a second card to connect")
                                .font(.footnote.bold()).padding(11).glassEffect()
                                .frame(maxHeight:.infinity,alignment:.top).padding(.top,9)
                                .allowsHitTesting(false)
                        }
                    }
                }
                .background(Color.museCanvas(dark))
                .onAppear { restore(size) }
                .onChange(of:size) { _,next in restore(next) }
                .onChange(of:library.fitRequest) { _,_ in restore(size) }
                .onChange(of: library.focus, initial: true) { _, id in
                    guard let spot = library.board.placements.first(where:{ $0.id == id }) else { return }
                    library.focus = nil
                    let frame = spot.frame
                    let scale = min(1.2, (size.width - 64) / max(1, frame.width),
                                    (size.height - 148) / max(1, frame.height))
                    withAnimation(.snappy) {
                        commit(BoardPosition(center: frame.centerPoint, scale: max(0.08, scale)))
                    }
                }
            }
        }
        .background(Color.museCanvas(dark).ignoresSafeArea())
        .statusBarHidden(hideChrome)
    }

    private func baseWindow(_ size: CGSize) -> BoardCamera {
        BoardCamera.restore(stable ?? library.board.position, bounds: library.board.bounds, size: size)
    }

    private func window(size: CGSize) -> BoardCamera {
        var camera = baseWindow(size)
        if let pinch { camera = camera.zoomed(pinch.factor, at: pinch.anchor) }
        return camera.panned(panning)
    }

    private func restore(_ size: CGSize) {
        let camera = BoardCamera.restore(library.board.position, bounds: library.board.bounds, size: size)
        stable = camera.saved
        library.lastCenter = camera.center
    }

    private func commit(_ position: BoardPosition) {
        guard position.valid else { return }
        stable = position
        library.remember(position)
    }

    private func zoomBy(_ factor: CGFloat) {
        guard var view = stable else { return }
        view.scale = min(4, max(min(0.08, view.scale), view.scale * factor))
        withAnimation(.snappy) { commit(view) }
    }

    private func content(_ viewport: BoardCamera) -> some View {
        let board = library.board
        return ZStack(alignment:.topLeading) {
            Color.clear.contentShape(Rectangle())
                .gesture(pan(viewport))
                .onTapGesture(count:2) { library.sheet = .text(nil) }
                .onTapGesture {
                    if library.selected != nil { library.selected = nil }
                    else { hideChrome.toggle() }
                }
            if library.workspace.drawGrid { grid(viewport).allowsHitTesting(false) }
            BoardPaths(board:board,view:viewport,showInk:false).allowsHitTesting(false)
            ForEach(board.placements) { spot in
                if let item = library.workspace.cards[spot.card] {
                    BoardSpot(library:library,spot:spot,item:item,viewport:viewport)
                }
            }
            BoardPaths(board:board,view:viewport,showInk:true,current:stroke,erased:erased).allowsHitTesting(false)
            if drawing {
                Color.clear.contentShape(Rectangle()).gesture(annotate(viewport))
                    .accessibilityElement().accessibilityLabel("Draw on board").accessibilityIdentifier("board-ink")
            }
        }
        .frame(width:viewport.size.width,height:viewport.size.height)
        .clipped()
        // SwiftUI clipping alone doesn't constrain descendant hit testing.
        // Reject taps on the header before a clipped card can open its reader.
        .contentShape(Rectangle())
        .coordinateSpace(name:"MuseDesk")
        .simultaneousGesture(
            MagnifyGesture().updating($pinch) { value, state, _ in
                state = BoardPinch(factor: value.magnification,
                                   anchor: CGPoint(x: value.startAnchor.x, y: value.startAnchor.y))
            }.onEnded { value in
                if value.magnification < 0.53 && library.path.count > 1 { library.back() }
                else {
                    let anchor = CGPoint(x: value.startAnchor.x, y: value.startAnchor.y)
                    let camera = baseWindow(viewport.size).zoomed(value.magnification, at: anchor)
                    commit(camera.saved)
                }
            }
        )
    }

    private func pan(_ viewport: BoardCamera) -> some Gesture {
        DragGesture(minimumDistance: 7).updating($panning) { value, state, _ in
            if pinch == nil { state = value.translation }
        }.onEnded { drag in
            guard pinch == nil else { return }
            commit(baseWindow(viewport.size).panned(drag.translation).saved)
        }
    }

    private func annotate(_ viewport: BoardCamera) -> some Gesture {
        DragGesture(minimumDistance:0).onChanged { value in
            let point = viewport.world(value.location)
            if library.tool == .erase {
                for mark in library.board.ink where mark.near(point,radius:15/viewport.scale) { erased.insert(mark.id) }
            } else {
                let highlighter = library.tool == .highlight
                if stroke == nil {
                    stroke = BoardInk(color:highlighter ? "lemon" : library.inkColor,
                                      width:highlighter ? 20 : library.penWidth,points:[],highlight:highlighter)
                }
                stroke?.points.append(point)
            }
        }.onEnded { _ in
            if let stroke { library.editBoard { $0.ink.append(stroke) } }
            if !erased.isEmpty { library.editBoard { $0.ink.removeAll { erased.contains($0.id) } } }
            erased.removeAll()
            stroke = nil
        }
    }

    private func grid(_ viewport: BoardCamera) -> some View {
        Canvas { context,size in
            let space = viewport.gridStep * viewport.scale
            let origin = viewport.project(.zero)
            var path = Path()
            for x in stride(from:origin.x.truncatingRemainder(dividingBy:space),to:size.width,by:space) {
                for y in stride(from:origin.y.truncatingRemainder(dividingBy:space),to:size.height,by:space) {
                    path.addEllipse(in:CGRect(x:x,y:y,width:1.8,height:1.8))
                }
            }
            context.fill(path,with:.color(.secondary.opacity(0.42)))
        }
    }

    private var trail: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) {
                ForEach(Array(library.path.enumerated()), id: \.element) { index, id in
                    if index > 0 {
                        Image(systemName: "chevron.forward").font(.caption2).foregroundStyle(.secondary)
                    }
                    crumb(id, index: index)
                }
            }
            .fixedSize(horizontal: true, vertical: false)
            HStack(spacing: 4) {
                if library.path.count > 1 {
                    Menu {
                        ForEach(Array(library.path.dropLast().enumerated().reversed()), id: \.element) { index, id in
                            Button(library.workspace.cards[id]?.title ?? "Board") { library.crumb(index) }
                        }
                    } label: {
                        Image(systemName: "square.stack").frame(width: 30, height: 42)
                    }
                    .accessibilityLabel("Parent boards").accessibilityIdentifier("board-parents")
                }
                crumb(library.boardID, index: library.path.count - 1)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 42, alignment: .leading)
    }

    private func crumb(_ id: UUID, index: Int) -> some View {
        let title = library.workspace.cards[id]?.title ?? "Board"
        let active = id == library.boardID
        let count = library.workspace.boards[id]?.placements.count ?? 0
        return Button {
            if active { library.sheet = .title(id) }
            else { library.crumb(index) }
        } label: {
            Text(title).font(.subheadline.weight(.medium))
                .foregroundStyle(active ? Color.primary : Color.museAccent(dark))
                .lineLimit(1).truncationMode(.middle).minimumScaleFactor(0.84)
                .frame(minHeight: 42).contentShape(Rectangle())
        }
        .accessibilityValue(Text(verbatim: count == 1 ? "1 card" : "\(count) cards"))
        .accessibilityIdentifier("crumb-" + title)
    }

    private var header: some View {
        HStack(spacing:1) {
            control("sidebar.left","Workspace") { library.sheet = .shelf }
            control("magnifyingglass","Search") { library.sheet = .search }
            control("chevron.backward","Back") { library.back() }
            trail
            control("arrow.uturn.backward","Undo") { library.undo() }.disabled(!library.history.canUndo)
            control("arrow.uturn.forward","Redo") { library.redo() }.disabled(!library.history.canRedo)
            Menu {
                Button("Fit board",systemImage:"arrow.up.left.and.arrow.down.right") { library.fitBoard() }
                Button("Zoom In",systemImage:"plus.magnifyingglass") { zoomBy(1.25) }
                    .disabled((stable?.scale ?? 0) >= 4)
                Button("Zoom Out",systemImage:"minus.magnifyingglass") { zoomBy(0.8) }
                    .disabled((stable?.scale ?? 1) <= 0.08)
                Button("Duplicate board",systemImage:"plus.square.on.square") { library.copyCurrentBoard() }
                Button("Export",systemImage:"square.and.arrow.up") { library.sheet = .export }
                Button("Rename board",systemImage:"pencil") { library.sheet = .title(library.boardID) }
                Button("Outbox",systemImage:"tray") { library.page = .outbox }
                Button("Settings",systemImage:"gearshape") { library.sheet = .settings }
            } label: { Image(systemName:"ellipsis").frame(width:37,height:43) }
            .accessibilityLabel("Board options").accessibilityIdentifier("board-options")
        }
        .padding(.horizontal,6)
        .padding(.vertical,1)
        .background(.regularMaterial)
    }

    private func control(_ icon: String, _ label: String, selected: Bool = false,
                         perform: @escaping () -> Void) -> some View {
        Button(action:perform) {
            Image(systemName:icon).font(.system(size:17,weight:.medium))
                .frame(width:37,height:40)
                .background(selected ? Color.museAccent(dark).opacity(0.18) : .clear,in:Circle())
                .contentShape(Rectangle())
        }.accessibilityLabel(label).accessibilityIdentifier("board-"+label)
    }

    private var bottomBar: some View {
        VStack(spacing:7) {
            Spacer()
            if drawing {
                HStack(spacing:7) {
                    ForEach(["graphite","violet","forest","brick","blue"],id:\.self) { name in
                        Button { library.inkColor = name; library.tool = .pen } label: {
                            Circle().fill(Color.ink(name)).frame(width:22,height:22)
                                .overlay { if library.inkColor == name { Circle().stroke(.white,lineWidth:2).padding(3) } }
                        }.accessibilityLabel(name)
                    }
                    Slider(value:$library.penWidth,in:1...13).frame(width:95).accessibilityLabel("Pen width")
                    control("highlighter","Highlight",selected:library.tool == .highlight) { library.toggleTool(.highlight) }
                    control("eraser","Erase",selected:library.tool == .erase) { library.toggleTool(.erase) }
                }.padding(.horizontal,11).glassEffect()
            }
            HStack(spacing:0) {
                control("rectangle.3.group","New board") { library.sheet = .title(nil) }
                control("textformat","Text") { library.sheet = .text(nil) }
                control("tray.full","Inbox") { library.sheet = .inbox }
                control("photo","Photo") { library.wantsPhoto = true }
                control("doc","File") { library.wantsFile = true }
                control("plus.square","Capture") { library.sheet = .capture }
                control("point.topleft.down.to.point.bottomright.curvepath","Connect",selected:library.tool == .connection) {
                    library.toggleTool(.connection)
                }
                control("pencil.tip","Pen",selected:drawing) {
                    if drawing { library.tool = .pan } else { library.toggleTool(.pen) }
                }
            }.padding(.horizontal,8).padding(.vertical,4).glassEffect()
        }
        .padding(.bottom,10)
    }
}

private struct BoardSpot: View {
    let library: MuseLibrary
    let spot: Placement
    let item: MuseCard
    let viewport: BoardCamera
    @GestureState private var drag: CGSize = .zero
    @GestureState private var resize: CGSize = .zero
    @State private var confirmDelete = false
    var selected: Bool { library.selected == spot.id || library.anchor == spot.id }

    var body: some View {
        let k = viewport.scale
        let moved = viewport.moved(spot.frame, by: drag, snap: library.workspace.snap,
                                   grid: library.workspace.drawGrid)
        let frame = viewport.resized(moved, by: resize)
        let origin = viewport.project(frame.origin)
        let width = frame.width, height = frame.height
        let visualW = width*k, visualH = height*k
        return ZStack(alignment:.topLeading) {
            Button { library.openCard(item.id,spot:spot.id) } label: {
                MuseCardFace(library:library,card:item)
                    .frame(width:width,height:height)
                    .background(Color.museCard(library.workspace.dark,item.tone))
                    .clipShape(RoundedRectangle(cornerRadius:item.kind == .board ? 8 : 4))
                    .shadow(color:.black.opacity(0.077),radius:5,y:2)
                    .scaleEffect(k,anchor:.topLeading)
                    .frame(width:visualW,height:visualH,alignment:.topLeading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(item.title).accessibilityIdentifier("card-"+item.title)
            .overlay {
                if selected {
                    RoundedRectangle(cornerRadius: 4)
                        .stroke(Color.museAccent(library.workspace.dark), lineWidth: 2)
                        .allowsHitTesting(false)
                }
            }
            .highPriorityGesture(move)
            .contextMenu { commands }
            HStack(spacing:1) {
                if [.board,.pdf,.file,.fieldPaper].contains(item.kind) {
                    Text(item.title).font(.system(size:max(9,min(15,15*k)),weight:.semibold)).lineLimit(1)
                }
                Spacer(minLength:0)
                Menu { commands } label: {
                    Image(systemName:"ellipsis").font(.system(size:14,weight:.semibold))
                        .foregroundStyle(.secondary).frame(width:32,height:22).contentShape(Rectangle())
                }
                .accessibilityLabel("Options for "+item.title).accessibilityIdentifier("card-options-"+item.title)
            }
            .frame(width:visualW,height:22).offset(y:-22)
            if selected {
                Image(systemName:"arrow.down.right").font(.caption.weight(.bold))
                    .foregroundStyle(.white).frame(width:26,height:26)
                    .background(Color.museAccent(library.workspace.dark),in:Circle())
                    .frame(width: 42, height: 42).contentShape(Rectangle())
                    .gesture(handle)
                    .accessibilityElement()
                    .accessibilityLabel("Resize card")
                    .accessibilityIdentifier("resize-" + item.title)
                    .offset(x: visualW - 22, y: visualH - 22)
            }
        }
        .frame(width:visualW,height:visualH,alignment:.topLeading)
        .position(x:origin.x+visualW/2,y:origin.y+visualH/2)
        .confirmationDialog("Remove this card?",isPresented:$confirmDelete) {
            Button("Remove from board",role:.destructive) { library.remove(spot.id) }
            Button("Cancel",role:.cancel) {}
        } message: { Text("Other linked copies will stay on their boards.") }
    }

    @ViewBuilder private var commands: some View {
        Button("Open",systemImage:"arrow.up.right.square") { library.openCard(item.id,spot:spot.id) }
        Button("Resize",systemImage:"arrow.up.left.and.arrow.down.right") { library.selected = spot.id }
        Button("Link or move",systemImage:"link") { library.sheet = .transfer(spot.id) }
        Button("Add comment",systemImage:"text.bubble") { library.sheet = .comment(item.id) }
        Button("Send to Inbox",systemImage:"tray") { library.remove(spot.id,toInbox:true) }
        Button("Remove",systemImage:"trash",role:.destructive) { confirmDelete = true }
    }

    private var move: some Gesture {
        DragGesture(minimumDistance:8,coordinateSpace:.named("MuseDesk"))
            .updating($drag) { value,state,_ in state = value.translation }
            .onEnded { value in
                let frame = viewport.moved(spot.frame, by: value.translation, snap: library.workspace.snap,
                                           grid: library.workspace.drawGrid)
                library.editBoard { $0.adjust(spot.id,frame:frame) }
                library.selected = spot.id
            }
    }

    private var handle: some Gesture {
        DragGesture(minimumDistance:2,coordinateSpace:.named("MuseDesk"))
            .updating($resize) { value,state,_ in state = value.translation }
            .onEnded { value in
                let frame = viewport.resized(spot.frame, by: value.translation)
                library.editBoard { $0.adjust(spot.id,frame:frame) }
            }
    }
}

private struct BoardPaths: View {
    var board: MuseBoard
    var view: BoardCamera
    var showInk: Bool
    var current: BoardInk?
    var erased: Set<UUID> = []

    var body: some View {
        Canvas { context,_ in
            if showInk {
                for mark in board.ink + (current.map { [$0] } ?? []) where !erased.contains(mark.id) {
                    guard let initial = mark.points.first else { continue }
                    var path = Path()
                    path.move(to:view.project(initial))
                    if mark.points.count == 1 {
                        path.addLine(to:view.project(CGPoint(x:initial.x+0.1,y:initial.y+0.1)))
                    } else { for pt in mark.points.dropFirst() { path.addLine(to:view.project(pt)) } }
                    let width = max(0.65,mark.width*view.scale)
                    let color = Color.ink(mark.color).opacity(mark.highlight ? 0.29 : 0.96)
                    context.stroke(path,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
                }
            } else {
                for link in board.connections {
                    guard let a = board.placements.first(where: { $0.id == link.from }),
                          let b = board.placements.first(where: { $0.id == link.to }) else { continue }
                    let x = view.project(a.frame.centerPoint), y = view.project(b.frame.centerPoint)
                    let mid = CGPoint(x:(x.x+y.x)/2,y:(x.y+y.y)/2)
                    var path = Path()
                    path.move(to:x)
                    path.addCurve(to:y,control1:CGPoint(x:mid.x,y:x.y),control2:CGPoint(x:mid.x,y:y.y))
                    context.stroke(path,with:.color(.secondary),lineWidth:max(1.3,2.4*view.scale))
                    context.fill(Path(ellipseIn:CGRect(x:mid.x-3,y:mid.y-3,width:6,height:6)),with:.color(.secondary))
                }
            }
        }
    }
}

struct BoardSnapshot: View {
    let library: MuseLibrary
    let board: MuseBoard
    var miniature = false

    var body: some View {
        GeometryReader { geo in
            let bounds = board.bounds.insetBy(dx:-21,dy:-12)
            let k = min(geo.size.width/bounds.width,geo.size.height/bounds.height)
            let window = BoardCamera(size:geo.size,center:bounds.centerPoint,scale:k)
            ZStack(alignment:.topLeading) {
                BoardPaths(board:board,view:window,showInk:false)
                ForEach(board.placements) { spot in
                    if let card = library.workspace.cards[spot.card] {
                        MuseCardFace(library:library,card:card,miniature:miniature)
                            .frame(width:spot.frame.width,height:spot.frame.height)
                            .background(Color.museCard(library.workspace.dark,card.tone))
                            .clipShape(RoundedRectangle(cornerRadius:5))
                            .scaleEffect(k)
                            .position(window.project(spot.frame.centerPoint))
                    }
                }
                BoardPaths(board:board,view:window,showInk:true)
            }
        }
        .clipped()
        .allowsHitTesting(false)
    }
}
