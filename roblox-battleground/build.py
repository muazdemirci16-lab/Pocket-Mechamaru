#!/usr/bin/env python3
"""Baut aus dem Ordner src/ eine Roblox-Spieldatei (build/Battleground.rbxlx).

Gleiche Ordner-Regeln wie Rojo:
  src/<Dienst>/...            -> Roblox-Dienst (ReplicatedStorage, ServerScriptService, ...)
  Name.server.luau            -> Script
  Name.client.luau            -> LocalScript
  Name.luau                   -> ModuleScript
  Unterordner                 -> Folder (außer StarterPlayerScripts / StarterCharacterScripts)
"""

from pathlib import Path
from xml.sax.saxutils import escape

ROOT = Path(__file__).resolve().parent
SRC = ROOT / "src"
OUT = ROOT / "build" / "Battleground.rbxlx"

SPECIAL_CONTAINERS = {"StarterPlayerScripts", "StarterCharacterScripts"}

_ref = 0


def next_ref() -> str:
    global _ref
    _ref += 1
    return f"RBX{_ref:08d}"


def cdata(text: str) -> str:
    return "<![CDATA[" + text.replace("]]>", "]]]]><![CDATA[>") + "]]>"


def script_item(path: Path, indent: str) -> str:
    name = path.name
    if name.endswith(".server.luau"):
        cls, name = "Script", name[: -len(".server.luau")]
    elif name.endswith(".client.luau"):
        cls, name = "LocalScript", name[: -len(".client.luau")]
    else:
        cls, name = "ModuleScript", name[: -len(".luau")]
    source = path.read_text(encoding="utf-8")
    return (
        f'{indent}<Item class="{cls}" referent="{next_ref()}">\n'
        f"{indent}  <Properties>\n"
        f'{indent}    <string name="Name">{escape(name)}</string>\n'
        f'{indent}    <ProtectedString name="Source">{cdata(source)}</ProtectedString>\n'
        f"{indent}  </Properties>\n"
        f"{indent}</Item>\n"
    )


def folder_item(path: Path, cls: str, indent: str) -> str:
    children = "".join(child_items(path, indent + "  "))
    return (
        f'{indent}<Item class="{cls}" referent="{next_ref()}">\n'
        f"{indent}  <Properties>\n"
        f'{indent}    <string name="Name">{escape(path.name)}</string>\n'
        f"{indent}  </Properties>\n"
        f"{children}"
        f"{indent}</Item>\n"
    )


def child_items(path: Path, indent: str):
    for child in sorted(path.iterdir()):
        if child.is_dir():
            cls = child.name if child.name in SPECIAL_CONTAINERS else "Folder"
            yield folder_item(child, cls, indent)
        elif child.suffix == ".luau":
            yield script_item(child, indent)


def main() -> None:
    services = "".join(
        folder_item(service, service.name, "  ")
        for service in sorted(SRC.iterdir())
        if service.is_dir()
    )
    xml = (
        '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
        'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
        'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">\n'
        f"{services}"
        "</roblox>\n"
    )
    OUT.parent.mkdir(exist_ok=True)
    OUT.write_text(xml, encoding="utf-8")
    print(f"Fertig: {OUT.relative_to(ROOT)} ({len(xml.encode()) // 1024} KB)")


if __name__ == "__main__":
    main()
