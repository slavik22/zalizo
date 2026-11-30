# Архітектура «Залізо»

Документ описує, з чого складається застосунок, як шари залежать один від одного, як рухаються дані
і де що лежить у коді. Усі схеми — [Mermaid](https://mermaid.js.org), GitHub малює їх автоматично.

**Зміст**

1. [Огляд шарів](#1-огляд-шарів)
2. [Composition Root і залежності](#2-composition-root-і-залежності)
3. [Модель даних](#3-модель-даних)
4. [Потік даних: від натискання до екрана](#4-потік-даних-від-натискання-до-екрана)
5. [Сценарії (sequence diagrams)](#5-сценарії)
6. [Зберігання даних](#6-зберігання-даних)
7. [Ілюстрації вправ](#7-ілюстрації-вправ)
8. [Тести](#8-тести)
9. [Структура папок](#9-структура-папок)

---

## 1. Огляд шарів

Застосунок побудований шарами. **Залежності спрямовані лише всередину**: UI знає про Application і Domain,
а Domain не знає ні про UI, ні про SwiftData. Саме тому доменну логіку можна тестувати без симулятора і без диска.

```mermaid
flowchart TB
    subgraph UI["🖼 UI — SwiftUI"]
        direction LR
        Root["RootView · 5 вкладок"]
        Screens["Програми · Тренування · Історія<br/>Статистика · Вправи · Таймери"]
        Figure["ExerciseFigure<br/>FigureRenderer"]
    end

    subgraph APP["⚙️ Application — сценарії використання"]
        direction LR
        Recorder["TrainingRecorder"]
        Rest["RestTimer"]
        Seeder["SampleDataSeeder"]
    end

    subgraph DOMAIN["🧠 Domain — чиста модель, без UI і сховища"]
        direction LR
        Gym["Gym<br/>Exercise · Program · TrainingSession<br/>Tracking · Commands"]
        Analytics["ProgressAnalyzer<br/>StatisticsCalculator"]
        Intervals["Інтервали<br/>дерево блоків · таймер"]
        Illustr["Illustration<br/>Skeleton · MovementPattern"]
    end

    subgraph DATA["💾 Persistence"]
        direction LR
        Store["DocumentStore‹T›"]
        Repo["Repository‹T›"]
        SD[("SwiftData<br/>StoredDocument")]
    end

    subgraph SERVICES["🔔 Services"]
        Sound["SoundCuePlayer"]
        Haptic["HapticFeedback"]
    end

    UI --> APP
    UI --> DOMAIN
    UI --> DATA
    APP --> DOMAIN
    APP --> DATA
    APP --> SERVICES
    DATA --> DOMAIN
    Store --> Repo --> SD

    classDef ui fill:#E3F2FD,stroke:#1E88E5,color:#0D47A1
    classDef app fill:#F3E5F5,stroke:#8E24AA,color:#4A148C
    classDef domain fill:#E8F5E9,stroke:#43A047,color:#1B5E20
    classDef data fill:#FFF3E0,stroke:#FB8C00,color:#E65100
    classDef svc fill:#FCE4EC,stroke:#D81B60,color:#880E4F
    class Root,Screens,Figure ui
    class Recorder,Rest,Seeder app
    class Gym,Analytics,Intervals,Illustr domain
    class Store,Repo,SD data
    class Sound,Haptic svc
```

| Шар | Відповідальність | Знає про |
|---|---|---|
| **UI** | Показати стан і передати дії користувача | Application, Domain, Persistence (через environment) |
| **Application** | Сценарії: «почати тренування», «позначити підхід», «завершити» | Domain, Persistence, Services |
| **Domain** | Правила предметної області: об'єм, 1ПМ, рекорди, дерево інтервалів, пози фігури | Нічого (лише Foundation / CoreGraphics) |
| **Persistence** | Зберегти й завантажити агрегати | Domain |
| **Services** | Звук, вібрація — побічні ефекти пристрою | Domain (протокол спостерігача) |

---

## 2. Composition Root і залежності

Усі об'єкти створюються **в одному місці** — `ZalizoApp.init()`. Далі вони передаються вниз через
SwiftUI `environment`. Жоден екран не створює собі сховище сам: так реалізовано **Dependency Injection**,
і в тестах ці самі класи отримують `InMemoryRepository` та підмінений годинник.

```mermaid
flowchart LR
    App(["ZalizoApp<br/>Composition Root"])

    App --> Container[("ModelContainer<br/>SwiftData")]
    Container --> R1["SwiftDataRepository‹Workout›"]
    Container --> R2["SwiftDataRepository‹Program›"]
    Container --> R3["SwiftDataRepository‹TrainingSession›"]
    Container --> R4["SwiftDataRepository‹Exercise›"]

    R1 --> WL["WorkoutLibrary"]
    R2 --> PL["ProgramLibrary"]
    R3 --> TH["TrainingHistory"]
    R4 --> EL["ExerciseLibrary"]

    TH --> TR["TrainingRecorder"]
    EL --> TR
    WL --> TR
    TR --> RT["RestTimer"]

    WL & PL & TH & EL & TR -.->|".environment(...)"| UIRoot["RootView та всі екрани"]

    App --> Seed["SampleDataSeeder<br/>перший запуск"]
    Seed -.-> WL & PL & TH

    style App fill:#263238,color:#fff
    style UIRoot fill:#E3F2FD,stroke:#1E88E5
```

`WorkoutLibrary`, `ProgramLibrary` і `TrainingHistory` — це **один і той самий узагальнений клас**
`DocumentStore<Entity>` з різними типами (`typealias`).

---

## 3. Модель даних

Модель складається з **value-типів** (`struct`, `enum`). Варіанти виражені через `enum` з асоційованими
значеннями (`ProgramItem`, `SessionItem`, `WorkoutNode`), а не через ієрархію класів.

```mermaid
classDiagram
    direction LR

    class Exercise {
        +id: String
        +name: String
        +muscle: MuscleGroup
        +equipment: Equipment
        +tracking: TrackingType
        +isCustom: Bool
    }

    class Program {
        +id: UUID
        +name: String
        +items: [ProgramItem]
    }
    class ProgramItem {
        <<enum>>
        exercise(PlannedExercise)
        intervals(IntervalReference)
    }
    class PlannedExercise {
        +exerciseID: String
        +sets: [SetValues]
        +restSeconds: Int
        +note: String
    }
    class IntervalReference {
        +workoutID: UUID
    }

    class TrainingSession {
        +name: String
        +programID: UUID?
        +startedAt: Date
        +finishedAt: Date?
        +items: [SessionItem]
        +totalVolume() Double
        +completedSetCount() Int
    }
    class SessionItem {
        <<enum>>
        exercise(LoggedExercise)
        intervals(LoggedIntervals)
    }
    class LoggedExercise {
        +exerciseID: String
        +exerciseName: String
        +tracking: TrackingType
        +sets: [LoggedSet]
        +volume() Double
        +bestScore() Double?
    }
    class LoggedSet {
        +values: SetValues
        +target: SetValues
        +isCompleted: Bool
    }
    class SetValues {
        +weight: Double?
        +reps: Int?
        +duration: TimeInterval?
    }
    class Workout {
        +name: String
        +steps: [WorkoutNode]
        +schedule() [ScheduledInterval]
    }

    Program *-- ProgramItem
    ProgramItem --> PlannedExercise
    ProgramItem --> IntervalReference
    IntervalReference ..> Workout : workoutID
    PlannedExercise ..> Exercise : exerciseID
    PlannedExercise *-- SetValues

    TrainingSession *-- SessionItem
    SessionItem --> LoggedExercise
    LoggedExercise *-- LoggedSet
    LoggedSet *-- SetValues
    TrainingSession ..> Program : programID
```

**Програма** — це шаблон («що планую»). **TrainingSession** — це факт («що зробив»). Під час старту
`TrainingRecorder` перетворює одне на інше і підставляє в `target` план або результат минулого разу.
Назва вправи в `LoggedExercise` зберігається **знімком**, тож історія не ламається, якщо вправу перейменують.

---

## 4. Потік даних: від натискання до екрана

SwiftUI — **декларативний** фреймворк: екран — це функція від стану. Ми не кажемо «змінити текст у label»,
а змінюємо дані, і SwiftUI сам перемальовує те, що від них залежить (`@Observable`).

```mermaid
flowchart LR
    User(["👆 Користувач"]) -->|"натискає ✓"| View["SetRow<br/>(SwiftUI View)"]
    View -->|"toggleSet()"| Recorder["TrainingRecorder<br/>@Observable"]
    Recorder -->|"perform(command)"| Cmd["ReplaceSetCommand"]
    Cmd -->|"execute(on: &session)"| Model["TrainingSession<br/>(struct)"]
    Model -->|"нове значення<br/>session = …"| Recorder
    Recorder -->|"Observation:<br/>властивість змінилась"| View
    Recorder -->|"start(seconds:)"| Rest["RestTimer"]
    Rest -->|"сповіщає"| Obs["🔊 Звук · 📳 Вібрація"]

    style User fill:#263238,color:#fff
    style Model fill:#E8F5E9,stroke:#43A047
```

Цикл односпрямований: **дія → зміна стану → перерахунок UI**. Стан тренування — value-тип, тож кожна зміна
дає нове значення, і Observation точно знає, що треба перемалювати.

---

## 5. Сценарії

### 5.1 Старт тренування з програми

```mermaid
sequenceDiagram
    autonumber
    actor U as Користувач
    participant V as ProgramEditorView
    participant R as TrainingRecorder
    participant E as ExerciseLibrary
    participant A as ProgressAnalyzer
    participant W as WorkoutLibrary

    U->>V: «Почати тренування»
    V->>R: start(program)
    loop кожен ProgramItem
        alt вправа
            R->>E: exercise(id)
            R->>A: lastSets(for: id)
            A-->>R: підходи минулого разу
            R->>R: LoggedSet(target: план ⊕ минуле)
        else інтервали
            R->>W: workout(id)
            R->>R: LoggedIntervals(duration)
        end
    end
    R->>R: session = TrainingSession(...)<br/>isPresented = true
    R-->>V: відкривається ActiveSessionView
```

### 5.2 Підхід, відпочинок і скасування

```mermaid
sequenceDiagram
    autonumber
    actor U as Користувач
    participant V as ActiveSessionView
    participant R as TrainingRecorder
    participant C as ReplaceSetCommand
    participant T as RestTimer
    participant S as WorkoutSession
    participant O as SoundCuePlayer / HapticFeedback

    U->>V: ✓ на підході
    V->>R: toggleSet(setID)
    R->>R: values.filled(from: target)<br/>strategy.isComplete(...)
    R->>C: створити (before, after)
    R->>C: execute(on: &session)
    R->>R: undoStack.append(C)
    R->>T: start(seconds: restSeconds)
    T->>S: Workout з 1 інтервалу → start()
    S-->>O: didBegin
    loop кожні 0.2 с
        V->>T: tick()
        T->>S: tick()
        S-->>O: countdown(3, 2, 1)
    end
    S-->>O: sessionDidFinish
    U->>V: ↶ Скасувати
    V->>R: undo()
    R->>C: undo(on: &session)
```

### 5.3 Завершення і рекорди

```mermaid
sequenceDiagram
    autonumber
    actor U as Користувач
    participant R as TrainingRecorder
    participant A as ProgressAnalyzer
    participant H as TrainingHistory
    participant DB as SwiftDataRepository

    U->>R: finish()
    R->>R: finishedAt = now<br/>лишити тільки виконані підходи
    R->>A: personalRecords(in: session)
    A->>A: records(before: startedAt)<br/>порівняти 1ПМ і вагу
    A-->>R: [PersonalRecord]
    R->>H: save(session)
    H->>DB: save(entity)
    DB->>DB: JSON → StoredDocument
    R-->>U: SessionSummaryView 🏆
```

---

## 6. Зберігання даних

Кожен агрегат (програма, тренування, таймер, власна вправа) зберігається **цілим JSON-документом** в одній
таблиці SwiftData. Окремими колонками — лише ключ, тип і дата для сортування. Це простіше за нормалізовану
схему з десятком таблиць і природно для агрегатів, які завжди читаються цілком.

```mermaid
erDiagram
    StoredDocument {
        String key PK "program/9F2C…"
        String kind "program, session, workout, exercise"
        Date sortDate
        Data payload "JSON агрегату"
    }
```

```mermaid
classDiagram
    direction LR
    class StorableDocument {
        <<protocol>>
        +documentKind: String$
        +sortDate: Date
    }
    class Repository~Entity~ {
        <<protocol>>
        +fetchAll() [Entity]
        +save(Entity)
        +delete(id)
    }
    class SwiftDataRepository~Entity~
    class InMemoryRepository~Entity~
    Repository~Entity~ <|.. SwiftDataRepository~Entity~
    Repository~Entity~ <|.. InMemoryRepository~Entity~

    class DocumentStore~Entity~ {
        <<Observable>>
        +items: [Entity]
        +save() delete() mutate()
    }
    DocumentStore~Entity~ --> Repository~Entity~ : any Repository‹Entity›

    StorableDocument <|.. Workout
    StorableDocument <|.. Program
    StorableDocument <|.. TrainingSession
    StorableDocument <|.. Exercise
```

---

## 7. Ілюстрації вправ

Ілюстрації не є картинками: це **дані + рендерер**. Опис руху (`MovementPattern`) — дві ключові пози скелета
і реквізит. Рендерер нічого не знає про конкретні вправи.

```mermaid
flowchart LR
    Ex["Exercise<br/>bench-press · штанга · груди"] -->|"make(for:)"| Ill["ExerciseIllustration<br/>pattern · implement · highlight"]
    Ill --> Pat["MovementPattern.benchPress<br/>start pose · end pose · лавка"]
    Pat -->|"lerp(t)"| Sk["Skeleton<br/>кути / IK-цілі"]
    Sk -->|"joints()"| J["Joints<br/>координати суглобів"]
    J --> R["FigureRenderer<br/>Canvas"]
    Ill -->|"колір групи м'язів,<br/>штанга / гантелі"| R
    T(["TimelineView<br/>t = 0 → 1 → 0"]) --> Sk

    style R fill:#E3F2FD,stroke:#1E88E5
    style Sk fill:#E8F5E9,stroke:#43A047
```

Поза кінцівки задається двома способами:

```mermaid
flowchart TB
    L{"LimbPose"} -->|".angles(α, β)"| FK["Пряма кінематика<br/>лікоть = плече + 15·(cos α, sin α)<br/>кисть = лікоть + 14·(cos β, sin β)"]
    L -->|".reach(точка, бік)"| IK["Обернена кінематика<br/>закон косинусів:<br/>де має бути лікоть, щоб кисть<br/>дістала точку"]
    IK --> Use["стопи стоять на місці в присіді,<br/>руки тримають перекладину"]
```

---

## 8. Тести

72 тести на Swift Testing покриває доменний шар і сховище, без UI:

```mermaid
pie showData
    title Тести за областями
    "Інтервали: дерево, розклад, таймер" : 30
    "Зал: типи вправ, програми, скасування, Recorder" : 17
    "Аналітика й статистика" : 13
    "Ілюстрації: скелет, IK, пози" : 8
    "Сховище й сідер" : 4
```

Ключ до тестованості — DI: `ManualTimeSource` «перемотує» час, `InMemoryRepository` замінює диск,
`ProgressAnalyzer` і `StatisticsCalculator` — чисті структури без стану.

---

## 9. Структура папок

```
Zalizo/
├── App/                 ZalizoApp — Composition Root
├── Application/         TrainingRecorder · RestTimer · SampleDataSeeder
├── Domain/
│   ├── Gym/             Exercise · Program · TrainingSession · Tracking · SessionCommand
│   │                    ProgressAnalyzer · StatisticsCalculator
│   ├── Illustration/    Skeleton · MovementPattern · ExerciseIllustration
│   ├── Composite/       Workout (розклад, експорт) · WorkoutComponent · редагування дерева
│   └── Session/         WorkoutSession · SessionState · Observer · TimeSource
├── Persistence/         Repository · DocumentStore · ExerciseLibrary
├── Services/            SoundCuePlayer · HapticFeedback
└── UI/
    ├── Programs/        список і редактор програм
    ├── Session/         активне тренування, підсумок
    ├── History/         історія
    ├── Statistics/      дашборд статистики
    ├── Exercises/       каталог і екран вправи
    ├── List/ Editor/ Run/   інтервальні таймери
    └── Components/      ExerciseFigure, спільні елементи
ZalizoTests/             72 тести
```
