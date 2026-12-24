//
//  BookmarkShotSupportView.swift
//  밑줄 (BookmarkShot)
//
//  설정 — 밑줄 Plus · Pro, iCloud 동기화, 문장 내보내기, 지원(피드백 · 리뷰 · 버전).
//

import SwiftUI
import SwiftData
import StoreKit
import LeeoKit

struct BookmarkShotSupportView: View {
    @Query private var quotes: [Quote]
    @State private var purchases = Purchases.shared
    @State private var paywallFeature: BookmarkShotFeature?
    @State private var showsPaywall = false
    @State private var showsGraduation = false
    @State private var showsManageSubscription = false
    @State private var wantsSync = BookmarkShotEntitlement.wantsICloudSync
    @State private var remindsDaily = DailyReminder.isEnabled
    @State private var reminderTime = Calendar.current.date(
        byAdding: .minute, value: DailyReminder.minuteOfDay, to: Calendar.current.startOfDay(for: .now)) ?? .now
    @State private var reminderDenied = false

    var body: some View {
        NavigationStack {
            List {
                plansSection
                syncSection
                reminderSection
                exportSection
                Section {
                    LeeoSupportSection<BookmarkShotSpec>()
                    // 앞으로 만들 기능 — 원본은 BookmarkShotRoadmap.swift
                    NavigationLink(LeeoRoadmapText.entry) { RoadmapScreen() }
                    LeeoShareAppLink<BookmarkShotSpec>()
                } header: {
                    Text("지원")
                }
            }
            .navigationTitle("설정")
            #if os(iOS)
            .inlineNavigationTitle()
            .manageSubscriptionsSheet(isPresented: $showsManageSubscription)
            #endif
            .paywall(for: $paywallFeature)
            .sheet(isPresented: $showsPaywall) { PaywallView() }
            .sheet(isPresented: $showsGraduation) {
                LeeoGraduationOfferView(graduate: purchases.product(BookmarkShotEntitlement.graduateID)) {
                    await purchases.refresh()
                }
            }
            .task { await purchases.refresh() }
        }
    }

    // MARK: - 요금제와 응원 (밑줄 Plus · Pro)

    /// 요금제 · 응원 · 선물을 설정 맨 위 한 칸에. 복원은 칸 끝에 둔다.
    private var plansSection: some View {
        Section {
            // 산 사람은 지금 요금제 줄을 눌러 내 회원 카드로 들어간다
            if let plan = purchases.tier.plan {
                LeeoPlanLink<BookmarkShotSpec>(plan) {
                    Label {
                        Text(String(localized: "\(purchases.tier.title) 사용 중"))
                    } icon: {
                        Image(systemName: "checkmark.seal.fill").foregroundStyle(Color.sage)
                    }
                } plans: {
                    PaywallView()
                }
            }
            if purchases.tier < .pro {
                Button {
                    showsPaywall = true
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(purchases.tier == .plus ? BookmarkShotTier.pro.title : String(localized: "밑줄 Plus · Pro"))
                            .font(.body.weight(.semibold))
                        if purchases.tier == .free {
                            Text(statusLine)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            // 구독 중인 사람에게는 늘 평생으로 바꾸는 길이 있다.
            if purchases.subscription != nil {
                Button(LeeoLadderText.manageSubscription) { showsManageSubscription = true }
                if purchases.product(BookmarkShotEntitlement.graduateID) != nil, !purchases.ownsLifetime(.pro) {
                    Button(LeeoLadderText.switchToLifetimeEntry) { showsGraduation = true }
                }
            }
            // 개발자 응원하기 - 판매 중인 팁이 있을 때만 선다. 아무것도 열지 않는다.
            LeeoTipJarLink<BookmarkShotSpec>(tipJar: purchases.tipJar)
            if let first = purchases.store.gifts.first, let last = purchases.store.gifts.last {
                GiftLink(first: first, last: last, gifts: purchases.store.gifts)
            }
            Button("구매 복원") {
                Task { await purchases.restore() }
            }
            .disabled(purchases.isWorking)
        } header: {
            Text(LeeoTipText.planSection)
        } footer: {
            if let message = purchases.failureMessage {
                Text(message)
            }
        }
    }

    /// 지금 칸을 한 줄로. 아직 App Store 에 묻는 중이면 '무료'라고 단정하지 않는다.
    private var statusLine: String {
        guard purchases.isKnown else { return String(localized: "확인 중…") }
        return String(localized: "책 · 문장 무제한, iCloud 동기화")
    }

    // MARK: - iCloud 동기화 (Pro)

    private var syncSection: some View {
        Section {
            Toggle(isOn: Binding(
                get: { purchases.allows(.sync) && wantsSync },
                set: { on in
                    guard purchases.allows(.sync) else {
                        if on { paywallFeature = .sync }
                        return
                    }
                    wantsSync = on
                    BookmarkShotEntitlement.wantsICloudSync = on
                }
            )) {
                HStack(spacing: 8) {
                    Text("iCloud 동기화")
                    if !purchases.allows(.sync) {
                        Image(systemName: "lock.fill")
                            .foregroundStyle(.secondary)
                            .accessibilityLabel(Text(String(localized: "잠김, \(BookmarkShotTier.pro.title) 필요")))
                    }
                }
            }
        } footer: {
            Text(syncFooter)
        }
    }

    /// 저장소는 앱을 열 때 iCloud 와 이을지 정한다. 이번 실행과 원하는 것이 다르면 그렇다고 말한다.
    private var syncFooter: String {
        let wanted = purchases.allows(.sync) && wantsSync
        if purchases.isKnown, wanted != BookmarkShotEntitlement.launchedWithICloud {
            return String(localized: "앱을 완전히 닫았다 다시 열면 적용돼요.")
        }
        return String(localized: "폰을 바꾸거나 아이패드에서도 같은 서재와 문장을 봐요. 꺼도 이 기기의 기록은 그대로예요.")
    }

    // MARK: - 내보내기 (무료)

    // MARK: - 다시 만나기 (매일 알림)

    private var reminderSection: some View {
        Section {
            Toggle(isOn: Binding(get: { remindsDaily }, set: { on in
                Task {
                    if on {
                        remindsDaily = await DailyReminder.enable()
                        reminderDenied = !remindsDaily
                    } else {
                        DailyReminder.isEnabled = false
                        remindsDaily = false
                    }
                    DailyReminder.reschedule(with: quotes)
                }
            })) {
                Label("매일 문장 알림", systemImage: "bell")
            }
            if remindsDaily {
                DatePicker("알림 시각", selection: $reminderTime, displayedComponents: .hourAndMinute)
                    .onChange(of: reminderTime) { _, time in
                        let parts = Calendar.current.dateComponents([.hour, .minute], from: time)
                        DailyReminder.minuteOfDay = (parts.hour ?? 8) * 60 + (parts.minute ?? 0)
                        DailyReminder.reschedule(with: quotes)
                    }
            }
        } header: {
            Text("다시 만나기")
        } footer: {
            if reminderDenied {
                Text("알림이 꺼져 있어요. 설정 앱 ▸ 알림 ▸ 밑줄에서 켤 수 있어요.")
            }
        }
    }

    private var exportSection: some View {
        Section {
            ShareLink(item: QuoteExport(quotes: quotes, format: .text),
                      preview: SharePreview(QuoteExport.fileName)) {
                Label("텍스트로 내보내기", systemImage: "doc.plaintext")
            }
            ShareLink(item: QuoteExport(quotes: quotes, format: .csv),
                      preview: SharePreview(QuoteExport.fileName)) {
                Label("CSV로 내보내기", systemImage: "tablecells")
            }
            ShareLink(item: QuoteExport(quotes: quotes, format: .markdown),
                      preview: SharePreview(QuoteExport.fileName)) {
                Label("마크다운으로 내보내기 (노션 · 옵시디언)", systemImage: "number")
            }
        } header: {
            Text("문장 내보내기")
        } footer: {
            Text("모은 문장을 모두 파일로 꺼내요. 어느 칸이든 무료예요.")
        }
        .disabled(quotes.isEmpty)
    }
}

// MARK: - 선물하기

/// 설정 ▸ 선물하기. 들어가면 칸 · 기간(Plus · Pro 1개월 · 1년)을 고르고 선물하는 한 화면이다(LeeoKit `LeeoGiftPickerView`).
/// ⚠️ 상품이 App Store 에서 와야 줄이 선다(`isAvailable`). 이미 보냈거나 결제만 되고 코드를 못 받은 선물이 있으면 늘 선다.
/// ⚠️ 선물 엔진은 따로 지켜본다 — 상품은 앱이 뜬 뒤에 온다. 적힌 순서대로 불러오므로 마지막이 오면 다 온 것이다.
/// ⚠️ 선물 화면 문구는 LeeoKit 카탈로그(`LeeoGiftText`)에 있다. 설정 줄 "선물하기" 만 앱 카탈로그에 있다.
private struct GiftLink: View {
    @ObservedObject var first: LeeoGiftStore
    @ObservedObject var last: LeeoGiftStore
    let gifts: [LeeoGiftStore]
    @State private var showSupport = false

    private var senders: [LeeoGiftStore] {
        gifts.filter { $0.isAvailable || $0.pendingCount > 0 || !$0.sentGifts.isEmpty }
    }

    var body: some View {
        let senders = self.senders
        if !senders.isEmpty {
            NavigationLink {
                LeeoGiftPickerView<BookmarkShotSpec>(gifts: senders, showsRedeemLink: false,
                                                     onContactSupport: { showSupport = true })
                    .sheet(isPresented: $showSupport) {
                        NavigationStack {
                            LeeoFeedbackView<BookmarkShotSpec>(initialType: .bug,
                                                               extraInfo: gifts.flatMap(\.supportLines),
                                                               initialCategory: .purchase)
                        }
                    }
            } label: {
                Label("선물하기", systemImage: "gift")
            }
        }
    }
}
