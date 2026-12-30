//
//  BookmarkShotApp.swift
//  밑줄 (BookmarkShot)
//
//  책 구절 촬영 → 문장 스크랩 앱
//

import SwiftUI
import AppIntents
import SwiftData
import LeeoKit

@main
struct BookmarkShotApp: App {

    /// SwiftData 컨테이너.
    /// iCloud(CloudKit) 동기화는 Pro 다. 앱을 열 때 권한과 설정을 보고 한 번 정한다
    /// (→ BookmarkShotEntitlement.opensWithICloud). 아직 권한을 모르면 예전처럼 잇는다.
    /// 잇지 않거나 CloudKit 을 쓸 수 없으면(미로그인 등) 같은 파일을 기기 안에서만 연다 — 기록은 그대로다.
    let container: ModelContainer
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // 사용량 기록 · 크래시 진단 · 익명 사용 통계. 실패해도 앱 동작에는 영향이 없다.
        LeeoKit.bootstrap(BookmarkShotSpec.self)

        #if DEBUG
        CloudKitSchemaSeeder.runIfRequested()
        #endif
        let schema = Schema([Book.self, Quote.self])
        if ScreenshotMode.isActive {
            // 스크린샷 데모(DEBUG): 메모리 저장소에 데모 서재만 — 실제 데이터 · iCloud 를 건드리지 않는다
            container = try! ModelContainer(for: schema, configurations: [ScreenshotMode.storeURL.map { ModelConfiguration(schema: schema, url: $0, cloudKitDatabase: .none) }
                ?? ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)])
            ScreenshotMode.populate(container.mainContext)
            Self.shareWithIntents(container)
            return
        }
        if BookmarkShotEntitlement.opensWithICloud,
           let synced = try? ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, cloudKitDatabase: .automatic)]) {
            container = synced
            BookmarkShotEntitlement.launchedWithICloud = true
        } else {
            // iCloud 와 잇지 않거나 CloudKit 을 쓸 수 없는 환경 → 같은 파일을 기기 안에서만
            do {
                let localConfig = ModelConfiguration(schema: schema, cloudKitDatabase: .none)
                container = try ModelContainer(for: schema, configurations: [localConfig])
            } catch {
                container = LeeoStoreFallback.memoryContainer(schema: schema, after: error)
            }
        }
        Self.shareWithIntents(container)
    }

    /// Siri · Spotlight 인텐트가 같은 저장소를 읽게 한다 (→ BookmarkShotIntents.swift).
    /// 인텐트는 화면 없이 앱을 깨워 돌기도 해서, 화면이 아니라 여기서 넘긴다.
    private static func shareWithIntents(_ container: ModelContainer) {
        AppDependencyManager.shared.add(dependency: container)
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .leeoSatisfactionCheck(BookmarkShotSpec.self)
                // 개발자가 보낸 의견에 답장하면, 앱이 앞으로 올 때 답장을 시트로 보여 준다 (LeeoKit).
                .leeoFeedbackReplyNotice(BookmarkShotSpec.self)
                .leeoStoreFallbackNotice()
                // 산 칸을 다시 읽는다 (팁 상품 · 끝나지 않은 팁도 LeeoStore 가 함께 챙긴다)
                .task { await Purchases.shared.refresh() }
                // Spotlight 에 싣는 문장을 지금 것에 맞춘다. 열 때 한 번, 뒤로 보낼 때마다.
                .task { await BookmarkShotLibrary.reindex(container) }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .background { Task { await BookmarkShotLibrary.reindex(container) } }
                    if phase == .active { Task { await Purchases.shared.refresh() } }
                }
        }
        .modelContainer(container)
        #if os(macOS)
        // 맥: 왼쪽 서재 · 문장, 오른쪽 읽는 칸이 넉넉히 서는 크기로 연다
        .defaultSize(width: 1100, height: 760)
        #endif
        .commands {
            // 서재 전체(문장 · 메모 · 책 제목 · 모음)를 찾는다 — 맥과 키보드를 붙인 아이패드
            CommandGroup(after: .textEditing) {
                Button("문장 찾기") { BookmarkShotRouter.shared.wantsFind = true }
                    .keyboardShortcut("f")
            }
        }
    }
}
