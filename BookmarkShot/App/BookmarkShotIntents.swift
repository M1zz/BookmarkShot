//
//  BookmarkShotIntents.swift
//  BookmarkShot
//
//  책과 밑줄 친 문장을 Siri · Spotlight · 단축어가 알아보게 한다.
//
//  - Spotlight: 문장마다 본문 · 책 제목 · 저자를 싣는다(iOS 18+). 누르면 그 문장이 열린다.
//  - "밑줄에서 ○○ 스캔해줘": 그 책의 페이지 스캔 화면을 바로 연다.
//  - "밑줄 오늘의 문장": Siri 가 문장 하나를 읽어 준다.
//  - "밑줄에서 문장 찾아줘": 단어로 찾은 문장들을 보여 준다.
//  - "밑줄에서 ○○ 문장 보여줘": 그 책에 밑줄 친 문장들을 돌려준다.
//
//  문장 · 책은 글(Transferable)로도 넘어가서, 단축어에서 메모 · 메시지 같은 다른 앱으로 그대로 이어진다.
//  Apple Intelligence 의 books 스키마는 전자책을 '읽는' 앱(책 열기 · 쪽 넘기기 · 글자 크기)용이라
//  종이책 문장을 모으는 이 앱에는 맞지 않아 쓰지 않는다.
//
//  SwiftData 모델은 고유 문자열 id 가 없어 PersistentIdentifier 를 문자열로 바꿔 쓴다.
//

import AppIntents
import CoreSpotlight
import CoreTransferable
import Foundation
import SwiftData

// MARK: - 앱 화면으로 넘기는 요청

@MainActor @Observable
final class BookmarkShotRouter {
    static let shared = BookmarkShotRouter()
    /// 열어 달라는 문장 · 스캔할 책. ContentView 가 시트로 열고 비운다.
    var quoteID: PersistentIdentifier?
    var scanBookID: PersistentIdentifier?
    /// 설정(지원) 시트. 탭마다 툴바의 톱니가 켠다.
    var showsSupport = false
    /// ⌘F: 문장 탭으로 가서 검색 칸에 바로 쓴다. 문장 탭이 받아 끈다.
    var wantsFind = false
}

extension PersistentIdentifier {
    var intentID: String {
        (try? JSONEncoder().encode(self))?.base64EncodedString() ?? ""
    }

    init?(intentID: String) {
        guard let data = Data(base64Encoded: intentID),
              let id = try? JSONDecoder().decode(PersistentIdentifier.self, from: data) else { return nil }
        self = id
    }
}

// MARK: - 문장

struct QuoteEntity: AppEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(
        name: LocalizedStringResource("밑줄 문장", comment: "Siri/Spotlight: one underlined sentence from a book")
    )
    static let defaultQuery = QuoteQuery()

    let id: String
    @Property(title: LocalizedStringResource("문장", comment: "Shortcuts: the sentence text of an underlined quote"))
    var text: String
    @Property(title: LocalizedStringResource("책 제목", comment: "Shortcuts: title of the book a quote comes from"))
    var bookTitle: String
    @Property(title: LocalizedStringResource("저자", comment: "Shortcuts: author of the book"))
    var author: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(String(text.prefix(80)))", subtitle: "\(bookTitle)")
    }

    /// 다른 앱으로 넘길 때의 글: "문장 — 책 이름" (Quote.citation 과 같은 꼴)
    var citation: String { bookTitle.isEmpty ? text : "\(text) — \(bookTitle)" }

    init(_ quote: Quote) {
        id = quote.persistentModelID.intentID
        text = quote.text
        bookTitle = quote.book?.title ?? ""
        author = quote.book?.author ?? ""
    }
}

extension QuoteEntity: Transferable {
    static var transferRepresentation: some TransferRepresentation {
        ProxyRepresentation(exporting: \.citation)
    }
}

@available(iOS 18.0, *)
extension QuoteEntity: IndexedEntity {
    var attributeSet: CSSearchableItemAttributeSet {
        let set = defaultAttributeSet
        set.textContent = text
        set.keywords = [bookTitle, author].filter { !$0.isEmpty }
        return set
    }
}

struct QuoteQuery: EntityStringQuery {
    @Dependency private var container: ModelContainer

    func entities(for identifiers: [String]) async throws -> [QuoteEntity] {
        let context = ModelContext(container)
        return identifiers.compactMap { raw in
            guard let id = PersistentIdentifier(intentID: raw),
                  let quote = context.model(for: id) as? Quote else { return nil }
            return QuoteEntity(quote)
        }
    }

    func entities(matching string: String) async throws -> [QuoteEntity] {
        BookmarkShotLibrary.search(string, in: container)
    }

    func suggestedEntities() async throws -> [QuoteEntity] {
        Array(BookmarkShotLibrary.quotes(in: container).prefix(20)).map(QuoteEntity.init)
    }
}

// MARK: - 책

struct BookEntity: AppEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(
        name: LocalizedStringResource("책", comment: "Siri: a book in the library")
    )
    static let defaultQuery = BookQuery()

    let id: String
    @Property(title: LocalizedStringResource("책 제목", comment: "Shortcuts: title of the book a quote comes from"))
    var title: String
    @Property(title: LocalizedStringResource("저자", comment: "Shortcuts: author of the book"))
    var author: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(title)", subtitle: "\(author)")
    }

    init(_ book: Book) {
        id = book.persistentModelID.intentID
        title = book.title
        author = book.author
    }
}

extension BookEntity: Transferable {
    static var transferRepresentation: some TransferRepresentation {
        ProxyRepresentation(exporting: { $0.author.isEmpty ? $0.title : "\($0.title) — \($0.author)" })
    }
}

@available(iOS 18.0, *)
extension BookEntity: IndexedEntity {
    var attributeSet: CSSearchableItemAttributeSet {
        let set = defaultAttributeSet
        set.keywords = [author].filter { !$0.isEmpty }
        return set
    }
}

struct BookQuery: EntityStringQuery {
    @Dependency private var container: ModelContainer

    private func books() -> [Book] {
        let descriptor = FetchDescriptor<Book>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        return (try? ModelContext(container).fetch(descriptor)) ?? []
    }

    func entities(for identifiers: [String]) async throws -> [BookEntity] {
        let wanted = Set(identifiers)
        return books().map(BookEntity.init).filter { wanted.contains($0.id) }
    }

    func entities(matching string: String) async throws -> [BookEntity] {
        books().filter { $0.title.localizedCaseInsensitiveContains(string) || $0.author.localizedCaseInsensitiveContains(string) }
            .map(BookEntity.init)
    }

    func suggestedEntities() async throws -> [BookEntity] {
        books().map(BookEntity.init)
    }
}

// MARK: - 인텐트

/// 그 책의 페이지 스캔 화면을 바로 연다.
struct ScanPageIntent: AppIntent {
    static let title = LocalizedStringResource("밑줄 스캔", comment: "Siri: open the page scanner for a book")
    static let description = IntentDescription(
        LocalizedStringResource("책 페이지를 찍어 밑줄 칠 문장을 고릅니다.", comment: "Siri: scan page description")
    )
    static let openAppWhenRun = true

    @Parameter(title: LocalizedStringResource("책", comment: "Siri: book parameter"),
               description: LocalizedStringResource("페이지를 찍을 책", comment: "Siri: book parameter description"),
               requestValueDialog: IntentDialog(LocalizedStringResource("어느 책을 스캔할까요?", comment: "Siri: ask which book")))
    var book: BookEntity

    @MainActor
    func perform() async throws -> some IntentResult {
        BookmarkShotRouter.shared.scanBookID = PersistentIdentifier(intentID: book.id)
        return .result()
    }
}

/// 밑줄 친 문장 하나를 Siri 가 읽어 준다. 즐겨찾기한 문장에서 먼저 고른다.
struct TodayQuoteIntent: AppIntent {
    static let title = LocalizedStringResource("오늘의 문장", comment: "Siri: read one saved sentence")
    static let description = IntentDescription(
        LocalizedStringResource("밑줄 친 문장 하나를 골라 읽어 줍니다.", comment: "Siri: today's sentence description")
    )

    @Dependency private var container: ModelContainer

    func perform() async throws -> some IntentResult & ReturnsValue<QuoteEntity?> & ProvidesDialog {
        let all = BookmarkShotLibrary.quotes(in: container)
        let favorites = all.filter(\.isFavorite)
        guard let quote = (favorites.isEmpty ? all : favorites).randomElement() else {
            return .result(value: nil, dialog: IntentDialog(LocalizedStringResource("아직 밑줄 친 문장이 없어요.", comment: "Siri: no sentences yet")))
        }
        let source = quote.book?.title ?? ""
        let dialog = source.isEmpty
            ? IntentDialog(stringLiteral: quote.text)
            : IntentDialog(LocalizedStringResource("\(quote.text) (\(source))", comment: "Siri: a sentence followed by its book title in parentheses"))
        return .result(value: QuoteEntity(quote), dialog: dialog)
    }
}

/// 단어로 문장을 찾는다.
struct FindQuotesIntent: AppIntent {
    static let title = LocalizedStringResource("문장 찾기", comment: "Siri: find saved sentences by a word")
    static let description = IntentDescription(
        LocalizedStringResource("밑줄 친 문장과 책 제목에서 단어를 찾습니다.", comment: "Siri: find sentences description")
    )

    @Parameter(title: LocalizedStringResource("찾을 말", comment: "Siri: search word parameter"),
               description: LocalizedStringResource("밑줄 친 문장이나 책 제목에서 찾을 단어", comment: "Siri: search word parameter description"),
               requestValueDialog: IntentDialog(LocalizedStringResource("어떤 말을 찾을까요?", comment: "Siri: ask what to search")))
    var query: String

    @Dependency private var container: ModelContainer

    func perform() async throws -> some IntentResult & ReturnsValue<[QuoteEntity]> & ProvidesDialog {
        let found = BookmarkShotLibrary.search(query, in: container)
        let dialog = found.isEmpty
            ? IntentDialog(LocalizedStringResource("‘\(query)’이 들어간 문장이 없어요.", comment: "Siri: nothing found. Argument is the search word"))
            : IntentDialog(LocalizedStringResource("‘\(query)’이 들어간 문장 \(found.count)개를 찾았어요.", comment: "Siri: found. Arguments: search word, count"))
        return .result(value: found, dialog: dialog)
    }
}

/// 그 책에 밑줄 친 문장들을 돌려준다. 단축어에서 메모 · 메시지로 이어 쓰기 좋다.
struct BookQuotesIntent: AppIntent {
    static let title = LocalizedStringResource("책의 문장", comment: "Siri: list the sentences underlined in one book")
    static let description = IntentDescription(
        LocalizedStringResource("고른 책에서 밑줄 친 문장들을 알려 줍니다.", comment: "Siri: book quotes description")
    )

    @Parameter(title: LocalizedStringResource("책", comment: "Siri: book parameter"),
               description: LocalizedStringResource("문장을 볼 책", comment: "Siri: book parameter description for listing quotes"),
               requestValueDialog: IntentDialog(LocalizedStringResource("어느 책의 문장을 볼까요?", comment: "Siri: ask which book to list quotes from")))
    var book: BookEntity

    static var parameterSummary: some ParameterSummary {
        Summary("\(\.$book)의 문장")
    }

    @Dependency private var container: ModelContainer

    func perform() async throws -> some IntentResult & ReturnsValue<[QuoteEntity]> & ProvidesDialog {
        let quotes = BookmarkShotLibrary.quotes(of: book.id, in: container)
        let dialog = quotes.isEmpty
            ? IntentDialog(LocalizedStringResource("‘\(book.title)’에는 아직 밑줄 친 문장이 없어요.", comment: "Siri: the book has no quotes. Argument is the book title"))
            : IntentDialog(LocalizedStringResource("‘\(book.title)’에서 밑줄 친 문장 \(quotes.count)개예요.", comment: "Siri: quotes in a book. Arguments: book title, count"))
        return .result(value: quotes, dialog: dialog)
    }
}

/// 문장을 연다. Spotlight · Siri 결과를 누르면 여기로 온다.
struct OpenQuoteIntent: OpenIntent {
    static let title = LocalizedStringResource("문장 열기", comment: "Siri/Spotlight: open a saved sentence")
    static let description = IntentDescription(
        LocalizedStringResource("밑줄 친 문장을 앱에서 엽니다.", comment: "Siri: open sentence description")
    )

    @Parameter(title: LocalizedStringResource("밑줄 문장", comment: "Siri: sentence parameter"),
               description: LocalizedStringResource("열어 볼 밑줄 문장", comment: "Siri: sentence parameter description"))
    var target: QuoteEntity

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        BookmarkShotRouter.shared.quoteID = PersistentIdentifier(intentID: target.id)
        return .result()
    }
}

// MARK: - Siri 문구

struct BookmarkShotShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: ScanPageIntent(),
            phrases: [
                "Scan a book page with \(.applicationName)",
                "Scan \(\.$book) with \(.applicationName)",
                "Scan a page with \(.applicationName)",
                "Underline a page with \(.applicationName)"
            ],
            shortTitle: "Scan a Page",
            systemImageName: "doc.viewfinder"
        )
        AppShortcut(
            intent: TodayQuoteIntent(),
            phrases: [
                "What’s today’s quote in \(.applicationName)",
                "Read me a quote from \(.applicationName)",
                "\(.applicationName) quote of the day"
            ],
            shortTitle: "Quote of the Day",
            systemImageName: "sparkles"
        )
        AppShortcut(
            intent: FindQuotesIntent(),
            phrases: [
                "Look up a quote in \(.applicationName)",
                "Find a quote in \(.applicationName)",
                "Search \(.applicationName)"
            ],
            shortTitle: "Find Quotes",
            systemImageName: "text.magnifyingglass"
        )
        AppShortcut(
            intent: BookQuotesIntent(),
            phrases: [
                "Show me quotes from one of my books in \(.applicationName)",
                "Show quotes from \(\.$book) in \(.applicationName)",
                "What did I underline in \(\.$book) with \(.applicationName)",
                "Show quotes from a book in \(.applicationName)"
            ],
            shortTitle: "Quotes from a Book",
            systemImageName: "books.vertical"
        )
    }
}

// MARK: - 읽기 · 색인

enum BookmarkShotLibrary {
    /// 최근에 밑줄 친 것부터.
    static func quotes(in container: ModelContainer) -> [Quote] {
        let descriptor = FetchDescriptor<Quote>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        return (try? ModelContext(container).fetch(descriptor)) ?? []
    }

    /// 한 책에 밑줄 친 문장들, 최근 것부터. 빈 문장은 뺀다.
    static func quotes(of bookID: String, in container: ModelContainer) -> [QuoteEntity] {
        guard let id = PersistentIdentifier(intentID: bookID),
              let book = ModelContext(container).model(for: id) as? Book else { return [] }
        return book.sortedQuotes.filter { !$0.text.isEmpty }.map(QuoteEntity.init)
    }

    /// 문장 · 메모 · 책 제목 · 저자에서 찾는다(대소문자 · 악센트 무시).
    static func search(_ raw: String, in container: ModelContainer) -> [QuoteEntity] {
        let query = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return [] }
        func matches(_ s: String?) -> Bool {
            s?.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil
        }
        return quotes(in: container)
            .filter { matches($0.text) || matches($0.note) || matches($0.book?.title) || matches($0.book?.author) }
            .map(QuoteEntity.init)
    }

    /// Spotlight 에 싣는 문장을 지금 것에 맞춘다. 앱을 열 때와 뒤로 보낼 때 부른다.
    static func reindex(_ container: ModelContainer) async {
        guard #available(iOS 18.0, *) else { return }
        let entities = quotes(in: container).filter { !$0.text.isEmpty }.map(QuoteEntity.init)
        let books = ((try? ModelContext(container).fetch(FetchDescriptor<Book>())) ?? [])
            .filter { !$0.title.isEmpty }.map(BookEntity.init)
        let index = CSSearchableIndex.default()
        try? await index.deleteAppEntities(ofType: QuoteEntity.self)
        try? await index.indexAppEntities(entities)
        try? await index.deleteAppEntities(ofType: BookEntity.self)
        try? await index.indexAppEntities(books)
    }
}
