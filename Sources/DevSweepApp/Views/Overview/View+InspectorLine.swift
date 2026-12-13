import SwiftUI

extension View {
    /// A line of the inspector's lists as one stop, for the keyboard and
    /// VoiceOver alike: it says `spoken`, and Space and VO-Space both
    /// `press` it. A line that isn't a stop is still read, as one element.
    func inspectorLine(
        _ spoken: SpokenLine,
        isStop: Bool,
        press: @escaping @MainActor () -> Void,
    ) -> some View {
        self
            .keyboardStop(isStop, space: press)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken.label)
            .accessibilityValue(spoken.value)
            .accessibilityAddTraits(isStop ? .isButton : [])
            .accessibilityAction {
                if isStop {
                    press()
                }
            }
    }
}
