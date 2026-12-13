import SwiftUI

struct SetupInvite:View {
    @EnvironmentObject var journal:Journal
    @Binding var current:ExampleInvite?
    let finish:()->Void
    @State private var entry=ExampleInvite()
    var body:some View {
        VStack(spacing:19) {
            HStack {CloseFlo();Spacer()}
            if entry.phase == .pending {
                JournalCover(item:JournalLesson.get("plans")).frame(height:221).clipShape(.rect(cornerRadius:20))
                Text("Welcome to Partners").floHeading(27)
                VStack(alignment:.leading,spacing:13) {
                    Label("Example created",systemImage:"checkmark.circle.fill")
                    Label("Waiting for the other profile",systemImage:"clock")
                    Label("Confirm sample pairing in Partner",systemImage:"circle")
                }
                Spacer()
                FloAction("Continue to my journal",id:"setup-invite-finish"){current=entry;finish()}
            } else {
                Text("OpenFlo for Partners").floHeading(27).foregroundStyle(Color.rose)
                Text("Your example pairing code").floHeading(23)
                Text("Preview the invitation on this device. It expires after 15 minutes. No message will be sent.").multilineTextAlignment(.center).foregroundStyle(.secondary)
                Text(journal.testing ? "••••••":entry.code).font(.system(size:32,weight:.bold,design:.monospaced))
                    .frame(maxWidth:.infinity,minHeight:60).background(Color.quiet,in:.rect(cornerRadius:7))
                    .privacySensitive().accessibilityLabel("Example code")
                FloAction("Preview invitation",id:"setup-invite-send",compact:true){
                    entry.invite(at:Date())
                }
                if entry.phase == .expired {Button("Generate again"){entry=ExampleInvite()}}
                Spacer()
            }
        }.padding(20)
    }
}

struct SetupPairCode:View {
    let finish:()->Void
    @State private var stage=0
    var body:some View {
        VStack(spacing:20) {
            HStack {CloseFlo();Spacer()}
            Spacer()
            SoftIcon(symbol:"person.2.fill",color:.lavender,size:90)
            Text("Try a partner invitation").floHeading(25)
            Text("Use this local sample to see what pairing looks like. This example cannot join a real profile.").multilineTextAlignment(.center)
            if stage==0 {
                FloAction("Use example code",id:"pair-fill"){stage=1}
            } else {
                Text("••••••").font(.title.bold()).frame(maxWidth:.infinity,minHeight:56).background(Color.quiet,in:.rect(cornerRadius:9))
                if stage==1 {
                    FloAction("Review example",id:"pair-review"){stage=2}
                } else {
                    Label("Preview · Day 1",systemImage:"checkmark.seal.fill").foregroundStyle(Color.lagoon)
                    Text("The partner sees only an example day. This preview disappears when you close it.").font(.footnote)
                    FloAction("Continue setup",id:"pair-complete",action:finish)
                }
            }
            Spacer()
        }.padding(23)
    }
}
