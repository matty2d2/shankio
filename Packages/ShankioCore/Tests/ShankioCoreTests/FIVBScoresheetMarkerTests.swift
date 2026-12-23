import Foundation
import Testing
@testable import ShankioCore

struct FIVBScoresheetMarkerTests {
    @Test func csvRoundTripPreservesConfigAndEvents() throws {
        let session = TestSupport.makeSession()
        TestSupport.startDefaultSet(session)
        TestSupport.win(session, .home, rallies: 3)
        _ = session.callTimeout(team: .home)

        let csv = ScoresheetExporter.csv(config: session.config, events: session.events)
        #expect(csv.contains("payloadJSON"))
        #expect(csv.contains("configJSON"))

        let log = try FIVBEventLogCSV.parse(csv)
        #expect(log.config.home.name == session.config.home.name)
        #expect(log.events.count == session.events.count)
        #expect(log.events.contains { if case .timeout = $0.payload { return true }; return false })
    }

    @Test func firstServerTicksColumnIAndSlashesPoints() throws {
        let session = TestSupport.makeSession()
        TestSupport.startDefaultSet(session, firstServer: .home)
        TestSupport.win(session, .home, rallies: 4)
        TestSupport.win(session, .away, rallies: 1)

        let csv = ScoresheetExporter.csv(config: session.config, events: session.events)
        let sheet = try FIVBScoresheetMarker.marks(from: csv)

        #expect(sheet.marks.contains(.tickService(set: 1, team: .home, column: 0, round: 1, afterChange: false)))
        #expect(sheet.marks.contains(.slashPoint(set: 1, team: .home, point: 1, afterChange: false)))
        #expect(sheet.marks.contains(.slashPoint(set: 1, team: .home, point: 4, afterChange: false)))
        #expect(sheet.marks.contains(.serviceScore(set: 1, team: .home, column: 0, round: 1, score: 4, circled: false, afterChange: false)))
        #expect(session.events.contains { event in
            if case let .rallyWon(_, _, wasSideOut, homeScore, awayScore, sideOutScore) = event.payload {
                return wasSideOut && homeScore == 4 && awayScore == 1 && sideOutScore == 4
            }
            return false
        })
        #expect(csv.contains("sideout score 4"))
        #expect(csv.contains("sideOutScore"))
        #expect(sheet.marks.contains(.cancelService(set: 1, team: .away, column: 0, round: 1, afterChange: false)))
        #expect(sheet.marks.contains(.tickService(set: 1, team: .away, column: 1, round: 1, afterChange: false)))
        #expect(sheet.marks.contains(.slashPoint(set: 1, team: .away, point: 1, afterChange: false)))
        #expect(sheet.marks.contains(.startingPlayer(set: 1, team: .home, column: 0, jersey: 1, afterChange: false)))
    }

    @Test func timeoutUsesRequestingScoreFirst() throws {
        let session = TestSupport.makeSession()
        TestSupport.startDefaultSet(session)
        TestSupport.win(session, .home, rallies: 4)
        TestSupport.win(session, .away, rallies: 7)
        #expect(session.callTimeout(team: .away).applied)

        let sheet = try FIVBScoresheetMarker.marks(from: ScoresheetExporter.csv(config: session.config, events: session.events))
        #expect(sheet.marks.contains(.timeout(set: 1, team: .away, index: 0, score: "7:4")))
    }

    @Test func substitutionRecordsIncomingPlayerAndScore() throws {
        let session = TestSupport.makeSession()
        TestSupport.startDefaultSet(session)
        TestSupport.win(session, .home, rallies: 3)
        TestSupport.win(session, .away, rallies: 7)
        let starter = session.config.home.regularPlayers[0]
        let sub = session.config.home.players.first { $0.jerseyNumber == 7 }!
        #expect(session.substitute(team: .home, playerOut: starter.id, playerIn: sub.id).applied)

        let sheet = try FIVBScoresheetMarker.marks(from: ScoresheetExporter.csv(config: session.config, events: session.events))
        #expect(sheet.marks.contains(.substitute(set: 1, team: .home, column: 0, jersey: 7, returning: false, afterChange: false)))
        #expect(sheet.marks.contains(.substituteScore(set: 1, team: .home, column: 0, score: "3:7", returning: false, afterChange: false)))
    }

    @Test func returningStarterCirclesSubstitute() throws {
        let session = TestSupport.makeSession()
        TestSupport.startDefaultSet(session)
        let starter = session.config.home.regularPlayers[0]
        let sub = session.config.home.players.first { $0.jerseyNumber == 7 }!
        #expect(session.substitute(team: .home, playerOut: starter.id, playerIn: sub.id).applied)
        TestSupport.win(session, .home, rallies: 2)
        #expect(session.substitute(team: .home, playerOut: sub.id, playerIn: starter.id).applied)

        let sheet = try FIVBScoresheetMarker.marks(from: ScoresheetExporter.csv(config: session.config, events: session.events))
        #expect(sheet.marks.contains(.circleJersey(set: 1, team: .home, column: 0, returning: false, afterChange: false)))
        #expect(sheet.marks.contains(.substituteScore(set: 1, team: .home, column: 0, score: "2:0", returning: true, afterChange: false)))
    }

    @Test func penaltyPointIsCircledAndSetResultsFilled() throws {
        let session = TestSupport.makeSession()
        TestSupport.startDefaultSet(session, firstServer: .home)
        #expect(session.issueSanction(team: .home, card: .red, target: .bench).applied)
        TestSupport.win(session, .away, rallies: 24)

        let sheet = try FIVBScoresheetMarker.marks(from: ScoresheetExporter.csv(config: session.config, events: session.events))
        #expect(sheet.marks.contains(.circlePoint(set: 1, team: .away, point: 1, afterChange: false)))
        #expect(sheet.marks.contains { mark in
            if case let .sanction(_, markText, column, team, set, _) = mark {
                return markText == "C" && column == .penalty && team == .home && set == 1
            }
            return false
        })
        #expect(sheet.results.count == 1)
        #expect(sheet.results[0].pointsB == 25)
        #expect(sheet.results[0].winsB == 1)
        #expect(sheet.marks.contains(.cancelPoint(set: 1, team: .home, point: 1, afterChange: false)))
    }

    @Test func staffAndDelaySanctionsUseScoresheetAbbreviations() throws {
        let session = TestSupport.makeSession()
        TestSupport.startDefaultSet(session, firstServer: .home)
        #expect(session.issueSanction(team: .away, card: .yellow, target: .assistantCoach1).applied)
        #expect(session.issueSanction(team: .home, card: .yellow, target: .delay).applied)

        let sheet = try FIVBScoresheetMarker.marks(from: ScoresheetExporter.csv(config: session.config, events: session.events))
        #expect(sheet.marks.contains { mark in
            if case let .sanction(_, markText, column, team, _, _) = mark {
                return markText == "AC1" && column == .warning && team == .away
            }
            return false
        })
        #expect(sheet.marks.contains { mark in
            if case let .sanction(_, markText, column, team, _, _) = mark {
                return markText == "D" && column == .warning && team == .home
            }
            return false
        })
    }

    @Test func oldRallyEventsWithoutScoresStillDecode() throws {
        let json = """
        {"rallyWon":{"team":"away","wasSideOut":true}}
        """
        let payload = try JSONDecoder().decode(MatchEvent.Payload.self, from: Data(json.utf8))
        guard case let .rallyWon(team, _, wasSideOut, home, away, sideOutScore) = payload else {
            Issue.record("Expected rallyWon payload")
            return
        }
        #expect(team == .away)
        #expect(wasSideOut)
        #expect(home == 0)
        #expect(away == 0)
        #expect(sideOutScore == nil)
    }

    @Test func setTwoPlacesTeamAOnTheRight() throws {
        let session = TestSupport.makeSession()
        TestSupport.startDefaultSet(session, firstServer: .home)
        TestSupport.win(session, .home, rallies: 25)
        #expect(session.acknowledgeSideChange().applied)
        TestSupport.startDefaultSet(session, firstServer: .away)

        let sheet = try FIVBScoresheetMarker.marks(from: ScoresheetExporter.csv(config: session.config, events: session.events))
        #expect(sheet.marks.contains(.teamOnSide(set: 2, left: .away, afterChange: false)))
        #expect(sheet.texts.contains(FIVBAnchoredText(anchor: .teamAName, value: "HOM", setIndex: nil)))
        #expect(sheet.texts.contains(FIVBAnchoredText(anchor: .teamBName, value: "AWY", setIndex: nil)))
    }

    @Test func oldTeamJSONWithoutCodeStillDecodes() throws {
        let json = """
        {"id":"00000000-0000-0000-0000-000000000001","name":"Home","colorHex":"3B82F6","players":[]}
        """
        let team = try JSONDecoder().decode(Team.self, from: Data(json.utf8))
        #expect(team.code == "HOM")
        #expect(team.scoresheetCode == "HOM")
        #expect(team.staff.coach.isEmpty)
    }

    @Test func officialsAndStaffRoundTripOnScoresheetMarks() throws {
        var session = TestSupport.makeSession()
        var config = session.config
        config.home.staff.coach = "Home Coach"
        config.home.staff.captainId = config.home.regularPlayers[0].id
        config.away.staff.coach = "Away Coach"
        config.away.staff.captainId = config.away.regularPlayers[1].id
        config.officials.firstReferee = "First Ref"
        config.officials.scorer = "Scorer"
        session = MatchSession(config: config)

        let csv = ScoresheetExporter.csv(config: config, events: session.events)
        let log = try FIVBEventLogCSV.parse(csv)
        #expect(log.config.home.staff.coach == "Home Coach")
        #expect(log.config.officials.firstReferee == "First Ref")
        #expect(log.config.officials.scorer == "Scorer")

        let sheet = FIVBScoresheetMarker.marks(config: config, events: session.events)
        #expect(sheet.captainA == 1)
        #expect(sheet.captainB == 2)
        #expect(sheet.staffA.coach == "Home Coach")
        #expect(sheet.officials.scorer == "Scorer")
        #expect(sheet.liberosA.count == 2)
        #expect(sheet.rosterA.count == 8)
    }

    @Test func remarksAndOfficialSignaturesRoundTripOnScoresheetMarks() throws {
        var config = TestSupport.makeSession().config
        config.officials.firstReferee = "First Ref"
        config.officials.scorer = "Scorer"
        config.remarks = "Protest lodged after set 3."
        config.officials.firstRefereeSignaturePNG = Data([0x89, 0x50, 0x4E, 0x47])
        config.officialsSignedOff = true

        let csv = ScoresheetExporter.csv(config: config, events: [MatchEvent(payload: .matchConfigured)])
        let log = try FIVBEventLogCSV.parse(csv)
        #expect(log.config.remarks == "Protest lodged after set 3.")
        #expect(log.config.officialsSignedOff)
        #expect(log.config.officials.firstRefereeSignaturePNG == Data([0x89, 0x50, 0x4E, 0x47]))

        let sheet = FIVBScoresheetMarker.marks(config: config, events: [MatchEvent(payload: .matchConfigured)])
        #expect(sheet.remarks == "Protest lodged after set 3.")
        #expect(sheet.officials.firstReferee == "First Ref")
    }

    @Test func remarksKeepNewLinesAndStopAtSeven() {
        let eight = (1...8).map { "Line \($0)" }.joined(separator: "\n")
        #expect(ScoresheetRemarks.clamped(eight) == (1...7).map { "Line \($0)" }.joined(separator: "\n"))
        #expect(ScoresheetRemarks.clamped("One\nTwo") == "One\nTwo")
    }

    @Test func homeStartingOnTheRightBecomesTeamB() throws {
        var session = TestSupport.makeSession()
        var config = session.config
        config.homeStartsOn = .right
        config.home.staff.coach = "Home Coach"
        config.home.staff.captainId = config.home.regularPlayers[0].id
        config.away.staff.coach = "Away Coach"
        config.away.staff.captainId = config.away.regularPlayers[1].id
        session = MatchSession(config: config)

        let sheet = FIVBScoresheetMarker.marks(config: config, events: session.events)
        #expect(sheet.teamASide == .away)
        #expect(sheet.texts.contains(FIVBAnchoredText(anchor: .teamAName, value: "AWY", setIndex: nil)))
        #expect(sheet.texts.contains(FIVBAnchoredText(anchor: .teamBName, value: "HOM", setIndex: nil)))
        #expect(sheet.designation(for: .home) == "B")
        #expect(sheet.designation(for: .away) == "A")
        #expect(sheet.captainA == 2)
        #expect(sheet.captainB == 1)
        #expect(sheet.staffA.coach == "Away Coach")
        #expect(sheet.staffB.coach == "Home Coach")
        #expect(sheet.code(for: .home) == "HOM")
        #expect(sheet.code(for: .away) == "AWY")
    }
}
