import Foundation

public struct FIVBEventLog: Sendable {
    public var config: MatchConfig
    public var events: [MatchEvent]
}

public enum FIVBEventLogCSV {
    public static func parse(_ csv: String) throws -> FIVBEventLog {
        let rows = parseRows(csv)
        guard let header = rows.first else { throw ParseError.empty }
        let index = Dictionary(uniqueKeysWithValues: header.enumerated().map { ($1, $0) })
        guard index["payloadJSON"] != nil else { throw ParseError.missingPayload }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let raw = try container.decode(String.self)
            if let date = parseTimestamp(raw) { return date }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid date \(raw)")
        }

        var config: MatchConfig?
        var events: [MatchEvent] = []

        for row in rows.dropFirst() where !row.isEmpty {
            if let configIndex = index["configJSON"], configIndex < row.count, !row[configIndex].isEmpty {
                config = try decoder.decode(MatchConfig.self, from: Data(row[configIndex].utf8))
            }
            guard let payloadIndex = index["payloadJSON"], payloadIndex < row.count else { continue }
            let payload = try decoder.decode(MatchEvent.Payload.self, from: Data(row[payloadIndex].utf8))
            let timestamp: Date
            if let tsIndex = index["timestamp"], tsIndex < row.count, let parsed = parseTimestamp(row[tsIndex]) {
                timestamp = parsed
            } else {
                timestamp = Date()
            }
            events.append(MatchEvent(timestamp: timestamp, payload: payload))
        }

        guard let config else { throw ParseError.missingConfig }
        return FIVBEventLog(config: config, events: events)
    }

    public enum ParseError: Error {
        case empty
        case missingPayload
        case missingConfig
    }

    private static func parseTimestamp(_ raw: String) -> Date? {
        let iso = ISO8601DateFormatter()
        if let date = iso.date(from: raw) { return date }
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return iso.date(from: raw)
    }

    private static func parseRows(_ csv: String) -> [[String]] {
        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var inQuotes = false
        let chars = Array(csv)
        var i = 0
        while i < chars.count {
            let ch = chars[i]
            if inQuotes {
                if ch == "\"" {
                    if i + 1 < chars.count && chars[i + 1] == "\"" {
                        field.append("\"")
                        i += 1
                    } else {
                        inQuotes = false
                    }
                } else {
                    field.append(ch)
                }
            } else if ch == "\"" {
                inQuotes = true
            } else if ch == "," {
                row.append(field)
                field = ""
            } else if ch == "\n" {
                row.append(field)
                rows.append(row)
                row = []
                field = ""
            } else if ch != "\r" {
                field.append(ch)
            }
            i += 1
        }
        if !field.isEmpty || !row.isEmpty {
            row.append(field)
            rows.append(row)
        }
        return rows
    }
}