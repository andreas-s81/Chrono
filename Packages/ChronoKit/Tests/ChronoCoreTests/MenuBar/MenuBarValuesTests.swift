import ChronoCore
import Foundation
import Testing

@Suite("HotKeyChoice and StatusClock (spec menu-bar D3, D5)")
struct MenuBarValuesTests {
    @Test("Every choice is stored by name and reads back; ⌥Space is the default")
    func coding() throws {
        for choice in HotKeyChoice.allCases {
            let json = try SettingsCoding.encode(choice, for: .menuBarHotKey)
            #expect(json == "\"\(choice.rawValue)\"")
            #expect(try SettingsCoding.decode(HotKeyChoice.self, from: json, for: .menuBarHotKey) == choice)
        }
        #expect(HotKeyChoice.standard == .optionSpace)
        #expect(HotKeyChoice.allCases.count == 5)
    }

    @Test("The next change is when the next whole second of active time is reached")
    func nextSecond() {
        #expect(StatusClock.untilNextSecond(active: .zero) == .seconds(1))
        #expect(StatusClock.untilNextSecond(active: .seconds(90)) == .seconds(1))
        #expect(StatusClock.untilNextSecond(active: .milliseconds(90_250)) == .milliseconds(750))
    }
}
