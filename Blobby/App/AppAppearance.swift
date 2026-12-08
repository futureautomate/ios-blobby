import SwiftUI
import UIKit

// App-only (uses UIApplication.shared, which widget extensions can't use). Theme.swift is shared with the widget.

/// Applies the Light / Night / Auto choice.
/// Sets the window's interface style directly (instead of SwiftUI's preferredColorScheme),
/// because going back to "Auto" with preferredColorScheme(nil) doesn't refresh the screen
/// or sheet you're on until you navigate away.
struct AppAppearance: ViewModifier {
    @AppStorage(Appearance.key) private var appearance = Appearance.auto.rawValue

    private var style: UIUserInterfaceStyle {
        if LaunchOptions.night { return .dark }
        switch Appearance(rawValue: appearance) ?? .auto {
        case .auto: return .unspecified
        case .day: return .light
        case .night: return .dark
        }
    }

    func body(content: Content) -> some View {
        content
            // No grey scroll bar on the right edge anywhere (root view and every sheet use this modifier).
            .scrollIndicators(.hidden)
            .onAppear { apply() }
            .onChange(of: appearance) { apply() }
    }

    private func apply() {
        let style = self.style
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                UIView.transition(with: window, duration: 0.3, options: .transitionCrossDissolve) {
                    window.overrideUserInterfaceStyle = style
                }
            }
        }
    }
}

extension View {
    func appAppearance() -> some View { modifier(AppAppearance()) }
}

