import AppKit

/// One element of an `AccessibilityTree`: what VoiceOver says for it and
/// what it can do with it.
@MainActor
struct AccessibilityElement {
    let role: String
    let label: String
    let value: String
    let isSelected: Bool
    /// The names of its custom actions, such as "Clean".
    let actions: [String]
    let children: [AccessibilityElement]
    private let object: NSObject

    init(_ object: NSObject) {
        let any = object as AnyObject
        self.object = object
        self.role = Self.text(of: object, "accessibilityRole")
        self.label = Self.text(of: object, "accessibilityLabel")
        self.value = Self.text(of: object, "accessibilityValue")
        self.isSelected = any.isAccessibilitySelected?() ?? false
        self.actions = any.accessibilityCustomActions?()?.map(\.name) ?? []
        self.children = (any.accessibilityChildren?() ?? [])
            .compactMap { $0 as? NSObject }
            .map(AccessibilityElement.init)
    }

    /// Itself and everything inside it, depth first.
    var all: [AccessibilityElement] {
        [self] + self.children.flatMap(\.all)
    }

    /// VoiceOver's default action, VO-Space.
    func press() {
        _ = (self.object as AnyObject).accessibilityPerformPress?()
    }

    /// A custom action by its name, from VoiceOver's actions menu.
    func perform(_ name: String) {
        let action = (self.object as AnyObject).accessibilityCustomActions?()?.first { $0.name == name }
        _ = action?.handler?()
    }

    private static func text(of object: NSObject, _ key: String) -> String {
        guard object.responds(to: NSSelectorFromString(key)) else {
            return ""
        }

        return object.value(forKey: key).map { "\($0)" } ?? ""
    }
}
