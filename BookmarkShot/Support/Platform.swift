//
//  Platform.swift
//  밑줄
//
//  아이폰 · 아이패드와 맥이 갈리는 곳을 여기 한 곳에 모은다. 화면 코드는 이 이름들만 본다.
//  - 그림: 아이폰 · 아이패드는 UIImage, 맥은 NSImage → `PlatformImage`.
//    맥 쪽에는 앱이 UIImage 에서 쓰던 몇 가지(cgImage · jpeg/png · 방향)만 같은 이름으로 둔다.
//  - 맥에 없는 막대 자리 · 키보드 종류 · 바탕색 · 화면 읽기 확인.
//

import SwiftUI
import ImageIO

#if canImport(UIKit)
import UIKit

typealias PlatformImage = UIImage

extension UIImage {
    /// Vision 에 넘길 방향
    var cgOrientation: CGImagePropertyOrientation {
        switch imageOrientation {
        case .up: return .up
        case .down: return .down
        case .left: return .left
        case .right: return .right
        case .upMirrored: return .upMirrored
        case .downMirrored: return .downMirrored
        case .leftMirrored: return .leftMirrored
        case .rightMirrored: return .rightMirrored
        @unknown default: return .up
        }
    }
}

extension Image {
    init(platformImage: PlatformImage) { self.init(uiImage: platformImage) }
}

extension ImageRenderer {
    @MainActor var platformImage: PlatformImage? { uiImage }
}

#else
import AppKit

typealias PlatformImage = NSImage

extension NSImage {
    convenience init(cgImage: CGImage) {
        self.init(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
    }

    var cgImage: CGImage? { cgImage(forProposedRect: nil, context: nil, hints: nil) }

    /// 맥에서 연 그림은 이미 바로 선 방향이다
    var cgOrientation: CGImagePropertyOrientation { .up }

    func jpegData(compressionQuality: CGFloat) -> Data? {
        bitmap?.representation(using: .jpeg, properties: [.compressionFactor: compressionQuality])
    }

    func pngData() -> Data? { bitmap?.representation(using: .png, properties: [:]) }

    private var bitmap: NSBitmapImageRep? { cgImage.map(NSBitmapImageRep.init(cgImage:)) }
}

extension Image {
    init(platformImage: PlatformImage) { self.init(nsImage: platformImage) }
}

extension ImageRenderer {
    @MainActor var platformImage: PlatformImage? { nsImage }
}
#endif

// MARK: - 화면 모양

extension View {
    /// 아이폰 · 아이패드에서 제목을 막대 가운데 작게. 맥은 창 제목이라 그대로다.
    func inlineNavigationTitle() -> some View {
        #if os(iOS)
        navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }

    /// 쪽 번호 칸: 아이폰 · 아이패드는 숫자 자판
    func numberPadKeyboard() -> some View {
        #if os(iOS)
        keyboardType(.numberPad)
        #else
        self
        #endif
    }

    /// 묶음으로 나뉜 목록 (맥은 그에 맞는 inset 목록)
    func groupedListStyle() -> some View {
        #if os(iOS)
        listStyle(.insetGrouped)
        #else
        listStyle(.inset)
        #endif
    }
}

extension ToolbarItemPlacement {
    /// 막대 오른쪽 위 (맥: 창 막대의 주 행동 자리)
    static var barTrailing: ToolbarItemPlacement {
        #if os(iOS)
        .topBarTrailing
        #else
        .primaryAction
        #endif
    }

    /// 막대 왼쪽 위 (맥: 창 막대 앞쪽)
    static var barLeading: ToolbarItemPlacement {
        #if os(iOS)
        .topBarLeading
        #else
        .navigation
        #endif
    }

    /// 화면 아래 막대 (맥: 창 막대에 함께)
    static var barBottom: ToolbarItemPlacement {
        #if os(iOS)
        .bottomBar
        #else
        .automatic
        #endif
    }
}

extension Color {
    /// 카드 · 입력 칸 바탕
    static var secondaryBackground: Color {
        #if os(iOS)
        Color(uiColor: .secondarySystemBackground)
        #else
        Color.primary.opacity(0.06)
        #endif
    }

    /// 카드 안의 한 칸 더 옅은 바탕
    static var tertiaryBackground: Color {
        #if os(iOS)
        Color(uiColor: .tertiarySystemBackground)
        #else
        Color.primary.opacity(0.03)
        #endif
    }
}

enum VoiceOver {
    static var isRunning: Bool {
        #if os(iOS)
        UIAccessibility.isVoiceOverRunning
        #else
        NSWorkspace.shared.isVoiceOverEnabled
        #endif
    }
}
