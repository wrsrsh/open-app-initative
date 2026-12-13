import SwiftUI

func hoursMinutes(_ hours: Double) -> String {
    let count = Int((hours*60).rounded())
    return "\(count/60)h \(String(format:"%02d",count%60))m"
}

/// Store values in one unit and only round the picker. Switching systems alone
/// must never overwrite a precise original measurement with a rounded display.
struct JournalMeasurement {
    var temperature: Bool
    var metric: Bool
    var scale: Int { temperature ? 100 : 10 }
    var unit: String { temperature ? (metric ? "°C":"°F") : (metric ? "kg":"lbs.") }
    var range: ClosedRange<Int> {
        if temperature { return metric ? 20...49 : 68...121 }
        return metric ? 1...500 : 2...1102
    }
    func shown(_ input: Double) -> Double {
        guard metric else { return input }
        return temperature ? (input-32)*5/9 : input*0.45359237
    }
    func stored(_ display: Double) -> Double {
        guard metric else { return display }
        return temperature ? display*9/5+32 : display/0.45359237
    }
}

struct MeasureWheel: View {
    @Environment(\.dismiss) private var dismiss
    let temperature: Bool
    let commit: (Double) -> Void
    @State private var metric: Bool
    @State private var value: Double
    init(temperature: Bool, metric: Bool, initial: Double?, commit: @escaping (Double) -> Void) {
        self.temperature = temperature
        self.commit = commit
        _metric = State(initialValue:metric)
        _value = State(initialValue:initial ?? (temperature ? 97.52:131.3))
    }
    private var format: JournalMeasurement { .init(temperature:temperature,metric:metric) }
    private var ticks: Int { Int((format.shown(value)*Double(format.scale)).rounded()) }
    private var whole: Binding<Int> {
        Binding(get:{ ticks/format.scale }, set:{ n in
            value = format.stored(Double(n)+Double(ticks%format.scale)/Double(format.scale))
        })
    }
    private var fraction: Binding<Int> {
        Binding(get:{ ticks%format.scale }, set:{ n in
            value = format.stored(Double(ticks/format.scale)+Double(n)/Double(format.scale))
        })
    }
    var body: some View {
        VStack(spacing:0) {
            FlowHeader(title:temperature ? "Log basal temperature":"Log your weight")
            HStack(spacing:0) {
                Picker("Whole value",selection:whole) {
                    ForEach(format.range,id:\.self) { Text(String($0)).tag($0) }
                }.accessibilityIdentifier("measure-integer")
                Text(".").font(.title2)
                Picker("Decimal value",selection:fraction) {
                    ForEach(0..<format.scale,id:\.self) { n in
                        Text(temperature ? String(format:"%02d",n):String(n)).tag(n)
                    }
                }.accessibilityIdentifier("measure-decimal")
                Picker("Unit",selection:$metric) {
                    Text(temperature ? "°F":"lbs.").tag(false)
                    Text(temperature ? "°C":"kg").tag(true)
                }.accessibilityIdentifier("measure-unit")
            }.pickerStyle(.wheel).frame(height:187)
            Spacer()
            FloAction("Done",id:"measure-done") { commit(value);dismiss() }.padding(.horizontal,16)
        }.padding(.vertical,8)
    }
}

struct RestEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var original: DayEntry
    @State private var hours: Int
    @State private var minutes: Int
    let commit: (DayEntry) -> Void
    init(initial:DayEntry,commit:@escaping (DayEntry)->Void) {
        _original = State(initialValue:initial)
        let count = Int(((initial.sleep ?? 8)*60).rounded())
        _hours = State(initialValue:count/60)
        _minutes = State(initialValue:count%60)
        self.commit = commit
    }
    var body: some View {
        VStack(spacing:16) {
            FlowHeader(title:"Log sleep")
            Spacer()
            SleepRing(hours:Double(hours)+Double(minutes)/60,target:nil)
            HStack(spacing:0) {
                Picker("Hours",selection:$hours) {
                    ForEach(0...24,id:\.self) { Text("\($0) h").tag($0) }
                }
                Picker("Minutes",selection:$minutes) {
                    ForEach(0..<(hours==24 ? 1:60),id:\.self) { Text("\($0) min").tag($0) }
                }
            }.pickerStyle(.wheel).onChange(of:hours) {_,new in if new==24 {minutes=0} }
            Spacer()
            Button("Clear sleep",role:.destructive) { original.sleep=nil;commit(original);dismiss() }
            FloAction("Done",id:"sleep-done") {
                original.sleep = Double(hours) + Double(minutes)/60
                commit(original)
                dismiss()
            }
        }.padding(.horizontal,16).padding(.bottom,8).presentationDetents([.medium,.large])
    }
}

struct TestRecorder: View {
    @Environment(\.dismiss) private var dismiss
    @State private var values: [TestReading]
    @State private var step: Int
    @State private var method = ""
    @State private var color = 0.50
    @State private var result = ""
    @State private var help = false
    let commit: ([TestReading]) -> Void
    init(initial:[TestReading],commit:@escaping ([TestReading])->Void) {
        _values = State(initialValue:initial)
        _step = State(initialValue:initial.isEmpty ? 1:0)
        self.commit=commit
    }
    var body: some View {
        VStack(spacing:12) {
            HStack {
                Button(step == 2 ? "Back":"Cancel") {
                    if step==2 {step=1} else {dismiss()}
                }.font(.subheadline)
                Spacer()
            }.overlay { Text(step==0 ? "Your tests today":"Log ovulation test").font(.headline) }
            if step==0 {
                ScrollView {
                    ForEach(values) { value in
                        HStack {
                            strip(tone:value.intensity).frame(width:54,height:28)
                            VStack(alignment:.leading) {
                                Text(value.device).bold()
                                Text(value.reading).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(role:.destructive) {values.removeAll{$0.id==value.id}} label:{
                                Image(systemName:"trash")
                            }.accessibilityLabel("Delete test")
                        }.padding(.vertical,15)
                        Divider()
                    }
                }
                Button("Add another test") { step=1;method="";result="";color=0.5 }
                    .accessibilityIdentifier("another-test")
                FloAction("Done",id:"tests-done") { commit(values);dismiss() }
            } else if step==1 {
                Spacer()
                Text("Pick the test you used").font(.callout.weight(.medium))
                HStack(spacing:18) {
                    ForEach(["Strip","Digital"],id:\.self) { name in
                        Button { method=name } label:{
                            VStack(spacing:8) {
                                Group {
                                    if name=="Strip" { strip(tone:0.6) }
                                    else {
                                        Capsule().fill(Color.quiet)
                                            .overlay(Image(systemName:"rectangle.inset.filled").foregroundStyle(Color.lagoon))
                                    }
                                }.frame(width:97,height:21).rotationEffect(.degrees(-35)).frame(height:90)
                                Text(name).font(.caption)
                            }
                            .overlay(alignment:.trailing) {
                                Image(systemName:method==name ? "checkmark.circle.fill":"circle")
                                    .foregroundStyle(method==name ? Color.lagoon:Color.secondary).offset(x:2,y:-32)
                            }.opacity(method.isEmpty || method==name ? 1:0.35)
                        }.buttonStyle(.plain).selectedTrait(method==name).accessibilityIdentifier("test-"+name)
                    }
                }
                Spacer()
                FloAction("Next",id:"test-next",enabled:!method.isEmpty) {step=2}
            } else {
                ScrollView {
                    VStack(spacing:13) {
                        VStack(spacing:6) {
                            Text("Test result").font(.caption).foregroundStyle(.secondary)
                            Picker("Your reading",selection:$result) {
                                Text("Choose reading").tag("")
                                ForEach(["Positive","Negative","Unclear","Other"],id:\.self){Text($0).tag($0)}
                            }.accessibilityIdentifier("test-reading")
                        }.frame(maxWidth:.infinity).padding(8).background(Color.quiet,in:RoundedRectangle(cornerRadius:12))
                        if method=="Strip" {
                            Text("Test line        Control line").font(.caption)
                            strip(tone:color).frame(height:24)
                            Slider(value:$color,in:0...1,step:0.01).tint(Color(rose:0x99325b))
                                .accessibilityLabel("Recorded shade")
                            Text("Match the shade you see").font(.callout)
                        }
                        Button("How to record a result") {help=true}.font(.subheadline)
                        Text("Record your own reading. This journal does not interpret a test or predict ovulation.").font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }
                }
                FloAction("Done",id:"test-save",enabled:!result.isEmpty) {
                    values.append(.init(id:UUID(),device:method,reading:result,intensity:method=="Strip" ? color:nil))
                    commit(values)
                    dismiss()
                }
            }
        }.padding(.horizontal,16).padding(.vertical,15)
            .alert("Recording a result",isPresented:$help) { Button("OK",role:.cancel){} }
                message:{Text("Use the instructions that came with your test. The slider records a visual note only. Choose Unclear to leave the reading undecided.")}
    }
    private func strip(tone:Double?) -> some View {
        GeometryReader { proxy in
            HStack(spacing:0) {
                Rectangle().fill(.white).frame(width:proxy.size.width*0.44).overlay(Image(systemName:"arrow.left").foregroundStyle(.black))
                Rectangle().fill(Color(rose:0x7a174a).opacity(tone ?? 0)).frame(width:proxy.size.width*0.022)
                Color.white.frame(width:proxy.size.width*0.08)
                Rectangle().fill(Color(rose:0x7a174a)).frame(width:proxy.size.width*0.022)
                Color.white.frame(width:proxy.size.width*0.06)
                Color.lagoon
            }.shadow(color:.black.opacity(0.12),radius:3,y:2)
        }.accessibilityHidden(true)
    }
}
