//
//  ValidatedRulesView.swift
//  Murdokus
//

import SwiftUI

struct ValidatedRulesView: View {
	@Environment(RulesEngine.self) private var rulesEngine

	var body: some View {
		VStack(alignment: .leading, spacing: 8) {
			Text("Reglas validadas")
				.font(.headline)

			Text(rulesEngine.validatedRulesText)
				.frame(maxWidth: .infinity, minHeight: 120, alignment: .topLeading)
				.padding(12)
				.background {
					RoundedRectangle(cornerRadius: 8)
						.fill(.ultraThinMaterial)
				}
		}
		.padding(12)
		.background {
			RoundedRectangle(cornerRadius: 10)
				.fill(.ultraThinMaterial)
		}
	}
}

#Preview {
	ValidatedRulesView()
		.environment(RulesEngine())
}
