import SwiftUI
import UIKit
import PDFKit

/// The preview is built in memory. The user chooses whether to give the
/// PDF to a share extension or printer. Notes, chats and profile stay private.
@MainActor enum JournalReport {
    static func make(_ book:CycleBook,asOf day:JournalDay) -> Data {
        let history=book.history(on:day)
        let months=Array(history.runs.suffix(6).reversed())
        let page=CGRect(x:0,y:0,width:612,height:792)
        let key=UIColor(red:1,green:0.32,blue:0.46,alpha:1)
        let ink=UIColor(red:0.11,green:0.10,blue:0.16,alpha:1)
        let blue=UIColor(red:0,green:0.64,blue:0.66,alpha:1)
        let gray=UIColor(red:0.34,green:0.35,blue:0.40,alpha:1)
        let light=UIColor(white:0.94,alpha:1)
        let renderer=UIGraphicsPDFRenderer(bounds:page)
        return renderer.pdfData { context in
            func label(_ text:String,_ x:CGFloat,_ y:CGFloat,_ size:CGFloat,
                       _ color:UIColor,_ weight:UIFont.Weight = .regular,_ width:CGFloat=510) {
                (text as NSString).draw(in:CGRect(x:x,y:y,width:width,height:size*3.4),
                    withAttributes:[.font:UIFont.systemFont(ofSize:size,weight:weight),.foregroundColor:color])
            }
            func bar(_ x:CGFloat,_ y:CGFloat,_ length:CGFloat,_ color:UIColor,_ height:CGFloat=8) {
                color.setFill()
                UIBezierPath(roundedRect:CGRect(x:x,y:y,width:max(0,length),height:height),cornerRadius:height/2).fill()
            }
            func start(_ number:Int) {
                context.beginPage()
                label("HEALTH REPORT",48,52,22,key,.bold)
                label("OpenFlo",474,53,19,key,.bold)
                let caption=book.sample ? "Example journal":"Local journal"
                label("\(caption)   /   \(day.formatted("MMMM d, yyyy"))",48,94,12,gray,.medium)
                bar(48,119,516,light,1)
                bar(48,716,516,light,1)
                label("Personal records only. Estimates cannot be used as contraception or a diagnosis.",48,728,10,gray)
                label("\(number) / 2",535,728,10,gray)
            }
            start(1)
            label("Cycle and period length",48,149,20,ink,.bold)
            let count=history.lengths.count
            label("\(count) complete \(count==1 ? "cycle":"cycles") and \(history.runs.count) logged periods through today.",48,185,13,gray)
            label("Typical cycle",48,231,12,gray,.medium)
            label("Typical period",235,231,12,gray,.medium)
            label("Variation",416,231,12,gray,.medium)
            label(count==0 ? "—":"\(history.typical) days",48,252,22,ink,.bold)
            label(months.isEmpty ? "—":"\(history.typicalDuration) days",235,252,22,ink,.bold)
            label(history.recentVariation.map{"\($0) days"} ?? "—",416,252,22,ink,.bold)
            label("Most recent cycles",48,328,16,ink,.semibold)
            bar(48,368,12,key)
            label("Days with a period",66,365,11,gray)
            bar(221,368,12,blue)
            label("Other recorded days in cycle",239,365,11,gray)
            if months.isEmpty {label("No periods logged yet.",48,415,14,gray)}
            let maxLength=max(1,months.map{history.duration(for:$0)}.max() ?? 1)
            for (i,month) in months.enumerated() {
                let y=406+CGFloat(i)*43
                let n=history.duration(for:month)
                let factor=287/CGFloat(maxLength)
                label(month.start.formatted("MMM d, yyyy"),48,y,12,ink,.medium)
                bar(162,y+3,CGFloat(n)*factor,blue)
                bar(162,y+3,CGFloat(month.count)*factor,key)
                label("\(n) days"+(i==0 ? " so far":""),462,y,11,gray)
            }
            label("Cycle length counts days between recorded starts. A current cycle may be incomplete.",48,675,11,gray)
            start(2)
            label("Frequently logged tags",48,148,20,ink,.bold)
            label("Counts refer to days with a tag during the last 90 days. Unlogged days stay unknown.",48,184,13,gray)
            var tags=[String:Int]()
            var days=0
            for (idx,entry) in book.entries where ((day.ordinal-89)...day.ordinal).contains(idx) {
                days+=1
                for tag in entry.tags {tags[tag,default:0]+=1}
            }
            let ranked=tags.sorted{ a,b in a.value==b.value ? a.key<b.key:a.value>b.value }.prefix(10)
            if tags.isEmpty {label("No symptom or activity tags in this period.",48,240,13,gray)}
            for (i,row) in ranked.enumerated() {
                let y=242+CGFloat(i)*38
                label(row.key,48,y,12,ink,.medium,170)
                bar(225,y+3,255,light)
                bar(225,y+3,255*CGFloat(row.value)/CGFloat(max(1,days)),i.isMultiple(of:2) ? key:blue)
                label("\(row.value) \(row.value==1 ? "day":"days")",495,y,12,gray)
            }
            label("\(days) days with journal entries",48,650,14,ink,.semibold)
            label("Notes, test results, profile details and private conversations are excluded.",48,675,11,gray)
        }
    }
}

private struct PDFPreview: UIViewRepresentable {
    let data:Data
    func makeUIView(context:Context) -> PDFView {
        let view=PDFView()
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.backgroundColor = .systemGroupedBackground
        view.document=PDFDocument(data:data)
        view.autoScales=true
        return view
    }
    func updateUIView(_ view:PDFView,context:Context) {}
}

struct FloShareSheet: UIViewControllerRepresentable {
    let items:[Any]
    func makeUIViewController(context:Context) -> UIActivityViewController {
        UIActivityViewController(activityItems:items,applicationActivities:nil)
    }
    func updateUIViewController(_ controller:UIActivityViewController,context:Context){}
}

struct ReportScreen: View {
    @EnvironmentObject var journal: Journal
    @State private var report:Data?
    @State private var confirm=false
    @State private var share=false
    var body:some View {
        VStack(spacing:0) {
            FlowHeader(title:"Report preview")
            if let report {
                PDFPreview(data:report).accessibilityIdentifier("report-pdf")
            } else {ProgressView().frame(maxHeight:.infinity)}
            Button("Send or print") {confirm=true}
                .font(.headline).tint(Color.lagoon).frame(maxWidth:.infinity,minHeight:56)
                .disabled(report==nil).accessibilityIdentifier("report-share")
        }
        .onAppear {report=JournalReport.make(journal.book,asOf:journal.today)}
        .confirmationDialog("Your report includes period dates and symptom tags. Share only with someone you trust.",isPresented:$confirm,titleVisibility:.visible) {
            Button("Choose where to share") {share=true}
            Button("Cancel",role:.cancel) {}
        }
        .sheet(isPresented:$share) { if let report {FloShareSheet(items:[report])} }
    }
}
