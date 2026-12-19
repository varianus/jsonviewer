# Lazarus JSON Viewer (MetaDarkStyle)

Visual application developed for **Lazarus / Free Pascal** with the **MetaDarkStyle** dark theme, syntax highlighting (`TSynEdit` + `TSynJSONSyn`), text search in the code, an interactive node tree with custom icons (`OnCustomDrawItem`), and a side panel for details.

## Requirements
- **Lazarus 3.0+** and **Free Pascal 3.2.2+**
- **MetaDarkStyle** package (install it through *Online Package Manager* -> `MetaDarkStyle`)
- **SynEdit** package (included with Lazarus)

## Building
1. Open `jsonviewer.lpi` in the Lazarus IDE.
2. Verify that **MetaDarkStyle** is installed in *Package -> Install/Uninstall Packages*.
3. Press `F9` (Run) or `Ctrl+F9` (Compile).
