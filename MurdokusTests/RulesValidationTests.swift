//
//  RulesValidationTests.swift
//  Murdokus
//

import Testing
import SwiftUI
@testable import Murdokus

@MainActor
@Suite("Pruebas de la Validación de Reglas")
struct RulesValidationTests {
	let engine = GridEngine()

	// MARK: - Mocks

	private struct StubRuleInterpreter: RuleInterpreter, Sendable {
		var rules: [GameRule] = []
		var generalRules: [GeneralRule] = []
		var issues: [RuleParseIssue] = []

		func interpret(text: String, context: BoardContext) throws -> InterpretedRules {
			return InterpretedRules(rules: rules, generalRules: generalRules, issues: issues)
		}
	}

	/// Paints a cell with the color of the zone at the given palette index.
	///
	/// - Parameters:
	///   - zoneIndex: The palette index of the zone to paint.
	///   - row: The row index of the cell to paint.
	///   - col: The column index of the cell to paint.
	private func paintZone(_ zoneIndex: Int, atRow row: Int, col: Int) {
		let color = ZoneID.paletteColors[zoneIndex]
		engine.handleIntent(.changeColor(color: color, row: row, col: col))
	}

	@Test("Las reglas con una víctima única deben declararse válidas")
	func validRulesDeclareTheGameAsValid() async {
		// Given
		engine.setupGameWith(rows: 2, columns: 3, suspectsNumber: 1, colors: 1)
		paintZone(0, atRow: 0, col: 0)
		engine.suspectRulesText = "A estaba en la zona roja"
		engine.ruleInterpreter = StubRuleInterpreter(
			rules: [GameRule(person: .victim, target: .zone(ZoneID(index: 0, name: "rojo")), comparison: .equal, relation: .inZone)]
		)

		// When
		await engine.validateRules()

		// Then
		#expect(engine.rulesValidation == .valid)
	}

	@Test("Las reglas con varias posibles víctimas deben declararse ambiguas")
	func ambiguousRulesDeclareTheGameAsAmbiguous() async {
		// Given
		engine.setupGameWith(rows: 2, columns: 3, suspectsNumber: 1, colors: 1)
		paintZone(0, atRow: 0, col: 0)
		paintZone(0, atRow: 0, col: 1)
		engine.suspectRulesText = "A estaba en la zona roja"
		engine.ruleInterpreter = StubRuleInterpreter(
			rules: [GameRule(person: .victim, target: .zone(ZoneID(index: 0, name: "rojo")), comparison: .equal, relation: .inZone)]
		)

		// When
		await engine.validateRules()

		// Then
		#expect(engine.rulesValidation == .ambiguous)
	}

	@Test("Las reglas contradictorias deben declararse como inválidas de solución")
	func contradictoryRulesDeclareTheGameAsContradictory() async {
		// Given
		engine.setupGameWith(rows: 2, columns: 2, suspectsNumber: 2, colors: 1)
		engine.suspectRulesText = "A estaba junto a una planta"
		engine.ruleInterpreter = StubRuleInterpreter(
			rules: [
				GameRule(person: .suspect("A"), target: .person(.suspect("B")), comparison: .equal, relation: .southOf),
				GameRule(person: .suspect("B"), target: .person(.suspect("A")), comparison: .equal, relation: .southOf),
			]
		)

		// When
		await engine.validateRules()

		// Then
		#expect(engine.rulesValidation == .contradictory)
	}

	@Test("Las reglas con errores de interpretación deben declararse inválidas")
	func invalidRulesDeclareTheGameAsInvalid() async {
		// Given
		engine.setupGameWith(rows: 2, columns: 2, suspectsNumber: 1, colors: 1)
		engine.suspectRulesText = "A estaba junto a una planta"
		engine.ruleInterpreter = StubRuleInterpreter(
			issues: [RuleParseIssue(kind: .unknownText, message: "No se pudo interpretar la regla: \"xyz\"")]
		)

		// When
		await engine.validateRules()

		// Then
		#expect(engine.rulesValidation == .invalid)
		#expect(!engine.interpretationIssues.isEmpty)
	}

	@Test("startGameWithRules debe comenzar el juego solo cuando las reglas son válidas")
	func startGameWithRulesStartsOnlyWhenValid() async {
		// Given
		engine.setupGameWith(rows: 2, columns: 3, suspectsNumber: 1, colors: 1)
		paintZone(0, atRow: 0, col: 0)
		engine.suspectRulesText = "A estaba en la zona roja"
		engine.ruleInterpreter = StubRuleInterpreter(
			rules: [GameRule(person: .victim, target: .zone(ZoneID(index: 0, name: "rojo")), comparison: .equal, relation: .inZone)]
		)
		await engine.validateRules()

		// When
		engine.startGameWithRules()
		let startedWithValidRules = engine.showingSuspects

		// Then
		#expect(startedWithValidRules)

		engine.rulesValidation = .invalid
		engine.showingSuspects = false
		engine.startGameWithRules()
		#expect(engine.showingSuspects == false)
	}

	@Test("setupGameWith debe limpiar las reglas al reconfigurar el juego")
	func setupGameWithClearsTheRules() {
		// Given
		engine.suspectRulesText = "A estaba junto a una planta"
		engine.generalRulesText = "Había exactamente dos personas en la zona roja"
		engine.rulesValidation = .valid

		// When
		engine.setupGameWith(rows: 3, columns: 3, suspectsNumber: 2, colors: 1)

		// Then
		#expect(engine.suspectRulesText.isEmpty)
		#expect(engine.generalRulesText.isEmpty)
		#expect(engine.rulesValidation == .none)
	}

	@Test("Editar cualquiera de los campos invalida el resultado anterior")
	func editingRuleTextInvalidatesValidation() {
		engine.suspectRulesText = "A estaba junto a una planta"
		engine.generalRulesText = "Ningún sospechoso estaba junto a una ventana"
		engine.parsedRules = [GameRule(person: .suspect("A"), target: .element(.plant), comparison: .equal, relation: .adjacentTo)]
		engine.rulesValidation = .valid

		engine.updateGeneralRulesText("Ningún sospechoso estaba junto a una estantería")

		#expect(engine.rulesValidation == .none)
		#expect(engine.parsedRules.isEmpty)
	}
}
