import SwiftUI

/// Single simple layout shared by all three form factors (MVP): a perspective
/// switcher above the task list, inside a NavigationStack. The switcher and
/// list are deliberately separate child views so a post-MVP adaptive
/// NavigationSplitView (sidebar on Mac/iPad, compact nav on iPhone) can
/// replace this container without rewriting them.
struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            Group {
                switch model.phase {
                case .loading:
                    ProgressView()
                case .failed(let message):
                    StartupErrorView(message: message)
                case .ready:
                    VStack(spacing: 0) {
                        PerspectivePicker()
                        TaskListView()
                    }
                }
            }
            .navigationTitle("Docket")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    SyncStatusIndicator()
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        model.startNewTask()
                    } label: {
                        Label("New Task", systemImage: "plus")
                    }
                }
                ToolbarItem {
                    Button {
                        model.showingSettings = true
                    } label: {
                        Label("Settings", systemImage: "gearshape")
                    }
                }
            }
        }
        .sheet(item: $model.editing) { target in
            TaskEditSheet(task: target.task) { model.saveEdit($0) }
        }
        .sheet(isPresented: $model.showingSettings) {
            SettingsView()
        }
        .alert(
            "Something went wrong",
            isPresented: Binding(
                get: { model.lastError != nil },
                set: { if !$0 { model.lastError = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.lastError ?? "")
        }
        .onChange(of: scenePhase) { _, newPhase in
            // Re-arm the live query on foreground so "today" rolls over.
            if newPhase == .active { model.restartLiveQuery() }
        }
    }
}

/// The five views as a segmented control — compact enough for iPhone, fine on
/// iPad and Mac.
private struct PerspectivePicker: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        Picker("View", selection: $model.perspective) {
            ForEach(Perspective.allCases) { perspective in
                Text(perspective.title).tag(perspective)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .padding(.horizontal)
        .padding(.vertical, 10)
    }
}

private struct StartupErrorView: View {
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle")
                .font(.largeTitle)
                .foregroundStyle(Theme.urgent)
            Text("Docket could not open its local database.")
                .font(.headline)
            Text(message)
                .font(.callout)
                .foregroundStyle(Theme.dimText)
                .multilineTextAlignment(.center)
        }
        .padding(40)
    }
}
