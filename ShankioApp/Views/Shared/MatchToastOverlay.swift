import SwiftUI

struct MatchToastOverlay: ViewModifier {
    var toast: String?

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottomTrailing) {
                if let toast {
                    Text(toast)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.trailing)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(ShankioTheme.surfaceRaised.opacity(0.96), in: RoundedRectangle(cornerRadius: 12))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Color.white.opacity(0.12), lineWidth: 1)
                        )
                        .padding(20)
                        .allowsHitTesting(false)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                        .accessibilityAddTraits(.isStaticText)
                }
            }
            .animation(.easeInOut(duration: 0.2), value: toast)
    }
}

extension View {
    func matchToast(_ toast: String?) -> some View {
        modifier(MatchToastOverlay(toast: toast))
    }

    func undoTimingConfirmation(_ controller: MatchController) -> some View {
        alert(
            "Are you sure?",
            isPresented: Binding(
                get: { controller.pendingUndoConfirmation != nil },
                set: { if !$0 { controller.pendingUndoConfirmation = nil } }
            )
        ) {
            Button("Undo", role: .destructive) {
                controller.confirmPendingUndo()
            }
            Button("Cancel", role: .cancel) {
                controller.pendingUndoConfirmation = nil
            }
        } message: {
            Text(controller.pendingUndoMessage)
        }
    }
}
