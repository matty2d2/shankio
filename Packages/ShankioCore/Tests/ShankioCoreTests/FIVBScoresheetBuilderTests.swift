import Testing
@testable import ShankioCore

struct FIVBScoresheetBuilderTests {
    @Test func buildsTeamNamesAndSetScores() {
        let session = TestSupport.makeSession()
        TestSupport.startDefaultSet(session)
        TestSupport.win(session, .home, rallies: 25)

        let sheet = FIVBScoresheetBuilder.build(config: session.config, events: session.events)
        #expect(sheet.teamAName == session.config.home.name)
        #expect(sheet.teamBName == session.config.away.name)
        #expect(sheet.sets.count == 1)
        #expect(sheet.sets[0].pointsA == 25)
        #expect(sheet.setsWonA == 1)
        #expect(sheet.sets[0].pointsScoredA.count == 25)
    }

    @Test func recordsSubstitutionLine() {
        let session = TestSupport.makeSession()
        TestSupport.startDefaultSet(session)
        let starter = session.config.home.regularPlayers[0]
        let sub = session.config.home.players.first { $0.jerseyNumber == 7 }!
        #expect(session.substitute(team: .home, playerOut: starter.id, playerIn: sub.id).applied)

        let sheet = FIVBScoresheetBuilder.build(config: session.config, events: session.events)
        #expect(sheet.sets[0].subsA.count == 1)
        #expect(sheet.sets[0].subsA[0].playerIn == 7)
    }
}