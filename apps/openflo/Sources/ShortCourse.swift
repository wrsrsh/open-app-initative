import SwiftUI
import AVFoundation

struct JournalEpisode: Identifiable, Decodable {
    let id:String
    let seconds:Int
    let title:String
    let heads:[String]
    let lines:[String]
    var duration: Double {Double(seconds)}
    var video: URL? {Bundle.main.url(forResource:id,withExtension:"mp4")}
    func caption(_ time:Double)->String {
        guard !lines.isEmpty,seconds>0 else{return ""}
        let index=Int(max(0,time)/duration*Double(lines.count))
        return lines[min(lines.count-1,index)]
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
        let fraction=(journal.prefs.lessonProgress?[episode.id] ?? 0)/episode.duration
        let finished=journal.prefs.finished.contains(episode.id)
        HStack(spacing:14) {
            ZStack(alignment:.bottomLeading) {
                JournalCover(item:JournalLesson.all[index%JournalLesson.all.count]).frame(width:66,height:79)
                    .overlay(Color.black.opacity(0.31))
                    .overlay(Image(systemName:finished ? "checkmark.circle.fill":"play.fill").font(.title2).foregroundStyle(.white))
                Text("00:\(episode.seconds)").font(.system(size:10,weight:.bold)).foregroundStyle(.white)
                    .padding(5).padding(.bottom,3)
                Rectangle().fill(Color.rose).frame(width:66*min(1,finished ? 1:fraction),height:4)
            }.clipShape(.rect(cornerRadius:8))
            VStack(alignment:.leading,spacing:5) {
                Text(index==0 ? episode.title:"Episode \(index). \(episode.title)").font(.headline)
                Text(finished ? "Watched":fraction>0 ? "Resume from \(Int(fraction*episode.duration)) sec":episode.lines[0])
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

struct EpisodePlayer:View {
    @EnvironmentObject private var journal:Journal
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    let episode:JournalEpisode
    @State private var player=AVPlayer()
    @State private var observer:Any?
    @State private var stamp=0.0
    @State private var drag:Double?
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
    private func clock(_ seconds:Double)->String {
        let n=Int(max(0,seconds))
        return String(format:"%02d:%02d",n/60,n%60)
    }
    private func save() {
        guard active,ready, !failed, !journal.blocked else{return}
        var profile=journal.prefs
        var values=profile.lessonProgress ?? [:]
        if completed {
            values[episode.id]=0
            profile.finished.insert(episode.id)
        } else {values[episode.id]=min(stamp,episode.duration)}
        profile.lessonProgress=values
        journal.prefs=profile
    }
    private func end() {
        save()
        active=false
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
            let resume=journal.prefs.lessonProgress?[episode.id] ?? 0
            if resume>0 && resume<episode.duration-0.15 {
                await player.seek(to:CMTime(seconds:resume,preferredTimescale:600),toleranceBefore:.zero,toleranceAfter:.zero)
                stamp=resume
            }
            guard !Task.isCancelled,active else{return}
            observer=player.addPeriodicTimeObserver(forInterval:CMTime(value:1,timescale:8),queue:.main){ time in
                guard active, drag==nil, time.seconds.isFinite else{return}
                stamp=max(0,time.seconds)
                if player.currentItem?.status == .failed {failed=true;playing=false}
                if !completed && stamp>=episode.duration-0.06 {
                    completed=true
                    playing=false
                    controls=true
                    save()
                }
            }
            ready=true
            if phase == .active { player.play();playing=true;hiddenToken+=1 }
        } catch {if !Task.isCancelled {failed=true}}
    }
    private func toggle() {
        if completed {
            player.seek(to:.zero)
            completed=false
            stamp=0
        }
        if playing {player.pause()} else {player.play()}
        playing.toggle()
        controls=true
        hiddenToken+=1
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
                } description: {Text("You can still read the full lesson here.")}
                actions:{ Button("Read transcript"){transcript=true}.buttonStyle(.borderedProminent) }
                .accessibilityIdentifier("lesson-unavailable")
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
                    if ready {
                        CircleButton(muted ? "speaker.slash.fill":"speaker.wave.2.fill",muted ? "Unmute":"Mute",id:"lesson-mute"){
                            muted.toggle();player.isMuted=muted;hiddenToken+=1
                        }
                    }
                }
                Spacer()
                if ready && !failed {
                    if captions {
                        Text(episode.caption(position)).font(.system(size:17,weight:.semibold))
                            .multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true)
                            .padding(8).background(.black.opacity(0.76),in:.rect(cornerRadius:5))
                            .accessibilityIdentifier("lesson-caption").padding(.horizontal,12)
                    }
                    if controls {
                        Slider(value:Binding(get:{position},set:{drag=$0}),in:0...episode.duration,onEditingChanged:{editing in
                            if editing {player.pause()}
                            else if let drag {
                                stamp=drag;completed=false
                                player.seek(to:CMTime(seconds:drag,preferredTimescale:600),toleranceBefore:.zero,toleranceAfter:.zero)
                                if playing {player.play()}
                                self.drag=nil;hiddenToken+=1
                            }
                        }).tint(.white).accessibilityLabel("Playback position").accessibilityIdentifier("lesson-slider")
                        HStack {
                            Text("\(clock(position)) / \(clock(episode.duration))").font(.footnote.monospacedDigit())
                                .accessibilityIdentifier("lesson-position")
                            Spacer()
                            CircleButton(captions ? "captions.bubble.fill":"captions.bubble","Captions",id:"lesson-captions"){
                                captions.toggle();hiddenToken+=1
                            }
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
        .task(id:hiddenToken) {
            guard playing,controls,!UIAccessibility.isVoiceOverRunning else{return}
            do {try await Task.sleep(for:.seconds(5));if playing && drag==nil { controls=false }} catch {}
        }
        .onChange(of:phase) {_,new in if new != .active {player.pause();playing=false;controls=true;save()} }
        .onDisappear {end()}
        .sheet(isPresented:$transcript) {
            NavigationStack {
                List {ForEach(episode.lines.indices,id:\.self){ i in
                    Section(i<episode.heads.count ? episode.heads[i]:"Lesson"){Text(episode.lines[i])}
                }}.navigationTitle("Transcript").toolbar {ToolbarItem(placement:.cancellationAction){CloseFlo(id:"transcript-close")}}
            }
        }
    }
}
