# Didactic guide — Linux to macOS autoinstaller

This guide explains **what every step does** and how to use the script safely.
It is written for someone moving from Ubuntu to macOS who wants their software back.

## 1. Before you start

You need:

- A Mac running macOS 12 or newer.
- Internet access (Homebrew downloads several hundred MB).
- An administrator account for Homebrew and a few casks.

The script **deletes nothing**. It only installs packages and writes three
report files wherever you point `--report` to.

## 2. Understanding the inventory

`inventory-linux.json` was generated on the Ubuntu machine with:

```bash
bash tools/inventory_linux.sh
```

It stores:

- manually installed APT packages (`apt-mark showmanual`),
- snaps, Flatpaks, `.desktop` entries, Linuxbrew formulae and pipx packages.

`app-catalog.json` is the result of applying equivalences. Each entry says
whether it is installed (`install`), already in macOS (`native`), needs a
manual download (`manual`) or does not apply (`skip`).

> System libraries (`libgtk`, `libssl`, …) are not ported: macOS ships its own
> and Homebrew resolves dependencies.

## 3. Dry run first

```bash
./autoinstall_macos.sh --dry-run --report practice
```

Read the output:

1. **Disk.** Volume, total size, free space and reserve. Usable space is
   `free − reserve`.
2. **Inventory.** Counts of existing Homebrew formulae, casks and pipx packages.
3. **Plan.** A table with `ID`, category, MB, status and manager.
4. **Report.** `practice.json`, `practice.log` and `practice.tsv` are created.

Statuses:

| Status | Meaning |
|---|---|
| `instalar` | Installable and fits (Spanish label kept for compatibility). |
| `ya-instalado` | Already detected; skipped unless `--force`. |
| `no-disponible` | Token no longer exists in Homebrew/PyPI. |
| `sin-espacio` | Skipped because it did not fit. |
| `opcional` | Requires `--include-optional`. |
| `arquitectura` | Not compatible with your chip. |
| `nativo` | Already included in macOS. |
| `manual` | You must download it yourself. |
| `omitido` | Not applicable or replaced by an equivalent. |

### Exercise

Look for `filezilla` in the report. Its status is `instalar` but the manager is
`cask:cyberduck`: FileZilla has no cask, so Cyberduck is the macOS equivalent.

## 4. Install for real

```bash
./autoinstall_macos.sh --yes --report install
```

Without `--yes` the script asks for confirmation. During installation:

- Homebrew installs casks (GUI apps) and formulae (CLI tools).
- `pipx` installs isolated Python tools.
- Every command is appended to `install.log`.

At the end you get `Installed:` and `Failed:`. Any failure returns exit code
`2`; open the log and find the matching `[INSTALL]` line.

## 5. Install in batches

Start with small categories:

```bash
./autoinstall_macos.sh --category Navegacion --dry-run
./autoinstall_macos.sh --category Navegacion --yes --report navegacion
./autoinstall_macos.sh --category Multimedia,Productividad --dry-run
```

Or exclude specific IDs:

```bash
./autoinstall_macos.sh --exclude docker-desktop,mactex --dry-run
```

## 6. Special cases

### Apple Silicon (M1/M2/M3/M4)

The script detects `arm64` via `uname -m`. Entries marked `intel-only` are
skipped. If you need an Intel app:

```bash
softwareupdate --install-rosetta --agree-to-license
./autoinstall_macos.sh --allow-rosetta --dry-run
```

### Low on disk

Change the reserve:

```bash
./autoinstall_macos.sh --reserve-gb 25 --dry-run
```

Or use `--strict-space` to abort instead of skipping entries.

### Manual entries

Eight entries need intervention: RealVNC Viewer, DroidCam, the Wireshark GUI,
SSHFS (macFUSE), Packer, Packet Tracer, AutoFirma and Rosetta. The `reason`
field in the report tells you what to download.

## 7. Verify the catalog

```bash
python3 tools/verify_catalog.py
```

It checks structure, unique IDs and that every token exists in the Homebrew API
or PyPI. If Homebrew renames a package, the check will tell you.

## 8. Troubleshooting

| Symptom | Fix |
|---|---|
| `Falta jq` | Run `brew install jq` or install Homebrew first. |
| `xcode-select --install` | Accept the macOS dialog. |
| `brew update` fails | Use `--no-update` to rely on local metadata. |
| A cask asks for a password | Normal: Homebrew uses sudo for system apps. |
| `pipx install` fails | Run `pipx ensurepath` and reopen the terminal. |
| Empty report | Check that the catalog exists and `jq` is available. |

## 9. Mirror and release

The project syncs automatically between GitHub and GitLab. See
[MIRROR.md](MIRROR.md) to check that both sides share the same commit hash.
Release `v1.0.0` contains a ZIP with the script, catalog, inventory and docs.
