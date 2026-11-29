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
    let rulesEngine = RulesEngine()

    private struct StubRuleInterpreter: RuleInterpreter, Sendable {
        var rules: [GameRule] = []
        var generalRules: [GeneralRule] = []
        var issues: [RuleParseIssue] = []

        func interpret(text: String, context: BoardContext) throws -> InterpretedRules {
            InterpretedRules(rules: rules, generalRules: generalRules, issues: issues)
        }
    }

    private func paintZone(_ zoneIndex: Int, atRow row: Int, col: Int) {
        engine.handleIntent(.changeColor(color: ZoneID.paletteColors[zoneIndex], row: row, col: col))
    }

    private func validateRules() async {
        await rulesEngine.validateRules(context: BoardContextBuilder.context(from: engine))
    }

    @Test("Las reglas con una víctima única deben declararse válidas")
    func validRulesDeclareTheGameAsValid() async {
        engine.setupGameWith(rows: 2, columns: 2, suspectsNumber: 1, colors: 1)
        paintZone(0, atRow: 0, col: 0)
        rulesEngine.updateSuspectRulesText("A estaba en la zona roja")
        rulesEngine.ruleInterpreter = StubRuleInterpreter(
            rules: [GameRule(person: .suspect("A"), target: .zone(ZoneID(index: 0, name: "rojo")), comparison: .equal, relation: .inZone)]
        )

        await validateRules()

        #expect(rulesEngine.rulesValidation == .valid)
    }

    @Test("Las reglas con varias posibles víctimas deben declararse ambiguas")
    func ambiguousRulesDeclareTheGameAsAmbiguous() async {
        engine.setupGameWith(rows: 2, columns: 3, suspectsNumber: 1, colors: 1)
        paintZone(0, atRow: 0, col: 0)
        paintZone(0, atRow: 0, col: 1)
        rulesEngine.updateSuspectRulesText("A estaba en la zona roja")
        rulesEngine.ruleInterpreter = StubRuleInterpreter(
            rules: [GameRule(person: .suspect("A"), target: .zone(ZoneID(index: 0, name: "rojo")), comparison: .equal, relation: .inZone)]
        )

        await validateRules()

        #expect(rulesEngine.rulesValidation == .ambiguous)
    }

    @Test("Las reglas contradictorias deben declararse como inválidas de solución")
    func contradictoryRulesDeclareTheGameAsContradictory() async {
        engine.setupGameWith(rows: 2, columns: 2, suspectsNumber: 2, colors: 1)
        rulesEngine.updateSuspectRulesText("A estaba junto a una planta")
        rulesEngine.ruleInterpreter = StubRuleInterpreter(rules: [
            GameRule(person: .suspect("A"), target: .person(.suspect("B")), comparison: .equal, relation: .southOf),
            GameRule(person: .suspect("B"), target: .person(.suspect("A")), comparison: .equal, relation: .southOf),
        ])

        await validateRules()

        #expect(rulesEngine.rulesValidation == .contradictory)
    }

    @Test("Los errores de interpretación deben invalidar las reglas")
    func invalidRulesDeclareTheGameAsInvalid() async {
        engine.setupGameWith(rows: 2, columns: 2, suspectsNumber: 1, colors: 1)
        rulesEngine.updateSuspectRulesText("A estaba junto a una planta")
        rulesEngine.ruleInterpreter = StubRuleInterpreter(
            issues: [RuleParseIssue(kind: .unknownText, message: "No se pudo interpretar la regla: xyz")]
        )

        await validateRules()

        #expect(rulesEngine.rulesValidation == .invalid)
        #expect(!rulesEngine.interpretationIssues.isEmpty)
    }

    @Test("RulesEngine rechaza reglas de víctima emitidas por un intérprete")
    func victimSubjectRulesFromInterpreterAreRejected() async {
        engine.setupGameWith(rows: 2, columns: 2, suspectsNumber: 1, colors: 1)
        rulesEngine.updateSuspectRulesText("A estaba en la zona roja")
        rulesEngine.ruleInterpreter = StubRuleInterpreter(
            rules: [GameRule(person: .victim, target: .zone(ZoneID(index: 0, name: "rojo")), comparison: .equal, relation: .inZone)]
        )

        await validateRules()

        #expect(rulesEngine.rulesValidation == .invalid)
        #expect(rulesEngine.parsedRules.isEmpty)
        #expect(rulesEngine.interpretationIssues.contains { $0.kind == .unknownText })
    }

    @Test("Limpiar RulesEngine reinicia sus reglas sin depender de GridEngine")
    func clearRulesResetsRulesStateIndependently() {
        rulesEngine.updateSuspectRulesText("A estaba junto a una planta")
        rulesEngine.updateGeneralRulesText("Ningún sospechoso estaba junto a una ventana")
        rulesEngine.rulesValidation = .valid
        rulesEngine.parsedRules = [
            GameRule(person: .suspect("A"), target: .element(.plant), comparison: .equal, relation: .adjacentTo)
        ]

        rulesEngine.clearRules()

        #expect(rulesEngine.suspectRulesText.isEmpty)
        #expect(rulesEngine.generalRulesText.isEmpty)
        #expect(rulesEngine.rulesValidation == .none)
        #expect(rulesEngine.parsedRules.isEmpty)
    }

    @Test("Editar cualquiera de los campos invalida el resultado anterior")
    func editingRuleTextInvalidatesValidation() {
        rulesEngine.updateSuspectRulesText("A estaba junto a una planta")
        rulesEngine.updateGeneralRulesText("Ningún sospechoso estaba junto a una ventana")
        rulesEngine.parsedRules = [
            GameRule(person: .suspect("A"), target: .element(.plant), comparison: .equal, relation: .adjacentTo)
        ]
        rulesEngine.rulesValidation = .valid

        rulesEngine.updateGeneralRulesText("Ningún sospechoso estaba junto a una estantería")

        #expect(rulesEngine.rulesValidation == .none)
        #expect(rulesEngine.parsedRules.isEmpty)
    }

    @Test("El texto de las reglas validadas une las reglas de sospechosos y las generales")
    func validatedRulesTextJoinsSuspectAndGeneralRules() {
        rulesEngine.updateSuspectRulesText("A estaba junto a una planta")
        rulesEngine.updateGeneralRulesText("Ningún sospechoso estaba junto a una estantería")

        #expect(rulesEngine.validatedRulesText == "A estaba junto a una planta\nNingún sospechoso estaba junto a una estantería")
    }

    @Test("El texto de las reglas validadas está vacío cuando no se introducen reglas")
    func validatedRulesTextIsEmptyWhenNoRulesAreDeclared() {
        #expect(rulesEngine.validatedRulesText.isEmpty)
    }
}
