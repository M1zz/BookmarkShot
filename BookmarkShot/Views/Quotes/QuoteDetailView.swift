//
//  QuoteDetailView.swift
//  밑줄
//
//  스크랩 상세: 문장 수정, 페이지, 메모, 즐겨찾기, 원본 사진 확인, 공유.
//

import SwiftUI
import SwiftData
import LeeoKit

struct QuoteDetailView: View {
    @Bindable var quote: Quote
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    @State private var showOriginalImage = false
    @State private var shareImage: PlatformImage?
    /// 즐겨찾기를 켠 횟수 — 켤 때마다 하트가 터진다
    @State private var favoriteBursts = 0

    private var pageBinding: Binding<String> {
        Binding(
            get: { quote.pageNumber.map { $0.formatted(.number.grouping(.never)) } ?? "" },
            set: { quote.pageNumber = $0.wholeNumber }
        )
    }

    var body: some View {
        Form {
            Section("문장") {
                TextEditor(text: $quote.text)
                    .frame(minHeight: 120)
            }

            Section("정보") {
                if let book = quote.book {
                    LabeledContent("책", value: book.title)
                }
                HStack {
                    Text("페이지")
                    Spacer()
                    TextField("없음", text: pageBinding)
                        .numberPadKeyboard()
                        .multilineTextAlignment(.trailing)
                        .frame(width: 80)
                }
                Toggle(isOn: $quote.isFavorite) {
                    Label("즐겨찾기", systemImage: "heart")
                }
            }

            Section("모음") {
                TagEditor(quote: quote)
            }

            Section("메모") {
                TextEditor(text: $quote.note)
                    .frame(minHeight: 80)
                    .overlay(alignment: .topLeading) {
                        if quote.note.isEmpty {
                            Text("이 문장이 좋았던 이유를 남겨보세요")
                                .font(.footnote)
                                .foregroundStyle(.tertiary)
                                .padding(.top, 8)
                                .allowsHitTesting(false)
                        }
                    }
            }

            if quote.pageImageData != nil {
                Section("원본 사진") {
                    Button {
                        showOriginalImage = true
                    } label: {
                        ThumbnailImage(data: quote.pageImageData, id: quote.persistentModelID, maxPixel: 1_200) {
                            Color.secondary.opacity(0.15)
                        }
                            .frame(height: 120)
                            .frame(maxWidth: .infinity)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                }
            }

            Section {
                SpeakButton(text: quote.text)
                if let shareImage {
                    ShareLink(item: Image(platformImage: shareImage),
                              preview: SharePreview("문장 카드", image: Image(platformImage: shareImage))) {
                        Label("이미지로 공유", systemImage: "photo.badge.arrow.down")
                    }
                }
                ShareLink(item: shareText) {
                    Label("텍스트로 공유", systemImage: "square.and.arrow.up")
                }
                Button {
                    continueInThinkFlow()
                } label: {
                    Label("이어생각에서 이어 생각하기", systemImage: "arrow.up.forward.app")
                }
                Button(role: .destructive) {
                    modelContext.delete(quote)
                    try? modelContext.save()
                    dismiss()
                } label: {
                    Label("스크랩 삭제", systemImage: "trash")
                }
            }
        }
        // 카메라 기법 — 피사계 심도: 원본 사진이 뜬 동안 스크랩 화면이 뒤로 물러난다
        .leeoDepth(showOriginalImage)
        .navigationTitle("스크랩")
        .inlineNavigationTitle()
        .sheet(isPresented: $showOriginalImage) {
            if let data = quote.pageImageData, let image = PlatformImage(data: data) {
                NavigationStack {
                    ScrollView([.horizontal, .vertical]) {
                        Image(platformImage: image)
                            .resizable()
                            .scaledToFit()
                    }
                    .navigationTitle("원본 사진")
                    .inlineNavigationTitle()
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button { showOriginalImage = false } label: { Label("닫기", systemImage: "xmark") }
                        }
                    }
                }
            }
        }
        .task(id: "\(quote.text)|\(quote.pageNumber ?? -1)") {
            // 고치는 중에는 글자마다 카드를 다시 그리지 않는다(3배 크기 ImageRenderer, 메인 스레드).
            // 첫 카드는 바로, 그 뒤로는 손을 멈춘 뒤에 한 번.
            if shareImage != nil {
                try? await Task.sleep(for: .milliseconds(600))
                guard !Task.isCancelled else { return }
            }
            shareImage = QuoteShareRenderer.image(
                text: quote.text,
                bookTitle: quote.book?.title ?? "",
                author: quote.book?.author ?? "",
                pageLabel: quote.pageLabel
            )
        }
        .onChange(of: quote.isFavorite) { _, isOn in
            try? modelContext.save()
            if isOn { favoriteBursts += 1 }
        }
        .leeoBurst(trigger: favoriteBursts)
        .onChange(of: quote.tags) { try? modelContext.save() }
        .onDisappear {
            try? modelContext.save()
        }
    }

    /// 이 문장을 이어생각의 새 생각 출발 문장으로 넘긴다 (thinkflow://handoff/thought?text=…).
    /// 이어생각은 채워진 새 글 화면만 열고 저장은 사용자가 한다. 앱이 없으면 App Store 를 연다.
    private func continueInThinkFlow() {
        var link = URLComponents()
        link.scheme = "thinkflow"
        link.host = "handoff"
        link.path = "/thought"
        link.queryItems = [URLQueryItem(name: "text", value: String(quote.citation.prefix(300)))]
        guard let url = link.url else { return }
        openURL(url) { accepted in
            if !accepted, let store = URL(string: "https://apps.apple.com/app/id6779270691") {
                openURL(store)
            }
        }
    }

    private var shareText: String {
        var parts = ["“\(quote.text)”"]
        if let book = quote.book {
            var source = "— \(book.title)"
            if !book.author.isEmpty { source += ", \(book.author)" }
            if let pageLabel = quote.pageLabel { source += " (\(pageLabel))" }
            parts.append(source)
        }
        return parts.joined(separator: "\n")
    }
}
