# Guía didáctica — autoinstalador Linux → macOS

Esta guía explica **qué hace cada paso** del script y cómo usarlo con seguridad.
Está pensada para quien migrate de Ubuntu a macOS y quiera recuperar su software.

## 1. Antes de empezar

Necesitas:

- Un Mac con macOS 12 o superior.
- Internet (Homebrew descargaseveral cientos de MB).
- Un usuario con permisos de administrador para instalar Homebrew y algunos casks.

El script **no borra nada**. Solo instala paquetes y escribe tres archivos de
informe junto al lugar que indiques con `--report`.

## 2. Entender el inventario

`inventory-linux.json` se generó en el equipo Ubuntu con:

```bash
bash tools/inventory_linux.sh
```

Guarda:

- paquetes APT instalados a petición (`apt-mark showmanual`),
- snaps, Flatpaks, entradas `.desktop`, fórmulas de Linuxbrew y paquetes pipx.

`app-catalog.json` es el resultado de aplicar equivalencias. Cada entrada dice
si se instala (`install`), ya viene en macOS (`native`), requiere descarga
manual (`manual`) o no tiene sentido (`skip`).

> Las bibliotecas del sistema (`libgtk`, `libssl`, etc.) no se trasladan: macOS
> trae las suyas y Homebrew gestiona las dependencias.

## 3. Probar sin instalar

```bash
./autoinstall_macos.sh --dry-run --report practica
```

Observa la salida:

1. **Disco.** Muestra el volumen analizado, su tamaño, el libre y la reserva.
   El espacio utilizable es `libre − reserva`.
2. **Inventario.** Cuenta lo que ya tiene Homebrew y pipx.
3. **Plan.** Una tabla con `ID`, categoría, MB, estado y gestor.
4. **Informe.** Se crean `practica.json`, `practica.log` y `practica.tsv`.

Estados que verás:

| Estado | Significado |
|---|---|
| `instalar` | Entrada instalable y con espacio. |
| `ya-instalado` | Ya detectada; se omite salvo `--force`. |
| `no-disponible` | El token ya no existe en Homebrew/PyPI. |
| `sin-espacio` | Se omitió porque no cabía. |
| `opcional` | Requiere `--include-optional`. |
| `arquitectura` | No es compatible con tu chip. |
| `nativo` | macOS ya lo incluye. |
| `manual` | Necesitas descargarlo tú. |
| `omitido` | No aplica o se sustituye por otro equivalente. |

### Ejercicio

Busca `filezilla` en el informe. Verás que el estado es `instalar` pero el
gestor es `cask:cyberduck`: FileZilla no tiene cask y se usa Cyberduck como
equivalente.

## 4. Instalar de verdad

```bash
./autoinstall_macos.sh --yes --report instalacion
```

Si no usas `--yes`, el script pregunta confirmación. Durante la instalación:

- Homebrew instala casks (apps con interfaz) y fórmulas (herramientas CLI).
- `pipx` instala herramientas Python aisladas.
- Cada comando se escribe en `instalacion.log`.

Al terminar verás `Instaladas:` y `Fallidas:`. Si hay fallos, el código de salida
es `2`; abre el log y busca la línea `[INSTALL]` correspondiente.

## 5. Instalar por partes

Conviene empezar por categorías pequeñas:

```bash
./autoinstall_macos.sh --category Navegacion --dry-run
./autoinstall_macos.sh --category Navegacion --yes --report navegacion
./autoinstall_macos.sh --category Multimedia,Productividad --dry-run
```

O excluir aplicaciones concretas:

```bash
./autoinstall_macos.sh --exclude docker-desktop,mactex --dry-run
```

## 6. Casos especiales

### Apple Silicon (M1/M2/M3/M4)

El script detecta `arm64` con `uname -m`. Las entradas marcadas como
`intel-only` se omiten. Si necesitas una app Intel:

```bash
softwareupdate --install-rosetta --agree-to-license
./autoinstall_macos.sh --allow-rosetta --dry-run
```

### Poco espacio

Ajusta la reserva:

```bash
./autoinstall_macos.sh --reserve-gb 25 --dry-run
```

O usa `--strict-space` para que falle si algo no cabe en vez de omitirlo.

### Aplicaciones manuales

Ocho entradas requieren intervención: RealVNC Viewer, DroidCam, Wireshark GUI,
SSHFS (macFUSE), Packer, Packet Tracer, AutoFirma y Rosetta. El campo `reason`
del informe indica qué descargar.

## 7. Verificar el catálogo

```bash
python3 tools/verify_catalog.py
```

Comprueba estructura, IDs únicos y que cada token existe en la API de Homebrew
o en PyPI. Si Homebrew cambia un nombre, el script avisará.

## 8. Resolución de problemas

| Síntoma | Solución |
|---|---|
| `Falta jq` | `brew install jq` o instala Homebrew primero. |
| `xcode-select --install` | Acepta la instalación desde la ventana de macOS. |
| `brew update` falla | Usa `--no-update`; se instalará con la información local. |
| Un cask pide contraseña | Es normal: Homebrew usa sudo para apps de sistema. |
| `pipx install` falla | `pipx ensurepath` y vuelve a abrir la terminal. |
| El informe sale vacío | Revisa que el catálogo exista y que `jq` esté disponible. |

## 9. Espejo y release

El proyecto se sincroniza automáticamente entre GitHub y GitLab. Consulta
[MIRROR.md](MIRROR.md) para ver cómo comprobar que ambos lados tienen el mismo
hash. La release `v1.0.0` incluye un ZIP con el script, el catálogo, el
inventario y esta documentación.
