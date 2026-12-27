
import SwiftUI

/// "Join private challenge" tab (Figma: JoinChallenge and its error states).
struct JoinChallengeView: View {

    /// Called with the challenge once the code was accepted.
    var onJoined: (Challenge) -> Void

    @State private var viewModel: JoinChallengeViewModel

    init(
        service: any PlayService,
        onJoined: @escaping (Challenge) -> Void
    ) {
        self.onJoined = onJoined
        _viewModel = State(
            initialValue: JoinChallengeViewModel(service: service)
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {

                Text("Type the code to join")
                    .font(.appSubheadline)
                    .foregroundStyle(Color.appTextPrimary)

                AppCard {
                    AppTextField(
                        title: viewModel.fieldTitle,
                        placeholder: "Enter challenge code",
                        text: $viewModel.code,
                        errorMessage: viewModel.error?.message,
                        keyboard: .asciiCapable,
                        autocapitalization: .characters
                    )
                }
            }
            .padding(.horizontal, AppSpacing.large)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            PrimaryButton(
                title: viewModel.buttonTitle,
                isLoading: viewModel.isLoading
            ) {
                Task {
                    if let challenge = await viewModel.submit() {
                        onJoined(challenge)
                    }
                }
            }
            .padding(.horizontal, AppSpacing.large)
            .padding(.bottom, AppSpacing.medium)
        }
        .onChange(of: viewModel.code) {
            viewModel.codeChanged()
        }
    }
}
