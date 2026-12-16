import AppKit
import Carbon.HIToolbox
import Vision

/// The profile selects sample text for warmup. It never restricts a capture's
/// recognition languages, including when a line mixes two scripts.
struct CaptureLanguage: Equatable {
    let id: String
    let name: String
    let sample: String

    private init(_ id: String, _ name: String, _ sample: String) {
        self.id = id
        self.name = name
        self.sample = sample
    }

    private static let catalog: [CaptureLanguage] = [
        .init("en", "English", "TextS is ready to capture text"),
        .init("th", "Thai", "ภาษาไทยอ่านได้"),
        .init("zh-Hans", "Chinese (Simplified)", "中文字符识别"),
        .init("zh-Hant", "Chinese (Traditional)", "中文字符識別"),
        .init("ja", "Japanese", "日本語の文字"),
        .init("ko", "Korean", "한국어 문자"),
        .init("ar", "Arabic", "النص العربي"),
        .init("yue-Hans", "Cantonese (Simplified)", "呢度系广东话文字"),
        .init("yue-Hant", "Cantonese (Traditional)", "呢度係廣東話文字"),
        .init("cs", "Czech", "Rozpoznávání českého textu"),
        .init("da", "Danish", "Genkend dansk tekst"),
        .init("nl", "Dutch", "Nederlandse tekst herkennen"),
        .init("fi", "Finnish", "Suomenkielinen teksti"),
        .init("fr", "French", "Reconnaître le texte français"),
        .init("de", "German", "Deutschen Text erkennen"),
        .init("hi", "Hindi", "हिन्दी पाठ पहचानें"),
        .init("id", "Indonesian", "Mengenali teks Indonesia"),
        .init("it", "Italian", "Riconoscere il testo italiano"),
        .init("ms", "Malay", "Kenal pasti teks Melayu"),
        .init("mr", "Marathi", "मराठी मजकूर ओळखा"),
        .init("no", "Norwegian", "Gjenkjenn norsk tekst"),
        .init("pl", "Polish", "Rozpoznaj polski tekst"),
        .init("pt", "Portuguese", "Reconhecer texto português"),
        .init("ro", "Romanian", "Recunoașterea textului"),
        .init("ru", "Russian", "Русский текст"),
        .init("es", "Spanish", "Reconocer texto en español"),
        .init("sv", "Swedish", "Känn igen svensk text"),
        .init("tr", "Turkish", "Türkçe metni tanı"),
        .init("uk", "Ukrainian", "Український текст"),
        .init("vi", "Vietnamese", "Nhận dạng văn bản tiếng Việt")
    ]

    static func identifier(for locale: String) -> String? {
        let language = Locale.Language(identifier: locale)
        guard let code = language.languageCode?.identifier else { return nil }
        switch code {
        case "zh", "yue":
            return code + (language.script?.identifier == "Hant" ? "-Hant" : "-Hans")
        case "nb", "nn": return "no"
        case "ars": return "ar"
        default: return code
        }
    }

    static let available: [CaptureLanguage] = {
        guard let supported = try? VNRecognizeTextRequest().supportedRecognitionLanguages() else {
            return catalog
        }
        let ids = Set(supported.compactMap(identifier))
        let matches = catalog.filter { ids.contains($0.id) }
        return matches.isEmpty ? catalog : matches
    }()

    /// A layout can list dozens of languages that share its alphabet. Only
    /// its first entry describes the language of the layout itself.
    @MainActor
    static func keyboardLanguages() -> [String] {
        let filter = [kTISPropertyInputSourceCategory!: kTISCategoryKeyboardInputSource!,
                      kTISPropertyInputSourceIsEnabled!: kCFBooleanTrue!] as CFDictionary
        guard let list = TISCreateInputSourceList(filter, false)?.takeRetainedValue(),
              let sources = list as? [TISInputSource] else { return [] }
        return sources.compactMap { source in
            guard let raw = TISGetInputSourceProperty(source, kTISPropertyInputSourceLanguages) else { return nil }
            let languages = Unmanaged<CFArray>.fromOpaque(raw).takeUnretainedValue() as? [String]
            return languages?.first
        }
    }
}

struct LanguageProfile: Equatable {
    private static let key = "captureLanguages"
    let languages: [CaptureLanguage]

    init?(ids: [String]) {
        let matches = CaptureLanguage.available.filter { ids.contains($0.id) }
        guard !matches.isEmpty else { return nil }
        languages = matches
    }

    static func saved(in defaults: UserDefaults = .standard) -> Self? {
        Self(ids: defaults.stringArray(forKey: key) ?? [])
    }

    func save(in defaults: UserDefaults = .standard) {
        defaults.set(languages.map(\.id), forKey: Self.key)
    }

    static func suggested(preferred: [String], keyboards: [String]) -> Self {
        let ids = (preferred + keyboards).compactMap(CaptureLanguage.identifier)
        return Self(ids: ids) ?? Self(ids: [CaptureLanguage.available[0].id])!
    }

    var summary: String {
        let names = languages.prefix(2).map(\.name).joined(separator: ", ")
        return languages.count > 2 ? "\(names) +\(languages.count - 2)" : names
    }

    // The first language uses the persistent server. Keep the rest off the
    // capture queue, even for a large profile on a cold Mac.
    var primarySample: String { languages[0].sample }
    var additionalSamples: [String] { languages.dropFirst().map(\.sample) }
}

@MainActor
final class LanguagePicker: NSWindowController, NSWindowDelegate {
    private let initial: LanguageProfile
    private var choices: [NSButton] = []
    private let saveButton = NSButton(title: "Save", target: nil, action: nil)
    private var result: LanguageProfile?
    private let completion: (LanguageProfile) -> Void

    init(profile: LanguageProfile, firstLaunch: Bool, completion: @escaping (LanguageProfile) -> Void) {
        initial = profile
        self.completion = completion
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 490, height: 520),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        super.init(window: window)
        window.title = firstLaunch ? "Welcome to TextS" : "Capture Languages"
        window.delegate = self
        window.isReleasedWhenClosed = false

        let title = NSTextField(labelWithString: "Which languages do you capture?")
        title.font = .systemFont(ofSize: 19, weight: .semibold)
        let detail = NSTextField(wrappingLabelWithString:
            "TextS prepares these languages when it opens. Accurate recognition can still detect other languages.")
        detail.textColor = .secondaryLabelColor

        let selected = profile.languages
        let options = selected + CaptureLanguage.available.filter { !selected.contains($0) }
        choices = options.map { language in
            let button = NSButton(checkboxWithTitle: language.name, target: self, action: #selector(selectionChanged))
            button.identifier = NSUserInterfaceItemIdentifier(language.id)
            button.state = selected.contains(language) ? .on : .off
            return button
        }
        let rows = stride(from: 0, to: choices.count, by: 2).map { i -> [NSView] in
            [choices[i], i + 1 < choices.count ? choices[i + 1] : NSGridCell.emptyContentView]
        }
        let grid = NSGridView(views: rows)
        grid.xPlacement = .leading
        grid.column(at: 0).width = 214
        grid.rowSpacing = 7
        grid.columnSpacing = 10

        let note = NSTextField(wrappingLabelWithString: firstLaunch
            ? "Suggestions use your Mac’s languages and keyboards. Your choices stay on this Mac."
            : "Choose at least one language. Your choices stay on this Mac.")
        note.font = .systemFont(ofSize: 11)
        note.textColor = .secondaryLabelColor

        let cancel = NSButton(title: firstLaunch ? "Use Suggestions" : "Cancel", target: self, action: #selector(close))
        cancel.keyEquivalent = "\u{1b}"
        saveButton.target = self
        saveButton.action = #selector(save)
        saveButton.keyEquivalent = "\r"
        let actions = NSStackView(views: [NSView(), cancel, saveButton])
        actions.spacing = 8
        let stack = NSStackView(views: [title, detail, grid, note, actions])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        let content = window.contentView!
        content.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -24),
            stack.topAnchor.constraint(equalTo: content.topAnchor, constant: 22),
            detail.widthAnchor.constraint(equalTo: stack.widthAnchor),
            note.widthAnchor.constraint(equalTo: stack.widthAnchor),
            actions.widthAnchor.constraint(equalTo: stack.widthAnchor)
        ])
        content.layoutSubtreeIfNeeded()
        window.setContentSize(NSSize(width: 490, height: stack.frame.height + 44))
        window.center()
    }

    required init?(coder: NSCoder) { fatalError("LanguagePicker is created in code") }

    @objc private func selectionChanged() {
        saveButton.isEnabled = choices.contains { $0.state == .on }
    }

    @objc private func save() {
        let ids = choices.filter { $0.state == .on }.compactMap { $0.identifier?.rawValue }
        guard let profile = LanguageProfile(ids: ids) else { return }
        result = profile
        close()
    }

    func windowWillClose(_ notification: Notification) {
        completion(result ?? initial)
    }
}
