import Testing
@testable import ShankioCore

struct SubstitutionLiberoTests {
    @Test func pairedSubstitutionReturnsToSameSlotAndCountsTwice() {
        let session = TestSupport.makeSession()
        TestSupport.startDefaultSet(session)
        let starter = session.config.home.regularPlayers[0]
        let sub = session.config.home.players.first { $0.jerseyNumber == 7 }!
        let slotBefore = session.state.currentSet?.lineupHome.zone(of: starter.id)

        #expect(session.substitute(team: .home, playerOut: starter.id, playerIn: sub.id).applied)
        #expect(session.state.currentSet?.subsUsedHome == 1)
        #expect(session.state.currentSet?.lineupHome.zone(of: sub.id) == slotBefore)

        let illegal = session.substitute(team: .home, playerOut: sub.id, playerIn: session.config.home.regularPlayers[1].id)
        #expect(!illegal.applied)

        #expect(session.substitute(team: .home, playerOut: sub.id, playerIn: starter.id).applied)
        #expect(session.state.currentSet?.subsUsedHome == 2)
        #expect(session.state.currentSet?.lineupHome.zone(of: starter.id) == slotBefore)
    }

    @Test func sixSubLimit() {
        let session = TestSupport.makeSession()
        TestSupport.startDefaultSet(session)
        let starter = session.config.home.regularPlayers[3]
        let sub = session.config.home.players.first { $0.jerseyNumber == 7 }!
        for i in 0..<6 {
            if i % 2 == 0 {
                #expect(session.substitute(team: .home, playerOut: starter.id, playerIn: sub.id).applied)
            } else {
                #expect(session.substitute(team: .home, playerOut: sub.id, playerIn: starter.id).applied)
            }
        }
        let blocked = session.substitute(team: .home, playerOut: starter.id, playerIn: sub.id)
        #expect(!blocked.applied)
        #expect(blocked.errors == [.substitutionLimitReached])
    }

    @Test func eightSubLimit() {
        let session = TestSupport.makeSession(preset: .fivbIndoorBO5_8Subs)
        TestSupport.startDefaultSet(session)
        let starter = session.config.home.regularPlayers[3]
        let sub = session.config.home.players.first { $0.jerseyNumber == 7 }!
        for i in 0..<8 {
            if i % 2 == 0 {
                #expect(session.substitute(team: .home, playerOut: starter.id, playerIn: sub.id).applied)
            } else {
                #expect(session.substitute(team: .home, playerOut: sub.id, playerIn: starter.id).applied)
            }
        }
        #expect(!session.substitute(team: .home, playerOut: starter.id, playerIn: sub.id).applied)
    }

    @Test func liberoBackRowOnlyAndDoesNotConsumeSubs() {
        let session = TestSupport.makeSession()
        TestSupport.startDefaultSet(session)
        let libero = session.config.home.liberos[0]
        let front = session.state.currentSet!.lineupHome.player(inZone: 4)
        let back = session.state.currentSet!.lineupHome.player(inZone: 5)

        #expect(!session.liberoReplace(team: .home, playerOut: front, playerIn: libero.id).applied)
        #expect(session.liberoReplace(team: .home, playerOut: back, playerIn: libero.id).applied)
        #expect(session.state.currentSet?.subsUsedHome == 0)
        #expect(session.state.currentSet?.liberoHome.onCourtLibero == libero.id)
        #expect(session.state.currentSet?.liberoHome.coveredPlayer == back)
    }

    @Test func liberoRallyGap() {
        let session = TestSupport.makeSession()
        TestSupport.startDefaultSet(session)
        let libero = session.config.home.liberos[0]
        let back = session.state.currentSet!.lineupHome.player(inZone: 6)
        #expect(session.liberoReplace(team: .home, playerOut: back, playerIn: libero.id).applied)
        let immediate = session.liberoReplace(team: .home, playerOut: libero.id, playerIn: back)
        #expect(!immediate.applied)
        TestSupport.win(session, .home, rallies: 1)
        #expect(session.liberoReplace(team: .home, playerOut: libero.id, playerIn: back).applied)
    }

    @Test func onlyOneLiberoOnCourt() {
        let session = TestSupport.makeSession()
        TestSupport.startDefaultSet(session)
        let libero1 = session.config.home.liberos[0]
        let libero2 = session.config.home.liberos[1]
        let back = session.state.currentSet!.lineupHome.player(inZone: 1)
        #expect(session.liberoReplace(team: .home, playerOut: back, playerIn: libero1.id).applied)
        TestSupport.win(session, .home, rallies: 1)
        let otherBack = session.state.currentSet!.lineupHome.player(inZone: 5)
        #expect(!session.liberoReplace(team: .home, playerOut: otherBack, playerIn: libero2.id).applied)
    }

    @Test func liberoLeavesFrontRowAfterRotation() {
        let session = TestSupport.makeSession()
        TestSupport.startDefaultSet(session)
        let libero = session.config.home.liberos[0]
        let zone5 = session.state.currentSet!.lineupHome.player(inZone: 5)
        #expect(session.liberoReplace(team: .home, playerOut: zone5, playerIn: libero.id).applied)
        TestSupport.win(session, .away, rallies: 1)
        #expect(session.state.currentSet?.lineupHome.zone(of: libero.id) == 5)
        TestSupport.win(session, .home, rallies: 1)
        #expect(session.state.currentSet?.liberoHome.onCourtLibero == nil)
        #expect(session.state.currentSet?.lineupHome.zone(of: zone5) == 4)
    }

    @Test func substitutingCaptainDefaultsToIncomingPlayer() {
        var session = TestSupport.makeSession()
        var config = session.config
        let captain = config.home.regularPlayers[0]
        config.home.staff.captainId = captain.id
        session = MatchSession(config: config)
        TestSupport.startDefaultSet(session)

        #expect(session.state.captain(for: .home) == captain.id)
        let incoming = session.config.home.players.first { $0.jerseyNumber == 7 }!
        #expect(session.substitute(team: .home, playerOut: captain.id, playerIn: incoming.id).applied)
        #expect(session.state.captain(for: .home) == incoming.id)
    }

    @Test func substitutingCaptainCanDesignateAnotherOnCourtPlayer() {
        var session = TestSupport.makeSession()
        var config = session.config
        let captain = config.home.regularPlayers[0]
        let other = config.home.regularPlayers[1]
        config.home.staff.captainId = captain.id
        session = MatchSession(config: config)
        TestSupport.startDefaultSet(session)

        let incoming = session.config.home.players.first { $0.jerseyNumber == 7 }!
        #expect(session.substitute(team: .home, playerOut: captain.id, playerIn: incoming.id, newCaptainId: other.id).applied)
        #expect(session.state.captain(for: .home) == other.id)

        session.undo()
        #expect(session.state.captain(for: .home) == captain.id)
    }

    @Test func teamCaptainBecomesGameCaptainWheneverOnCourt() {
        var session = TestSupport.makeSession()
        var config = session.config
        let captain = config.home.regularPlayers[0]
        let other = config.home.regularPlayers[1]
        config.home.staff.captainId = captain.id
        session = MatchSession(config: config)
        TestSupport.startDefaultSet(session)

        let incoming = session.config.home.players.first { $0.jerseyNumber == 7 }!
        #expect(session.substitute(team: .home, playerOut: captain.id, playerIn: incoming.id, newCaptainId: other.id).applied)
        #expect(session.state.captain(for: .home) == other.id)

        #expect(session.substitute(team: .home, playerOut: incoming.id, playerIn: captain.id).applied)
        #expect(session.state.captain(for: .home) == captain.id)
    }
}
