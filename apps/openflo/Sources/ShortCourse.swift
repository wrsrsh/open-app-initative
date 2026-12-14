import SwiftUI
import AVFoundation

struct JournalEpisode: Identifiable, Decodable {
    let id:String
    let seconds:Int
    let title:String
    let heads:[String]
    let lines:[String]
    var timeline: LessonTimeline { LessonTimeline(seconds: seconds, sectionCount: lines.count) }
    var duration: Double { timeline.duration }
    var video: URL? {Bundle.main.url(forResource:id,withExtension:"mp4")}
    func caption(_ time:Double)->String {
        guard let index = timeline.section(at: time) else { return "" }
        return lines[index]
    }
    static let catalog:[JournalEpisode] = {
        guard let url=Bundle.main.url(forResource:"Lessons",withExtension:"json"),
              let bytes=try? Data(contentsOf:url),
              let result=try? JSONDecoder().decode([JournalEpisode].self,from:bytes) else{return []}
        return result.filter{$0.seconds>0 && !$0.lines.isEmpty}
    }()
}

struct CourseRow:View {
    @EnvironmentObject var journal:Journal
    let episode:JournalEpisode
    let index:Int
    var body:some View {
        let saved = journal.prefs.lessonBookmark(episode.id, in: episode.timeline)
        let finished = saved.watched && saved.position == 0
        let fraction = finished ? 1 : saved.position / episode.duration
        HStack(spacing:14) {
            ZStack(alignment:.bottomLeading) {
                JournalCover(item:JournalLesson.all[index%JournalLesson.all.count]).frame(width:66,height:79)
                    .overlay(Color.black.opacity(0.31))
                    .overlay(Image(systemName:finished ? "checkmark.circle.fill":"play.fill").font(.title2).foregroundStyle(.white))
                Text(episode.timeline.clock(episode.duration)).font(.system(size:10,weight:.bold)).foregroundStyle(.white)
                    .padding(5).padding(.bottom,3)
                Rectangle().fill(Color.rose).frame(width:66*min(1,fraction),height:4)
            }.clipShape(.rect(cornerRadius:8))
            VStack(alignment:.leading,spacing:5) {
                Text(index==0 ? episode.title:"Episode \(index). \(episode.title)").font(.headline)
                Text(fraction > 0 ? saved.label(in: episode.timeline) : episode.lines[0])
                    .font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
            }.multilineTextAlignment(.leading)
            Spacer()
        }.contentShape(Rectangle())
    }
}

final class CourseLayer:UIView {
    override class var layerClass:AnyClass { AVPlayerLayer.self }
    var video:AVPlayerLayer {layer as! AVPlayerLayer}
}
struct CourseMovie:UIViewRepresentable {
    let model:AVPlayer
    func makeUIView(context:Context)->CourseLayer {
        let view=CourseLayer()
        view.backgroundColor = .black
        view.video.videoGravity = .resizeAspect
        view.video.player=model
        return view
    }
    func updateUIView(_ view:CourseLayer,context:Context) {}
    static func dismantleUIView(_ view:CourseLayer,coordinator:Void) {view.video.player=nil}
}

private struct EpisodeTranscript: View {
    let episode: JournalEpisode
    let position: Double
    let canSeek: Bool
    let jump: (Double) -> Void

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text(episode.title).font(.headline)
                    Text(canSeek
                         ? "Choose a section to go there. Playback will stay paused."
                         : "The video is unavailable. You can still read each section.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                ForEach(episode.lines.indices, id: \.self) { index in
                    let heading = episode.heads.indices.contains(index) ? episode.heads[index] : "Lesson"
                    let line = episode.lines[index]
                    if canSeek, let start = episode.timeline.start(of: index) {
                        let current = episode.timeline.section(at: position) == index
                        Button { jump(start) } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(alignment: .firstTextBaseline) {
                                    Text(episode.timeline.clock(start)).monospacedDigit()
                                    Text(heading).fontWeight(.semibold)
                                    Spacer(minLength: 0)
                                    Image(systemName: current ? "waveform" : "arrow.up.right")
                                        .accessibilityHidden(true)
                                }.foregroundStyle(Color.journalBlue)
                                Text(line).foregroundStyle(.primary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .padding(.vertical, 6).contentShape(.rect)
                        }
                        .buttonStyle(.plain).selectedTrait(current)
                        .accessibilityLabel(heading + ". " + line)
                        .accessibilityValue(episode.timeline.clock(start))
                        .accessibilityHint("Moves to this section and leaves playback paused")
                        .accessibilityIdentifier("transcript-jump-\(index)")
                    } else {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(heading).font(.headline)
                            Text(line).fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("transcript-line-\(index)")
                    }
                }
            }
            .navigationTitle("Transcript")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { CloseFlo(id: "transcript-close") } }
        }
    }
}

struct EpisodePlayer:View {
    @EnvironmentObject private var journal:Journal
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    let episode:JournalEpisode
    @State private var player=AVPlayer()
    @State private var observer:Any?
    @State private var stamp=0.0
    @State private var drag:Double?
    @State private var seekTarget: Double?
    @State private var ready=false
    @State private var failed=false
    @State private var playing=false
    @State private var captions=true
    @State private var muted=false
    @State private var controls=true
    @State private var hiddenToken=0
    @State private var active=false
    @State private var completed=false
    @State private var transcript=false
    private var position:Double {drag ?? stamp}
    private func clock(_ seconds: Double) -> String { episode.timeline.clock(seconds) }
    private func save() {
        guard active,ready, !failed, !journal.blocked else{return}
        var profile=journal.prefs
        profile.rememberLesson(episode.id, in: episode.timeline, time: stamp, completed: completed)
        journal.prefs=profile
    }
    private func end() {
        save()
        active=false
        seekTarget = nil
        if let observer {player.removeTimeObserver(observer);self.observer=nil}
        player.pause()
        player.replaceCurrentItem(with:nil)
    }
    private func start() async {
        active=true
        guard let url=episode.video, !(journal.testing && ProcessInfo.processInfo.arguments.contains("-missing-lesson")) else {
            failed=true;return
        }
        do {
            let asset=AVURLAsset(url:url)
            if journal.testing && ProcessInfo.processInfo.arguments.contains("-slow-materials") {
                try await Task.sleep(for:.seconds(2.3))
            }
            let playable=try await asset.load(.isPlayable)
            guard !Task.isCancelled,active else{return}
            guard playable else {failed=true;return}
            let item=AVPlayerItem(asset:asset)
            player.replaceCurrentItem(with:item)
            player.isMuted=muted
            let resume = journal.prefs.lessonBookmark(episode.id, in: episode.timeline).position
            if resume > 0 {
                let restored = await player.seek(to: CMTime(seconds: resume, preferredTimescale: 600),
                                                 toleranceBefore: .zero, toleranceAfter: .zero)
                guard !Task.isCancelled, active else { return }
                guard restored else { failed = true; return }
                stamp = resume
            }
            guard !Task.isCancelled,active else{return}
            observer=player.addPeriodicTimeObserver(forInterval:CMTime(value:1,timescale:8),queue:.main){ time in
                guard active, drag == nil, seekTarget == nil, time.seconds.isFinite else { return }
                if player.currentItem?.status == .failed { failed = true; playing = false; return }
                guard playing else { return }
                stamp = episode.timeline.clamp(time.seconds)
                if stamp >= episode.duration - 0.06 { finishPlayback() }
            }
            ready=true
            if phase == .active { player.play();playing=true;hiddenToken+=1 }
        } catch {if !Task.isCancelled {failed=true}}
    }
    private func finishPlayback() {
        guard active, ready, !failed, !completed, drag == nil, seekTarget == nil else { return }
        stamp = episode.duration
        completed = true
        playing = false
        controls = true
        save()
    }

    private func move(to time: Double, resume: Bool) {
        guard active, ready, !failed else { return }
        player.pause()
        drag = nil
        controls = true
        hiddenToken += 1
        stamp = episode.timeline.clamp(time)
        seekTarget = stamp
        completed = false
        playing = resume && phase == .active
    }

    // Slider, replay and transcript share one cancellable seek. Ignore observer
    // callbacks from the previous position until the requested frame is ready.
    private func performSeek() async {
        guard let target = seekTarget, active else { return }
        let done = await player.seek(to: CMTime(seconds: target, preferredTimescale: 600),
                                     toleranceBefore: .zero, toleranceAfter: .zero)
        guard !Task.isCancelled, active, seekTarget == target else { return }
        seekTarget = nil
        guard done else { failed = true; playing = false; return }
        stamp = target
        if stamp >= episode.duration - 0.06 {
            finishPlayback()
            return
        } else if playing, phase == .active {
            player.play()
        }
        save()
    }

    private func toggle() {
        if completed { move(to: 0, resume: true); return }
        playing.toggle()
        if !playing { player.pause(); save() }
        else if seekTarget == nil { player.play() }
        controls = true
        hiddenToken += 1
    }
    var body:some View {
        ZStack {
            Color.black.ignoresSafeArea()
            CourseMovie(model:player).accessibilityHidden(true)
            Color.clear.contentShape(.rect).onTapGesture {
                controls.toggle();hiddenToken+=1
            }
            if failed {
                ContentUnavailableView {
                    Label("Lesson unavailable",systemImage:"video.slash")
                        .accessibilityIdentifier("lesson-unavailable")
                } description: {Text("You can still read the full lesson here.")}
                actions:{
                    Button("Read transcript"){transcript=true}.buttonStyle(.borderedProminent)
                        .accessibilityIdentifier("transcript-read")
                }
            } else if !ready { ProgressView().tint(.white).accessibilityIdentifier("lesson-loading") }
            else if controls {
                Button(action:toggle) {
                    Image(systemName:completed ? "arrow.counterclockwise":playing ? "pause.fill":"play.fill")
                        .font(.system(size:25,weight:.bold)).foregroundStyle(.black)
                        .frame(width:68,height:68).background(.white,in:Circle())
                }.accessibilityLabel(completed ? "Replay":playing ? "Pause":"Play")
                    .accessibilityIdentifier("lesson-toggle")
            }
            VStack(spacing:10) {
                HStack {
                    CircleButton("xmark","Close",id:"lesson-close"){end();dismiss()}
                    Spacer()
                    if !failed {
                        CircleButton(muted ? "speaker.slash.fill":"speaker.wave.2.fill",muted ? "Unmute":"Mute",id:"lesson-mute"){
                            muted.toggle();player.isMuted=muted;hiddenToken+=1
                        }.accessibilityValue(muted ? "Muted" : "Sound on")
                    }
                }
                Spacer()
                if ready && !failed {
                    if captions {
                        Text(episode.caption(position)).font(.body.weight(.semibold))
                            .multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true)
                            .padding(8).background(.black.opacity(0.76),in:.rect(cornerRadius:5))
                            .accessibilityIdentifier("lesson-caption").padding(.horizontal,12)
                    }
                    if controls {
                        Slider(value:Binding(get:{position},set:{drag=$0}),in:0...episode.duration,onEditingChanged:{editing in
                            if editing {player.pause()}
                            else if let drag {
                                move(to: drag, resume: playing)
                            }
                        }).tint(.white).accessibilityLabel("Playback position")
                            .accessibilityValue("\(clock(position)) of \(clock(episode.duration))")
                            .accessibilityIdentifier("lesson-slider")
                        HStack {
                            Text("\(clock(position)) / \(clock(episode.duration))").font(.footnote.monospacedDigit())
                                .accessibilityIdentifier("lesson-position")
                            Spacer()
                            CircleButton(captions ? "captions.bubble.fill":"captions.bubble","Captions",id:"lesson-captions"){
                                captions.toggle();hiddenToken+=1
                            }.accessibilityValue(captions ? "On" : "Off")
                            CircleButton("text.alignleft","Transcript",id:"lesson-text"){
                                player.pause();playing=false;transcript=true
                            }
                        }
                    }
                }
            }.padding(.horizontal,16).padding(.bottom,12).foregroundStyle(.white)
        }
        .preferredColorScheme(.dark)
        .task {await start()}
        .task(id: seekTarget) { await performSeek() }
        .onReceive(NotificationCenter.default.publisher(for: AVPlayerItem.didPlayToEndTimeNotification)) { note in
            guard let item = note.object as? AVPlayerItem, item === player.currentItem, playing else { return }
            finishPlayback()
        }
        .task(id:hiddenToken) {
            guard playing,controls,!UIAccessibility.isVoiceOverRunning else{return}
            do {try await Task.sleep(for:.seconds(5));if playing && drag==nil { controls=false }} catch {}
        }
        .onChange(of:phase) {_,new in if new != .active {player.pause();playing=false;controls=true;save()} }
        .onDisappear {end()}
        .sheet(isPresented:$transcript) {
            EpisodeTranscript(episode: episode, position: position, canSeek: ready && !failed) { time in
                move(to: time, resume: false)
                transcript = false
            }
        }
    }
}
