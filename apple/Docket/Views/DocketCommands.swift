import SwiftUI

/// Keyboard shortcuts, deliberately on CONTROL (not Command) to match the
/// terminal app's muscle memory: Ctrl+1…5 switch views, Ctrl+N new task.
/// On macOS these appear in the menu bar; iPad hardware keyboards get them
/// through the same command definitions. See the README for the full table
/// and the two known caveats (macOS Spaces shortcuts, Ctrl+N in text fields).
struct DocketCommands: Commands {
    let model: AppModel

    var body: some Commands {
        CommandGroup(after: .newItem) {
            Button("New Task") {
                model.startNewTask()
            }
            .keyboardShortcut("n", modifiers: .control)
        }

        CommandMenu("Go") {
            ForEach(Array(Perspective.allCases.enumerated()), id: \.element) { index, perspective in
                Button(perspective.title) {
                    model.perspective = perspective
                }
                .keyboardShortcut(
                    KeyEquivalent(Character("\(index + 1)")),
                    modifiers: .control
                )
            }
        }
    }
}
