import SwiftUI

/// "Join private challenge" tab (Figma: JoinChallenge and its error states).
struct JoinChallengeView: View {
    var onJoined: (Challenge) -> Void
    @State private var viewModel: JoinChallengeViewModel

    init(
        service: any PlayerChallengeService,
        playerName: String,
        onJoined: @escaping (Challenge) -> Void
    ) {
        self.onJoined = onJoined
        _viewModel = State(initialValue: JoinChallengeViewModel(service: service, playerName: playerName))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                Text(L("Type the code to join"))
                    .font(.appSubheadline)
                    .foregroundStyle(Color.appTextPrimary)

                AppCard {
                    AppTextField(
                        title: viewModel.fieldTitle,
                        placeholder: L("Enter challenge code"),
                        text: $viewModel.code,
                        errorMessage: viewModel.error?.message,
                        keyboard: .asciiCapable,
                        autocapitalization: .characters
                    )
                }

                // In the scroll content, so the keyboard never covers it.
                PrimaryButton(title: viewModel.buttonTitle, isLoading: viewModel.isLoading) {
                    Task {
                        if let challenge = await viewModel.submit() { onJoined(challenge) }
                    }
                }
            }
            .padding(.horizontal, AppSpacing.large)
            .padding(.bottom, AppSpacing.medium)
        }
        .scrollDismissesKeyboard(.interactively)
        .onChange(of: viewModel.code) { viewModel.codeChanged() }
    }
}
