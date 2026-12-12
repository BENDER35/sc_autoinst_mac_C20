# Mirror Status
- GitHub: https://github.com/BENDER35/sc_autoinst_mac_C20
- GitLab: https://gitlab.com/BENDER_5000/sc_autoinst_mac_C20

This project is mirrored between GitHub and GitLab for backup and accessibility.


Instalador automático para **macOS (Apple Silicon e Intel)** que reproduce, con
equivalentes nativos, el software instalado en un equipo Ubuntu 26.04.1 LTS.
Antes de instalar, inspecciona el volumen, calcula cuántos GB caben y descarta lo
que no cabe o no existe para macOS.

**Idiomas:** [Español](docs/GUIA-DIDACTICA-ES.md) · [English](docs/GUIDE-EN.md) · [Asturianu](docs/GUIDA-DIDACTICA-AST.md)

---

## Qué hace

1. **Inventario.** `inventory-linux.json` contiene el inventario real de este
   equipo: 521 paquetes APT manuales, 25 snaps, 54 Flatpaks, 248 entradas
   `.desktop`, 14 fórmulas de Linuxbrew y 13 paquetes pipx. De ahí se deriva
   `app-catalog.json` (206 entradas).
2. **Disco.** Lee `diskutil info /`, muestra tamaño del volumen/disco, libre,
   usado y particiones (`diskutil list`), y aplica una reserva de 15 GB.
3. **Comprobación de espacio.** Suma el tamaño instalado estimado de lo que
   falta y omite las entradas más grandes hasta que el plan quepa.
4. **Compatibilidad.** Detecta Apple Silicon / Intel, versión de macOS y si
   el token existe en Homebrew o PyPI. Respeta `minMacOS` y `arch`.
5. **Detección de ya instalados.** Cruza `brew list --formula`,
   `brew list --cask` y `pipx list --short`.
6. **Instalación.** Prueba `brew install --cask` → `brew install` → `pipx install`.
   Todo queda registrado en un informe JSON, un log y un TSV con el plan.

## Requisitos

- macOS 12 o superior (algunas apps requieren 13+).
- Conexión a Internet.
- Homebrew se instala solo si falta (y también las Xcode Command Line Tools).
- Para entradas `pipx`, se instala `pipx` automáticamente.

## Uso rápido

```bash
# 1. Ver el catálogo completo (funciona también en Linux)
./autoinstall_macos.sh --list

# 2. Ver discos, plan y espacio sin instalar nada
./autoinstall_macos.sh --dry-run

# 3. Instalar todo con reserva de 15 GB y guardar informe
./autoinstall_macos.sh --yes --report informe

# 4. Solo navegadores y multimedia, en modo simulación
./autoinstall_macos.sh --category Navegacion,Multimedia --dry-run

# 5. Incluir las opciones grandes (MacTeX, CrossOver, Whisky)
./autoinstall_macos.sh --include-optional --dry-run
```

### Parámetros

| Parámetro | Descripción |
|---|---|
| `--catalog RUTA` | Catálogo JSON (por defecto `app-catalog.json`). |
| `--volume RUTA` | Punto de montaje a verificar (por defecto `/`). |
| `--reserve-gb N` | GB reservados para el sistema (15 por defecto). |
| `--category A,B` | Filtrar categorías; se puede repetir. |
| `--exclude ID,ID` | Omitir IDs; se puede repetir. |
| `--include-optional` | Instalar también entradas opcionales. |
| `--dry-run` | Simular: muestra disco y plan, no instala. |
| `--list` | Listar catálogo y salir. |
| `--yes` | Sin preguntas (Homebrew usa `NONINTERACTIVE=1`). |
| `--force` | Reinstalar aunque ya esté detectado. |
| `--no-update` | No ejecutar `brew update`. |
| `--allow-rosetta` | Permitir apps Intel bajo Rosetta 2. |
| `--strict-space` | Abortar si algo no cabe. |
| `--report BASE` | Escribe `BASE.json`, `BASE.log` y `BASE.tsv`. |

Código de salida: `0` correcto · `2` fallos de instalación · `3` requisito no cumplido.

## Formato del catálogo

```json
{
  "id": "firefox",
  "name": "Mozilla Firefox",
  "origin": "Snap: firefox",
  "macosName": "Mozilla Firefox",
  "category": "Navegacion",
  "action": "install",
  "sizeMB": 300,
  "cask": "firefox",
  "formula": null,
  "pipx": null,
  "arch": "any",
  "minMacOS": null,
  "optional": false,
  "notes": ""
}
```

- `action`: `install` (se instala), `native` (macOS ya lo incluye), `manual`
  (requiere intervención) o `skip` (no aplica / se sustituye).
- `sizeMB`: espacio **instalado** estimado, no tamaño del descargable.
- `cask`/`formula`/`pipx`: identificador en cada gestor; `null` si no aplica.
- `arch`: `any`, `arm64`, `intel-rosetta` o `intel-only`.
- `optional`: solo se instala con `--include-optional`.

Para regenerar o verificar el catálogo:

```bash
python3 tools/build_catalog.py > app-catalog.json
python3 tools/verify_catalog.py        # consulta Homebrew API y PyPI
bash tools/inventory_linux.sh          # regenera inventory-linux.json (en Linux)
```

## Equivalencias destacadas

| Linux | macOS | Observación |
|---|---|---|
| Wine, Bottles, Lutris, Protontricks | CrossOver / Whisky | Opcionales; las apps nativas no las necesitan. |
| Flatpak, Flatseal, Warehouse | Homebrew / App Store | Gestores propios de Linux. |
| GParted, `parted`, `fdisk` | Utilidad de Discos / `diskutil` | Incluido en macOS. |
| Timeshift | Time Machine | Incluido en macOS. |
| Seahorse | Llavero (Keychain) | Incluido en macOS. |
| K3B, Brasero | Grabación de Finder | Incluido en macOS. |
| Kazam, vokoscreenNG | OBS Studio | Mismo propósito. |
| Okular, xpdf | Vista previa + Poppler | Visor nativo y utilidades CLI. |
| FileZilla | Cyberduck | No hay cask de FileZilla. |
| QEMU, Virt-Manager, GNOME Boxes | UTM | Virtualización de escritorio. |
| GNOME Web, Midori | Safari / Firefox | Sustitución funcional. |
| Waydroid | Emulador de Android Studio | Waydroid depende del kernel Linux. |
| HTTrack (interfaz web) | `httrack` CLI | La GUI web no existe en macOS. |
| xrdp, OpenSSH Server | Compartir pantalla / Inicio remoto | Nativo. |
| GZDoom, DOSBox, RetroArch | Iguales | Disponibles en Homebrew. |
| `ytDownloader`, Parabolic | `yt-dlp` | Motor CLI común. |

## Informe y limitaciones

`--report informe` genera:

- `informe.json`: disco, reserva, sistema, resumen por estado y detalle por app.
- `informe.log`: traza completa de `brew`/`pipx`.
- `informe.tsv`: el plan exacto aplicado (útil para auditar).

Los tamaños son estimaciones; las cachés de Homebrew y los modelos de Ollama
pueden ocupar bastante más. Algunos casks piden sudo o licencia (TeamViewer,
CrossOver, Packet Tracer, AutoFirma). No se instalan controladores ni
actualizaciones del sistema.

## Espejos y release

- GitHub: https://github.com/BENDER35/sc_autoinst_mac_C20
- GitLab: https://gitlab.com/BENDER_5000/sc_autoinst_mac_C20
- Sincronización automática **bidireccional** en `main` con marcador
  `[skip mirror]` para evitar bucles: [docs/MIRROR.md](docs/MIRROR.md).
- Release `v1.0.0`: `sc_autoinst_mac_C20_v1.0.0.zip`.

## Licencia

MIT. Ver [LICENSE](LICENSE).

## Uso en Windows

- **WSL2 (recomendado):** `wsl --install`, después abre Ubuntu y ejecuta los scripts `.sh` como en Linux.
- **PowerShell nativo:** los scripts de espejo tienen versión `.ps1` en `scripts/`:

```powershell
$env:GITLAB_TOKEN = "tu-token-de-gitlab"
.\scripts\mirror-to-gitlab.ps1
$env:GH_TOKEN = "tu-token-de-github"
.\scripts\mirror-to-github.ps1
```

- Si el script principal solo existe en Bash, ejecútalo desde WSL o Git Bash.


## Uso en Android

- **Termux (recomendado):** instala Termux desde F-Droid y ejecuta `pkg update && pkg install git openssh`; después clona el repositorio con `git clone <url>`.
- **Scripts de espejo para Termux:** están en `scripts/` con el sufijo `.termux.sh`:

```bash
export GITLAB_TOKEN="tu-token-de-gitlab"
./scripts/mirror-to-gitlab.termux.sh
export GH_TOKEN="tu-token-de-github"
./scripts/mirror-to-github.termux.sh
```

- Los scripts `.sh` originales también funcionan en Termux. Si alguna herramienta requiere escritorio, usa `proot-distro install ubuntu`.


## Versión Windows (.NET)

El espejo también está implementado en C#/.NET 10 en `dotnet/MirrorNet`:

```powershell
cd dotnet\MirrorNet
dotnet publish -c Release -r win-x64 --self-contained false
$env:GITLAB_TOKEN = "tu-token-de-gitlab"
.\bin\Release\net10.0\win-x64\publish\MirrorNet.exe --to=gitlab
$env:GH_TOKEN = "tu-token-de-github"
.\bin\Release\net10.0\win-x64\publish\MirrorNet.exe --to=github
```

Los repositorios de destino ya vienen configurados en `mirror.json`; también puedes indicarlos con `--repo=owner/name.git`.

<!-- PLATAFORMAS:INICIO -->
## Plataformas: Windows · Android (APK) · Termux y espejo GitHub <-> GitLab

| Plataforma | Versión en este repo | Uso |
|---|---|---|
| Linux | Programa principal del repo (`autoinstall_macos.sh`) | Ejecuta el programa como indica el README principal |
| Windows | `windows/sc-autoinst-mac-c20.cmd` / `windows/sc-autoinst-mac-c20.ps1` | `powershell -ExecutionPolicy Bypass -File windows\sc-autoinst-mac-c20.ps1 --list` · `windows\sc-autoinst-mac-c20.cmd` |
| Android (APK) | `android/sc-autoinst-mac-c20.apk` (WebView + puente a Termux) | Instala el APK y pulsa «Ejecutar en Termux» (requiere Termux de F-Droid) |
| Termux | `termux/sc-autoinst-mac-c20.sh` | `bash termux/sc-autoinst-mac-c20.sh --install` · `bash termux/sc-autoinst-mac-c20.sh --list` · `bash termux/sc-autoinst-mac-c20.sh --run 1` |

- **Espejo bidireccional automático:** GitHub: https://github.com/BENDER35/sc_autoinst_mac_C20 · GitLab: https://gitlab.com/BENDER_5000/sc_autoinst_mac_C20
- GitLab → GitHub: *push mirror* nativo de GitLab (Settings → Repository → Mirroring) + respaldo `mirror-pull-gitlab.yml`.
- GitHub → GitLab: workflow `mirror-to-gitlab.yml` + `scripts/mirror.sh --to gitlab` (sin `--force`; si diverge, avisa).
- Verificar sin escribir: `bash scripts/mirror.sh --to gitlab --verify` y `bash scripts/mirror.sh --to github --verify`.
- Detalle completo y comandos de compilación: [`PLATAFORMAS.md`](PLATAFORMAS.md).
<!-- PLATAFORMAS:FIN -->
