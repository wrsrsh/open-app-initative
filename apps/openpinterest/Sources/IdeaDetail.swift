import SwiftUI

struct IdeaDetail: View {
    let desk: DiscoveryDesk
    let pin: PhotoIdea
    @State private var expanded = false
    @State private var fullCredit = false
    @State private var exporting = false
    private var liked:Bool { desk.archive.likes.contains(pin.id) }
    private var saved:Bool { desk.savedIDs.contains(pin.id) }
    private var following:Bool { desk.archive.followed.contains(pin.curator) }
    private var related:[PhotoIdea] { desk.shelf.related(to:pin) }

    var body: some View {
        GeometryReader { geo in
            let w = PhotoIdea.detailWidth(geo.size.width)
            ZStack(alignment:.topLeading) {
                ScrollView {
                    VStack(spacing:13) {
                        hero(width:w)
                        actions
                        VStack(alignment:.leading,spacing:13) {
                            Text(pin.title).font(.system(size:24,weight:.bold)).tracking(-0.55)
                                .accessibilityIdentifier("pin-title")
                            creatorRow
                            Button { expanded.toggle() } label: {
                                VStack(alignment:.leading,spacing:6) {
                                    Text(pin.caption).font(.body)
                                        .lineLimit(expanded ? nil : 2)
                                        .fixedSize(horizontal:false,vertical:true)
                                        .multilineTextAlignment(.leading)
                                    Text(expanded ? "See less" : "See more").font(.subheadline.weight(.bold))
                                }.frame(maxWidth:.infinity,alignment:.leading)
                            }.accessibilityIdentifier("expand-caption")
                            if let source = pin.sourceURL {
                                Link(destination:source) {
                                    Label("View source",systemImage:"arrow.up.right")
                                }
                                .buttonStyle(.lightPin)
                            }
                            DisclosureGroup(isExpanded:$fullCredit) {
                                CreditText(pin:pin).padding(.top,7)
                            } label: {
                                Text("Photo credit").font(.subheadline.weight(.medium))
                            }.accessibilityIdentifier("pin-credit")
                        }
                        .frame(maxWidth:.infinity,alignment:.leading)
                        .padding(.horizontal,14)
                        relatedSearches
                        Text("More like this").font(.headline).padding(.top,10)
                        IdeaGrid(desk:desk,items:related,prefix:"related")
                            .padding(.horizontal,8).padding(.bottom,20)
                    }.frame(width:w)
                }.scrollIndicators(.hidden).frame(maxWidth:.infinity)
                HStack {
                    Button {
                        if !desk.path.isEmpty { desk.path.removeLast() }
                    } label: {
                        Image(systemName:"chevron.backward").font(.system(size:18,weight:.bold))
                            .frame(width:41,height:41).background(.white.opacity(0.91),in:RoundedRectangle(cornerRadius:14))
                    }
                    .accessibilityLabel("Back")
                    .accessibilityIdentifier("detail-back")
                    Spacer()
                }
                .padding(13)
                .shadow(color:.black.opacity(0.12),radius:6)
            }
            .contentShape(Rectangle())
            .simultaneousGesture(DragGesture(minimumDistance:25).onEnded { gesture in
                if gesture.startLocation.x < 42 && gesture.translation.width > 80 &&
                    abs(gesture.translation.height) < gesture.translation.width*0.66 && !desk.path.isEmpty {
                    desk.path.removeLast()
                }
            })
        }
        .background(Color.white)
        .buttonStyle(.plain)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden,for:.navigationBar)
    }

    private func hero(width:CGFloat) -> some View {
        let size = pin.detailSize(in: width)
        return ZStack(alignment:.bottomTrailing) {
            Button { desk.cover = .viewer(pin.id) } label: {
                PinPicture(desk:desk,pin:pin,full:true)
                    .frame(width: size.width, height: size.height)
                    .clipShape(.rect(cornerRadius:27))
            }
            .accessibilityIdentifier("open-image")
            .accessibilityLabel("View \(pin.title) full screen")
            .overlay(alignment:.bottomLeading) { ProductStudyBadge(desk:desk,pin:pin) }
            Button { desk.path.append(.visual(pin.id)) } label: {
                Image(systemName:"viewfinder.circle")
                    .font(.system(size:26,weight:.semibold)).frame(width:49,height:49)
                    .background(.white.opacity(0.92),in:Circle())
            }
            .accessibilityLabel("Search by color").accessibilityIdentifier("pin-color")
            .padding(13)
        }.padding(.top,4)
    }

    private var actions: some View {
        HStack(spacing:15) {
            Button { desk.like(pin.id) } label: {
                Image(systemName:liked ? "heart.fill" : "heart")
                    .foregroundStyle(liked ? Color.pinRed : Color.pinText)
            }.accessibilityLabel(liked ? "Unlike" : "Like").accessibilityIdentifier("detail-like")
            Button {
                exporting = true
                Task {
                    if let image = await IdeaImages.image(pin,desk:desk,full:true) { desk.overlay = .download(image) }
                    else { desk.error = "The image isn’t available to share." }
                    exporting = false
                }
            } label: {
                if exporting { ProgressView() }
                else { Image(systemName:"square.and.arrow.up") }
            }.disabled(exporting).accessibilityLabel("Share").accessibilityIdentifier("detail-share")
            Button { desk.overlay = .options(pin.id) } label: {
                Image(systemName:"ellipsis")
            }.accessibilityLabel("More actions").accessibilityIdentifier("detail-options")
            Spacer()
            Button(saved ? "Saved" : "Save") { desk.overlay = .save(pin.id,nil) }
                .buttonStyle(PinCapsuleStyle(ink:.white,color:saved ? .pinText : .pinRed))
                .accessibilityIdentifier("detail-save")
        }
        .font(.system(size:22,weight:.semibold))
        .padding(.horizontal,14)
    }

    private var creatorRow: some View {
        HStack {
            Button { desk.path.append(.creator(pin.curator)) } label: {
                HStack(spacing:9) {
                    PinAvatar(desk:desk,idea:pin,diameter:38)
                    VStack(alignment:.leading,spacing:2) {
                        Text(pin.curator).font(.body.weight(.semibold)).lineLimit(1)
                        Text(pin.id.hasPrefix("local-") ? "My profile" : "Sample curator")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }.accessibilityIdentifier("pin-curator")
            Spacer()
            if !pin.id.hasPrefix("local-") {
                Button(following ? "Following" : "Follow") { desk.follow(pin.curator) }
                    .buttonStyle(PinCapsuleStyle(height:41))
                    .accessibilityIdentifier("pin-follow")
            }
        }
    }

    private var relatedSearches: some View {
        ScrollView(.horizontal) {
            HStack(spacing:8) {
                ForEach(pin.tags,id:\.self) { term in
                    Button {
                        desk.update { $0.remember(term) }
                        desk.path.append(.query(IdeaQuery(text:term)))
                    } label: {
                        Label(term.capitalized,systemImage:"magnifyingglass")
                    }
                    .buttonStyle(PinCapsuleStyle(height:39))
                    .accessibilityIdentifier("term-"+term)
                }
            }.padding(.horizontal,14)
        }.scrollIndicators(.hidden)
    }
}

struct CreditText: View {
    let pin: PhotoIdea
    var body: some View {
        VStack(alignment:.leading,spacing:6) {
            Text(pin.original).font(.subheadline.weight(.medium)).textSelection(.enabled)
            Text(pin.credit).font(.subheadline)
            HStack(spacing:16) {
                if pin.license == "CC0 1.0" {
                    Link(pin.license,destination:URL(string:"https://creativecommons.org/publicdomain/zero/1.0/")!)
                    if let source = pin.sourceURL { Link("Wikimedia Commons",destination:source) }
                } else { Text(pin.license) }
            }.font(.footnote.weight(.semibold)).foregroundStyle(.blue)
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
}

struct FullImage: View {
    let desk: DiscoveryDesk
    let pin: PhotoIdea
    @State private var image: UIImage?
    @State private var failed = false
    @State private var palette: PhotoPalette?
    @State private var spots = [PhotoPalette.Swatch]()
    @State private var zoom: CGFloat = 1
    @State private var center: CGSize = .zero
    @GestureState private var pinch: MagnifyGesture.Value?
    @GestureState private var drag: CGSize = .zero
    @State private var markers = false
    @State private var save = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let image {
                GeometryReader { geo in
                    let viewport = PinViewport(bounds: geo.size, aspect: pin.aspect, zoom: zoom, offset: center)
                    content(image, viewport: viewport)
                }.ignoresSafeArea()
            } else if failed {
                ContentUnavailableView("Photo unavailable", systemImage: "photo.badge.exclamationmark")
            } else { ProgressView().tint(.white) }
            controls
        }
        .statusBarHidden(true)
        .foregroundStyle(.white).buttonStyle(.plain)
        .sheet(isPresented: $save) { SavePicker(desk: desk, pin: pin.id, previous: nil) }
        .task(id: pin.id) {
            let loaded = await IdeaImages.image(pin, desk: desk, full: true)
            guard !Task.isCancelled else { return }
            guard let loaded else { failed = true; return }
            let sampler = PhotoPalette.raster(loaded)
            palette = sampler
            spots = sampler?.representativeSpots() ?? []
            image = loaded
        }
    }

    private var controls: some View {
        VStack {
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(.system(size: 17, weight: .semibold))
                        .frame(width: 44, height: 44).background(.black.opacity(0.35), in: Circle())
                }.accessibilityLabel("Close image").accessibilityIdentifier("viewer-close")
                Spacer()
                Button(desk.savedIDs.contains(pin.id) ? "Saved" : "Save") { save = true }
                    .buttonStyle(.savePin).accessibilityIdentifier("viewer-save")
            }.padding(.horizontal, 15)
            Spacer()
            HStack(spacing: 10) {
                if zoom > 1 {
                    Button { move(to: nil, animated: true) } label: {
                        Label("\(Int((zoom * 100).rounded()))%", systemImage: "arrow.down.right.and.arrow.up.left")
                            .font(.subheadline.bold()).monospacedDigit()
                            .padding(.horizontal, 15).frame(height: 44)
                            .background(.black.opacity(0.52), in: Capsule())
                    }.accessibilityLabel("Reset zoom").accessibilityIdentifier("viewer-reset")
                }
                if !spots.isEmpty {
                    Button { markers.toggle() } label: {
                        Label(markers ? "Hide colors" : "Find colors", systemImage: "eyedropper")
                    }
                    .buttonStyle(PinCapsuleStyle(ink: .black, color: .white, height: 44))
                    .accessibilityIdentifier("viewer-colors")
                    .accessibilityAddTraits(markers ? .isSelected : [])
                }
            }
            .padding(.bottom, 10)
        }
    }

    private func move(to target: PinViewport?, animated: Bool = false) {
        withAnimation(animated && !reduceMotion ? .easeOut(duration: 0.22) : nil) {
            zoom = target?.zoom ?? 1
            center = target?.offset ?? .zero
        }
    }

    private func zoomed(_ view: PinViewport, _ gesture: MagnifyGesture.Value) -> PinViewport {
        let anchor = CGPoint(x: gesture.startAnchor.x * view.bounds.width, y: gesture.startAnchor.y * view.bounds.height)
        return view.zoomed(by: gesture.magnification, around: anchor)
    }

    private func content(_ photo: UIImage, viewport: PinViewport) -> some View {
        let display = pinch.map { zoomed(viewport, $0) } ?? viewport.panned(drag)
        let frame = display.pictureFrame
        let bounds = display.bounds
        return ZStack {
            Image(uiImage: photo).resizable().scaledToFill()
                .frame(width: bounds.width, height: bounds.height)
                .clipped().blur(radius: 24, opaque: true)
                .overlay(.black.opacity(0.35))
                .allowsHitTesting(false).accessibilityHidden(true)
            ZStack {
                Color.clear
                Image(uiImage: photo).resizable().interpolation(.high)
                    .frame(width: frame.width, height: frame.height)
                    .position(x: frame.midX, y: frame.midY)
            }
            .frame(width: bounds.width, height: bounds.height)
            .contentShape(Rectangle())
            .gesture(MagnifyGesture()
                .updating($pinch) { value, state, _ in state = value }
                .onEnded { value in move(to: zoomed(viewport, value)) })
            .simultaneousGesture(DragGesture()
                .updating($drag) { value, state, _ in
                    if zoom > 1 && pinch == nil { state = value.translation }
                }
                .onEnded { value in
                    guard pinch == nil else { return }
                    if zoom == 1 {
                        if abs(value.translation.height) > max(95, abs(value.translation.width)) { dismiss() }
                    } else {
                        move(to: viewport.panned(value.translation))
                    }
                })
            .onTapGesture(count: 2) { location in
                move(to: zoom > 1 ? nil : viewport.zoomed(by: 2.3, around: location), animated: true)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(pin.title)
            .accessibilityValue("\(Int((zoom * 100).rounded()))%")
            .accessibilityIdentifier("viewer-image")
            .accessibilityAdjustableAction { direction in
                let midpoint = CGPoint(x: bounds.width / 2, y: bounds.height / 2)
                let factor: CGFloat = direction == .increment ? 1.5 : 1 / 1.5
                move(to: viewport.zoomed(by: factor, around: midpoint), animated: true)
            }
            if markers { swatches(in: display) }
        }
        .frame(width: bounds.width, height: bounds.height)
        .clipped()
    }

    private func visibleSpots(in view: PinViewport) -> [PhotoPalette.Swatch] {
        let bounds = view.bounds
        let safe = CGRect(origin: .zero, size: bounds).insetBy(dx: 24, dy: min(110, bounds.height * 0.20))
        var visible = [PhotoPalette.Swatch]()
        for spot in spots {
            let location = view.screen(spot.unit)
            guard safe.contains(location) else { continue }
            let collision = visible.contains { other in
                let point = view.screen(other.unit)
                return hypot(location.x - point.x, location.y - point.y) < 46
            }
            if !collision { visible.append(spot) }
        }
        // At high magnification the entire palette can be outside the view.
        let center = CGPoint(x: safe.midX, y: safe.midY)
        if visible.isEmpty, let fallback = palette?.sample(at: view.unit(at: center)) { return [fallback] }
        return visible
    }

    private func swatches(in view: PinViewport) -> some View {
        let choices = visibleSpots(in: view)
        return ForEach(choices.indices, id: \.self) { index in
            let spot = choices[index]
            Button {
                dismiss()
                desk.path.append(.query(IdeaQuery(nearby: spot.rgb, origin: pin.id)))
            } label: {
                Circle().fill(Color(pin: spot.rgb)).frame(width: 30, height: 30)
                    .overlay(Circle().stroke(.white.opacity(0.85), lineWidth: 2))
                    .shadow(color: .black.opacity(0.42), radius: 5)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .accessibilityLabel("Search this color")
            .accessibilityValue(String(format: "#%06X", spot.rgb))
            .accessibilityIdentifier("viewer-swab-\(index)")
            .position(view.screen(spot.unit))
        }
    }
}

struct IdeaActions: View {
    let desk: DiscoveryDesk
    let pin: PhotoIdea
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:13) {
                PinPicture(desk:desk,pin:pin)
                    .frame(width:45,height:57).clipShape(.rect(cornerRadius:10))
                Text(pin.title).font(.headline)
                Spacer()
                Button { dismiss() } label: { Image(systemName:"xmark").frame(width:35,height:35) }
                    .accessibilityLabel("Close")
            }.padding(.top,25).padding(.bottom,11)
            action("Save to board","bookmark","menu-save") { desk.overlay = .save(pin.id,nil) }
            action("Find similar colors","viewfinder","menu-find") { desk.path.append(.visual(pin.id)) }
            action("Use in a collage","square.on.circle","menu-collage") {
                var page = ScrapbookPage()
                _ = page.insert(.photo(pin.id))
                desk.cover = .collage(page)
            }
            action("Save image to Photos","arrow.down.circle","menu-download") {
                Task {
                    guard let image = await IdeaImages.image(pin,desk:desk,full:true) else { return }
                    await desk.saveToPhotos(image)
                }
            }
            action("Hide from Home","eye.slash","menu-hide") { desk.hide(pin.id) }
            Spacer()
        }
        .padding(.horizontal,22)
        .buttonStyle(.plain)
        .presentationDetents([.height(383),.large]).presentationDragIndicator(.visible)
    }

    private func action(_ title:String,_ symbol:String,_ id:String,_ perform:@escaping ()->Void) -> some View {
        Button {
            dismiss()
            Task { try? await Task.sleep(for:.milliseconds(450)); perform() }
        } label: {
            HStack(spacing:16) {
                Image(systemName:symbol).frame(width:25)
                Text(title).font(.body.weight(.semibold))
                Spacer()
            }.frame(minHeight:53).contentShape(Rectangle())
        }.accessibilityIdentifier(id)
    }
}
