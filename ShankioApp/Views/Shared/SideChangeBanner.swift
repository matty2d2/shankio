import SwiftUI
import UIKit
import ShankioCore

struct SideChangeBanner: View {
    let prompt: SideChangePrompt
    var onAcknowledge: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Text(prompt.message)
                .font(.headline)
                .multilineTextAlignment(.center)
            Button("Sides changed", action: onAcknowledge)
                .buttonStyle(.borderedProminent)
                .tint(ShankioTheme.amber)
                .frame(minHeight: 48)
        }
        .padding()
        .frame(maxWidth: .infinity)
        .background(ShankioTheme.amber.opacity(0.16), in: RoundedRectangle(cornerRadius: 16))
        .accessibilityAddTraits(.isModal)
        .onAppear {
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
        }
    }
}
