//
//  VictimFeedbackBannerView.swift
//  Murdokus
//

import SwiftUI

struct VictimFeedbackBannerView: View {
	/// The message to display in the banner.
	let message: String
	/// Whether the verification was correct.
	let isCorrect: Bool
	
	var body: some View {
		HStack(spacing: 8) {
			Image(systemName: isCorrect ? "checkmark.seal.fill" : "xmark.seal.fill")
				.foregroundStyle(isCorrect ? .green : .red)
			Text(message)
				.font(.headline)
				.bold()
		}
		.padding(.horizontal, 16)
		.padding(.vertical, 10)
		.background((isCorrect ? Color.green : Color.red).opacity(0.15))
		.clipShape(.rect(cornerRadius: 8))
		.frame(maxWidth: .infinity)
	}
}

#Preview {
	VStack(spacing: 12) {
		VictimFeedbackBannerView(message: "¡Correcto!", isCorrect: true)
		VictimFeedbackBannerView(message: "La solución no es correcta", isCorrect: false)
	}
	.padding()
}
