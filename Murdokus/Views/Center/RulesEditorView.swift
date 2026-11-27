//
//  RulesEditorView.swift
//  Murdokus
//

import SwiftUI

struct RulesEditorView: View {
    @Environment(GridEngine.self) private var engine
    @Environment(\.dismiss) private var dismiss

    private var isInterpreting: Bool {
        engine.rulesValidation == .interpreting
    }

    var body: some View {
        VStack(spacing: 12) {
            Text("Escribe las reglas del misterio")
                .font(.title)
                .multilineTextAlignment(.center)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    GroupBox("Reglas de sospechosos") {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Escribe una regla por línea e indica la letra del sospechoso. Puedes añadir reglas para la víctima.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)

                            TextEditor(text: Binding(
                                get: { engine.suspectRulesText },
                                set: { engine.updateSuspectRulesText($0) }
                            ))
                            .font(.body)
                            .frame(height: 110)
                            .disabled(isInterpreting)
                            .overlay(alignment: .topLeading) {
                                if engine.suspectRulesText.isEmpty {
                                    Text("A estaba junto a una planta\nB estaba al sur de C")
                                        .foregroundStyle(.tertiary)
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 8)
                                        .allowsHitTesting(false)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    GroupBox("Reglas generales (opcional)") {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Incluye condiciones del grupo o conteos, si los hay.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)

                            TextEditor(text: Binding(
                                get: { engine.generalRulesText },
                                set: { engine.updateGeneralRulesText($0) }
                            ))
                            .font(.body)
                            .frame(height: 90)
                            .disabled(isInterpreting)
                            .overlay(alignment: .topLeading) {
                                if engine.generalRulesText.isEmpty {
                                    Text("Ningún sospechoso estaba junto a una estantería")
                                        .foregroundStyle(.tertiary)
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 8)
                                        .allowsHitTesting(false)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)
            }
            .frame(maxHeight: .infinity)

            RulesValidationStatusView()
                .padding(.horizontal)

            VStack(spacing: 12) {
                Button("Interpretar y validar") {
                    Task { await engine.validateRules() }
                }
                .buttonStyle(.bordered)
                .disabled(isInterpreting)

                Button("Comenzar") {
                    engine.startGameWithRules()
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .disabled(engine.rulesValidation != .valid)

                Button("Cancelar") {
                    dismiss()
                }
                .buttonStyle(.bordered)
                .disabled(isInterpreting)
            }
        }
        .frame(minWidth: 360, minHeight: 520)
        .padding()
		.background(Color(NSColor.windowBackgroundColor))
        .interactiveDismissDisabled(isInterpreting)
    }
}

#Preview {
    RulesEditorView()
        .environment(GridEngine())
}
