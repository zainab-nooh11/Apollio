import SwiftUI

/// "Join private challenge" tab (Figma: JoinChallenge and its error states).
struct JoinChallengeView: View {
    /// Called with the challenge once the code was accepted.
    var onJoined: (Challenge) -> Void

    @State private var viewModel: JoinChallengeViewModel

    init(service: any PlayService, onJoined: @escaping (Challenge) -> Void) {
        self.onJoined = onJoined
        _viewModel = State(initialValue: JoinChallengeViewModel(service: service))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                Text("Type the code to join")
                    .font(.appSubheadline)
                    .foregroundStyle(Color.appTextPrimary)

                AppCard {
                    // The field shows the red border and the error text from the view model.
                    AppTextField(title: viewModel.fieldTitle,
                                 placeholder: "Enter challenge code",
                                 text: $viewModel.code,
                                 errorMessage: viewModel.error?.message,
                                 keyboard: .numberPad)
                }
            }
            .padding(.horizontal, AppSpacing.large)
        }
        .scrollDismissesKeyboard(.interactively)
        // Button stays pinned at the bottom, like in the design.
        .safeAreaInset(edge: .bottom) {
            PrimaryButton(title: viewModel.buttonTitle, isLoading: viewModel.isLoading) {
                Task {
                    if let challenge = await viewModel.submit() { onJoined(challenge) }
                }
            }
            .padding(.horizontal, AppSpacing.large)
            .padding(.bottom, AppSpacing.medium)
        }
        .onChange(of: viewModel.code) { viewModel.codeChanged() }
    }
}
