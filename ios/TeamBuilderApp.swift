import SwiftUI
import UniformTypeIdentifiers

@main
struct TeamBuilderApp: App {
    var body: some Scene {
        WindowGroup { TeamBuilderView() }
    }
}

private struct TeamBuilderView: View {
    @State private var members: [Member] = []
    @State private var teams: [[Member]] = []
    @State private var guestName = ""
    @State private var teamCount = "5"
    @State private var sourceName: String?
    @State private var problem: String?
    @State private var showImporter = false
    @FocusState private var focusedField: Field?

    private enum Field { case guest, teamCount }

    var body: some View {
        NavigationStack {
            Form {
                Section("CSV 명단") {
                    Button("기본 명단 불러오기", action: loadSample)
                    Button("파일 앱에서 CSV 선택") { showImporter = true }
                    if let sourceName { Text(sourceName).foregroundStyle(.secondary) }
                }
                Section("게스트 추가") {
                    TextField("게스트 이름", text: $guestName)
                        .focused($focusedField, equals: .guest)
                        .submitLabel(.done)
                        .onSubmit(addGuest)
                    Button("게스트 추가", action: addGuest)
                        .disabled(cleanGuestName.isEmpty)
                }
                Section("조편성 설정") {
                    HStack {
                        Text("조 수")
                        Spacer()
                        TextField("조 수", text: $teamCount)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .focused($focusedField, equals: .teamCount)
                            .onChange(of: teamCount) { _ in teams = [] }
                    }
                    Button("조 편성", action: assignTeams).disabled(members.isEmpty)
                    Text("게스트는 모두 같은 조에 배정됩니다.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                if !teams.isEmpty {
                    Section("편성 결과 · 총 \(members.count)명 · \(teams.count)개 조") {
                        ForEach(teams.indices, id: \.self) { index in
                            DisclosureGroup {
                                ForEach(teams[index]) { member in memberLabel(member) }
                            } label: {
                                HStack {
                                    Text("\(index + 1)조")
                                    Spacer()
                                    Text("\(teams[index].count)명").foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
                Section("참가자 명단 · 총 \(members.count)명") {
                    if members.isEmpty {
                        Text("CSV를 불러오거나 게스트를 추가하세요.").foregroundStyle(.secondary)
                    }
                    ForEach(members) { member in
                        HStack {
                            memberLabel(member)
                            Spacer()
                            Button("삭제", role: .destructive) { remove(member) }
                                .buttonStyle(.borderless)
                                .accessibilityLabel("\(member.name) 삭제")
                        }
                    }
                }
            }
            .navigationTitle("조편성")
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("완료") { focusedField = nil }
                }
            }
            .fileImporter(isPresented: $showImporter, allowedContentTypes: [.commaSeparatedText]) { result in
                do {
                    let url = try result.get()
                    let hasAccess = url.startAccessingSecurityScopedResource()
                    defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }
                    try importRoster(from: url)
                } catch { show(error) }
            }
            .alert("조편성", isPresented: Binding(
                get: { problem != nil },
                set: { if !$0 { problem = nil } }
            )) {
                Button("확인", role: .cancel) {}
            } message: {
                Text(problem ?? "")
            }
        }
    }

    private var cleanGuestName: String { guestName.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func memberLabel(_ member: Member) -> some View {
        HStack {
            Text(member.name)
            if member.isGuest {
                Text("게스트").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func loadSample() {
        guard let url = Bundle.main.url(forResource: "team-members", withExtension: "csv") else {
            problem = "기본 명단을 찾을 수 없습니다."
            return
        }
        do { try importRoster(from: url) }
        catch { show(error) }
    }

    private func importRoster(from url: URL) throws {
        let imported = try Roster.parse(String(contentsOf: url, encoding: .utf8))
        members = members.filter(\.isGuest) + imported
        sourceName = "\(url.lastPathComponent) · \(imported.count)명 불러옴"
        teams = []
    }

    private func addGuest() {
        guard !cleanGuestName.isEmpty else { return }
        members.insert(Member(name: cleanGuestName, isGuest: true), at: 0)
        guestName = ""
        teams = []
    }

    private func remove(_ member: Member) {
        members.removeAll { $0.id == member.id }
        teams = []
    }

    private func assignTeams() {
        focusedField = nil
        do { teams = try Roster.assign(members, count: Int(teamCount) ?? 0) }
        catch { show(error) }
    }

    private func show(_ error: Error) {
        problem = (error as? RosterError)?.errorDescription ?? "UTF-8 CSV 파일을 읽을 수 없습니다. 파일을 확인하세요."
    }
}
