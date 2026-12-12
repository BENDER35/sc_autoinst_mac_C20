# Windows — 1. Ver el catálogo completo funciona también en Linux

Versión Windows de este repo.

- Sin binario Windows previo detectado: usa el lanzador genérico.

Uso:

```powershell
 powershell -ExecutionPolicy Bypass -File windows\sc-autoinst-mac-c20.ps1 --list
 windows\sc-autoinst-mac-c20.cmd
```

El lanzador detecta .exe publicado, proyecto .NET, lanzador PowerShell/CMD de la raíz, Python, Java o shell vía WSL (ver PLATAFORMAS.md).
