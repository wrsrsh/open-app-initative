import SwiftUI

struct GraphMap: View {
    @EnvironmentObject private var store: GraphStore
    @State private var center: UUID?
    @State private var local = false
    @State private var magnification = 1.0
    private var graph: NoteGraph { store.graph }
    private var focus: OutlinePage { center.flatMap(graph.page) ?? store.page }

    private func neighbors(_ page: OutlinePage) -> Set<UUID> {
        var result = Set(graph.backlinks(to: page.id).map(\.page))
        for block in page.blocks {
            for token in block.tokens {
                if token.kind == .block {
                    if let target = graph.resolve(token.text)?.page { result.insert(target) }
                } else if let target = graph.page(named: token.text) { result.insert(target.id) }
            }
        }
        result.remove(page.id)
        return result
    }

    private var nodes: [OutlinePage] {
        let adjacent = neighbors(focus)
        let others = graph.available.filter { $0.id != focus.id }
        let close = others.filter { adjacent.contains($0.id) }
        let distant = local ? [] : others.filter { !adjacent.contains($0.id) }
        return [focus] + close + distant
    }

    var body: some View {
        let nodes = nodes
        let rings = max(1, Int(ceil(Double(nodes.count - 1) / 7)))
        let side = CGFloat(350 + 184 * (rings - 1)) * magnification
        let points = positions(nodes, side: side, rings: rings)
        VStack(spacing: 8) {
            Picker("Graph", selection: $local) {
                Text("All Pages").tag(false)
                Text("Neighbors").tag(true)
            }.pickerStyle(.segmented).padding(.horizontal)
            ScrollView([.horizontal, .vertical]) {
                ZStack(alignment: .topLeading) {
                    Canvas { context, _ in
                        for item in nodes {
                            guard let a = points[item.id] else { continue }
                            for target in neighbors(item) {
                                guard let b = points[target], item.id.uuidString < target.uuidString else { continue }
                                var path = Path()
                                path.move(to: a)
                                path.addLine(to: b)
                                context.stroke(path, with: .color(RoamPalette.muted.opacity(0.56)), lineWidth: 1.15)
                            }
                        }
                    }
                    ForEach(nodes) { item in
                        if let point = points[item.id] {
                            Button {
                                if item.id == focus.id { store.navigate(item.id) }
                                else { center = item.id }
                            } label: {
                                VStack(spacing: 5) {
                                    Circle().fill(item.id == focus.id ? RoamPalette.link : RoamPalette.icon)
                                        .frame(width: item.id == focus.id ? 23 : 14)
                                        .overlay { Circle().stroke(RoamPalette.canvas, lineWidth: 2) }
                                    Text(item.title).lineLimit(2).multilineTextAlignment(.center)
                                        .font(.caption.weight(.medium)).foregroundStyle(RoamPalette.ink)
                                        .padding(2).background(RoamPalette.canvas.opacity(0.84))
                                }.frame(width: 97, height: 69, alignment: .top)
                            }
                            .accessibilityIdentifier("node." + item.title)
                            .position(x: point.x, y: point.y + (item.id == focus.id ? 23 : 27))
                        }
                    }
                }.frame(width: side, height: side)
            }.defaultScrollAnchor(.center)
            HStack {
                Image(systemName: "minus.magnifyingglass")
                Slider(value: $magnification, in: 1...2.5)
                Image(systemName: "plus.magnifyingglass")
            }.padding(.horizontal, 25).foregroundStyle(RoamPalette.icon)
            Button { store.navigate(focus.id) } label: {
                Label("Open \(focus.title)", systemImage: "arrow.up.right")
            }.buttonStyle(.borderedProminent).padding(.vertical, 18)
        }
    }

    private func positions(_ pages: [OutlinePage], side: CGFloat, rings: Int) -> [UUID: CGPoint] {
        let middle = side / 2
        var result = [focus.id: CGPoint(x: middle, y: middle)]
        for (index, item) in pages.dropFirst().enumerated() {
            let ring = 1 + index / 7
            let count = max(1, min(7, pages.count - 1 - (ring - 1) * 7))
            let angle = 2 * Double.pi * Double(index % 7) / Double(count) - .pi / 2
            let distance = (middle - 54) * CGFloat(ring) / CGFloat(rings)
            result[item.id] = CGPoint(x: middle + cos(angle) * distance, y: middle + sin(angle) * distance)
        }
        return result
    }
}
