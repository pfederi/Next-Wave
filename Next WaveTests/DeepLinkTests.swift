import Testing
import Foundation
@testable import Next_Wave

struct DeepLinkTests {
    private func parse(_ string: String) throws -> DeepLink? {
        DeepLink.parse(try #require(URL(string: string)))
    }

    private func spot(_ string: String) throws -> SpotLink {
        guard case .spot(let link) = try parse(string) else {
            Issue.record("Not a spot link: \(string)")
            throw CancellationError()
        }
        return link
    }

    private func day(_ year: Int, _ month: Int, _ day: Int) -> Date? {
        Calendar(identifier: .gregorian).date(from: DateComponents(year: year, month: month, day: day))
    }

    @Test func stationUniversalLink() throws {
        let expected = DeepLink.station(uic: "8503674", name: nil, date: nil)
        #expect(try parse("https://nextwaveapp.ch/s/8503674") == expected)
        #expect(try parse("https://www.nextwaveapp.ch/s/8503674") == expected)
        #expect(try parse("https://nextwaveapp.ch/s/8503674/?utm=x") == expected)
    }

    @Test func stationCustomScheme() throws {
        #expect(try parse("nextwave://station?uic=8503674&date=2026-12-24")
                == .station(uic: "8503674", name: nil, date: day(2026, 12, 24)))
        #expect(try parse("nextwave://station?name=Thalwil%20(See)")
                == .station(uic: nil, name: "Thalwil (See)", date: nil))
    }

    @Test func spotUniversalLink() throws {
        for host in ["nextwaveapp.ch", "www.nextwaveapp.ch"] {
            let link = try spot("https://\(host)/p?lat=47.2966&lon=8.5650&name=Thalwil%20-%20Farb")
            #expect(link.latitude == 47.2966)
            #expect(link.longitude == 8.5650)
            #expect(link.name == "Thalwil - Farb")
            #expect(link.title == "Boats passing Thalwil - Farb")
        }
    }

    @Test func spotCustomScheme() throws {
        let link = try spot("nextwave://spot?lat=47.2966&lon=8.565")
        #expect(link == SpotLink(latitude: 47.2966, longitude: 8.565, name: nil))
    }

    @Test func spotLinkWithoutNameUsesFallbackTitle() throws {
        #expect(try spot("https://nextwaveapp.ch/p?lat=47.2966&lon=8.565").title == "Boats passing this spot")
        #expect(try spot("https://nextwaveapp.ch/p?lat=47.2966&lon=8.565&name=%20%20").name == nil)
    }

    @Test func spotLinkDecodesAndTrimsName() throws {
        let base = "nextwave://spot?lat=47.35&lon=8.55&name="
        #expect(try spot(base + "%20Z%C3%BCrichhorn%20").name == "Zürichhorn")
        #expect(try spot(base + String(repeating: "a", count: 300)).name?.count == 60)
    }

    @Test func spotLinkReadsPlusAsSpace() throws {
        for base in ["https://nextwaveapp.ch/p?lat=47.2966&lon=8.565&name=",
                     "nextwave://spot?lat=47.2966&lon=8.565&name="] {
            #expect(try spot(base + "Thalwil+-+Farb").name == "Thalwil - Farb")
            #expect(try spot(base + "1%2B1").name == "1+1")
        }
    }

    @Test func spotLinkNameCutHasNoTrailingSpace() throws {
        let long = String(repeating: "a", count: 59) + "%20tail"
        #expect(try spot("nextwave://spot?lat=47.35&lon=8.55&name=" + long).name == String(repeating: "a", count: 59))
    }

    @Test(arguments: [
        "https://nextwaveapp.ch/p?lat=abc&lon=8",
        "https://nextwaveapp.ch/p?lat=95&lon=8",
        "https://nextwaveapp.ch/p?lat=47&lon=181",
        "https://nextwaveapp.ch/p?lat=nan&lon=8",
        "nextwave://spot?lat=47",
        "nextwave://station",
        "nextwave://other?uic=1",
        "https://nextwaveapp.ch/x/1",
        "https://example.com/s/1",
        "ftp://nextwaveapp.ch/s/1"
    ])
    func invalidLinksAreIgnored(_ string: String) throws {
        #expect(try parse(string) == nil)
    }
}
