//
//  ChangeProfilePictureSheet.swift
//  Apollio
//
//  Created by Zahra on 12/12/2026.
//

import SwiftUI
import PhotosUI
import UIKit

struct ChangeProfilePictureSheet: View {
    /// Called with the picture when the admin taps the check mark.
    let onConfirm: (Data) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var pickerItem: PhotosPickerItem?
    @State private var pendingData: Data?
    @State private var isShowingCamera = false

    private var isCameraAvailable: Bool {
        UIImagePickerController.isSourceTypeAvailable(.camera)
    }

    var body: some View {
        // Built here (not inside the picker's label) so the translated words are read on the main actor.
        let cameraRow = optionRow(
            title: L("Camera"),
            systemImage: "camera",
            note: isCameraAvailable ? nil : L("Not available on this device")
        )
        let albumRow = optionRow(title: L("Photo Album"), systemImage: "photo.on.rectangle", note: nil)

        return VStack(spacing: AppSpacing.medium) {
            // Top bar: X · title · check
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .accessibilityLabel(L("Cancel"))

                Spacer()

                Text(L("Change profile picture"))
                    .font(.appHeadline)
                    .foregroundStyle(Color.appTextPrimary)
                    .accessibilityAddTraits(.isHeader)

                Spacer()

                Button {
                    if let pendingData { onConfirm(pendingData) }
                    dismiss()
                } label: {
                    Image(systemName: "checkmark")
                }
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.circle)
                .disabled(pendingData == nil)
                .accessibilityLabel(L("Use this picture"))
            }

            VStack(spacing: 0) {
                // Camera
                Button { isShowingCamera = true } label: {
                    cameraRow
                }
                .disabled(!isCameraAvailable)

                AdminRowDivider()

                // Photo Album
                PhotosPicker(selection: $pickerItem, matching: .images) {
                    albumRow
                }
            }
            .buttonStyle(.plain)

            if let pendingData {
                HStack(spacing: 12) {
                    AdminAvatarView(data: pendingData, size: 56)
                    Text(L("New picture selected. Tap the check mark to use it."))
                        .font(.appFootnote)
                        .foregroundStyle(Color.appTextSecondary)
                    Spacer(minLength: 0)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(AppSpacing.medium)
        .presentationDetents([.height(340), .large])
        .presentationDragIndicator(.visible)
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task { pendingData = try? await item.loadTransferable(type: Data.self) }
        }
        .fullScreenCover(isPresented: $isShowingCamera) {
            CameraPicker { data in
                if let data { pendingData = data }
            }
            .ignoresSafeArea()
        }
    }

    private func optionRow(title: String, systemImage: String, note: String?) -> some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .foregroundStyle(Color.appPrimaryButton)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(L(title))
                    .font(.appBody)
                    .foregroundStyle(Color.appTextPrimary)
                if let note {
                    Text(L(note))
                        .font(.appFootnote)
                        .foregroundStyle(Color.appTextSecondary)
                }
            }
            Spacer()
        }
        .padding(.vertical, 14)
        .contentShape(.rect)
    }
}

/// The phone's camera, wrapped so SwiftUI can show it.
struct CameraPicker: UIViewControllerRepresentable {
    let onCapture: (Data?) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    @MainActor
    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        private let parent: CameraPicker

        init(parent: CameraPicker) {
            self.parent = parent
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            let image = info[.originalImage] as? UIImage
            parent.onCapture(image?.jpegData(compressionQuality: 0.8))
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

#Preview("Change picture sheet") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            ChangeProfilePictureSheet { _ in }
        }
}
