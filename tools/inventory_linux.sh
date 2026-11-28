#!/bin/bash
# Regenera inventory-linux.json en el equipo GNU/Linux de origen.
# No instala nada: solo inventaria APT, Snap, Flatpak, Linuxbrew, pipx y .desktop.
set -euo pipefail

OUT="${1:-inventory-linux.json}"

python3 - "$OUT" <<'PY'
import datetime, json, os, subprocess, sys

def run(cmd):
    try:
        return subprocess.run(cmd, shell=True, capture_output=True, text=True, timeout=90).stdout
    except Exception:
        return ""

apt = [x.strip() for x in run("apt-mark showmanual 2>/dev/null").splitlines() if x.strip()]
snaps = []
for line in run("snap list 2>/dev/null").splitlines()[1:]:
    col = line.split()
    if len(col) >= 4:
        snaps.append({"name": col[0], "version": col[1], "revision": col[2], "publisher": col[3]})
flat = []
for line in run("flatpak list --app --columns=application,name,version,origin 2>/dev/null").splitlines():
    c = line.split("\t")
    flat.append({
        "id": c[0] if c else "", "name": c[1] if len(c) > 1 else "",
        "version": c[2] if len(c) > 2 else "", "origin": c[3] if len(c) > 3 else "",
    })
brew_cmd = "/home/linuxbrew/.linuxbrew/bin/brew"
brew = [x.strip() for x in run(f"{brew_cmd} leaves --installed-on-request 2>/dev/null").splitlines() if x.strip()]
pipx = [x.split()[0] for x in run("pipx list --short 2>/dev/null").splitlines() if x.strip()]
desk = []
for f in sorted(os.listdir("/usr/share/applications")) if os.path.isdir("/usr/share/applications") else []:
    if not f.endswith(".desktop"):
        continue
    name = ""
    for line in open("/usr/share/applications/" + f, encoding="utf-8", errors="replace"):
        if line.startswith("Name="):
            name = line.split("=", 1)[1].strip()
            break
    desk.append({"file": f, "name": name})

os_release = open("/etc/os-release", encoding="utf-8", errors="replace").read()
pretty = os_release.split('PRETTY_NAME="')[1].split('"')[0] if 'PRETTY_NAME="' in os_release else "GNU/Linux"
home_bin = os.path.expanduser("~/.local/bin")
data = {
    "generatedAt": datetime.datetime.now().astimezone().isoformat(timespec="seconds"),
    "sourceSystem": {"os": pretty, "arch": os.uname().machine, "host": os.uname().nodename},
    "counts": {
        "aptManual": len(apt), "snaps": len(snaps), "flatpaks": len(flat),
        "desktopEntries": len(desk), "brewLeaves": len(brew), "pipx": len(pipx),
    },
    "aptManual": apt,
    "snaps": snaps,
    "flatpaks": flat,
    "desktopEntries": desk,
    "brewLeaves": brew,
    "pipx": pipx,
    "opt": sorted(os.listdir("/opt")) if os.path.isdir("/opt") else [],
    "localBin": sorted(os.listdir(home_bin)) if os.path.isdir(home_bin) else [],
}
with open(sys.argv[1], "w", encoding="utf-8") as fh:
    json.dump(data, fh, ensure_ascii=False, indent=2)
    fh.write("\n")
print("Inventario escrito en", sys.argv[1], data["counts"])
PY
