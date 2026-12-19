# Lazarus JSON Viewer (MetaDarkStyle)

Applicazione visuale sviluppata per **Lazarus / Free Pascal** con tema scuro **MetaDarkStyle**, evidenziazione della sintassi (`TSynEdit` + `TSynJSONSyn`), ricerca testuale nel codice, albero interattivo dei nodi con icone personalizzate (`OnCustomDrawItem`) e pannello laterale dei dettagli.

## Requisiti
- **Lazarus 3.0+** e **Free Pascal 3.2.2+**
- Package **MetaDarkStyle** (installabile tramite *Online Package Manager* -> `MetaDarkStyle`)
- Package **SynEdit** (incluso di serie in Lazarus)

## Compilazione
1. Apri `jsonviewer.lpi` in Lazarus IDE.
2. Verifica che `MetaDarkStyle` sia installato nel menu *Package -> Install/Uninstall Packages*.
3. Premi `F9` (Run) o `Ctrl+F9` (Compile).
