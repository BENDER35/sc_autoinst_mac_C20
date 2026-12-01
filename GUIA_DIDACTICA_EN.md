# Didactic guide: Autoinstalador de aplicaciones (Linux → macOS)

[Español](README.md) · [English](README_EN.md) · [Bable/Asturianu](README_AST.md) · [Guía ES](GUIA_DIDACTICA.md) · [Guía EN](GUIA_DIDACTICA_EN.md) · [Guía AST](GUIA_DIDACTICA_AST.md)

## Goal

Learn how to use `autoinstall_macos.sh` step by step, understand each option and verify the result.

## Before you start

Instalador automático para macOS (Apple Silicon e Intel) que reproduce, con equivalentes nativos, el software instalado en un equipo Ubuntu 26.04.1 LTS. Antes de instalar, inspecciona el volumen, calcula cuántos GB caben y descarta lo que no cabe o no existe para macOS.

## Step 1. Prepare the environment

```bash
git clone https://github.com/BENDER35/sc_autoinst_mac_C20.git
cd sc_autoinst_mac_C20
chmod +x autoinstall_macos.sh
```

## Step 2. Test safely

Run the help or dry-run mode first (if available) and read the output:

```bash
./autoinstall_macos.sh --help
```

## Step 3. Run a real case

```bash
./autoinstall_macos.sh --list
./autoinstall_macos.sh --dry-run
./autoinstall_macos.sh --yes --report informe
./autoinstall_macos.sh --category Navegacion,Multimedia --dry-run
./autoinstall_macos.sh --include-optional --dry-run
- `action`: `install` (se instala), `native` (macOS ya lo incluye), `manual`
```

## Step 4. Verify

- Check the generated files and terminal output.
- Run `git status` to confirm no unexpected changes.
- If something fails, rerun with `--help` and review the requirements.

## Exercises

1. Run the script with each main option and note the differences.
2. Change one parameter and explain how the result changes.
3. Restore the initial state with `git checkout -- .`.

## Troubleshooting

| Symptom | Action |
|---|---|
| `Permission denied` | `chmod +x autoinstall_macos.sh` |
| Missing Python module | `python3 -m pip install <module>` |
| Mirror not syncing | Check `GITLAB_TOKEN` / `GH_TOKEN` secrets |

## Glossary

- **script**: file with instructions to automate a task.
- **mirror**: identical copy of the repository on another platform.
- **dry-run**: simulation that changes nothing.

For more context: Instalador automático para macOS (Apple Silicon e Intel) que reproduce, con equivalentes nativos, el software instalado en un equipo Ubuntu 26.04.1 LTS. Antes de instalar, inspecciona el volumen, calcula cuántos GB caben y descarta lo que no cabe o no existe para macOS..

## Appendix: Windows

1. Install WSL2 with `wsl --install` and work from the Ubuntu distribution.
2. To sync mirrors from PowerShell, set `GITLAB_TOKEN` or `GH_TOKEN` and run the corresponding `.ps1` in `scripts/`.
3. Verify with `git status` and `git ls-remote` on both platforms.


## Appendix: Android

1. Install Termux from F-Droid (not Google Play) and run `pkg update && pkg install git openssh`.
2. Clone the repository: `git clone <url> && cd <repo>`.
3. To sync mirrors from your phone, set `GITLAB_TOKEN` or `GH_TOKEN` and run `scripts/mirror-to-gitlab.termux.sh` or `scripts/mirror-to-github.termux.sh`.
4. Verify with `git status`, `git ls-remote` and by checking the changes on the other platform.


## Appendix: Windows (.NET) version

1. Install the .NET 10 SDK and open PowerShell in `dotnet/MirrorNet`.
2. Publish with `dotnet publish -c Release -r win-x64 --self-contained false`.
3. Set `GITLAB_TOKEN` or `GH_TOKEN` and run `MirrorNet.exe --to=gitlab` or `--to=github`.
4. The program checks every `git` exit code and reports failures.
