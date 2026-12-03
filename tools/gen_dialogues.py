#!/usr/bin/env python3
"""Moves the game's texts from docs/campaign/DIALOGUES.md into the game,
word for word: the lines go to locale/strings.csv (keys D_*, the Ukrainian
text in both columns), the structure (who speaks, on which trigger, in what
order) to campaign/dialogues.json. Run from the repository root:

    python3 tools/gen_dialogues.py

then `godot --headless --import`. Covers section 0 (the common lines), the
prologue and act 1; later acts are added to SECTIONS as their stage comes.
Re-running replaces every D_* row and the whole JSON file.
"""
import csv
import json
import re
import sys

MD = "docs/campaign/DIALOGUES.md"
CSV = "locale/strings.csv"
OUT = "campaign/dialogues.json"

# speaker label (before any note in brackets) -> id; the name text is
# locale key C_NAME_<id>
SPEAKERS = {
    "ДІД": "DID", "ПЕЛЬМЕНЬ": "PELMEN", "ІНІЙ": "INIY", "ЛІДА": "LIDA",
    "ВАРГА": "VARGA", "БАРОН ШТОРМ": "BARON", "АДМІРАЛ КОРНІЙЧУК": "KORNIYCHUK",
    "РАДІО КОРВЕН": "RADIO_KORVEN", "ВАХТОВИЙ": "WATCH",
    "КАПІТАН «ГОРДОГО»": "CAPTAIN_GORDIY", "СПОКІЙНИЙ ГОЛОС В ЕФІРІ": "GREY_VOICE",
}
NAMES = {v: k for k, v in SPEAKERS.items()}
# a note in brackets that means the line comes over a radio with noise
NOISY = ("з землі", "по радіо")
# cutscenes by their heading
CUTSCENES = {
    "Заставка «Гордий»": "prologue",
    "Заставка «Аеродром, ранок» (перед місією 1)": "airfield_morning",
    "Заставка «Сирена» (між місіями 1 і 2)": "siren",
    "Заставка «Куля» (кінець акту 1)": "bullet",
}
ACT_KORVEN = {"Радіо Корвен (кінець акту 1)": "act1_end"}

rows = []  # (key, text)
data = {"pool": {}, "lida": {}, "cutscenes": {}, "missions": {}, "korven": {}}
notes = {}  # note text -> key


def add(key, text):
    assert all(k != key for k, _ in rows), "duplicate key " + key
    rows.append((key, text))
    return key


def quotes(cell):
    """The «...» lines of a cell, in order (inner "..." quotes stay)."""
    out = re.findall(r"«([^»]*)»", cell)
    return out


def speaker(label):
    """'ДІД (тихо)' -> ('DID', note key or '', noisy)."""
    label = label.strip()
    note = ""
    m = re.match(r"^(.*?)\s*\((.*)\)$", label)
    if m and m.group(1).strip() in SPEAKERS:
        label, note = m.group(1).strip(), m.group(2).strip()
    if label not in SPEAKERS:
        sys.exit("unknown speaker: " + label)
    nk = ""
    if note:
        if note not in notes:
            notes[note] = add("D_NOTE_%d" % (len(notes) + 1), "(" + note + ")")
        nk = notes[note]
    return SPEAKERS[label], nk, any(n in note for n in NOISY)


def line(who_label, key, text):
    who, nk, noisy = speaker(who_label)
    add(key, text)
    d = {"who": who, "text": key}
    if nk:
        d["note"] = nk
    if noisy:
        d["noise"] = True
    return d


def bullets(lines, prefix):
    """'- **WHO:** «text»' lines and '[stage direction]' lines -> entries."""
    out = []
    n = 0
    for l in lines:
        l = l.strip()
        m = re.match(r"^- \*\*(.+?):\*\*\s*(.*)$", l)
        if m:
            for q in quotes(m.group(2)):
                n += 1
                out.append(line(m.group(1), "%s_%d" % (prefix, n), q))
        elif l.startswith("[") and l.endswith("]"):
            n += 1
            out.append({"dir": add("%s_%d" % (prefix, n), l[1:-1])})
    return out


def table(lines):
    """Markdown table rows (no header / rule) -> lists of cells."""
    out = []
    for l in lines:
        l = l.strip()
        if not l.startswith("|"):
            continue
        cells = [c.strip() for c in l.strip("|").split("|")]
        if set("".join(cells)) <= set("-: ") or cells[0] in ("Тригер", "Оцінка"):
            continue
        out.append(cells)
    return out


text = open(MD, encoding="utf-8").read()
# sections 0 .. 2 (act 1)
body = text[text.index("## 0."):text.index("## 3.")]
# split into ### blocks: (heading, lines)
blocks = []
for part in re.split(r"\n(?=### )", body):
    head, _, rest = part.partition("\n")
    blocks.append((head.lstrip("#").strip(), rest.split("\n")))

for head, lines in blocks:
    if head.startswith("0.1."):
        for trig, who, cell in table(lines):
            w, _, _ = speaker(who)
            keys = [add("D_POOL_%s_%s_%d" % (trig.upper(), w, i + 1), q) for i, q in enumerate(quotes(cell))]
            data["pool"].setdefault(trig, []).append({"who": w, "lines": keys})
    elif head.startswith("0.2."):
        # Дід's ratings: already in strings.csv as C_RATE_<n>_A / _B; check
        for n, cell in table(lines):
            qs = quotes(cell)
            assert len(qs) == 2, n
            data.setdefault("ratings", {})[n] = ["C_RATE_%s_A" % n, "C_RATE_%s_B" % n]
            data.setdefault("_ratings_text", {})[n] = qs
    elif head.startswith("0.3."):
        for trig, cell in table(lines):
            data["lida"][trig] = [add("D_LIDA_%s_%d" % (trig.upper(), i + 1), q) for i, q in enumerate(quotes(cell))]
    elif head in CUTSCENES:
        cid = CUTSCENES[head]
        # a «Радіо Корвен (...)» part at the end is its own scene
        own, rest = lines, []
        for i, l in enumerate(lines):
            m = re.match(r"^\*\*(Радіо Корвен \(.*\))\*\*\s*$", l.strip())
            if m:
                own, rest = lines[:i], lines[i + 1:]
                data["korven"][ACT_KORVEN[m.group(1)]] = bullets(rest, "D_KORVEN_%s" % ACT_KORVEN[m.group(1)].upper())
                break
        data["cutscenes"][cid] = bullets(own, "D_CS_%s" % cid.upper())
    elif head.startswith("Місія "):
        mid = "m%02d" % int(re.match(r"Місія (\d+)", head).group(1))
        mm = {"briefing": [], "radio": {}}
        # sub-blocks by **bold** headings
        sub = None
        chunks = {}
        for l in lines:
            s = l.strip()
            m = re.match(r"^\*\*(.+?)\*\*(.*)$", s)
            if m and not s.startswith("- "):
                sub = m.group(1).strip()
                chunks[sub] = [m.group(2)]
                continue
            if sub:
                chunks[sub].append(l)
        P = "D_%s" % mid.upper()
        for sub, ls in chunks.items():
            if sub == "Брифінг":
                mm["briefing"] = bullets(ls, P + "_B")
            elif sub == "Радіо":
                for cells in table(ls):
                    trig, who, cell = cells
                    qs = quotes(cell)
                    if not qs:
                        # a scripted moment with only a stage direction
                        mm.setdefault("moments", {})[trig] = add("%s_R_%s" % (P, trig.upper()), who.strip("[]"))
                        continue
                    base = re.sub(r"_\d+$", "", trig)
                    for q in qs:
                        mm["radio"].setdefault(base, []).append(line(who, "%s_R_%s" % (P, trig.upper()), q))
            elif sub.startswith("Заставка після місії"):
                data["cutscenes"][mid + "_after"] = bullets(ls, "D_CS_%s_AFTER" % mid.upper())
            elif sub.startswith("Радіо Корвен"):
                data["korven"][mid + "_after"] = bullets(ls, "%s_KORVEN" % P)
            elif sub.startswith("Після посадки"):
                # (the rule in brackets is for the code: stage 4)
                mm["after_landing"] = bullets(ls, P + "_AFTER")
        data["missions"][mid] = mm
    elif head in ACT_KORVEN:
        data["korven"][ACT_KORVEN[head]] = bullets(lines, "D_KORVEN_%s" % ACT_KORVEN[head].upper())

# speaker names (C_NAME_<id>); the ones already in strings.csv are kept
data["speakers"] = {sid: "C_NAME_" + sid for sid in NAMES}

# ---- strings.csv: drop the old D_* rows, check the ratings, append
with open(CSV, encoding="utf-8", newline="") as f:
    old = list(csv.reader(f))
have = {r[0]: r for r in old}
for n, qs in data.pop("_ratings_text").items():
    for k, q in zip(data["ratings"][n], qs):
        assert have[k][2] == q, "rating text differs: %s" % k
kept = [r for r in old if not r[0].startswith("D_")]
names_new = []
for sid, label in NAMES.items():
    if "C_NAME_" + sid not in have:
        names_new.append(["C_NAME_" + sid, label, label])
kept += names_new
for k, t in rows:
    kept.append([k, t, t])
with open(CSV, "w", encoding="utf-8", newline="") as f:
    w = csv.writer(f, lineterminator="\n")
    for r in kept:
        w.writerow(r)
with open(OUT, "w", encoding="utf-8") as f:
    json.dump(data, f, ensure_ascii=False, indent="\t")
    f.write("\n")
print("%d lines, %d new speaker names -> %s, %s" % (len(rows), len(names_new), CSV, OUT))
