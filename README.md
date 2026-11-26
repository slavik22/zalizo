# Залізо — трекер тренувань у залі (iOS)

Застосунок для тренувань у тренажерному залі. У ньому можна:

- **Збирати програми** (Push / Pull / Legs або свої) з каталогу ~45 вправ (Bench Press,
  Incline Bench Press, Lying Leg Curl…) і власних вправ, задавати підходи, вагу, повтори і відпочинок.
- **Вести тренування.** Таблиця підходів показує колонку «Попереднє» з минулого разу, план підставляється
  підказкою, ✓ позначає підхід і запускає таймер відпочинку, є «Скасувати» для будь-якої дії.
- **Бачити прогрес.** Історія тренувань, графік оціночного 1ПМ для кожної вправи, нові рекорди 🏆 після тренування,
  графік кожної програми (об'єм / повтори / час).
- **Статистика.** Підсумки за період зі зміною до попереднього, динаміка по тижнях/місяцях, теплова карта
  активності, розподіл підходів по групах м'язів, серія тижнів, останні рекорди, найчастіші вправи.
- **Ілюстрації вправ** в одному стилі: анімована фігура показує техніку й підсвічує цільові м'язи.
- **Вбудовувати інтервальні таймери** (Табата, HIIT, EMOM чи свої з вкладеними блоками) в програму
  як фінішер. Їх також можна запускати окремо на вкладці «Таймери».

**Стек:** Swift 6, SwiftUI, SwiftData, Swift Charts, Observation, Swift Testing. Без бекенду.

📐 **[Архітектура й схеми](docs/ARCHITECTURE.md)** — шари, залежності, модель даних, sequence-діаграми,
класові діаграми всіх патернів.
🏁 **[Порівняння з конкурентами](docs/COMPARISON.md)** — Hevy, Strong, JEFIT, Fitbod, таймери; що в нас унікального.

```mermaid
flowchart LR
    UI["🖼 UI<br/>SwiftUI"] --> APP["⚙️ Application<br/>TrainingRecorder · RestTimer"]
    UI --> DATA
    APP --> DOMAIN["🧠 Domain<br/>модель · аналітика · ілюстрації"]
    APP --> DATA["💾 Persistence<br/>Repository‹T› · SwiftData"]
    DATA --> DOMAIN
    style UI fill:#E3F2FD,stroke:#1E88E5
    style APP fill:#F3E5F5,stroke:#8E24AA
    style DOMAIN fill:#E8F5E9,stroke:#43A047
    style DATA fill:#FFF3E0,stroke:#FB8C00
```

## Запуск

```bash
xcodegen generate       # згенерувати Zalizo.xcodeproj з project.yml
open Zalizo.xcodeproj   # Run (⌘R) на iPhone-симуляторі, тести — ⌘U
```

Під час першого запуску створюються приклади: 4 програми, 3 таймери і 6 тижнів історії, щоб графіки було видно одразу.

## Структура

```
Zalizo/
├── App/              Composition Root — створення всіх залежностей
├── Domain/           Чиста модель, не залежить від UI і сховища
│   ├── Gym/          Exercise, Tracking (стратегії), Program (+Builder), TrainingSession,
│   │                 SessionCommand, ProgressAnalyzer, StatisticsCalculator
│   ├── Illustration/ Skeleton (пряма й обернена кінематика), MovementPattern, ExerciseIllustration
│   ├── Composite/    Дерево інтервального тренування
│   ├── Visitors/     Розклад і експорт дерева
│   └── Session/      Таймер: стани, спостерігачі, TimeSource
├── Application/      TrainingRecorder, RestTimer, SampleDataSeeder
├── Persistence/      Узагальнений Repository<Entity>, DocumentStore<Entity>, ExerciseLibrary
├── Services/         Звук і вібрація
└── UI/               Тренування · Історія · Вправи · Таймери
ZalizoTests/          71 тест (+ рендер галереї ілюстрацій за SNAPSHOT_DIR)
```

## Карта патернів ООП

| Патерн | Де | Навіщо |
|---|---|---|
| **Strategy** | `TrackingStrategy`: `WeightRepsTracking`, `RepsTracking`, `DurationTracking` | Вага×повтори, лише повтори (підтягування) і час (планка) по-різному вводяться, рахують об'єм і рекорди. UI й аналітика від цього не залежать |
| **Strategy** | `OneRepMaxFormula`: `EpleyFormula`, `BrzyckiFormula` | Формула оцінки 1ПМ інжектується в стратегію |
| **Command** | `SessionCommand`: `AddSetCommand`, `RemoveSetCommand`, `ReplaceSetCommand`, `AddItemsCommand`, `RemoveItemCommand` | Кнопка «Скасувати» в тренуванні: кожна дія вміє виконатись і відкотитись |
| **Builder** | `ProgramBuilder` | `ProgramBuilder("Push").exercise("bench-press", sets: 4, reps: 8, weight: 60).build()` |
| **Factory** | `ProgramTemplate`, `WorkoutTemplate`, `TrackingType.strategy` | Готові програми й таймери, вибір стратегії за типом |
| **Facade** | `ExerciseLibrary` | Вбудований каталог і власні вправи за одним інтерфейсом |
| **Repository + Generics** | `Repository<Entity>`, `SwiftDataRepository<T>`, `InMemoryRepository<T>`, `DocumentStore<T>` | Одна реалізація сховища для 4 типів сутностей; специфіка — у `extension … where Entity == …` |
| **Composite** | `Interval`, `RepeatBlock`, `WorkoutNode` | Вкладені блоки інтервальних тренувань |
| **Visitor** | `ScheduleBuilder`, `TextExportVisitor` | Операції над деревом без зміни вузлів |
| **State** | `IdleState`, `RunningState`, `PausedState`, `FinishedState` | Таймер (і інтервальний, і відпочинку) |
| **Observer** | `WorkoutSessionObserver` → `SoundCuePlayer`, `HapticFeedback` | Звук і вібрація незалежні від таймера |
| **Prototype** | `Workout.duplicated()` | Копія тренування з новими id |
| **Factory Method** | `ExerciseIllustration.make(for:)` | Ілюстрація для будь-якої вправи; для власних — за групою м'язів |
| **Separation of data & rendering** | `MovementPattern` (дані) ↔ `FigureRenderer` (UI) | Патерн — дві пози й реквізит; рендерер не знає про конкретні вправи. Снаряд береться з обладнання вправи, тож один патерн дає і штангу, і гантелі |
| **Dependency Injection** | `TimeSource`, репозиторії, `ZalizoApp` як Composition Root | Тести «перемотують» час і працюють без диска |

**Ілюстрації без картинок.** Фігура — скелет із фіксованими пропорціями. Поза задається кутами
(пряма кінематика) або точкою, куди має дістати кисть/стопа (обернена кінематика, закон косинусів).
Анімація — інтерполяція між двома позами, тому стопи не ковзають, а довжини кінцівок не змінюються
(це перевіряється тестами для всіх 37 патернів).

**Перевикористання:** таймер відпочинку між підходами (`RestTimer`) — це інтервальне тренування
з одного інтервалу. State-машина, звук 3-2-1 і вібрація працюють без жодного нового коду.

## Ідеї для розвитку

| Ідея | Що дає користувачу | Що показує з ООП |
|---|---|---|
| **Суперсети й кола** | Чергування вправ без відпочинку | Composite для силових вправ — як у інтервалах |
| **Автопрогресія ваги** | «Сьогодні спробуй 62.5 кг» | Strategy: лінійна, подвійна прогресія, RPE |
| **Калькулятор дисків** | Які млинці вішати на штангу | Жадібний алгоритм, чиста функція |
| **Live Activity / Dynamic Island** | Таймер відпочинку на заблокованому екрані | Ще один Observer сесії |
| **Apple Watch** | Позначати підходи з годинника | Той самий Domain у двох застосунках |
| **Apple Health** | Тренування й калорії в Здоров'ї | Adapter до HealthKit |
| **iCloud-синхронізація** | Дані на всіх пристроях | Нова реалізація `Repository<T>` без змін UI |
| **Досягнення** | «100 тренувань», «тонна за тиждень» | Observer + Specification |
| **Експорт CSV / JSON** | Резервна копія, аналіз в Excel | Visitor / Strategy форматів |
| **AI-тренер на Claude API** | Розбір тижня й порада до наступного | Порт/адаптер до зовнішнього сервісу |
| **Картинка-підсумок для сторіз** | Поділитися тренуванням | `ImageRenderer` + наявні ілюстрації |
| **Карта м'язів на силуеті** | Що тренувалось за тиждень | Перевикористання `Skeleton` |

