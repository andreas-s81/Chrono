import ChronoCore
import ChronoDesign
import SwiftUI

/// The create/edit sheet (spec tags "Create / edit sheet"): live preview, fields, Cancel (Esc) and Save (↵).
struct TagEditorSheet: View {
    private enum Layout {
        static let width: CGFloat = 520
    }

    @Environment(\.chronoTheme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Bindable var model: TagEditorViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xl) {
            Text(model.isEditing ? TagsStrings.editTitle : TagsStrings.createTitle)
                .chronoFont(.sectionHeader)
                .accessibilityAddTraits(.isHeader)
            TagEditorPreview(model: model)
            TagEditorFields(model: model)
            HStack {
                Spacer()
                Button(TagsStrings.cancel) { dismiss() }
                    .buttonStyle(ChronoButtonStyle(.secondary, shape: .rounded))
                    .keyboardShortcut(.cancelAction)
                Button(TagsStrings.save) { Task { if await model.save() { dismiss() } } }
                    .buttonStyle(ChronoButtonStyle(.primary, shape: .rounded))
                    .keyboardShortcut(.defaultAction)
                    .disabled(!model.canSave)
                    .accessibilityIdentifier(TagsAccessibilityID.sheetSave)
            }
        }
        .padding(Spacing.xxxl)
        .frame(width: Layout.width)
        .foregroundStyle(theme.colors.textPrimary)
        .background(theme.colors.surfaceContainer)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(model.isEditing ? TagsStrings.editTitle : TagsStrings.createTitle)
        .alert(
            TagsStrings.saveFailedTitle,
            isPresented: Binding(get: { model.alertMessage != nil }, set: { if !$0 { model.alertMessage = nil } })
        ) {
        } message: {
            Text(model.alertMessage ?? "")
        }
    }
}

/// Dot, `#name`, code chip and target, as the card will show them.
private struct TagEditorPreview: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    let model: TagEditorViewModel

    var body: some View {
        ChronoCard {
            HStack(spacing: Spacing.md) {
                ColorDot(colorHex: model.colorHex)
                Text(verbatim: TagPill.label(model.name.isEmpty ? TagsStrings.untitled : model.name))
                    .chronoFont(.bodyEmphasis)
                    .foregroundStyle(model.name.isEmpty ? theme.colors.textMuted : theme.colors.textPrimary)
                    .lineLimit(1)
                codeChip
                Spacer(minLength: Spacing.md)
                Text(targetText)
                    .chronoFont(.monoCaption)
                    .foregroundStyle(theme.colors.textSecondary)
            }
        }
    }

    @ViewBuilder private var codeChip: some View {
        let typed = model.shortCode.uppercased()
        let code = typed.isEmpty ? model.codePlaceholder : typed
        if !code.isEmpty {
            Text(verbatim: code)
                .chronoFont(.micro)
                .foregroundStyle(
                    typed.isEmpty ? theme.colors.textMuted.opacity(Opacity.disabled) : theme.colors.textMuted
                )
                .padding(.horizontal, Spacing.sm)
                .padding(.vertical, Spacing.xxs)
                .background(Capsule().fill(theme.colors.surfaceHigh))
        }
    }

    private var targetText: String {
        guard let target = model.parsedTarget.flatMap(\.self) else { return TagsStrings.noWeeklyTarget }
        return TagsStrings.targetPerWeek(TagEditorViewModel.hoursText(target, locale: locale))
    }
}

/// The six fields, each with its inline message.
private struct TagEditorFields: View {
    @Bindable var model: TagEditorViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            TagEditorField(label: TagsStrings.nameField, error: model.nameError) {
                ChronoTextField(
                    TagsStrings.nameField, text: Binding(get: { model.name }, set: { model.setName($0) }),
                    prompt: TagsStrings.untitled
                )
                .accessibilityIdentifier(TagsAccessibilityID.sheetName)
            }
            TagEditorField(label: TagsStrings.colorField, error: nil) {
                TagSwatches(presets: model.presets, selection: $model.colorHex)
            }
            HStack(alignment: .top, spacing: Spacing.lg) {
                TagEditorField(label: TagsStrings.targetField, error: model.targetError) {
                    TagTargetStepper(model: model)
                }
                TagEditorField(label: TagsStrings.codeField, error: model.shortCodeError) {
                    ChronoTextField(
                        TagsStrings.codeField,
                        text: Binding(get: { model.shortCode }, set: { model.setShortCode($0) }),
                        prompt: model.codePlaceholder.isEmpty ? TagsStrings.optional : model.codePlaceholder
                    )
                    .accessibilityIdentifier(TagsAccessibilityID.sheetCode)
                }
            }
            TagEditorField(label: TagsStrings.type, error: model.kindError) {
                ChronoTextField(TagsStrings.type, text: $model.kind, prompt: TagsStrings.optional)
                    .textInputSuggestions(model.kindSuggestions, id: \.self) {
                        Text(verbatim: $0).textInputCompletion($0)
                    }
            }
            TagEditorField(label: TagsStrings.summaryField, error: model.summaryError) {
                ChronoTextField(TagsStrings.summaryField, text: $model.summary, prompt: TagsStrings.optional)
            }
        }
    }
}

/// A caption label above a control, and the field's message below it.
private struct TagEditorField<Control: View>: View {
    @Environment(\.chronoTheme) private var theme
    let label: String
    let error: String?
    @ViewBuilder let control: Control

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(label)
                .chronoFont(.label)
                .foregroundStyle(theme.colors.textMuted)
                .accessibilityHidden(true)
            control
            if let error {
                Text(error)
                    .chronoFont(.caption)
                    .foregroundStyle(theme.colors.statusDanger)
            }
        }
    }
}

/// The eight preset colours as selectable dots (D11).
private struct TagSwatches: View {
    private enum Layout {
        static let diameter: CGFloat = 20
        static let ringWidth: CGFloat = 2
    }

    @Environment(\.chronoTheme) private var theme
    let presets: [String]
    @Binding var selection: String

    var body: some View {
        HStack(spacing: Spacing.md) {
            ForEach(Array(presets.enumerated()), id: \.element) { index, hex in
                Button {
                    selection = hex
                } label: {
                    ColorDot(colorHex: hex, diameter: Layout.diameter)
                        .padding(Layout.ringWidth)
                        .overlay(
                            Circle().strokeBorder(
                                hex == selection ? theme.colors.textPrimary : .clear, lineWidth: Layout.ringWidth))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(TagsStrings.colorName(at: index))
                .accessibilityIdentifier(TagsAccessibilityID.swatch(index))
                .accessibilityAddTraits(hex == selection ? .isSelected : [])
            }
        }
    }
}

/// The target field with − and + in half hours.
private struct TagTargetStepper: View {
    @Bindable var model: TagEditorViewModel

    var body: some View {
        HStack(spacing: Spacing.sm) {
            ChronoTextField(TagsStrings.targetField, text: $model.targetText, prompt: TagsStrings.targetPrompt)
                .accessibilityIdentifier(TagsAccessibilityID.sheetTarget)
            Button {
                model.stepTarget(up: false)
            } label: {
                Image(systemName: TagsSymbol.minus)
            }
            .buttonStyle(ChronoIconButtonStyle())
            .accessibilityLabel(TagsStrings.decreaseTarget)
            Button {
                model.stepTarget(up: true)
            } label: {
                Image(systemName: TagsSymbol.plus)
            }
            .buttonStyle(ChronoIconButtonStyle())
            .accessibilityLabel(TagsStrings.increaseTarget)
        }
    }
}

#Preview("Create") {
    ThemePreviews {
        TagEditorSheet(
            model: TagEditorViewModel(
                mode: .create, existing: [], store: InMemoryStores().tags, presets: TagPalette.presets))
    }
}

#Preview("Edit, with errors") {
    let catalog = PreviewFixtures.TagCatalog()
    let model = TagEditorViewModel(
        mode: .edit(catalog.tags[0]), existing: catalog.tags, store: InMemoryStores().tags,
        presets: TagPalette.presets)
    model.setName("deep work!")
    model.setShortCode("1X")
    return ThemePreviews { TagEditorSheet(model: model) }
}
