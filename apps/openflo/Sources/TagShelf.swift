import SwiftUI

struct TagGroup: Identifiable {
    let id: String
    let label: String
    let tint: Color
    let tags: [String]
    let exclusive: Bool
    init(_ id: String, _ title: String, _ tint: Color, _ tags: [String], exclusive: Bool = false) {
        self.id = id; label = title; self.tint = tint; self.tags = tags; self.exclusive = exclusive
    }
}

enum TagShelf {
    static let groups: [TagGroup] = [
        .init("Flow","Menstrual flow",.rose,["Light","Medium","Heavy","Blood clots"]),
        .init("Intimacy","Sex and sex drive",Color(rose:0xef5b51),
              ["Didn’t have sex","Protected sex","Unprotected sex","Oral sex","Anal sex","Masturbation",
               "Sensual touch","Sex toys","Orgasm","High sex drive","Neutral sex drive","Low sex drive"]),
        .init("Mood","Mood",Color(rose:0xf9962f),
              ["Calm","Happy","Energetic","Frisky","Mood swings","Irritated","Sad","Anxious","Depressed",
               "Feeling guilty","Obsessive thoughts","Low energy","Apathetic","Confused","Very self-critical"]),
        .init("Symptoms","Symptoms",Color(rose:0xc648a3),
              ["Everything is fine","Cramps","Tender breasts","Headache","Acne","Backache","Fatigue","Cravings",
               "Insomnia","Abdominal pain","Vaginal itching","Vaginal dryness","Nausea","Dizziness","Body aches"]),
        .init("Discharge","Vaginal discharge",.lavender,
              ["No discharge","Creamy","Watery","Sticky","Egg white","Spotting","Unusual","Gray","Yellow"],exclusive:true),
        .init("Digestion","Digestion and stool",Color(rose:0xb38155),
              ["Bloating","Constipation","Diarrhea","Regular stool","Gas","Upset stomach"]),
        .init("Pregnancy test","Pregnancy test",.rose,["Positive","Negative","Unsure","Didn’t take a test"],exclusive:true),
        .init("Ovulation test","Ovulation test",.lagoon,["Didn’t take tests","My method"]),
        .init("Other","Other",.orange,["Travel","Stress","Meditation","Journaling","Kegel exercises","Breathing exercises",
                                      "Disease or injury","Alcohol","Time outside","Reading","Stretching"]),
        .init("Activity","Physical activity",Color(rose:0x39ad7b),
              ["Didn’t exercise","Yoga","Gym","Aerobics & dancing","Swimming","Team sports","Running","Cycling","Walking"]),
        .init("Contraceptives","Oral contraceptives",.journalBlue,["Taken on time","Yesterday’s pill","Missed","Late"]),
        .init("Pills","Other pills",.journalBlue,["Taken","Skipped"]),
        .init("Water","Water",.journalBlue,[]),
        .init("Weight","Weight",.secondary,[]),
        .init("Temperature","Basal temperature",Color(rose:0xc648a3),[]),
        .init("Sleep","Sleep and energy",.lavender,[]),
        .init("Notes","Notes",.lagoon,[])
    ]
    static func find(_ id: String) -> TagGroup? {groups.first{$0.id==id}}
    static func tint(_ name: String) -> Color { groups.first{$0.tags.contains(name)}?.tint ?? .rose }
    static func select(_ tag: String, in tags: inout Set<String>) {
        if tags.contains(tag) { tags.remove(tag); return }
        guard let group = groups.first(where:{$0.tags.contains(tag)}) else {return}
        if group.exclusive { tags.subtract(group.tags) }
        let choices = [
            ["Light","Medium","Heavy"],
            ["High sex drive","Neutral sex drive","Low sex drive"],
            ["Taken on time","Missed","Late"],["Taken","Skipped"],["Happy","Sad"],
            ["Diarrhea","Regular stool","Constipation"]
        ]
        for choice in choices where choice.contains(tag) { tags.subtract(choice) }
        let exclusive = ["Symptoms":"Everything is fine","Intimacy":"Didn’t have sex","Activity":"Didn’t exercise"]
        if let none = exclusive[group.id] {
            if tag == none {tags.subtract(group.tags)} else {tags.remove(none)}
        }
        tags.insert(tag)
    }
    static func icon(_ name: String) -> String {
        let values = [
            "Light":"🩸","Medium":"🩸","Heavy":"💧","Blood clots":"🔴","Didn’t have sex":"💔","Protected sex":"💝",
            "Unprotected sex":"💗","Oral sex":"💋","Anal sex":"💗","Masturbation":"🌺","Sensual touch":"🤝",
            "Sex toys":"❤️","Orgasm":"💘","High sex drive":"💓","Neutral sex drive":"🩷","Low sex drive":"💜",
            "Calm":"😌","Happy":"😊","Energetic":"🤩","Frisky":"😉","Mood swings":"🙃","Irritated":"😠",
            "Sad":"😔","Anxious":"😰","Depressed":"😞","Feeling guilty":"😳","Obsessive thoughts":"🫣","Low energy":"😴",
            "Apathetic":"😐","Confused":"😕","Very self-critical":"😓","Everything is fine":"👌","Cramps":"🌸",
            "Tender breasts":"🎀","Headache":"🤕","Acne":"🪞","Backache":"🩹","Fatigue":"🪫","Cravings":"🧁",
            "Insomnia":"🌙","Abdominal pain":"⚡️","Vaginal itching":"🌷","Vaginal dryness":"🌵","Nausea":"😵‍💫",
            "Dizziness":"😵","Body aches":"🩹","No discharge":"🚫","Creamy":"🟣","Spotting":"🔴","Watery":"💧",
            "Sticky":"🫧","Egg white":"🥚","Unusual":"🟡","Gray":"⚪️","Yellow":"🟡","Bloating":"🎈",
            "Constipation":"🟠","Diarrhea":"💧","Regular stool":"🟤","Gas":"💨","Upset stomach":"🌀","Positive":"➕",
            "Negative":"➖","Unsure":"❓","Didn’t take a test":"🚫","Didn’t take tests":"🚫","My method":"📝",
            "Travel":"✈️","Stress":"💥","Meditation":"🧘","Journaling":"📓","Kegel exercises":"🧡",
            "Breathing exercises":"🌬️","Disease or injury":"🩹","Alcohol":"🍷","Time outside":"🌱","Reading":"📖",
            "Stretching":"🙆","Didn’t exercise":"🛋️","Yoga":"🧘‍♀️","Gym":"🏋️","Aerobics & dancing":"💃",
            "Swimming":"🏊","Team sports":"⚽️","Running":"🏃‍♀️","Cycling":"🚲","Walking":"🚶‍♀️","Taken on time":"🔵",
            "Yesterday’s pill":"💊","Missed":"🕐","Late":"🕕","Taken":"💊","Skipped":"⏩"
        ]
        return values[name] ?? "✦"
    }
}

struct SymptomChoice: View {
    let tag: String
    let selected: Bool
    var large = false
    let action: () -> Void
    private var color: Color { TagShelf.tint(tag) }
    var body: some View {
        Button(action:action) {
            Group {
                if large {
                    VStack(spacing:6) {
                        Text(TagShelf.icon(tag)).font(.system(size:27))
                            .frame(width:57,height:57).background(color.opacity(0.10),in:Circle())
                            .overlay(Circle().stroke(selected ? color:.clear,lineWidth:2))
                            .overlay(alignment:.bottomTrailing) { if selected { badge } }
                        Text(tag).font(.caption).lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.72)
                    }.frame(maxWidth:.infinity,minHeight:82,alignment:.top)
                } else {
                    HStack(spacing:5) {
                        Text(TagShelf.icon(tag)).font(.system(size:17))
                        Text(tag).font(.system(size:13,weight:.medium)).fixedSize()
                    }.padding(.horizontal,9).frame(height:31)
                        .background(color.opacity(0.10),in:Capsule())
                        .overlay(Capsule().stroke(selected ? color:.clear,lineWidth:2))
                        .overlay(alignment:.bottomTrailing) { if selected { badge.offset(x:4,y:3) } }
                }
            }.contentShape(.rect)
        }.buttonStyle(.plain).selectedTrait(selected).accessibilityLabel(tag)
            .accessibilityIdentifier((large ? "top-tag-":"tag-")+tag)
    }
    private var badge: some View {
        Image(systemName:"checkmark.circle.fill").font(.system(size:15,weight:.bold)).foregroundStyle(.white,color)
            .background(.white,in:Circle())
    }
}
