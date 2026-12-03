# DeckKit

Componenti condivisi della suite Deck (TestDeck, LaraDeck, AgentDeck).

| Modulo | Contenuto | Origine |
|---|---|---|
| `DeckLocalization` | Lingua scelta nell'app (`AppLanguage`: inglese di default, italiano), `tr("English text")` / `trCount`, segnaposto `{1}`…; ogni app registra il suo dizionario con `Localization.register(_:for:)`, DeckKit include le traduzioni dei propri componenti | AgentDeck `Localization` |
| `DeckDesign` | Temi, token, componenti SwiftUI, colori degli stati di esecuzione | LaraDeck `UI/Theme`, `UI/Components`, `UI/Logs/LogPanel.swift`; AgentDeck `StatTile`, `SectionCard` |
| `DeckProcess` | `ProcessRunner` (posix_spawn, process group, `AsyncStream<ProcessEvent>`, stop, timeout), `LineSplitter`, `RuntimeResolver` (login shell env, override) | LaraDeck `ProcessManager` (terminazione), `RuntimeResolver` |
| `DeckGit` | `GitService.snapshot`: root, branch, SHA, file modificati (sola lettura) | LaraDeck `GitRepositoryService` |

Usato da TestDeck (tutti i moduli) e da LaraDeck (`DeckGit`, per il branch nella dashboard). AgentDeck non dipende da DeckKit.

```sh
swift build
swift test
```
