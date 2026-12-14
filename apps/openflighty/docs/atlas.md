# OpenFlighty | A flight from search to Passport

**Reference app**  Flighty – Live Flight Tracker by Flighty LLC. Founder Ryan Jones describes the original design process in [Apple’s developer interview](https://developer.apple.com/news/?id=970ncww4). The archived [US store listing](https://apps.apple.com/us/app/flighty-live-flight-tracker/id1358823008) identifies version 4.12.4, released on December 9, 2026, with iOS 18 as the minimum version. This date identifies the listing. Each public image may show a different release.

**Study date**  December 13, 2026. The task is to reconstruct the iPhone experience and identify what still needs observation. The device target is a portrait iPhone 17 Pro with a 402 × 874 point viewport, an English US locale and a UTC test clock. Examples in this guide are fictional. Checkpoints refer to the [OpenFlighty tests](../UITests/OpenFlightyUITests.swift). The source describes intended steps. An actual run and a matching capture are needed before a step can be marked passed.

## The design problem

At a crowded gate, a traveler should be able to answer three questions before scrolling. Which flight is mine? What changed? Where do I need to go? The design admits more information as the traveler asks for it. An itinerary row gives the route and the next important time. One tap brings the gates, terminals and local clocks into view. Pulling up reveals context for a delay, the plane’s history, connections and the passenger’s own booking details. After landing, the traveler can revisit the route as part of a long-running log.

Jones described the team exploring many paper alternatives and treating a row on an airport board as a constraint. The amount of available space changes from an iPhone detail view to an activity on the Lock Screen or the Dynamic Island. The flight’s phase determines what deserves that space. Before boarding the gate and countdown have priority. After takeoff the emphasis shifts to arrival. This explains why a visually faithful row with a stale time is a failed reproduction. Timing and hierarchy need separate checks. [Apple’s account of the design work](https://developer.apple.com/news/?id=970ncww4) and [Flighty’s product overview](https://flighty.com/) establish the intent.

### What can be established

| Question | Strongest evidence | Confidence and remaining work |
| --- | --- | --- |
| What does a populated itinerary look like? | [Vendor’s unframed home image](https://framerusercontent.com/images/vlfE0Wl45bH5wBpr2Wi1iZIvdk4.webp?width=636&height=1378) and [the sheet in three positions](https://cdn.macstories.net/001/2019-07-22-09-54-58.png) | High for the map and list relationship. Gesture physics and the latest top-level navigation require a recording. |
| How is an upcoming flight displayed? | [TPE to LAX](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/04/Taipei-to-Los-Angeles-flight-data.-FLIGHTY.jpg) and [HND to ORD](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/05/Wheres-my-plane-feature.-FLIGHTY.jpg) | High for the light scheduled state. The flights have different times and gates from the test. |
| What does crossing the Pacific look like in flight? | [Historical airborne DFW to ATL](https://www.travelcodex.com/wp-content/uploads/2019/09/IMG_6229-307x546.jpg) and [official offline behavior](https://flighty.com/help/offline-mode) | Medium for information hierarchy, low for current geometry and the exact location model. |
| How are friends handled? | [Flighty’s ownership rules](https://flighty.com/help/managing-friends-flights), [older friends list](https://thriftytraveler.com/wp-content/uploads/2023/01/Friends-flights-scaled.jpeg) and [framed friends design](https://framerusercontent.com/images/Mn37OnPMq0LOYgdU7ib4741mSM.webp?width=956&height=1389) | High for documented behavior, lower for the present-day visual treatment. |
| What does a traveler see after a year of flights? | [All-time Passport](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/08/Flighty-Passports-lifetime-tracker.-FLIGHTY.png), [annual Passport](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/08/Flighty-Passports-2026-tracker.-FLIGHTY.png) and [report chooser](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/08/A-lifetime-flight-log.-FLIGHTY.jpg) | High for these three visible states. The calculation rules for every report are only partially documented. |
| Are airport disruption and connection forecasts implemented? | [Airport board illustration](https://thriftytraveler.com/wp-content/uploads/2026/03/Flighty-airport-info.png) and [connection plan illustration](https://thriftytraveler.com/wp-content/uploads/2026/07/Connection-Assistant-scaled.png) | The product offers both. The study can show saved flights and calculate ground time. Prediction quality, live coverage and operational recommendations remain unverified. |

### Evidence boundaries

The [Mobbin aesthetic gallery](https://mobbin.com/explore/mobile/screens/aesthetic-apps) yielded [one branded card](https://mobbin.com/explore/mobile/screens/aesthetic-apps). The signed-in catalog search did not establish a full Flighty listing, sequence of screen IDs or recorded flows. [UI Land’s Flighty entry](https://uiland.design/screens/flighty/screens/9e854914-f56e-488e-9a8d-3961c875e31f) advertises a much larger catalog. Only the available [launch image](https://uiland.design/screens/flighty/screens/9e854914-f56e-488e-9a8d-3961c875e31f/screen/68b358b1-9050-4b59-86f3-fb7b79c8c51f) and [welcome image](https://uiland.design/screens/flighty/screens/9e854914-f56e-488e-9a8d-3961c875e31f/screen/b48eac0a-8b86-4116-b71f-7382cdefcccd) are used. Each checkpoint number below belongs to the study. None is a fabricated Mobbin ID.

The [Flighty site](https://flighty.com/), [press page](https://flighty.com/press) and [product support articles](https://flighty.com/help) are primary sources. The camera-ready images in the store listing and device mockups provide visual context. The [MacStories review](https://www.macstories.net/reviews/flighty-a-pro-level-ios-app-for-frequent-travelers/) and [Travel Codex walkthrough](https://www.travelcodex.com/a-test-drive-of-the-flighty-app-a-new-flight-tracking-tool/) supply the older progression of the sheet, search and detail. [Going](https://www.going.com/guides/flighty-review), [Thrifty Traveler](https://thriftytraveler.com/reviews/flighty-pro-app/) and [The Points Guy](https://thepointsguy.com/travel-gear/everything-you-need-to-know-about-flighty-app) fill in aircraft, status, friends and report views. The [departure planner](https://thriftytraveler.com/news/new-flighty-feature-time-to-leave/), [airport reporting](https://thriftytraveler.com/news/travel/flighty-airport-intelligence/) and [transfer plan](https://thriftytraveler.com/news/travel/flighty-upgrades-connection-assistant/) use editorial highlights or composites. The two [search](https://www.superduperui.com/apps/flighty/flows/flighty-search-1) and [creation](https://www.superduperui.com/apps/flighty/flows/flighty-create-1) demonstrations on SuperDuperUI are third-party reconstructions. They can suggest a navigation question, while a visual score requires original evidence.

[Image provenance](../references/public.json) records all 39 additional files with their publisher pages, image URLs, sizes and hashes. FX IDs refer to those files. P and V IDs refer to the [vendor media inventory](../references/official/media/metadata.json). G IDs refer to the [gallery inventory](../references/official/sources.json). The ten [App Store marketing images](../references/listing.json) are another set. Publisher media is held separately for comparison. No redistribution license or right to bundle it in OpenFlighty is assumed.

The [static evidence summary](rea.json) cross-checks a Mac package inventory and its Apple application graph. The two inspections agree on the artifact fingerprint. They account for one application, two extensions, 83 resource bundles and three executable entries. Names identify likely feature areas including the main card, suggestions, flight details, airport board, connection card, Passport, delay and aircraft reports, widgets and notifications. A resource name is a lead. It cannot establish an iPhone layout, an entitlement, a server response or a working interaction. The inventory retained an unexplored branch. No original iPhone execution or private service traffic underlies this guide.

The [first](https://framerusercontent.com/assets/SYTv7nXIQy8CViCphfLJSTNfjq0.mp4), [second](https://framerusercontent.com/assets/Qauhb6DkUEPEzSdTNAvRFj249w.mp4) and [third](https://framerusercontent.com/assets/gQ0YxySahVf23MDg6oEpQd2KY.mp4) site films contain interviews. The [fourth](https://framerusercontent.com/assets/vVd0ExZnUAqHn7Ghe5X6maGuY7o.mp4) animates airport-visit rankings and the [fifth](https://framerusercontent.com/assets/9zdSSRuq7JjtSGt70rp2q9qWekw.mp4) features a testimonial. Sampling these files established their subjects. None provides a continuous original search-to-landing interaction. Keep the films available for visual review and record the study separately. The source currently supplies no audio cue or timing reference that would justify reproducing a particular sound.

## 1. Find a flight and establish ownership

### Start with an empty archive

1. Launch with no flights. The [older splash](https://uiland.design/screens/flighty/screens/9e854914-f56e-488e-9a8d-3961c875e31f/screen/68b358b1-9050-4b59-86f3-fb7b79c8c51f) centers a small aircraft on a dark background. The [following image](https://uiland.design/screens/flighty/screens/9e854914-f56e-488e-9a8d-3961c875e31f/screen/b48eac0a-8b86-4116-b71f-7382cdefcccd) shows a gray map grid behind a broad white panel. The dark introductory callout lives close to the search path. A person can orient to the map and start adding a flight from the same surface.
2. Read the introductory offer in the context of [the first-flight policy](https://flighty.com/help/complimentary-flighty-pro-flight). Flighty describes complimentary tracking for a first flight and lists integrations excluded from that offer. [The subscription guide](https://flighty.com/help/why-subscribe) describes further services. A generic claim about free access should never be used to infer that every import or report was available.
3. OpenFlighty’s empty view instead introduces the study and offers fictional samples. Search is accessible without a network account, a provider key or a purchase. An independent sample should be identified both on the row and in shared text. The exercise should begin again with one saved flight to ensure the introductory state clears.
4. Check the route into the main sections. The recent [report chooser](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/08/A-lifetime-flight-log.-FLIGHTY.jpg) shows floating destinations for personal flights, friends, Passport and search. Earlier views organize their actions inside the map panel. OpenFlighty’s [itinerary](../Sources/OpenFlighty.swift) keeps the section menu in its heading. The [report overview](../Sources/PassportReports.swift) has [bottom controls](../Sources/PassportDestinations.swift) for My Flights, Friends, Passport and Search. Check that the last report card can scroll clear of the bar, including on a compact phone.

### Search by number or route

The [search guide](https://flighty.com/help/using-search) supports past, current and future flights and describes entry by number, airline or route origin. [The official keyboard example](https://framerusercontent.com/images/aTN4VmGmJJVwUf71vVf87i66iyk.png) demonstrates abbreviated numeric dates, named dates, a weekday and advancing to another field. The [older results list](https://www.travelcodex.com/wp-content/uploads/2019/09/IMG_6851-1-307x546.png) supplies row structure, dates, codeshare context and carrier filtering. No clean image confirms the modern full search form.

1. In [FlightSearch](../Sources/FlightSearch.swift), open Add Flight from the search row. Under Examples, the search matches all supplied terms against 26 fictional choices. Try BA178, BA 178, British and JFK LHR. Check that punctuation and case leave the intended result recoverable. A query with no matches should expose a clear route back to manual entry.
2. Use the date picker, then try Airport route. Select the origin and destination independently. Swap them. A reversed city pair must update the result set. The wall date selected on the device needs to become the departure airport’s calendar date, even when the device is a day ahead.
3. Select BA178 and inspect the review. Under the frozen clock the example departs JFK on December 13 at 08:05 EST and arrives at LHR at 20:05 GMT. The elapsed interval is seven hours. Local clocks differ by twelve hours because the endpoints use different time zones. At 11:00 UTC the expected departure is 125 minutes away.
4. Confirm Me or a friend. [Flighty’s friend guide](https://flighty.com/help/managing-friends-flights) makes the entry context important. Starting from Friends establishes an ownership default. A general search offers a confirmation choice. The study stores this decision on the trip and preserves a short recent-query list of up to eight entries.
5. Return to the itinerary, terminate the study and reopen without resetting its archive. BA178 should appear once. Add the same normalized number, route, local departure day and traveler. A second copy should be rejected. Change the traveler or day and verify that a distinct record can coexist. These are local identity rules in [Itinerary](../Sources/Itinerary.swift) and [FlightLibrary](../Sources/FlightLibrary.swift).

### If the flight cannot be found

[Flighty’s missing-flight article](https://flighty.com/help/cant-find-a-flight) identifies timetable publication and historical coverage as reasons for a lookup to fail. A lack of results does not establish that the traveler entered the wrong flight. Preserve the query and make correction, another day and manual entry available.

The [reference manual flow](https://flighty.com/help/using-search) asks for the airports and departure date when entering missing history. The [private-flight advice](https://flighty.com/help/private-flights) limits this path to completed journeys. The local [editor](../Sources/FlightEditor.swift) accepts future manual entries, requires a flight number and requires a valid arrival time. This difference makes the UA 128 exercise a local workflow. It does not demonstrate equivalent rules for historical and private flights.

Start a blank entry. The local form initially offers SFO to JFK with noon at the origin and a five-hour placeholder duration. Enter UA 128, select LAX and inspect the resulting clocks. Correct an invalid route with identical airports or a duration above 36 hours. Saving should lead to detail, where the synthetic route can be read back. Choose removal, cancel, reopen, and confirm the named trip. Relaunch the empty archive. [Flighty’s management guide](https://flighty.com/help/managing-my-flights) also describes deletion from list gestures and the action menu. The study’s tour only follows the detail path.

### Current-flight lookup

Live flights uses an optional provider and accepts a current flight number. The user supplies a session key. The date and route controls belong to the examples path. [LiveData](../Sources/LiveData.swift) checks response validity, finds a matching local departure day and airport pair on refresh, and retains the traveler, note, booking, cabin, seat and alert level. After a refresh, verify the saved row still matches what was requested. A failed request must leave previous data visible. Exercise a wrong-day response, an unknown airport, an exhausted quota and a canceled query with synthetic inputs. Keep URLs containing keys out of logs and videos.

This provider is independent of Flighty’s service. The [data-quality article](https://flighty.com/help/wrong-data) describes conflicting operational reports. A missing position or ambiguous flight assignment needs visible uncertainty in the app. No automatic assertion about airline truth follows from a successful HTTP response.

## 2. Track the itinerary on the map

### Read the home panel

The [unframed home reference](https://framerusercontent.com/images/vlfE0Wl45bH5wBpr2Wi1iZIvdk4.webp?width=636&height=1378) is the best guide to overall composition. A blue route map fills the background. A light rounded panel rises from the bottom with a short centered drag indicator, the itinerary name, utility actions and a search row. Three stacked flights organize the near future. A larger [device treatment](https://framerusercontent.com/images/JZ9Dncz1LQBBMiYFB2xM6LdA4.webp?width=956&height=1389) and a [one-flight dark crop](https://going-cms-strapi.s3.amazonaws.com/Flighty_2_89a97bdf58.webp) provide secondary examples. The eye can move down the countdown column and then across a row to confirm the city pair, airline and local times. A short headline and restrained separators allow a dense list to remain readable.

The [itinerary panel](../Sources/OpenFlighty.swift) has an eight-point inset, 36-point corners and a 38 × 4 point grip. On screens below 620 points wide, flight details fill the width and use 24-point upper corners. The list rests at 57.5 percent of the viewport. Details rest at 55.5 percent with actions above the clocks and 64 percent otherwise. The outer stops are 18 and 92 percent, with a minimum height of 130 points. Map tools require at least 176 exposed points and hide at 82 percent panel height. The spring uses a 0.42 response and 0.86 damping fraction unless Reduce Motion is enabled. These numbers describe implementation choices. The [three-state progression](https://cdn.macstories.net/001/2019-07-22-09-54-58.png) supports the interaction idea without measuring those constants.

On the seeded home screen, inspect the rounded 26-point heading, muted 47-point search box, 68-point status column, 16.5-point city names, 12-point flight metadata and 14-point endpoint labels. Countdown, date and airborne glyph occupy the same left column in different phases. Dotted circles identify samples. In larger accessibility sizes, verify that shortened strings do not obscure a gate change or a city name. Use the panel’s named Expand and Collapse actions to test the same interaction without a drag.

### Test map movement independently of the sheet

1. Pan the map while the panel is resting. Open map options at the top right, change street, satellite and terrain styles and recenter. Open weather independently. The airport button should lead to the directory and preserve a way back to the itinerary.
2. Select JL2. [RouteMap](../Sources/RouteMap.swift) uses MapKit geodesics and fits the camera by excluding the widest empty gap between longitudes. Check that the short route across the Pacific stays in view. A cyan segment marks elapsed progress. Selecting one trip isolates it. The active list shows up to ten journeys on the map. [History](../Sources/FlightHistory.swift) groups repeated routes and limits the display to 250 routes.
3. Check that the pins can be selected above the sheet, the aircraft points along the visible route and the lower endpoint is not hidden. Check the [airport labels](../Sources/AirportMapCallout.swift) as the map changes size. Each endpoint can use a compact airport code if the city would overlap the plane or another label. Tap a label to inspect the station. A marker may use reported coordinates. Without a report, the study places it using spherical interpolation between the two airports. [Flighty’s offline description](https://flighty.com/help/offline-mode) shows why an explicit estimate label is important.
4. Pull the panel to the highest stop. Scroll through the content, then collapse. The map should retain context throughout. The [expanded examples](https://cdn.macstories.net/001/2019-07-22-09-54-58.png) and [four detailed views](https://cdn.macstories.net/001/2019-07-22-10-16-17.png) explain which information can be exposed. Inspect the transition in a recording. A screenshot cannot reveal whether the map jumped, the sheet stole a scroll, or the header became unreachable.

## 3. Read an individual flight

### Scheduled and in flight

The [TPE to LAX image](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/04/Taipei-to-Los-Angeles-flight-data.-FLIGHTY.jpg) places a light flight sheet below a route map. The departure countdown, yellow D8 gate, strong times and blue sharing action organize the first glance. The [HND to ORD example](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/05/Wheres-my-plane-feature.-FLIGHTY.jpg) brings an airfield much closer and displays gate 146. The filename on the publisher’s asset suggests aircraft tracking, but the visible state is predeparture. State identification here follows what the picture actually shows. The [older scheduled panel](https://www.travelcodex.com/wp-content/uploads/2019/09/IMG_6893-307x546.jpg) helps distinguish stable hierarchy from a changing visual style.

In [FlightDetails](../Sources/FlightDetails.swift), the title remains at the top while the inspection area scrolls. A status card precedes two endpoint blocks. Each airport row opens its own detail view. The largest text is a 36-point local time. The terminal sits in a quieter secondary line with the day and zone. Gate and baggage labels use black text on yellow with different symbols. Missing fields should stay empty or show a dash. The divider carries scheduled duration and distance. Each value has a different source and needs to stay tied to the correct airport.

In the frozen itinerary, open JL2. It leaves Tokyo Haneda at 16:35 JST on December 13 and arrives in San Francisco at 08:45 PST that same local date. At 11:00 UTC, 205 of 550 scheduled minutes have elapsed. The percentage rounds to 37 percent, leaving 345 minutes or 5 hours 45 minutes. The example uses terminal 3 and gate 112 in Tokyo, terminal I and gate A8 at arrival. Tap either clock to [compare that instant](../Sources/FlightClockComparison.swift) in both cities, the device time zone and UTC. At departure, San Francisco reads 23:35 on December 12. At arrival, Tokyo reads 01:45 on December 14. On a changed flight, switch between the revised event and the original schedule. The [older DFW to ATL flight](https://www.travelcodex.com/wp-content/uploads/2019/09/IMG_6229-307x546.jpg) shows the relationship between an airborne plane, the clock and a luggage tag. It has a different screen shape and cannot establish the modern exact layout.

The study’s automatic status switches to boarding within 35 minutes, then to airborne at the adjusted departure and landed at the adjusted arrival. A supplied cancellation, diversion, airborne state or landing can override that progression. These thresholds are local assumptions. A provider report and a scheduled percentage answer different questions. A stale report should include its age, and an interpolated position should never read like an observed fix.

### Delayed, canceled, diverted or complete

1. Select AA101. The chosen departure is December 14 at 10:10 in New York. A 25-minute change produces 10:35. In Los Angeles the original 13:29 moves to 13:47 after an 18-minute change. Look for gate 32, both earlier values and a written explanation of lateness. The warning should survive grayscale and a screen reader.
2. Compare the [earlier forecast chart](https://going-cms-strapi.s3.amazonaws.com/Flighty_3_cdb08c9d50.webp) and [delay article](https://flighty.com/help/delay-predictions). Flighty describes keeping the airline’s reported schedule alongside a separate forecast based on the inbound aircraft. A stored number of late minutes cannot be presented as a predictive model. The red warning in the [promotional predictor](https://framerusercontent.com/images/EYRTweVcYensHCiPomDgYWfLKpw.webp?width=680&height=846) and [inbound-leg diagram](https://framerusercontent.com/images/KdgLFjrTKtWPI5BPI1eqxh8mY.png?width=1038&height=1038) supports emphasis, while an exact phone detail comparison still needs a predeparture delay capture.
3. Exercise cancellation separately. In the [Kenya cancellation example](https://thriftytraveler.com/wp-content/uploads/2023/01/Canceled-flight-bug-scaled.jpeg) a red warning band and two struck times communicate finality. Strike the obsolete times, show the canceled state in words and verify outstanding reminders are removed. With a diversion, the displayed airport needs an identified source. If a replacement is unknown, preserve the original itinerary and acknowledge the uncertainty.
4. For completed trips inspect the [late Honolulu arrival](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/05/New-York-to-Honolulu-flight-information.-FLIGHTY-1.jpg) and [early Geneva arrival](https://thriftytraveler.com/wp-content/uploads/2023/01/Map-and-flight-info-scaled.jpeg). Both keep scheduled and actual information legible. Arrival ends active tracking and places the personal journey in history. An early arrival belongs outside the sum of positive delays. Reopen the record to ensure its local dates survive the move.

### Look below the fold

The [expanded detail sequence](https://cdn.macstories.net/001/2019-07-22-10-16-17.png) shows successive information groups. The local editor exposes seat, cabin, confirmation, notes, terminals, gates, baggage, aircraft and registration. Use fictional data. Confirmation is hidden until explicitly revealed. A note can be selected in the record, so keep the field empty when recording ordinary flows. Replace a seat, save, reopen and read it back. The current UI tour types an additional character into the seat field. That action exercises the control, while an explicit readback is still needed to prove the intended replacement.

Open the aircraft card. [Flighty’s aircraft guide](https://flighty.com/help/where-is-my-plane) describes following the specific assigned aircraft up to 25 hours before departure, including preceding legs. An aircraft type can be common to hundreds of planes. A tail number narrows the identity. A known assignment can still change. Inspect [waiting for a registration](https://www.travelcodex.com/wp-content/uploads/2019/09/IMG_6912-307x546.png), [a populated inbound record](https://www.travelcodex.com/wp-content/uploads/2019/09/IMG_6211-307x546.png) and [a sequence of earlier legs](https://going-cms-strapi.s3.amazonaws.com/Flighty_5_77590f15fe.webp). The study can find matching registrations in its own library. For JA731J the saved JL2 record alone cannot establish its inbound journey. The [older technical view](https://www.travelcodex.com/wp-content/uploads/2019/09/IMG_6916-307x546.jpg) also shows airline shortcuts beyond the local aircraft summary.

Open Flight timeline. Read from scheduled departure through updated departure, observation time when supplied, planned arrival, revised arrival and baggage. [The timetable under a Boeing 787-9](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/05/Flighty-detailed-timetable.-FLIGHTY.jpg), [detailed dark timeline](https://thriftytraveler.com/wp-content/uploads/2023/01/Detailed-timeline-scaled.jpeg) and [event summary](https://going-cms-strapi.s3.amazonaws.com/Flighty_4_4f0c242735.webp) include taxi, gate and airborne distinctions. Preserve the difference between an airport gate event and movement in the air. The study has a smaller set of events and uses a dedicated modal. Compare only rows representing the same thing. Check the clock format here separately because this view formats its own times.

### Check gate and baggage assignments

The scheduled card in 035 has no saved gate. The terminal, gate and baggage rows still have a place on the card. A dash means no value was recorded. A yellow badge always carries a saved assignment. The neutral Add gate action is available for editable flights without a gate. The airport code opens the saved airport board and the clock still opens the time comparison. Select the terminal and gate line to inspect or edit that end of the itinerary.

The [gate sheet](../Sources/FlightGatePanel.swift) keeps both airports in one draft. Switching between airports preserves the entries. Cancel discards the entire draft. For the test itinerary UA 128 from SFO to LAX, enter terminal 2 and gate C12 at departure, terminal B and gate D6 at arrival and belt 17. These are manual test inputs. Reopen the flight and check the local airport arrivals board. Clearing D6 and 17 should leave terminal B and the SFO assignments intact.

The [draft](../Sources/FlightDay.swift) supports saved manual, calendar and example itineraries. The calendar event stays untouched. The provider view is read-only here. A competing edit to the same field requires reopening the sheet. A cancellation or diversion hides obsolete assignments in the clock, airport row and timetable, including accessibility text. The airport board only describes saved itineraries.

For comparison, 035 and 145 show the scheduled layout and 149 shows a completed flight. Check both airport blocks on a narrow phone and with large text. The flight number, route, gate data and underlying map vary across the public examples. The focused captures below document the local workflow and carry no new preview scores.

### Compare saved arrivals over 60 days

Open JL2, scroll past Flight timeline and choose Arrival History. [The cropped distribution in FX02](https://going-cms-strapi.s3.amazonaws.com/Flighty_3_cdb08c9d50.webp) shows a carrier forecast. Use it to compare the row order, summary metrics and bar arrangement only. The [local history](../Sources/ArrivalHistory.swift) describes saved outcomes. It cannot predict the next arrival or describe an airline’s full operation.

Flight matches the flight number and directed airport pair. JL2 has no previous match. Choose SFO to see AS331 and UA209 with unchanged times. All adds EK568 at 37 minutes late and 6E515 at 17 minutes early. Select the 30–44 minute band and open EK568’s timetable to compare the 20-minute departure change with the 37-minute arrival change.

The window runs from the same local time 60 calendar days ago to now, using the selected destination’s time zone and the scheduled arrival. Sample and personal records stay separate. The selected flight and friends’ trips are excluded. Personal flights require a saved terminal status. A missing provider arrival and a zero change share one stored value, so those provider records are omitted. Other provider times may reflect estimates. The percentages include cancellations and diversions once each. Late means 15 minutes or longer and only those delays enter the average. These thresholds describe the local report. Passport counts every positive adjustment.

### Leave for the airport and connect to the next flight

A reviewer’s [Minneapolis detail](https://thriftytraveler.com/wp-content/uploads/2026/11/Screenshot-2026-11-11-at-10.07.00-AM.jpg) locates a departure-planning row near the itinerary. The [planner](https://thriftytraveler.com/wp-content/uploads/2026/11/Screenshot-2026-11-11-at-10.12.14-AM.jpg) combines the drive, a buffer and time at the airport. The [activity picker](https://thriftytraveler.com/wp-content/uploads/2026/11/Screenshot-2026-11-11-at-10.13.14-AM.jpg) supports steps such as parking, returning a rental, check-in, passport control, security and boarding. Begin with a 15-minute drive and a ten-minute buffer. Change airport preparation and verify the recalculated departure-from-home recommendation. These marked-up images explain the logic. The original animation, traffic data and reminder scheduling are unobserved. The study currently has no equivalent planner.

For a connection, begin with JL2’s 08:45 San Francisco arrival and UA215’s 11:00 departure. The scheduled gap is 135 minutes. The local library looks for the first noncanceled later departure by the same traveler from the same airport with a scheduled gap under 24 hours. The value shown reflects any changes to both gate times. The card highlights a gap under 45 minutes and calls out overlapping schedules. Tap through to UA215 and verify JFK is now the destination.

[Flighty’s Connection Assistant](https://flighty.com/help/connection-assistant) also considers individual transfer steps and the airport’s minimum connection time. The [70-minute illustrated transfer](https://thriftytraveler.com/wp-content/uploads/2026/07/Connection-Assistant-scaled.png) shows why elapsed time is insufficient. A traveler may have to disembark, clear controls, claim and recheck a bag, travel between terminals, clear security and reach another gate. A seat can affect disembarkation. The public illustration cannot supply a model for an airport-specific likelihood of success. The local interval should remain a duration with a clear explanation of its scope.

## 4. Follow another traveler and decide what to share

1. Open Friends’ Flights. The [older light-on-dark view](https://thriftytraveler.com/wp-content/uploads/2023/01/Friends-flights-scaled.jpeg) shows a globe, a search entry and an airborne San Francisco to New York flight. The [newer vendor illustration](https://framerusercontent.com/images/Mn37OnPMq0LOYgdU7ib4741mSM.webp?width=956&height=1389) adds visible traveler choices above multiple rows. In the study inspect the All chip, select Maya and verify that her BA117 remains while Sam’s AA121 leaves both list and map. Return to All.
2. Add a friend’s flight from this list, then try the general search path. Choose who is flying before committing. Move ownership through a long press or the detail menu. Check that the traveler badge, reminders, selected list and report eligibility change together. [Flighty’s ownership guide](https://flighty.com/help/managing-friends-flights) documents both correction paths.
3. Mark a friend’s flight landed. The vendor describes retiring completed friend trips and excluding them from personal statistics. In the reviewed implementation the active friends list filters out landed records, while personal history explicitly requires a landed personal trip. Test the retirement rule explicitly after any change. A stored friend name represents a local itinerary label. No invitation service or accepted remote friendship was demonstrated.
4. Open the sharing preview from an individual detail, a filtered friend list and a history search. The [vendor travel card](https://framerusercontent.com/images/5dyiEl5a4JVJvKBpJbsZ3z3oo70.png?width=832&height=1494) presents a designed route summary. Local sharing sends plain itinerary text with route and times. A filtered list should export just the displayed records. The latest root view suppresses the action on Airports and empty lists. Check each preview carefully and cancel it. Neither confirmation codes nor private notes belong in ordinary shared text.
5. Check a data export independently. It is a broader operation and includes the traveler, aircraft, seat, cabin and source. The archive uses scheduled UTC instants. A user sharing a whole file needs to understand that it contains more information than a single flight preview.

### Alerts between opens

[Flighty’s notifications article](https://flighty.com/help/flighty-notifications) describes personal and friend preferences, gate changes, disruption and other operational events. [Crew Mode](https://flighty.com/help/crew-mode) suppresses selected low-priority notices for working travelers. [Live Activities and widgets](https://flighty.com/help/live-activities-widgets) put changing information on system surfaces while the app is closed. The [held-phone artwork](https://framerusercontent.com/images/GDi33xaHEKPBhjePJkTHsAMltLE.webp?width=867&height=932) shows the Lock Screen under a stack of flight notifications. The [developer interview](https://developer.apple.com/news/?id=970ncww4) describes the move from countdown to progress. Check a short airport code and a long city name at each phase before judging alignment on the Lock Screen or Dynamic Island.

The local detail toolbar groups an ellipsis, a reminder bell and Share. Off schedules nothing. Basics requests an advance reminder and an arrival reminder. All adds a departure-time reminder. A trip’s saved preference is separate from global device permission. [FlightLibrary](../Sources/FlightLibrary.swift) excludes examples and cancellations, skips scheduling under the checkpoint flag and caps pending requests at 60. A saved schedule cannot generate a gate-change push by itself. Permission denial, rescheduling, deletion and delivery each need their own check with disposable data outside the screenshot mode. The Mac archive’s two extensions provide structural clues only. No local phone extension or delivered notification is established by those names.

## 5. Turn history into a Passport

### Find a past trip

Choose Past Flights. The [older flight log](https://thriftytraveler.com/wp-content/uploads/2023/01/Flight-log-scaled.jpeg) places dated city pairs under a route map. In the study, completed personal flights appear newest first. Search a number, airline, airport pair or city. Verify an empty match can be cleared. Selecting an old flight should return to the same detail format as an active one, with the completed state and the historical local date visible. An option can include history in My Flights. Verify the active flights remain first and that a reopened record cannot be counted twice.

[Flighty’s historical map guide](https://flighty.com/help/meaning-of-past-flights-lines-and-dots) uses airport visits to size points and repeated routes to vary line thickness. Compare [one map key](https://framerusercontent.com/images/KSpt3sRW4qlqpttlDO3ml6Vbc.png) with [the other treatment](https://framerusercontent.com/images/yvLWVKANtoAUeMMZYl8B9HzTaRc.png). Test one occurrence, two through nine occurrences and ten or more. The local route map draws a bounded set of routes and the Passport draws its own paths. Equal-width paths and uniform points are still a visible gap against the published heat map.

Airport visits and unique airports answer separate questions. [The stop-counting examples](https://flighty.com/help/connections-and-layovers) distinguish a short through-connection from an extended stop and a round trip. A short transfer through one airport normally counts one visit. A ten-hour stop can count twice. A same-day return can also generate two visits. Changing from JFK to Newark uses two distinct airports. Check the exact eight-hour boundary against an observed record because the written ranges meet there. Counting a set of airport codes only answers how many distinct places appear in the archive.

### Open the all-time summary

1. Start at the [report chooser](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/08/A-lifetime-flight-log.-FLIGHTY.jpg). The current published image gives the purple Passport, red delay report and blue aircraft report separate destinations. In OpenFlighty, choose Flighty Passport from the itinerary menu and tap the title or down arrow on the cover to open Reports. Choose a month, then select Passport in the bottom bar. Check that the cover shows the same month and totals. Reopen Reports and try Friends, My Flights, the profile and Search separately.
2. Compare the [all-time portrait](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/08/Flighty-Passports-lifetime-tracker.-FLIGHTY.png) at 1206 × 2622 pixels to the selected All Time state. Its violet plane of land and ocean carries white arcs, flags and bright totals. It shows 494 flights, 870,230 miles, 86 days 8 hours, 116 airports and 33 airlines. Those values belong to that public picture. They are useful for testing number widths. The local fixture must produce its own totals.
3. Change the period. The [2026 portrait](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/08/Flighty-Passports-2026-tracker.-FLIGHTY.png) shows 53 journeys, while the [vendor image](https://framerusercontent.com/images/vKFilLHloGY89ttxCJdrqlhQKRM.webp?width=636&height=1380) and [2023 example](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/05/Flighty-2023-tracker.jpg) cover other years. They establish how period selection changes the map, counts and visual density. Revisit All Time, select a single month and tap a trip below the summary. Close detail and make sure the navigation destination still makes sense.
4. Inspect the [study Passport](../Sources/Passport.swift). The map uses bundled coastlines, sampled great-circle segments, a break where longitude wraps and a cap of 250 routes. Country flags are limited to thirteen. A translucent control row sits above the world map. The body uses a two-column score area, a small iridescent aviation mark, a thin gradient divider and a monospaced signature. A sample disclosure appears for fictional records. The list below permits a return to a flight.
5. Preview sharing. The [Passport guide](https://flighty.com/help/passport) describes sharable formats and access to friends’ reports. The cover and report overview use the [same period summary](../Sources/PassportMetrics.swift). Compare it to the visible count, units and time. Even for a one-flight period, check that it omits flight numbers, airport names and codes, booking references, seats and notes. Dismiss without sending. A saved friend label and an accepted relationship should remain separate concepts.

### Reconcile statistics independently

The [calculated fixture](../references/fixture.json) rebuilds the schedule using fictional offsets, converts both endpoints into their airport zones and groups history by origin-local date. At the test clock there are twelve personal trips and two friend records. JL2, UA215 and AA101 are still active or upcoming. The nine completed personal trips produce the following checks.

| Measure | Expected result |
| --- | --- |
| All time | 9 personal flights, 3,952 minutes, 12 distinct airports, 7 carriers and 7 country or territory codes |
| Flight time | 65 hours and 52 minutes, equivalent to 2 days 17 hours 52 minutes |
| July to December 2026 | 2, 1, 1, 1, 2 and 2 flights |
| By origin weekday | Sunday 5, Monday 1, Tuesday 1, Thursday 1, Saturday 1 |
| Most frequent aircraft | Airbus A380 with 3, Boeing 737 with 2, four other types with 1 each |
| Positive arrival delay | EK568 arrived 37 minutes late in the sample. The delayed AA101 is still upcoming. |

Open the statistics modal and compare [the weekday line chart](https://framerusercontent.com/images/5zYhfmhSxdRxu2m2UTsLqj5fhrE.png?width=736&height=1070) and [weekday bar chart](https://framerusercontent.com/images/M0clWeb38R2i6RQhGgf0otnOXTg.webp?width=736&height=1070) for chart vocabulary. The graph groups departures by month, weekday or year. The reviewed implementation now arranges weekdays from Monday through Sunday with zero values for unused days. Check the display order and absent weekdays separately. A direct Month selection needs a separate reference. A daylight-saving change or a midnight crossing should not move the origin date when the device time zone changes.

Choose aircraft. The [overview](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/05/Flighty-aircraft-stats.-FLIGHTY.jpg) uses a prominent aircraft illustration and top-three list. [The full ranking](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/05/Flighty-aircraft-type.-FLIGHTY.jpg) exposes additional measures and [the class and seat breakdown](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/05/Flighty-most-frequent-tail-numbers.-FLIGHTY.jpg) extends the report to frequent registrations. Open the local [aircraft report](../Sources/AircraftReport.swift). Its [aircraft profiles](../Sources/AirframeIllustration.swift) are drawn by family. Compare rankings by flights, time and distance. Tap a ranking, cabin, seat or registration to see its [contributing flights and saved times](../Sources/AircraftBreakdown.swift). Change period, then check that each list and total uses just those completed personal flights. A missing registration should never be inferred from an illustration. The [aircraft tile](https://framerusercontent.com/images/srmIJIWfntZ9ZgeLEC67Dz32Tk.png?width=968&height=1360) demonstrates report styling and the [published Passport page](https://flighty.com/passport) gives context for the travel retrospective.

## 6. Inspect an airport and its conditions

Begin from the airport tool or an endpoint in detail. The [promotional entry sequence](https://thriftytraveler.com/wp-content/uploads/2026/03/Flighty-Update.png) links a map selection to a conditions panel. [The globe treatment](https://framerusercontent.com/images/zSsOOW5ma81eRwzKwh8lVhsiA.webp?width=2000&height=960) and [a Los Angeles disruption card](https://framerusercontent.com/images/t0SKGu4SQ4wZaHsCcdGPOxNSH2U.webp?width=968&height=1360) help establish focus. [Flighty Airports](https://flighty.com/airports) explains what the traveler is supposed to learn about current conditions and likely disruptions. The [help article](https://flighty.com/help/flighty-airports) describes airport-wide arrivals and departures, hourly performance, forecasts, favorite alerts and airport statistics.

1. In [AirportBoard](../Sources/AirportBoard.swift), inspect the saved SFO, JFK and LAX entries and the separate popular-airports list. Search LHR. The bundled index contains 7,917 airport records. The search folds case and accents, prioritizes an exact airport code, then prefixes, hub matches and remaining codes. It returns up to forty results. Try EGLL and London as alternate paths to Heathrow.
2. Open London Heathrow. Check that the airport code, name, local time, location and 204-point map region agree. Favorite the airport, close the view and confirm it survives a relaunch. Long press the directory row to remove the favorite. A local saved airport does not itself imply a live alert subscription.
3. Switch between Departures and Arrivals. The seeded archive has Maya’s BA117 leaving LHR and the completed SQ322 arriving. These are itinerary records. The [airport board composite](https://thriftytraveler.com/wp-content/uploads/2026/03/Flighty-airport-info.png) shows hourly changes, operations and ranked routes across an airport. The [disruption composite](https://thriftytraveler.com/wp-content/uploads/2026/03/Flighty-departure-performance.png) mixes airport labels, so use it only to evaluate information hierarchy. Neither composite supplies valid Heathrow readings.
4. Load weather only by explicitly choosing a station. [The observation service in the study](../Sources/LiveData.swift) uses the US Aviation Weather Center, requires a four-character station, caches a returned observation for ten minutes and spaces new requests by at least one second. Select an airport label and check that [the station report](../Sources/StationReport.swift) reuses the same valid observation, preserving its original fetch time and any example label. Check that a different station cannot inherit the reading. Clear it and verify the map label disappears. Try reopening the same station after ten minutes. Try both temperature units, an absent temperature and toggling the route layer. Station weather alone cannot establish an airport’s delay cause or predicted recovery.

## 7. Move data in and out of the archive

[Flighty’s management overview](https://flighty.com/help/managing-my-flights) describes search, forwarding, synchronization and bulk import. The useful end-to-end test starts with one trip, introduces a second copy by a different route and ends with a single correct record. Keep integrations distinct because their inputs and deletion semantics differ.

| Entry or exit | Published behavior | Study coverage and concrete check |
| --- | --- | --- |
| [Calendar import](https://flighty.com/help/calendar-import) | A user chooses calendars to monitor. Matching can include historical events and continue in the background. | The study requests permission and scans upcoming events over 180 days. It ignores all-day events and uses candidate airport tokens in the title. Two final three-letter words can accidentally look like a route. Inspect the preview and decline false matches. |
| [Calendar export](https://flighty.com/help/calendar-export) | The service can maintain an event when flight details change. | The EventKit editor opens with scheduled times, origin time zone, airport name and a text summary. Cancel once and save once. Confirm a static event is described accurately. |
| [Duplicate calendar entries](https://flighty.com/help/troubleshoot-calendar-sync) | A shared calendar or multiple writers can produce duplicate flight events. | Reimport an exported fictional flight, check the identity key and compare event count with trip count. |
| [Email forwarding](https://flighty.com/help/email-forwarding) | The user forwards a supported confirmation. Unsupported messages can fail to parse. | There is no local forwarding service. Use a synthetic message body for acceptance design and leave actual mail unsent. |
| [TripIt synchronization](https://flighty.com/help/tripit-sync) | Flighty describes one-way import, temporary unmatched flights and specific deletion behavior. | No linked account was used. Check eventual matching and changes separately if the service is implemented. |
| [Bulk history import](https://flighty.com/help/importing-flights) | Several travel-log services are supported as sources. | The local CSV is an export. It carries scheduled UTC times and includes optional seat, cabin and friend columns. Validate quoting, formula-like prefixes and non-ASCII values in a disposable file. |
| [Account continuity](https://flighty.com/help/account-sync) | Flighty documents synchronizing devices through iCloud. | The local JSON archive uses atomic protected writes. A corrupt record halts further writes to preserve the existing file. Check recovery before testing erase in a disposable archive. |

Open the profile to inspect name, appearance, 24-hour time, units, history preference, reminder controls and optional provider connection. Change each preference separately. Remove samples while retaining a manual trip, clear recent searches and confirm a full reset only in a dedicated test archive. A session key is held in memory, so reopening should require a new connection. Keep all capture runs free of personal calendars, live provider credentials and actual booking information.

## 8. Run a comparison that can be repeated

Use the permitted remote test device for execution. The [UI tests](../UITests/OpenFlightyUITests.swift) use English and en_US. Set the device time zone to UTC. The study flag `-checkpoints` uses `FlightStudy.json` and a frozen clock of December 13, 2026 at 11:00 UTC. The additional `-fresh` flag clears only that study file. The `-sample` option creates Jamie Lee, three saved airports, 24-hour display, twelve personal journeys and two friends. For the five baseline methods below, start both empty-library flows without samples and omit the reset flag on relaunch in the first method.

| Method | Planned captures | State at entry |
| --- | --- | --- |
| `testLandingAndSearch` | 001–008 | Empty. Add BA178 and reopen the same archive. |
| `testItinerary` | 009–018 | Seeded. Inspect JL2 and the changed AA101 times. |
| `testFriendsAndPassport` | 019–026 | Seeded. Follow Maya, open history and compare travel totals. |
| `testAirportsAndProfile` | 027–032 | Seeded. Search LHR, star it and inspect local settings. |
| `testManualFlight` | 033–036 | Empty. Save UA 128 and remove it. |

The focused checks below extend the baseline. These numbers describe planned attachments. Use the method result, screenshots and recording from the same build to verify each flow.

| Method | Planned captures | What to check |
| --- | --- | --- |
| `testClockComparisonAndOriginalSchedule` | 221–224 | The same instant across dates and zones, then original and revised arrival times. |
| `testAircraftRankingContributorsAndSavedTimes` | 225–230 | Period-specific aircraft, cabin, seat and registration lists and a saved timetable. |
| `testWeatherMapAndObservationHandoff` | 231–234 | An example station observation on the globe and map, station details and clearing the reading. |
| `testReportDestinationsAndPeriodReturn` | 235–237 | Bottom bar clearance, the selected period on return, personal and friend itineraries, profile and flight search. |
| `testArrivalHistoryScopeAndSavedTimeline` | 238–242 | An empty flight match, destination and all-flight distributions, a contributing late flight and its saved timetable. |
| `testGateAssignmentsAndBaggageAcrossLaunch` | 243–249 | Unknowns, manual departure and arrival assignments, saved details, the local arrivals board and clearing two fields in the timetable. |

Each screenshot is retained with its checkpoint name and a `--at-` suffix carrying Unix milliseconds. Preserve the suffix to align a recording with the screen transitions. Check each artifact before scoring. A menu animation caught mid-transition, an empty tile while the map is loading and a permission alert all need investigation. Do not infer that every state was reached by counting test declarations.

### How to rank evidence

1. Record the build, device dimensions, system version, locale, appearance, text size, map state and selected period. Keep an uncropped pair for audit. For scoring, preserve aspect ratio and define any excluded status-bar or dynamic-map region on both sides.
2. Start with [home](https://framerusercontent.com/images/vlfE0Wl45bH5wBpr2Wi1iZIvdk4.webp?width=636&height=1378), [scheduled detail](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/04/Taipei-to-Los-Angeles-flight-data.-FLIGHTY.jpg) and the [all-time Passport](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/08/Flighty-Passports-lifetime-tracker.-FLIGHTY.png). Measure map-to-panel split, header alignment, edge inset, row spacing, typography, icon placement, gate treatment and the position of actions. Compare one state at a time. A route mismatch, a differently sized number or a different map zoom should be disclosed when interpreting a score.
3. Two tests show scheduled detail. Count their results separately as workflows, then group them under the same layout when summarizing breadth. The full-state group therefore has four checkpoint candidates for three layouts. Five legacy screens deserve a separate historical review and five more support only a named component. Nine context images and thirteen unpaired states have no usable whole-screen score.
4. For an inset component, first identify the same semantic object on both sides. A gate-departure row can be compared with a gate-departure row. A modal timetable cannot be given a meaningful full-screen score against a larger technical report. Keep the crop coordinates, source file and component name beside the result.
5. Check interaction separately from appearance. Repeat a panel drag, date correction, ownership switch, back transition and confirmed deletion. Pair the timeline of actions with the actual recording, including wait states and cancellations. Use screen-reader navigation and large text to check labels, focus restoration and clipped city or airport names. No complete original recording is present, so any motion score against a product film would misstate the evidence.

The [comparison guide](../references/checkpoints.json) describes each proposed match and its limitations. The separate [runner configuration](pairs.json) identifies which pairs the capture pipeline actually attempts. [The issue list](issues.json) provides 29 implementation and validation tasks across five milestones. An outstanding behavior belongs in that list even when a visually convincing frame exists.

## Screen-by-screen checkpoint guide

Each entry follows the action in the study test, explains the check a reviewer should make and links to the best evidence available for that state. The links point to the public publisher or original file. For historical and composite sources, follow the comparison limits before calculating a similarity score.

### Add a flight and reopen it

<a id="s001"></a>
**001 · Welcome**  `flighty-001-welcome`

Launch a new library. Locate search without subscribing or granting access. The gray grid in the reference may indicate the map has not loaded. Verify the search field, heading, offer position and the visible portion of the map independently. The sample action belongs to the study.

**Historical comparison**  White starter panel over a map. The historical offer banner is missing in the study. [Source](https://flighty.com/help/complimentary-flighty-pro-flight) · [G02](https://uiland.design/screens/flighty/screens/9e854914-f56e-488e-9a8d-3961c875e31f/screen/b48eac0a-8b86-4116-b71f-7382cdefcccd) · [G01](https://uiland.design/screens/flighty/screens/9e854914-f56e-488e-9a8d-3961c875e31f/screen/68b358b1-9050-4b59-86f3-fb7b79c8c51f)

<a id="s002"></a>
**002 · Map options**  `flighty-002-map`

Open the map options menu and dismiss it outside the menu. After a style change verify the checkmark and appearance agree. The tour opens the menu and dismisses it outside, so persistence and recentering require a follow-up interaction.

**No matching image**  No matching menu capture. Inspect selected map style and reset behavior. [Source](https://flighty.com/)

<a id="s003"></a>
**003 · Weather controls**  `flighty-003-weather`

Open weather from the empty map, inspect the station list and close. Inspect the initial on-route toggle and a missing-station state. A successful network observation requires a separate controlled scenario. The empty tour should not depend on it.

**No matching image**  Weather observations and airport disruption forecasts require different data. [Source](https://flighty.com/help/flighty-airports)

<a id="s004"></a>
**004 · Add Flight**  `flighty-004-search`

Open Add Flight. Check source, editable date, query and manual fallback. Check that the source selector and the date can be understood before typing. Compare the official examples with keyboard behavior. Do not assign a full form score to this small reference fragment.

**Component only**  Only the official keyboard and entry example are evidenced. [Source](https://flighty.com/help/using-search) · [FX19](https://framerusercontent.com/images/aTN4VmGmJJVwUf71vVf87i66iyk.png)

<a id="s005"></a>
**005 · BA178 result**  `flighty-005-result`

Type BA178 and identify the JFK to LHR row. BA178 must resolve to the British Airways example from New York to London. Inspect both time zones before choosing it. A carrier-filter button shown in an older result is a separate feature.

**Historical comparison**  Legacy result with codeshares and airline filter. Modern result typography is unknown. [Source](https://flighty.com/help/using-search) · [FX10](https://www.travelcodex.com/wp-content/uploads/2019/09/IMG_6851-1-307x546.png) · [FX19](https://framerusercontent.com/images/aTN4VmGmJJVwUf71vVf87i66iyk.png)

<a id="s006"></a>
**006 · Confirm Flight**  `flighty-006-confirm`

Choose BA178, inspect date, route and traveler before confirming. The candidate route and local dates should remain visible while choosing the traveler. After changing ownership, check that the destination list and button label agree.

**No matching image**  Confirmation is documented. No corresponding portrait screenshot. [Source](https://flighty.com/help/managing-friends-flights)

<a id="s007"></a>
**007 · Scheduled departure**  `flighty-007-detail`

Save BA178 and inspect scheduled detail at the default stop. The first saved BA178 should present two endpoint blocks, a status and a way to return. The source has Live Share and Alternatives above the timing content. Local actions sit in the lower toolbar.

**Comparable state**  Compare the map, title, status, timing and gate card. Gate, dates and routes vary. [Source](https://flighty.com/help/managing-my-flights) · [FX24](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/04/Taipei-to-Los-Angeles-flight-data.-FLIGHTY.jpg) · [FX23](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/05/Wheres-my-plane-feature.-FLIGHTY.jpg) · [FX12](https://www.travelcodex.com/wp-content/uploads/2019/09/IMG_6893-307x546.jpg)

<a id="s008"></a>
**008 · Restored itinerary**  `flighty-008-relaunch`

Close detail. Terminate and reopen without deleting the study archive. Find BA178 once. Preserve the study file for this launch. Confirm that BA178 occurs exactly once and is still on the intended day. The test permits a fallback to history, which merits inspection if reached.

**Component only**  Reference shows one flight row. Relaunch persistence needs an assertion. [Source](https://flighty.com/help/account-sync) · [FX01](https://going-cms-strapi.s3.amazonaws.com/Flighty_2_89a97bdf58.webp)

### Inspect a flight and its aircraft

<a id="s009"></a>
**009 · My Flights**  `flighty-009-home`

Seed Jamie Lee and position the panel at the default My Flights stop. Three records must be in view at the initial stop. Confirm JL2 is the airborne row. Compare the search box, panel corner, heading baseline, left status column and amount of map left above the sheet.

**Comparable state**  Compare map split, heading, search and three-row density. Use the unframed image first. [Source](https://flighty.com/) · [P03](https://framerusercontent.com/images/vlfE0Wl45bH5wBpr2Wi1iZIvdk4.webp?width=636&height=1378) · [P14](https://framerusercontent.com/images/JZ9Dncz1LQBBMiYFB2xM6LdA4.webp?width=956&height=1389) · [FX17](https://cdn.macstories.net/001/2019-07-22-09-54-58.png)

<a id="s010"></a>
**010 · Airborne tracking**  `flighty-010-tracking`

Select JL2 and inspect the airborne position, clocks and countdown. The route should be isolated. Check for a 37 percent estimate, gate 112 and a 345-minute remaining interval. The public flight shows landing in 36 minutes, so the duration itself should differ.

**Historical comparison**  Low-resolution older airborne state. Use as a structural comparison only. [Source](https://developer.apple.com/news/?id=970ncww4) · [FX16](https://www.travelcodex.com/wp-content/uploads/2019/09/IMG_6229-307x546.jpg)

<a id="s011"></a>
**011 · Flight actions**  `flighty-011-actions`

Show flight actions and check the selected flight remains visible behind the menu. Check edit, traveler reassignment, calendar and removal in the menu, then tap outside. Returning to the same flight should preserve disclosure and scroll state.

**No matching image**  The help article documents available actions but a current menu crop is missing. [Source](https://flighty.com/help/managing-my-flights)

<a id="s012"></a>
**012 · Reminder options**  `flighty-012-alerts`

Open alert choices for JL2 and inspect the current selection. A selection mark should distinguish the saved reminder level. Close the menu without changing the choice. The system-permission path is a separate branch outside this test.

**No matching image**  Official preferences and local reminders have different coverage. [Source](https://flighty.com/help/flighty-notifications)

<a id="s013"></a>
**013 · Expanded detail**  `flighty-013-expanded`

Drag upward from the flight sheet and observe the transition to scrolling content. Watch whether the grip takes the gesture and whether the newly visible body can scroll. Compare the fixed flight title and map visibility to the three positions in the composite.

**Context only**  Multi-device graphics show stops and content order. The exact stop and gesture timing are unknown. [Source](https://developer.apple.com/news/?id=970ncww4) · [FX17](https://cdn.macstories.net/001/2019-07-22-09-54-58.png) · [FX18](https://cdn.macstories.net/001/2019-07-22-10-16-17.png)

<a id="s014"></a>
**014 · Booking editor**  `flighty-014-editor`

Open the booking editor and check the displayed seat before appending a character. Verify that the passenger form opens for JL2 and the initialized seat is 12A. The test types a character and saves. A reliable field test should select all, replace the value and read it back.

**No matching image**  No clean editor image. Saving needs a subsequent field read. [Source](https://flighty.com/help/managing-my-flights)

<a id="s015"></a>
**015 · Journey information**  `flighty-015-journey`

Scroll down after saving. Inspect trip, connection and aircraft affordances. One onward option should connect at SFO. Inspect the available gap and the traveler context. If the transfer card has scrolled past the viewport, review the preceding footage.

**Context only**  Connection artwork shows transfer stages and risk outside the scope of local next-leg matching. [Source](https://flighty.com/help/connection-assistant) · [FX18](https://cdn.macstories.net/001/2019-07-22-10-16-17.png) · [FX39](https://thriftytraveler.com/wp-content/uploads/2026/07/Connection-Assistant-scaled.png) · [FX13](https://www.travelcodex.com/wp-content/uploads/2019/09/IMG_6916-307x546.jpg)

<a id="s016"></a>
**016 · Aircraft assignment**  `flighty-016-inbound`

Open the aircraft record. Distinguish a registration and matching flights from an inbound assignment. Check the aircraft name and JA731J. A list containing the same current record supplies no preceding-leg evidence. Try a second synthetic record with the same registration in a separate run.

**Component only**  The pictured service has several actual inbound legs. Local fixtures can have none. [Source](https://flighty.com/help/where-is-my-plane) · [FX04](https://going-cms-strapi.s3.amazonaws.com/Flighty_5_77590f15fe.webp) · [FX15](https://www.travelcodex.com/wp-content/uploads/2019/09/IMG_6211-307x546.png) · [FX14](https://www.travelcodex.com/wp-content/uploads/2019/09/IMG_6912-307x546.png)

<a id="s017"></a>
**017 · Flight timeline**  `flighty-017-timeline`

Open the timetable and compare scheduled and adjusted departure and arrival events. Inspect a planned departure and arrival in local zones. A timeline with adjusted times requires an additional delayed example. Never fill missing taxi times with inferred values.

**Component only**  Compare event rows inside the table. The surrounding aircraft view and dedicated modal differ. [Source](https://flighty.com/help/where-is-my-plane) · [FX30](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/05/Flighty-detailed-timetable.-FLIGHTY.jpg) · [FX08](https://thriftytraveler.com/wp-content/uploads/2023/01/Detailed-timeline-scaled.jpeg) · [FX03](https://going-cms-strapi.s3.amazonaws.com/Flighty_4_4f0c242735.webp)

<a id="s018"></a>
**018 · Delayed flight**  `flighty-018-delayed`

Select AA101 and inspect changed departure and arrival times. The departure and arrival adjustments differ by seven minutes. Confirm the two airport clocks and the late status independently. A prediction notice and an observed timetable change need different words.

**Context only**  A framed delay prediction and device sequence document delay emphasis. A late arrival or cancellation would be the wrong phase. [Source](https://flighty.com/help/delay-predictions) · [FX18](https://cdn.macstories.net/001/2019-07-22-10-16-17.png) · [P05](https://framerusercontent.com/images/EYRTweVcYensHCiPomDgYWfLKpw.webp?width=680&height=846)

### Switch travelers and review history

<a id="s019"></a>
**019 · Destinations**  `flighty-019-desk`

Open the top-level FlightDesk menu and review its destinations. Check that all available destinations, selected state, Passport and calendar import can be reached. Compare this menu with the separate bottom controls on the report overview.

**Context only**  The reference shows navigation on the report overview. This baseline image shows the itinerary menu. [Source](https://flighty.com/help/passport) · [FX27](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/08/A-lifetime-flight-log.-FLIGHTY.jpg)

<a id="s020"></a>
**020 · Friends’ Flights**  `flighty-020-friends`

Choose Friends’ Flights. Confirm Maya and Sam are separate from personal rows. Confirm one visible record per traveler, the All control and a way to add another trip. Keep the initial personal count for comparison after the switch.

**Historical comparison**  Historical dark list and secondary framed promotional image. Theme, headcount and screen crop differ. [Source](https://flighty.com/help/managing-friends-flights) · [FX05](https://thriftytraveler.com/wp-content/uploads/2023/01/Friends-flights-scaled.jpeg) · [P13](https://framerusercontent.com/images/Mn37OnPMq0LOYgdU7ib4741mSM.webp?width=956&height=1389)

<a id="s021"></a>
**021 · Maya’s flights**  `flighty-021-filter`

Tap Maya and verify the Sam flight disappears from both list and map. After choosing Maya, BA117 should remain and AA121 should leave the displayed list. Open a synthetic share preview separately to check that Sam’s route is excluded.

**Context only**  The promotional screen shows chips. It cannot prove filter behavior. [Source](https://flighty.com/help/managing-friends-flights) · [P13](https://framerusercontent.com/images/Mn37OnPMq0LOYgdU7ib4741mSM.webp?width=956&height=1389)

<a id="s022"></a>
**022 · Past Flights**  `flighty-022-history`

Switch to Past Flights and inspect the latest completed personal routes. AS331 and UA209 are the two most recent personal completions. Compare their order and airport dates. A flight with a positive delay but a future arrival belongs outside history.

**Historical comparison**  Legacy dark list, with separate official diagrams for map weighting. [Source](https://flighty.com/help/meaning-of-past-flights-lines-and-dots) · [FX06](https://thriftytraveler.com/wp-content/uploads/2023/01/Flight-log-scaled.jpeg) · [FX20](https://framerusercontent.com/images/KSpt3sRW4qlqpttlDO3ml6Vbc.png) · [FX21](https://framerusercontent.com/images/yvLWVKANtoAUeMMZYl8B9HzTaRc.png)

<a id="s023"></a>
**023 · All-time Passport**  `flighty-023-passport`

Open Flighty Passport on All Time and check the map, flags and totals. Use the all-time selection. The dark purple map, route arcs, flag density, five summary metrics and access to reports deserve separate visual checks. Reconcile the nine-flight fixture before inspecting color.

**Comparable state**  Use the all-time iPhone capture. The marketing asset and the annual capture have different period selections. [Source](https://flighty.com/passport) · [FX26](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/08/Flighty-Passports-lifetime-tracker.-FLIGHTY.png) · [P04](https://framerusercontent.com/images/vKFilLHloGY89ttxCJdrqlhQKRM.webp?width=636&height=1380) · [FX25](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/08/Flighty-Passports-2026-tracker.-FLIGHTY.png)

<a id="s024"></a>
**024 · Monthly statistics**  `flighty-024-statistics`

Open the report from the passport card. Inspect month totals. Reconcile the six displayed months against July through December. The published illustration has Weekday selected. A month-for-month comparison remains open.

**Context only**  The pictured line chart has Weekday selected. It provides context for controls only. A monthly chart remains unobserved. [Source](https://flighty.com/help/passport) · [P17](https://framerusercontent.com/images/5zYhfmhSxdRxu2m2UTsLqj5fhrE.png?width=736&height=1070)

<a id="s025"></a>
**025 · By weekday**  `flighty-025-weekdays`

Change the grouping to Weekday. Check totals and axis order. The full axis should run Monday to Sunday. Check that Wednesday and Friday are zero, Sunday is five and each remaining day has one departure. A correct total alone cannot validate the axis order.

**Context only**  The vendor device illustration supports chart content. It has a different canvas and theme. [Source](https://flighty.com/help/passport) · [P18](https://framerusercontent.com/images/M0clWeb38R2i6RQhGgf0otnOXTg.webp?width=736&height=1070)

<a id="s026"></a>
**026 · Aircraft ranking**  `flighty-026-aircraft`

Scroll to the ranking and choose Aircraft. Inspect counts by type. Select the aircraft grouping after scrolling. Verify that A380 leads with three and Boeing 737 follows with two. The source supports comparing label and bar hierarchy within one section.

**Component only**  Compare ranking rows only. The reference is an independent report with multiple measures. [Source](https://flighty.com/help/passport) · [FX29](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/05/Flighty-aircraft-type.-FLIGHTY.jpg) · [FX28](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/05/Flighty-aircraft-stats.-FLIGHTY.jpg) · [P19](https://framerusercontent.com/images/srmIJIWfntZ9ZgeLEC67Dz32Tk.png?width=968&height=1360)

### Find Heathrow and inspect settings

<a id="s027"></a>
**027 · Airport directory**  `flighty-027-airports`

Open Airports and inspect saved airports before searching. Verify that the airport list opens independently of a selected flight. The saved group should contain the three seeded airports. A repeated code in the separate popular list should remain distinguishable.

**Context only**  Marketing art shows navigation and globe treatment. No clean directory capture. [Source](https://flighty.com/help/flighty-airports) · [FX37](https://thriftytraveler.com/wp-content/uploads/2026/03/Flighty-Update.png) · [P20](https://framerusercontent.com/images/zSsOOW5ma81eRwzKwh8lVhsiA.webp?width=2000&height=960)

<a id="s028"></a>
**028 · Heathrow search**  `flighty-028-airport-search`

Search for LHR. Confirm London Heathrow ranks first. Enter LHR and verify that London Heathrow is the intended match. Use the airport code as an accessibility target. Follow up with EGLL to test recognition of a station identifier.

**No matching image**  Search results are specific to the bundled directory. [Source](https://flighty.com/help/flighty-airports)

<a id="s029"></a>
**029 · Airport detail**  `flighty-029-airport`

Open LHR and inspect location, optional weather and saved departures. The initial departures view should identify its itinerary scope. Look for BA117 and local time in London. The comparison art supports visual hierarchy alone.

**Context only**  Publisher images are composites. An itinerary subset cannot validate airport-wide conditions. [Source](https://flighty.com/airports) · [FX36](https://thriftytraveler.com/wp-content/uploads/2026/03/Flighty-departure-performance.png) · [FX37](https://thriftytraveler.com/wp-content/uploads/2026/03/Flighty-Update.png) · [FX38](https://thriftytraveler.com/wp-content/uploads/2026/03/Flighty-airport-info.png) · [P21](https://framerusercontent.com/images/t0SKGu4SQ4wZaHsCcdGPOxNSH2U.webp?width=968&height=1360)

<a id="s030"></a>
**030 · Saved airport**  `flighty-030-favorite`

Toggle the LHR favorite, then close. Verify it appears after reopening. Verify the star changes immediately and the accessibility label offers the inverse action. The tour closes the detail after this shot, so add a reopen when testing persistence.

**No matching image**  Favorite state is local. The screenshot alone does not establish persistence. [Source](https://flighty.com/help/flighty-airports)

<a id="s031"></a>
**031 · Traveler settings**  `flighty-031-profile`

Open the traveler profile and inspect name, units and display options. Check Jamie Lee, the seeded 24-hour preference and the absence of a real provider key. Inspect the route back to the previous map and list.

**No matching image**  No current profile screenshot. The study has no cross-device synchronization. [Source](https://flighty.com/help/account-sync)

<a id="s032"></a>
**032 · Local data controls**  `flighty-032-privacy`

Scroll settings to review optional provider, data export, clear and erase controls. The lower settings area should explain what a provider request sends and what erasing data affects. A screenshot of the controls cannot prove that erase or export works correctly.

**No matching image**  Keep credentials absent from captures. No visual reference for the settings page. [Source](https://flighty.com/help/calendar-export)

### Save and delete a manual entry

<a id="s033"></a>
**033 · Manual entry**  `flighty-033-manual`

Start a new manual entry from search. Check both airport-local clocks. The new manual form should contain airport-local dates and a blank flight number before typing. Verify invalid fields prevent saving. This path intentionally exercises the local editor’s additional requirements.

**No matching image**  The official help flow accepts past trips with fewer mandatory fields. [Source](https://flighty.com/help/using-search)

<a id="s034"></a>
**034 · Destination picker**  `flighty-034-pick`

Enter UA 128 and open the destination picker. Confirm LAX can be selected. Keep the origin at SFO. The picker needs to present LAX and allow cancel without changing the prior destination. Verify that selecting the destination brings the editor back.

**No matching image**  A regional route-keyboard asset would misrepresent this list. [Source](https://flighty.com/help/using-search)

<a id="s035"></a>
**035 · Saved manual flight**  `flighty-035-saved`

Save the fictional SFO to LAX trip and check its scheduled state. Read UA 128 and SFO to LAX back from the detail. Check that the source is manual and the missing gate is not invented. Reuse the scheduled-state comparison without treating it as a new visual family.

**Comparable state**  Reuses a scheduled-detail reference. Treat as one layout family with checkpoint 007. [Source](https://flighty.com/help/managing-my-flights) · [FX24](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/04/Taipei-to-Los-Angeles-flight-data.-FLIGHTY.jpg) · [FX23](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/05/Wheres-my-plane-feature.-FLIGHTY.jpg)

<a id="s036"></a>
**036 · Confirm removal**  `flighty-036-delete`

Choose Remove flight, inspect the named confirmation, delete UA 128 and return to the empty state. The destructive action should include the flight number so removal is unambiguous. The saved image is taken before confirmation. Follow it through the final empty-state assertion and a separate relaunch.

**No matching image**  Deletion is documented. No reference was found for this confirmation dialog. [Source](https://flighty.com/help/managing-my-flights)

### Additional public image register

The following files were inspected individually. The image ID links to the original asset. The publisher column links to its source page. The [local register](../references/public.json) includes the relative filename and SHA-256 for each image. Full-state images can still depict different flights, years or releases.

| Image | Publisher | Pixels | Type | What the picture establishes |
| --- | --- | --- | --- | --- |
| [FX01](https://going-cms-strapi.s3.amazonaws.com/Flighty_2_89a97bdf58.webp) | [going.com](https://www.going.com/guides/flighty-review) | 1920 × 1763 | region | My Flights panel with one row and a welcome message offering alerts and calendar sync. Compare the row and search field. The crop omits the map. |
| [FX02](https://going-cms-strapi.s3.amazonaws.com/Flighty_3_cdb08c9d50.webp) | [going.com](https://www.going.com/guides/flighty-review) | 1920 × 1820 | region | Compare the 60-day distribution with Arrival History. The local sample only describes saved flights and supplies no forecast. |
| [FX03](https://going-cms-strapi.s3.amazonaws.com/Flighty_4_4f0c242735.webp) | [going.com](https://www.going.com/guides/flighty-review) | 1920 × 3505 | region | Scheduled and actual events, landing and trip totals. Compare only rows with the same event type. |
| [FX04](https://going-cms-strapi.s3.amazonaws.com/Flighty_5_77590f15fe.webp) | [going.com](https://www.going.com/guides/flighty-review) | 1920 × 2884 | region | Aircraft rotations in chronological order. A local registration match has weaker coverage than the service. |
| [FX05](https://thriftytraveler.com/wp-content/uploads/2023/01/Friends-flights-scaled.jpeg) | [thriftytraveler.com](https://thriftytraveler.com/reviews/flighty-pro-app/) | 765 × 1500 | historical | Dark globe and Friends’ Flights panel, one SFO to JFK flight. Check ownership and hierarchy. Theme and the number of friends differ. |
| [FX06](https://thriftytraveler.com/wp-content/uploads/2023/01/Flight-log-scaled.jpeg) | [thriftytraveler.com](https://thriftytraveler.com/reviews/flighty-pro-app/) | 750 × 1500 | historical | Dark My Flight Log, route rows and historical map. Check separation of past trips and their date stamps. |
| [FX07](https://thriftytraveler.com/wp-content/uploads/2023/01/Map-and-flight-info-scaled.jpeg) | [thriftytraveler.com](https://thriftytraveler.com/reviews/flighty-pro-app/) | 744 × 1500 | historical | JFK to Geneva landed 16 minutes early. The crossed-out values and status use different roles. A landed fixture is needed. |
| [FX08](https://thriftytraveler.com/wp-content/uploads/2023/01/Detailed-timeline-scaled.jpeg) | [thriftytraveler.com](https://thriftytraveler.com/reviews/flighty-pro-app/) | 862 × 1500 | region | Dark Detailed Timeline crop with taxi, gate, takeoff and landing intervals. Compare row order only. |
| [FX09](https://thriftytraveler.com/wp-content/uploads/2023/01/Canceled-flight-bug-scaled.jpeg) | [thriftytraveler.com](https://thriftytraveler.com/reviews/flighty-pro-app/) | 782 × 1500 | historical | Canceled route across Kenya with a red warning and crossed-out times. Never use this image for a delayed fixture. |
| [FX10](https://www.travelcodex.com/wp-content/uploads/2019/09/IMG_6851-1-307x546.png) | [travelcodex.com](https://www.travelcodex.com/a-test-drive-of-the-flighty-app-a-new-flight-tracking-tool/) | 307 × 546 | historical | Flight search results with airline filter, date, route and codeshares. Legacy iPhone geometry. |
| [FX11](https://www.travelcodex.com/wp-content/uploads/2019/09/IMG_6915-307x546.png) | [travelcodex.com](https://www.travelcodex.com/a-test-drive-of-the-flighty-app-a-new-flight-tracking-tool/) | 307 × 546 | historical | Light full-height list of upcoming flights. Compare density at the expanded stop only. |
| [FX12](https://www.travelcodex.com/wp-content/uploads/2019/09/IMG_6893-307x546.jpg) | [travelcodex.com](https://www.travelcodex.com/a-test-drive-of-the-flighty-app-a-new-flight-tracking-tool/) | 307 × 546 | historical | Legacy scheduled flight sheet under a route map. Larger and more recent scheduled views are available. |
| [FX13](https://www.travelcodex.com/wp-content/uploads/2019/09/IMG_6916-307x546.jpg) | [travelcodex.com](https://www.travelcodex.com/a-test-drive-of-the-flighty-app-a-new-flight-tracking-tool/) | 307 × 546 | historical | Aircraft metadata and airline shortcuts below the fold in an older detail view. |
| [FX14](https://www.travelcodex.com/wp-content/uploads/2019/09/IMG_6912-307x546.png) | [travelcodex.com](https://www.travelcodex.com/a-test-drive-of-the-flighty-app-a-new-flight-tracking-tool/) | 307 × 546 | historical | Delay forecast and inbound flight waiting for registration. Distinguish no assigned aircraft from no local matches. |
| [FX15](https://www.travelcodex.com/wp-content/uploads/2019/09/IMG_6211-307x546.png) | [travelcodex.com](https://www.travelcodex.com/a-test-drive-of-the-flighty-app-a-new-flight-tracking-tool/) | 307 × 546 | historical | An assigned aircraft with inbound flights and changes in time. Compare hierarchy only. |
| [FX16](https://www.travelcodex.com/wp-content/uploads/2019/09/IMG_6229-307x546.jpg) | [travelcodex.com](https://www.travelcodex.com/a-test-drive-of-the-flighty-app-a-new-flight-tracking-tool/) | 307 × 546 | historical | Airborne DFW to ATL flight with plane, map, green times and a yellow baggage tag. Very small legacy capture. |
| [FX17](https://cdn.macstories.net/001/2019-07-22-09-54-58.png) | [macstories.net](https://www.macstories.net/reviews/flighty-a-pro-level-ios-app-for-frequent-travelers/) | 4449 × 2867 | composite | Three device states show the same sheet at collapsed, partial and expanded stops. Inspect its movement by hand. |
| [FX18](https://cdn.macstories.net/001/2019-07-22-10-16-17.png) | [macstories.net](https://www.macstories.net/reviews/flighty-a-pro-level-ios-app-for-frequent-travelers/) | 5952 × 2867 | composite | Four views of flight detail, forecast, inbound plane, timetable, aircraft and airline cards. Use for reading order. |
| [FX19](https://framerusercontent.com/images/aTN4VmGmJJVwUf71vVf87i66iyk.png) | [flighty.com](https://flighty.com/help/using-search) | 572 × 422 | region | Help example of flight number, numeric date, named date and weekday entry followed by keyboard Next. |
| [FX20](https://framerusercontent.com/images/KSpt3sRW4qlqpttlDO3ml6Vbc.png) | [flighty.com](https://flighty.com/help/meaning-of-past-flights-lines-and-dots) | 2250 × 736 | diagram | Official light and dark map key, first asset. Line thickness measures repeated routes. Dot size measures airport visits. |
| [FX21](https://framerusercontent.com/images/yvLWVKANtoAUeMMZYl8B9HzTaRc.png) | [flighty.com](https://flighty.com/help/meaning-of-past-flights-lines-and-dots) | 2250 × 732 | diagram | Companion historical legend with the same thresholds. Use to verify visible contrast across map backgrounds. |
| [FX22](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/05/New-York-to-Honolulu-flight-information.-FLIGHTY-1.jpg) | [thepointsguy.com](https://thepointsguy.com/travel-gear/everything-you-need-to-know-about-flighty-app) | 1170 × 2532 | state | Completed JFK to Honolulu with a late arrival, planned and actual times. A predeparture delay needs a different reference. |
| [FX23](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/05/Wheres-my-plane-feature.-FLIGHTY.jpg) | [thepointsguy.com](https://thepointsguy.com/travel-gear/everything-you-need-to-know-about-flighty-app) | 1170 × 2532 | state | HND to ORD in predeparture state with gate 146 and sharing prompt. The asset name does not describe the visible screen. |
| [FX24](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/04/Taipei-to-Los-Angeles-flight-data.-FLIGHTY.jpg) | [thepointsguy.com](https://thepointsguy.com/travel-gear/everything-you-need-to-know-about-flighty-app) | 1170 × 2532 | state | Scheduled TPE to LAX with 5 hours 59 minutes remaining, gate D8, sharing prompt and white flight details sheet. |
| [FX25](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/08/Flighty-Passports-2026-tracker.-FLIGHTY.png) | [thepointsguy.com](https://thepointsguy.com/travel-gear/everything-you-need-to-know-about-flighty-app) | 1206 × 2622 | state | 2026 Passport with 53 flights. Annual filter only, exclude from all-time scoring. |
| [FX26](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/08/Flighty-Passports-lifetime-tracker.-FLIGHTY.png) | [thepointsguy.com](https://thepointsguy.com/travel-gear/everything-you-need-to-know-about-flighty-app) | 1206 × 2622 | state | All-time Passport at 1206 by 2622 pixels with a purple map, 494 flights, totals, flags and a footer chevron. |
| [FX27](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/08/A-lifetime-flight-log.-FLIGHTY.jpg) | [thepointsguy.com](https://thepointsguy.com/travel-gear/everything-you-need-to-know-about-flighty-app) | 1206 × 2622 | state | Passport overview with multiple reports and floating navigation. This is a report chooser, distinct from the past-flight list. |
| [FX28](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/05/Flighty-aircraft-stats.-FLIGHTY.jpg) | [thepointsguy.com](https://thepointsguy.com/travel-gear/everything-you-need-to-know-about-flighty-app) | 1170 × 2532 | state | Aircraft Report hero with 34 types and a top-three ranking. Compare to a report overview if one is added. |
| [FX29](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/05/Flighty-aircraft-type.-FLIGHTY.jpg) | [thepointsguy.com](https://thepointsguy.com/travel-gear/everything-you-need-to-know-about-flighty-app) | 1170 × 2532 | region | Aircraft types ranked by flight count, time or distance. Aircraft, seat and class panels are embedded in a different report. |
| [FX30](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/05/Flighty-detailed-timetable.-FLIGHTY.jpg) | [thepointsguy.com](https://thepointsguy.com/travel-gear/everything-you-need-to-know-about-flighty-app) | 1170 × 2532 | region | Boeing 787-9 and detailed timetable with gate and taxi rows. Limit comparison to the timetable. |
| [FX31](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/05/Flighty-most-frequent-tail-numbers.-FLIGHTY.jpg) | [thepointsguy.com](https://thepointsguy.com/travel-gear/everything-you-need-to-know-about-flighty-app) | 1170 × 2532 | region | Class and seat breakdown plus frequently used registrations. Requires a separate report fixture. |
| [FX32](https://runway-media-production.global.ssl.fastly.net/us/originals/2024/05/Flighty-2023-tracker.jpg) | [thepointsguy.com](https://thepointsguy.com/travel-gear/everything-you-need-to-know-about-flighty-app) | 1170 × 2532 | historical | 2023 Passport with 57 flights, 105,424 miles and 25 airports. Use to investigate historical changes in layout. |
| [FX33](https://thriftytraveler.com/wp-content/uploads/2026/11/Screenshot-2026-11-11-at-10.07.00-AM.jpg) | [thriftytraveler.com](https://thriftytraveler.com/news/new-flighty-feature-time-to-leave/) | 678 × 1320 | annotated | Minneapolis to Chicago with gate F3, luggage 11 and the Time to Leave row highlighted by a reviewer. |
| [FX34](https://thriftytraveler.com/wp-content/uploads/2026/11/Screenshot-2026-11-11-at-10.12.14-AM.jpg) | [thriftytraveler.com](https://thriftytraveler.com/news/new-flighty-feature-time-to-leave/) | 686 × 1340 | annotated | Drive estimate, extra buffer and airport preparation time. Publisher highlights the planner. |
| [FX35](https://thriftytraveler.com/wp-content/uploads/2026/11/Screenshot-2026-11-11-at-10.13.14-AM.jpg) | [thriftytraveler.com](https://thriftytraveler.com/news/new-flighty-feature-time-to-leave/) | 720 × 1336 | annotated | Activity selection for a detailed departure plan. The reviewer shows parking, security, passport control, lounge and boarding options. |
| [FX36](https://thriftytraveler.com/wp-content/uploads/2026/03/Flighty-departure-performance.png) | [thriftytraveler.com](https://thriftytraveler.com/news/travel/flighty-airport-intelligence/) | 1920 × 1080 | composite | Airport disruption color, hourly distribution and time trend. The artwork mixes airport identifiers. Avoid assertions about the route. |
| [FX37](https://thriftytraveler.com/wp-content/uploads/2026/03/Flighty-Update.png) | [thriftytraveler.com](https://thriftytraveler.com/news/travel/flighty-airport-intelligence/) | 1920 × 1080 | composite | Two devices show an airport entry point and the airport conditions panel. |
| [FX38](https://thriftytraveler.com/wp-content/uploads/2026/03/Flighty-airport-info.png) | [thriftytraveler.com](https://thriftytraveler.com/news/travel/flighty-airport-intelligence/) | 1920 × 1080 | composite | Three phones show a departures board, daily performance and airport popularity reports. |
| [FX39](https://thriftytraveler.com/wp-content/uploads/2026/07/Connection-Assistant-scaled.png) | [thriftytraveler.com](https://thriftytraveler.com/news/travel/flighty-upgrades-connection-assistant/) | 2560 × 1440 | composite | A 70-minute connection illustration with risk and transfer stages including customs, bag claim and a terminal transfer. |
