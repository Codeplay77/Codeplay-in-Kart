"""Confere assets/i18n/textos.csv. Na raiz do projeto: python tools/check_i18n.py
Toda linha tem todos os idiomas e os mesmos %s/%d, na mesma ordem; todo texto acentuado do código está na tabela."""
import csv
import pathlib
import re

rows = list(csv.reader(open("assets/i18n/textos.csv", encoding="utf-8", newline="")))
langs, table = rows[0][1:], {r[0]: r[1:] for r in rows[1:]}
fails = []
if len(table) != len(rows) - 1:
    fails.append("há chaves repetidas")
for key, texts in table.items():
    if len(texts) != len(langs) or not all(texts):
        fails.append(f"falta idioma: {key!r}")
    for lang, text in zip(langs, texts):
        if re.findall("%[sd]", text) != re.findall("%[sd]", key):
            fails.append(f"%s/%d diferentes em {lang}: {key!r}")

NOT_SHOWN = ("push_warning", "print", "AI_NAMES", "Pistão", "Tito Vácuo", "Ignição", "LANGUAGES", "Idioma / Language")
for path in pathlib.Path("scripts").rglob("*.gd"):
    for n, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        code = re.sub(r'("(?:[^"\\]|\\.)*")|#.*', lambda m: m[1] or "", line)
        for text in re.findall(r'"((?:[^"\\]|\\.)*)"', code):
            text = text.replace("\\n", "\n")
            wanted = re.search("[À-ÖØ-ú]", text) or f'tr("{text}")' in line
            if wanted and text not in table and not any(s in line for s in NOT_SHOWN):
                fails.append(f"sem tradução: {path}:{n}: {text!r}")
print("\n".join(fails) or f"ok: {len(table)} textos em {len(langs)} idiomas")
raise SystemExit(bool(fails))
