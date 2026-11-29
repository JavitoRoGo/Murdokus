//
//  RulesPersistenceTests.swift
//  Murdokus
//

import Testing
import SwiftData
import Foundation
@testable import Murdokus

@MainActor
@Suite("Pruebas de Persistencia de Reglas", .serialized)
struct RulesPersistenceTests {
	private let store: SavedGamesStore

	init() {
		let modelConfiguration = ModelConfiguration(isStoredInMemoryOnly: true)
		let modelContainer = try! ModelContainer(for: SavedGame.self, configurations: modelConfiguration)
		let modelContext = ModelContext(modelContainer)
		store = SavedGamesStore(modelContext: modelContext)
	}

	private struct StubRuleInterpreter: RuleInterpreter, Sendable {
		/// The suspect texts that should be interpreted as person-scoped rules.
		var suspectTexts: Set<String> = []
		/// The person-scoped rules returned for the suspect texts.
		var rules: [GameRule] = []
		/// The general rules returned for the general texts.
		var generalRules: [GeneralRule] = []
		/// The issues reported for the interpreted texts.
		var issues: [RuleParseIssue] = []

		func interpret(text: String, context: BoardContext) throws -> InterpretedRules {
			if suspectTexts.contains(text) {
				return InterpretedRules(rules: rules, generalRules: [], issues: issues)
			}
			return InterpretedRules(rules: [], generalRules: generalRules, issues: issues)
		}
	}

	@Test("El snapshot con reglas debe conservar su contenido al codificar y decodificar")
	func snapshotWithRulesRoundTripsRules() throws {
		// Given
		let rules = SavedGameRules(
			suspectRuleTexts: ["A": "A estaba junto a una planta"],
			generalRulesText: "Ningún sospechoso estaba junto a una ventana",
			parsedRules: [GameRule(person: .suspect("A"), target: .element(.plant), comparison: .equal, relation: .adjacentTo)],
			version: 1
		)
		var snapshot = SavedGameSnapshot(rows: 2, columns: 2, colors: 1, suspectsNumber: 1, cells: [[SavedGameCell(color: SavedGameColor(red: 0.5, green: 0.5, blue: 0.5, opacity: 1))]])
		snapshot.rules = rules

		// When
		let data = try SavedGameSnapshot.encode(snapshot)
		let decoded = try SavedGameSnapshot.decode(from: data)

		// Then
		#expect(decoded.rules?.suspectRuleTexts == ["A": "A estaba junto a una planta"])
		#expect(decoded.rules?.generalRulesText == "Ningún sospechoso estaba junto a una ventana")
		#expect(decoded.rules?.parsedRules == [GameRule(person: .suspect("A"), target: .element(.plant), comparison: .equal, relation: .adjacentTo)])
		#expect(decoded.rules?.version == 1)
	}

	@Test("Los snapshots antiguos ignoran campos de reglas retirados")
	func olderRulesDataIgnoresRetiredRuleFields() throws {
		let data = Data(#"{"suspectRuleTexts":{"A":"A estaba junto a una planta"},"victimRuleTexts":["La víctima estaba en una zona roja"],"generalRulesText":"","parsedRules":null,"version":1}"#.utf8)

		let decoded = try JSONDecoder().decode(SavedGameRules.self, from: data)

		#expect(decoded.suspectRuleTexts == ["A": "A estaba junto a una planta"])
	}

	@Test("Un snapshot sin reglas debe decodificar con reglas nulas")
	func snapshotWithoutRulesDecodesToNilRules() throws {
		// Given
		let snapshot = SavedGameSnapshot(rows: 2, columns: 2, colors: 1, suspectsNumber: 1, cells: [[SavedGameCell(color: SavedGameColor(red: 0.5, green: 0.5, blue: 0.5, opacity: 1))]])

		// When
		let decoded = try SavedGameSnapshot.decode(from: try SavedGameSnapshot.encode(snapshot))

		// Then
		#expect(decoded.rules == nil)
	}

	@Test("Guardar y cargar una partida con reglas debe restaurar los textos y las reglas interpretadas")
	func savingGameWithRulesRestoresTextsAndParsedRules() async throws {
		// Given
		let engine = GridEngine()
		engine.setupGameWith(rows: 2, columns: 3, suspectsNumber: 1, colors: 1)
		engine.handleIntent(.changeColor(color: ZoneID.paletteColors[0], row: 0, col: 0))
		let rulesEngine = RulesEngine()
		rulesEngine.ruleInterpreter = StubRuleInterpreter(suspectTexts: ["A estaba en la zona roja"], rules: [
			GameRule(person: .suspect("A"), target: .zone(ZoneID(index: 0, name: "rojo")), comparison: .equal, relation: .inZone)
		])
		rulesEngine.updateSuspectRulesText("A estaba en la zona roja")
		rulesEngine.updateGeneralRulesText("Ningún sospechoso estaba junto a una ventana")
		await rulesEngine.validateRules(context: BoardContextBuilder.context(from: engine))
		var snapshot = engine.boardSnapshot()
		snapshot.rules = try rulesEngine.rulesSnapshot()
		let data = try SavedGameSnapshot.encode(snapshot)
		let decoded = try SavedGameSnapshot.decode(from: data)

		// When
		rulesEngine.restoreRules(from: decoded)

		// Then
		#expect(rulesEngine.suspectRulesText == "A estaba en la zona roja")
		#expect(rulesEngine.generalRulesText == "Ningún sospechoso estaba junto a una ventana")
		#expect(rulesEngine.parsedRules.count == 1)
		#expect(rulesEngine.rulesValidation == .none)

		// And: the restored rules can be validated again.
		await rulesEngine.validateRules(context: BoardContextBuilder.context(from: engine))
		#expect(!rulesEngine.parsedRules.isEmpty)
	}

	@Test("Cargar una partida sin reglas debe restaurar el modo legacy")
	func loadingGameWithoutRulesRestoresLegacyMode() {
		// Given
		let engine = GridEngine()
		engine.setupGameWith(rows: 2, columns: 2, suspectsNumber: 1, colors: 1)
		let rulesEngine = RulesEngine()
		rulesEngine.updateSuspectRulesText("A estaba junto a una planta")
		rulesEngine.clearRules()

		let snapshot = SavedGameSnapshot(rows: 2, columns: 2, colors: 1, suspectsNumber: 1, cells: [[SavedGameCell(color: SavedGameColor(red: 0.5, green: 0.5, blue: 0.5, opacity: 1))]])

		// When
		rulesEngine.restoreRules(from: snapshot)

		// Then
		#expect(rulesEngine.suspectRulesText.isEmpty)
		#expect(rulesEngine.generalRulesText.isEmpty)
		#expect(rulesEngine.parsedRules.isEmpty)
		#expect(rulesEngine.rulesValidation == .none)
	}

	@Test("La misma disposición con textos de reglas distintos debe crear configuraciones separadas")
	func sameDispositionWithDifferentRulesIsNotADuplicate() throws {
		let board = SavedGameSnapshot(
			rows: 2,
			columns: 2,
			colors: 1,
			suspectsNumber: 2,
			cells: [[SavedGameCell(color: SavedGameColor(red: 0.5, green: 0.5, blue: 0.5, opacity: 1))]]
		)
		var firstSnapshot = board
		firstSnapshot.rules = SavedGameRules(suspectRuleTexts: ["A": "A estaba junto a una planta"])
		var secondSnapshot = board
		secondSnapshot.rules = SavedGameRules(suspectRuleTexts: ["A": "A estaba junto a una silla"])

		let firstGame = SavedGame()
		firstGame.name = "Partida 1"
		firstGame.rows = board.rows
		firstGame.columns = board.columns
		firstGame.colors = board.colors
		firstGame.suspectsNumber = board.suspectsNumber
		firstGame.boardData = try SavedGameSnapshot.encode(firstSnapshot)
		_ = try store.save(firstGame)

		let secondGame = SavedGame()
		secondGame.name = "Partida 2"
		secondGame.rows = board.rows
		secondGame.columns = board.columns
		secondGame.colors = board.colors
		secondGame.suspectsNumber = board.suspectsNumber
		secondGame.boardData = try SavedGameSnapshot.encode(secondSnapshot)

		_ = try store.save(secondGame)

		#expect(store.games.count == 2)
	}

	@Test("La misma disposición y los mismos textos actualizan la configuración aunque difiera el parseo")
	func sameAuthoredRulesUpdateExistingConfiguration() throws {
		let board = SavedGameSnapshot(
			rows: 2,
			columns: 2,
			colors: 1,
			suspectsNumber: 2,
			cells: [[SavedGameCell(color: SavedGameColor(red: 0.5, green: 0.5, blue: 0.5, opacity: 1))]]
		)
		var firstSnapshot = board
		firstSnapshot.rules = SavedGameRules(
			suspectRuleTexts: ["A": "A estaba junto a una planta"],
			parsedRules: [.init(person: .suspect("A"), target: .element(.plant), comparison: .equal, relation: .adjacentTo)]
		)
		var secondSnapshot = board
		secondSnapshot.rules = SavedGameRules(
			suspectRuleTexts: ["A": "A estaba junto a una planta"],
			parsedRules: [.init(person: .suspect("A"), target: .element(.rug), comparison: .equal, relation: .adjacentTo)]
		)

		let original = SavedGame()
		original.name = "Partida original"
		original.rows = board.rows
		original.columns = board.columns
		original.colors = board.colors
		original.suspectsNumber = board.suspectsNumber
		original.boardData = try SavedGameSnapshot.encode(firstSnapshot)
		_ = try store.save(original)

		let update = SavedGame()
		update.name = "Partida actualizada"
		update.rows = board.rows
		update.columns = board.columns
		update.colors = board.colors
		update.suspectsNumber = board.suspectsNumber
		update.boardData = try SavedGameSnapshot.encode(secondSnapshot)

		_ = try store.save(update)

		#expect(store.games.count == 1)
		#expect(store.games.first?.name == "Partida actualizada")
	}

	@Test("Una regla duplicada para el mismo sospechoso se rechaza en vez de sobrescribirse")
	func duplicateSuspectRuleIsRejected() {
		let rulesEngine = RulesEngine()
		rulesEngine.updateSuspectRulesText("A estaba junto a una planta\na estaba al sur de B")

		#expect(throws: RulesSnapshotError.self) {
			try rulesEngine.rulesSnapshot()
		}
	}

	@Test("El snapshot conserva las reglas de sospechosos y rechaza sujetos no admitidos")
	func rulesSnapshotPreservesSuspectRulesAndRejectsOtherSubjects() throws {
		let rulesEngine = RulesEngine()
		rulesEngine.updateSuspectRulesText("A estaba junto a una planta\nB estaba junto a una silla")

		let rules = try #require(try rulesEngine.rulesSnapshot())
		#expect(rules.suspectRuleTexts == [
			"A": "A estaba junto a una planta",
			"B": "B estaba junto a una silla",
		])

		rulesEngine.updateSuspectRulesText("La víctima estaba en la zona roja")
		#expect(throws: RulesSnapshotError.self) {
			try rulesEngine.rulesSnapshot()
		}
	}

	@Test("La restauración descarta reglas antiguas cuyo sujeto era la víctima")
	func restoreDropsRetiredVictimSubjectRules() {
		let retiredRule = GameRule(person: .victim, target: .zone(ZoneID(index: 0, name: "rojo")), comparison: .equal, relation: .inZone)
		let rules = SavedGameRules(parsedRules: [retiredRule])
		let snapshot = SavedGameSnapshot(
			rows: 2,
			columns: 2,
			colors: 1,
			suspectsNumber: 1,
			cells: [[SavedGameCell(color: SavedGameColor(red: 0.5, green: 0.5, blue: 0.5, opacity: 1))]],
			rules: rules
		)
		let rulesEngine = RulesEngine()

		rulesEngine.restoreRules(from: snapshot)

		#expect(rulesEngine.parsedRules.isEmpty)
	}

	@Test("Las reglas solo dentro del snapshot usan valores predeterminados")
	func ruleSnapshotFieldsHaveDefaults() {
		let game = SavedGame()
		let snapshot = SavedGameSnapshot(rows: 2, columns: 2, colors: 1, suspectsNumber: 2, cells: [[SavedGameCell(color: SavedGameColor(red: 0.5, green: 0.5, blue: 0.5, opacity: 1))]])
		let rules = SavedGameRules()

		#expect(game.boardData == nil)
		#expect(snapshot.rules == nil)
		#expect(rules.suspectRuleTexts.isEmpty)
		#expect(rules.generalRulesText.isEmpty)
		#expect(rules.parsedRules == nil)
		#expect(rules.version == 1)
	}
}
