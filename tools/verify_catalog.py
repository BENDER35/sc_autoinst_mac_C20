#!/usr/bin/env python3
"""Verifica el catálogo: estructura, IDs únicos y tokenes contra Homebrew/PyPI.

Uso:
    python3 tools/verify_catalog.py [app-catalog.json]
"""

from __future__ import annotations

import concurrent.futures as cf
import json
import sys
import urllib.error
import urllib.request

CATALOG = sys.argv[1] if len(sys.argv) > 1 else "app-catalog.json"


def fetch(url: str) -> tuple[bool, str]:
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "sc-autoinst-mac-catalog-check/1.0"})
        with urllib.request.urlopen(req, timeout=25) as response:
            return True, response.read(4096).decode("utf-8", "replace")
    except urllib.error.HTTPError as exc:
        return False, str(exc.code)
    except Exception as exc:  # noqa: BLE001 - herramienta de diagnóstico
        return False, type(exc).__name__


def check_token(kind: str, token: str) -> tuple[str, str, bool, str]:
    if kind == "cask":
        url = f"https://formulae.brew.sh/api/cask/{token}.json"
    elif kind == "formula":
        url = f"https://formulae.brew.sh/api/formula/{token}.json"
    else:
        url = f"https://pypi.org/pypi/{token}/json"
    ok, detail = fetch(url)
    return kind, token, ok, detail


def main() -> int:
    with open(CATALOG, encoding="utf-8") as handle:
        catalog = json.load(handle)

    errors: list[str] = []
    apps = catalog.get("apps", [])
    if catalog.get("schemaVersion") != 1:
        errors.append("schemaVersion debe ser 1")
    if not apps:
        errors.append("El catálogo está vacío")

    ids = [app.get("id") for app in apps]
    if len(ids) != len(set(ids)):
        errors.append("Hay IDs duplicados")

    required = {"id", "name", "origin", "category", "action", "sizeMB"}
    tokens: list[tuple[str, str]] = []
    for app in apps:
        missing = required - set(app)
        if missing:
            errors.append(f"{app.get('id')}: faltan {sorted(missing)}")
            continue
        if app["action"] not in {"install", "native", "manual", "skip"}:
            errors.append(f"{app['id']}: action no válida ({app['action']})")
        if not isinstance(app["sizeMB"], int) or app["sizeMB"] < 0:
            errors.append(f"{app['id']}: sizeMB no válido")
        if app["action"] == "install" and not any(
            app.get(key) for key in ("cask", "formula", "pipx")
        ):
            errors.append(f"{app['id']}: action=install sin cask/formula/pipx")
        for key, kind in (("cask", "cask"), ("formula", "formula"), ("pipx", "pipx")):
            if app.get(key):
                tokens.append((kind, app[key]))

    tokens = sorted(set(tokens))
    with cf.ThreadPoolExecutor(max_workers=12) as pool:
        results = list(pool.map(lambda item: check_token(*item), tokens))

    for kind, token, ok, detail in results:
        if not ok:
            errors.append(f"token {kind}={token} no encontrado ({detail})")

    if errors:
        print("ERRORES:")
        for error in errors:
            print(" -", error)
        return 1

    counts = {kind: sum(1 for k, _ in tokens if k == kind) for kind in ("cask", "formula", "pipx")}
    print(f"OK: {len(apps)} aplicaciones; tokens verificados: {counts}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
