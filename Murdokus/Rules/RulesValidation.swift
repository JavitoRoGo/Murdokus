//
//  RulesValidation.swift
//  Murdokus
//

/// The validation states of the rules of a puzzle.
enum RulesValidation {

	/// The player has not introduced any rule yet.
	case none

	/// The rules are being interpreted.
	case interpreting

	/// The introduced rules are valid and the victim has a unique placement.
	case valid

	/// The introduced rules are valid but the victim is not unique.
	case ambiguous

	/// The introduced rules are contradictory.
	case contradictory

	/// The interpretation of the rules failed.
	case invalid
}
