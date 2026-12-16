# 利用方法

StateObservationKit を使って状態駆動アプリを構築するための基本的な流れを紹介します。ここではタスク管理ドメインを例に、状態と入力の定義から View での利用までを順に説明します。
このガイドでは、アーキテクチャ上の `Intent` を current public API に合わせて `Action` / `ActionType` として記述します。

## 1. 状態と Action を定義する

```swift
import Foundation
import Observation
import StateObservationKit

enum TaskState: StateType {
    case idle
    case editing
    case saving
    case completed
    case error(String)
}

enum TaskAction: ActionType {
    case startEdit
    case save(String)
    case finish
    case fail(String)
}
```

- `StateType` と `ActionType` に準拠した `enum` を定義することで、遷移可能な状態と入力を列挙します。
- エラーやコンテキスト付きの情報は、関連値を活用して表現します。

## 2. ScreenModel で Machine と UseCase を束ねる

```swift
@Observable
@MainActor
final class TaskScreenModel {
    @ObservationIgnored
    private let machine: ObservationDrivenStateMachine<TaskState, TaskAction>
    @ObservationIgnored
    private let useCase: TaskUseCase

    init(useCase: TaskUseCase) {
        self.useCase = useCase
        self.machine = ObservationDrivenStateMachine(
            initial: .idle,
            canSend: Self.isActionAvailable(state:action:)
        ) { state, action in
            switch state {
            case .idle:
                switch action {
                case .startEdit:
                    state = .editing
                case .save, .finish, .fail:
                    break
                }
            case .editing:
                switch action {
                case .save:
                    state = .saving
                case .startEdit, .finish, .fail:
                    break
                }
            case .saving:
                switch action {
                case .finish:
                    state = .completed
                case .fail(let message):
                    state = .error(message)
                case .startEdit, .save:
                    break
                }
            case .completed:
                switch action {
                case .startEdit:
                    state = .editing
                case .save, .finish, .fail:
                    break
                }
            case .error:
                switch action {
                case .startEdit:
                    state = .editing
                case .save, .finish, .fail:
                    break
                }
            }
        }
    }

    var state: TaskState {
        machine.state
    }

    func canSend(_ action: TaskAction) -> Bool {
        machine.canSend(action)
    }

    func send(_ action: TaskAction) {
        switch action {
        case .startEdit:
            guard canSend(.startEdit) else { return }
            machine.dispatch(.startEdit)

        case .save(let title):
            guard canSend(.save(title)) else { return }
            machine.dispatch(.save(title))

            Task {
                let result = await Result<Void, Error>.catching { @Sendable [useCase] in
                    try await useCase.saveTask(title)
                }

                machine.dispatch(Self.followUpAction(for: result))
            }

        case .finish, .fail:
            break
        }
    }

    nonisolated private static func isActionAvailable(
        state: TaskState,
        action: TaskAction
    ) -> Bool {
        switch (state, action) {
        case (.idle, .startEdit),
             (.editing, .save),
             (.saving, .finish),
             (.saving, .fail),
             (.completed, .startEdit),
             (.error, .startEdit):
            return true
        default:
            return false
        }
    }

    nonisolated private static func followUpAction(
        for result: Result<Void, Error>
    ) -> TaskAction {
        switch result {
        case .success:
            return .finish
        case .failure(let error):
            return .fail(error.localizedDescription)
        }
    }
}
```

- `ObservationDrivenStateMachine` には pure reducer を渡し、状態遷移だけを閉じ込めます。
- `canSend(_:)` を公開しておくと、View は `disabled` やナビゲーション制御を state から直接導けます。
- `canSend(_:)` は pending reducer がある間は保守的に `false` を返すため、実行中 transition の二重送信を UI 側で避けやすくなります。
- View からの入力は ScreenModel の `send(_:)` に集約し、副作用の結果は `Result` で受けて follow-up action に変換します。
- `default` を使わず、状態ごとに受け付ける Action を明示すると、状態追加時に見落としに気付きやすくなります。

### `send(_:)` と `dispatch(_:)` の役割

- `ObservationDrivenStateMachine.dispatch(_:)` は Machine の低レベル API で、入力を fire-and-forget に積む primitive です。
- `ObservationDrivenStateMachine.send(_:)` は同じ順序付きキューを await し、state 確定後に戻ります。
- 受付済みの処理は呼び出し元のキャンセル後も続きます。同じ Machine の Reducer 内で `send(_:)` の完了を待つと相互待ちになります。
- ScreenModel の `send(_:)` は UI の入口で、入力の受理判定、UseCase 起動、`Result` から follow-up action への変換をまとめます。
- SwiftUI View からは ScreenModel の `send(_:)` を呼び、内部で必要なタイミングだけ `dispatch(_:)` / `send(_:)` を使うと、View に orchestration が漏れません。

### protocol と mock の使い分け

- ScreenModel が machine を保持する場合、`ObservationStateMachineType` を満たす型を init 境界で受けると、production では `ObservationDrivenStateMachine`、tests / previews では `ObservationDrivenStateMachineMock` を同じ構造で差し替えられます。
- `ObservationDrivenStateMachineMock` は `dispatch(_:)` / `send(_:)` の API 形状を合わせた同期 test double です。状態確認や preview には向きますが、queue の順序保証そのものを証明する用途には real machine を使ってください。

### transition recorder と state sequence testing

- `TransitionDrivenStateMachine` で commit 済みの履歴を追いたい場合は、init 時に `TransitionRecorder` を渡します。`actions`、`transitions`、`stateSequence` から、成功した遷移だけを順序付きで検証できます。
- `TransitionRecorder` は invalid transition や effect failure を記録しません。失敗を含むテストでも、確定済みの state sequence だけをそのままアサートできます。
- 単純に state の並びだけを残したい場合は `StateSequenceRecorder` を使います。`TransitionDrivenStateMachine` では `hook` と組み合わせられ、`ObservationDrivenStateMachine` や ScreenModel のテストでは `send(_:)` の戻り値や公開 state を記録する用途に向きます。
- `ObservationDrivenStateMachineMock.receivedActions` と `StateSequenceRecorder` を組み合わせると、入力列と状態列を分離して検証できます。queue 順序そのものを証明したいときだけ real machine を選んでください。

## 3. UseCase で副作用を扱う

```swift
struct TaskItem: Sendable {
    let title: String
}

protocol TaskRepository: Sendable {
    func save(_ item: TaskItem) async throws
}

actor TaskUseCase {
    private let repository: any TaskRepository

    init(repository: any TaskRepository) {
        self.repository = repository
    }

    func saveTask(_ title: String) async throws {
        try await repository.save(TaskItem(title: title))
    }
}
```

- UseCase は副作用やリポジトリ操作を一手に引き受け、テストしやすい構造を保ちます。
- 失敗時のエラー処理や follow-up action の判断は ScreenModel 側で `Result` を使って行い、Reducer には副作用を持ち込まないようにします。

## 4. View で状態を監視し Action を送出する

```swift
import SwiftUI

struct TaskView: View {
    @State private var model: TaskScreenModel
    @State private var newTitle = ""

    init(model: TaskScreenModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        @Bindable var model = model
        let viewState = TaskViewProjection(
            state: model.state,
            canSave: model.canSend(.save(newTitle))
        )

        switch viewState.rendering {
        case .idle:
            Button("Start Editing") { model.send(.startEdit) }

        case .editing:
            VStack {
                TextField("Title", text: $newTitle)
                Button("Save") { model.send(.save(newTitle)) }
                    .disabled(!viewState.canSave)
            }

        case .saving:
            ProgressView("Saving...")

        case .completed:
            VStack {
                Text("✅ Task Saved")
                Button("Edit Again") { model.send(.startEdit) }
            }

        case .error(let message):
            VStack {
                Text("❌ \(message)").foregroundStyle(.red)
                Button("Retry") { model.send(.startEdit) }
            }
        }
    }
}

struct TaskViewProjection {
    enum Rendering {
        case idle
        case editing
        case saving
        case completed
        case error(String)
    }

    let rendering: Rendering
    let canSave: Bool

    init(state: TaskState, canSave: Bool) {
        self.canSave = canSave

        switch state {
        case .idle:
            self.rendering = .idle
        case .editing:
            self.rendering = .editing
        case .saving:
            self.rendering = .saving
        case .completed:
            self.rendering = .completed
        case .error(let message):
            self.rendering = .error(message)
        }
    }
}
```

- `@Bindable` で ScreenModel を監視し、その内部が持つ machine の状態を `switch` で描画します。
- `TaskViewProjection` のような UI projection を作ると、表示用フラグや文言を Domain 寄りの state に混ぜずに済みます。
- ボタン操作などのユーザー入力は `TaskScreenModel.send(_:)` に集約し、View から reducer や repository へ直接触れない形を保ちます。

```swift
// アプリ側の TaskRepository 実装を画面の組み立て時に注入します。
@MainActor
func makeTaskView(repository: any TaskRepository) -> TaskView {
    TaskView(model: TaskScreenModel(useCase: TaskUseCase(repository: repository)))
}
```

- SwiftUI sample でも同様に、View は ScreenModel の `send(_:)` を呼び、ScreenModel が `ObservationDrivenStateMachine` と UseCase を仲介します。

## 5. 値編集を Action に変換する

フォームの値そのものを state に保持している場合は、`binding(_:send:)` を使って SwiftUI の `Binding` を Action へ変換できます。

```swift
import StateObservationKit
import SwiftUI

struct EditorState: StateType {
    var draftTitle = ""
}

enum EditorAction: ActionType {
    case titleChanged(String)
}

struct TitleEditorView: View {
    @State private var machine = ObservationDrivenStateMachine<EditorState, EditorAction>(
        initial: EditorState()
    ) { state, action in
        switch action {
        case .titleChanged(let title):
            state.draftTitle = title
        }
    }

    var body: some View {
        TextField(
            "Title",
            text: machine.binding(\.draftTitle, send: EditorAction.titleChanged)
        )
    }
}
```

## 6. Observation の観測と開発用 Debug Overlay

Observation 系 Machine の Action lifecycle を追跡する場合は、`ObservationTraceRecorder` と `ObservationTraceLogger` を init 時に渡します。

```swift
import StateObservationKit

let recorder = ObservationTraceRecorder<FormSubmissionState, FormSubmissionAction>()
let logger = ObservationTraceLogger { message in
    print("[Task] \(message)")
}

let machine = ObservationDrivenStateMachine(
    initial: .idle,
    canSend: { state, action in
        FormSubmissionExample.canSend(state: state, action: action)
    },
    reducer: { state, action in
        FormSubmissionExample.reduce(state: &state, action: action)
    },
    traceRecorder: recorder,
    logger: logger
)

_ = await machine.send(.start)
print(recorder.stateSequence)
```

各 Action は `enqueued` → `started` → `committed` または `rejected` の順で記録されます。`stateSequence` は commit 済みの状態だけを返し、`snapshot` は無効入力を含む直近のイベントを返します。既定上限は1,024件で、失われた件数は `discardedEventCount` で確認できます。

Observation と SwiftUI が使える環境では、開発中だけ `ObservationDebugOverlay(machine:)` を View に重ねられます。Reducer phase と pending 数を表示します。詳しくは [Observation 観測・デバッグガイド](observability_guide.ja.md) と同梱の `TimerExampleView` を参照してください。

このパターンを使うと、View は値の変更を直接 state に書き込まず、常に Action 経由で扱えます。

これらの手順をベースに、ドメイン固有の状態・入力・副作用を組み合わせることで、状態駆動なアプリケーションを段階的に構築できます。
