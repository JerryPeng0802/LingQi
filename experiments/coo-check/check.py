"""Read pinned upstream text only. --curl-config prints a download list, never executes it."""

import argparse
import hashlib
import json
from pathlib import Path
import re
import sys


COO = "Pal-AI-Lab/Coopanion", "69cf192e01925ef830343c55ac7a77dcc3aee13b"
CORE = "Pal-AI-Lab/Cortico", "70d4be946119ba896eead05bf225c64e4948c9f6"
FISH = "FXYXL/dafeiyu-coo-figure", "10076eb96517551ce80d1862e0743a9eb6a2b55c"
WORLD = "packages/cortico-world-desktop-pet/"

# Git blob IDs from the three pinned trees. Preserve upstream line endings.
FILES = {
    "config": (COO, WORLD + "src/config.ts", "df51b8fda00952bdedb06e08ef1327f14d08281d"),
    "world": (COO, WORLD + "src/world.ts", "66330892c6ca0820e335fbaad6c31d6b74041ccd"),
    "assembly": (COO, WORLD + "src/definition.ts", "b91739f5435cf95d9fc10907bb451202da1da4a6"),
    "server": (COO, WORLD + "src/server.ts", "7ae2bc8d45c6e3be32a5db01e8666ec69ab595a4"),
    "status": (COO, WORLD + "src/status.ts", "48fd1c3a6643efbfb98d226954529a4055361917"),
    "frame": (COO, WORLD + "web/figure-frame.js", "709e32d71cb1d3218e8d9f437177606b6eff1922"),
    "page": (COO, WORLD + "web/pet-app.js", "912f341062737072635c98bc071aa52f98ea2618"),
    "body": (COO, WORLD + "web/body-host.js", "f26e34c93e8c083972e3387a1d00316d8774540b"),
    "loop": (COO, WORLD + "web/frame-loop.js", "4c5343b9e83a93486ebfe3c33a1986d7bc50e052"),
    "main": (COO, WORLD + "host/electron-main.cjs", "e6861ef7281492508843e18a795b54eeb4dfd879"),
    "mouse": (COO, WORLD + "host/mouse-lease.cjs", "7aae101e32f0a3b92c47c96a49354a4bab6d3c7c"),
    "shape": (COO, WORLD + "host/input-shape.cjs", "cc5c3c3e362fc9780ed125312572847e5cd84014"),
    "app": (COO, "core/companion.ts", "44846cd73ea4d03a6e7b88325da07a5b1597cc34"),
    "host": (CORE, "src/core/types.ts", "8da553dd486716ef0eb7b47f4a7b831d51d380a6"),
    "context": (CORE, "src/world.ts", "52f7fb955ec76c244aa40118e274af04c21d7d5b"),
    "manifest": (FISH, "figure.json", "d91e085f4b781fa99d70b518135b62bf545d5ec9"),
    "renderer": (FISH, "backends/live2d.js", "05cc027b9e87907fa49597d0f73c7e93ebe379b9"),
    "patch": (FISH, "tools/patch-host-internal.mjs", "3e1132957a37a4d38efdd8c99eb0d75c6be4be97"),
}


def read_snapshot(root):
    sources = {}
    for key, ((repo, rev), name, expected) in FILES.items():
        path = repo.split("/")[1] + "/" + name
        if root is None:
            print(f'url = "https://raw.githubusercontent.com/{repo}/{rev}/{name}"')
            print(f'output = "{path}"')
            continue
        data = (root / path).read_bytes()
        blob = hashlib.sha1(b"blob %d\0" % len(data) + data).hexdigest()
        if blob != expected:
            raise ValueError(f"{path} 与固定的 Git 对象不符，请核对版本、换行和文件内容")
        sources[key] = data.decode("utf-8")
    return sources


def check(sources):
    print(f"固定源码 {len(sources)} 份，Git blob 一致。以下仅核对文本位置。")

    def anchors(label, **terms):
        locations = []
        for key, token in terms.items():
            index = sources[key].find(token)
            if index < 0:
                raise ValueError(f"{label} 未在 {key} 中定位到约定字段")
            locations.append(f"{key}:{1 + sources[key].count(chr(10), 0, index)}")
        print(label, *locations)

    anchors("沙箱与输入", server="connect-src ${own}", frame="body.pointer?.(m.type, m.p)",
            page="stage.addEventListener('pointerdown', (e) => {\n  if (e.button !== 0) return;",
            patch="id: 'rightButton'")
    anchors("触摸与后台", config="touch: { enabled: true, wakeOn: 'poke'",
            world="if (!this.cfg.touch.enabled) return;", app="companion: { telemetry: true")
    anchors("状态精简", status="this.set(null);", page="status: next?.kind ?? null")
    anchors("动作排队", world="pet_act: (args) => this.act(args)", page="const a = acts.shift();")
    anchors("宿主接口", assembly="assembly.onCreate?.(world)", context="export interface WorldContext",
            host="export interface WorldHost", world="confirm(question: string")
    anchors("命中与穿透", body="return layout.hit.some(", mouse="win.setIgnoreMouseEvents(!hold",
            shape="if (platform !== 'linux'", main="const CURSOR_EVERY_MS =")
    anchors("帧调度", loop="const RESTING_FPS = 30", page="const HIDDEN_FPS = 10",
            config="frameRate: 60, lockFrameRate: false", renderer="clockT += dt;")
    manifest = json.loads(sources["manifest"])
    print("形象包", manifest["version"], "API", manifest["api"],
          "选项轴", len(manifest["axes"]), "词条", len(manifest["vocab"]),
          "部位", ",".join(p["id"] for p in manifest["parts"]))
    for name, key in (("WorldHost", "host"), ("WorldContext", "context")):
        interface = re.search(r"export interface " + name + r"\b[^\n]*\{\n(.*?)\n\}", sources[key], re.S)
        if not interface:
            raise ValueError(f"缺少接口 {name}")
        methods = re.findall(r"^  (\w+)\??\(", interface.group(1), re.M)
        print(name, "直接声明的方法", ", ".join(methods))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    options = parser.add_mutually_exclusive_group(required=True)
    options.add_argument("--snapshot", type=Path, help="快照根目录")
    options.add_argument("--curl-config", action="store_true", help="只输出 curl 下载清单")
    args = parser.parse_args()
    try:
        texts = read_snapshot(args.snapshot)
        if args.snapshot:
            check(texts)
    except (OSError, ValueError, KeyError) as error:
        sys.exit(f"核查中止，{error}")
