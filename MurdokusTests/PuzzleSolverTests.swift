//
//  PuzzleSolverTests.swift
//  Murdokus
//

import Testing
import Foundation
import SwiftUI

@testable import Murdokus

@MainActor
@Suite("Pruebas del Solver de Reglas")
struct PuzzleSolverTests {
	let engine = GridEngine()
	let rulesEngine = RulesEngine()
	
	// MARK: - Golden test
	
	@Test("El puzzle de referencia debe tener una víctima única")
	func referencePuzzleHasUniqueVictim() throws {
		// Given
		engine.setupGameWith(rows: 6, columns: 6, suspectsNumber: 5, colors: 3)
		engine.handleIntent(.placeObject(object: MurdokuObject(name: "Silla", element: .chair), row: 0, col: 3))
		engine.handleIntent(.placeObject(object: MurdokuObject(name: "Planta", element: .plant), row: 1, col: 1))
		engine.handleIntent(.placeObject(object: MurdokuObject(name: "Alfombra", element: .rug), row: 4, col: 1))
		engine.handleIntent(.placeObject(object: MurdokuObject(name: "Estantería", element: .bookshelf), row: 2, col: 3))
		engine.handleIntent(.changeColor(color: .red.opacity(0.3), row: 3, col: 4))
		engine.handleIntent(.changeColor(color: .blue.opacity(0.3), row: 2, col: 5))
		engine.handleIntent(.changeColor(color: .yellow.opacity(0.3), row: 0, col: 0))
		let context = BoardContextBuilder.context(from: engine)
		let interpreter = DeterministicRuleParser()
		var rules: [GameRule] = []
		var generalRules: [GeneralRule] = []
		for text in [
			"A estaba junto a una planta",
			"C estaba sobre una alfombra",
			"B estaba al sur de C",
			"D era la unica persona sentada en una silla",
			"E estaba en la zona roja",
			"La víctima estaba en la zona azul",
			"Ningún sospechoso estaba junto a una estantería",
		] {
			let interpreted = try interpreter.interpret(text: text, context: context)
			rules.append(contentsOf: interpreted.rules)
			generalRules.append(contentsOf: interpreted.generalRules)
		}
		
		// When
		let result = PuzzleSolver.solve(context: context, rules: rules, generalRules: generalRules)
		
		// Then
		var victimCell: CellKey?
		var placements: [String: CellKey] = [:]
		if case .uniqueVictim(let foundVictim, let foundPlacements) = result {
			victimCell = foundVictim
			placements = foundPlacements
		}
		#expect(victimCell == CellKey(row: 2, col: 5), "La víctima única debe estar en la fila 3, columna 6 (0-indexed (2,5)).")
		#expect(placements["A"] == CellKey(row: 1, col: 0))
		#expect(placements["B"] == CellKey(row: 5, col: 2))
		#expect(placements["C"] == CellKey(row: 4, col: 1))
		#expect(placements["D"] == CellKey(row: 0, col: 3))
		#expect(placements["E"] == CellKey(row: 3, col: 4))
	}
	
	@Test("La validación de la app debe aceptar el puzzle dorado con los dos campos")
	func referencePuzzleValidatesThroughGridEngine() async {
		engine.setupGameWith(rows: 6, columns: 6, suspectsNumber: 5, colors: 3)
		engine.handleIntent(.placeObject(object: MurdokuObject(name: "Silla", element: .chair), row: 0, col: 3))
		engine.handleIntent(.placeObject(object: MurdokuObject(name: "Planta", element: .plant), row: 1, col: 1))
		engine.handleIntent(.placeObject(object: MurdokuObject(name: "Alfombra", element: .rug), row: 4, col: 1))
		engine.handleIntent(.placeObject(object: MurdokuObject(name: "Estantería", element: .bookshelf), row: 2, col: 3))
		engine.handleIntent(.changeColor(color: .red.opacity(0.3), row: 3, col: 4))
		engine.handleIntent(.changeColor(color: .blue.opacity(0.3), row: 2, col: 5))
		engine.handleIntent(.changeColor(color: .yellow.opacity(0.3), row: 0, col: 0))
		rulesEngine.updateSuspectRulesText("""
			A estaba junto a una planta
			C estaba sobre una alfombra
			B estaba al sur de C
			D era la unica persona sentada en una silla
			E estaba en la zona roja
			La víctima estaba en la zona azul
			""")
		rulesEngine.updateGeneralRulesText("Ningún sospechoso estaba junto a una estantería")

		await rulesEngine.validateRules(context: BoardContextBuilder.context(from: engine))

		#expect(rulesEngine.rulesValidation == .valid)
		#expect(rulesEngine.interpretationIssues.isEmpty)
		#expect(rulesEngine.parsedRules.count == 6)
		#expect(rulesEngine.generalParsedRules.count == 2)
	}

	@Test("La composición de la captura del tablero deja una víctima única")
	func screenshotBoardRulesValidateAsUnique() async {
		engine.setupGameWith(rows: 6, columns: 6, suspectsNumber: 5, colors: 3)

		func place(_ element: MurdokuElement, at row: Int, _ column: Int) {
			engine.handleIntent(.placeObject(
				object: MurdokuObject(name: element.rawValue, element: element),
				row: row,
				col: column
			))
		}

		for (row, column) in [(0, 1), (0, 4), (0, 5), (1, 0), (2, 3), (2, 4)] {
			place(.bookshelf, at: row, column)
		}
		for (row, column) in [(0, 2), (5, 3)] {
			place(.plant, at: row, column)
		}
		for (row, column) in [(2, 1), (3, 0), (4, 0), (5, 2)] {
			place(.chair, at: row, column)
		}
		for (row, column) in [(1, 1), (1, 2), (1, 3), (1, 4), (1, 5), (3, 2), (4, 1), (4, 2), (4, 4)] {
			place(.rug, at: row, column)
		}
		for (row, column) in [(4, 5), (5, 0), (5, 4), (5, 5)] {
			place(.table, at: row, column)
		}

		let red = ZoneID.paletteColors[0]
		let blue = ZoneID.paletteColors[1]
		let yellow = ZoneID.paletteColors[2]
		for row in 0...1 {
			for column in 0..<6 {
				engine.handleIntent(.changeColor(color: red, row: row, col: column))
			}
		}
		for column in 0..<3 {
			engine.handleIntent(.changeColor(color: yellow, row: 2, col: column))
		}
		for column in 3..<5 {
			engine.handleIntent(.changeColor(color: red, row: 2, col: column))
		}
		engine.handleIntent(.changeColor(color: blue, row: 2, col: 5))
		for row in 3..<6 {
			for column in 0..<4 {
				engine.handleIntent(.changeColor(color: yellow, row: row, col: column))
			}
			for column in 4..<6 {
				engine.handleIntent(.changeColor(color: blue, row: row, col: column))
			}
		}

		rulesEngine.updateSuspectRulesText("""
			A estaba junto a una planta
			B estaba al sur de C
			C estaba sobre una alfombra
			D era la única persona sentada en una silla
			E estaba en la zona roja
			No estaba junto a una estantería
			""")
		await rulesEngine.validateRules(context: BoardContextBuilder.context(from: engine))

		#expect(rulesEngine.rulesValidation == .valid)
	}

	// MARK: - Performance
	
	@Test("El solver debe resolver el puzzle de referencia en menos de 50 ms")
	func referencePuzzleSolvesQuickly() throws {
		// Given
		engine.setupGameWith(rows: 6, columns: 6, suspectsNumber: 5, colors: 3)
		engine.handleIntent(.placeObject(object: MurdokuObject(name: "Silla", element: .chair), row: 0, col: 3))
		engine.handleIntent(.placeObject(object: MurdokuObject(name: "Planta", element: .plant), row: 1, col: 1))
		engine.handleIntent(.placeObject(object: MurdokuObject(name: "Alfombra", element: .rug), row: 4, col: 1))
		engine.handleIntent(.placeObject(object: MurdokuObject(name: "Estantería", element: .bookshelf), row: 2, col: 3))
		engine.handleIntent(.changeColor(color: .red.opacity(0.3), row: 3, col: 4))
		engine.handleIntent(.changeColor(color: .blue.opacity(0.3), row: 2, col: 5))
		engine.handleIntent(.changeColor(color: .yellow.opacity(0.3), row: 0, col: 0))
		let context = BoardContextBuilder.context(from: engine)
		let interpreter = DeterministicRuleParser()
		var rules: [GameRule] = []
		var generalRules: [GeneralRule] = []
		for text in [
			"A estaba junto a una planta",
			"C estaba sobre una alfombra",
			"B estaba al sur de C",
			"D era la unica persona sentada en una silla",
			"E estaba en la zona roja",
			"La víctima estaba en la zona azul",
			"Ningún sospechoso estaba junto a una estantería",
		] {
			let interpreted = try interpreter.interpret(text: text, context: context)
			rules.append(contentsOf: interpreted.rules)
			generalRules.append(contentsOf: interpreted.generalRules)
		}
		
		// When
		let start = Date()
		let result = PuzzleSolver.solve(context: context, rules: rules, generalRules: generalRules)
		let elapsed = Date().timeIntervalSince(start)
		
		// Then
		#expect(result != .noSolution)
		#expect(elapsed < 0.05, "El solver debe resolver el puzzle de referencia en menos de 50 ms (tardó \(elapsed) s).")
	}
	
	// MARK: - Solver outcomes
	
	@Test("Las reglas contradictorias no deben tener solución")
	func contradictoryRulesReturnNoSolution() {
		// Given
		let context = Self.context(rows: 3, columns: 3, zones: [], suspects: ["A", "B"])
		let rules = [
			GameRule(person: .suspect("A"), target: .person(.suspect("B")), comparison: .equal, relation: .southOf),
			GameRule(person: .suspect("B"), target: .person(.suspect("A")), comparison: .equal, relation: .southOf),
		]
		
		// When
		let result = PuzzleSolver.solve(context: context, rules: rules)
		
		// Then
		#expect(result == .noSolution)
	}
	
	@Test("Reglas insuficientes deben devolver varias celdas de víctima")
	func insufficientRulesReturnMultipleVictimCells() {
		// Given
		let red = ZoneID(index: 0, name: "rojo")
		let context = BoardContext(
			rows: 3,
			columns: 3,
			cells: [
				[
					BoardCell(elements: [], zone: red),
					BoardCell(elements: [], zone: red),
					BoardCell(elements: [], zone: nil),
				],
				[
					BoardCell(elements: [], zone: nil),
					BoardCell(elements: [], zone: nil),
					BoardCell(elements: [], zone: nil),
				],
				[
					BoardCell(elements: [], zone: nil),
					BoardCell(elements: [], zone: nil),
					BoardCell(elements: [], zone: nil),
				],
			],
			zones: [red],
			suspects: ["A"],
		)
		let rules = [
			GameRule(person: .victim, target: .zone(red), comparison: .equal, relation: .inZone),
		]
		
		// When
		let result = PuzzleSolver.solve(context: context, rules: rules)
		
		// Then
		switch result {
		case .multipleVictimCells(let cells):
			#expect(cells == Set([CellKey(row: 0, col: 0), CellKey(row: 0, col: 1)]))
			case .uniqueVictim:
				#expect(Bool(false), "La víctima no debe clasificarse como única.")
			case .noSolution, .noRules, .tooComplex:
				#expect(Bool(false))
		}
	}

	@Test("El límite de nodos excedido debe devolver tooComplex")
	func nodeLimitExceededReturnsTooComplex() {
		// Given
		let context = Self.context(rows: 2, columns: 2, zones: [], suspects: ["A"])
		let rules = [
			GameRule(person: .suspect("A"), target: .element(.chair), comparison: .equal, relation: .on),
		]
		
		// When
		let result = PuzzleSolver.solve(context: context, rules: rules, nodeLimit: 0)
		
		// Then
		#expect(result == .tooComplex)
	}
	
	@Test("Sin reglas el solver debe devolver noRules")
	func emptyRulesReturnNoRules() {
		// Given
		let context = Self.context(rows: 2, columns: 2, zones: [], suspects: ["A"])
		
		// When
		let result = PuzzleSolver.solve(context: context, rules: [])
		
		// Then
		#expect(result == .noRules)
	}

	@Test("El solver devuelve tooComplex cuando se cancela la búsqueda")
	func cancellationReturnsTooComplex() {
		let context = Self.context(rows: 2, columns: 2, zones: [], suspects: ["A"])
		let rule = GameRule(person: .suspect("A"), target: .zone(ZoneID(index: 0, name: "rojo")), comparison: .equal, relation: .inZone)

		let result = PuzzleSolver.solve(context: context, rules: [rule], isCancelled: { true })

		#expect(result == .tooComplex)
	}

	@Test("El solver devuelve tooComplex al agotar el límite temporal")
	func timeLimitReturnsTooComplex() {
		let context = Self.context(rows: 2, columns: 2, zones: [], suspects: ["A"])
		let rule = GameRule(person: .suspect("A"), target: .zone(ZoneID(index: 0, name: "rojo")), comparison: .equal, relation: .inZone)

		let result = PuzzleSolver.solve(context: context, rules: [rule], timeLimit: -1)

		#expect(result == .tooComplex)
	}

	@Test("Las reglas generales de zonas distintas y elementos prohibidos restringen la búsqueda")
	func generalRulesConstrainSearch() {
		let red = ZoneID(index: 0, name: "rojo")
		let allRedCells = (0..<3).map { _ in
			(0..<3).map { _ in BoardCell(elements: [], zone: red) }
		}
		let sameZoneContext = BoardContext(rows: 3, columns: 3, cells: allRedCells, zones: [red], suspects: ["A", "B"])
		#expect(PuzzleSolver.solve(context: sameZoneContext, rules: [], generalRules: [.allDistinctZones]) == .noSolution)

		let blockedBoard = [
			[BoardCell(elements: [], zone: nil), BoardCell(elements: [.chair], zone: nil), BoardCell(elements: [], zone: nil)],
			[BoardCell(elements: [.chair], zone: nil), BoardCell(elements: [.plant], zone: nil), BoardCell(elements: [.chair], zone: nil)],
			[BoardCell(elements: [], zone: nil), BoardCell(elements: [.chair], zone: nil), BoardCell(elements: [], zone: nil)],
		]
		let noAdjacentCellContext = BoardContext(rows: 3, columns: 3, cells: blockedBoard, zones: [], suspects: ["A"])
		#expect(PuzzleSolver.solve(
			context: noAdjacentCellContext,
			rules: [],
			generalRules: [.noneOfElements([.chair, .plant])]
		) == .noSolution)
	}
	
	// MARK: - Rule evaluation
	
	@Test("Una regla de adyacencia debe evaluarse correctamente")
	func personRuleEvaluatesAdjacency() {
		// Given
		let context = BoardContext(
			rows: 2,
			columns: 2,
			cells: [
				[
					BoardCell(elements: [.plant], zone: nil),
					BoardCell(elements: [], zone: nil),
				],
				[
					BoardCell(elements: [], zone: nil),
					BoardCell(elements: [], zone: nil),
				],
			],
			zones: [],
			suspects: ["A"],
		)
		let adjacentRule = GameRule(person: .suspect("A"), target: .element(.plant), comparison: .equal, relation: .adjacentTo)
		let assignment: [RulePerson: CellKey] = [.suspect("A"): CellKey(row: 0, col: 1)]
		
		// When / Then
		#expect(adjacentRule.isSatisfied(by: context, assignment: assignment))
		
		let negatedRule = GameRule(person: .suspect("A"), target: .element(.plant), comparison: .not, relation: .adjacentTo)
		#expect(!negatedRule.isSatisfied(by: context, assignment: assignment))
	}
	
	@Test("Una regla de posición relativa debe evaluarse correctamente")
	func personRuleEvaluatesRelativeRelation() {
		// Given
		let context = Self.context(rows: 3, columns: 3, zones: [], suspects: ["B", "C"])
		let relativeRule = GameRule(person: .suspect("B"), target: .person(.suspect("C")), comparison: .equal, relation: .southOf)
		
		// When / Then
		#expect(relativeRule.isSatisfied(by: context, assignment: [
			.suspect("B"): CellKey(row: 2, col: 0),
			.suspect("C"): CellKey(row: 1, col: 1),
		]))
		#expect(!relativeRule.isSatisfied(by: context, assignment: [
			.suspect("B"): CellKey(row: 0, col: 0),
			.suspect("C"): CellKey(row: 1, col: 1),
		]))
	}

	@Test("Las ocho direcciones relativas se evalúan correctamente")
	func allRelativeDirectionsAreEvaluated() {
		let context = Self.context(rows: 3, columns: 3, zones: [], suspects: ["B", "C"])
		let cases: [(RuleRelation, CellKey)] = [
			(.northOf, CellKey(row: 0, col: 1)),
			(.southOf, CellKey(row: 2, col: 1)),
			(.eastOf, CellKey(row: 1, col: 2)),
			(.westOf, CellKey(row: 1, col: 0)),
			(.northeastOf, CellKey(row: 0, col: 2)),
			(.northwestOf, CellKey(row: 0, col: 0)),
			(.southeastOf, CellKey(row: 2, col: 2)),
			(.southwestOf, CellKey(row: 2, col: 0)),
		]

		for (relation, cell) in cases {
			let rule = GameRule(person: .suspect("B"), target: .person(.suspect("C")), comparison: .equal, relation: relation)
			#expect(rule.isSatisfied(by: context, assignment: [
				.suspect("B"): cell,
				.suspect("C"): CellKey(row: 1, col: 1),
			]))
		}
	}
	
	@Test("Las comparaciones sobre relaciones binarias deben evaluarse correctamente")
	func binaryComparisonHoldsEvaluatesRelationalFacts() {
		// Given / When / Then
		// Una regla de relación binaria se reduce sobre el hecho: la comparación
		// se evalúa con el flag de satisfacción de la relación.
		#expect(RuleEvaluator.comparisonHolds(comparison: .equal, holds: true), "la relación debe cumplirse con igual")
		#expect(!RuleEvaluator.comparisonHolds(comparison: .equal, holds: false), "la relación no debe cumplirse con igual")
		#expect(!RuleEvaluator.comparisonHolds(comparison: .not, holds: true), "la relación no debe cumplirse con negación")
		#expect(RuleEvaluator.comparisonHolds(comparison: .not, holds: false), "la relación debe cumplirse con negación")
		#expect(RuleEvaluator.comparisonHolds(comparison: .atLeast, holds: true), "la relación debe cumplirse con al menos una ocurrencia")
		#expect(!RuleEvaluator.comparisonHolds(comparison: .atLeast, holds: false), "la relación no debe cumplirse con al menos una ocurrencia")
		#expect(RuleEvaluator.comparisonHolds(comparison: .atMost, holds: true), "la relación debe cumplirse con como máximo una ocurrencia")
		#expect(RuleEvaluator.comparisonHolds(comparison: .atMost, holds: false), "una única colocación no excede como máximo una ocurrencia")
	}
	
	@Test("Las reglas generales deben evaluarse correctamente")
	func generalRulesAreEvaluated() {
		// Given
		let red = ZoneID(index: 0, name: "rojo")
		let context = Self.context(rows: 2, columns: 3, zones: [red], suspects: ["A", "B"])
		
		// Contar dos sospechosos en la zona roja debe satisfacer el conteo.
		let countRule = GeneralRule.countInZone(red, 2, comparison: .equal)
		#expect(RuleEvaluator.isSatisfied([countRule], context: context, assignment: [
			.suspect("A"): CellKey(row: 0, col: 0),
			.suspect("B"): CellKey(row: 0, col: 1),
		]))
		#expect(!RuleEvaluator.isSatisfied([countRule], context: context, assignment: [
			.suspect("A"): CellKey(row: 0, col: 0),
		]))
		let notCountRule = GeneralRule.countInZone(red, 2, comparison: .not)
		#expect(!RuleEvaluator.isSatisfied([notCountRule], context: context, assignment: [
			.suspect("A"): CellKey(row: 0, col: 0),
			.suspect("B"): CellKey(row: 0, col: 1),
		]))
		#expect(RuleEvaluator.isSatisfied([notCountRule], context: context, assignment: [
			.suspect("A"): CellKey(row: 0, col: 0),
		]))
		
		// Contar dos sospechosos en la zona roja debe satisfacer el conteo con "al menos".
		let atLeastRule = GeneralRule.countInZone(red, 2, comparison: .atLeast)
		#expect(RuleEvaluator.isSatisfied([atLeastRule], context: context, assignment: [
			.suspect("A"): CellKey(row: 0, col: 0),
			.suspect("B"): CellKey(row: 0, col: 1),
		]))
		#expect(!RuleEvaluator.isSatisfied([atLeastRule], context: context, assignment: [
			.suspect("A"): CellKey(row: 0, col: 0),
		]))
		
		let threeSuspectsContext = Self.context(rows: 2, columns: 3, zones: [red], suspects: ["A", "B", "C"])
		#expect(RuleEvaluator.isSatisfied([atLeastRule], context: threeSuspectsContext, assignment: [
			.suspect("A"): CellKey(row: 0, col: 0),
			.suspect("B"): CellKey(row: 0, col: 1),
			.suspect("C"): CellKey(row: 0, col: 2),
		]))
		
		// Contar un sospechoso en la zona roja debe satisfacer el conteo con "como máximo".
		let atMostRule = GeneralRule.countInZone(red, 2, comparison: .atMost)
		#expect(RuleEvaluator.isSatisfied([atMostRule], context: context, assignment: [
			.suspect("A"): CellKey(row: 0, col: 0),
		]))
		#expect(RuleEvaluator.isSatisfied([atMostRule], context: context, assignment: [
			.suspect("A"): CellKey(row: 0, col: 0),
			.suspect("B"): CellKey(row: 0, col: 1),
		]))
		// Con tres sospechosos en la zona la regla con "como máximo" debe fallar.
		#expect(!RuleEvaluator.isSatisfied([atMostRule], context: threeSuspectsContext, assignment: [
			.suspect("A"): CellKey(row: 0, col: 0),
			.suspect("B"): CellKey(row: 0, col: 1),
			.suspect("C"): CellKey(row: 0, col: 2),
		]))
		
		// La regla de unicidad exige exactamente un ocupante en la silla.
		let uniqueContext = BoardContext(
			rows: 2,
			columns: 1,
			cells: [
				[BoardCell(elements: [.chair], zone: nil)],
				[BoardCell(elements: [], zone: nil)],
			],
			zones: [],
			suspects: ["A", "B"],
		)
		let uniqueRule = GeneralRule.uniqueOn(.chair)
		#expect(RuleEvaluator.isSatisfied([uniqueRule], context: uniqueContext, assignment: [
			.suspect("A"): CellKey(row: 0, col: 0),
			.suspect("B"): CellKey(row: 1, col: 0),
		]))
		#expect(!RuleEvaluator.isSatisfied([uniqueRule], context: uniqueContext, assignment: [
			.suspect("A"): CellKey(row: 0, col: 0),
			.suspect("B"): CellKey(row: 0, col: 0),
		]))
	}
	
	// MARK: - Helpers
	
	/// Builds a board context with the given dimensions, zones and suspects; every cell is empty.
	private static func context(rows: Int, columns: Int, zones: [ZoneID], suspects: [String]) -> BoardContext {
		var cells: [[BoardCell]] = []
		for row in 0..<rows {
			var boardRow: [BoardCell] = []
			for _ in 0..<columns {
				boardRow.append(BoardCell(elements: [], zone: zones.indices.contains(row) ? zones[row] : nil))
			}
			cells.append(boardRow)
		}
		return BoardContext(rows: rows, columns: columns, cells: cells, zones: zones, suspects: suspects)
	}
}
