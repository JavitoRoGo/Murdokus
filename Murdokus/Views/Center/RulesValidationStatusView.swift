//
//  RulesValidationStatusView.swift
//  Murdokus
//

import SwiftUI

struct RulesValidationStatusView: View {
    @Environment(RulesEngine.self) private var rulesEngine

    var body: some View {
        GroupBox("Estado de las reglas") {
            VStack(alignment: .leading, spacing: 8) {
                switch rulesEngine.rulesValidation {
                case .none:
                    Text("Aún no hay reglas validadas.")
                        .font(.subheadline)
                case .interpreting:
                    ProgressView("Interpretando y comprobando las reglas…")
                        .frame(maxWidth: .infinity, alignment: .leading)
                case .valid:
                    Text("Las reglas son válidas y determinan una única casilla para la víctima.")
                        .font(.subheadline)
                case .ambiguous:
                    Text("Las reglas dejan varias casillas posibles para la víctima. Añade información para determinar una sola.")
                        .font(.subheadline)
                case .contradictory:
                    Text("Las reglas son contradictorias y no tienen solución.")
                        .font(.subheadline)
                case .invalid:
                    Text(rulesEngine.interpretationIssues.isEmpty
                         ? "No se pudo completar la validación de las reglas."
                         : "No se han podido interpretar todas las reglas.")
                        .font(.subheadline)
                    ForEach(rulesEngine.interpretationIssues.indices, id: \.self) { index in
                        Text(rulesEngine.interpretationIssues[index].message)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

#Preview {
    RulesValidationStatusView()
        .environment(RulesEngine())
}
