//
//  AllQuotesView.swift
//  밑줄
//
//  모든 책의 스크랩을 한곳에서: 검색 + 즐겨찾기 필터.
//

import SwiftUI
import SwiftData
import LeeoKit

struct AllQuotesView: View {
    @Query(sort: \Quote.createdAt, order: .reverse) private var quotes: [Quote]
    @State private var searchText = ""
    @State private var favoritesOnly = false
    /// 이 모음만 보기
    @State private var tag: String?
    @Environment(\.picksIntoPane) private var picksIntoPane
    /// 펼친 듀오 · 넓은 아이패드에서는 스크랩을 밀어 넣지 않고 오른쪽 판에 세운다 (→ FoldPanes.swift)
    @Environment(FoldPick.self) private var foldPick: FoldPick?

    private var filteredQuotes: [Quote] {
        quotes.filter { quote in
            if favoritesOnly && !quote.isFavorite { return false }
            if let tag, !quote.tags.contains(tag) { return false }
            guard !searchText.isEmpty else { return true }
            let target = searchText.localizedLowercase
            return quote.text.localizedLowercase.contains(target)
                || quote.note.localizedLowercase.contains(target)
                || (quote.book?.title.localizedLowercase.contains(target) ?? false)
                || quote.tags.contains { $0.localizedLowercase.contains(target) }
        }
    }

    private var allTags: [String] { Array(Set(quotes.flatMap(\.tags))).sorted() }

    var body: some View {
        NavigationStack {
            Group {
                if quotes.isEmpty {
                    ContentUnavailableView {
                        Label("스크랩한 문장이 없어요", systemImage: "quote.opening")
                    } description: {
                        Text("서재에서 책을 고르고 페이지를 찍어보세요.")
                    }
                } else if filteredQuotes.isEmpty, tag == nil {
                    ContentUnavailableView.search(text: searchText)
                } else {
                    List {
                        if !allTags.isEmpty { tagFilter }
                        ForEach(filteredQuotes) { quote in
                            if picksIntoPane, let foldPick {
                                Button {
                                    foldPick.quote = quote
                                } label: {
                                    QuoteCardView(quote: quote)
                                }
                                .buttonStyle(.plain)
                                .listRowBackground(foldPick.quote == quote ? Color.accentColor.opacity(0.14) : nil)
                                .accessibilityAddTraits(foldPick.quote == quote ? .isSelected : [])
                            } else {
                                NavigationLink {
                                    QuoteDetailView(quote: quote)
                                } label: {
                                    QuoteCardView(quote: quote)
                                }
                            }
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("문장")
            .onChange(of: allTags) { if let tag, !allTags.contains(tag) { self.tag = nil } }
            .searchable(text: $searchText, prompt: "문장, 메모, 책 제목 검색")
            .modifier(FindShortcutFocus())
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        favoritesOnly.toggle()
                    } label: {
                        Image(systemName: favoritesOnly ? "heart.fill" : "heart")
                            .foregroundStyle(favoritesOnly ? .red : .accentColor)
                    }
                    .accessibilityLabel("즐겨찾기")
                    .accessibilityAddTraits(favoritesOnly ? .isSelected : [])
                }
                if !picksIntoPane { SettingsToolbarItem() }
            }
        }
    }

    /// 모음으로 거르기. 누른 모음을 다시 누르면 모두 보기.
    private var tagFilter: some View {
        TagChips(tags: allTags, selected: tag.map { [$0] } ?? []) { picked in
            tag = tag == picked ? nil : picked
        }
        .listRowSeparator(.hidden)
    }
}

/// ⌘F 를 누르면 검색 칸에 바로 쓴다 (→ BookmarkShotRouter.wantsFind).
/// 탭을 옮기며 이 화면이 막 뜬 때도 받도록, 값이 아니라 '바라는 중' 을 보고 받은 뒤 끈다.
private struct FindShortcutFocus: ViewModifier {
    @Bindable private var router = BookmarkShotRouter.shared
    @FocusState private var focused: Bool

    func body(content: Content) -> some View {
        searchFocusable(content)
            .task(id: router.wantsFind) {
                guard router.wantsFind else { return }
                try? await Task.sleep(for: .milliseconds(150))
                focused = true
                router.wantsFind = false
            }
    }

    /// 검색 칸에 초점을 주는 길은 iOS 18 · macOS 15 부터다. 그 전에는 문장 탭으로 옮기기만 한다.
    @ViewBuilder
    private func searchFocusable(_ content: Content) -> some View {
        if #available(iOS 18, macOS 15, *) {
            content.searchFocused($focused)
        } else {
            content
        }
    }
}
