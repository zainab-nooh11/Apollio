//
//  ReportProblemView.swift
//  Apollio
//
//  Created by Zahra on 12/12/2026.
//

import SwiftUI
import PhotosUI
import UIKit

struct ReportProblemView: View {
    @State private var viewModel: ReportProblemViewModel
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var isShowingCamera = false
    @Environment(\.dismiss) private var dismiss
    /// "ADMIN" on the admin side, nothing on the player side.
    private let eyebrow: String?

    init(viewModel: ReportProblemViewModel, eyebrow: String? = "ADMIN") {
        _viewModel = State(initialValue: viewModel)
        self.eyebrow = eyebrow
    }

    private var isCameraAvailable: Bool {
        UIImagePickerController.isSourceTypeAvailable(.camera)
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        ScrollView {
            VStack(spacing: AppSpacing.medium) {
                ScreenHeader(
                    eyebrow: eyebrow,
                    title: L("Report a problem"),
                    subtitle: L("Write a problem you are facing for the customer service.")
                )

                // A small "email": To / From / the letter / the pictures / the paperclip and camera bar
                AdminListCard {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("\(L("To:")) \(ReportProblemViewModel.supportEmail)")
                            .font(.appBody)
                            .foregroundStyle(Color.appTextPrimary)
                            .padding(.bottom, 12)

                        AdminRowDivider().padding(.horizontal, -AppSpacing.medium)

                        Text("\(L("From:")) \(viewModel.fromEmail)")
                            .font(.appBody)
                            .foregroundStyle(Color.appTextPrimary)
                            .padding(.vertical, 12)

                        AdminRowDivider().padding(.horizontal, -AppSpacing.medium)

                        TextEditor(text: $viewModel.message)
                            .font(.appBody)
                            .foregroundStyle(Color.appTextPrimary)
                            .scrollContentBackground(.hidden)
                            .frame(minHeight: 220)
                            .overlay(alignment: .topLeading) {
                                if viewModel.message.isEmpty {
                                    Text(L("Write your letter..."))
                                        .font(.appBody)
                                        .foregroundStyle(Color.appTextSecondary)
                                        .padding(.top, 8)
                                        .padding(.leading, 5)
                                        .allowsHitTesting(false)
                                }
                            }
                            .padding(.top, 4)
                            .accessibilityLabel(L("Your message"))
                            .onChange(of: viewModel.message) { viewModel.messageError = nil }

                        if !viewModel.attachments.isEmpty {
                            attachmentStrip
                                .padding(.top, 8)
                        }
                    }
                    .padding(AppSpacing.medium)

                    Rectangle()
                        .fill(Color.appBorder)
                        .frame(height: 1)

                    attachBar
                }

                if let messageError = viewModel.messageError {
                    ErrorBanner(message: messageError)
                }

                if let sendError = viewModel.sendError {
                    ErrorBanner(message: sendError)
                }
            }
            .padding(AppSpacing.medium)
            .readableContentWidth()
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            PrimaryButton(title: L("Send"), isLoading: viewModel.isSending) {
                Task { await viewModel.send() }
            }
            .padding(.horizontal, AppSpacing.medium)
            .padding(.bottom, AppSpacing.small)
            .readableContentWidth()
        }
        .appScreenBackground()
        .appNavigationBar(L("Report a problem"))
        .onChange(of: pickerItems) { _, items in
            guard !items.isEmpty else { return }
            Task {
                for item in items {
                    if let data = try? await item.loadTransferable(type: Data.self) {
                        viewModel.addAttachment(data)
                    }
                }
                pickerItems = []
            }
        }
        .fullScreenCover(isPresented: $isShowingCamera) {
            CameraPicker { data in
                if let data { viewModel.addAttachment(data) }
            }
            .ignoresSafeArea()
        }
        .alert(L("Message sent"), isPresented: $viewModel.didSend) {
            Button(L("OK")) { dismiss() }
        } message: {
            Text(L("Thank you. Customer service will get back to you by email."))
        }
    }

    // MARK: Pieces

    /// The paperclip (attach a picture) and the camera (take a picture) at the bottom of the card.
    private var attachBar: some View {
        HStack(spacing: AppSpacing.small) {
            PhotosPicker(
                selection: $pickerItems,
                maxSelectionCount: max(1, viewModel.remainingAttachments),
                matching: .images
            ) {
                Image(systemName: "paperclip")
                    .font(.system(size: 20))
                    .foregroundStyle(Color.appTextPrimary)
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .disabled(!viewModel.canAddAttachment)
            .accessibilityLabel(L("Attach a picture"))

            Button { isShowingCamera = true } label: {
                Image(systemName: "camera")
                    .font(.system(size: 20))
                    .foregroundStyle(Color.appTextPrimary)
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .disabled(!viewModel.canAddAttachment || !isCameraAvailable)
            .accessibilityLabel(L("Take a picture"))
            .accessibilityHint(isCameraAvailable ? "" : L("Camera isn't available on this device"))

            Spacer(minLength: 0)

            if !viewModel.canAddAttachment {
                Text(L("You can attach up to 3 pictures."))
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextSecondary)
                    .padding(.trailing, AppSpacing.small)
            }
        }
        .buttonStyle(.plain)
        .opacity(viewModel.canAddAttachment ? 1 : 0.6)
        .padding(.horizontal, AppSpacing.small)
        .frame(minHeight: 48)
    }

    /// Small previews of the attached pictures, each with a remove button.
    private var attachmentStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: AppSpacing.small) {
                ForEach(viewModel.attachments) { attachment in
                    ZStack(alignment: .topTrailing) {
                        if let image = UIImage(data: attachment.data) {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 72, height: 72)
                                .clipShape(.rect(cornerRadius: 12))
                                .accessibilityLabel(L("Attached picture"))
                        }

                        Button {
                            viewModel.removeAttachment(attachment)
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 20))
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(Color.white, Color.black.opacity(0.65))
                        }
                        .buttonStyle(.plain)
                        .offset(x: 6, y: -6)
                        .accessibilityLabel(L("Remove picture"))
                    }
                    .padding(.top, 6)
                    .padding(.trailing, 6)
                }
            }
        }
    }
}

#Preview("Report a problem") {
    NavigationStack {
        ReportProblemView(viewModel: .init(fromEmail: "admin@apollio.com", service: MockAdminSettingsService()))
    }
}

#Preview("Report a problem – Dark") {
    NavigationStack {
        ReportProblemView(viewModel: .init(fromEmail: "admin@apollio.com", service: MockAdminSettingsService()))
    }
    .preferredColorScheme(.dark)
}
