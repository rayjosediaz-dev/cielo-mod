#!/usr/bin/env python3
"""Combina el proyecto original Panther con las herramientas existentes de Cielo Mod."""
from pathlib import Path
import shutil
import sys

source = Path(sys.argv[1]).resolve()  # checkout cielo-mod
target = Path(sys.argv[2]).resolve()  # checkout Panther original
dst = target / "ThreeOneOSFive"
assets = source / "App"

for name in ("PantherSky.swift", "AssetEditor.swift", "PantherCombinedRoot.swift"):
    text = (assets / name).read_text(encoding="utf-8")
    if name == "PantherSky.swift":
        old = "@main struct PantherSky: App { var body: some Scene { WindowGroup { PantherHub() } } }"
        if old not in text:
            raise SystemExit("No se encontró el punto de entrada de Cielo Mod; revisar antes de compilar")
        text = text.replace(old, "// El único @main es ThreeOneOSFiveApp de Panther iOS.")
    (dst / name).write_text(text, encoding="utf-8")

shutil.copy2(assets / "layout.json", dst / "layout.json")

app = dst / "App.swift"
text = app.read_text(encoding="utf-8")
old = '''if pantherSession.role == nil {
                        PantherLoginView(session: pantherSession)
                    } else if pantherSession.role == "patches" {
                        PantherAssignedPatchesView(session: pantherSession)
                    } else {
                        ContentView()
                    }'''
new = '''PantherCombinedRoot {
                        Group {
                            if pantherSession.role == nil {
                                PantherLoginView(session: pantherSession)
                            } else if pantherSession.role == "patches" {
                                PantherAssignedPatchesView(session: pantherSession)
                            } else {
                                ContentView()
                            }
                        }
                    }'''
if text.count(old) != 1:
    raise SystemExit("La navegación original de Panther cambió; se cancela para evitar dañar el proyecto")
app.write_text(text.replace(old, new), encoding="utf-8")
print("Panther original conservado: herramientas de Cielo Mod incorporadas.")
