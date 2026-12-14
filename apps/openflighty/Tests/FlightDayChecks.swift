import Foundation

@main enum FlightDayChecks {
    private static func gateChecks(_ source: Trip) throws {
        var manual = source
        manual.source = .manual
        manual.terminal = ""
        manual.gate = ""
        manual.arrivalTerminal = ""
        manual.exitGate = ""
        manual.baggage = ""
        var draft = FlightGateDraft(manual)
        precondition(draft.editable && draft.changed.isEmpty)
        precondition(draft.description(.departure) == "Terminal not recorded, Gate not recorded")
        precondition(draft.description(.arrival) == "Terminal not recorded, Gate not recorded, Baggage belt not recorded")
        precondition(draft.label(.gate) == "Gate —" && draft.value(.gate).isEmpty)
        draft[.gate] = " -- "
        precondition(draft.changed.isEmpty)
        draft[.terminal] = " 2 "
        draft[.gate] = "C 12"
        draft[.arrivalTerminal] = "B"
        draft[.exitGate] = "D6"
        draft[.baggage] = " 17 "
        precondition(draft.changed.count == 5 && draft.invalidField == nil)
        var updated = manual
        updated.seat = "32A"
        updated.arrivalDelay = 12
        let edited = try draft.applying(to: updated)
        precondition(edited.terminal == "2" && edited.gate == "C 12" && edited.exitGate == "D6")
        precondition(edited.arrivalTerminal == "B" && edited.baggage == "17")
        precondition(edited.seat == "32A" && edited.arrivalDelay == 12 && edited.source == .manual)
        precondition(edited.id == manual.id && edited.flightKey == manual.flightKey)
        let stored = try JSONDecoder().decode(Trip.self, from: JSONEncoder().encode(edited))
        precondition(stored == edited && (try? draft.applying(to: stored)) == stored)
        var clear = FlightGateDraft(stored)
        clear[.exitGate] = " "
        clear[.baggage] = "—"
        let reset = try clear.applying(to: stored)
        precondition(reset.arrivalTerminal == "B" && reset.exitGate.isEmpty && reset.baggage.isEmpty)
        precondition(reset.gate == "C 12")
        var concurrent = stored
        concurrent.gate = "C 13"
        let merged = try clear.applying(to: concurrent)
        precondition(merged.gate == "C 13" && merged.baggage.isEmpty)
        concurrent.exitGate = "A7"
        precondition((try? clear.applying(to: concurrent)) == nil)
        concurrent = stored
        concurrent.destination = "SEA"
        precondition((try? clear.applying(to: concurrent)) == nil)
        concurrent = stored
        concurrent.id = UUID()
        precondition((try? clear.applying(to: concurrent)) == nil)
        draft[.gate] = String(repeating: "A", count: 25)
        precondition(draft.invalidField == .gate && (try? draft.applying(to: manual)) == nil)
        draft[.gate] = "C\n12"
        precondition(draft.invalidField == .gate && (try? draft.applying(to: manual)) == nil)
        var provider = stored
        provider.source = .provider
        var report = FlightGateDraft(provider)
        precondition(report.available && !report.editable && report.label(.exitGate) == "Gate D6")
        report[.gate] = "77"
        precondition((try? report.applying(to: provider)) == nil)
        for status in [FlightPhase.cancelled, .diverted] {
            var interrupted = stored
            interrupted.reportedPhase = status
            let hidden = FlightGateDraft(interrupted)
            precondition(!hidden.available && !hidden.editable)
            precondition(hidden.value(.gate).isEmpty && !hidden.description(.arrival).contains("D6"))
            precondition((try? clear.applying(to: interrupted)) == nil)
        }
        for source in [Origin.example, .calendar] {
            var t = stored
            t.source = source
            var change = FlightGateDraft(t)
            change[.terminal] = "6"
            let result = try change.applying(to: t)
            precondition(result.source == source && result.terminal == "6" && result.exitGate == "D6")
        }
    }

    static func main() throws {
        let now = Date(timeIntervalSince1970: 1_797_159_600)
        let sample = RouteExample.samples(now)
        try gateChecks(sample[1])
        let jl = FlightDay(sample[0], at: now)
        for width in [210, 236, 280, 296, 351, 369, 406, 585, 744] as [CGFloat] {
            let layout = FlightActionLayout(available: width)
            let widths = [layout.share, layout.traveler, layout.alternatives,
                          FlightActionLayout.target, FlightActionLayout.target]
            precondition(widths.min()! >= 44 && layout.width == max(width, 236))
            precondition(widths.reduce(0, +) + 4 * FlightActionLayout.gap == layout.width)
            if width >= 296 { precondition(layout.alternatives >= 96) }
            if width >= 351 { precondition(layout.share >= 70 && layout.traveler >= 78) }
        }
        let nepal = TimeZone(identifier: "Asia/Kathmandu")!
        let fromTokyo = jl.readings(for: .departure, hour24: true, deviceZone: nepal)
        precondition(fromTokyo.map(\.clock) == ["16:35", "23:35", "13:20", "07:35"])
        precondition(fromTokyo.map(\.offset) == ["UTC+09:00", "UTC−08:00", "UTC+05:45", "UTC"])
        precondition(fromTokyo.map(\.dayDifference) == [0, -1, 0, 0])
        precondition(fromTokyo[1].relativeDay == "Previous day" && fromTokyo[1].date != fromTokyo[0].date)
        let atSFO = jl.readings(for: .arrival, hour24: false, deviceZone: .gmt)
        precondition(atSFO.map(\.clock) == ["1:45 AM", "8:45 AM", "4:45 PM", "4:45 PM"])
        precondition(atSFO[0].relativeDay == "Next day" && atSFO[0].dayDifference == 1)
        precondition(jl.arrival.shortName == "San Francisco Intl")
        precondition(jl.departure.shortName == "Tokyo Intl")
        let clock = FlightDay.Countdown(until: sample[1].takeoff, from: now)!
        precondition(clock.amount == "8h" && clock.caption == "TO DEPART" && clock.interval == "8h")
        precondition(FlightDay.Countdown(until: now + 3601, from: now)?.caption == "1 MINUTE")
        precondition(FlightDay.Countdown(until: now + 3720, from: now)?.caption == "2 MINUTES")
        precondition(FlightDay.Countdown(until: now + 60.1, from: now)?.amount == "2m")
        precondition(FlightDay.Countdown(until: now + 1, from: now)?.amount == "1m")
        precondition(FlightDay.Countdown(until: now, from: now) == nil)
        precondition(FlightDay.Countdown(until: now + 86400, from: now) == nil)
        let airborne = FlightDay.boardLabel(for: sample[0], at: now, hour24: true)
        for value in ["JL 2", "In flight", "Estimated arrival in 5h 45m", "Gate 112, 16:35", "Gate A8, 08:45"] {
            precondition(airborne.contains(value))
        }
        precondition(!airborne.contains("12A") && !airborne.contains("Economy"))
        precondition(sample[0].description(at: sample[0].touchdown - 0.4) == "Landing in 1m")
        let waiting = FlightDay.boardLabel(for: sample[1], at: now, hour24: false)
        precondition(waiting.contains("Departs in 8h") && waiting.contains("11:00 AM"))
        var changed = sample[2]
        precondition(FlightDay.boardLabel(for: changed, at: now, hour24: true).contains("25m late"))
        changed.reportedPhase = .cancelled
        let cancelled = FlightDay.boardLabel(for: changed, at: now, hour24: true)
        precondition(cancelled.contains("Cancelled, Original schedule") && cancelled.contains("10:10"))
        precondition(FlightDay.boardLabel(for: sample[2], at: now, hour24: true).components(separatedBy: "25m late").count == 2)
        for state in [FlightPhase.cancelled, .diverted] {
            changed.reportedPhase = state
            let interrupted = FlightDay(changed, at: now)
            precondition(interrupted.originalOnly)
            precondition(interrupted.readings(for: .departure, hour24: true)[0].clock == "10:10")
            precondition(interrupted.readings(for: .arrival, hour24: true)[1].clock == "13:29")
            let spoken = interrupted.departure.originalSpoken(hour24: true)
            precondition(spoken.contains("10:10") && !spoken.contains("10:35") && !spoken.contains("Gate"))
        }
        precondition(!cancelled.contains("10:35") && !cancelled.contains("Gate"))
        precondition(jl.total == 550 && jl.elapsed == 205 && jl.remaining == 345)
        precondition(jl.departure.clock(hour24: true) == "16:35" && jl.arrival.clock(hour24: true) == "08:45")
        precondition(jl.departure.clock(hour24: false) == "4:35 PM" && jl.arrival.clock(hour24: false) == "8:45 AM")
        precondition(jl.departure.spoken(hour24: true).contains("Terminal 3, Gate 112, 16:35"))
        precondition(jl.arrival.spoken(hour24: true).contains("Terminal I, Gate A8, 08:45"))
        precondition(FlightDay(sample[0], at: now - 90000).elapsed == 0)
        precondition(FlightDay(sample[0], at: now + 90000).remaining == 0)

        precondition(jl.departure.countdown(at: now) == nil)
        precondition(jl.arrival.countdown(at: now) == "in 5h 45m")
        let ua = FlightDay(sample[1], at: now)
        precondition(ua.departure.countdown(at: now) == "in 8h")
        precondition(ua.arrival.countdown(at: now) == "in 13h 30m")
        precondition(ua.departure.countdown(at: ua.departure.current - 60.5) == "in 2m")
        precondition(ua.departure.countdown(at: ua.departure.current - 1) == "in 1m")
        precondition(ua.departure.countdown(at: ua.departure.current) == "Now")
        precondition(ua.departure.countdown(at: ua.departure.current + 1) == nil)
        precondition(ua.departure.countdown(at: ua.departure.current - 86_400) == nil)
        precondition(ua.departure.dateAndZone != ua.arrival.dateAndZone)
        // California changes from PST to PDT at 10:00 UTC on March 8, 2026.
        let justAfterDST = Date(timeIntervalSince1970: 1_772_964_000)
        let stop = FlightDay.Stop(airport: ua.departure.airport, scheduled: justAfterDST, current: justAfterDST,
                                  terminal: "", gate: "")
        precondition(stop.airport.time(justAfterDST - 3600, pattern: "HH:mm") == "01:00")
        precondition(stop.clock(hour24: true) == "03:00")
        precondition(stop.countdown(at: justAfterDST - 3600) == "in 1h")

        var spring = sample[1]
        spring.departure = justAfterDST - 3600
        spring.delay = 60
        let leap = FlightDay(spring, at: justAfterDST)
        let early = leap.readings(for: .departure, hour24: true, original: true)
        let late = leap.readings(for: .departure, hour24: true)
        precondition(early[0].clock == "01:00" && early[0].offset == "UTC−08:00")
        precondition(late[0].clock == "03:00" && late[0].offset == "UTC−07:00")
        precondition(early[3].clock == "09:00" && late[3].clock == "10:00")
        let aa = FlightDay(sample[2], at: now)
        precondition(!aa.originalOnly)
        precondition(aa.readings(for: .departure, hour24: true)[0].clock == "10:35")
        precondition(aa.readings(for: .departure, hour24: true, original: true)[0].clock == "10:10")
        precondition(aa.readings(for: .arrival, hour24: true)[1].clock == "13:47")
        precondition(aa.readings(for: .arrival, hour24: true, original: true)[1].clock == "13:29")
        precondition(aa.departure.countdown(at: now) == nil)
        precondition(aa.departure.clock(hour24: true, original: true) == "10:10")
        precondition(aa.departure.clock(hour24: true) == "10:35")
        precondition(aa.arrival.clock(hour24: true, original: true) == "13:29")
        precondition(aa.arrival.clock(hour24: true) == "13:47")
        precondition(aa.departure.changeText == "25m late" && aa.arrival.changeText == "18m late")
        precondition(aa.arrival.spoken(hour24: true).contains("Scheduled 13:29"))
        precondition(aa.total == 372 && aa.elapsed == 0 && aa.remaining == 372)
        // Exact values used by the aircraft card and its linked registration.
        precondition(sample[0].flight == "JL 2" && sample[0].airline == "Japan Airlines")
        precondition(sample[0].aircraft == "Boeing 777" && sample[0].miles > 4_000)
        precondition(duration(sample[0].scheduledMinutes) == "9h 10m")
        precondition(jl.departure.place == "Terminal 3 · Gate 112")
        precondition(aa.departure.place == "Terminal 2 · Gate 32")
        precondition(duration(sample[2].scheduledMinutes) == "6h 19m" && duration(aa.total) == "6h 12m")
        let earlier = FlightDay(sample[5], at: now)
        precondition(sample[5].tail == "EX-777" && sample[5].flight == "EK 568")
        precondition(earlier.departure.changeText == "20m late")
        precondition(earlier.arrival.changeText == "37m late")
        precondition(duration(earlier.total) == "4h 12m")
        precondition(Airport.matches("lhr").first?.code == "LHR")
        precondition(Airport.matches("EGLL").first?.code == "LHR")
        precondition(Airport.matches("London").first?.code == "LHR")
        precondition(Airport.matches("São Paulo").map(\.code) == Airport.matches("sao paulo").map(\.code))
        precondition(Airport.matches("São Paulo").contains { $0.code == "GRU" })
        precondition(Airport.matches("XYZABCXYZ").isEmpty)
        let lhr = Airport.byCode["LHR"]!
        let outgoing = FlightDay.board(for: lhr, arrivals: false, trips: sample, at: now)
        let incoming = FlightDay.board(for: lhr, arrivals: true, trips: sample, at: now)
        precondition(outgoing.count == 1 && outgoing[0].flight == "BA 117" && outgoing[0].friend == "Maya")
        precondition(incoming.count == 1 && incoming[0].flight == "SQ 322" && incoming[0].phase(at: now) == .landed)
        var first = incoming[0], second = incoming[0], third = incoming[0]
        first.flight = "A"
        second.flight = "B"
        third.flight = "C"
        first.departure = now - 9000
        second.departure = now - 6000
        third.departure = now - 3000
        first.arrival = now + 500
        first.arrivalDelay = 90
        second.arrival = now + 600
        third.arrival = now - 90
        let flights = [first, third, second]
        precondition(FlightDay.board(for: lhr, arrivals: true, trips: flights, at: now).map(\.flight) == ["B","A","C"])
        precondition(FlightDay.board(for: first.from, arrivals: false, trips: flights, at: now).map(\.flight) == ["C","B","A"])
        print("Flight clocks, progress, gates, delay deltas, traveler and event ordering passed.")
    }
}
