import ChronoCore
import Foundation
import Testing

/// Swift Testing also declares `Tag`; this file means Chrono's.
private typealias Tag = ChronoCore.Tag

private func tag(
    shortCode: String? = nil, summary: String? = nil, kind: String? = nil, weeklyTarget: Duration? = nil
) -> Tag {
    Tag(
        name: "writing", colorHex: "#ff6b35", sortOrder: 0,
        shortCode: shortCode, summary: summary, kind: kind, weeklyTarget: weeklyTarget)
}

@Suite("Tag validation: short code, description, type and weekly target (spec tags D1–D3)")
struct TagFieldValidationTests {
    @Test("New fields default to nil and a plain tag stays valid")
    func defaultsAreNil() throws {
        let plain = Tag(name: "writing", colorHex: "#ff6b35", sortOrder: 0)
        #expect(plain.shortCode == nil)
        #expect(plain.summary == nil)
        #expect(plain.kind == nil)
        #expect(plain.weeklyTarget == nil)
        #expect(try plain.validated() == plain)
    }

    @Test(
        "Short codes of 2 to 4 letters or digits, starting with a letter, are stored uppercase",
        arguments: [("AB", "AB"), ("ABCD", "ABCD"), ("ab", "AB"), ("w2", "W2"), (" wrt ", "WRT")])
    func validShortCodes(input: String, stored: String) throws {
        #expect(try tag(shortCode: input).validated().shortCode == stored)
    }

    @Test(
        "Short codes that are too short, too long, start with a digit or hold other characters are invalid",
        arguments: ["A", "ABCDE", "1AB", "A-B", "ÄB", "A B"])
    func invalidShortCodes(input: String) {
        #expect(throws: TagValidationError.invalidShortCode) { try tag(shortCode: input).validated() }
    }

    @Test("An empty short code becomes nil")
    func emptyShortCodeBecomesNil() throws {
        #expect(try tag(shortCode: "  ").validated().shortCode == nil)
    }

    @Test("Descriptions up to 200 characters are valid; 201 is too long")
    func summaryLimit() throws {
        #expect(Tag.maximumSummaryLength == 200)
        let longest = String(repeating: "a", count: Tag.maximumSummaryLength)
        #expect(try tag(summary: longest).validated().summary == longest)
        #expect(throws: TagValidationError.summaryTooLong(maximum: Tag.maximumSummaryLength)) {
            try tag(summary: longest + "a").validated()
        }
    }

    @Test("Types up to 24 characters are valid; 25 is too long")
    func kindLimit() throws {
        #expect(Tag.maximumKindLength == 24)
        let longest = String(repeating: "k", count: Tag.maximumKindLength)
        #expect(try tag(kind: longest).validated().kind == longest)
        #expect(throws: TagValidationError.kindTooLong(maximum: Tag.maximumKindLength)) {
            try tag(kind: longest + "k").validated()
        }
    }

    @Test("Description and type are trimmed, and empty ones become nil")
    func summaryAndKindAreTrimmed() throws {
        let trimmed = try tag(summary: "  Essays \n", kind: " Ops ").validated()
        #expect(trimmed.summary == "Essays")
        #expect(trimmed.kind == "Ops")
        let empty = try tag(summary: " ", kind: "").validated()
        #expect(empty.summary == nil)
        #expect(empty.kind == nil)
    }

    @Test(
        "Weekly targets from 0.5 h to 100 h in 0.5 h steps are valid",
        arguments: [Duration.minutes(30), .hours(4), .minutes(450), .hours(100)])
    func validWeeklyTargets(target: Duration) throws {
        #expect(try tag(weeklyTarget: target).validated().weeklyTarget == target)
    }

    @Test(
        "Weekly targets outside 0.5–100 h or off the 0.5 h step are invalid",
        arguments: [Duration.zero, .minutes(29), .minutes(6_030), .minutes(45), .seconds(1_801)])
    func invalidWeeklyTargets(target: Duration) {
        #expect(throws: TagValidationError.weeklyTargetOutOfRange) { try tag(weeklyTarget: target).validated() }
    }

    @Test("The weekly target range and step are named")
    func targetConstants() {
        #expect(TagTarget.range == Duration.minutes(30)...Duration.hours(100))
        #expect(TagTarget.step == .minutes(30))
        #expect(ShortCode.lengthRange == 2...4)
    }
}

/// One field at a time, for forms that show every field's message (`validated()` stops at the first).
@Suite("Tag validation, one field at a time")
struct TagSingleFieldTests {
    @Test("Each field's check gives the field's error, with no other field involved")
    func fieldErrors() {
        #expect(throws: TagValidationError.emptyName) { try Tag.validatedName("  ") }
        #expect(throws: TagValidationError.invalidNameCharacters) { try Tag.validatedName("deep work") }
        #expect(throws: TagValidationError.nameTooLong(maximum: 40)) {
            try Tag.validatedName(String(repeating: "a", count: 41))
        }
        #expect(throws: TagValidationError.invalidColor) { try Tag.validateColor("ff6b35") }
        #expect(throws: TagValidationError.summaryTooLong(maximum: 200)) {
            try Tag.validatedSummary(String(repeating: "s", count: 201))
        }
        #expect(throws: TagValidationError.kindTooLong(maximum: 24)) {
            try Tag.validatedKind(String(repeating: "k", count: 25))
        }
        #expect(throws: TagValidationError.weeklyTargetOutOfRange) { try Tag.validateWeeklyTarget(.minutes(45)) }
    }

    @Test("Valid fields come back normalized, as validated() stores them")
    func normalized() throws {
        #expect(try Tag.validatedName("  deep-work ") == "deep-work")
        #expect(try Tag.validatedSummary("  ") == nil)
        #expect(try Tag.validatedKind(" Ops ") == "Ops")
        try Tag.validateColor("#FF6B35")
        try Tag.validateWeeklyTarget(nil)
        try Tag.validateWeeklyTarget(.hours(2))
    }
}
