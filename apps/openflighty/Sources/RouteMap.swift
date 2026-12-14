import SwiftUI
import MapKit

extension Trip {
    func waypoint(_ fraction: Double) -> CLLocationCoordinate2D {
        let p = arc.point(fraction)
        return .init(latitude: p.lat, longitude: p.lon)
    }

    func heading(at fraction: Double) -> Double { arc.heading(fraction) }
}

final class RoutePin: NSObject, MKAnnotation {
    let coordinate: CLLocationCoordinate2D
    let airport:Airport?
    let flight:Trip?
    let bearing:Double
    let title:String?
    let weather:String?
    init(_ airport:Airport,weather:String?) {
        self.airport=airport; self.flight=nil; self.coordinate=airport.coordinate; bearing=0
        title=airport.code
        self.weather=weather
    }
    init(_ flight:Trip,at date:Date) {
        let portion=flight.portion(date)
        self.airport=nil; self.flight=flight;self.bearing=flight.heading(at:portion)
        if flight.hasPosition(at:date),let a=flight.latitude,let b=flight.longitude { coordinate = .init(latitude:a,longitude:b) }
        else { coordinate=flight.waypoint(portion) }
        title=flight.flight
        weather=nil
    }
}

final class ItineraryMapView: MKMapView {
    var adjustRegion: ((MKMapView) -> Void)?
    override func layoutSubviews() {
        super.layoutSubviews()
        adjustRegion?(self)
    }
}

struct RouteMap: UIViewRepresentable {
    var trips:[Trip]
    var style:AtlasStyle
    var date:Date
    var focus:Airport?
    var weather:[String:String]
    var reset:Int
    var bottom:CGFloat
    var airportTapped:(Airport)->Void
    var planeTapped:(Trip)->Void
    var density: FlightDensity? = nil
    var stations: [Airport] = []
    var visibleKey:String {
        let tripKey=trips.map{$0.id.uuidString+$0.origin+$0.destination}.joined()
        let weightKey = density.map { report in
            report.frequencies.keys.sorted().map { $0 + String(report.frequencies[$0] ?? 0) }.joined() +
            report.visits.keys.sorted().map { $0 + String(report.visits[$0] ?? 0) }.joined()
        } ?? ""
        return "\(reset)-\(focus?.code ?? "")-\(tripKey)-\(weightKey)-\(stations.map(\.code))"
    }
    func makeCoordinator() -> Delegate { Delegate(self) }
    func makeUIView(context: Context) -> MKMapView {
        let map=ItineraryMapView()
        map.delegate=context.coordinator
        map.adjustRegion = { [weak delegate = context.coordinator] view in
            delegate?.frameRoutes(view)
        }
        map.showsCompass=false
        map.showsScale=false
        map.showsUserLocation=false
        map.isRotateEnabled=false
        map.isPitchEnabled=false
        map.showsTraffic=false
        return map
    }
    func updateUIView(_ map:MKMapView,context:Context) {
        let delegate=context.coordinator
        delegate.parent=self
        if delegate.style != style {
            delegate.style=style
            switch style {
            case .satellite: map.preferredConfiguration=MKHybridMapConfiguration(elevationStyle:.realistic)
            case .automatic, .terrain, .globe:
                let config=MKStandardMapConfiguration(elevationStyle:.realistic,emphasisStyle:.default)
                config.pointOfInterestFilter = .excludingAll
                map.preferredConfiguration=config
            case .street: map.preferredConfiguration=MKStandardMapConfiguration(elevationStyle:.flat,emphasisStyle:.default)
            }
        }
        let fingerprint=visibleKey
        let routeKey=fingerprint + String(map.traitCollection.userInterfaceStyle.rawValue) + trips.map{"\($0.refreshed?.timeIntervalSince1970 ?? 0)-\($0.phase(at:date).rawValue)"}.joined()
            + weather.sorted{$0.key<$1.key}.map{$0.key+$0.value}.joined() + "-\(Int(date.timeIntervalSince1970/60))"
        if delegate.frameKey != routeKey {
            delegate.frameKey=routeKey
            map.removeAnnotations(map.annotations)
            map.removeOverlays(map.overlays)
            var airports = Set(stations)
            if let focus {airports.insert(focus)}
            for t in trips {
                airports.insert(t.from)
                airports.insert(t.to)
                var coords=[t.from.coordinate,t.to.coordinate]
                let line=MKGeodesicPolyline(coordinates:&coords,count:2)
                if let density {
                    let visits = density.frequencies[FlightDensity.key(t)] ?? 1
                    line.title = "history-" + String(visits)
                } else { line.title = "route" }
                map.addOverlay(line,level:.aboveRoads)
                if t.phase(at:date) == .aloft {
                    let marker=RoutePin(t,at:date)
                    var flown=[t.from.coordinate,marker.coordinate]
                    let part=MKGeodesicPolyline(coordinates:&flown,count:2)
                    part.title="flown"
                    map.addOverlay(part,level:.aboveRoads)
                    map.addAnnotation(marker)
                }
            }
            map.addAnnotations(airports.map {RoutePin($0,weather:weather[$0.code])})
        }
        delegate.frameRoutes(map)
    }
    final class Delegate:NSObject,MKMapViewDelegate {
        var parent:RouteMap
        var centerKey="", frameKey=""
        var style:AtlasStyle?
        init(_ map:RouteMap) { parent=map }
        @MainActor func frameRoutes(_ map: MKMapView) {
            let size = map.bounds.size
            guard size.width > 120 && size.height > 100 else { return }
            let key = "\(parent.visibleKey)-\(parent.style.rawValue)-\(Int(size.width))-\(Int(size.height))-\(Int(parent.bottom))"
            guard key != centerKey else { return }
            centerKey = key
            if let focus = parent.focus {
                let radius: CLLocationDistance = parent.trips.isEmpty ? 25_000 : 5_500
                map.setRegion(MKCoordinateRegion(center: focus.coordinate, latitudinalMeters: radius,
                                                 longitudinalMeters: radius), animated: false)
                return
            }
            // Fit the entire great-circle arc in the exposed area above the sheet.
            // Split at the widest empty longitude gap, so Pacific routes stay short.
            let samples = parent.stations.map { MKMapPoint($0.coordinate) } + parent.trips.flatMap { trip in
                (0...24).map { MKMapPoint(trip.waypoint(Double($0)/24)) }
            }
            let points = samples.isEmpty ? [
                MKMapPoint(CLLocationCoordinate2D(latitude:47,longitude:-123)),
                MKMapPoint(CLLocationCoordinate2D(latitude:29,longitude:-75))
            ] : samples
            let world = MKMapRect.world.size.width
            let sorted = points.map(\.x).sorted()
            var gap = sorted[0] + world - sorted[sorted.count-1]
            var start = sorted[0]
            for (a, b) in zip(sorted,sorted.dropFirst()) where b-a > gap {
                start = b
                gap = b-a
            }
            let startY = points.map(\.y).min() ?? 0
            let endY = points.map(\.y).max() ?? startY
            let width = max(140_000,world-gap)
            let height = max(140_000,endY-startY)
            let rect = MKMapRect(x:start+(world-gap-width)/2,y:(startY+endY-height)/2,width:width,height:height)
            let overlap = max(0, min(parent.bottom, size.height-154))
            let tagBottom: CGFloat = parent.trips.count == 1 ? 52 : 32
            let padding = UIEdgeInsets(top:min(68,size.height*0.25),left:31,bottom:overlap+tagBottom,right:76)
            map.setVisibleMapRect(rect,edgePadding:padding,animated:false)
        }
        func mapView(_ map:MKMapView,rendererFor overlay:MKOverlay) -> MKOverlayRenderer {
            guard let line=overlay as? MKPolyline else { return MKOverlayRenderer(overlay:overlay) }
            let renderer=MKPolylineRenderer(polyline:line)
            if let title = line.title, title.hasPrefix("history-"), let count = Int(title.dropFirst(8)) {
                let weight = FlightDensity.Weight(count)
                renderer.lineWidth = weight.line
                renderer.lineCap = .round
                renderer.strokeColor = weight.color(dark: parent.style == .satellite || map.traitCollection.userInterfaceStyle == .dark)
                return renderer
            }
            let flown=line.title == "flown"
            renderer.lineWidth=flown ? 4.5 : 3
            renderer.lineCap = .round
            renderer.strokeColor=flown ? UIColor.systemCyan : UIColor.systemBlue.withAlphaComponent(0.68)
            return renderer
        }
        func mapView(_ mapView:MKMapView,viewFor annotation:MKAnnotation) -> MKAnnotationView? {
            guard let pin=annotation as? RoutePin else {return nil}
            let view=MKAnnotationView(annotation:pin,reuseIdentifier:nil)
            view.accessibilityLabel = pin.title
            view.isAccessibilityElement = true
            view.accessibilityTraits = .button
            if let airport = pin.airport {
                view.accessibilityIdentifier = "map.airport." + airport.code
                view.accessibilityLabel = "\(airport.city), \(airport.code)"
                view.accessibilityValue = pin.weather
                view.accessibilityHint = "Opens airport details"
            }
            if let trip = pin.flight {
                view.accessibilityIdentifier = "map.flight." + trip.flight
                view.accessibilityValue = trip.hasPosition(at: parent.date) ? "Reported position" : "Estimated position"
            }
            if pin.flight != nil {
                view.frame = CGRect(x: 0, y: 0, width: 34, height: 34)
                let spot = UIView(frame: view.bounds)
                spot.backgroundColor = UIColor.systemBlue
                spot.layer.cornerRadius = 17
                spot.layer.borderWidth = 2
                spot.layer.borderColor = UIColor.white.cgColor
                spot.isUserInteractionEnabled = false
                let plane = UIImageView(image: UIImage(systemName:"airplane"))
                plane.tintColor = .white
                plane.contentMode = .scaleAspectFit
                plane.frame = view.bounds.insetBy(dx: 6, dy: 6)
                plane.transform = CGAffineTransform(rotationAngle: pin.bearing - .pi / 2)
                spot.addSubview(plane)
                view.addSubview(spot)
                view.displayPriority = .required
                view.layer.shadowColor = UIColor.black.cgColor
                view.layer.shadowOpacity = 0.30
                view.layer.shadowRadius = 4
                view.layer.shadowOffset = .init(width: 0, height: 2)
            } else if let weather=pin.weather {
                let tag=UILabel()
                tag.font = .systemFont(ofSize:12,weight:.bold)
                tag.backgroundColor=UIColor.secondarySystemGroupedBackground
                tag.layer.cornerRadius=11
                tag.layer.masksToBounds=true
                tag.textAlignment = .center
                tag.text=weather
                tag.sizeToFit()
                view.frame=CGRect(x:0,y:0,width:tag.bounds.width+16,height:27)
                tag.frame=view.bounds
                view.addSubview(tag)
                view.displayPriority = .required
            } else if let airport = pin.airport, parent.stations.contains(airport) {
                view.frame = CGRect(x: 0, y: 0, width: 58, height: 44)
                let tag = UILabel(frame: CGRect(x: 1, y: 9, width: 56, height: 26))
                tag.font = .systemFont(ofSize: 12, weight: .bold)
                tag.textColor = .white
                tag.backgroundColor = .systemBlue
                tag.textAlignment = .center
                tag.layer.cornerRadius = 13
                tag.clipsToBounds = true
                tag.text = "★ " + airport.code
                tag.isUserInteractionEnabled = false
                view.addSubview(tag)
                view.layer.shadowOpacity = 0.25
                view.layer.shadowRadius = 3
                view.layer.shadowOffset = CGSize(width: 0, height: 1)
                view.displayPriority = .defaultHigh
                view.accessibilityValue = "Saved airport"
            } else if let airport = pin.airport, parent.trips.count == 1,
                      let trip = parent.trips.first, parent.density == nil {
                let other = trip.origin == airport.code ? trip.to : trip.from
                let difference = WorldPoint(0, other.lon - airport.lon).lon
                let text = UILabel()
                text.text = airport.city + "  " + airport.code
                text.textColor = .white
                text.backgroundColor = .systemBlue
                text.font = .systemFont(ofSize: 12, weight: .semibold)
                text.textAlignment = .center
                text.minimumScaleFactor = 0.75
                text.adjustsFontSizeToFitWidth = true
                text.layer.cornerRadius = 11.5
                text.clipsToBounds = true
                text.isUserInteractionEnabled = false
                text.sizeToFit()
                let width = max(54, min(134, text.bounds.width + 16))
                // Keep the annotation anchored at the airport even when the
                // city tag shifts inward at the edges of a fitted route.
                let x = difference >= 0 ? 21 : width - 21
                let above = abs(difference) < 3 && other.lat < airport.lat
                let y: CGFloat = above ? 38 : 20
                view.frame = CGRect(x: 0, y: 0, width: width, height: 58)
                view.centerOffset = CGPoint(x: width / 2 - x, y: 29 - y)
                text.frame = CGRect(x: 0, y: above ? 0 : 35, width: width, height: 23)
                let dot = UIView(frame: CGRect(x: x - 6.5, y: y - 6.5, width: 13, height: 13))
                dot.backgroundColor = .systemBlue
                dot.layer.cornerRadius = 6.5
                dot.layer.borderWidth = 2
                dot.layer.borderColor = UIColor.white.cgColor
                dot.isUserInteractionEnabled = false
                view.layer.shadowColor = UIColor.black.cgColor
                view.layer.shadowOpacity = 0.22
                view.layer.shadowRadius = 3
                view.layer.shadowOffset = CGSize(width: 0, height: 1)
                view.addSubview(text)
                view.addSubview(dot)
                view.displayPriority = .required
            } else {
                view.frame=CGRect(x:0,y:0,width:44,height:44)
                let count = pin.airport.flatMap { parent.density?.visits[$0.code] }
                let weight = FlightDensity.Weight(count ?? 1)
                let side: CGFloat = count == nil ? 10 : weight.dot
                let offset = (44 - side) / 2
                let point = UIView(frame: CGRect(x: offset, y: offset, width: side, height: side))
                let dark = parent.style == .satellite || mapView.traitCollection.userInterfaceStyle == .dark
                point.backgroundColor = count == nil ? .systemBlue : weight.color(dark: dark)
                point.layer.borderColor = (dark ? UIColor.black : .white).cgColor
                point.layer.borderWidth = count == nil ? 2 : 1
                point.layer.cornerRadius = side / 2
                point.isUserInteractionEnabled = false
                if let count { view.accessibilityValue = "\(count) visits" }
                view.addSubview(point)
            }
            return view
        }
        func mapView(_ mapView:MKMapView,didSelect view:MKAnnotationView) {
            guard let pin=view.annotation as? RoutePin else {return}
            mapView.deselectAnnotation(pin, animated:false)
            if let airport=pin.airport { parent.airportTapped(airport) }
            if let trip=pin.flight {parent.planeTapped(trip)}
        }
    }
}
