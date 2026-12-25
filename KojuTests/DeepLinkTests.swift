import Foundation
import Testing
@testable import Koju

struct DeepLinkTests {
    @Test func goHome() {
        #expect(DeepLink(url: URL(string: "koju://go")!) == .goHome)
    }

    @Test func hotelQRCode() throws {
        let link = DeepLink(url: URL(string: "koju://seadista?lat=59.4370&lon=24.7449&nimi=Hotel%20Telegraaf")!)
        #expect(link == .setDestination(Place(name: "Hotel Telegraaf", latitude: 59.437, longitude: 24.7449)))
    }

    @Test func englishParameterNames() {
        let link = DeepLink(url: URL(string: "koju://set?lat=59.4&lon=24.7&name=Hilton")!)
        #expect(link == .setDestination(Place(name: "Hilton", latitude: 59.4, longitude: 24.7)))
    }

    @Test func rejectsInvalidLinks() {
        #expect(DeepLink(url: URL(string: "koju://seadista?lat=999&lon=24.7")!) == nil)
        #expect(DeepLink(url: URL(string: "koju://seadista?nimi=Hotel")!) == nil)
        #expect(DeepLink(url: URL(string: "https://example.com/go")!) == nil)
        #expect(DeepLink(url: URL(string: "koju://kustuta")!) == nil)
    }
}
