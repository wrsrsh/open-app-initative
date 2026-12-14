import Foundation

@main enum FlightDayChecks {
    static func main() {
        let now = Date(timeIntervalSince1970: 1_797_159_600)
        let sample = RouteExample.samples(now)
        let jl = FlightDay(sample[0], at: now)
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

        let aa = FlightDay(sample[2], at: now)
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
