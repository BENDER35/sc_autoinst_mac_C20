# Guía didáctica — autoinstalador Linux → macOS (n'asturianu)

Esta guía esplica **qué fai cada pasu** del script y cómo usalu con tranquilidá.
Va dirixida a quien pase d'Ubuntu a macOS y quiera recuperar el so software.

## 1. Antes d'empezar

Precises:

- Un Mac con macOS 12 o superior.
- Internet (Homebrew baxa dellos cientos de MB).
- Una cuenta con permisos d'alministrador pa Homebrew y dalgún cask.

El script **non borra nada**. Namás instala paquetes y escribe tres archivos
d'informe nel llugar que-y digas con `--report`.

## 2. Entender l'inventariu

`inventory-linux.json` xeneróse nel ordenador Ubuntu con:

```bash
bash tools/inventory_linux.sh
```

Ellí guarden:

- paquetes APT instalaos a mano (`apt-mark showmanual`),
- snaps, Flatpaks, entraes `.desktop`, fórmules de Linuxbrew y paquetes pipx.

`app-catalog.json` ye'l resultáu d'aplicar equivalencies. Cada entrada diz si
se instala (`install`), yá vien en macOS (`native`), rique descarga a mano
(`manual`) o nun s'aplica (`skip`).

> Les biblioteques del sistema (`libgtk`, `libssl`, …) non se treslladen: macOS
> trai les suyes y Homebrew resuelve les dependencies.

## 3. Probar primero ensin instalar

```bash
./autoinstall_macos.sh --dry-run --report practica
```

Mira la salida:

1. **Discu.** Amuesa'l volume, el tamañu, l'espaciu llibre y la reserva.
   L'espaciu aprovechable ye `llibre − reserva`.
2. **Inventariu.** Cuenta lo que yá tienen Homebrew y pipx.
3. **Plan.** Una tabla con `ID`, categoría, MB, estáu y xestor.
4. **Informe.** Créanse `practica.json`, `practica.log` y `practica.tsv`.

Estaos que vas ver:

| Estáu | Qu'quier dicir |
|---|---|
| `instalar` | Pue instalase y cabe. |
| `ya-instalado` | Yá tá detectáu; sálvase salvu `--force`. |
| `no-disponible` | El token yá nun esiste en Homebrew/PyPI. |
| `sin-espacio` | Saltóse porque nun cabía. |
| `opcional` | Rique `--include-optional`. |
| `arquitectura` | Nun ye compatible col chip. |
| `nativo` | macOS yá lo trai. |
| `manual` | Has de baxalu tu. |
| `omitido` | Nun s'aplica o sustitúyese por otru equivalente. |

### Exerciciu

Busca `filezilla` nel informe. L'estáu ye `instalar`, pero'l xestor ye
`cask:cyberduck`: FileZilla nun tien cask y emplégase Cyberduck como
equivalente en macOS.

## 4. Instalar de verdá

```bash
./autoinstall_macos.sh --yes --report instalacion
```

Si nun usas `--yes`, el script pregunta confirmación. Mientres instala:

- Homebrew instala casks (apps con interfaz) y fórmules (ferramientes CLI).
- `pipx` instala ferramientes Python aisllaes.
- Cada comando queda escritu en `instalacion.log`.

Al acabar ves `Instaladas:` y `Fallidas:`. Si hai fallos, el códigu de salida
ye `2`; abre'l log y busca la llinia `[INSTALL]` correspondiente.

## 5. Instalar por partes

Meyor empezar con categoríes pequeñes:

```bash
./autoinstall_macos.sh --category Navegacion --dry-run
./autoinstall_macos.sh --category Navegacion --yes --report navegacion
./autoinstall_macos.sh --category Multimedia,Productividad --dry-run
```

O escluyir entraes concretes:

```bash
./autoinstall_macos.sh --exclude docker-desktop,mactex --dry-run
```

## 6. Casos especiales

### Apple Silicon (M1/M2/M3/M4)

El script detecta `arm64` con `uname -m`. Les entraes marcaes como
`intel-only` sáltense. Si necesites una app Intel:

```bash
softwareupdate --install-rosetta --agree-to-license
./autoinstall_macos.sh --allow-rosetta --dry-run
```

### Poco espaciu nel discu

Ajusta la reserva:

```bash
./autoinstall_macos.sh --reserve-gb 25 --dry-run
```

O usa `--strict-space` pa que falle en vez de saltar entraes.

### Aplicaciones manuales

Ocho entraes riquen intervención: RealVNC Viewer, DroidCam, la GUI de
Wireshark, SSHFS (macFUSE), Packer, Packet Tracer, AutoFirma y Rosetta. El campu
`reason` del informe dizte qué has baxar.

## 7. Comprobar el catálogu

```bash
python3 tools/verify_catalog.py
```

Comprueba la estructura, IDs únicos y que cada token esiste na API de Homebrew
o en PyPI. Si Homebrew camuda un nome, l'avisu apaez ellí.

## 8. Si da problemes

| Síntoma | Solución |
|---|---|
| `Falta jq` | `brew install jq` o instala Homebrew primero. |
| `xcode-select --install` | Acepta la ventana de macOS. |
| `brew update` falla | Usa `--no-update`. |
| Un cask pide contraseña | Ye normal: Homebrew usa sudo. |
| `pipx install` falla | `pipx ensurepath` y vuelve a abrir la terminal. |
| L'informe sale vacíu | Mira que'l catálogu esista y que `jq` esté disponible. |

## 9. Espeyu y release

El proyeutu sincronízase automáticamente ente GitHub y GitLab. Mira
[MIRROR.md](MIRROR.md) pa comprobar que dambos llaos tienen el mesmu hash de
commit. La release `v1.0.0` trai un ZIP col script, catálogu, inventariu y
esta documentación.
