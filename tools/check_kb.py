#!/usr/bin/env python3
"""檢查知識庫：內部連結、錨點、章節結構、指令分類、Mermaid 基本語法、疑似機敏資訊。
用法：python3 tools/check_kb.py    （只需要 Python 3 標準函式庫，唯讀，不修改檔案）
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
errors = []
FENCE = re.compile(r"^(`{3,}|~{3,})(.*?)\n(.*?)^\1\s*$", re.M | re.S)
LABELS = ("唯讀查詢", "環境異動", "高風險操作", "依情境判斷")
MERMAID = ("flowchart", "graph", "sequenceDiagram", "stateDiagram", "gantt", "timeline", "mindmap", "classDiagram", "erDiagram")
SECTIONS = 16


def slug(text):
    text = re.sub(r"\[([^\]]*)\]\([^)]*\)", r"\1", text).replace("`", "").strip().lower()
    return re.sub(r"[^\w\- ]", "", text).replace(" ", "-")


def anchors(path):
    body = FENCE.sub("", path.read_text(encoding="utf-8"))
    seen, out = {}, set()
    for h in re.findall(r"^#{1,6}\s+(.+?)\s*$", body, re.M):
        s = slug(h)
        n = seen.get(s, 0)
        seen[s] = n + 1
        out.add(s if n == 0 else f"{s}-{n}")
    return out


files = [p for p in sorted(ROOT.rglob("*.md")) if ".git" not in p.parts]
links = diagrams = 0
for f in files:
    rel = f.relative_to(ROOT)
    text = f.read_text(encoding="utf-8")
    if text.count("\n```") % 2 and not text.startswith("```"):
        errors.append(f"{rel}: code block 沒有成對")
    for m in FENCE.finditer(text):
        lang, code = m[2].strip(), m[3]
        if lang == "mermaid":
            diagrams += 1
            if not code.strip().startswith(MERMAID):
                errors.append(f"{rel}: Mermaid 圖型不明")
    prose = re.sub(r"`[^`\n]*`", "", FENCE.sub("", text))
    for target in re.findall(r"\]\(([^)\s]+)\)", prose):
        if re.match(r"(https?|mailto):", target):
            continue
        links += 1
        path, _, frag = target.partition("#")
        base = ROOT if path.startswith("/") else f.parent   # /開頭代表 repository 根目錄
        dest = (base / path.lstrip("/")).resolve() if path else f
        if not dest.exists():
            errors.append(f"{rel}: 連結不存在 {target}")
        elif frag and dest.suffix == ".md" and frag not in anchors(dest):
            errors.append(f"{rel}: 錨點不存在 {target}")
    if re.match(r"(0[1-9]|1[0-2])-", rel.parts[0]):
        nums = [int(n) for n in re.findall(r"^## (\d+)\.", FENCE.sub("", text), re.M)]
        if nums != list(range(1, SECTIONS + 1)):
            errors.append(f"{rel}: 章節編號應為 1～{SECTIONS}，目前 {nums}")
        sec = re.search(r"^## 6\..*?(?=^## 7\.)", text, re.M | re.S)
        for m in FENCE.finditer(sec[0] if sec else ""):
            if m[2].strip() in ("sql", "bash"):
                before = sec[0][: m.start()].rstrip().splitlines()[-1]
                if not any(x in before for x in LABELS):
                    errors.append(f"{rel}: 指令缺少安全分類：{m[3].strip().splitlines()[0][:50]}")
    for ip in re.findall(r"\b(?:\d{1,3}\.){3}\d{1,3}\b", text):
        o = [int(x) for x in ip.split(".")]
        if max(o) < 256 and (o[0] == 10 or o[:2] == [192, 168] or (o[0] == 172 and 16 <= o[1] <= 31)):
            errors.append(f"{rel}: 疑似內部 IP {ip}")

print(f"檔案 {len(files)}｜內部連結 {links}｜Mermaid {diagrams}")
if errors:
    print(f"發現 {len(errors)} 個問題：")
    print("\n".join(" - " + e for e in errors))
    sys.exit(1)
print("全部通過")
