import Foundation
import SwiftUI
import CryptoKit
import UniformTypeIdentifiers

/// One-way snapshot. The journal lives in the protected library catalog. Its
/// offsets are committed after the destination is re-read, never before.
struct PhotoCopyJob: Codable, Sendable, Identifiable {
    let id: UUID
    let items: [String]
    let bookmark: Data?
    let examples: Bool
    var processed=0
    var verified=0
    var done: Bool {processed==items.count}
    var directoryName: String {"OpenPhotos-" + id.uuidString}
}

private enum DirectoryWriter {
    static func digest(_ url:URL)throws->SHA256.Digest {
        let handle=try FileHandle(forReadingFrom:url)
        defer {try? handle.close()}
        var hash=SHA256()
        while let data=try handle.read(upToCount:512*1024),!data.isEmpty {hash.update(data:data)}
        return hash.finalize()
    }
    static func verifyCopy(_ source:URL,into root:URL,job:PhotoCopyJob)throws {
        let fm=FileManager.default
        let checksum=try digest(source)
        let ext=source.pathExtension.lowercased()
        guard !ext.isEmpty,ext.count<=12,ext.allSatisfy({$0.isLetter || $0.isNumber}) else {throw MediaError.unreadable}
        let filename=String(format:"Media-%06d",job.processed+1)+"."+ext
        var problem:NSError?
        var result:Result<Void,Error> = .failure(MediaError.cannotSave)
        NSFileCoordinator().coordinate(writingItemAt:root,options:[],error:&problem){ folder in
            result=Result {
                let dir=folder.appendingPathComponent(job.directoryName,isDirectory:true)
                if !fm.fileExists(atPath:dir.path) {try fm.createDirectory(at:dir,withIntermediateDirectories:false)}
                let attributes=try dir.resourceValues(forKeys:[.isSymbolicLinkKey,.isDirectoryKey])
                guard attributes.isSymbolicLink != true && attributes.isDirectory == true else {throw MediaError.cannotSave}
                let file=dir.appendingPathComponent(filename)
                if !fm.fileExists(atPath:file.path) {
                    let temporary=dir.appendingPathComponent(".in-progress-"+UUID().uuidString)
                    defer {try? fm.removeItem(at:temporary)}
                    try fm.copyItem(at:source,to:temporary)
                    guard try digest(temporary)==checksum else {throw MediaError.cannotSave}
                    try fm.moveItem(at:temporary,to:file)
                }
                let flags=try file.resourceValues(forKeys:[.isSymbolicLinkKey,.isRegularFileKey])
                guard flags.isRegularFile==true && flags.isSymbolicLink != true,
                      try digest(file)==checksum else {throw MediaError.cannotSave}
            }
        }
        if let problem {throw problem}
        try result.get()
    }
}

extension Library {
    func beginCopy(_ folder:URL?) {
        guard !copying,!visible.isEmpty,state.copyJob == nil || state.copyJob?.done == true else {return}
        do {
            var bookmark:Data?
            if let folder {
                guard folder.startAccessingSecurityScopedResource() else {throw MediaError.unavailable}
                defer {folder.stopAccessingSecurityScopedResource()}
                bookmark=try folder.bookmarkData(options:.minimalBookmark,includingResourceValuesForKeys:nil,relativeTo:nil)
            } else if !allowsSampleCopy {return}
            let job=PhotoCopyJob(id:UUID(),items:visible.map(\.id),bookmark:bookmark,examples:folder == nil)
            if change({$0.copyJob=job}) {resumeCopy()}
        } catch {message="Couldn’t open that folder. Choose another folder in Files."}
    }

    var allowsSampleCopy:Bool {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("-fixture-library") &&
            root.lastPathComponent == "FixtureLibrary" && visible.allSatisfy {$0.sample != nil}
        #else
        return false
        #endif
    }

    private func resolve(_ job:PhotoCopyJob)throws->URL {
        if let bookmark=job.bookmark {
            var stale=false
            let selected=try URL(resolvingBookmarkData:bookmark,bookmarkDataIsStale:&stale)
            guard !stale,selected.startAccessingSecurityScopedResource() else {throw MediaError.unavailable}
            return selected
        }
        guard job.examples && allowsSampleCopy else {throw MediaError.unavailable}
        return root
    }
    func resumeCopy(){
        guard !copying,let job=state.copyJob,!job.done else {return}
        copying=true
        pauseRequested=false
        Task { @MainActor in
            defer {copying=false;pauseRequested=false}
            do {
                let folder=try resolve(job)
                defer {if job.bookmark != nil {folder.stopAccessingSecurityScopedResource()}}
                while let current=state.copyJob,current.id==job.id,!current.done,!pauseRequested {
                    let id=current.items[current.processed]
                    var copied=false
                    if let item=photo(id),item.visible {
                        if job.examples {
                            // Allow a pause between local examples on very fast devices.
                            try await Task.sleep(for:.milliseconds(380))
                        }
                        guard !pauseRequested else {return}
                        let source=mediaURL(item)
                        let output=try await PhotoRenderer.shareURL(source,item:item)
                        let transfer=SharedItems(urls:[output],photoIDs:[])
                        defer {transfer.cleanUp()}
                        guard !pauseRequested else {return}
                        guard let latest=photo(id),latest.visible,latest.edit==item.edit,
                              mediaURL(latest)==source else {continue}
                        try await Task.detached(priority:.utility) {
                            try DirectoryWriter.verifyCopy(output,into:folder,job:current)
                        }.value
                        copied=true
                    }
                    guard change({state in
                        state.copyJob?.processed+=1
                        if copied {state.copyJob?.verified+=1}
                    }) else {return}
                }
            } catch {
                message="Copy paused. Check folder access and free space, then resume. If the folder moved, stop this copy and choose it again. Existing copies will be kept."
            }
        }
    }
}

struct FolderCopyControls:View {
    @Environment(Library.self) private var library
    @State private var confirm=false
    @State private var choose=false
    @State private var pause=false
    @State private var abandon=false
    @State private var problem=false

    var body:some View {
        VStack(spacing:5) {
            if let job=library.state.copyJob {
                let denominator=max(job.items.count,1)
                ProgressView(value:Double(job.processed),total:Double(denominator)).frame(maxWidth:225)
                if job.done {
                    Text("\(job.verified) copied · \(job.processed-job.verified) skipped")
                        .font(.footnote).accessibilityIdentifier("copy.verified")
                    Button("Done"){library.change{$0.copyJob=nil}}.accessibilityIdentifier("copy.done")
                } else {
                    HStack(spacing:5) {
                        let label=library.copying ? (library.pauseRequested ? "Pausing":"Copying"):"Paused"
                        Text("\(label) · \(job.processed) of \(job.items.count)").font(.footnote).foregroundStyle(.secondary)
                        if library.copying {
                            Button("Pause"){pause=true}.disabled(library.pauseRequested).accessibilityIdentifier("copy.pause")
                        } else {
                            Button("Resume"){library.resumeCopy()}.accessibilityIdentifier("copy.resume")
                            Button("Stop",role:.destructive){abandon=true}.accessibilityIdentifier("copy.stop")
                        }
                    }
                }
                if job.examples {Text("Example folder on this device").font(.caption2).foregroundStyle(.secondary)}
            } else {
                Button("Copy Library to Files") {confirm=true}
                    .accessibilityIdentifier("copy.start").disabled(library.visible.isEmpty)
            }
        }
        .font(.subheadline.weight(.medium)).buttonStyle(.borderless)
        .alert("Copy visible photos and videos?",isPresented:$confirm) {
            if library.allowsSampleCopy {
                Button("Use Example Folder"){library.beginCopy(nil)}
            }
            Button("Choose Folder"){choose=true}
            Button("Cancel",role:.cancel){}
        } message:{
            Text("The chosen folder receives a separate copy of each visible item, including edits. Original files can include location and other metadata. Hidden and deleted items are skipped. Later changes and deletions do not affect these copies. This is not a backup of your albums or captions.")
        }
        .fileImporter(isPresented:$choose,allowedContentTypes:[.folder]) {result in
            switch result {
            case .success(let url):library.beginCopy(url)
            case .failure(let error):
                if (error as NSError).code != NSUserCancelledError {problem=true}
            }
        }
        .alert("Folder unavailable",isPresented:$problem){Button("OK"){}}
        .alert("Pause copying to Files?",isPresented:$pause){
            Button("Pause Copy"){library.pauseRequested=true}
            Button("Cancel",role:.cancel){}
        } message:{Text("A transfer in progress will finish first. You can resume later.")}
        .alert("Stop this copy?",isPresented:$abandon){
            Button("Stop Copy",role:.destructive){library.change{$0.copyJob=nil}}
            Button("Cancel",role:.cancel){}
        } message:{Text("Items already copied stay in Files. Starting again will create a new folder.")}
    }
}
