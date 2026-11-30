//
//  GridView.swift
//  Murdokus
//
//  Created by Javier Rodríguez Gómez on 19/10/2026.
//

import SwiftUI

struct GridView: View {
    @Environment(GridEngine.self) private var engine
    @Environment(SavedGamesStore.self) private var savedGamesStore

    var body: some View {
        VStack(spacing: 5) {
            if let savedGameTitle {
                Text(savedGameTitle)
                    .font(.largeTitle)
            }
            ScrollView([.horizontal, .vertical]) {
                if engine.rows == 0 || engine.columns == 0 {
                    ContentUnavailableView("Tablero vacío", systemImage: "square.grid.3x3.fill", description: Text("Elige el número de filas y columnas."))
                } else {
                    VStack(spacing: 16) {
                        if engine.isSolved, isGameSaved {
                            Button("Guardar tiempo") {
                                saveTime()
                            }
                            .buttonStyle(.bordered)
                        }
                        
                        if case .correct = engine.victimFeedback {
                            VictimFeedbackBannerView(message: "¡Correcto!", isCorrect: true)
                        } else if case .incorrect = engine.victimFeedback {
                            VStack(spacing: 8) {
                                VictimFeedbackBannerView(message: "La solución no es correcta", isCorrect: false)
                                Button("Reintentar") {
                                    engine.removeVictim()
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                        
                        TimerView()
                    }
                    Divider()
                    HStack(spacing: 20) {
                        VStack(spacing: 0) {
                            ForEach(0..<engine.rows, id: \.self) { row in
                                HStack(spacing: 0) {
                                    ForEach(0..<engine.columns, id: \.self) { col in
                                        CellView(cell: engine.cells[row][col], row: row, col: col)
                                            .onTapGesture {
                                                applyColorOrElementToCell(row: row, col: col)
                                            }
                                    }
                                }
                            }
                        }
                        
                        VStack(spacing: 5) {
                            Button("Deshacer") {
                                engine.handleIntent(.undo)
                            }
                            .buttonStyle(.bordered)
                            .disabled(engine.isSolved || engine.undoStack.isEmpty)
                            
                            TrashView()
                        }
                    }
                    .padding(20)
                }
            }
            .frame(minWidth: max(200, CGFloat(90 * engine.columns)))
        }
        .background(Color(NSColor.windowBackgroundColor))
    }

    private var savedGameTitle: String? {
        guard let savedGameID = engine.savedGameID else { return nil }
        return savedGamesStore.games.first(where: { $0.id == savedGameID })?.name
    }

    /// Indicates whether the current session corresponds to a previously saved game.
    private var isGameSaved: Bool {
        guard let savedGameID = engine.savedGameID else { return false }
        return savedGamesStore.games.contains { $0.id == savedGameID }
    }

    private func applyColorOrElementToCell(row: Int, col: Int) {
        if engine.selectedSuspect != nil {
            engine.handleIntent(.toggleSuspectCandidate(row: row, col: col))
            return
        }

		if let activeColor = engine.activePaintColor {
			engine.handleIntent(.changeColor(color: activeColor, row: row, col: col))
			return
		}
		
		if let activeObject = engine.activeObject {
			engine.handleIntent(.placeObject(object: activeObject, row: row, col: col))
		}
    }

    private func saveTime() {
        guard let savedGameID = engine.savedGameID,
              let game = savedGamesStore.games.first(where: { $0.id == savedGameID }) else { return }
        try? savedGamesStore.updateSolveTime(of: game, solveTime: engine.solvedTime ?? engine.elapsedTime)
    }
}

#Preview {
    GridView()
        .environment(GridEngine())
}
