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
            let w = min(geo.size.width,670)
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
        ZStack(alignment:.bottomTrailing) {
            Button { desk.cover = .viewer(pin.id) } label: {
                PinPicture(desk:desk,pin:pin,full:true)
                    .frame(width:width-12,height:(width-12)/pin.aspect)
                    .clipShape(.rect(cornerRadius:27))
            }
            .accessibilityIdentifier("open-image")
            .accessibilityLabel("View \(pin.title) full screen")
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
    @State private var zoom: CGFloat = 1
    @GestureState private var stretch: CGFloat = 1
    @State private var center: CGSize = .zero
    @GestureState private var drag: CGSize = .zero
    @State private var markers = false
    @State private var save = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black.ignoresSafeArea()
                PinPicture(desk:desk,pin:pin,full:true,fit:true)
                    .frame(width:min(geo.size.width,geo.size.height*pin.aspect),height:min(geo.size.height,geo.size.width/pin.aspect))
                    .overlay { if markers { swatches } }
                    .scaleEffect(max(1,min(5,zoom*stretch)))
                    .offset(x:center.width+drag.width,y:center.height+drag.height)
                    .gesture(MagnifyGesture().updating($stretch) { value,state,_ in state = value.magnification }
                        .onEnded { value in
                            zoom = max(1,min(5,zoom*value.magnification))
                            if zoom <= 1.01 { center = .zero }
                        })
                    .simultaneousGesture(DragGesture().updating($drag) { value,state,_ in
                        if zoom > 1 { state = value.translation }
                    }.onEnded { value in
                        if zoom == 1 {
                            if abs(value.translation.height) > 95 { dismiss() }
                        } else {
                            let maxX = geo.size.width*(zoom-1)/2
                            let maxY = geo.size.width*(zoom-1)/(2*pin.aspect)
                            center.width = min(maxX,max(-maxX,center.width+value.translation.width))
                            center.height = min(maxY,max(-maxY,center.height+value.translation.height))
                        }
                    })
                    .onTapGesture(count:2) {
                        zoom = zoom > 1 ? 1 : 2.3
                        center = .zero
                    }
                VStack {
                    HStack {
                        Button { dismiss() } label: {
                            Image(systemName:"xmark").font(.system(size:18,weight:.bold))
                                .frame(width:43,height:43).background(.black.opacity(0.44),in:Circle())
                        }.accessibilityLabel("Close image").accessibilityIdentifier("viewer-close")
                        Spacer()
                        Button(desk.savedIDs.contains(pin.id) ? "Saved" : "Save") { save = true }
                            .buttonStyle(.savePin).accessibilityIdentifier("viewer-save")
                    }.padding(.horizontal,15)
                    Spacer()
                    Button { markers.toggle() } label: {
                        Label(markers ? "Hide colors" : "Find colors",systemImage:"eyedropper")
                    }
                    .buttonStyle(PinCapsuleStyle(ink:.black,color:.white,height:43))
                    .accessibilityIdentifier("viewer-colors")
                    .padding(.bottom,10)
                }
            }
        }
        .foregroundStyle(.white).buttonStyle(.plain)
        .sheet(isPresented:$save) { SavePicker(desk:desk,pin:pin.id,previous:nil) }
    }

    private var swatches: some View {
        GeometryReader { geo in
            ForEach(pin.samples.indices,id:\.self) { index in
                let color = pin.samples[index]
                Button {
                    dismiss()
                    desk.path.append(.query(IdeaQuery(nearby:color,origin:pin.id)))
                } label: {
                    Circle().fill(Color(pin:color)).frame(width:26,height:26)
                        .overlay(Circle().stroke(.white,lineWidth:2))
                        .shadow(color:.black.opacity(0.31),radius:4)
                        .frame(width:44,height:44)
                }
                .position(x:geo.size.width*(CGFloat(index%3)+0.5)/3,y:geo.size.height*(CGFloat(index/3)+0.5)/3)
                .accessibilityLabel("Search this color")
                .accessibilityIdentifier("viewer-swab-\(index)")
            }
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
