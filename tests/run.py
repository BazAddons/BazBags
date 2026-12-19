"""Compile every BazBags Lua file as Lua 5.1, then exercise the player entry points.

    python -m pip install lupa
    python tests/run.py
    python tests/run.py --forever-ui "/path/to/_forever_/BlizzardInterfaceCode/Interface/AddOns"
"""
from argparse import ArgumentParser
from pathlib import Path
from runpy import run_path
from lupa.lua51 import LuaRuntime, lua_type

ROOT = Path(__file__).resolve().parents[1]
parser = ArgumentParser(description=__doc__)
parser.add_argument("--forever-ui", type=Path, help="Exported Forever UI AddOns folder for stock click handlers")
client = parser.parse_args().forever_ui
if client:
    install_handlers = run_path(str(ROOT / "tests/forever.py"))["install_handlers"]
    print("Using the exported Forever bank, tab, spell and mail handlers")

lua = LuaRuntime(unpack_returned_tuples=True)
compile_check = lua.eval("function(code, name) local f, e = loadstring(code, name); return f ~= nil, e end")
for file in sorted(ROOT.rglob("*.lua")):
    ok, error = compile_check(file.read_text(encoding="utf-8"), str(file.relative_to(ROOT)))
    assert ok, error


def snapshot(value):
    if lua_type(value) == "table":
        return {key: snapshot(child) for key, child in value.items()}
    return value


saved = {}
# Each sequence starts with fresh globals and fires the addon's real login events.
for test, case in (("smoke", False), ("layout", False), ("hooks", False), ("hooks", True), ("toolbar", False),
                   ("mail", "early"), ("mail", "late"), ("mail", "self"), ("mail", "empty"),
                   ("bank", "alt"), ("bank", "main"), ("bank", "alt-again"), ("bank", "main-again"),
                   ("identity", "delayed"), ("identity", "second"), ("identity", "return"),
                   ("settings", "configure"), ("settings", "reopen")):
    if case in ("delayed", "configure"):
        saved = {}
    lua = LuaRuntime(unpack_returned_tuples=True)
    run = lua.eval("""function(code, name, private)
        local f = assert(loadstring(code, name))
        return f("BazBags", private)
    end""")
    lua.execute((ROOT / "tests/stubs.lua").read_text(encoding="utf-8"))
    if client and test in ("toolbar", "bank", "identity", "mail"):
        install_handlers(lua, client, test)
    private = lua.table()
    toc = (ROOT / "BazBags.toc").read_text(encoding="utf-8")
    for line in toc.splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        path = ROOT / line.replace("\\", "/")
        assert path.exists(), f"{line} is listed in the TOC but missing"
        run(path.read_text(encoding="utf-8"), line, private)
    if test in ("bank", "identity", "settings"):
        # New Lua state per login. Only account variables declared in the TOC survive.
        for key, data in saved.items():
            lua.globals()[key] = lua.table_from(data, recursive=True)
    lua.execute((ROOT / f"tests/{test}.lua").read_text(encoding="utf-8"), case)
    if test in ("bank", "identity", "settings"):
        lua.eval("TestFire")("PLAYER_LOGOUT")
        names = next(line.split(":", 1)[1] for line in toc.splitlines() if line.startswith("## SavedVariables:"))
        saved = {key.strip(): snapshot(lua.globals()[key.strip()]) for key in names.split(",")
                 if lua_type(lua.globals()[key.strip()]) == "table"}
