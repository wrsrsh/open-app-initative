import SwiftUI

struct JournalSeriesPoint: Identifiable {
    let id: Int
    let label: String
    let value: Double?
}

struct MiniGraph: View {
    var values: [Double]
    var color: Color
    var unit: String
    @State private var highlighted:Int?
    var body: some View {
        let points=values.enumerated().map { JournalSeriesPoint(id:$0.offset,label:String($0.offset+1),value:$0.element) }
        SeriesPlot(points:points,unit:unit,color:color,highlighted:$highlighted)
    }
}

struct SeriesPlot: View {
    let points: [JournalSeriesPoint]
    let unit: String
    let color: Color
    @Binding var highlighted: Int?
    private var valid:[JournalSeriesPoint] { points.filter{$0.value != nil} }
    private func string(_ value:Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)))
    }
    private var domain: ClosedRange<Double> {
        let ys=points.compactMap(\.value)
        let a=ys.min() ?? 0, b=ys.max() ?? 1
        let padding=max((b-a)*0.20,unit.contains("°") ? 0.25:1)
        return (a-padding)...(b+padding)
    }
    var body: some View {
        if valid.isEmpty {
            ContentUnavailableView("No entries",systemImage:"chart.xyaxis.line",description:Text("Log a value to see it on this chart."))
        } else {
            GeometryReader { box in
                let region = CGRect(x:47,y:18,width:max(1,box.size.width-65),height:max(1,box.size.height-48))
                let highlight: (CGFloat) -> Void = { x in
                    let fraction=min(1,max(0,(x-region.minX)/region.width))
                    highlighted=Int((fraction*Double(points.count-1)).rounded())
                }
                plot(in:region)
                    .frame(width:box.size.width,height:box.size.height,alignment:.topLeading)
                    .contentShape(Rectangle())
                    .onTapGesture(coordinateSpace:.local) { point in highlight(point.x) }
                    .simultaneousGesture(DragGesture(minimumDistance:16).onChanged { event in
                        guard abs(event.translation.width)>abs(event.translation.height) else {return}
                        highlight(event.location.x)
                    })
            }
            .accessibilityElement(children:.ignore)
            .accessibilityLabel("Trend in \(unit)")
            .accessibilityValue(valid.suffix(12).map{ $0.label + ", " + string($0.value ?? 0) }.joined(separator:". "))
            .accessibilityAdjustableAction { direction in
                let i=highlighted ?? (points.count-1)
                highlighted=max(0,min(points.count-1,i + (direction == .increment ? 1:-1)))
            }
        }
    }
    private func plot(in rect:CGRect) -> some View {
        let range=domain
        let span=range.upperBound-range.lowerBound
        let dx=rect.width/Double(max(1,points.count-1))
        let offset=points.count==1 ? rect.midX:rect.minX
        func place(_ x:Int,_ v:Double) -> CGPoint {
            CGPoint(x:offset+Double(x)*dx,y:rect.maxY-(v-range.lowerBound)/span*rect.height)
        }
        return ZStack(alignment:.topLeading) {
            ForEach(0...5,id:\.self) { i in
                let number=range.lowerBound+Double(i)*span/5
                let y=place(0,number).y
                Text(string(number)).font(.system(size:10,weight:.medium)).foregroundStyle(.secondary)
                    .frame(width:42,alignment:.trailing).minimumScaleFactor(0.65).position(x:20,y:y)
                Rectangle().fill(Color.primary.opacity(0.1)).frame(width:rect.width,height:0.5).position(x:rect.midX,y:y)
            }
            ForEach(points) { point in
                let x=offset+Double(point.id)*dx
                Rectangle().fill(Color.primary.opacity(highlighted==point.id ? 0.09:0.04))
                    .frame(width:highlighted==point.id ? min(18,dx):0.5,height:rect.height).position(x:x,y:rect.midY)
                if point.id % max(1,(points.count+6)/7)==0 {
                    Text(point.label).font(.system(size:10,weight:.medium)).foregroundStyle(.secondary)
                        .lineLimit(1).fixedSize().position(x:x,y:rect.maxY+14)
                }
            }
            Path { path in
                for point in valid {
                    let xy=place(point.id,point.value ?? 0)
                    if path.isEmpty {path.move(to:xy)} else {path.addLine(to:xy)}
                }
            }.stroke(color,style:StrokeStyle(lineWidth:2,lineCap:.round,lineJoin:.round))
            ForEach(valid) { point in
                let xy=place(point.id,point.value ?? 0)
                let active=highlighted==point.id
                Circle().fill(color).overlay(Circle().stroke(.white,lineWidth:1)).frame(width:active ? 11:7,height:active ? 11:7)
                    .position(x:xy.x,y:xy.y)
                if active || valid.count<=5 {
                    Text(string(point.value ?? 0)).font(.system(size:10,weight:.semibold))
                        .padding(.horizontal,3).padding(.vertical,1).background(.thinMaterial,in:.capsule)
                        .position(x:xy.x,y:xy.y-15)
                }
            }
        }
    }
}

struct GraphsScreen: View {
    @EnvironmentObject private var journal: Journal
    @Environment(\.dismiss) private var dismiss
    @State private var type:String
    @State private var offset=0
    @State private var selection:Int?
    @State private var editor=false
    @State private var report=false
    let additional:[Int:DayEntry]
    init(initial:String="Cycle length",additional:[Int:DayEntry]=[:]) {
        _type=State(initialValue:initial)
        self.additional=additional
    }
    private var display:JournalMeasurement { .init(temperature:type=="Temperature",metric:journal.prefs.metric) }
    private var unit:String {
        switch type {
        case "Weight","Temperature":display.unit
        case "Sleep":"h"
        case "Energy":"%"
        case "Water":journal.prefs.metric ? "mL":"fl. oz."
        case "Steps":"steps"
        default:"days"
        }
    }
    private var dates: [JournalDay] {
        let end=min(journal.selected,journal.today).advanced(by:offset*28)
        return (-27...0).map{end.advanced(by:$0)}
    }
    private var cycles:Bool {type=="Cycle length" || type=="Period length"}
    private var points:[JournalSeriesPoint] {
        if cycles {
            let history=journal.history
            let sample=type=="Cycle length" ? history.lengths:history.runs.map(\.count)
            return sample.enumerated().map { i,v in JournalSeriesPoint(id:i,label:history.runs[i].start.formatted("M/d"),value:Double(v)) }
        }
        return dates.enumerated().map {i,day in
            let row=additional[day.ordinal] ?? journal.book.answer(day)
            let v:Double?
            switch type {
            case "Temperature": v=row.temperatureF.map(display.shown)
            case "Weight": v=row.pounds.map(display.shown)
            case "Sleep": v=row.sleep
            case "Steps": v=row.steps.map(Double.init)
            case "Energy": v=row.energy.map(Double.init)
            default: v=row.water == 0 ? nil:Double(row.water)*(journal.prefs.metric ? 29.57352956:1)
            }
            return .init(id:i,label:String(day.day),value:v)
        }
    }
    var body: some View {
        let series=points
        VStack(spacing:12) {
            HStack {
                CloseFlo()
                Spacer()
                Menu {
                    Picker("Chart",selection:$type) {
                        ForEach(["Cycle length","Period length","Weight","Temperature","Sleep","Steps","Energy","Water"],id:\.self) { Text($0).tag($0) }
                    }
                    Button("Report preview") {report=true}
                } label:{
                    Label("Change chart",systemImage:"ellipsis").labelStyle(.iconOnly).frame(width:44,height:44)
                }.accessibilityIdentifier("change-chart")
            }.overlay{ Text(type=="Temperature" ? "Basal temperature":type).font(.headline) }
            HStack {
                if !cycles {
                    CircleButton("chevron.left","Earlier"){offset-=1;selection=nil}
                    Spacer()
                    Text("\(dates[0].formatted("MMM d")) – \(dates[27].formatted("MMM d, yyyy"))").font(.headline)
                    Spacer()
                    CircleButton("chevron.right","Later"){offset+=1;selection=nil}.disabled(offset>=0)
                } else { Text("Recorded history").font(.subheadline).foregroundStyle(.secondary) }
            }
            SeriesPlot(points:series,unit:unit,color:.journalBlue,highlighted:$selection)
                .padding(.horizontal,8).accessibilityIdentifier("trend-graph")
            if let i=selection,series.indices.contains(i) {
                HStack {
                    Text(cycles ? series[i].label:dates[i].formatted("EEE, MMM d")).font(.subheadline)
                    Spacer()
                    if let v=series[i].value {
                        Text("\(v.formatted(.number.precision(.fractionLength(0...2)))) \(unit)").bold()
                    } else {Text("No entry").foregroundStyle(.secondary)}
                    if !cycles && additional.isEmpty {
                        Button("Edit") {journal.selected=dates[i];editor=true}
                    }
                }.padding()
            } else {
                Text("Drag across the chart to inspect values in \(unit).").font(.footnote).foregroundStyle(.secondary)
                    .padding(.bottom,14)
            }
        }
        .onChange(of:type) {_,_ in selection=nil;offset=0}
        .sheet(isPresented:$editor){EntryEditor(initialGroup:type)}
        .fullScreenCover(isPresented:$report){ReportScreen()}
        .background(Color.cloud.ignoresSafeArea())
    }
}
