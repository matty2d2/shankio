import Testing
@testable import ShankioCore

struct SanctionUndoExportTests {
    @Test func timeoutRecordsRequestingScoreFirst() {
        let session = TestSupport.makeSession()
        TestSupport.startDefaultSet(session)
        TestSupport.win(session, .home, rallies: 4)
        TestSupport.win(session, .away, rallies: 7)
        #expect(session.callTimeout(team: .away).applied)
        let record = session.state.currentSet?.timeouts.last
        #expect(record?.scoresheetLabel == "7:4")
        #expect(session.state.currentSet?.timeoutsUsedAway == 1)
    }

    @Test func redCardAwardsPointAndServeIfNeeded() {
        let session = TestSupport.makeSession()
        TestSupport.startDefaultSet(session, firstServer: .home)
        let result = session.issueSanction(team: .home, card: .red, target: .bench)
        #expect(result.applied)
        #expect(session.state.currentSet?.scoreAway == 1)
        #expect(session.state.currentSet?.servingTeam == .away)
        #expect(session.state.sanctions.count == 1)
    }

    @Test func yellowCardDoesNotChangeScore() {
        let session = TestSupport.makeSession()
        TestSupport.startDefaultSet(session)
        #expect(session.issueSanction(team: .away, card: .yellow, target: .player(session.config.away.regularPlayers[0].id)).applied)
        #expect(session.state.currentSet?.scoreHome == 0)
        #expect(session.state.currentSet?.scoreAway == 0)
    }

    @Test func undoRestoresScoreRotationAndSubs() {
        let session = TestSupport.makeSession()
        TestSupport.startDefaultSet(session)
        let starter = session.config.home.regularPlayers[0]
        let sub = session.config.home.players.first { $0.jerseyNumber == 7 }!
        _ = session.substitute(team: .home, playerOut: starter.id, playerIn: sub.id)
        TestSupport.win(session, .away, rallies: 1)
        #expect(session.state.currentSet?.scoreAway == 1)
        #expect(session.undo().applied)
        #expect(session.state.currentSet?.scoreAway == 0)
        #expect(session.state.currentSet?.servingTeam == .home)
        #expect(session.undo().applied)
        #expect(session.state.currentSet?.subsUsedHome == 0)
        #expect(session.state.currentSet?.lineupHome.server == starter.id)
    }

    @Test func undoWinningRallyReopensSet() {
        let session = TestSupport.makeSession()
        TestSupport.startDefaultSet(session)
        TestSupport.win(session, .home, rallies: 25)
        #expect(session.state.phase == .setBreak)
        #expect(session.undo().applied)
        #expect(session.state.phase == .inPlay)
        #expect(session.state.currentSet?.scoreHome == 24)
        #expect(session.state.setsWonHome == 0)
    }

    @Test func csvContainsTimeoutOrderAndEvents() {
        let session = TestSupport.makeSession()
        TestSupport.startDefaultSet(session)
        TestSupport.win(session, .home, rallies: 2)
        _ = session.callTimeout(team: .home)
        let csv = ScoresheetExporter.csv(config: session.config, events: session.events)
        #expect(csv.contains("timeout"))
        #expect(csv.contains("2:0"))
        #expect(csv.contains("rallyWon"))
    }
}
