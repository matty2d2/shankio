import Testing
@testable import ShankioCore

struct ScoringTests {
    @Test func rallyPointAdvancesScore() {
        let session = TestSupport.makeSession()
        TestSupport.startDefaultSet(session)
        TestSupport.win(session, .home, rallies: 1)
        #expect(session.state.currentSet?.scoreHome == 1)
        #expect(session.state.currentSet?.scoreAway == 0)
        #expect(session.state.currentSet?.servingTeam == .home)
    }

    @Test func setRequiresTwoPointLeadAt25() {
        let session = TestSupport.makeSession()
        TestSupport.startDefaultSet(session)
        TestSupport.win(session, .home, rallies: 24)
        TestSupport.win(session, .away, rallies: 24)
        #expect(session.state.currentSet?.scoreHome == 24)
        #expect(session.state.currentSet?.scoreAway == 24)
        TestSupport.win(session, .home, rallies: 1)
        #expect(session.state.phase == .inPlay)
        #expect(session.state.currentSet?.scoreHome == 25)
        TestSupport.win(session, .home, rallies: 1)
        #expect(session.state.setsWonHome == 1)
        #expect(session.state.phase == .setBreak)
        #expect(session.state.currentSet?.scoreHome == 26)
        #expect(session.state.currentSet?.scoreAway == 24)
    }

    @Test func decidingSetUsesFifteen() {
        let session = TestSupport.makeSession()
        for set in 1...4 {
            TestSupport.startDefaultSet(session, firstServer: set % 2 == 1 ? .home : .away)
            if set == 1 || set == 3 {
                TestSupport.win(session, .home, rallies: 25)
            } else {
                TestSupport.win(session, .away, rallies: 25)
            }
            if session.state.phase == .setBreak {
                _ = session.acknowledgeSideChange()
            }
        }
        #expect(session.state.setsWonHome == 2)
        #expect(session.state.setsWonAway == 2)
        TestSupport.startDefaultSet(session)
        TestSupport.win(session, .home, rallies: 14)
        TestSupport.win(session, .away, rallies: 14)
        TestSupport.win(session, .home, rallies: 1)
        #expect(session.state.phase == .inPlay)
        TestSupport.win(session, .home, rallies: 1)
        #expect(session.state.phase == .complete)
        #expect(session.state.winner == .home)
        #expect(session.state.currentSet?.scoreHome == 16)
    }

    @Test func beachSetEndsAt21() {
        let session = TestSupport.makeSession(preset: .fivbBeachBO3)
        TestSupport.startDefaultSet(session)
        TestSupport.win(session, .away, rallies: 21)
        #expect(session.state.setsWonAway == 1)
        #expect(session.state.currentSet?.scoreAway == 21)
    }

    @Test func scoreOverrideDoesNotRewriteRotation() {
        let session = TestSupport.makeSession()
        TestSupport.startDefaultSet(session)
        let serverBefore = session.state.currentSet?.lineupHome.server
        TestSupport.win(session, .away, rallies: 1)
        let awayServer = session.state.currentSet?.lineupAway.server
        let result = session.overrideScore(home: 5, away: 3, reason: "Referee correction")
        #expect(result.applied)
        #expect(session.state.currentSet?.scoreHome == 5)
        #expect(session.state.currentSet?.scoreAway == 3)
        #expect(session.state.currentSet?.lineupHome.server == serverBefore)
        #expect(session.state.currentSet?.lineupAway.server == awayServer)
        #expect(session.state.currentSet?.scoreWasOverridden == true)
    }

    @Test func eightSubsPresetAllowsEight() {
        let session = TestSupport.makeSession(preset: .fivbIndoorBO5_8Subs)
        TestSupport.startDefaultSet(session)
        #expect(session.config.preset.substitutionsPerSet == 8)
    }
}
