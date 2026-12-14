import SwiftUI

struct ReplayBar: View {
    let conductor: Conductor
    let take: Performance
    @State private var confirmDelete = false
    @State private var showingMovie = false
    @State private var output: URL?
    @State private var failure: String?

    var body: some View {
        VStack(spacing:10) {
            Canvas { context,size in
                for column in 0..<96 {
                    let time = Double(column)*take.duration/96
                    let frame = take.frame(at:time)
                    var magnitude = 0.0, voice = Singer.sola
                    for singer in Singer.voices where frame.gain[singer.rawValue] > magnitude {
                        voice = singer
                        magnitude = frame.gain[singer.rawValue]
                    }
                    if frame.beat != take.frame(at:max(0,time-0.09)).beat { magnitude = 1; voice = .pip }
                    let h = max(2,magnitude*size.height)
                    let bar = CGRect(x:CGFloat(column)*size.width/96,y:(size.height-h)/2,width:size.width/132,height:h)
                    context.fill(Path(roundedRect:bar,cornerRadius:1.2),with:.color(voice.glow.opacity(time < conductor.elapsed ? 1 : 0.45)))
                }
            }.frame(height:32)
            HStack {
                Button { if conductor.playing { conductor.pause() } else { conductor.play() } } label: {
                    Image(systemName:conductor.playing ? "pause.fill" : "play.fill").frame(width:32,height:33)
                }
                .accessibilityLabel(conductor.playing ? "Pause" : "Play")
                .accessibilityIdentifier("replay-toggle")
                Slider(value:Binding(get:{conductor.elapsed},set:{conductor.seek($0)}),in:0...take.duration)
                    .accessibilityLabel("Position").accessibilityIdentifier("replay-position")
                Text(String(format:"%.1f / %.1f",conductor.elapsed,take.duration))
                    .font(.caption.monospacedDigit())
            }
            if conductor.reviewing {
                HStack {
                    Button("Discard",role:.destructive) { confirmDelete = true }.accessibilityIdentifier("take-discard")
                    Spacer()
                    Button("Keep performance") { conductor.keep() }
                        .buttonStyle(.borderedProminent).accessibilityIdentifier("take-keep")
                }
            } else {
                HStack(spacing:16) {
                    Button(role:.destructive) { confirmDelete = true } label: {
                        Image(systemName:"trash").frame(width:36,height:35)
                    }.accessibilityLabel("Delete take").accessibilityIdentifier("take-delete")
                    Spacer()
                    Button {
                        conductor.pause()
                        showingMovie = true
                    } label: {
                        Image(systemName:"film").frame(width:36,height:35)
                    }
                    .accessibilityLabel("Make a video")
                    .accessibilityIdentifier("take-movie")
                    if let output {
                        ShareLink(item:output) { Label("WAV",systemImage:"square.and.arrow.up") }
                            .accessibilityIdentifier("take-wave")
                    } else if failure == nil { ProgressView() }
                    Button("Done") { conductor.leaveReview() }.buttonStyle(.bordered)
                        .accessibilityIdentifier("take-done")
                }
            }
            if let failure { Text(failure).font(.footnote).foregroundStyle(.red) }
        }
        .padding(15)
        .background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:22))
        .confirmationDialog(conductor.reviewing ? "Discard the new take?" : "Delete this performance?",
                            isPresented:$confirmDelete,titleVisibility:.visible) {
            Button(conductor.reviewing ? "Discard take" : "Delete take permanently",role:.destructive) {
                if conductor.reviewing { conductor.leaveReview() } else { conductor.remove(take.id) }
            }
            Button("Cancel",role:.cancel) {}
        }
        .sheet(isPresented:$showingMovie) {
            GroveTheater(take:take,quieterMotion:conductor.settings.reduced,muted:conductor.settings.muted)
        }
        .task(id:conductor.reviewing) {
            guard !conductor.reviewing else { return }
            let url = URL.temporaryDirectory.appendingPathComponent("Clearing-"+take.id.uuidString+".wav")
            let data = await Task.detached(priority:.userInitiated) { take.wave() }.value
            guard !Task.isCancelled else { return }
            do {
                guard data.count > 44 else { throw CocoaError(.fileWriteUnknown) }
                try data.write(to:url,options:.atomic)
                output = url
            } catch { failure = error.localizedDescription }
        }
        .onDisappear { if let output { try? FileManager.default.removeItem(at:output) } }
    }
}

struct PerformancesList: View {
    let conductor: Conductor
    @State private var removing: Performance?

    var body: some View {
        NavigationStack {
            Group {
                if conductor.book.takes.isEmpty {
                    ContentUnavailableView("No performances",systemImage:"music.note.list",
                                           description:Text("Use the camera button to start recording a performance."))
                } else {
                    List(conductor.book.takes) { take in
                        Button { conductor.review(take) } label: {
                            HStack(spacing:16) {
                                Image(systemName:"play.circle").font(.title)
                                VStack(alignment:.leading,spacing:4) {
                                    Text(take.title).font(.system(.headline,design:.serif)).foregroundStyle(.primary)
                                    Text(take.date.formatted(date:.abbreviated,time:.shortened)).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(String(format:"%.1fs",take.duration)).font(.body.monospacedDigit())
                            }.padding(.vertical,7)
                        }
                        .accessibilityIdentifier("take-"+take.title)
                        .swipeActions {
                            Button("Delete",role:.destructive) { removing = take }
                        }
                    }
                }
            }
            .navigationTitle("Performances")
            .toolbar { Button("Done") { conductor.panel = nil }.accessibilityIdentifier("takes-close") }
            .confirmationDialog("Delete this performance?",isPresented:Binding(get:{removing != nil},set:{if !$0 { removing = nil }})) {
                Button("Delete",role:.destructive) { if let removing { conductor.remove(removing.id) } }
                Button("Cancel",role:.cancel) { removing = nil }
            }
        }
    }
}
