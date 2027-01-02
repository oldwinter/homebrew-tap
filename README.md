# oldwinter/tap

Personal Homebrew tap for `oldwinter` CLI tools.

## Install

```bash
brew tap oldwinter/tap
brew install oldwinter/tap/all-cli
all-cli --help
```

`oldwinter-hello` is the tap-validation demo, not the first product command:

```bash
brew install oldwinter/tap/oldwinter-hello
oldwinter-hello --version
```

## Included Formulae

- `oldwinter/tap/all-cli`: inspect and manage common CLI tool contexts
- `oldwinter/tap/oldwinter-hello`: tap-validation demo CLI
- `oldwinter/tap/oldwinter-greet`: greeting CLI (`brew install oldwinter/tap/oldwinter-greet`)
- `oldwinter/tap/vorssaint`: macOS power tools CLI (`brew install --HEAD oldwinter/tap/vorssaint` until the first release; then `brew install oldwinter/tap/vorssaint`)

## Included Casks

- `--cask oldwinter/tap/nekong`: local-first Electron AI agent desktop app (`brew install --cask oldwinter/tap/nekong`)
- `--cask oldwinter/tap/oldwinter-greet`: greeting CLI cask variant (`brew install --cask oldwinter/tap/oldwinter-greet`)

`oldwinter-greet` ships as both a formula and a cask. Prefer the formula unless you specifically want the cask.

To install the latest development version of the demo:

```bash
brew install --HEAD oldwinter/tap/oldwinter-hello
```

Catalog coverage is checked by `scripts/check-tap-catalog`, and offline supply-chain / DSL / workflow guardrails are checked by `scripts/check-tap-security`.
Run the complete repository contract with `scripts/test-all`.

## Documentation

- [Architecture & Archaeology Map](docs/architecture/ARCHAEOLOGY.md)
- [Architecture Decision Records (ADRs)](docs/adr/README.md)
