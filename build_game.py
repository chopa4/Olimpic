"""Frostline PCKs, tests and the optional legacy Windows packaging path."""
from pathlib import Path
import os
import re
import shutil
import struct
import hashlib
import subprocess
import sys
import tempfile

server_only = "--server" in sys.argv
patch_only = "--patch" in sys.argv
check_only = "--check" in sys.argv
if sum((server_only, patch_only, check_only)) > 1:
    raise SystemExit("Choose just one build mode.")

root = Path(__file__).resolve().parent
src = root / "Frostline"
build = int(re.search(r"^const BUILD\s*=\s*(\d+)", (src / "game.gd").read_text(
    encoding="utf-8"), re.MULTILINE).group(1))
runtime = Path(os.environ.get("FROST_RUNTIME", root / "Frostline-0.5.1.exe"))
godot = os.environ.get("GODOT") or shutil.which("godot") or shutil.which("godot4")
(root / "build").mkdir(exist_ok=True)


def test_config(data):
    data = data.replace(b'config/name="Frostline"', b'config/name="FrostlineChecks"')
    return data.replace(b"[autoload]", b'[autoload]\nTournamentTest="*res://tests/tournament_test.gd"')


def run_checks(command, work):
    for case in ("series", "lobbytest", "goaltests", "tests5"):
        result = subprocess.run(
            [*command, "--headless", "--log-file", str(Path(work) / f"{case}.log"),
             "--quit-after", "180", "--", case],
            cwd=work, capture_output=True, timeout=60, encoding="utf-8", errors="replace",
            creationflags=subprocess.CREATE_NO_WINDOW if os.name == "nt" else 0,
        )
        print(result.stdout.strip())
        if result.returncode or "ERROR:" in result.stderr or "PASS " not in result.stdout:
            raise SystemExit(result.stderr or f"No passing result for {case}")


if check_only and (godot or not runtime.is_file() or os.name != "nt"):
    if not godot:
        raise SystemExit("Set GODOT to the Godot 4.8 editor executable.")
    with tempfile.TemporaryDirectory(dir=root / "build") as work:
        project = Path(work) / "project"
        shutil.copytree(src, project, ignore=shutil.ignore_patterns(
            ".godot", "deployment.cfg", "override.cfg", "faces.png*", "fifth.png*"))
        shutil.copytree(root / "tests", project / "tests")
        settings = project / "project.godot"
        settings.write_bytes(test_config(settings.read_bytes()))
        command = [godot, "--path", str(project)]
        subprocess.run([*command, "--headless", "--import"], check=True, timeout=180)
        run_checks(command, work)
    sys.exit(0)

# Godot 4.8 PCK v4 with relative file offsets. Server/patch builds need no EXE.
pack = bytearray(struct.pack("<4sIIIIIQ80x", b"GDPC", 4, 4, 8, 0, 2, 112))
entries = []
paths = sorted(src.rglob("*"))
if check_only:
    paths.append(root / "tests/tournament_test.gd")
for path in paths:
    if path.suffix not in (".gd", ".godot", ".import", ".tscn", ".sample", ".ctex", ".cfg") or not path.is_file():
        continue
    endpoint_file = path == src / "deployment.cfg" and not server_only and not check_only
    if path.suffix == ".cfg" and path.name != "global_script_class_cache.cfg" and not endpoint_file: continue
    if patch_only and not endpoint_file and (path.suffix not in (".gd",".tscn") or path.name=="patch_loader.gd"): continue
    if server_only and path.suffix in (".sample", ".ctex", ".import"): continue
    name = path.relative_to(src if src in path.parents else root).as_posix().encode()
    data = path.read_bytes()
    if check_only and name == b"project.godot":
        data = test_config(data)
    name += bytes(-len(name) % 4)
    entries.append(struct.pack("<I", len(name)) + name + struct.pack("<QQ16sI", len(pack)-112, len(data), hashlib.md5(data).digest(), 0))
    pack.extend(data)
    pack.extend(bytes(-len(pack) % 16))
struct.pack_into("<Q", pack, 32, len(pack))
pack.extend(struct.pack("<I", len(entries)) + b"".join(entries))
if patch_only:
    release = root / "build/updates"
    release.mkdir(exist_ok=True, parents=True)
    (release / f"{build}.pck").write_bytes(pack)
    (release / "latest.txt").write_text(f"{build} {hashlib.sha256(pack).hexdigest()}\n", encoding="ascii")
    sys.exit(0)
if server_only:
    (root / "build/server").mkdir(exist_ok=True, parents=True)
    (root / "build/server/frostline.pck").write_bytes(pack)
    sys.exit(0)
if not runtime.is_file():
    raise SystemExit("Use the Windows Desktop export preset in Godot 4.8, or set FROST_RUNTIME.")
base = runtime.read_bytes()
section = base.index(b"pck\0\0\0\0\0", 0, 2048)
offset = struct.unpack_from("<I", base, section + 20)[0]
assert base[offset:offset+32] == pack[:32]
exe = bytearray(base[:offset])
if not check_only:
    (root / "build/Frostline.pck").write_bytes(pack)
pack.extend(struct.pack("<Q4s",len(pack),b"GDPC"))
struct.pack_into("<I", exe, section + 16, len(pack))
if check_only:
    with tempfile.TemporaryDirectory(dir=root / "build") as work:
        runner = Path(work) / "FrostlineChecks.exe"
        runner.write_bytes(exe + pack)
        run_checks([str(runner)], work)
else:
    (root / f"build/Frostline-{build//10000}.{build//100%100}.{build%100}.exe").write_bytes(exe + pack)
