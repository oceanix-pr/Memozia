import SwiftUI

extension LayoutDirection {
    /// macOS 可以单独切换应用语言。按本次启动实际载入的资源设置阅读方向。
    @MainActor static let interfaceLanguageDirection: LayoutDirection = {
        if UserDefaults.standard.bool(forKey: "NSForceRightToLeft") { return .rightToLeft }
        let selected = UserDefaults.standard.string(forKey: MenuBarController.appLanguageDefaultsKey) ?? ""
        let language = selected.isEmpty ? (Bundle.main.preferredLocalizations.first ?? Locale.current.identifier) : selected
        return Locale.Language(identifier: language).characterDirection == .rightToLeft ? .rightToLeft : .leftToRight
    }()
}

struct InterfaceLanguagePicker: View {
    @AppStorage(MenuBarController.appLanguageDefaultsKey) private var language = ""

    var body: some View {
        Picker(selection: Binding(get: { language }, set: MenuBarController.applyInterfaceLanguage)) {
            Text("跟随系统").tag("")
            ForEach(ContentLanguages.choices, id: \.code) { Text($0.nativeName).tag($0.code) }
        } label: {
            Label("界面语言", systemImage: "globe")
        }
        .accessibilityIdentifier("interfaceLanguage")
    }
}
