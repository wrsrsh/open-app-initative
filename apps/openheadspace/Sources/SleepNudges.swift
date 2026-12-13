import HealthKit
import SwiftUI

private enum SleepReader {
    enum Problem: Error { case unsupported }

    static func suggestion() async throws -> Int? {
        guard HKHealthStore.isHealthDataAvailable(),
              let type = HKObjectType.categoryType(forIdentifier: .sleepAnalysis)
        else { throw Problem.unsupported }
        let health = HKHealthStore()
        try await health.requestAuthorization(toShare: [], read: [type])
        let now = Date()
        guard let week = Calendar.current.date(byAdding: .day, value: -7, to: now) else { return nil }
        let date = HKQuery.predicateForSamples(withStart: week, end: now, options: [.strictStartDate, .strictEndDate])
        let query = HKSampleQueryDescriptor(predicates: [.categorySample(type: type, predicate: date)], sortDescriptors: [])
        let rows = try await query.result(for: health)
        let intervals: [DateInterval] = rows.compactMap { row in
            guard let value = HKCategoryValueSleepAnalysis(rawValue: row.value),
                  HKCategoryValueSleepAnalysis.allAsleepValues.contains(value),
                  row.endDate > row.startDate else { return nil }
            return DateInterval(start: row.startDate, end: row.endDate)
        }
        return SleepWindow.reminderMinute(intervals)
    }
}

struct DevicesView: View {
    @EnvironmentObject private var store: PracticeStore
    @State private var presenting = false
    @State private var alreadyOffered = false
    @State private var feedback = false
    @State private var confirm = false
    private var active: Bool { store.journal.sleepNudges == true }
    private var label: String {
        if !active { return "Connect" }
        return store.isTest ? "Example connected" : "Sleep nudges on"
    }

    var body: some View {
        VStack(spacing: 0) {
            TopBar(title: "Connected Apps & Devices")
            ScrollView {
                Button { presenting = true } label: {
                    HStack(spacing: 13) {
                        Image(systemName: "heart.fill").font(.system(size: 19)).foregroundStyle(.pink)
                            .offset(x: 6, y: -5).frame(width: 41, height: 41)
                            .background(.white, in: .rect(cornerRadius: 10)).shadow(color: .black.opacity(0.12), radius: 4, y: 2)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Apple Health").font(.display(16))
                            Text(label).font(.display(14, weight: .medium))
                                .foregroundStyle(active ? Color(hex: 0x037546) : .action)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(.secondary)
                    }.padding(15).background(Color.milk, in: .rect(cornerRadius: 15))
                }.buttonStyle(.plain).accessibilityIdentifier("health-settings")
                VStack(alignment: .leading, spacing: 14) {
                    if active {
                        let time = store.journal.windDown.time.formatted(date: .omitted, time: .shortened)
                        Text("Your daily wind-down reminder is set for \(time). Tap Apple Health to choose another time.")
                    }
                    Text("You can manage access to sleep data from your profile in the Health app. Open Apps and Services, then choose OpenHeadspace.")
                    if active {
                        Text("Disconnecting cancels this reminder. You can still use other bedtime reminders.")
                    }
                }.font(.display(14, weight: .regular)).lineSpacing(4).foregroundStyle(.secondary)
                    .padding(.top, 16).frame(maxWidth: .infinity, alignment: .leading)
            }.padding(24)
            if active {
                Button("Disconnect", role: .destructive) { confirm = true }
                    .font(.display(16)).frame(minHeight: 50).padding(.bottom, 12)
                    .accessibilityIdentifier("disconnect-health")
            }
        }
        .overlay(alignment: .bottom) {
            if feedback {
                HStack(spacing: 12) {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.mint)
                    Text(store.isTest ? "Sample wind-down reminder saved" : "Your wind-down reminder is set")
                        .font(.display(15)).foregroundStyle(.white)
                    Spacer(minLength: 0)
                }.padding(18).background(Color.midnight, in: .rect(cornerRadius: 15)).padding(18)
                    .accessibilityElement(children: .combine).accessibilityIdentifier("health-saved")
                    .task {
                        do { try await Task.sleep(for: .seconds(4)) } catch { return }
                        withAnimation { feedback = false }
                    }
            }
        }
        .onAppear {
            guard !alreadyOffered else { return }
            alreadyOffered = true
            if !active { presenting = true }
        }
        .fullScreenCover(isPresented: $presenting) {
            SleepNudges {
                presenting = false
                feedback = true
            }
        }
        .confirmationDialog("Turn off Sleep Nudges?", isPresented: $confirm, titleVisibility: .visible) {
            Button("Disconnect and stop reminder", role: .destructive) {
                feedback = false
                var disabled = store.journal.windDown
                disabled.enabled = false
                Task { _ = try? await store.schedule(disabled, night: true, windDown: true) }
            }
        } message: { Text("To also revoke access to sleep data, open your profile in Health.") }
    }
}

private struct SleepNudges: View {
    @EnvironmentObject private var store: PracticeStore
    @Environment(\.dismiss) private var dismiss
    @State private var enabled = false
    @State private var saving = false
    @State private var message: String?
    @State private var reviewTime = false
    @State private var draft = Reminder(enabled: true, hour: 22, minute: 30)
    let saved: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                SymbolButton("xmark", "Close", filled: false) { dismiss() }
                    .accessibilityIdentifier("nudge-close")
            }.padding(.horizontal, 12)
            ScrollView {
                VStack(spacing: 16) {
                    clock.padding(.top, 30).padding(.bottom, 11)
                    Text(reviewTime ? "Choose a time" : "Sleep nudges just for you")
                        .font(.display(27)).tracking(-0.8).multilineTextAlignment(.center)
                    Text(reviewTime
                         ? "This will set your daily wind-down reminder. You can change it in Bedtime Reminders."
                         : "Use the past week of sleep from Apple Health to suggest a time to wind down. Only the reminder you choose is saved.")
                        .font(.display(16, weight: .regular)).lineSpacing(5).multilineTextAlignment(.center)
                    if reviewTime {
                        DatePicker("Wind-down reminder", selection: $draft.time, displayedComponents: .hourAndMinute)
                            .datePickerStyle(.compact).padding(18).background(Color.milk, in: .rect(cornerRadius: 15))
                            .accessibilityIdentifier("nudge-time")
                    } else {
                        Toggle("Sleep Nudges", isOn: $enabled)
                            .font(.display(16)).tint(.action).padding(18).background(Color.milk, in: .rect(cornerRadius: 15))
                            .accessibilityIdentifier("nudge-toggle")
                    }
                    if store.isTest {
                        Text("Example only · No health data or alerts").font(.display(13, weight: .regular))
                            .foregroundStyle(.secondary)
                    }
                    if let message {
                        Text(message).font(.display(14, weight: .regular)).multilineTextAlignment(.center)
                            .accessibilityIdentifier("nudge-explanation")
                    }
                    if saving { ProgressView() }
                }.padding(.horizontal, 24)
            }
            PrimaryButton(reviewTime ? "Set reminder" : "Save") {
                Task { await submit() }
            }.padding(.horizontal, 24).disabled(!enabled)
                .accessibilityIdentifier(reviewTime ? "nudge-confirm" : "nudge-save")
            Button("Maybe later") { dismiss() }.buttonStyle(.plain).font(.display(16))
                .frame(minHeight: 54).padding(.bottom, 6).accessibilityIdentifier("nudge-defer")
        }.disabled(saving).interactiveDismissDisabled(saving)
    }

    private var clock: some View {
        ZStack {
            Circle().fill(Color(hex: 0xdfd3ff)).frame(width: 138, height: 138)
            Image(systemName: "alarm.fill").font(.system(size: 100, weight: .bold)).rotationEffect(.degrees(-13))
                .foregroundStyle(Color(hex: 0x6546c5))
            Image(systemName: "moon.stars.fill").font(.system(size: 41))
                .foregroundStyle(Color(hex: 0xffc23c)).offset(x: 59, y: -42)
            Image(systemName: "sparkle").font(.system(size: 29, weight: .heavy))
                .foregroundStyle(Color(hex: 0xff8752)).offset(x: -61, y: 36)
        }.frame(height: 150).accessibilityHidden(true)
    }

    private func submit() async {
        guard !saving, enabled else { return }
        saving = true
        message = nil
        defer { saving = false }
        if reviewTime {
            do {
                if try await store.schedule(draft, night: true, windDown: true, usingSleep: true) {
                    saved()
                    return
                }
            } catch {}
            message = "The reminder couldn’t be set. Check notification access in Settings and try again."
            return
        }
        do {
            let minute: Int?
            if store.isTest {
                minute = ProcessInfo.processInfo.arguments.contains("-headspace-empty-sleep") ? nil : 1350
            } else {
                minute = try await SleepReader.suggestion()
            }
            guard let minute else {
                message = "No suitable sleep was available to read. Check access in Health or set a time in Bedtime Reminders."
                return
            }
            draft = Reminder(enabled: true, hour: minute / 60, minute: minute % 60)
            reviewTime = true
        } catch SleepReader.Problem.unsupported {
            message = "Sleep access isn’t available on this device. You can set a time in Bedtime Reminders."
        } catch {
            message = "Sleep data couldn’t be read. You can try again or set a time in Bedtime Reminders."
        }
    }
}
