import ChronoCore
import Foundation
import Observation

/// The create/edit sheet (spec tags "Create / edit sheet", D1, D2, D10, D11).
@MainActor
@Observable
public final class TagEditorViewModel: Identifiable {
    public enum Mode: Equatable, Sendable {
        case create
        case edit(Tag)
    }

    public let id = UUID()
    public let mode: Mode
    /// The name as typed after D10's rules: spaces become `-`, a leading `#` is dropped.
    public private(set) var name: String
    public var colorHex: String
    /// The weekly target in hours as typed; empty means none.
    public var targetText: String
    public var shortCode: String
    public var kind: String
    public var summary: String
    /// Set when Save fails for a reason no field explains; the sheet shows it as an alert and stays open.
    public var alertMessage: String?
    /// The colours the sheet offers (D11): design-system's `TagPalette`, passed in by the composition root.
    public let presets: [String]
    /// Kinds already in use, for suggestions (D2).
    public let kindSuggestions: [String]

    private var savedNameError: String?
    private var savedCodeError: String?
    private let existing: [Tag]
    private let store: any TagStore
    private let locale: Locale
    /// Any valid colour, for checking one field on its own: the first preset.
    private let probeColor: String

    /// `existing` is every tag, archived ones included: for the default colour, kind suggestions, the next sort
    /// position and naming the owner of a taken short code.
    public init(
        mode: Mode, existing: [Tag], store: any TagStore, presets: [String], locale: Locale = .autoupdatingCurrent
    ) {
        self.mode = mode
        self.existing = existing
        self.store = store
        self.locale = locale
        self.presets = presets
        probeColor = presets.first ?? ""
        kindSuggestions = Array(Set(existing.compactMap(\.kind))).sorted()
        switch mode {
        case .create:
            name = ""
            colorHex = TagColorChoice.defaultColor(from: presets, existing: existing) ?? ""
            targetText = ""
            shortCode = ""
            kind = ""
            summary = ""
        case .edit(let tag):
            name = tag.name
            colorHex = tag.colorHex
            targetText = tag.weeklyTarget.map { TagEditorViewModel.hoursText($0, locale: locale) } ?? ""
            shortCode = tag.shortCode ?? ""
            kind = tag.kind ?? ""
            summary = tag.summary ?? ""
        }
    }

    public var isEditing: Bool { mode != .create }

    // MARK: Input

    /// Applies D10: spaces become `-` and a leading `#` is dropped; case is kept.
    public func setName(_ typed: String) {
        var text = typed.replacing(" ", with: "-")
        while text.hasPrefix("#") { text.removeFirst() }
        name = text
        savedNameError = nil
    }

    public func setShortCode(_ typed: String) {
        shortCode = typed
        savedCodeError = nil
    }

    /// Steps the target by 0.5 h within its range; from empty, + starts at the smallest target.
    public func stepTarget(up: Bool) {
        let step = TagTarget.step
        // An off-step value such as 0.7 h snaps to the nearest half hour first, so stepping always lands on one.
        let current = parsedTarget.flatMap(\.self).map { step * ($0 / step).rounded() }
        let next = current.map { up ? $0 + step : $0 - step } ?? TagTarget.range.lowerBound
        let clamped = min(max(next, TagTarget.range.lowerBound), TagTarget.range.upperBound)
        targetText = Self.hoursText(clamped, locale: locale)
    }

    // MARK: Preview and errors

    /// The dimmed code shown when none is typed: the name's first three letters, uppercased (D1). Never saved.
    public var codePlaceholder: String {
        String(name.filter { $0.isLetter && $0.isASCII }.prefix(Self.placeholderLength)).uppercased()
    }

    /// The target the preview and Save use: `nil` for none, `.some(nil)` when the text isn't a number.
    var parsedTarget: Duration?? {
        let text = targetText.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return .some(nil) }
        do {
            let hours = try Double(text, format: .number.locale(locale))
            return .some(.hours(1) * hours)
        } catch {
            return nil  // not a number: `targetError` says so
        }
    }

    public var nameError: String? {
        if let savedNameError { return savedNameError }
        guard !name.isEmpty else { return nil }  // empty: Save is disabled, nothing to explain yet
        return Self.message(for: Self.check { Tag(name: name, colorHex: probeColor, sortOrder: 0) })
    }

    public var shortCodeError: String? {
        if let savedCodeError { return savedCodeError }
        return Self.message(for: Self.check { probe(shortCode: shortCode) })
    }

    public var kindError: String? { Self.message(for: Self.check { probe(kind: kind) }) }
    public var summaryError: String? { Self.message(for: Self.check { probe(summary: summary) }) }

    public var targetError: String? {
        guard let target = parsedTarget else { return TagsStrings.targetInvalid }
        return Self.message(for: Self.check { probe(weeklyTarget: target) })
    }

    public var canSave: Bool {
        !name.isEmpty && [nameError, shortCodeError, kindError, summaryError, targetError].allSatisfy { $0 == nil }
    }

    // MARK: Save

    /// Saves the draft. Returns `true` when the sheet can close.
    public func save() async -> Bool {
        guard canSave, let target = parsedTarget else { return false }
        let draft = draftTag(target: target)
        do {
            if isEditing {
                try await store.update(draft)
            } else {
                try await store.insert(draft)
            }
            return true
        } catch PersistenceError.duplicateTagName(let taken) {
            savedNameError = TagsStrings.nameTaken(taken)
        } catch PersistenceError.duplicateShortCode(let taken) {
            let owner = existing.first { $0.shortCode?.caseInsensitiveCompare(taken) == .orderedSame }
            savedCodeError = TagsStrings.codeTaken(taken.uppercased(), owner?.name ?? "")
        } catch {
            alertMessage = TagsStrings.saveFailed(ErrorStrings.reason(error))
            LogCategory.tags.logger.error("Saving a tag failed: \(String(describing: error), privacy: .private)")
        }
        return false
    }

    private func draftTag(target: Duration?) -> Tag {
        let nonEmpty: (String) -> String? = { $0.isEmpty ? nil : $0 }
        switch mode {
        case .create:
            let next = (existing.map(\.sortOrder).max() ?? -1) + 1
            return Tag(
                name: name, colorHex: colorHex, sortOrder: next, shortCode: nonEmpty(shortCode),
                summary: nonEmpty(summary), kind: nonEmpty(kind), weeklyTarget: target)
        case .edit(var tag):
            tag.name = name
            tag.colorHex = colorHex
            tag.shortCode = nonEmpty(shortCode)
            tag.summary = nonEmpty(summary)
            tag.kind = nonEmpty(kind)
            tag.weeklyTarget = target
            return tag
        }
    }

    // MARK: Rules

    private static let placeholderLength = 3
    private func probe(
        shortCode: String? = nil, summary: String? = nil, kind: String? = nil, weeklyTarget: Duration? = nil
    ) -> Tag {
        Tag(
            name: "probe", colorHex: probeColor, sortOrder: 0, shortCode: shortCode, summary: summary, kind: kind,
            weeklyTarget: weeklyTarget)
    }

    /// The validation error of one field, checked on its own so every field gets its message (`validated()`
    /// stops at the first).
    private static func check(_ make: () -> Tag) -> TagValidationError? {
        do {
            _ = try make().validated()
            return nil
        } catch {
            return error
        }
    }

    private static func message(for error: TagValidationError?) -> String? {
        switch error {
        case nil, .emptyName?, .invalidColor?: nil
        case .nameTooLong(let maximum)?, .summaryTooLong(let maximum)?, .kindTooLong(let maximum)?:
            TagsStrings.tooLong(maximum)
        case .invalidNameCharacters?: TagsStrings.nameInvalid
        case .invalidShortCode?: TagsStrings.codeInvalid
        case .weeklyTargetOutOfRange?: TagsStrings.targetInvalid
        }
    }

    static func hoursText(_ duration: Duration, locale: Locale) -> String {
        (duration / .hours(1))
            .formatted(.number.precision(.fractionLength(1)).locale(locale))
    }
}
