//
//  RulesEngine.swift
//  Murdokus
//

import SwiftUI

enum RulesSnapshotError: LocalizedError {
	case duplicateSuspectRule(String)
	case invalidRuleLine(String)

	var errorDescription: String? {
		switch self {
		case .duplicateSuspectRule(let letter):
			"Solo puede haber una regla para el sospechoso \(letter)."
		case .invalidRuleLine(let line):
			"Cada regla debe empezar por la letra de un sospechoso: \(line)"
		}
	}
}

/// The engine responsible for the rules editing and validation subsystem of Murdokus.
///
/// `RulesEngine` owns the rule texts introduced by the player, the structured rules parsed
/// from them, and the validation state used to decide whether the victim of the puzzle has
/// a unique placement. It is injected independently into the rules-related SwiftUI views.
@MainActor
@Observable
final class RulesEngine {
	
	/// The text of the rules that refer to suspects.
	var suspectRulesText: String = ""
	
	/// The text of the general rules of the puzzle.
	var generalRulesText: String = ""
	
	/// The structured rules that were interpreted from the rules texts.
	var parsedRules: [GameRule] = []
	
	/// The general structured rules that were interpreted from the rules texts.
	var generalParsedRules: [GeneralRule] = []
	
	/// The validation state of the rules introduced by the player.
	var rulesValidation: RulesValidation = .none
	
	/// The issues found while interpreting the rules texts.
	var interpretationIssues: [RuleParseIssue] = []
	
	/// The interpreter used to convert the rules texts into structured rules.
	var ruleInterpreter: RuleInterpreter = DeterministicRuleParser()
	
	// MARK: - Updates
	
	/// Updates the suspect-rule text and clears validation derived from its previous value.
	///
	/// - Parameter text: The new text of the rules that refer to suspects.
	func updateSuspectRulesText(_ text: String) {
		guard suspectRulesText != text else { return }
		suspectRulesText = text
		invalidateRulesValidation()
	}
	
	/// Updates the general-rule text and clears validation derived from its previous value.
	///
	/// - Parameter text: The new text of the general rules of the puzzle.
	func updateGeneralRulesText(_ text: String) {
		guard generalRulesText != text else { return }
		generalRulesText = text
		invalidateRulesValidation()
	}
	
	/// Clears parsed rules and validation whenever either editor field changes.
	private func invalidateRulesValidation() {
		parsedRules = []
		generalParsedRules = []
		interpretationIssues = []
		rulesValidation = .none
	}
	
	// MARK: - Display
	
	/// The rules texts validated for the current puzzle, formatted for display.
	///
	/// The suspect and the general rules texts are trimmed and joined into a single
	/// string, so they can be rendered as one read-only text in the game session.
	///
	/// - Returns: The validated rules text, or an empty string when no rules were introduced.
	var validatedRulesText: String {
		var lines: [String] = []
		let suspectText = suspectRulesText.trimmingCharacters(in: .whitespacesAndNewlines)
		if !suspectText.isEmpty {
			lines.append(suspectText)
		}
		let generalText = generalRulesText.trimmingCharacters(in: .whitespacesAndNewlines)
		if !generalText.isEmpty {
			lines.append(generalText)
		}
		return lines.joined(separator: "\n")
	}

	// MARK: - Validation
	
	/// Validates the rules texts introduced by the player.
	///
	/// The suspect and the general rules texts are interpreted into structured rules, which
	/// are then solved to decide whether the victim of the puzzle has a unique placement.
	///
	/// - Parameter context: The board context used to resolve zones and elements while interpreting.
	func validateRules(context: BoardContext) async {
		let suspectText = suspectRulesText.trimmingCharacters(in: .whitespacesAndNewlines)
		let generalText = generalRulesText.trimmingCharacters(in: .whitespacesAndNewlines)
		let hasTexts = !suspectText.isEmpty || !generalText.isEmpty
		guard hasTexts, context.rows > 0, context.columns > 0, !context.suspects.isEmpty else {
			clearRules()
			return
		}
		rulesValidation = .interpreting
		parsedRules = []
		generalParsedRules = []
		interpretationIssues = []
		let interpreter = ruleInterpreter
		let validation = await Task.detached(priority: .userInitiated) {
			var rules: [GameRule] = []
			var generalRules: [GeneralRule] = []
			var issues: [RuleParseIssue] = []
			
			for text in [suspectText, generalText] where !text.isEmpty {
				do {
					let interpreted = try await interpreter.interpret(text: text, context: context)
					rules.append(contentsOf: interpreted.rules)
					generalRules.append(contentsOf: interpreted.generalRules)
					issues.append(contentsOf: interpreted.issues)
				} catch {
					issues.append(RuleParseIssue(kind: .unknownText, message: "No se pudo interpretar el texto de las reglas: \(text)"))
				}
			}
				if rules.contains(where: { $0.person.isVictim }) {
					issues.append(RuleParseIssue(kind: .unknownText, message: "Las reglas deben referirse a un sospechoso, no a la víctima."))
					rules.removeAll { $0.person.isVictim }
				}
			
			let result = await issues.isEmpty
			? PuzzleSolver.solve(context: context, rules: rules, generalRules: generalRules)
			: nil
			return (rules, generalRules, issues, result)
		}.value
		
		parsedRules = validation.0
		generalParsedRules = validation.1
		interpretationIssues = validation.2
		if !validation.2.isEmpty {
			rulesValidation = .invalid
			return
		}
		guard let result = validation.3 else {
			rulesValidation = .invalid
			return
		}
		switch result {
		case .uniqueVictim:
			rulesValidation = .valid
		case .multipleVictimCells:
			rulesValidation = .ambiguous
		case .noSolution:
			rulesValidation = .contradictory
		case .noRules:
			rulesValidation = .none
		case .tooComplex:
			rulesValidation = .invalid
		}
	}
	
	// MARK: - Session
	
	/// Clears the rules state of the current game session.
	func clearRules() {
		suspectRulesText = ""
		generalRulesText = ""
		parsedRules = []
		generalParsedRules = []
		interpretationIssues = []
		rulesValidation = .none
	}

	// MARK: - Restoration

	/// Builds the rules payload of the current game session.
	///
	/// - Returns: The rules payload, or `nil` when the player did not introduce any rule.
	func rulesSnapshot() throws -> SavedGameRules? {
		let generalText = generalRulesText.trimmingCharacters(in: .whitespacesAndNewlines)
		var suspectTexts: [String: String] = [:]
		let suspectParsedRules = parsedRules.filter { !$0.person.isVictim }

		for rawLine in suspectRulesText.components(separatedBy: .newlines) {
			let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
			guard !line.isEmpty else { continue }

			guard let token = line.split(whereSeparator: \.isWhitespace).first,
				  token.unicodeScalars.count == 1,
				  let scalar = token.unicodeScalars.first,
				  (65...90).contains(scalar.value) || (97...122).contains(scalar.value) else {
				throw RulesSnapshotError.invalidRuleLine(line)
			}

			let letter = token.uppercased()
			guard suspectTexts[letter] == nil else {
				throw RulesSnapshotError.duplicateSuspectRule(letter)
			}
			suspectTexts[letter] = line
		}

		guard !suspectTexts.isEmpty || !generalText.isEmpty else { return nil }
		return SavedGameRules(
			suspectRuleTexts: suspectTexts,
			generalRulesText: generalText,
			parsedRules: suspectParsedRules.isEmpty ? nil : suspectParsedRules,
			version: 1
		)
	}

	/// Restores the rules state from the rules of a saved game snapshot.
	///
	/// - Parameter snapshot: The snapshot holding the rules to restore, if any.
	func restoreRules(from snapshot: SavedGameSnapshot) {
		guard let rules = snapshot.rules else {
			clearRules()
			return
		}
		let suspectTexts: [(String, String)] = rules.suspectRuleTexts
			.map { ($0.key, $0.value) }
			.sorted { $0.0 < $1.0 }
		suspectRulesText = suspectTexts.map { $0.1 }.joined(separator: "\n")
		generalRulesText = rules.generalRulesText
		parsedRules = (rules.parsedRules ?? []).filter { !$0.person.isVictim }
		generalParsedRules = []
		interpretationIssues = []
		rulesValidation = .none
	}
}
