import SwiftUI

struct FeedView: View {
    let desk: DiscoveryDesk
    @Binding var watching: Bool

    var body: some View {
        VStack(spacing:0) {
            ZStack {
                HStack(spacing:23) {
                    Button {
                        watching = false
                        desk.selectedHome = nil
                    } label: {
                        tab(desk.selectedHome ?? "Browse",active:!watching)
                    }.accessibilityIdentifier("browse")
                    Button { watching = true } label: {
                        tab("Watch",active:watching)
                    }.accessibilityIdentifier("watch")
                }
                HStack {
                    Spacer()
                    Menu {
                        Button("Browse all") { desk.selectedHome = nil; watching = false }
                            .accessibilityIdentifier("home-All")
                        ForEach(desk.archive.setup.topics,id:\.self) { category in
                            Button(category) { desk.selectedHome = category; watching = false }
                                .accessibilityIdentifier("home-"+category)
                        }
                        Divider()
                        Button("Edit interests") { desk.overlay = .editTopics }
                        if !desk.archive.hidden.isEmpty {
                            Button("Show hidden ideas") { desk.update { $0.hidden = [] } }
                        }
                    } label: {
                        Image(systemName:"slider.horizontal.3").font(.system(size:17,weight:.medium))
                            .frame(width:44,height:44)
                    }.accessibilityLabel("Browse topics").accessibilityIdentifier("home-topics")
                }.padding(.horizontal,7)
            }
            .foregroundStyle(watching ? Color.white : .pinText)
            .frame(height:50).buttonStyle(.plain)
            if desk.visible.isEmpty {
                ContentUnavailableView("No visible pins",systemImage:"eye.slash",description:Text("Choose a different topic or show hidden ideas."))
            } else if watching {
                IdeaWatch(desk:desk)
            } else {
                ScrollView {
                    IdeaGrid(desk:desk,items:desk.visible,prefix:"feed")
                        .padding(.horizontal,9).padding(.top,4).padding(.bottom,8)
                }
                .scrollIndicators(.hidden)
                .id(desk.selectedHome)
                .accessibilityIdentifier("discover-grid")
            }
        }
        .background(watching ? Color.black : .white)
    }

    private func tab(_ name:String,active:Bool) -> some View {
        VStack(spacing:4) {
            Text(name).font(.system(size:18,weight:.semibold)).lineLimit(1).minimumScaleFactor(0.67)
            Capsule().fill(watching ? .white : Color.pinText).frame(height:3).opacity(active ? 1 : 0)
        }
        .fixedSize(horizontal:true,vertical:false)
        .contentShape(Rectangle())
    }
}

struct IdeaGrid: View {
    let desk: DiscoveryDesk
    let items: [PhotoIdea]
    let prefix: String
    var boardID: UUID?
    var pick: ((PhotoIdea) -> Void)?
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var textSize
    private var count: Int { textSize.isAccessibilitySize ? 1 : (sizeClass == .regular ? 4 : 2) }

    private var columns: [[PhotoIdea]] {
        var occupied = Array(repeating:0.0,count:count)
        var result = Array(repeating:[PhotoIdea](),count:count)
        for pin in items {
            let target = occupied.indices.min { occupied[$0] < occupied[$1] } ?? 0
            result[target].append(pin)
            let ratio = 1 / pin.aspect
            let caption = pick == nil ? (pin.asset.hasPrefix("poster:") ? 0.37 : 0.19) : 0.055
            occupied[target] += ratio+caption
        }
        return result
    }

    var body: some View {
        let lists = columns
        HStack(alignment:.top,spacing:9) {
            ForEach(lists.indices,id:\.self) { column in
                LazyVStack(spacing:9) {
                    ForEach(lists[column]) { pin in
                        if let pick {
                            Button { pick(pin) } label: {
                                PinPicture(desk:desk,pin:pin)
                                    .aspectRatio(pin.aspect,contentMode:.fit)
                                    .clipShape(.rect(cornerRadius:16))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(pin.title)
                            .accessibilityIdentifier(prefix+"-"+pin.id)
                        } else {
                            DiscoveryTile(desk:desk,pin:pin,prefix:prefix,boardID:boardID)
                        }
                    }
                }.frame(maxWidth:.infinity)
            }
        }
    }
}

private struct DiscoveryTile: View {
    let desk: DiscoveryDesk
    let pin: PhotoIdea
    let prefix: String
    let boardID: UUID?
    private var saved: Bool { desk.savedIDs.contains(pin.id) }
    private var liked: Bool { desk.archive.likes.contains(pin.id) }
    private var original: Bool { pin.asset.hasPrefix("poster:") }

    var body: some View {
        VStack(spacing:0) {
            Button { desk.show(pin) } label: {
                PinPicture(desk:desk,pin:pin)
                    .aspectRatio(pin.aspect,contentMode:.fit)
                    .overlay(alignment:.topLeading) {
                        if original {
                            HStack(spacing:3) {
                                Image(systemName:"paintpalette.fill")
                                Text("Art")
                            }
                            .font(.system(size:11,weight:.semibold)).foregroundStyle(.black)
                            .padding(.horizontal,7).frame(height:24).background(.white.opacity(0.95),in:Capsule())
                            .padding(8)
                        }
                    }
                    .overlay(alignment:.topTrailing) {
                        if saved {
                            Image(systemName:"bookmark.fill")
                                .font(.system(size:12,weight:.bold)).foregroundStyle(.white)
                                .frame(width:28,height:28).background(.black.opacity(0.54),in:Circle()).padding(8)
                        }
                    }
                    .clipShape(.rect(cornerRadius:17))
                    .contentShape(.rect(cornerRadius:17))
            }
            .accessibilityLabel(pin.title)
            .accessibilityValue(saved ? "Saved" : "Unsaved")
            .accessibilityIdentifier(prefix+"-"+pin.id)
            .accessibilityAction(named:"Save to a board") { desk.overlay = .save(pin.id,nil) }
            .contextMenu {
                Button { desk.overlay = .save(pin.id,nil) } label: { Label("Save",systemImage:"bookmark") }
                if let boardID {
                    Button { desk.overlay = .save(pin.id,boardID) } label: { Label("Move",systemImage:"arrowshape.turn.up.right") }
                }
                Button { desk.path.append(.visual(pin.id)) } label: { Label("Find similar",systemImage:"viewfinder") }
                Button { desk.like(pin.id) } label: { Label(liked ? "Unlike" : "Like",systemImage:liked ? "heart.slash" : "heart") }
            }
            HStack(spacing:4) {
                if original {
                    PinAvatar(desk:desk,idea:pin,diameter:18)
                    Text(pin.curator).font(.caption.weight(.medium)).lineLimit(1).minimumScaleFactor(0.76)
                }
                Spacer(minLength:0)
                if let boardID {
                    Button {
                        desk.overlay = .save(pin.id,boardID)
                    } label: {
                        Image(systemName:"folder").font(.system(size:14,weight:.semibold)).frame(width:32,height:30)
                    }.accessibilityLabel("Move pin").accessibilityIdentifier("move-"+pin.id)
                }
                Button { desk.overlay = .options(pin.id) } label: {
                    Image(systemName:"ellipsis").font(.system(size:15,weight:.bold))
                        .frame(width:31,height:29).contentShape(Rectangle())
                }.accessibilityLabel("More actions").accessibilityIdentifier(prefix+"-actions-"+pin.id)
            }.padding(.leading,5)
            if original {
                HStack(spacing:4) {
                    Button { desk.like(pin.id) } label: {
                        Image(systemName:liked ? "heart.fill" : "heart")
                            .foregroundStyle(liked ? .red : Color.pinText)
                        Text(liked ? "Liked" : "Like")
                    }.font(.caption.weight(.medium))
                    Spacer()
                }.padding(.leading,5).padding(.bottom,4)
            }
        }
        .buttonStyle(.plain)
    }
}

private struct IdeaWatch: View {
    let desk: DiscoveryDesk
    @State private var clock = PosterClock()
    @Environment(\.scenePhase) private var scene
    private var animating: Bool {
        !reduced && scene == .active && desk.tab == .home && desk.path.isEmpty
    }
    @Environment(\.accessibilityReduceMotion) private var reduced
    private var story: [PhotoIdea] {
        let items = desk.visible
        return items.filter { $0.asset.hasPrefix("poster:") } + items.filter { !$0.asset.hasPrefix("poster:") }
    }

    var body: some View {
        ScrollView(.vertical) {
            LazyVStack(spacing:0) {
                ForEach(story) { idea in
                    ZStack {
                        Group {
                            if idea.id == PosterSet.roll.id {
                                RehearsalPoster(clock: clock, animate: animating)
                            } else {
                                PinPicture(desk: desk, pin: idea, full: true)
                            }
                        }
                        .overlay {
                            LinearGradient(stops: [.init(color: .clear, location: 0.58),
                                                   .init(color: .black.opacity(0.87), location: 1)],
                                           startPoint: .top, endPoint: .bottom)
                        }
                        .contentShape(Rectangle())
                        .onTapGesture { desk.show(idea) }
                        if idea.asset.hasPrefix("poster:") && idea.id != PosterSet.roll.id && animating {
                            FloatingLights(clock: clock)
                                .allowsHitTesting(false).accessibilityHidden(true)
                        }
                        VStack {
                            Spacer()
                            HStack(alignment:.bottom,spacing:18) {
                                VStack(alignment:.leading,spacing:14) {
                                    HStack(spacing: 8) {
                                        let followed = desk.archive.followed.contains(idea.curator)
                                        Button {
                                            desk.path.append(.creator(idea.curator))
                                        } label: {
                                            HStack(spacing: 7) {
                                                PinAvatar(desk: desk, idea: idea, diameter: 37)
                                                Text(idea.curator).font(.subheadline.weight(.bold))
                                                    .lineLimit(1).minimumScaleFactor(0.72)
                                            }
                                        }
                                        .accessibilityIdentifier("watch-creator-" + idea.id)
                                        Button(followed ? "Following" : "Follow") {
                                            desk.follow(idea.curator)
                                        }
                                        .buttonStyle(PinCapsuleStyle(ink: .black, color: .white, height: 38))
                                        .fixedSize(horizontal: true, vertical: false)
                                        .accessibilityAddTraits(followed ? .isSelected : [])
                                        .accessibilityIdentifier("watch-follow-" + idea.id)
                                    }
                                    Text(idea.title).font(.title2.bold()).lineLimit(2)
                                    Button("Similar ideas") { desk.path.append(.visual(idea.id)) }
                                        .font(.subheadline.weight(.medium))
                                }
                                Spacer()
                                VStack(spacing:25) {
                                    Button { desk.like(idea.id) } label: {
                                        Image(systemName:desk.archive.likes.contains(idea.id) ? "heart.fill" : "heart")
                                    }.accessibilityLabel("Like")
                                    Button { desk.overlay = .options(idea.id) } label: {
                                        Image(systemName:"ellipsis")
                                    }.accessibilityLabel("More")
                                    Button { desk.overlay = .save(idea.id,nil) } label: {
                                        Image(systemName:desk.savedIDs.contains(idea.id) ? "bookmark.fill" : "bookmark")
                                            .font(.system(size:21,weight:.bold))
                                            .frame(width:48,height:48).background(Color.pinRed,in:Circle())
                                    }.accessibilityLabel("Save").accessibilityIdentifier("watch-save-"+idea.id)
                                }.font(.system(size:25,weight:.semibold))
                            }
                            if idea.asset.hasPrefix("poster:") {
                                HStack(spacing:12) {
                                    if reduced {
                                        Text("Poster").font(.caption)
                                        Spacer()
                                    } else {
                                        Button { clock.toggle() } label: {
                                            Image(systemName: clock.paused ? "play.fill" : "pause.fill")
                                                .frame(width: 36, height: 36).contentShape(Rectangle())
                                        }
                                        .accessibilityLabel(clock.paused ? "Animate" : "Pause")
                                        .accessibilityIdentifier("watch-motion-" + idea.id)
                                        Text(clock.paused ? "Paused" : "Animated poster")
                                            .font(.caption).lineLimit(1).minimumScaleFactor(0.72)
                                        PosterScrubber(clock: $clock, active: animating, id: idea.id)
                                    }
                                }
                            }
                        }.padding(.horizontal,17).padding(.bottom,13)
                    }
                    .buttonStyle(.plain).foregroundStyle(.white)
                    .containerRelativeFrame([.horizontal,.vertical])
                    .clipped()
                }
            }.scrollTargetLayout()
        }.scrollTargetBehavior(.paging).scrollIndicators(.hidden)
            .accessibilityIdentifier("watch-feed")
    }
}

private struct FloatingLights: View {
    let clock: PosterClock

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24, paused: clock.paused)) { tick in
            stars(phase: clock.progress(at: tick.date))
        }
    }

    private func stars(phase: Double) -> some View {
        let angle = phase * Double.pi * 2
        return Canvas { context, size in
            for i in 0..<45 {
                let k = Double(i)
                let wave = sin(angle * 3 + k * 71)
                let radius = 1.7 + 0.8 * wave
                let x = (0.5 + 0.46 * cos(angle + k * 4.5)) * size.width
                let height = (phase + k * 0.07).truncatingRemainder(dividingBy: 1)
                let y = height * size.height
                let box = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
                context.fill(Path(ellipseIn: box), with: .color(.white.opacity(wave * 0.34 + 0.37)))
            }
        }
    }
}
