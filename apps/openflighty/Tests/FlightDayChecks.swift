import Foundation

@main enum FlightDayChecks {
    static func main() {
        let now = Date(timeIntervalSince1970: 1_797_159_600)
        let sample = RouteExample.samples(now)
        let jl = FlightDay(sample[0], at: now)
        precondition(jl.total == 550 && jl.elapsed == 205 && jl.remaining == 345)
        precondition(jl.departure.clock(hour24: true) == "16:35" && jl.arrival.clock(hour24: true) == "08:45")
        precondition(jl.departure.clock(hour24: false) == "4:35 PM" && jl.arrival.clock(hour24: false) == "8:45 AM")
        precondition(jl.departure.spoken(hour24: true).contains("Terminal 3, Gate 112, 16:35"))
        precondition(jl.arrival.spoken(hour24: true).contains("Terminal I, Gate A8, 08:45"))
        precondition(FlightDay(sample[0], at: now - 90000).elapsed == 0)
        precondition(FlightDay(sample[0], at: now + 90000).remaining == 0)

        let aa = FlightDay(sample[2], at: now)
        precondition(aa.departure.clock(hour24: true, original: true) == "10:10")
        precondition(aa.departure.clock(hour24: true) == "10:35")
        precondition(aa.arrival.clock(hour24: true, original: true) == "13:29")
        precondition(aa.arrival.clock(hour24: true) == "13:47")
        precondition(aa.departure.changeText == "25m late" && aa.arrival.changeText == "18m late")
        precondition(aa.arrival.spoken(hour24: true).contains("Scheduled 13:29"))
        precondition(aa.total == 372 && aa.elapsed == 0 && aa.remaining == 372)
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
