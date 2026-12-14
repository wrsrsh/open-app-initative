"""Build two single-file WebGL games and a reproducible offline collection."""

import argparse
from base64 import b64encode
from hashlib import sha256
from io import BytesIO
from pathlib import Path
import re
import subprocess
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
TARGET = "wasm32-unknown-unknown"
ARCHIVE = "Duskvale-and-Kiteyard.zip"
GAMES = {
    "Duskvale": ("openvoxel", "game.js", "crest.svg"),
    "Kiteyard": ("openplay", "main.js", "kite.svg"),
}

# Both games use the same small subset of ES modules. Refuse unrecognized
# syntax rather than silently changing bindings in a portable build.
IMPORT = re.compile(
    r'^import (\{[\w ,]+\}|\* as \w+) from "\./([\w-]+\.js)";[ \t]*$',
    re.MULTILINE,
)
EXPORT = re.compile(r"^export ((?:const|(?:async )?function) (\w+))", re.MULTILINE)


def encoded(content):
    return b64encode(content).decode("ascii")


def assemble(web, entry, binary, wasm_name):
    """Scope static modules once each, in dependency order, inside one script."""
    table = ["const __gameModules = Object.create(null);\n"]
    visited, loading = set(), set()

    def module(filename):
        key = filename.removesuffix(".js")
        if filename in visited:
            return
        if filename in loading:
            raise ValueError(f"Import cycle at {filename}")
        loading.add(filename)
        module_root = HERE if filename == "gamepad.js" else web
        source = (module_root / filename).read_text(encoding="utf-8")

        def dependency(match):
            names, target = match.groups()
            module(target)
            binding = names.removeprefix("* as ")
            return f'const {binding} = __gameModules["{target.removesuffix(".js")}"];'

        source = IMPORT.sub(dependency, source)
        symbols = [symbol for _, symbol in EXPORT.findall(source)]
        source = EXPORT.sub(r"\1", source)
        if filename == "engine.js":
            request = f'await fetch("./{wasm_name}")'
            if source.count(request) != 1:
                raise ValueError(f"Unexpected Wasm loader in {web}")
            # Keep the same Response decoding path without an external request.
            data = f'Uint8Array.from(atob("{encoded(binary)}"), c => c.charCodeAt(0))'
            source = source.replace(request, f"new Response({data})")
        if re.search(r"^\s*(import|export)\b|\b(fetch|import)\s*\(|</script", source, re.M):
            raise ValueError(f"Unresolved dependency in {web / filename}")
        if filename == entry:
            table.append(f"\n// {filename}\n{{\n{source}\n}}\n")
        else:
            table.append(
                f'\n// {filename}\n__gameModules["{key}"] = (() => {{\n{source}\n'
                f"return {{ {', '.join(symbols)} }};\n}})();\n"
            )
        loading.remove(filename)
        visited.add(filename)

    module(entry)
    if "engine.js" not in visited:
        raise ValueError(f"No game engine imported from {web / entry}")
    return "".join(table)


def external_reference(html):
    # The forecast illustration paints with an inline SVG gradient.
    # Both games also read their own address for optional metrics.
    html = html.replace("new URL(location.href)", "")
    return re.search(
        r'(?:src|href)\s*=\s*["\'](?:\.\.?/|https?:)|\burl\((?!#[a-z][\w-]*\))',
        html, re.IGNORECASE,
    )


def standalone(title, directory, entry, icon):
    app = ROOT / "apps" / directory
    web = app / "web"
    target = app / "target"
    subprocess.run(
        ["cargo", "build", "--release", "--frozen", "--target", TARGET, "--target-dir", str(target)],
        cwd=app, check=True,
    )
    wasm = title.lower() + ".wasm"
    binary = (target / TARGET / "release" / wasm).read_bytes()
    if not binary.startswith(b"\0asm"):
        raise ValueError(f"Expected WebAssembly in {wasm}")
    script = assemble(web, entry, binary, wasm)
    html = (web / "index.html").read_text(encoding="utf-8")
    styles = (web / "style.css").read_text(encoding="utf-8")
    image = "data:image/svg+xml;base64," + encoded((web / icon).read_bytes())
    replacements = {
        '<link rel="stylesheet" href="./style.css">': f"<style>\n{styles}\n</style>",
        f'"./{icon}"': f'"{image}"',
        f'<script type="module" src="./{entry}"></script>':
            '<noscript>Open this file in a browser with JavaScript enabled.</noscript>\n'
            f'  <script type="module">\n{script}</script>',
    }
    for tag, value in replacements.items():
        if tag not in html:
            raise ValueError(f"Missing asset reference {tag} in {title}")
        html = html.replace(tag, value)
    if external_reference(html):
        raise ValueError(f"Unexpected external asset in {title}")
    return html.encode("utf-8")


def checksums(files):
    return "".join(
        f"{sha256(files[name]).hexdigest()}  {name}\n" for name in sorted(files)
    ).encode("utf-8")


def collection(files):
    # Stable order, timestamp and permissions keep the archive independent
    # of local clocks, source mtimes and umask.
    output = BytesIO()
    with ZipFile(output, "w") as archive:
        for name in sorted(files):
            info = ZipInfo(name, date_time=(1980, 1, 1, 0, 0, 0))
            info.create_system = 3
            info.external_attr = 0o100644 << 16
            archive.writestr(info, files[name], compress_type=ZIP_DEFLATED, compresslevel=9)
    return output.getvalue()


def build():
    files = {f"{name}.html": standalone(name, *args) for name, args in GAMES.items()}
    for filename in ["index.html", "README.txt", "serve.py"]:
        files[filename] = (HERE / filename).read_text(encoding="utf-8").encode("utf-8")
    files["SHA256SUMS"] = checksums(files)
    files[ARCHIVE] = collection(files)
    return files


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=ROOT / "checkpoints" / "rust-games")
    parser.add_argument("--verify", action="store_true", help="Repeat the build and compare every byte")
    args = parser.parse_args()
    files = build()
    if args.verify:
        if files != build():
            raise SystemExit("The two release builds differ.")
        print("Repeated build is byte-identical.")
    args.out.mkdir(exist_ok=True, parents=True)
    for filename, content in files.items():
        (args.out / filename).write_bytes(content)
    print(checksums(files).decode(), end="")


if __name__ == "__main__":
    main()
