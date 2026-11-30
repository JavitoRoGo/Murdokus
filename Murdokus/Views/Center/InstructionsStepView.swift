//
//  InstructionsStepView.swift
//  Murdokus
//

import SwiftUI

struct InstructionsStepView: View {
    @Environment(GridEngine.self) private var engine
    @Environment(RulesEngine.self) private var rulesEngine

    @State private var showingRulesEditor = false
    @State private var isShowingLegacyAlert = false

    let onBack: () -> Void
    let onSave: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Text("Reglas del misterio")
                .font(.title)
                .multilineTextAlignment(.center)

            RulesValidationStatusView()
                .padding(.horizontal)

            VStack(spacing: 12) {
                Button("Atrás") {
                    onBack()
                }
                .buttonStyle(.bordered)

                Button("Guardar partida") {
                    onSave()
                }
                .buttonStyle(.bordered)

                Button {
                    if rulesEngine.rulesValidation == .valid {
                        engine.updateRules(parsed: rulesEngine.parsedRules, general: rulesEngine.generalParsedRules)
                        startGame()
                    } else {
                        showingRulesEditor = true
                    }
                } label: {
                    if rulesEngine.rulesValidation == .valid {
                        Text("Comenzar")
                            .font(.title)
                    } else {
                        Text("Añadir o corregir reglas")
                    }
                }
                .buttonStyle(.borderedProminent)

                Button("Comenzar sin reglas") {
                    isShowingLegacyAlert = true
                }
                .buttonStyle(.bordered)
            }
        }
        .sheet(isPresented: $showingRulesEditor) {
            RulesEditorView()
        }
        .alert("Comenzar sin reglas", isPresented: $isShowingLegacyAlert) {
            Button("Comenzar", role: .destructive) { startGame() }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("Puedes comenzar a jugar sin validar reglas.")
        }
    }

    /// Starts the game session, activating the suspect placement flow.
    private func startGame() {
        withAnimation {
            engine.activePaintColor = nil
            engine.handleTimer(.start)
            engine.showingSuspects = true
        }
    }
}

#Preview {
    InstructionsStepView(onBack: {}, onSave: {})
        .environment(GridEngine())
        .environment(RulesEngine())
}
