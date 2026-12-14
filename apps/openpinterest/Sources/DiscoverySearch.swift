import SwiftUI

struct DiscoverySearch: View {
    let desk: DiscoveryDesk
    let standalone: Bool
    @State private var query: IdeaQuery
    @State private var showFilters = false
    @FocusState private var editing: Bool
    @Environment(\.dismiss) private var dismiss

    init(desk:DiscoveryDesk,initial:IdeaQuery,standalone:Bool) {
        self.desk = desk
        self.standalone = standalone
        _query = State(initialValue:initial)
    }

    var body: some View {
        VStack(spacing:0) {
            field
            if query.filtering || !query.text.isEmpty { activeFilters }
            if query.empty {
                ExploreTopics(desk:desk,query:$query)
            } else {
                let ideas = desk.results(query)
                if ideas.isEmpty {
                    VStack(spacing:15) {
                        Image(systemName:"magnifyingglass").font(.system(size:45,weight:.medium))
                            .foregroundStyle(.secondary).accessibilityHidden(true)
                        Text("No matching pins").font(.title2.bold())
                            .accessibilityAddTraits(.isHeader).accessibilityIdentifier("empty-search")
                        Text("Try a shorter search or clear a filter.")
                            .font(.subheadline).foregroundStyle(.secondary)
                        Button("Clear filters") { resetFilters() }
                            .buttonStyle(PinCapsuleStyle()).accessibilityIdentifier("filter-reset")
                    }
                    .padding(22).multilineTextAlignment(.center)
                    .frame(maxWidth:.infinity,maxHeight:.infinity)
                } else {
                    ScrollView {
                        if query.nearby != nil {
                            Text("Closest color matches from this device")
                                .font(.footnote).foregroundStyle(.secondary).padding(.bottom,7)
                        }
                        IdeaGrid(desk:desk,items:ideas,prefix:"result").padding(.horizontal,9)
                    }
                    .id(query)
                    .scrollIndicators(.hidden)
                    .scrollDismissesKeyboard(.interactively)
                    .accessibilityIdentifier("results")
                }
            }
        }
        .background(.white)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden,for:.navigationBar)
        .onChange(of:query) { _,new in
            if !standalone { desk.query = new }
        }
        .sheet(isPresented:$showFilters) { FilterPanel(desk:desk,query:$query) }
    }

    private var field: some View {
        HStack(spacing:8) {
            if standalone {
                Button { dismiss() } label: {
                    Image(systemName:"chevron.backward").font(.system(size:20,weight:.semibold)).frame(width:32,height:44)
                }.accessibilityLabel("Back").accessibilityIdentifier("search-back")
            }
            HStack(spacing:8) {
                Image(systemName:"magnifyingglass").font(.system(size:18,weight:.semibold))
                TextField("Search for ideas",text:$query.text)
                    .textInputAutocapitalization(.never).autocorrectionDisabled().textFieldStyle(.plain)
                    .font(.system(size:17,weight:.medium)).focused($editing).submitLabel(.search)
                    .onSubmit { remember() }
                    .accessibilityIdentifier("search-field")
                if !query.empty {
                    Button { query = IdeaQuery(); editing = false } label: {
                        Image(systemName:"xmark.circle.fill").font(.system(size:18)).foregroundStyle(.secondary)
                    }.accessibilityLabel("Clear search").accessibilityIdentifier("clear-search")
                }
            }.padding(.horizontal,15).frame(minHeight:50).background(Color.pinGray,in:Capsule())
            Button {
                editing = false
                showFilters = true
            } label: {
                Image(systemName:"slider.horizontal.3").font(.system(size:20,weight:.semibold))
                    .foregroundStyle(query.filtering ? Color.pinRed : .pinText).frame(width:37,height:45)
            }.accessibilityLabel("Search filters").accessibilityIdentifier("search-filters")
        }
        .buttonStyle(.plain)
        .padding(.horizontal,11).padding(.vertical,10)
    }

    private var activeFilters: some View {
        ScrollView(.horizontal) {
            HStack(spacing:8) {
                if let color = query.nearby {
                    Button { query.nearby = nil; query.origin = nil } label: {
                        HStack {
                            Circle().fill(Color(pin:color)).frame(width:20,height:20)
                            Text(String(format:"#%06X",color))
                            Image(systemName:"xmark")
                        }
                    }.accessibilityIdentifier("clear-visual")
                }
                if let subject = query.category { chip(subject) { query.category = nil } }
                if let hue = query.hue { chip(hue) { query.hue = nil } }
                if query.tallOnly { chip("Tall") { query.tallOnly = false } }
                if query.savedOnly { chip("Saved") { query.savedOnly = false } }
                if !query.text.isEmpty && !query.filtering {
                    ForEach(["Green","Blue","Pink","Black","White","Yellow","Red"],id:\.self) { hue in
                        Button(hue) { remember(); query.hue = hue }
                            .accessibilityIdentifier("search-color-"+hue)
                    }
                }
            }.padding(.horizontal,13).padding(.bottom,9)
                .buttonStyle(PinCapsuleStyle(height:38))
        }.scrollIndicators(.hidden)
    }

    private func chip(_ title:String,_ clear:@escaping () -> Void) -> some View {
        Button(action:clear) { Label(title,systemImage:"xmark") }
            .accessibilityIdentifier("remove-filter-"+title)
    }

    private func remember() {
        editing = false
        let term = query.text
        desk.update { $0.remember(term) }
    }

    private func resetFilters() {
        if query.filtering { query = IdeaQuery(text:query.text) }
        else { query = IdeaQuery() }
    }
}

private struct ExploreTopics: View {
    let desk: DiscoveryDesk
    @Binding var query: IdeaQuery

    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:15) {
                if !desk.archive.queries.isEmpty {
                    HStack {
                        Text("Recent searches").font(.headline)
                        Spacer()
                        Button("Clear all") { desk.update { $0.queries.removeAll() } }
                            .font(.subheadline.weight(.semibold))
                            .accessibilityIdentifier("clear-history")
                    }
                    ForEach(desk.archive.queries.prefix(6),id:\.self) { term in
                        HStack(spacing:8) {
                            Button {
                                desk.update { $0.remember(term) }
                                query = IdeaQuery(text:term)
                            } label: {
                                HStack {
                                    Image(systemName:"clock").foregroundStyle(.secondary)
                                    Text(term).font(.body.weight(.medium))
                                    Spacer()
                                }.contentShape(Rectangle())
                            }.accessibilityIdentifier("recent-"+term)
                            Button { desk.update { $0.queries.removeAll { $0 == term } } } label: {
                                Image(systemName:"xmark").font(.system(size:16,weight:.medium)).frame(width:36,height:32)
                            }
                            .accessibilityLabel("Remove \(term)").accessibilityIdentifier("delete-search-"+term)
                        }
                    }
                }
                Text("Ideas for you").font(.title2.weight(.semibold))
                LazyVGrid(columns:[GridItem(.flexible(),spacing:9),GridItem(.flexible(),spacing:9)],spacing:9) {
                    ForEach(desk.shelf.topics,id:\.self) { category in
                        if let idea = desk.shelf.ideas.first(where:{ $0.category == category }) {
                            Button {
                                query = IdeaQuery(category:category)
                            } label: {
                                ZStack {
                                    PinPicture(desk:desk,pin:idea)
                                    Color.black.opacity(0.33)
                                    Text(category).font(.system(size:19,weight:.bold)).foregroundStyle(.white)
                                        .shadow(radius:5)
                                }
                                .frame(height:103).clipShape(.rect(cornerRadius:16))
                            }.accessibilityIdentifier("explore-"+category)
                        }
                    }
                }
            }.padding(.horizontal,15).padding(.top,11)
        }
        .buttonStyle(.plain)
        .scrollDismissesKeyboard(.interactively)
        .scrollIndicators(.hidden)
    }
}

private struct FilterPanel: View {
    let desk: DiscoveryDesk
    @Binding var query: IdeaQuery
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Show") {
                    Toggle("Saved pins only",isOn:$query.savedOnly).accessibilityIdentifier("filter-saved")
                    Toggle("Tall images",isOn:$query.tallOnly).accessibilityIdentifier("filter-tall")
                }
                Section("Refine") {
                    Picker("Topic",selection:$query.category) {
                        Text("All topics").tag(nil as String?)
                        ForEach(desk.shelf.topics.sorted(),id:\.self) { value in Text(value).tag(Optional(value)) }
                    }
                    Picker("Color",selection:$query.hue) {
                        Text("All colors").tag(nil as String?)
                        ForEach(desk.shelf.colors,id:\.self) { value in Text(value).tag(Optional(value)) }
                    }
                }
                Button {
                    query = IdeaQuery(text:query.text)
                } label: { Text("Clear filters") }
                Button { dismiss() } label: {
                    Text("Show \(desk.results(query).count) pins").frame(maxWidth:.infinity)
                }
                .buttonStyle(.actionPin)
                .accessibilityIdentifier("apply-filters")
            }
            .tint(.pinRed)
            .navigationTitle("Filters").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }.presentationDetents([.height(535),.large])
    }
}

struct ColorFinder: View {
    let desk: DiscoveryDesk
    let pin: PhotoIdea
    @State private var selected = 4
    private var color:Int { pin.samples[selected] }
    var body: some View {
        ScrollView {
            VStack(spacing:13) {
                PinPicture(desk:desk,pin:pin,full:true)
                    .aspectRatio(pin.aspect,contentMode:.fit)
                    .overlay { choices }
                    .clipShape(.rect(cornerRadius:21))
                    .frame(maxWidth:300,maxHeight:410)
                HStack(spacing:10) {
                    Circle().fill(Color(pin:color)).frame(width:26,height:26)
                    Text(String(format:"#%06X",color)).font(.headline.monospaced())
                        .accessibilityIdentifier("color-value")
                    Button("Refine") {
                        desk.path.append(.query(IdeaQuery(nearby:color,origin:pin.id)))
                    }.buttonStyle(PinCapsuleStyle(height:40)).accessibilityIdentifier("refine-color")
                }
                Text("Tap a spot to compare its average color with nine regions in each local image. Search by name to find an object.")
                    .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    .frame(maxWidth:450).padding(.horizontal,15)
                IdeaGrid(desk:desk,items:Array(desk.results(IdeaQuery(nearby:color,origin:pin.id)).prefix(18)),prefix:"similar")
            }.padding(.horizontal,10)
        }
        .navigationTitle("Find similar colors")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible,for:.navigationBar)
    }

    private var choices: some View {
        GeometryReader { geo in
            ForEach(pin.samples.indices,id:\.self) { i in
                Button {
                    selected = i
                } label: {
                    Circle().fill(Color(pin:pin.samples[i])).frame(width:29,height:29)
                        .overlay(Circle().stroke(.white,lineWidth:2))
                        .overlay {
                            if selected == i { Circle().stroke(.black,lineWidth:3).padding(-4) }
                        }
                        .shadow(color:.black.opacity(0.45),radius:4)
                        .frame(width:44,height:44)
                }
                .accessibilityLabel("Color \(i+1)").accessibilityIdentifier("sample-\(i)")
                .accessibilityAddTraits(selected == i ? .isSelected : [])
                .position(x:geo.size.width*CGFloat((i%3)*2+1)/6,y:geo.size.height*CGFloat((i/3)*2+1)/6)
            }
        }
    }
}
