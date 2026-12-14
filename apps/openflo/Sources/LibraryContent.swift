import SwiftUI

enum JournalSources {
    static let periods="https://www.nhs.uk/conditions/periods/"
    static let changes="https://www.nhs.uk/symptoms/irregular-periods/"
    static let method="https://www.nhs.uk/contraception/methods-of-contraception/natural-family-planning/"
    static let options="https://www.nhs.uk/contraception/methods-of-contraception/"
    static let pregnancy="https://www.nhs.uk/best-start-in-life/pregnancy/week-by-week-guide-to-pregnancy/"
    static let tests="https://www.nhs.uk/pregnancy/trying-for-a-baby/doing-a-pregnancy-test/"
}

struct JournalLesson:Identifiable {
    let id:String
    let title:String
    let icon:String
    let palette:[Int]
    let topic:String
    let summary:String
    let sections:[(String,String)]
    let source:String?
    init(_ id:String,_ title:String,_ icon:String,_ palette:[Int],_ topic:String,
         _ summary:String,_ sections:[(String,String)],_ source:String?=nil) {
        self.id=id;self.title=title;self.icon=icon;self.palette=palette;self.topic=topic
        self.summary=summary;self.sections=sections;self.source=source
    }
    static let all:[JournalLesson]=[
        .init("diary","A one-minute diary","pencil.and.scribble",[0xffbc96,0xff784d,0x763734],"Journaling",
              "Capture one thought while it’s fresh. You can leave the rest of the day blank.",[
                ("Start with the date","Tap a day at the top of Today or find it on your calendar. Choose the plus button and scroll to Notes."),
                ("Write what you remember","Try a word about your mood, something you did, or a question you’d like to ask later. You don’t need to fill in every category."),
                ("Choose what to keep","Done closes the note. Apply saves the changes for the days you edited. To change a note, open that date and tap the pencil again.")]),
        .init("cycle","Counting the days of a cycle","calendar",[0xc7b4f4,0x9676d6,0x461f76],"Cycles",
              "Start with day one. Your calendar counts from the first day you mark as a period.",[
                ("What is a cycle?","Day one is the first day of a period. The last day of that cycle is the day before the next period begins."),
                ("A calendar example","Suppose a period started on May 3 and the next one started on May 31. The earlier cycle lasted 28 days, including May 3 through May 30."),
                ("When dates change","If you correct a date, OpenFlo counts the days again. A dashed circle shows an estimate. Only dates you confirm count as your history.")],JournalSources.periods),
        .init("patterns","Look for symptom patterns","point.3.connected.trianglepath.dotted",[0xb6e3ee,0x51a6d0,0x174561],"Symptoms",
              "Compare a few days you remember clearly. Two similar days are a starting point for a question.",[
                ("Use the same word","Try one tag consistently. If you choose Fatigue, add a note about what that meant for you on the day."),
                ("Look at gaps","A missing entry is an unknown. Check the day in your calendar before drawing conclusions from a chart."),
                ("Bring your questions","A cluster of tags doesn’t identify a cause. A clinician can help you explore a change that concerns you.")],JournalSources.changes),
        .init("sleep","What do your nights look like?","moon.stars.fill",[0xc4b2ea,0x8872ba,0x352265],"Rest",
              "Sleep time and how you felt on waking can tell different stories.",[
                ("Count your own time","In your daily log, choose Sleep and enter the hours and minutes you remember sleeping. Your personal target is a reminder you set yourself."),
                ("Describe your morning","A quiet room, an early alarm, or a late train can all be worth a note. Think of a detail you’d like to remember."),
                ("Read the graph","The seven-day average includes only nights with entries. You can edit those times from the chart. The app doesn't assign a clinical sleep score.")]),
        .init("visit","Questions for a visit","list.clipboard.fill",[0xffd9a8,0xff946f,0x734933],"Preparation",
              "Use a few dates and a short list of questions to make a visit a little easier to prepare for.",[
                ("Choose your first question","If you could ask just one thing at the start of the appointment, what would it be? Write it in your notes."),
                ("Add context","If you remember when a change started, record it on that date. Include details about how it affects your day."),
                ("Review before sharing","Open Report preview to check the dates and tags included. You can show the screen without sending a copy. The report leaves out your comments and private notes.")]),
        .init("irregular","What causes irregular cycles?","arrow.triangle.2.circlepath",[0xf6cee2,0xfd749e,0x872047],"Cycle questions",
              "Cycles can change for many reasons. Dates alone can’t tell you what caused a change.",[
                ("What counts as a change?","Look at the gaps between the first days of your periods. A missing entry can make the gap look longer. Check the recorded dates before comparing."),
                ("What can affect a cycle?","The NHS lists pregnancy, hormonal contraception, stress, and changes in weight among possible reasons. A calendar cannot distinguish between these explanations."),
                ("What deserves a conversation?","If your periods are irregular or your usual pattern has changed, speak with a healthcare professional. Take your dates and any questions you have.")],JournalSources.changes),
        .init("plans","Planning for pregnancy","heart.text.clipboard.fill",[0x8ecfea,0x438bb3,0x173d59],"Preparing",
              "Think about what you'd like to know before trying for a baby. Use this space to organize questions for a qualified professional.",[
                ("Where should I start?","A clinician can help you review your own health history, medication questions and plans. You can use your diary to collect questions before you go."),
                ("Can my calendar show ovulation?","No. An estimated period is based on earlier dates. A calendar countdown cannot confirm ovulation or your chance of pregnancy."),
                ("How do I record a test?","Use the instructions supplied with the test. Record the result yourself. The color slider is a visual note and the app does not interpret it.")],JournalSources.pregnancy),
        .init("testing","Recording a pregnancy test","list.bullet.clipboard",[0xbce0da,0x59afa4,0x193f3a],"Tests",
              "Keep a dated record of the result you saw. The journal doesn’t read, verify or interpret a test.",[
                ("Read the instructions","Follow the guidance supplied with the test you used. For information on pregnancy tests, see the NHS guide below."),
                ("Keep a record","Select the day you took the test. Under Pregnancy test, choose your reading. If you’re unsure you can record that too."),
                ("Find help","If you’re uncertain about a result or have questions about your situation, speak to a healthcare professional.")],JournalSources.tests),
        .init("privacy","Keep your journal private","lock.shield.fill",[0xe8c8fb,0xa36de4,0x3d1861],"Privacy",
              "You decide what stays in a journal and when to share something.",[
                ("Close the cover","Use a journal passcode or device authentication in Settings. Hide the app preview so your entries are covered in the switcher."),
                ("Check the lock screen","A private reminder displays generic words. If you enter a custom message, consider who may see your lock screen."),
                ("Check a copy","Before sharing a report, scroll through both pages. Copies you send are outside the journal and cannot be withdrawn by deleting your entries.")]),
        .init("method","Birth control 101","checklist",[0xc6e5dc,0x70c0b3,0x285750],"Video course",
              "Practice preparing questions about birth control and finding trustworthy information.",[
                ("Start with your priorities","Consider which questions matter most to you. A qualified professional can explain available methods and how they differ."),
                ("Avoid relying on dates","OpenFlo is a journal and cannot be used for birth control. Calendar predictions alone do not establish safe days for sex."),
                ("Choose a source","Use the NHS guide to contraception methods below when making a list of options you want to discuss.")],JournalSources.options),
        .init("estimate","What does an estimate mean?","clock.badge.questionmark",[0xf8cdb0,0xfb7c4b,0x6d2822],"Cycles",
              "An estimate is a date to check back on. It can change when you add a new entry.",[
                ("How is a date picked?","By default the journal takes the middle value of up to six recent complete cycles. With no complete cycle it uses the length you chose in Settings."),
                ("Gaps matter","If a period is missing, the next estimate can be far off. A gap of one day between two sets of period marks is treated as two starts."),
                ("Keep it in perspective","The app cannot identify fertile days, confirm pregnancy, or prevent it. Consult a qualified health professional about contraception.")],JournalSources.method),
        .init("rest","A pause between things","leaf.fill",[0xbce6c8,0x69bf86,0x284e3d],"Rest",
              "Take a few seconds to notice something that doesn’t need your attention.",[
                ("Pick a detail","Find a familiar object and notice a detail you rarely look at. A seam, a crease or the curve of a cup will do."),
                ("Name one color","If you were describing that color to a friend, what words would you use?"),
                ("Finish the thought","You can leave it there. Or write a line in your notes for another day.")])
    ]
    static func get(_ id:String)->JournalLesson {all.first{$0.id==id} ?? all[0]}
}

struct JournalCover:View {
    let item:JournalLesson
    var phase:Double=0
    var body:some View {
        GeometryReader {proxy in
            let w=proxy.size.width,h=proxy.size.height,s=min(w,h)
            let p=item.palette.map {Color(rose:$0)}
            ZStack {
                p[0]
                if item.id=="method" {
                    ForEach(0..<3,id:\.self) {n in
                        LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:4),count:7),spacing:5) {
                            ForEach(0..<21,id:\.self) {i in
                                Circle().fill(i%7==6 ? Color.white:[Color.rose,.orange,.lavender][n])
                                    .shadow(color:.black.opacity(0.2),radius:1,y:1)
                            }
                        }.padding(8).frame(width:s*0.8,height:s*0.40).background(Color.white.opacity(0.8),in:.rect(cornerRadius:5))
                            .rotationEffect(.degrees(Double(n)*8-24+phase*3)).position(x:w*(0.25+Double(n)*0.27),y:h*(0.14+Double(n)*0.35))
                    }
                } else if item.id=="irregular" {
                    Path {path in
                        path.move(to:CGPoint(x:0,y:0))
                        path.addCurve(to:CGPoint(x:w*0.67,y:h*0.18),control1:CGPoint(x:w*1.4,y:-h*0.12),control2:CGPoint(x:w*0.03,y:h*0.81))
                        path.addCurve(to:CGPoint(x:w*0.19,y:h*0.67),control1:CGPoint(x:w*1.26,y:h*0.23),control2:CGPoint(x:w*0.6,y:h*0.57))
                        path.addCurve(to:CGPoint(x:w*0.79,y:h*0.56),control1:CGPoint(x:-w*0.43,y:h*0.9),control2:CGPoint(x:w*0.84,y:h*0.98))
                    }.stroke(Color.rose,style:StrokeStyle(lineWidth:max(2,s*0.023),lineCap:.round))
                    Image(systemName:"arrow.down").font(.system(size:s*0.17,weight:.semibold)).foregroundStyle(Color.rose).position(x:w*0.78,y:h*0.61)
                } else {
                    let odd=item.id.count%2==1
                    if odd {
                        Circle().fill(p[1]).frame(width:s*1.34).offset(x:s*0.29,y:s*0.34)
                        Circle().fill(.white.opacity(0.42)).frame(width:s*0.47).offset(x:-s*0.35,y:-s*0.35)
                    } else {
                        ForEach(0..<5,id:\.self) {i in
                            Capsule().fill(i%2==0 ? p[1]:Color.white.opacity(0.45)).frame(width:s*0.21,height:h*1.45)
                                .rotationEffect(.degrees(-29+phase*3)).offset(x:Double(i-2)*s*0.36)
                        }
                    }
                    RoundedRectangle(cornerRadius:s*0.09).fill(.white.opacity(0.86)).frame(width:s*0.53,height:s*0.72)
                        .shadow(color:p[2].opacity(0.27),radius:s*0.05,x:1,y:s*0.065)
                        .overlay {Image(systemName:item.icon).font(.system(size:s*0.27,weight:.medium)).foregroundStyle(p[2],p[1])}
                        .rotationEffect(.degrees((odd ? 18:-12)+phase*9)).offset(y:-s*0.07)
                    Bloom(shade:p[2],petals:6).frame(width:s*0.29).offset(x:s*0.33,y:s*0.21)
                }
            }.frame(width:w,height:h).clipped()
        }.accessibilityHidden(true)
    }
}

struct ReadingRail:View {
    let ids:[String]
    var context: String? = nil
    let show:(String)->Void
    @State private var leadingCard: String?

    var body:some View {
        ScrollView(.horizontal) {
            HStack(spacing:9) {
                ForEach(ids,id:\.self) {id in
                    let item=JournalLesson.get(id)
                    Button {show(id)} label:{
                        JournalCover(item:item).frame(width:135,height:185)
                            .overlay(alignment:.bottomLeading) {
                                LinearGradient(colors:[.clear,Color(rose:item.palette[0])],startPoint:.top,endPoint:.center).frame(height:88)
                                Text(item.title).font(.system(size:15,weight:.bold,design:.rounded)).lineLimit(3).minimumScaleFactor(0.85)
                                    .foregroundStyle(.black).multilineTextAlignment(.leading).padding(10)
                            }.clipShape(.rect(cornerRadius:13))
                            .overlay(alignment:.topLeading) {
                                if id=="method" {
                                    Label("Video course",systemImage:"play.fill").font(.caption2.bold()).padding(6)
                                        .foregroundStyle(.white).background(.black.opacity(0.46),in:.capsule).padding(6)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(item.title)
                    .accessibilityHint(id == "method" ? "Opens the video course" : "Opens the reading guide")
                    .accessibilityIdentifier(context.map { "lesson-\(id)-\($0)" } ?? "lesson-" + id)
                    .id(id)
                }
            }
            .scrollTargetLayout()
        }
        .scrollPosition(id: $leadingCard, anchor: .leading)
        .scrollIndicators(.hidden)
    }
}
