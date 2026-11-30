//
//  VictimVerificationTests.swift
//  Murdokus
//

import Testing
import SwiftUI
@testable import Murdokus

@MainActor
@Suite("Pruebas de Verificación de Víctima")
struct VictimVerificationTests {
	let engine = GridEngine()
	
	// MARK: - Helper
	
	private func place(_ element: MurdokuElement, at row: Int, column: Int) {
		engine.handleIntent(.placeObject(
			object: MurdokuObject(name: element.rawValue, element: element),
			row: row,
			col: column
		))
	}
	
	private func placeSuspect(_ letter: String, at row: Int, column: Int) {
		let suspect = MurdokuObject(name: "Sospechoso \(letter)", element: .suspect, capitalLetter: letter)
		engine.handleIntent(.move(
			package: MurdokuTransferPackage(object: suspect, sourceRow: -1, sourceCol: -1),
			destinationRow: row,
			destinationCol: column
		))
	}
	
	private func placeVictim(at row: Int, column: Int) {
		let victim = MurdokuObject(name: "Víctima", element: .victim)
		engine.handleIntent(.move(
			package: MurdokuTransferPackage(object: victim, sourceRow: -1, sourceCol: -1),
			destinationRow: row,
			destinationCol: column
		))
	}
	
	// MARK: - Correct victim placement
	
	@Test("Víctima correcta: la partida se resuelve, el timer se detiene y se fija el tiempo")
	func correctVictimSolvesGame() {
		// Given: tablero 3×3 con un sospechoso y una silla
		engine.setupGameWith(rows: 3, columns: 3, suspectsNumber: 1, colors: 1)
		place(.chair, at: 0, column: 1)
		placeSuspect("A", at: 0, column: 1) // A está sobre la silla
		
		let rule = GameRule(
			person: .suspect("A"),
			target: .element(.chair),
			comparison: .equal,
			relation: .on
		)
		engine.updateRules(parsed: [rule], general: [])
		
		engine.handleTimer(.start)
		#expect(engine.isTimerRunning == true)
		
		// When: se coloca la víctima
		placeVictim(at: 2, column: 2)
		
		// Then: la partida está resuelta, el timer se detuvo y el feedback es correcto
		#expect(engine.isSolved == true)
		#expect(engine.isTimerRunning == false)
		#expect(engine.solvedTime == engine.elapsedTime)
		#expect(engine.victimFeedback == .correct)
	}
	
	@Test("Víctima correcta con regla de adyacencia se resuelve")
	func correctVictimWithAdjacencyRuleSolvesGame() {
		// Given: tablero 3×3 con un sospechoso y una planta adyacente
		engine.setupGameWith(rows: 3, columns: 3, suspectsNumber: 1, colors: 1)
		place(.plant, at: 0, column: 1)
		placeSuspect("A", at: 0, column: 0) // A está junto a la planta en (0,1)
		
		let rule = GameRule(
			person: .suspect("A"),
			target: .element(.plant),
			comparison: .equal,
			relation: .adjacentTo
		)
		engine.updateRules(parsed: [rule], general: [])
		
		// When: se coloca la víctima
		placeVictim(at: 2, column: 2)
		
		// Then: la partida está resuelta
		#expect(engine.isSolved == true)
		#expect(engine.victimFeedback == .correct)
	}
	
	// MARK: - Incorrect victim placement
	
	@Test("Víctima incorrecta: la partida no se resuelve, el feedback es incorrecto y el timer sigue")
	func incorrectVictimDoesNotSolveGame() {
		// Given: tablero 3×3 con un sospechoso y una silla, pero el sospechoso NO está sobre ella
		engine.setupGameWith(rows: 3, columns: 3, suspectsNumber: 1, colors: 1)
		place(.chair, at: 0, column: 1)
		placeSuspect("A", at: 0, column: 0) // A está en (0,0), la silla está en (0,1)
		
		let rule = GameRule(
			person: .suspect("A"),
			target: .element(.chair),
			comparison: .equal,
			relation: .on
		)
		engine.updateRules(parsed: [rule], general: [])
		
		engine.handleTimer(.start)
		#expect(engine.isTimerRunning == true)
		
		// When: se coloca la víctima
		placeVictim(at: 2, column: 2)
		
		// Then: la partida no está resuelta, el timer sigue y el feedback es incorrecto
		#expect(engine.isSolved == false)
		#expect(engine.isTimerRunning == true)
		#expect(engine.victimFeedback == .incorrect)
		#expect(engine.solvedTime == nil)
	}
	
	@Test("Víctima incorrecta permanece en el tablero para permitir reintentar")
	func incorrectVictimStaysOnBoardForRetry() {
		// Given
		engine.setupGameWith(rows: 3, columns: 3, suspectsNumber: 1, colors: 1)
		place(.chair, at: 0, column: 1)
		placeSuspect("A", at: 0, column: 0)
		
		let rule = GameRule(
			person: .suspect("A"),
			target: .element(.chair),
			comparison: .equal,
			relation: .on
		)
		engine.updateRules(parsed: [rule], general: [])
		
		// When: se coloca la víctima incorrectamente
		placeVictim(at: 2, column: 2)
		#expect(engine.isSolved == false)
		#expect(engine.cells[2][2].elements.contains { $0.element == .victim })
		
		// Then: el feedback se mantiene incorrecto hasta que se reintente
		#expect(engine.victimFeedback == .incorrect)
	}
	
	// MARK: - Victim before all suspects placed
	
	@Test("Víctima antes de colocar todos los sospechosos es rechazada")
	func victimBeforeAllSuspectsPlacedIsRejected() {
		// Given: tablero con 2 sospechosos, solo se coloca uno
		engine.setupGameWith(rows: 3, columns: 3, suspectsNumber: 2, colors: 1)
		placeSuspect("A", at: 0, column: 0)
		#expect(engine.allSuspectsPlaced == false)
		
		// When: se intenta colocar la víctima
		placeVictim(at: 2, column: 2)
		
		// Then: la víctima no se coloca y no se resuelve
		#expect(engine.isSolved == false)
		#expect(engine.victimFeedback == .incorrect)
		#expect(!engine.cells[2][2].elements.contains { $0.element == .victim })
	}
	
	// MARK: - Incorrect suspects but correct victim cell
	
	@Test("Sospechosos incorrectos pero víctima en la celda correcta: falla porque se evalúa toda la asignación")
	func incorrectSuspectsButCorrectVictimCellFails() {
		// Given: tablero 3×3 con 1 sospechoso y una planta
		engine.setupGameWith(rows: 3, columns: 3, suspectsNumber: 1, colors: 1)
		place(.plant, at: 0, column: 1)
		
		// Regla: A debe estar junto a la planta, pero colocamos A lejos de ella
		let ruleA = GameRule(
			person: .suspect("A"),
			target: .element(.plant),
			comparison: .equal,
			relation: .adjacentTo
		)
		engine.updateRules(parsed: [ruleA], general: [])
		
		// Colocamos A en (2,2), que NO es adyacente a la planta en (0,1)
		placeSuspect("A", at: 2, column: 2)
		#expect(engine.allSuspectsPlaced == true)
		
		// When: se coloca la víctima en una celda disponible (sin marcas X)
		placeVictim(at: 0, column: 0)
		
		// Then: falla porque la regla del sospechoso no se cumple
		#expect(engine.isSolved == false)
		#expect(engine.victimFeedback == .incorrect)
	}
	
	// MARK: - Retry
	
	@Test("Reintentar tras fallo elimina la víctima y limpia el feedback")
	func retryRemovesVictimAndClearsFeedback() {
		// Given
		engine.setupGameWith(rows: 3, columns: 3, suspectsNumber: 1, colors: 1)
		place(.chair, at: 0, column: 1)
		placeSuspect("A", at: 0, column: 0)
		
		let rule = GameRule(
			person: .suspect("A"),
			target: .element(.chair),
			comparison: .equal,
			relation: .on
		)
		engine.updateRules(parsed: [rule], general: [])
		
		// Colocamos la víctima incorrectamente
		placeVictim(at: 2, column: 2)
		#expect(engine.isSolved == false)
		#expect(engine.victimFeedback == .incorrect)
		#expect(engine.cells[2][2].elements.contains { $0.element == .victim })
		
		// When: se reintenta (elimina la víctima)
		engine.removeVictim()
		
		// Then: la víctima se eliminó y el feedback se limpió
		#expect(!engine.cells[2][2].elements.contains { $0.element == .victim })
		#expect(engine.victimFeedback == .none)
		#expect(engine.isSolved == false)
	}
	
	@Test("Tras reintentar se puede volver a colocar la víctima correctamente")
	func retryThenCorrectVictimSolvesGame() {
		// Given: reiniciamos y colocamos el sospechoso en la silla correctamente
		engine.resetGame()
		engine.setupGameWith(rows: 3, columns: 3, suspectsNumber: 1, colors: 1)
		place(.chair, at: 0, column: 1)
		placeSuspect("A", at: 0, column: 0)
		
		let rule = GameRule(
			person: .suspect("A"),
			target: .element(.chair),
			comparison: .equal,
			relation: .on
		)
		engine.updateRules(parsed: [rule], general: [])
		
		// Primer intento: víctima incorrecta (sospechoso no sobre silla)
		placeVictim(at: 2, column: 2)
		#expect(engine.isSolved == false)
		#expect(engine.victimFeedback == .incorrect)
		
		// Reintento: movemos el sospechoso a la silla y colocamos víctima otra vez
		engine.removeVictim()
		let suspectA = MurdokuObject(name: "Sospechoso A", element: .suspect, capitalLetter: "A")
		engine.handleIntent(.delete(package: MurdokuTransferPackage(object: suspectA, sourceRow: 0, sourceCol: 0)))
		placeSuspect("A", at: 0, column: 1)
		placeVictim(at: 2, column: 2)
		
		#expect(engine.isSolved == true)
		#expect(engine.victimFeedback == .correct)
	}
	
	// MARK: - No rules (legacy behavior)
	
	@Test("Sin reglas: comportamiento legacy, colocar la víctima resuelve la partida")
	func noRulesLegacyBehaviorSolvesGame() {
		// Given: tablero con un sospechoso, sin reglas definidas
		engine.setupGameWith(rows: 3, columns: 3, suspectsNumber: 1, colors: 1)
		placeSuspect("A", at: 0, column: 0)
		#expect(engine.parsedRules.isEmpty)
		
		// When: se coloca la víctima
		placeVictim(at: 2, column: 2)
		
		// Then: sin reglas, se resuelve (modo legacy)
		#expect(engine.isSolved == true)
		#expect(engine.victimFeedback == .correct)
		#expect(engine.isTimerRunning == false)
	}
}
