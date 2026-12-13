"""Prepare pinned upstream sources and build the experimental TM2117 kext."""
from pathlib import Path
import hashlib
import os
import shutil
import stat
import subprocess
import sys
import tempfile
import urllib.request
import zipfile

ROOT = Path(__file__).resolve().parents[1]
SOURCES = [
    ("b00t0x/WhateverXe", "refs/tags/0.8.7", "14db9a0db73057c57f42c6de92b57f16b8c85016e198b00c06c62fd19c4ba5fa"),
    ("acidanthera/MacKernelSDK", "05094e5e88cec7caedbfb35e8449ed0db94bf95b", "b6abad54ab347028d7c5495a105cdd59736bcecf12ab6bbb44df7041715994bd"),
    ("acidanthera/Lilu", "refs/tags/1.7.2", "cf6022dec4a965cab344d867b77761858b8ee20c91efd4c86eaa8c89f6ebb57f"),
]

def fetch(temp, repo, ref, digest):
    path = temp / (repo.split("/")[-1] + ".zip")
    if os.getenv("TM2117_CACHE"):
        path = Path(os.environ["TM2117_CACHE"]) / path.name
    else:
        urllib.request.urlretrieve(f"https://codeload.github.com/{repo}/zip/{ref}", path)
    if hashlib.sha256(path.read_bytes()).hexdigest() != digest:
        raise ValueError(f"Archive mismatch: {repo}. Inspect upstream before proceeding.")
    return path

def prepare(temp):
    src, sdk, lilu = [fetch(temp, *spec) for spec in SOURCES]
    with zipfile.ZipFile(src) as z:
        z.extractall(temp)
    base = temp / "WhateverXe-0.8.7"
    patch = ROOT / "patches/samsung-oled.patch"
    subprocess.run(["git", "apply", "--check", str(patch)], cwd=base, check=True)
    subprocess.run(["git", "apply", str(patch)], cwd=base, check=True)
    for archive in (sdk, lilu):
        with zipfile.ZipFile(archive) as z:
            for item in z.infolist():
                if item.is_dir():
                    continue
                name = item.filename.split("/", 1)[1]
                if archive == lilu:
                    if name.startswith("capstone/include/"):
                        name = "Lilu/Headers/capstone/" + name.split("/", 2)[2]
                    elif name in ("hde/hde32.h", "hde/hde64.h"):
                        name = "Lilu/Headers/" + name.split("/")[1]
                    elif stat.S_ISLNK(item.external_attr >> 16) or not name.startswith(("Lilu/Headers/", "Lilu/Library/")):
                        continue
                    dest = base / "Lilu.kext/Contents/Resources" / name.removeprefix("Lilu/")
                else:
                    dest = base / "MacKernelSDK" / name
                dest.parent.mkdir(parents=True, exist_ok=True)
                data = z.read(item)
                if stat.S_ISLNK(item.external_attr >> 16):
                    target = data.decode()
                    if not (dest.parent / target).resolve().is_relative_to(base / "MacKernelSDK"):
                        raise ValueError(name)
                    dest.symlink_to(target)
                else:
                    dest.write_bytes(data)
    return base

if __name__ == "__main__":
    if sys.platform != "darwin":
        sys.exit("Build on macOS with Xcode Command Line Tools and Python 3.9+.")
    target = Path.cwd() / "WhateverXeOLED.kext"
    if target.exists():
        sys.exit(f"Refusing to overwrite {target}")
    with tempfile.TemporaryDirectory() as d:
        base = prepare(Path(d).resolve())
        for args in (["tests/display13_boot_handoff.py"], ["tools/build.py", "--release"]):
            subprocess.run([sys.executable, *args], cwd=base, check=True)
        shutil.copytree(base / "build/WhateverXe.kext", target)
    print(target)
