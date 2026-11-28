//
//  ImagePicker.swift
//  밑줄
//
//  카메라/앨범 공용 이미지 피커. 시뮬레이터처럼 카메라가 없는 환경에서는 자동으로 앨범으로 폴백.
//  맥에는 카메라가 없으니 같은 자리에서 이미지 파일을 끌어다 놓거나 고른다.
//

import SwiftUI
import UniformTypeIdentifiers

#if os(iOS)
import UIKit

struct ImagePicker: UIViewControllerRepresentable {
    enum Source {
        case camera
        case photoLibrary
    }

    let source: Source
    let onImage: (PlatformImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        if source == .camera && UIImagePickerController.isSourceTypeAvailable(.camera) {
            picker.sourceType = .camera
        } else {
            picker.sourceType = .photoLibrary
        }
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: ImagePicker
        init(_ parent: ImagePicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage {
                parent.onImage(image)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

#else

/// 맥: 책 사진 파일을 이 칸에 끌어다 놓거나 파일 창에서 고른다. 고르면 시트가 닫힌다.
struct ImagePicker: View {
    enum Source {
        case camera
        case photoLibrary
    }

    let source: Source
    let onImage: (PlatformImage) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var isImporting = false
    @State private var isTargeted = false

    var body: some View {
        VStack(spacing: 16) {
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
                .foregroundStyle(isTargeted ? Color.accentColor : .secondary.opacity(0.5))
                .background(isTargeted ? Color.accentColor.opacity(0.08) : .clear, in: .rect(cornerRadius: 14))
                .overlay {
                    VStack(spacing: 10) {
                        Image(systemName: "photo.badge.plus")
                            .font(.system(size: 44))
                            .foregroundStyle(.tint)
                            .accessibilityHidden(true)
                        Text("책 사진 파일을 여기에 끌어다 놓으세요")
                            .font(.headline)
                    }
                    .padding()
                }
                .dropDestination(for: URL.self) { urls, _ in
                    guard let image = urls.lazy.compactMap(Self.image(at:)).first else { return false }
                    pick(image)
                    return true
                } isTargeted: { isTargeted = $0 }

            HStack {
                Button("취소", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button("파일 고르기…") { isImporting = true }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(minWidth: 420, minHeight: 320)
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.image]) { result in
            if case .success(let url) = result, let image = Self.image(at: url) { pick(image) }
        }
    }

    private func pick(_ image: PlatformImage) {
        onImage(image)
        dismiss()
    }

    /// 파일 창에서 고른 파일은 잠깐 열쇠를 받아 읽는다 (샌드박스). 끌어다 놓은 파일은 열쇠 없이 읽힌다.
    static func image(at url: URL) -> PlatformImage? {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        return PlatformImage(contentsOf: url)
    }
}

#endif

/// "카메라로 찍기 / 앨범에서 선택" 선택지를 보여주는 공용 버튼 그룹.
/// 카메라를 주 행동(강조), 앨범을 보조 행동으로 두어 위계를 명확히 한다.
struct PhotoSourceButtons: View {
    /// 버튼 위에 얹을 안내 문구(비우면 표시하지 않음)
    var title: String = ""
    let onPick: (ImagePicker.Source) -> Void

    var body: some View {
        VStack(spacing: 12) {
            if !title.isEmpty {
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            #if os(macOS)
            Button {
                onPick(.photoLibrary)
            } label: {
                Label("이미지 파일 넣기", systemImage: "photo.badge.plus")
            }
            .buttonStyle(.brandPrimary)
            #else
            Button {
                onPick(.camera)
            } label: {
                Label("카메라로 찍기", systemImage: "camera.fill")
            }
            .buttonStyle(.brandPrimary)

            Button {
                onPick(.photoLibrary)
            } label: {
                Label("앨범에서 선택", systemImage: "photo.on.rectangle")
            }
            .buttonStyle(.brandSecondary)
            #endif
        }
        .padding(.horizontal, Theme.screenPadding)
    }
}
