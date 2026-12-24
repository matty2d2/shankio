import SwiftUI
import UIKit
import ShankioCore

enum RosterApprovalRole: String, Identifiable, CaseIterable {
    case homeCaptain
    case homeCoach
    case awayCaptain
    case awayCoach

    var id: String { rawValue }

    func title(home: String, away: String) -> String {
        switch self {
        case .homeCaptain: return "Home team: \(home) captain"
        case .homeCoach: return "Home team: \(home) coach"
        case .awayCaptain: return "Away team: \(away) captain"
        case .awayCoach: return "Away team: \(away) coach"
        }
    }
}

struct RosterApprovalStepView: View {
    let config: MatchConfig
    let homeLabel: String
    let awayLabel: String
    @Binding var homeStaff: TeamStaff
    @Binding var awayStaff: TeamStaff

    @State private var sheetImage: UIImage?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Check the filled roster, then collect each captain and coach signature.")
                    .font(.subheadline)
                    .foregroundStyle(ShankioTheme.textSecondary)

                HStack {
                    Spacer(minLength: 0)
                    Group {
                        if let sheetImage {
                            Image(uiImage: sheetImage)
                                .resizable()
                                .scaledToFit()
                                .containerRelativeFrame(.horizontal) { width, _ in width / 3 }
                                .padding(8)
                        } else {
                            ProgressView("Preparing scoresheet")
                                .containerRelativeFrame(.horizontal) { width, _ in width / 3 }
                                .frame(minHeight: 240)
                        }
                    }
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 12))
                    Spacer(minLength: 0)
                }

                signatureRow(.homeCaptain, .awayCaptain)
                signatureRow(.homeCoach, .awayCoach)
            }
            .padding()
        }
        .onAppear(perform: refreshPreview)
        .onChange(of: homeStaff) { _, _ in
            refreshPreview()
        }
        .onChange(of: awayStaff) { _, _ in
            refreshPreview()
        }
    }

    private func signatureRow(_ left: RosterApprovalRole, _ right: RosterApprovalRole) -> some View {
        HStack(alignment: .top, spacing: 14) {
            signatureSection(left)
            Rectangle()
                .fill(Color.white.opacity(0.28))
                .frame(width: 1.5)
                .padding(.vertical, 2)
            signatureSection(right)
        }
    }

    private func signatureSection(_ role: RosterApprovalRole) -> some View {
        FreeformSignatureSection(
            title: role.title(home: homeLabel, away: awayLabel),
            signedPNG: signature(for: role),
            onApprove: { data in
                setSignature(data, for: role)
            },
            onClearApproved: {
                setSignature(nil, for: role)
            }
        )
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func signature(for role: RosterApprovalRole) -> Data? {
        switch role {
        case .homeCaptain: return homeStaff.captainSignaturePNG
        case .homeCoach: return homeStaff.coachSignaturePNG
        case .awayCaptain: return awayStaff.captainSignaturePNG
        case .awayCoach: return awayStaff.coachSignaturePNG
        }
    }

    private func setSignature(_ data: Data?, for role: RosterApprovalRole) {
        switch role {
        case .homeCaptain: homeStaff.captainSignaturePNG = data
        case .homeCoach: homeStaff.coachSignaturePNG = data
        case .awayCaptain: awayStaff.captainSignaturePNG = data
        case .awayCoach: awayStaff.coachSignaturePNG = data
        }
    }

    private func refreshPreview() {
        sheetImage = PDFExporter.approvalRosterImage(config: config)
    }
}
