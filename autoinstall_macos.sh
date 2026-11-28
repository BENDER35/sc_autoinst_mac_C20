#!/bin/bash
# autoinstall_macos.sh
# Autoinstalador para macOS del software inventariado en un equipo Ubuntu 26.04.1.
# Lee app-catalog.json, comprueba disco / arquitectura / versión de macOS e instala
# con Homebrew y pipx. No instala nada en Linux: ahí solo permite --list.
#
# Ejemplos:
#   ./autoinstall_macos.sh --list
#   ./autoinstall_macos.sh --dry-run
#   ./autoinstall_macos.sh --yes --report informe
#   ./autoinstall_macos.sh --category Navegacion,Multimedia --dry-run

set -uo pipefail

VERSION="1.0.0"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CATALOG="${SCRIPT_DIR}/app-catalog.json"
VOLUME="/"
RESERVE_GB=15
CATEGORIES=""
EXCLUDE=""
INCLUDE_OPTIONAL=false
DRY_RUN=false
LIST_ONLY=false
ASSUME_YES=false
FORCE=false
NO_UPDATE=false
ALLOW_ROSETTA=false
STRICT_SPACE=false
REPORT_BASE="${SCRIPT_DIR}/informe-macos"
REPORT_JSON=""
LOG_FILE=""
TMP_DIR=""
UNAME_S="$(uname -s)"
ARCH="$(uname -m 2>/dev/null || echo unknown)"
MACOS_VERSION=""

# --------------------------------------------------------------------------- helpers

usage() {
  cat <<'EOF'
Uso: autoinstall_macos.sh [opciones]

Opciones:
  --catalog RUTA        Catálogo JSON (por defecto app-catalog.json junto al script).
  --volume RUTA         Punto de montaje a comprobar (por defecto /).
  --reserve-gb N        GB a reservar para el sistema (por defecto 15).
  --category A,B        Instalar solo esas categorías (se puede repetir).
  --exclude ID,ID       Omitir esos IDs (se puede repetir).
  --include-optional    Incluir entradas opcionales (MacTeX, CrossOver, Whisky).
  --dry-run             Mostrar particiones, plan y espacio; no instala nada.
  --list                Listar el catálogo y salir (funciona también en Linux).
  --yes                 No pedir confirmación (NONINTERACTIVE para Homebrew).
  --force               Reinstalar aunque esté detectado como instalado.
  --no-update           No ejecutar 'brew update' antes de instalar.
  --allow-rosetta       Permitir instalar bajo Rosetta 2 en Apple Silicon.
  --strict-space        Abortar si no caben todas las aplicaciones.
  --report BASE         Escribir BASE.json y BASE.log.
  -h, --help            Esta ayuda.
  -V, --version         Versión del script.

Salida: 0 = correcto, 2 = fallos en instalaciones, 3 = requisito no cumplido.
EOF
}

log() {
  local line="$*"
  printf '%s\n' "$line"
  if [ -n "$LOG_FILE" ]; then
    printf '%s\n' "$line" >> "$LOG_FILE"
  fi
}

log_verbose() {
  if [ -n "$LOG_FILE" ]; then
    printf '%s\n' "$*" >> "$LOG_FILE"
  fi
}

die() {
  printf 'ERROR: %s\n' "$*" >&2
  if [ -n "$LOG_FILE" ]; then
    printf 'ERROR: %s\n' "$*" >> "$LOG_FILE"
  fi
  exit 3
}

has() { command -v "$1" >/dev/null 2>&1; }

to_gb() {
  # Convierte "931.5 GB", "2048 MB", "1073741824 Bytes" o bloques KB a GB.
  local raw="$1" num unit
  raw="${raw%% (*}"
  raw="$(printf '%s' "$raw" | sed -E 's/([0-9]),([0-9])/\1.\2/g; s/,//g' | awk '{print $1}')"
  unit="$(printf '%s' "$1" | awk '{print $2}' | tr '[:lower:]' '[:upper:]')"
  [ -n "$raw" ] || { printf '0\n'; return; }
  case "$unit" in
    TB*) awk -v n="$raw" 'BEGIN{printf "%.1f", n*1024}' ;;
    GB*) awk -v n="$raw" 'BEGIN{printf "%.1f", n}' ;;
    MB*) awk -v n="$raw" 'BEGIN{printf "%.2f", n/1024}' ;;
    KB*) awk -v n="$raw" 'BEGIN{printf "%.3f", n/1048576}' ;;
    BYTES*) awk -v n="$raw" 'BEGIN{printf "%.3f", n/1073741824}' ;;
    *) awk -v n="$raw" 'BEGIN{printf "%.1f", n/1048576}' ;; # df -k por defecto
  esac
}

ver_ge() {
  awk -v a="$1" -v b="$2" 'BEGIN{
    na=split(a,A,"."); nb=split(b,B,".");
    for(i=1;i<=3;i++){x=A[i]+0;y=B[i]+0;if(x>y)exit 0;if(x<y)exit 1}
    exit 0
  }'
}

csv_has() {
  # csv_has "a,b,c" "b" -> 0
  local csv="$1" needle="$2" item
  local oldifs="$IFS"
  IFS=','
  for item in $csv; do
    [ "$item" = "$needle" ] && { IFS="$oldifs"; return 0; }
  done
  IFS="$oldifs"
  return 1
}

# --------------------------------------------------------------------------- argumentos

while [ $# -gt 0 ]; do
  case "$1" in
    --catalog) CATALOG="$2"; shift 2 ;;
    --volume) VOLUME="$2"; shift 2 ;;
    --reserve-gb) RESERVE_GB="$2"; shift 2 ;;
    --category) CATEGORIES="${CATEGORIES:+$CATEGORIES,}$2"; shift 2 ;;
    --exclude) EXCLUDE="${EXCLUDE:+$EXCLUDE,}$2"; shift 2 ;;
    --include-optional) INCLUDE_OPTIONAL=true; shift ;;
    --dry-run) DRY_RUN=true; shift ;;
    --list) LIST_ONLY=true; shift ;;
    --yes) ASSUME_YES=true; shift ;;
    --force) FORCE=true; shift ;;
    --no-update) NO_UPDATE=true; shift ;;
    --allow-rosetta) ALLOW_ROSETTA=true; shift ;;
    --strict-space) STRICT_SPACE=true; shift ;;
    --report)
      REPORT_BASE="$2"; shift 2
      case "$REPORT_BASE" in
        *.json) REPORT_JSON="$REPORT_BASE"; LOG_FILE="${REPORT_BASE%.json}.log" ;;
        *) REPORT_JSON="${REPORT_BASE}.json"; LOG_FILE="${REPORT_BASE}.log" ;;
      esac
      ;;
    -h|--help) usage; exit 0 ;;
    -V|--version) printf '%s\n' "$VERSION"; exit 0 ;;
    *) printf 'Opción desconocida: %s\n\n' "$1" >&2; usage >&2; exit 3 ;;
  esac
done

if [ -z "$REPORT_JSON" ]; then
  REPORT_JSON="${REPORT_BASE}.json"
  LOG_FILE="${REPORT_BASE}.log"
fi
: > "$LOG_FILE" 2>/dev/null || { printf 'No se puede escribir %s\n' "$LOG_FILE" >&2; exit 3; }

# --------------------------------------------------------------------------- prerrequisitos

[ -f "$CATALOG" ] || die "No existe el catálogo: $CATALOG"

if ! has jq; then
  die "Falta jq. Instálalo con 'brew install jq' o ejecuta el script con Homebrew disponible."
fi

if $LIST_ONLY; then
  log "Catálogo: $CATALOG"
  jq -r '.apps[] | [.id,.category,.action,(.sizeMB|tostring),(.macosName//""),(.notes//"")] | @tsv' "$CATALOG" \
    | awk -F'\t' 'BEGIN{OFS="\t"; print "ID","CATEGORIA","ACCION","MB","MACOS","NOTAS"}
                  {print $1,$2,$3,$4,$5,$6}'
  log "Total: $(jq '.apps | length' "$CATALOG") entradas"
  exit 0
fi

if [ "$UNAME_S" != "Darwin" ] && [ "${SC_ALLOW_LINUX_DRYRUN:-0}" != "1" ]; then
  die "Este instalador solo se ejecuta en macOS (detectado: $UNAME_S). Usa --list para ver el catálogo."
fi

if [ "$ARCH" = "arm64" ]; then
  BREW_PREFIX="/opt/homebrew"
else
  BREW_PREFIX="/usr/local"
fi

if has xcode-select; then
  if ! xcode-select -p >/dev/null 2>&1; then
    log "AVISO: faltan las Xcode Command Line Tools (necesarias para Homebrew)."
    if $ASSUME_YES; then
      log "Ejecutando: xcode-select --install (puede requerir confirmación en la GUI)."
      xcode-select --install >/dev/null 2>&1 || true
    else
      printf 'Pulsa ENTER para ejecutar xcode-select --install o Ctrl+C para salir... '
      read -r _reply || true
      xcode-select --install >/dev/null 2>&1 || true
    fi
  fi
fi

ensure_brew() {
  if has brew; then
    eval "$(brew shellenv 2>/dev/null)" || true
    return 0
  fi
  if [ -x "$BREW_PREFIX/bin/brew" ]; then
    eval "$("$BREW_PREFIX/bin/brew" shellenv 2>/dev/null)" || true
    return 0
  fi
  log "Homebrew no está instalado. Instalándolo en $BREW_PREFIX ..."
  if $ASSUME_YES; then
    NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" >> "$LOG_FILE" 2>&1
  else
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" >> "$LOG_FILE" 2>&1
  fi
  [ -x "$BREW_PREFIX/bin/brew" ] || die "No se pudo instalar Homebrew. Revisa $LOG_FILE"
  eval "$("$BREW_PREFIX/bin/brew" shellenv 2>/dev/null)" || true
  local profile="$HOME/.zprofile"
  [ "$SHELL" = "/bin/bash" ] && profile="$HOME/.bash_profile"
  if ! grep -q 'brew shellenv' "$profile" 2>/dev/null; then
    printf '\neval "$("%s/bin/brew" shellenv)"\n' "$BREW_PREFIX" >> "$profile"
    log "Añadido Homebrew a $profile"
  fi
}

if ! $DRY_RUN; then
  ensure_brew
fi

if has brew; then
  if ! $DRY_RUN && ! $NO_UPDATE; then
    log "Actualizando Homebrew (puede tardar unos segundos)..."
    HOMEBREW_NO_AUTO_UPDATE=1 brew update >> "$LOG_FILE" 2>&1 || log "AVISO: brew update falló; se continúa con los datos disponibles."
  fi
fi

if [ "$ARCH" = "arm64" ] && $ALLOW_ROSETTA; then
  if ! arch -x86_64 /usr/bin/true >/dev/null 2>&1; then
    log "Instalando Rosetta 2 (requerido por algunas aplicaciones Intel)..."
    softwareupdate --install-rosetta --agree-to-license >> "$LOG_FILE" 2>&1 || log "AVISO: no se pudo instalar Rosetta 2."
  fi
fi

if has sw_vers; then
  MACOS_VERSION="$(sw_vers -productVersion 2>/dev/null)"
fi

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/sc-autoinst-mac.XXXXXX")"
trap 'rm -rf "$TMP_DIR"' EXIT

# --------------------------------------------------------------------------- disco

log "=== Disco ==="
log "Volumen analizado: $VOLUME"
DISK_TOTAL="0"; DISK_FREE="0"
if has diskutil; then
  DISK_INFO="$(diskutil info "$VOLUME" 2>/dev/null || true)"
  if [ -n "$DISK_INFO" ]; then
    raw_total="$(printf '%s\n' "$DISK_INFO" | awk -F': *' '/Disk Size|Container Total Space|Total Size/{print $2; exit}')"
    raw_free="$(printf '%s\n' "$DISK_INFO" | awk -F': *' '/Container Free Space|Volume Free Space|Free Space/{print $2; exit}')"
    DISK_TOTAL="$(to_gb "${raw_total:-0 KB}")"
    DISK_FREE="$(to_gb "${raw_free:-0 KB}")"
    log "$(printf '%s\n' "$DISK_INFO" | grep -E 'Device Identifier|Volume Name|Disk Size|Container Total Space|Container Free Space|Volume Free Space|File System Personality' | head -10)"
  fi
fi
if [ "$DISK_FREE" = "0" ] && has df; then
  df_line="$(df -k "$VOLUME" 2>/dev/null | awk 'NR==2{print $2, $3, $4}')"
  set -- $df_line
  DISK_TOTAL="$(to_gb "${1:-0} KB")"
  DISK_FREE="$(to_gb "${3:-0} KB")"
fi
USABLE_GB="$(awk -v f="$DISK_FREE" -v r="$RESERVE_GB" 'BEGIN{u=f-r; if(u<0)u=0; printf "%.2f",u}')"
log "Tamaño total del volumen/disco: ${DISK_TOTAL} GB"
log "Espacio libre: ${DISK_FREE} GB | Reserva: ${RESERVE_GB} GB | Utilizable: ${USABLE_GB} GB"
if has diskutil; then
  log "Particiones detectadas:"
  diskutil list 2>/dev/null | head -40 >> "$LOG_FILE"
  diskutil list 2>/dev/null | grep -E '^[[:space:]]*[0-9]+:|TYPE|IDENTIFIER' | head -12 || true
fi

# --------------------------------------------------------------------------- inventario local

log "=== Inventario de lo ya instalado ==="
mkdir -p "$TMP_DIR/check"
if has brew; then
  brew list --formula --versions 2>/dev/null | awk '{print $1}' > "$TMP_DIR/formulas.txt" || true
  brew list --cask --versions 2>/dev/null | awk '{print $1}' > "$TMP_DIR/casks.txt" || true
else
  : > "$TMP_DIR/formulas.txt"; : > "$TMP_DIR/casks.txt"
fi
if has pipx; then
  pipx list --short 2>/dev/null | awk '{print $1}' > "$TMP_DIR/pipx.txt" || true
else
  : > "$TMP_DIR/pipx.txt"
fi
log "Homebrew fórmulas: $(wc -l < "$TMP_DIR/formulas.txt" | tr -d ' ') | casks: $(wc -l < "$TMP_DIR/casks.txt" | tr -d ' ') | pipx: $(wc -l < "$TMP_DIR/pipx.txt" | tr -d ' ')"

is_installed() {
  local kind="$1" token="$2" file=""
  case "$kind" in
    cask) file="$TMP_DIR/casks.txt" ;;
    formula) file="$TMP_DIR/formulas.txt" ;;
    pipx) file="$TMP_DIR/pipx.txt" ;;
    *) return 1 ;;
  esac
  grep -Fxq "$token" "$file"
}

check_available() {
  # 0 si el token existe en Homebrew (o PyPI para pipx). Cache por token.
  local kind="$1" token="$2" cache="$TMP_DIR/check/${kind}_$(printf '%s' "$token" | tr '/@+.' '____')"
  [ -f "$cache" ] && { [ "$(cat "$cache")" = "ok" ]; return $?; }
  if [ "$kind" = "pipx" ]; then
    if curl -fsSL --max-time 20 "https://pypi.org/pypi/${token}/json" >/dev/null 2>&1; then
      printf 'ok\n' > "$cache"; return 0
    fi
  elif has brew; then
    local flag="--formula"; [ "$kind" = "cask" ] && flag="--cask"
    if brew info --json=v2 "$flag" "$token" >/dev/null 2>&1; then
      printf 'ok\n' > "$cache"; return 0
    fi
  else
    if curl -fsSL --max-time 20 "https://formulae.brew.sh/api/${kind}/${token}.json" | jq -e 'if type=="array" then length>0 else has("token") or has("name") end' >/dev/null 2>&1; then
      printf 'ok\n' > "$cache"; return 0
    fi
  fi
  printf 'no\n' > "$cache"; return 1
}

# --------------------------------------------------------------------------- plan

log "=== Plan ==="
PLAN="$TMP_DIR/plan.tsv"
: > "$PLAN"

jq -r '.apps[] | [
  .id, .name, (.category//""), .action, (.sizeMB|tostring),
  (if .cask then "cask" elif .formula then "formula" elif .pipx then "pipx" else "none" end),
  (.cask // .formula // .pipx // ""), (.arch//"any"), (.minMacOS//""),
  (.optional|tostring), (.notes//""), (.macosName//"")
] | @tsv' "$CATALOG" | tr '\011' '\037' > "$TMP_DIR/catalog.usv"

# Usamos US (0x1F) como separador: TAB es "IFS whitespace" y colapsa campos vacíos.
while IFS=$'\037' read -r id name category action size kind token app_arch minmac optional notes macos_name; do
  [ -n "$id" ] || continue
  if [ -n "$CATEGORIES" ] && ! csv_has "$CATEGORIES" "$category"; then continue; fi
  if [ -n "$EXCLUDE" ] && csv_has "$EXCLUDE" "$id"; then continue; fi

  status="instalar"; reason=""
  if [ "$action" != "install" ]; then
    case "$action" in
      native) status="nativo"; reason="Ya incluido en macOS: ${macos_name:-$name}" ;;
      manual) status="manual"; reason="Requiere descarga/manual: ${notes:-$macos_name}" ;;
      skip) status="omitido"; reason="Sin equivalente directo o no aplica. ${notes:-}" ;;
    esac
  elif [ "$optional" = "true" ] && ! $INCLUDE_OPTIONAL; then
    status="opcional"; reason="Requiere --include-optional"
  elif [ "$ARCH" = "arm64" ] && [ "$app_arch" = "intel-only" ] && ! $ALLOW_ROSETTA; then
    status="arquitectura"; reason="Solo Intel; usa --allow-rosetta"
  elif [ "$ARCH" != "arm64" ] && [ "$app_arch" = "arm64" ]; then
    status="arquitectura"; reason="Solo Apple Silicon"
  elif [ -n "$minmac" ] && [ -n "$MACOS_VERSION" ] && ! ver_ge "$MACOS_VERSION" "$minmac"; then
    status="version"; reason="Requiere macOS $minmac o superior"
  elif ! $FORCE && is_installed "$kind" "$token"; then
    status="ya-instalado"; reason="Detectado en el inventario local"
  elif [ "$kind" = "none" ]; then
    status="sin-gestor"; reason="Sin cask/formula/pipx"
  else
    if ! $DRY_RUN || check_available "$kind" "$token"; then
      :
    else
      status="no-disponible"; reason="Token no encontrado en $kind"
    fi
  fi
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
    "$id" "$name" "$category" "$action" "$size" "$kind" "$token" \
    "$status" "$reason" "$notes" "$macos_name" >> "$PLAN"
done < "$TMP_DIR/catalog.usv"

# Comprobación de espacio: se omiten las entradas más grandes hasta que quepan.
NEEDED="$(awk -F'\t' '$8=="instalar"{s+=$5} END{print s+0}' "$PLAN")"
log "Espacio estimado a instalar: ${NEEDED} MB ($(awk -v n="$NEEDED" 'BEGIN{printf "%.2f",n/1024}') GB)"
awk -F'\t' -v OFS='\t' '$8=="instalar"{print $1,$5}' "$PLAN" | sort -t$'\t' -k2,2nr > "$TMP_DIR/biggest.tsv"
while IFS=$'\t' read -r bid bsize; do
  awk -v n="$NEEDED" -v u="$USABLE_GB" 'BEGIN{exit !(n > u*1024)}' || break
  awk -F'\t' -v OFS='\t' -v id="$bid" '$1==id && $8=="instalar"{$8="sin-espacio";$9="No cabe en el volumen seleccionado"} {print}' "$PLAN" > "$TMP_DIR/plan.new" && mv "$TMP_DIR/plan.new" "$PLAN"
  NEEDED=$((NEEDED - bsize))
done < "$TMP_DIR/biggest.tsv"
NEEDED="$(awk -F'\t' '$8=="instalar"{s+=$5} END{print s+0}' "$PLAN")"
log "Plan final: ${NEEDED} MB ($(awk -v n="$NEEDED" 'BEGIN{printf "%.2f",n/1024}') GB) dentro de ${USABLE_GB} GB utilizable"
PLAN_OUT="${REPORT_JSON%.json}.tsv"
cp "$PLAN" "$PLAN_OUT" 2>/dev/null || true

if $STRICT_SPACE; then
  if awk -F'\t' '$8=="sin-espacio"{found=1} END{exit !found}'; then
    die "Con --strict-space: hay aplicaciones que no caben en $VOLUME."
  fi
fi

printf '%-22s %-14s %-8s %-16s %s\n' "ID" "CATEGORIA" "MB" "ESTADO" "GESTOR/RAZON"
awk -F'\t' 'BEGIN{OFS="\t"} {printf "%-22s %-14s %-8s %-16s %s\n",$1,$3,$5,$8,($7!=""?$6":"$7:$9)}' "$PLAN" | head -60
TOTAL_PLAN="$(wc -l < "$PLAN" | tr -d ' ')"
[ "$TOTAL_PLAN" -gt 60 ] && log "... y $((TOTAL_PLAN - 60)) entradas más (consulta el informe JSON)."

# --------------------------------------------------------------------------- informe

build_report() {
  local out="$1" exit_code="$2" installed="$3" failed="$4"
  jq -R -s 'split("\n") | map(select(length > 0) | split("\t")) |
    map({id:.[0], name:.[1], category:.[2], action:.[3], sizeMB:(.[4]|tonumber),
         manager:.[5], token:.[6], status:.[7], reason:.[8], notes:.[9], macosName:.[10]})' "$PLAN" > "$TMP_DIR/apps.json"
  local counts total_install optional_count
  counts="$(awk -F'\t' '{c[$8]++} END{for(k in c) printf "\"%s\":%d,",k,c[k]}' "$PLAN" | sed 's/,$//')"
  total_install="$(awk -F'\t' '$8=="instalar"{s+=$5} END{print s+0}' "$PLAN")"
  optional_count="$(awk -F'\t' '$8=="opcional"{n++} END{print n+0}' "$PLAN")"
  jq -n \
    --arg generated "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
    --arg version "$VERSION" \
    --arg os "$UNAME_S" \
    --arg arch "$ARCH" \
    --arg macos "$MACOS_VERSION" \
    --arg volume "$VOLUME" \
    --arg disk_total "$DISK_TOTAL" \
    --arg disk_free "$DISK_FREE" \
    --arg reserve "$RESERVE_GB" \
    --arg usable "$USABLE_GB" \
    --argjson needed "$total_install" \
    --argjson optional "$optional_count" \
    --argjson installed "$installed" \
    --argjson failed "$failed" \
    --argjson exitcode "$exit_code" \
    --argjson counts "{$counts}" \
    --slurpfile apps "$TMP_DIR/apps.json" \
    '{
      generatedAt:$generated, scriptVersion:$version,
      system:{os:$os, arch:$arch, macosVersion:$macos},
      disk:{volume:$volume, totalGB:($disk_total|tonumber), freeGB:($disk_free|tonumber),
            reserveGB:($reserve|tonumber), usableGB:($usable|tonumber), neededMB:$needed},
      summary:{planned:($apps[0]|length), installed:$installed, failed:$failed,
               optionalSkipped:$optional, byStatus:$counts, exitCode:$exitcode},
      apps:$apps[0]
    }' > "$out"
}

# --------------------------------------------------------------------------- ejecución

if $DRY_RUN; then
  build_report "$REPORT_JSON" 0 0 0
  log "Simulación terminada. No se instaló nada."
  log "Informe: $REPORT_JSON | Log: $LOG_FILE"
  exit 0
fi

printf '\nSe instalarán %s aplicaciones (%s MB). ¿Continuar? [s/N] ' \
  "$(awk -F'\t' '$8=="instalar"{n++} END{print n+0}' "$PLAN")" \
  "$(awk -F'\t' '$8=="instalar"{s+=$5} END{print s+0}' "$PLAN")"
if ! $ASSUME_YES; then
  read -r answer || answer=""
  case "$answer" in
    s|S|si|SI|Si|y|Y|yes|YES) ;;
    *) log "Cancelado por el usuario."; build_report "$REPORT_JSON" 0 0 0; exit 0 ;;
  esac
fi

INSTALLED_COUNT=0
FAILED_COUNT=0
while IFS=$'\t' read -r id name category action size kind token status reason notes macos_name; do
  [ "$status" = "instalar" ] || continue
  log "[INSTALL] $name ($kind: $token) ..."
  ok=0
  case "$kind" in
    cask)
      brew install --cask "$token" >> "$LOG_FILE" 2>&1 && ok=1
      ;;
    formula)
      brew install "$token" >> "$LOG_FILE" 2>&1 && ok=1
      ;;
    pipx)
      if ! has pipx; then
        brew install pipx >> "$LOG_FILE" 2>&1 || true
        has pipx && pipx ensurepath >> "$LOG_FILE" 2>&1 || true
      fi
      if has pipx; then
        pipx install "$token" >> "$LOG_FILE" 2>&1 && ok=1
      fi
      ;;
  esac
  if [ "$ok" -eq 1 ]; then
    INSTALLED_COUNT=$((INSTALLED_COUNT + 1))
    log "  OK"
  else
    FAILED_COUNT=$((FAILED_COUNT + 1))
    log "  FALLÓ (detalles en $LOG_FILE)"
  fi
done < "$PLAN"

EXIT_CODE=0
[ "$FAILED_COUNT" -gt 0 ] && EXIT_CODE=2
build_report "$REPORT_JSON" "$EXIT_CODE" "$INSTALLED_COUNT" "$FAILED_COUNT"
log "=== Resumen ==="
log "Instaladas: $INSTALLED_COUNT | Fallidas: $FAILED_COUNT"
log "Informe: $REPORT_JSON | Log: $LOG_FILE"
exit "$EXIT_CODE"
