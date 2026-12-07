//
//  OnboardingView.swift
//  밑줄
//
//  처음 연 사람이 한 번 해 본다 — 긋기 · 남기기 · 내 책으로 시작.
//  1. 예시 페이지 위를 손가락으로 그어 밑줄을 친다. 앱이 찍은 페이지에 쓰는 그 화면(HighlightSelectionView) 그대로다.
//  2. 그은 문장이 문장 카드로 남는 모습을 본다. 예시는 저장하지 않는다 — 서재는 빈 채로 시작한다.
//  3. 첫 책을 찍으러 간다. 카메라를 왜 쓰는지 여기서 말하고, 단추를 누르면 그때 묻는다.
//  책도 문장도 없는 새 설치에만 뜬다 (→ ContentView). 맥은 카메라 대신 그림 파일을 끌어다 놓는 앱이라 띄우지 않는다.
//

#if os(iOS)
import SwiftUI
import AVFoundation

struct OnboardingView: View {
    enum Outcome { case skipped, later, addBook }

    var onFinish: (Outcome) -> Void

    @State private var page = 0
    @State private var underlined = ""
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let pageCount = 3
    private var canGoOn: Bool { page != 0 || !underlined.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                if page < pageCount - 1 {
                    Button("건너뛰기") { onFinish(.skipped) }
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, Theme.screenPadding)
                        .padding(.vertical, 12)
                }
            }
            .frame(minHeight: 44)

            Group {
                switch page {
                case 0: UnderlineStep(underlined: $underlined)
                case 1: SavedStep(text: underlined)
                default: StartStep()
                }
            }
            .id(page)
            .transition(reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                                              removal: .move(edge: .leading).combined(with: .opacity)))
            .frame(maxWidth: 560, maxHeight: .infinity)

            footer
        }
        .frame(maxWidth: .infinity)
        .background(Color(.systemBackground))
    }

    private var footer: some View {
        VStack(spacing: 14) {
            HStack(spacing: 8) {
                ForEach(0..<pageCount, id: \.self) { index in
                    Capsule()
                        .fill(index == page ? Color.accentColor : Color.secondary.opacity(0.3))
                        .frame(width: index == page ? 22 : 8, height: 8)
                }
            }
            .animation(reduceMotion ? nil : .spring(duration: 0.4), value: page)
            .accessibilityHidden(true)

            if page == pageCount - 1 {
                Button {
                    Task {
                        // 카메라는 지금 묻는다 — 바로 위에 왜 쓰는지 적어 두었다
                        if AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined {
                            _ = await AVCaptureDevice.requestAccess(for: .video)
                        }
                        onFinish(.addBook)
                    }
                } label: {
                    Label("첫 책 추가하기", systemImage: "camera.fill")
                }
                .buttonStyle(.brandPrimary)

                Button("나중에") { onFinish(.later) }
                    .font(.subheadline.weight(.semibold))
                    .padding(.vertical, 4)
            } else {
                Button("다음") {
                    withAnimation(reduceMotion ? nil : .spring(duration: 0.5)) { page += 1 }
                }
                .buttonStyle(.brandPrimary)
                .disabled(!canGoOn)
            }
        }
        .frame(maxWidth: 560)
        .padding(.horizontal, Theme.screenPadding)
        .padding(.bottom, 20)
    }
}

// MARK: - 한 장의 머리 — 큰 제목과 한 줄

private struct StepHeader: View {
    let title: LocalizedStringKey
    var detail: LocalizedStringKey?

    var body: some View {
        VStack(spacing: 8) {
            Text(title)
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
            if let detail {
                Text(detail)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, Theme.screenPadding)
    }
}

// MARK: - 1. 긋기

private struct UnderlineStep: View {
    @Binding var underlined: String
    /// 예시 페이지는 처음 한 번만 그린다 (긋는 동안 화면이 다시 그려져도 그대로)
    @State private var sample: (image: PlatformImage, ocr: OCRResult)?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // 큰 글씨에서는 머리가 길어진다 — 전체를 밀어 올려 보고, 페이지는 손가락으로 긋기 좋은 높이로 둔다
        if dynamicTypeSize.isAccessibilitySize {
            ScrollView { content.frame(minHeight: 640) }
        } else {
            content
        }
    }

    private var content: some View {
        VStack(spacing: 16) {
            StepHeader(title: "마음에 닿은 문장에 밑줄을 그어 보세요",
                       detail: "문장 위를 손가락으로 스윽 · 두 손가락으로 확대해 밑줄")
            Group {
                if let sample {
                    HighlightSelectionView(image: sample.image, ocr: sample.ocr) { underlined = $0 }
                } else {
                    Color.clear
                }
            }
            .frame(maxHeight: .infinity)
            .padding(.horizontal, 8)
        }
        .onAppear {
            guard sample == nil else { return }
            sample = SamplePage.make(text: String(
                localized: "책을 읽다 마음에 닿는 문장을 만나면 잠시 멈추게 된다. 그 문장은 오래 남아 다른 날의 나를 붙잡아 준다. 한 번 읽고 지나가기에는 아까운 문장이 있다. 그래서 우리는 밑줄을 긋는다.",
                comment: "Onboarding: text printed on the sample book page the user underlines. An original, warm 4-sentence paragraph about reading and underlining, natural in this language."))
        }
        .padding(.top, 4)
        .padding(.bottom, 12)
    }
}

// MARK: - 2. 남기기

private struct SavedStep: View {
    let text: String
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                StepHeader(title: "그은 문장은 카드로 남아요",
                           detail: "책마다 모이고, 오늘의 문장으로 다시 만나요.")

                VStack(alignment: .leading, spacing: 14) {
                    Image(systemName: "quote.opening")
                        .font(.title2)
                        .foregroundStyle(.tint)
                        .accessibilityHidden(true)
                    Text(text)
                        .font(.system(.title3, design: .serif))
                        .lineSpacing(4)
                        .naturalDirection(of: text)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    HStack {
                        Spacer()
                        Text(verbatim: String(localized: "p.\(SamplePage.pageNumber)",
                                              comment: "Page number label under a quote, e.g. p.12"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(22)
                .background(
                    RoundedRectangle(cornerRadius: Theme.cornerLarge, style: .continuous)
                        .fill(Color.secondaryBackground)
                )
                .accessibilityElement(children: .combine)
                .padding(.horizontal, Theme.screenPadding)
                .scaleEffect(shown || reduceMotion ? 1 : 0.92)
                .opacity(shown ? 1 : 0)
            }
            .padding(.vertical, 12)
        }
        .sensoryFeedback(.success, trigger: shown)
        .onAppear {
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.5, bounce: 0.35).delay(0.15)) {
                shown = true
            }
        }
    }
}

// MARK: - 3. 내 책으로 시작

private struct StartStep: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                Image(systemName: "books.vertical.fill")
                    .font(.system(size: 64))
                    .foregroundStyle(.tint)
                    .padding(.top, 24)
                    .accessibilityHidden(true)
                StepHeader(title: "이제 내 책으로 시작해요",
                           detail: "표지를 찍어 책을 꽂고, 마음에 드는 페이지를 찍어 밑줄을 그어요. 찍을 때 카메라를 써요.")
            }
            .frame(maxWidth: .infinity)
        }
    }
}

// MARK: - 예시 페이지

/// 책 한 쪽을 그리고, 앱이 찍은 페이지에서 읽어 내는 것과 같은 모양(줄 · 단어 · 자리)을 함께 만든다.
/// 글자를 그린 자리를 그대로 알기 때문에 글자 읽기를 거치지 않는다 — 어느 언어든 바로 · 똑같이 나온다.
/// 띄어 쓰지 않는 글(중국어 · 일본어 · 태국어)은 찍은 페이지처럼 한 줄이 한 덩어리다.
private enum SamplePage {
    static let pageNumber = 42

    static func make(text: String) -> (image: PlatformImage, ocr: OCRResult) {
        let width: CGFloat = 600
        let margin: CGFloat = 56
        let top: CGFloat = 72
        let lineHeight: CGFloat = 54
        let ink = UIColor(red: 0.18, green: 0.16, blue: 0.14, alpha: 1)
        let serif = UIFont.systemFont(ofSize: 30).fontDescriptor.withDesign(.serif)
        let font = serif.map { UIFont(descriptor: $0, size: 30) } ?? .systemFont(ofSize: 30)
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: ink]
        func measure(_ string: String) -> CGFloat { (string as NSString).size(withAttributes: attributes).width }
        let maxWidth = width - margin * 2
        let space = measure(" ")

        // 낱말로 나누고, 한 줄보다 긴 덩어리(띄어 쓰지 않는 글)는 줄 너비로 자른다
        var pieces: [String] = []
        for token in text.split(separator: " ").map(String.init) {
            guard measure(token) > maxWidth else { pieces.append(token); continue }
            var chunk = ""
            for character in token {
                if !chunk.isEmpty, measure(chunk + String(character)) > maxWidth {
                    pieces.append(chunk)
                    chunk = ""
                }
                chunk.append(character)
            }
            if !chunk.isEmpty { pieces.append(chunk) }
        }

        var rows: [[String]] = [[]]
        var used: CGFloat = 0
        for piece in pieces {
            let pieceWidth = measure(piece)
            if !rows[rows.count - 1].isEmpty, used + space + pieceWidth > maxWidth {
                rows.append([])
                used = 0
            }
            used += (rows[rows.count - 1].isEmpty ? 0 : space) + pieceWidth
            rows[rows.count - 1].append(piece)
        }

        let height = max(width * 4 / 3, top + CGFloat(rows.count) * lineHeight + 110)
        let size = CGSize(width: width, height: height)
        let rtl = text.isRightToLeft

        // 낱말마다 그릴 자리 — 아랍어는 오른쪽부터
        var lines: [RecognizedLine] = []
        var placed: [(String, CGPoint)] = []
        for (index, row) in rows.enumerated() {
            let y = top + CGFloat(index) * lineHeight
            var x = rtl ? width - margin : margin
            var words: [RecognizedWord] = []
            for piece in row {
                let pieceWidth = measure(piece)
                let originX = rtl ? x - pieceWidth : x
                placed.append((piece, CGPoint(x: originX, y: y)))
                let box = CGRect(x: originX / size.width, y: y / size.height,
                                 width: pieceWidth / size.width, height: font.lineHeight / size.height)
                words.append(RecognizedWord(text: piece, box: box))
                x += rtl ? -(pieceWidth + space) : pieceWidth + space
            }
            let lineBox = words.dropFirst().reduce(words.first?.box ?? .zero) { $0.union($1.box) }
            lines.append(RecognizedLine(text: row.joined(separator: " "), box: lineBox, words: words))
        }

        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor(red: 0.98, green: 0.96, blue: 0.91, alpha: 1).setFill()
            context.fill(CGRect(origin: .zero, size: size))
            // 제본 쪽 그늘
            UIColor(white: 0, alpha: 0.05).setFill()
            context.fill(CGRect(x: rtl ? width - 14 : 0, y: 0, width: 14, height: height))
            for (piece, origin) in placed {
                (piece as NSString).draw(at: origin, withAttributes: attributes)
            }
            let number = pageNumber.formatted() as NSString
            let numberAttributes: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 20), .foregroundColor: ink.withAlphaComponent(0.55)]
            let numberSize = number.size(withAttributes: numberAttributes)
            number.draw(at: CGPoint(x: (width - numberSize.width) / 2, y: height - 64), withAttributes: numberAttributes)
        }
        return (image, OCRResult(lines: lines))
    }
}

#Preview {
    OnboardingView { _ in }
}
#endif
