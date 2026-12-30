//
//  NotebookViews.swift
//  밑줄
//
//  새 짜임. 설정 ▸ 앞으로 만들 기능 ▸ 새 디자인(`design.new`)을 켰을 때만 보인다.
//  끈 화면(LibraryView · AllQuotesView · DailyReviewView · BookDetailView)은 그대로 남아 있다.
//  모두에게 낼 때 로드맵 항목을 `.shipped` 로 옮기고 그 네 화면을 지운다.
//
//  본뜬 것: 책장(서재) · 필사 노트(문장).
//  - 서재는 표지 격자다(사용자 결정, 2026-12-08). 그림자 · 장식 아이콘 · "N권을 모았어요" 는 없다.
//  - 문장은 필사 노트다. 문장 글자가 가장 크고(명조), 그 아래 어느 책 몇 쪽인지만 작게 선다.
//  - 오늘의 문장은 탭이 아니라 노트 첫 줄이다. 넓은 아이패드 · 펼친 듀오에서는 오른쪽 판에 서 있다.
//  - 색: 연필색(AccentColor)은 누를 수 있는 것, 형광펜(.marker)은 오늘의 문장 하나에만 쓴다.
//

import SwiftUI
import SwiftData
import LeeoKit

// MARK: - 줄

extension Font {
    /// 문장 글자: 명조. 크기는 글자 크기 설정을 따른다.
    static func sentence(_ style: Font.TextStyle = .body) -> Font { .system(style, design: .serif) }
}

/// 필사 노트 한 줄: 문장, 그 아래 어느 책 몇 쪽.
struct NoteQuoteRow: View {
    let quote: Quote
    var showBookTitle = true

    private var source: String {
        [showBookTitle ? quote.book?.title : nil, quote.pageLabel]
            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(quote.text)
                .font(.sentence())
                .lineSpacing(5)
                .lineLimit(5)
                .naturalDirection(of: quote.text)
            if !source.isEmpty || quote.isFavorite {
                HStack(spacing: 6) {
                    Text(source)
                        .naturalDirection(of: source)
                    if quote.isFavorite {
                        Image(systemName: "heart.fill")
                            .imageScale(.small)
                            .accessibilityLabel("즐겨찾기")
                    }
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        // 줄을 끌어 글쓰기 앱 · 노트에 놓으면 "문장 — 책 이름" 글로 들어간다
        .draggable(quote.citation)
        .accessibilityElement(children: .combine)
    }
}

/// 서재의 책 한 권: 표지, 이름, 문장 수. 그림자와 장식 아이콘은 없다.
private struct NoteCoverCell: View {
    let book: Book
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ThumbnailImage(data: book.coverImageData, id: book.persistentModelID, maxPixel: 154 * 3) {
                ZStack {
                    Color.accentColor
                    Text(book.title.prefix(12))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.onPencil)
                        .multilineTextAlignment(.center)
                        .padding(6)
                }
            }
            .frame(width: 110, height: 154)
            .clipShape(RoundedRectangle(cornerRadius: 6))

            Text(book.title)
                .font(.caption.weight(.medium))
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : 1)
                .naturalDirection(of: book.title)
            Text(book.quoteCount, format: .number)
                .leeoRolling(book.quoteCount)
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .frame(width: 110, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(book.title + ", " + String(localized: "스크랩 \(book.quoteCount)개"))
    }
}

// MARK: - 서재 (표지)

struct NoteLibraryView: View {
    @Query(sort: \Book.createdAt, order: .reverse) private var books: [Book]
    @State private var showAddBook = false
    /// 카메라 기법 — 다가가기: 누른 표지가 그대로 책 화면이 된다
    @Namespace private var camera
    @Environment(\.picksIntoPane) private var picksIntoPane
    @Environment(FoldPick.self) private var foldPick: FoldPick?

    var body: some View {
        NavigationStack {
            Group {
                if books.isEmpty {
                    // 큰 글자에서 안내가 넘치면 스크롤해 단추까지 닿게 한다 (→ LibraryView 의 같은 자리)
                    GeometryReader { proxy in
                        ScrollView {
                            emptyState
                                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
                        }
                        .scrollBounceBehavior(.basedOnSize)
                    }
                } else {
                    // 서재는 표지로 고른다. 책장에 꽂힌 책을 찾듯 색과 그림으로 알아본다.
                    ScrollView {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 16)], spacing: 20) {
                            ForEach(books) { book in
                                if picksIntoPane, let foldPick {
                                    Button {
                                        foldPick.book = book
                                    } label: {
                                        NoteCoverCell(book: book)
                                    }
                                    .buttonStyle(.plain)
                                    .foldPicked(foldPick.book == book)
                                } else {
                                    NavigationLink(value: book) {
                                        NoteCoverCell(book: book)
                                    }
                                    .buttonStyle(.plain)
                                    .leeoPushInSource(id: book.persistentModelID, in: camera)
                                }
                            }
                        }
                        .padding()
                    }
                }
            }
            .navigationTitle("서재")
            .navigationDestination(for: Book.self) { book in
                NoteBookDetailView(book: book)
                    .leeoPushIn(id: book.persistentModelID, in: camera)
            }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showAddBook = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("책 추가")
                    .keyboardShortcut("n")
                }
                if !picksIntoPane { SettingsToolbarItem() }
            }
            .sheet(isPresented: $showAddBook) {
                AddBookView()
            }
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("아직 등록된 책이 없어요", systemImage: "books.vertical")
        } description: {
            Text("표지를 한 장 찍는 것으로 시작해 보세요.\n제목과 저자는 자동으로 읽어드려요.")
        } actions: {
            Button {
                showAddBook = true
            } label: {
                Label("첫 책 추가하기", systemImage: "camera.fill")
            }
            .buttonStyle(.borderedProminent)
            .foregroundStyle(Color.onPencil)
        }
    }
}

// MARK: - 책 한 권

struct NoteBookDetailView: View {
    @Bindable var book: Book
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var showScanPage = false
    @State private var showDeleteConfirm = false
    @State private var purchases = Purchases.shared

    var body: some View {
        List {
            HStack(alignment: .top, spacing: 14) {
                if book.coverImageData != nil {
                    ThumbnailImage(data: book.coverImageData, id: book.persistentModelID, maxPixel: 100 * 3) {
                        Color.secondary.opacity(0.15)
                    }
                    .frame(width: 56, height: 78)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(book.title)
                        .font(.sentence(.title3).weight(.semibold))
                        .naturalDirection(of: book.title)
                    if !book.author.isEmpty {
                        Text(book.author)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .naturalDirection(of: book.author)
                    }
                }
            }
            .padding(.vertical, 6)
            .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
            .accessibilityElement(children: .combine)

            // 이 앱의 주된 일. 목록의 한 줄로 두어 어느 기기에서도 글자와 함께 보인다.
            Button {
                showScanPage = true
            } label: {
                Label("구절 스크랩", systemImage: "camera.viewfinder")
            }
            .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }

            // 응원 부탁은 이미 Pro 를 가진 사람에게만, 드물게 (→ BookDetailView 의 같은 자리)
            LeeoTipAskSlot<BookmarkShotSpec>(tipJar: purchases.tipJar,
                                             reached: purchases.tier == .pro
                                                 ? BookmarkShotTipMoments.reached(quotes: totalQuoteCount) : [])

            ForEach(book.sortedQuotes) { quote in
                NavigationLink {
                    QuoteDetailView(quote: quote)
                } label: {
                    NoteQuoteRow(quote: quote, showBookTitle: false)
                }
            }
            .onDelete(perform: deleteQuotes)
        }
        .listStyle(.plain)
        // 카메라 기법 — 피사계 심도: 구절 스크랩이 뜬 동안 책 화면이 뒤로 물러난다
        .leeoDepth(showScanPage)
        .navigationTitle(book.title)
        .inlineNavigationTitle()
        .toolbar {
            ToolbarItem(placement: .destructiveAction) {
                Button(role: .destructive) {
                    showDeleteConfirm = true
                } label: {
                    Image(systemName: "trash")
                }
                .accessibilityLabel("삭제")
            }
        }
        .sheet(isPresented: $showScanPage) {
            ScanPageView(book: book)
        }
        .confirmationDialog("이 책과 스크랩을 모두 삭제할까요?",
                            isPresented: $showDeleteConfirm,
                            titleVisibility: .visible) {
            Button("삭제", role: .destructive) {
                modelContext.delete(book)
                try? modelContext.save()
                dismiss()
            }
        }
    }

    private var totalQuoteCount: Int {
        (try? modelContext.fetchCount(FetchDescriptor<Quote>())) ?? 0
    }

    private func deleteQuotes(at offsets: IndexSet) {
        let quotes = book.sortedQuotes
        for index in offsets {
            modelContext.delete(quotes[index])
        }
        try? modelContext.save()
    }
}

// MARK: - 문장 (필사 노트)

struct NoteQuotesView: View {
    /// 무엇만 볼까. 즐겨찾기와 모음을 한 메뉴에서 고른다.
    enum Filter: Hashable {
        case all, favorites, tag(String)
    }

    @Query(sort: \Quote.createdAt, order: .reverse) private var quotes: [Quote]
    @State private var searchText = ""
    @State private var filter = Filter.all
    /// 노트 첫 줄에 서는 오늘의 문장
    @State private var today: Quote?
    @State private var showsToday = ScreenshotMode.scene == .daily
    @Environment(\.picksIntoPane) private var picksIntoPane
    @Environment(FoldPick.self) private var foldPick: FoldPick?

    private var filteredQuotes: [Quote] {
        quotes.filter { quote in
            switch filter {
            case .all: break
            case .favorites: if !quote.isFavorite { return false }
            case .tag(let tag): if !quote.tags.contains(tag) { return false }
            }
            guard !searchText.isEmpty else { return true }
            let target = searchText.localizedLowercase
            return quote.text.localizedLowercase.contains(target)
                || quote.note.localizedLowercase.contains(target)
                || (quote.book?.title.localizedLowercase.contains(target) ?? false)
                || quote.tags.contains { $0.localizedLowercase.contains(target) }
        }
    }

    private var allTags: [String] { Array(Set(quotes.flatMap(\.tags))).sorted() }

    /// 오늘의 문장을 첫 줄에 세우는가. 찾거나 거르는 중에는 비킨다.
    /// 넓은 아이패드 · 펼친 듀오에서는 오른쪽 판에 이미 서 있다.
    private var todayOnTop: Quote? {
        guard !picksIntoPane, searchText.isEmpty, filter == .all else { return nil }
        return today
    }

    var body: some View {
        NavigationStack {
            Group {
                if quotes.isEmpty {
                    ContentUnavailableView {
                        Label("스크랩한 문장이 없어요", systemImage: "quote.opening")
                    } description: {
                        Text("서재에서 책을 고르고 페이지를 찍어보세요.")
                    }
                } else if filteredQuotes.isEmpty, !searchText.isEmpty {
                    ContentUnavailableView.search(text: searchText)
                } else {
                    List {
                        if let todayOnTop {
                            Button {
                                showsToday = true
                            } label: {
                                TodayLine(quote: todayOnTop)
                            }
                            .buttonStyle(.plain)
                        }
                        ForEach(filteredQuotes) { quote in
                            if picksIntoPane, let foldPick {
                                Button {
                                    foldPick.quote = quote
                                } label: {
                                    NoteQuoteRow(quote: quote)
                                }
                                .buttonStyle(.plain)
                                .listRowBackground(foldPick.quote == quote ? Color.accentColor.opacity(0.14) : nil)
                                .accessibilityAddTraits(foldPick.quote == quote ? .isSelected : [])
                            } else {
                                NavigationLink {
                                    QuoteDetailView(quote: quote)
                                } label: {
                                    NoteQuoteRow(quote: quote)
                                }
                            }
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("문장")
            .navigationDestination(isPresented: $showsToday) { NoteDailyView() }
            .onChange(of: allTags) {
                if case .tag(let tag) = filter, !allTags.contains(tag) { filter = .all }
            }
            .task(id: quotes.count) { today = ReviewPicker.picks(from: quotes).first }
            .searchable(text: $searchText, prompt: "문장, 메모, 책 제목 검색")
            .modifier(FindShortcutFocus())
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Picker("모음", selection: $filter) {
                            Text("모든 문장").tag(Filter.all)
                            Label("즐겨찾기", systemImage: "heart").tag(Filter.favorites)
                            ForEach(allTags, id: \.self) { Text(verbatim: "#\($0)").tag(Filter.tag($0)) }
                        }
                    } label: {
                        Label("모음", systemImage: filter == .all
                              ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill")
                    }
                }
                if !picksIntoPane { SettingsToolbarItem() }
            }
        }
    }
}

/// 노트 첫 줄: 오늘의 문장. 형광펜은 여기 한 곳에만 긋는다.
private struct TodayLine: View {
    let quote: Quote

    private var source: String {
        [quote.book?.title, quote.pageLabel].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("오늘의 문장")
                .font(.footnote.weight(.semibold))
                .padding(.horizontal, 4)
                .padding(.vertical, 1)
                .background(Color.marker.opacity(0.45))
            Text(quote.text)
                .font(.sentence(.title3))
                .lineSpacing(7)
                .lineLimit(8)
                .naturalDirection(of: quote.text)
            if !source.isEmpty {
                Text(source)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .naturalDirection(of: source)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - 오늘의 문장

/// 오늘의 문장 한 쪽. 문장 탭 첫 줄에서 밀어 넣거나(`NavigationStack` 안), 오른쪽 판에 선다(`TodayPane`).
struct NoteDailyView: View {
    /// 오른쪽 판에 서 있는가. 그때는 설정 톱니가 여기 하나뿐이다.
    var isPane = false

    @Query private var quotes: [Quote]
    @State private var index = 0
    @State private var round = 0
    @State private var tag: String?
    @State private var showsYear = false
    @State private var screenshotQuote: Quote?
    @State private var shareImage: PlatformImage?
    @State private var picks: [Quote] = []
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var todaysQuote: Quote? {
        if let screenshotQuote { return screenshotQuote }
        return picks.isEmpty ? nil : picks[index % picks.count]
    }

    private var allTags: [String] { Array(Set(quotes.flatMap(\.tags))).sorted() }

    var body: some View {
        Group {
            if let quote = todaysQuote {
                page(for: quote)
            } else {
                ContentUnavailableView {
                    Label("다시 만날 문장이 없어요", systemImage: "sparkles")
                } description: {
                    Text("문장을 스크랩하면 매일 한 문장씩\n여기서 다시 만날 수 있어요.")
                }
            }
        }
        .navigationTitle("오늘의 문장")
        .inlineNavigationTitle()
        .toolbar {
            if let quote = todaysQuote {
                ToolbarItem(placement: .barTrailing) { share(quote) }
                ToolbarItem(placement: .barTrailing) { more(quote) }
                ToolbarItemGroup(placement: .barBottom) {
                    SpeakButton(text: quote.note.isEmpty ? quote.text : quote.text + "\n\n" + quote.note)
                    Spacer()
                    Button(action: showNext) {
                        Label(String(localized: "다음 문장 \(index % max(picks.count, 1) + 1)/\(max(picks.count, 1))"),
                              systemImage: "arrow.forward")
                            .labelStyle(.titleAndIcon)
                    }
                }
            }
            if isPane { SettingsToolbarItem() }
        }
        .onChange(of: tag) { index = 0; round = 0 }
        .task(id: "\(round)|\(tag ?? "")|\(quotes.count)") {
            picks = ReviewPicker.picks(from: quotes, round: round, tag: tag)
            if index >= picks.count { index = 0 }
        }
        .sheet(isPresented: $showsYear) { YearInQuotesView() }
        .onAppear {
            // 스크린샷 데모(DEBUG): 정해 둔 문장이 오늘의 문장으로 나오게 한다.
            guard let target = ScreenshotMode.dailyQuoteText else { return }
            screenshotQuote = quotes.first { $0.text == target }
        }
    }

    private func page(for quote: Quote) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text(quote.text)
                    .font(.sentence(.title2))
                    .lineSpacing(9)
                    .naturalDirection(of: quote.text)
                    .textSelection(.enabled)

                VStack(alignment: .leading, spacing: 3) {
                    if let book = quote.book {
                        Text(book.title)
                            .font(.subheadline.weight(.semibold))
                            .naturalDirection(of: book.title)
                    }
                    let byline = [quote.book?.author, quote.pageLabel]
                        .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
                    if !byline.isEmpty {
                        Text(byline)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                if !quote.note.isEmpty {
                    Divider()
                    VStack(alignment: .leading, spacing: 6) {
                        Text("그때 남긴 메모")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        Text(quote.note)
                            .font(.body)
                            .naturalDirection(of: quote.note)
                    }
                }
            }
            // 넓은 판에서도 한 줄이 책 한 쪽 너비를 넘지 않게
            .frame(maxWidth: 560, alignment: .leading)
            .padding(.horizontal, 24)
            .padding(.vertical, 28)
            .frame(maxWidth: .infinity)
            // 카메라 기법 — 옆으로 돌리기: 다음 문장이 옆자리에서 들어온다 (묶음이 바뀌어도 늘 앞으로)
            .leeoPan(round * 1_000 + index)
        }
        .task(id: quote.persistentModelID) {
            shareImage = QuoteShareRenderer.image(
                text: quote.text,
                bookTitle: quote.book?.title ?? "",
                author: quote.book?.author ?? "",
                pageLabel: quote.pageLabel
            )
        }
    }

    @ViewBuilder
    private func share(_ quote: Quote) -> some View {
        if let shareImage {
            ShareLink(item: Image(platformImage: shareImage),
                      preview: SharePreview("문장 카드", image: Image(platformImage: shareImage))) {
                Label("이미지로 공유", systemImage: "square.and.arrow.up")
            }
        } else {
            ShareLink(item: quote.citation) {
                Label("공유", systemImage: "square.and.arrow.up")
            }
        }
    }

    /// 가끔 쓰는 것: 만나는 빈도 · 모음 안에서만 만나기 · 올해의 문장.
    private func more(_ quote: Quote) -> some View {
        Menu {
            Picker(selection: Binding(get: { quote.reviewBias }, set: { quote.setReviewBias($0) })) {
                Text("더 자주").tag(1)
                Text("보통").tag(0)
                Text("덜 자주").tag(-1)
            } label: {
                Label("만나는 빈도", systemImage: "dial.low")
            }
            .pickerStyle(.menu)
            if !allTags.isEmpty {
                Picker(selection: $tag) {
                    Text("모든 문장").tag(String?.none)
                    ForEach(allTags, id: \.self) { Text(verbatim: "#\($0)").tag(String?.some($0)) }
                } label: {
                    Label("모음", systemImage: "tag")
                }
                .pickerStyle(.menu)
            }
            Button { showsYear = true } label: {
                Label("올해의 문장", systemImage: "calendar")
            }
        } label: {
            Label("더 보기", systemImage: "ellipsis.circle")
        }
    }

    private func showNext() {
        screenshotQuote = nil
        withAnimation(reduceMotion ? nil : .default) {
            if index + 1 >= picks.count { index = 0; round += 1 } else { index += 1 }
        }
    }
}

// MARK: - 오른쪽 판 (넓은 아이패드 · 펼친 듀오)

/// 오른쪽 판의 책 한 권. 스위치에 따라 새 화면 · 지금 화면.
struct BookPane: View {
    let book: Book
    @AppStorage(LeeoPreview.key("design.new")) private var newDesign = false

    var body: some View {
        if newDesign { NoteBookDetailView(book: book) } else { BookDetailView(book: book) }
    }
}

/// 아무것도 고르지 않은 오른쪽 판: 오늘의 문장.
struct TodayPane: View {
    @AppStorage(LeeoPreview.key("design.new")) private var newDesign = false

    var body: some View {
        if newDesign {
            NavigationStack { NoteDailyView(isPane: true) }
        } else {
            DailyReviewView()
        }
    }
}
