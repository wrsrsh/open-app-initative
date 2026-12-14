import SwiftUI
import AVFoundation

@main
struct OpenChantlings: App {
    @State private var conductor = Conductor()

    var body: some Scene {
        WindowGroup {
            Clearing(conductor:conductor)
                .preferredColorScheme(.dark)
                .tint(Color(red:1,green:0.75,blue:0.41))
        }
    }
}

struct Clearing: View {
    @Bindable var conductor: Conductor
    @State private var intro = true
    @State private var discard = false
    @State private var focused = false
    @State private var controlsY: CGFloat?
    @State private var folded = false
    private var closeUp: Bool { focused && conductor.current != nil }
    private var compactControls: Bool {
        folded && !conductor.recording && !conductor.keyboard && !conductor.listening
    }
    @Environment(\.accessibilityReduceMotion) private var systemReduced
    @Environment(\.scenePhase) private var phase
    private var reduced: Bool { systemReduced || conductor.settings.reduced }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            GroveStage(conductor:conductor,reduced:reduced,intro:intro,closeUp:closeUp,
                       controlsY:conductor.keyboard || conductor.current != nil ? controlsY : nil)
                .ignoresSafeArea()
            if intro {
                StageIntro {
                    withAnimation(reduced ? nil : .easeOut(duration:0.62)) { intro = false }
                }.ignoresSafeArea().transition(.opacity)
            } else if closeUp, let take = conductor.current {
                stagePlayback(take)
            } else {
                VStack(spacing:8) {
                    header
                    if let estimate = conductor.estimate, conductor.listening {
                        PitchLabel(estimate:estimate)
                    }
                    if conductor.interruption {
                        Text("Audio paused. Tap to play again.").font(.footnote.weight(.medium))
                            .padding(10).background(.ultraThinMaterial,in:Capsule()).allowsHitTesting(false)
                    }
                    Spacer()
                    if let take = conductor.current {
                        ReplayBar(conductor:conductor,take:take)
                            .onGeometryChange(for:CGFloat.self) { $0.frame(in:.global).minY } action: { controlsY = $0 }
                    } else {
                        if conductor.keyboard {
                            keyboard.onGeometryChange(for:CGFloat.self) { $0.frame(in:.global).minY } action: { controlsY = $0 }
                        }
                        if compactControls {
                            icon("chevron.up","Show controls") { setFolded(false) }
                        } else { transport }
                    }
                }
                .frame(maxWidth:580)
                .padding(.horizontal,15)
                .padding(.vertical,4)
            }
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .sheet(item:$conductor.panel) { panel in
            switch panel {
            case .choir: EnsemblePanel(conductor:conductor)
            case .library: PerformancesList(conductor:conductor)
            case .laboratory: PitchPanel(conductor:conductor)
            }
        }
        .alert("The clearing",isPresented:Binding(get:{conductor.message != nil},set:{if !$0 { conductor.message = nil }})) {
            Button("OK") { conductor.message = nil }
        } message: { Text(conductor.message ?? "") }
        .confirmationDialog("Discard this performance?",isPresented:$discard,titleVisibility:.visible) {
            Button("Discard",role:.destructive) { conductor.leaveReview() }
            Button("Cancel",role:.cancel) {}
        }
        .task {
            while !Task.isCancelled {
                conductor.tick()
                do { try await Task.sleep(for:.milliseconds(24)) } catch { return }
            }
        }
        .onChange(of:conductor.current?.id) { _,_ in focused = false }
        .onChange(of:phase) { _,value in
            if value == .background { conductor.suspend(background:true) }
            if value == .active { conductor.resume() }
        }
        .onReceive(NotificationCenter.default.publisher(for:AVAudioSession.interruptionNotification)) { note in
            if (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? NSNumber)?.uintValue == AVAudioSession.InterruptionType.began.rawValue {
                conductor.suspend()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for:AVAudioSession.routeChangeNotification)) { note in
            if (note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? NSNumber)?.uintValue == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue {
                conductor.suspend()
            }
        }
    }

    private func setFolded(_ value: Bool) {
        withAnimation(reduced ? nil : .easeOut(duration:0.22)) { folded = value }
    }

    private func stagePlayback(_ take: Performance) -> some View {
        VStack {
            HStack {
                Button { focused = false } label: {
                    ZStack {
                        Circle().stroke(.white.opacity(0.34),lineWidth:1.5)
                        Circle().trim(from:0,to:min(1,conductor.elapsed/take.duration))
                            .stroke(.white,style:StrokeStyle(lineWidth:2,lineCap:.round))
                            .rotationEffect(.degrees(-90))
                        Image(systemName:"arrow.down.right.and.arrow.up.left")
                            .font(.system(size:11,weight:.bold))
                    }
                    .frame(width:24,height:24).frame(width:45,height:45)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel("Exit full screen")
                .accessibilityIdentifier("replay-exit")
                Spacer()
            }
            Spacer()
            HStack {
                Spacer()
                Button {
                    if conductor.playing { conductor.pause() } else { conductor.play() }
                } label: {
                    Image(systemName:conductor.playing ? "pause.fill" : "play.fill")
                        .font(.system(size:17,weight:.semibold)).frame(width:48,height:48)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(conductor.playing ? "Pause" : "Play")
                .accessibilityIdentifier("replay-full-toggle")
            }
        }
        .buttonStyle(.plain).foregroundStyle(.white)
        .padding(.horizontal,11).padding(.vertical,4)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance:38).onEnded { movement in
            if movement.translation.height > 90 { focused = false }
        })
    }

    private var header: some View {
        HStack {
            if conductor.current != nil {
                icon("chevron.backward","Back") {
                    if conductor.reviewing { discard = true } else { conductor.leaveReview() }
                }
                Spacer()
                Text(conductor.current?.title ?? "").font(.system(.headline,design:.serif)).lineLimit(1)
                Spacer()
                icon("arrow.up.left.and.arrow.down.right","Full screen") { focused = true }
                icon(conductor.playing ? "pause" : "play","Playback") {
                    if conductor.playing { conductor.pause() } else { conductor.play() }
                }
            } else {
                icon("circle.hexagongrid.fill","Ensemble") { conductor.panel = .choir }
                Spacer()
                if conductor.recording {
                    HStack(spacing:6) {
                        Circle().fill(.red).frame(width:9,height:9)
                        Text(format(conductor.elapsed)).font(.body.monospacedDigit())
                    }.padding(8).background(.black.opacity(0.6),in:Capsule())
                    Button("Cancel") { conductor.discardRecording() }.font(.footnote)
                } else if let tempo = conductor.tempo {
                    Button("\(tempo) BPM  ×") { conductor.clearNotes() }
                        .font(.footnote.weight(.medium)).accessibilityIdentifier("beat-stop")
                }
                Spacer()
                icon(conductor.recording ? "stop.circle.fill" : "video",conductor.recording ? "Stop" : "Record",
                     color:conductor.recording ? .red : .white) {
                    if conductor.recording { conductor.finishRecording() } else { conductor.startRecording() }
                }
            }
        }
        .frame(height:43)
    }

    private func format(_ time: Double) -> String { String(format:"%d:%02d",Int(time)/60,Int(time)%60) }

    private func icon(_ name: String,_ label: String,color: Color = .white,action: @escaping () -> Void) -> some View {
        Button(action:action) {
            Image(systemName:name)
                .font(.system(size:23,weight:.medium))
                .frame(width:45,height:43)
                .foregroundStyle(color)
                .shadow(color:.black,radius:3)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityLabel(label).accessibilityIdentifier("stage-"+label)
    }

    private var transport: some View {
        HStack(spacing:10) {
            icon("music.note.list","Takes") { conductor.panel = .library }
                .disabled(conductor.recording)
            icon("pianokeys","Keyboard",color:conductor.keyboard ? .orange : .white) {
                conductor.clearNotes()
                withAnimation(reduced ? nil : .snappy) { conductor.keyboard.toggle() }
            }
            icon(conductor.listening ? "mic.fill" : "mic","Sing",color:conductor.listening ? .red : .white) {
                Task { await conductor.sing() }
            }.disabled(conductor.requesting)
            icon(conductor.settings.latch ? "lock.fill" : "lock.open","Hold",color:conductor.settings.latch ? .orange : .white) {
                conductor.preference { $0.latch.toggle() }
            }
            if !conductor.recording && !conductor.keyboard && !conductor.listening {
                icon("chevron.down","Hide controls") { setFolded(true) }
            }
        }
        .padding(.horizontal,10)
        .background(.black.opacity(0.37),in:Capsule())
    }

    private var keyboard: some View {
        VStack(spacing:6) {
            HStack {
                Button { conductor.shiftKeyboard(by:-1) } label: {
                    Image(systemName:"minus.circle")
                }.accessibilityLabel("Lower octave").accessibilityIdentifier("octave-down")
                    .disabled(conductor.settings.octave == 2)
                Text("Octave \(conductor.settings.octave)").font(.footnote.weight(.semibold))
                Button { conductor.shiftKeyboard(by:1) } label: {
                    Image(systemName:"plus.circle")
                }.accessibilityLabel("Higher octave").accessibilityIdentifier("octave-up")
                    .disabled(conductor.settings.octave == 6)
                Spacer()
                Button("Release") { conductor.clearNotes() }.font(.footnote.bold()).accessibilityIdentifier("release-keys")
            }.padding(.horizontal,11)
            GroveKeyboard(conductor:conductor)
        }.padding(8).background(.black.opacity(0.56),in:RoundedRectangle(cornerRadius:21))
    }
}

private struct EnsemblePanel: View {
    let conductor: Conductor
    var body: some View {
        NavigationStack {
            Form {
                Section("Singers") {
                    ForEach(Singer.voices) { singer in
                        HStack(spacing:14) {
                            Button { conductor.preference { $0.toggle(singer) } } label: {
                                let enabled = conductor.settings.enabled(singer)
                                Image(systemName:enabled ? "speaker.wave.2.fill" : "speaker.slash")
                                    .foregroundStyle(singer.glow).frame(width:27,height:41)
                            }
                            .buttonStyle(.plain).accessibilityLabel("Toggle "+singer.name)
                            .accessibilityIdentifier("toggle-"+singer.name)
                            VStack(alignment:.leading) {
                                Text(singer.name).font(.system(.headline,design:.serif))
                                Text(singer.description).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button {
                                conductor.preference {
                                    $0.lead = singer
                                    if !$0.enabled(singer) { $0.toggle(singer) }
                                }
                            } label: {
                                Text(conductor.settings.lead == singer ? "Lead" : "Set lead")
                                    .font(.caption.weight(.semibold)).padding(9)
                                    .background(singer.glow.opacity(conductor.settings.lead == singer ? 0.29 : 0.07),in:Capsule())
                            }
                            .buttonStyle(.plain).accessibilityIdentifier("lead-"+singer.name)
                        }
                    }
                }
                Section("Harmony") {
                    Picker("Arrangement",selection:setting(\.harmony)) {
                        ForEach(Arrangement.allCases,id:\.self) { style in Text(style.rawValue).tag(style) }
                    }.pickerStyle(.segmented)
                    Toggle("Tune to nearest note",isOn:setting(\.quantize))
                    Toggle("Hold notes after touch",isOn:setting(\.latch))
                }
                Section("Performance") {
                    Toggle("Mute sound",isOn:setting(\.muted)).accessibilityIdentifier("sound-mute")
                    Slider(value:setting(\.volume),in:0...1).accessibilityLabel("Choir volume")
                    Toggle("Reduce motion",isOn:setting(\.reduced)).accessibilityIdentifier("motion-reduce")
                }
                Section("Getting started") {
                    Text("Touch two singers at once or hold notes with the lock. Tap Pip, the little seed drum, at a steady tempo to start a beat. Tap again to stop.")
                    Text("Choose the microphone to sing. Headphones help keep the choir out of your microphone. Recordings keep only note changes, timing and vocal expression.")
                }.font(.subheadline)
            }
            .navigationTitle("Ensemble").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) {
                    Button("Pitch check") { conductor.panel = .laboratory }.accessibilityIdentifier("pitch-lab")
                        .disabled(conductor.recording)
                }
                ToolbarItem(placement:.confirmationAction) {
                    Button("Done") { conductor.panel = nil }.accessibilityIdentifier("ensemble-done")
                }
            }
        }
        .presentationDetents([.large])
    }

    private func setting<Value>(_ path: WritableKeyPath<ChoirPreferences,Value>) -> Binding<Value> {
        Binding(get:{ conductor.settings[keyPath:path] },set:{ value in conductor.preference { $0[keyPath:path] = value } })
    }
}

private struct PitchLabel: View {
    let estimate: PitchEstimate
    var body: some View {
        HStack(spacing:10) {
            Text(estimate.name).font(.title3.weight(.medium))
            Text("\(Int(estimate.frequency.rounded())) Hz")
            Text("\(Int(estimate.confidence*100))%").foregroundStyle(.secondary)
        }
        .font(.subheadline.monospacedDigit()).padding(.horizontal,14).padding(.vertical,8)
        .background(.black.opacity(0.61),in:Capsule())
        .accessibilityElement(children:.ignore)
        .accessibilityLabel("\(estimate.name), \(Int(estimate.frequency.rounded())) hertz, \(Int(estimate.confidence*100)) percent confidence")
        .accessibilityIdentifier("pitch-reading")
    }
}

private struct PitchPanel: View {
    let conductor: Conductor
    var body: some View {
        NavigationStack {
            VStack(spacing:27) {
                Image(systemName:"waveform.path").font(.system(size:54)).foregroundStyle(.orange)
                if let input = conductor.estimate { PitchLabel(estimate:input) }
                else { Text("Quiet").font(.title3).foregroundStyle(.secondary).accessibilityIdentifier("pitch-quiet") }
                HStack {
                    Button("A3") { conductor.performCheck(220) }
                    Button("A4") { conductor.performCheck(440) }
                    Button("Silence") { conductor.performCheck(nil) }
                }.buttonStyle(.bordered)
                Text("A reference tone goes through the same pitch detector used for singing. The percentage shows detection confidence. No microphone access is needed.")
                    .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }.padding(28)
            .navigationTitle("Pitch check").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                Button("Done") { conductor.panel = nil }.accessibilityIdentifier("pitch-done")
            }
        }
        .presentationDetents([.medium,.large])
        .onDisappear { conductor.clearNotes() }
    }
}
