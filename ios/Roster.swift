import Foundation

struct Member: Identifiable {
    let id = UUID()
    let name: String
    let isGuest: Bool
}

enum RosterError: LocalizedError {
    case invalidCsv
    case invalidHeader
    case missingMembers
    case invalidTeamCount(maximum: Int)

    var errorDescription: String? {
        switch self {
        case .invalidCsv: return "CSV 파일의 구분 기호와 따옴표를 확인하세요."
        case .invalidHeader: return "CSV에 이름, 성별, 나이, 특기1, 특기2 열이 필요합니다."
        case .missingMembers: return "참가자 이름과 각 행의 열 개수를 확인하세요."
        case .invalidTeamCount(let maximum): return "조 수를 1~\(maximum) 사이로 입력하세요."
        }
    }
}

enum Roster {
    static func parse(_ text: String) throws -> [Member] {
        let source = text.first == "\u{FEFF}" ? String(text.dropFirst()) : text
        let rows = try csvRows(source)
        let requiredHeaders: Set<String> = ["이름", "성별", "나이", "특기1", "특기2"]
        guard let header = rows.first, header.count == requiredHeaders.count,
              Set(header) == requiredHeaders, let nameIndex = header.firstIndex(of: "이름") else {
            throw RosterError.invalidHeader
        }
        let data = rows.dropFirst()
        guard !data.isEmpty, data.allSatisfy({ $0.count == header.count && !$0[nameIndex].isEmpty }) else {
            throw RosterError.missingMembers
        }
        return data.map { Member(name: $0[nameIndex], isGuest: false) }
    }

    static func assign(_ members: [Member], count: Int) throws -> [[Member]] {
        let guests = members.filter(\.isGuest)
        let regulars = members.filter { !$0.isGuest }
        let maximum = regulars.count + (guests.isEmpty ? 0 : 1)
        guard count > 0 && count <= maximum else { throw RosterError.invalidTeamCount(maximum: maximum) }
        var groups = Array(repeating: [Member](), count: count)
        groups[0] = guests
        for regular in regulars {
            var smallest = 0
            for index in groups.indices.dropFirst() where groups[index].count < groups[smallest].count {
                smallest = index
            }
            groups[smallest].append(regular)
        }
        return groups
    }

    private static func csvRows(_ text: String) throws -> [[String]] {
        let field = try NSRegularExpression(pattern: #"(?:"((?:[^"]|"")*)"|([^,\r\n"]*))(,|\r\n|\r|\n|$)"#)
        let input = text as NSString
        var position = 0
        var rows: [[String]] = []
        var row: [String] = []

        while position < input.length || !row.isEmpty {
            let remaining = NSRange(location: position, length: input.length - position)
            guard let match = field.firstMatch(in: text, options: .anchored, range: remaining) else {
                throw RosterError.invalidCsv
            }
            let quoted = match.range(at: 1)
            let raw = quoted.location == NSNotFound
                ? input.substring(with: match.range(at: 2))
                : input.substring(with: quoted).replacingOccurrences(of: "\"\"", with: "\"")
            row.append(raw.trimmingCharacters(in: .whitespacesAndNewlines))
            position += match.range.length
            if input.substring(with: match.range(at: 3)) != "," {
                if row.count > 1 || row.first?.isEmpty == false { rows.append(row) }
                row.removeAll(keepingCapacity: true)
            }
        }
        return rows
    }
}
