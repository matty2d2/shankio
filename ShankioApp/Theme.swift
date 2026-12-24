import SwiftUI
import UIKit

enum ShankioTheme {
    static let background = Color(red: 0.05, green: 0.07, blue: 0.12)
    static let surface = Color(red: 0.10, green: 0.13, blue: 0.20)
    static let surfaceRaised = Color(red: 0.14, green: 0.18, blue: 0.27)
    static let amber = Color(red: 0.96, green: 0.65, blue: 0.14)
    static let textPrimary = Color.white
    static let textSecondary = Color.white.opacity(0.68)
    static let danger = Color(red: 0.94, green: 0.33, blue: 0.31)
    static let success = Color(red: 0.30, green: 0.78, blue: 0.55)

    static func color(hex: String) -> Color {
        var value = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        if value.count == 6 { value = "FF" + value }
        var int: UInt64 = 0
        Scanner(string: value).scanHexInt64(&int)
        let a = Double((int >> 24) & 0xFF) / 255
        let r = Double((int >> 16) & 0xFF) / 255
        let g = Double((int >> 8) & 0xFF) / 255
        let b = Double(int & 0xFF) / 255
        return Color(.sRGB, red: r, green: g, blue: b, opacity: a)
    }
}

struct ShankioBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(ShankioTheme.background.ignoresSafeArea())
            .preferredColorScheme(.dark)
    }
}

extension View {
    func shankioScreen() -> some View {
        modifier(ShankioBackground())
    }

    func dismissKeyboardOnOutsideTap() -> some View {
        background(DismissKeyboardOnOutsideTap())
    }
}

enum Keyboard {
    static func dismiss() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

private struct DismissKeyboardOnOutsideTap: UIViewRepresentable {
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UIView {
        let view = UIView(frame: .zero)
        view.isUserInteractionEnabled = false
        context.coordinator.attach(from: view)
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.attach(from: uiView)
    }

    static func dismantleUIView(_ uiView: UIView, coordinator: Coordinator) {
        coordinator.detach()
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        private weak var window: UIWindow?
        private var tap: UITapGestureRecognizer?
        private var keyboardVisible = false
        private var observers: [NSObjectProtocol] = []

        override init() {
            super.init()
            let center = NotificationCenter.default
            observers = [
                center.addObserver(forName: UIResponder.keyboardWillShowNotification, object: nil, queue: .main) { [weak self] _ in
                    self?.keyboardVisible = true
                },
                center.addObserver(forName: UIResponder.keyboardDidHideNotification, object: nil, queue: .main) { [weak self] _ in
                    self?.keyboardVisible = false
                }
            ]
        }

        deinit {
            observers.forEach(NotificationCenter.default.removeObserver)
        }

        func attach(from view: UIView) {
            DispatchQueue.main.async { [weak self, weak view] in
                guard let self, let window = view?.window else { return }
                if self.window === window, self.tap != nil { return }
                self.detachGesture()
                let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
                tap.cancelsTouchesInView = false
                tap.delegate = self
                window.addGestureRecognizer(tap)
                self.tap = tap
                self.window = window
            }
        }

        func detach() {
            detachGesture()
        }

        private func detachGesture() {
            if let tap, let window {
                window.removeGestureRecognizer(tap)
            }
            tap = nil
            window = nil
        }

        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            guard keyboardVisible, let window = gesture.view else { return }
            let point = gesture.location(in: window)
            if let hit = window.hitTest(point, with: nil), hit.isInsideTextInput {
                return
            }
            DispatchQueue.main.async {
                Keyboard.dismiss()
            }
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            true
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            keyboardVisible
        }
    }
}

private extension UIView {
    var isInsideTextInput: Bool {
        var current: UIView? = self
        while let view = current {
            if view is UITextField || view is UITextView {
                return true
            }
            current = view.superview
        }
        return false
    }
}

enum DeviceKind {
    static var isLaptop: Bool {
        if ProcessInfo.processInfo.isiOSAppOnMac { return true }
        if UIDevice.current.userInterfaceIdiom == .mac { return true }
        #if targetEnvironment(macCatalyst) || targetEnvironment(simulator)
        return true
        #else
        return false
        #endif
    }
}

struct PointAwardButtonStyle: ButtonStyle {
    var color: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                color.opacity(configuration.isPressed ? 0.82 : 1),
                in: RoundedRectangle(cornerRadius: 3, style: .continuous)
            )
    }
}
