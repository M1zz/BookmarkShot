//
//  LibraryView.swift
//  밑줄
//
//  서재: 등록한 책들을 표지 그리드로 보여준다. 상단에 지금까지 모은 책 권수를 센다.
//

import SwiftUI
import SwiftData
import LeeoKit

struct LibraryView: View {
    @Query(sort: \Book.createdAt, order: .reverse) private var books: [Book]
    @State private var showAddBook = false
    /// 카메라 기법 — 다가가기: 누른 표지가 그대로 책 화면이 된다
    @Namespace private var camera
    @Environment(\.picksIntoPane) private var picksIntoPane
    /// 펼친 듀오 · 넓은 아이패드에서는 책을 밀어 넣지 않고 오른쪽 판에 세운다 (→ FoldPanes.swift)
    @Environment(FoldPick.self) private var foldPick: FoldPick?

    private let columns = [GridItem(.adaptive(minimum: 110), spacing: 16)]

    var body: some View {
        NavigationStack {
            Group {
                if books.isEmpty {
                    // 큰 글자에서 안내가 화면을 넘치면 스크롤해 단추까지 닿게 한다.
                    // ⚠️ ViewThatFits 로는 안 된다 — ContentUnavailableView 는 받은 높이에 늘 "맞는다" 고 답해
                    //    스크롤 쪽이 골라지지 않았고, 단추가 탭 줄 밑으로 넘쳤다(실기기 AX5).
                    //    늘 스크롤 안에 두고, 짧을 때는 화면 높이만큼 늘려 가운데에 둔다.
                    GeometryReader { proxy in
                        ScrollView {
                            emptyState
                                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
                        }
                        .scrollBounceBehavior(.basedOnSize)
                    }
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            Text("지금까지 \(books.count)권을 모았어요")
                                .leeoRolling(books.count)
                                .font(.headline)
                                .foregroundStyle(.secondary)
                                .padding(.horizontal)

                            LazyVGrid(columns: columns, spacing: 20) {
                                ForEach(books) { book in
                                    if picksIntoPane, let foldPick {
                                        Button {
                                            foldPick.book = book
                                        } label: {
                                            BookCoverCell(book: book)
                                        }
                                        .buttonStyle(.plain)
                                        .foldPicked(foldPick.book == book)
                                    } else {
                                        NavigationLink(value: book) {
                                            BookCoverCell(book: book)
                                        }
                                        .buttonStyle(.plain)
                                        .leeoPushInSource(id: book.persistentModelID, in: camera)
                                    }
                                }
                            }
                            .padding(.horizontal)
                        }
                        .padding(.vertical)
                    }
                }
            }
            .navigationTitle("서재")
            .navigationDestination(for: Book.self) { book in
                BookDetailView(book: book)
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
            .buttonStyle(.brandPrimary)
            .padding(.horizontal, 32)
            .padding(.top, 8)
        }
    }
}

struct BookCoverCell: View {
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
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .shadow(color: .black.opacity(0.15), radius: 4, y: 2)

            Text(book.title)
                .font(.caption.weight(.medium))
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : 1)
                .naturalDirection(of: book.title)
            HStack(spacing: 4) {
                Image(systemName: "quote.opening")
                    .imageScale(.small)
                Text("\(book.quoteCount)")
                    .leeoRolling(book.quoteCount)
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
        .frame(width: 110, alignment: .leading)
        // VoiceOver: 표지·제목·숫자를 따로 읽지 않고 '제목, 스크랩 N개' 한 번에
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(book.title + ", " + String(localized: "스크랩 \(book.quoteCount)개"))
    }
}
