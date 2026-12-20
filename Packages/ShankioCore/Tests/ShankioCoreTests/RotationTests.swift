import Testing
@testable import ShankioCore

struct RotationTests {
    @Test func clockwiseRotationMovesZone2IntoServe() {
        let session = TestSupport.makeSession()
        let home = session.config.home
        let start = MatchFactory.startingLineup(for: home)
        TestSupport.startDefaultSet(session)
        #expect(session.state.currentSet?.lineupHome.server == start.slots[0])

        TestSupport.win(session, .away, rallies: 1)
        #expect(session.state.currentSet?.servingTeam == .away)
        #expect(session.state.currentSet?.lineupHome.server == start.slots[0])
        #expect(session.state.currentSet?.lineupAway.server == MatchFactory.startingLineup(for: session.config.away).slots[1])

        TestSupport.win(session, .home, rallies: 1)
        #expect(session.state.currentSet?.servingTeam == .home)
        #expect(session.state.currentSet?.lineupHome.server == start.slots[1])
        #expect(session.state.currentSet?.lineupHome.player(inZone: 6) == start.slots[0])
    }

    @Test func servingTeamDoesNotRotateOnPoint() {
        let session = TestSupport.makeSession()
        TestSupport.startDefaultSet(session)
        let server = session.state.currentSet?.lineupHome.server
        TestSupport.win(session, .home, rallies: 3)
        #expect(session.state.currentSet?.lineupHome.server == server)
        #expect(session.state.currentSet?.servingTeam == .home)
    }

    @Test func wrongServerWarningBlocksUntilIgnored() {
        let session = TestSupport.makeSession()
        TestSupport.startDefaultSet(session)
        let wrong = session.config.home.regularPlayers[2].id
        let blocked = session.awardRally(to: .home, confirmedServer: wrong, ignoreWarnings: false)
        #expect(!blocked.applied)
        #expect(!blocked.warnings.isEmpty)
        #expect(session.state.currentSet?.scoreHome == 0)

        let allowed = session.awardRally(to: .home, confirmedServer: wrong, ignoreWarnings: true)
        #expect(allowed.applied)
        #expect(session.state.currentSet?.scoreHome == 1)
    }

    @Test func indoorDecidingSetSideChangeAtEight() {
        let session = TestSupport.makeSession()
        for set in 1...4 {
            TestSupport.startDefaultSet(session)
            TestSupport.win(session, set % 2 == 1 ? .home : .away, rallies: 25)
            _ = session.acknowledgeSideChange()
        }
        TestSupport.startDefaultSet(session)
        TestSupport.win(session, .home, rallies: 8)
        #expect(session.state.pendingSideChange?.reason == .indoorDecidingEight)
        let sideBefore = session.state.currentSet?.homeCourtSide
        _ = session.acknowledgeSideChange()
        #expect(session.state.pendingSideChange == nil)
        #expect(session.state.currentSet?.homeCourtSide == sideBefore?.opposite)
    }

    @Test func beachDecidingSetSideChangeEveryFiveTotalPoints() {
        let session = TestSupport.makeSession(preset: .fivbBeachBO3)
        TestSupport.startDefaultSet(session)
        TestSupport.win(session, .home, rallies: 21)
        _ = session.acknowledgeSideChange()
        TestSupport.startDefaultSet(session)
        TestSupport.win(session, .away, rallies: 21)
        _ = session.acknowledgeSideChange()
        TestSupport.startDefaultSet(session)
        TestSupport.win(session, .home, rallies: 3)
        TestSupport.win(session, .away, rallies: 2)
        #expect(session.state.currentSet?.totalPoints == 5)
        #expect(session.state.pendingSideChange?.reason == .beachDecidingMultipleOfFive)
    }
}
