# DeckKit

Componenti condivisi della suite Deck (TestDeck, LaraDeck, AgentDeck).

| Modulo | Contenuto | Origine |
|---|---|---|
| `DeckLocalization` | Lingua scelta nell'app (`AppLanguage`: inglese di default, italiano), `tr("English text")` / `trCount`, segnaposto `{1}`…; ogni app registra il suo dizionario con `Localization.register(_:for:)`, DeckKit include le traduzioni dei propri componenti | AgentDeck `Localization` |
| `DeckDesign` | Temi, token, componenti SwiftUI, colori degli stati di esecuzione; contratto guida (`DeckGuide`, `DeckHelpCommands`, ⌘?, `DeckHelpToolbarButton`) — i contenuti della guida restano nell'app | LaraDeck `UI/Theme`, `UI/Components`, `UI/Logs/LogPanel.swift`; AgentDeck `StatTile`, `SectionCard`, Help menu |
| `DeckProcess` | `ProcessRunner` (posix_spawn, process group, `AsyncStream<ProcessEvent>`, stop, timeout), `LineSplitter`, `RuntimeResolver` (login shell env, override) | LaraDeck `ProcessManager` (terminazione), `RuntimeResolver` |
| `DeckGit` | `GitService.snapshot`: root, branch, SHA, file modificati (sola lettura) | LaraDeck `GitRepositoryService` |

Usato da TestDeck (tutti i moduli) e da LaraDeck (`DeckGit`, per il branch nella dashboard). AgentDeck non dipende da DeckKit.

Ogni app apre la guida operativa allo stesso modo (menu Help, ⌘?, finestra dedicata). L'app fornisce la `View` e un hook `prepare` (es. argomento contestuale):

```swift
Window(DeckGuide.menuTitle(appName: "CopyDeck"), id: DeckGuide.windowID) {
    MyAppGuideView()
        .deckGuideWindowFrame()
}
.defaultSize(width: DeckGuide.defaultWidth, height: DeckGuide.defaultHeight)

// In `commands { ... }`:
DeckHelpCommands(appName: "CopyDeck", prepare: { model.prepareGuideForCurrentContext() })
```

```sh
swift build
swift test
```

Dopo il clone, attiva gli hook che bloccano attribution AI nei commit:

```sh
git config core.hooksPath .githooks
```

**Contributor su GitHub:** il grafico collega i commit all’account solo se `git config user.email` coincide con un’email **verificata** su GitHub. Se usi un’email diversa per lavoro/Bitbucket (`@brokenice.it`) ma su GitHub hai solo la Gmail personale, i commit restano tuoi ma non compaiono sul profilo — oppure aggiungi anche l’email `@brokenice.it` su GitHub, oppure per i repo `brokenicedev/*` imposta in locale `user.email` sulla Gmail verificata. L’appartenenza all’organizzazione è un discorso separato (permessi / home org).
