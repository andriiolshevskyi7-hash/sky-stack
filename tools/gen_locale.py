#!/usr/bin/env python3
"""Builds the game's texts from the localization JSON files
(docs/localization/uk/uk_*.json and docs/localization/en/en_*.json; each
key -> {speaker, radio_noise, text | variants} or a plain string).
DIALOGUES.md is the script for people; the game reads only these files.

    python3 tools/gen_locale.py      (from the repository root)

then `godot --headless --import`.

Writes:
  locale/strings.csv     one row per line: the JSON key as is, "<key>.<n>"
                         for each variant (1-based); English, Ukrainian.
                         Rows of other keys (the game's own UI) are kept.
                         Speaker names C_NAME_<ID> come from SPEAKERS below.
  campaign/dialogues.json  the structure the radio and the briefing read:
    pool      common.<trigger>[.<speaker>]  -> {trigger: [{who, lines}]}
    lida      lida.<trigger>                -> {trigger: [keys]}
    ratings   grade.<n>                     -> {n: [keys]}
    cutscenes cut.<scene>.<line>            -> {scene: [entries]}
    korven    radio_korven.<when>[.<line>]  -> {when: [entries]}
    missions  m<NN>.brief.<line>            -> missions[m].briefing
              m<NN>.radio.<trigger>         -> missions[m].radio[trigger]
              m<NN>.<other>.<line>          -> missions[m][other]
    speakers  {ID: C_NAME_ID}
  An entry is {who, text (a key), noise (radio static)}; who = the
  speaker id in capitals ("ded" -> "DED"), its portrait is
  assets/portraits/portrait_<id>.png.

Radio triggers: a key whose name ends in _<n> (or _part_<n>) and follows a
line of the same trigger continues it: start, start_2, start_3 are one
trigger «start» with three lines; final_gag_1, final_gag_3 are one trigger
«final_gag_1». A numbered key that does not follow its base is a trigger of
its own (wave_1 ... wave_2).

Checks (exit 1 on a problem): the same keys in both languages, the same
speaker / noise / number of variants, the same placeholders, Ukrainian
quotes «…», English quotes “…”, no Cyrillic in English, every speaker has
a name.
"""
import csv
import glob
import json
import os
import re
import sys

SRC = "docs/localization"
CSV = "locale/strings.csv"
OUT = "campaign/dialogues.json"

# speaker id -> (English, Ukrainian) name on the radio
SPEAKERS = {
    "ded": ("GRAMPS", "ДІД"),
    "iniy": ("FROST", "ІНІЙ"),
    "pelmen": ("DUMPLING", "ПЕЛЬМЕНЬ"),
    "lida": ("LIDA", "ЛІДА"),
    "varga": ("VARGA", "ВАРГА"),
    "baron": ("BARON STORM", "БАРОН ШТОРМ"),
    "hanna": ("AUNT HANNA", "ТІТКА ГАННА"),
    "grey": ("GREY", "ГРЕЙ"),
    "radio_korven": ("RADIO KORVEN", "РАДІО КОРВЕН"),
    "korniychuk": ("ADMIRAL KORNIYCHUK", "АДМІРАЛ КОРНІЙЧУК"),
    "kovtun": ("GENERAL KOVTUN", "ГЕНЕРАЛ КОВТУН"),
    "transport_pilot": ("TRANSPORT PILOT", "ПІЛОТ ТРАНСПОРТНИКА"),
    "dispatcher": ("DISPATCHER", "ДИСПЕТЧЕР"),
    "searchlight_op": ("SEARCHLIGHT OPERATOR", "ОПЕРАТОР ПРОЖЕКТОРІВ"),
    "buldozer": ("BULLDOZER", "БУЛЬДОЗЕР"),
    "yakir": ("ANCHOR", "ЯКІР"),
    "myron": ("MYRON", "МИРОН"),
    "stas": ("STAS", "СТАС"),
    "tymko": ("TYMKO", "ТИМКО"),
    "gordyi_captain": ("CAPTAIN OF THE PROUD", "КАПІТАН «ГОРДОГО»"),
    "gordyi_watch": ("WATCH OFFICER", "ВАХТОВИЙ"),
    "korven_pilot": ("KORVEN PILOT", "КОРВЕНСЬКИЙ ПІЛОТ"),
    "reserve_flight": ("RESERVE FLIGHT", "РЕЗЕРВНА ЛАНКА"),
    "unknown_radio_voice": ("UNKNOWN VOICE", "НЕВІДОМИЙ ГОЛОС"),
    # new in the story 3.0
    "lastivka": ("SWALLOW", "ЛАСТІВКА"),
    "lys": ("FOX", "ЛИС"),
    "hermit": ("HERMIT", "ПУСТЕЛЬНИК"),
    "veil": ("ADMIRAL VEIL", "АДМІРАЛ ВЕЙЛ"),
    "rudyi": ("COLONEL RUDYI", "ПОЛКОВНИК РУДИЙ"),
    "oles": ("OLES", "ОЛЕСЬ"),
    "machinist": ("ENGINE DRIVER", "МАШИНІСТ"),
    "caption": ("", ""),
}

errors = []


def err(msg):
    errors.append(msg)


def load(lang):
    out = {}
    for path in sorted(glob.glob("%s/%s/%s_*.json" % (SRC, lang, lang))):
        part = os.path.basename(path)[len(lang) + 1:]
        d = json.load(open(path, encoding="utf-8"))
        for k, v in d.items():
            if k in out:
                err("key %s twice (%s)" % (k, part))
            out[k] = (part, v)
    return out


def texts(v):
    if isinstance(v, str):
        return [v]
    if "variants" in v:
        return list(v["variants"])
    return [v.get("text", "")]


PH = re.compile(r"%[0-9.]*[dsf]|\{\w*\}")
CYR = re.compile(r"[А-Яа-яІіЇїЄєҐґ]")

uk = load("uk")
en = load("en")
parts_uk = sorted({p for p, _ in uk.values()})
parts_en = sorted({p for p, _ in en.values()})
if parts_uk != parts_en:
    err("files differ: uk %s, en %s" % (parts_uk, parts_en))
for k in uk.keys() - en.keys():
    err("only in Ukrainian: " + k)
for k in en.keys() - uk.keys():
    err("only in English: " + k)

rows = []  # (key, en, uk)
for k, (part, vu) in uk.items():
    if k not in en:
        continue
    ve = en[k][1]
    tu, te = texts(vu), texts(ve)
    if isinstance(vu, dict) != isinstance(ve, dict):
        err("%s: a line in one language, a plain text in the other" % k)
    elif isinstance(vu, dict):
        for f in ("speaker", "radio_noise"):
            if vu.get(f) != ve.get(f):
                err("%s: %s %r vs %r" % (k, f, vu.get(f), ve.get(f)))
        if vu.get("speaker") and vu["speaker"] not in SPEAKERS:
            err("%s: speaker %s has no name in SPEAKERS" % (k, vu["speaker"]))
        if ("variants" in vu) != ("variants" in ve) or len(tu) != len(te):
            err("%s: variants differ" % k)
    for a, b in zip(tu, te):
        if sorted(PH.findall(a)) != sorted(PH.findall(b)):
            err("%s: placeholders differ" % k)
        if not a.strip() or not b.strip():
            err("%s: empty text" % k)
        if '"' in a or "„" in a or "“" in a or "”" in a:
            err("%s: Ukrainian quotes must be «…»: %s" % (k, a[:60]))
        if '"' in b or "«" in b or "»" in b or "„" in b:
            err("%s: English quotes must be “…”: %s" % (k, b[:60]))
        if CYR.search(b):
            err("%s: Cyrillic in English: %s" % (k, b[:60]))
    if len(tu) == 1 and not (isinstance(vu, dict) and "variants" in vu):
        rows.append((k, te[0], tu[0]))
    else:
        for i, (a, b) in enumerate(zip(tu, te)):
            rows.append(("%s.%d" % (k, i + 1), b, a))

if errors:
    print("\n".join(errors))
    sys.exit(1)


# ---------------------------------------------------------------- structure

def who(v):
    return str(v.get("speaker", "")).upper()


def entry(k, v):
    e = {"who": who(v), "text": k}
    if v.get("radio_noise"):
        e["noise"] = True
    return e


def keys_of(k, v):
    return ["%s.%d" % (k, i + 1) for i in range(len(v["variants"]))] if "variants" in v else [k]


CONT = re.compile(r"^(.*?)_(?:part_)?(\d+)$")


def base(t):
    m = CONT.match(t)
    return m.group(1) if m else t


data = {"pool": {}, "lida": {}, "ratings": {}, "cutscenes": {}, "korven": {}, "missions": {}, "speakers": {}}
last_trig = {}  # mission -> (trigger group, last key name)
for k, (part, v) in uk.items():
    if not isinstance(v, dict):
        continue  # plain UI text
    p = k.split(".")
    if p[0] == "common":
        trig = p[1]
        data["pool"].setdefault(trig, []).append({"who": who(v), "lines": keys_of(k, v)})
    elif p[0] == "lida":
        data["lida"][p[1]] = keys_of(k, v)
    elif p[0] == "grade":
        data["ratings"][p[1]] = keys_of(k, v)
    elif p[0] == "cut":
        data["cutscenes"].setdefault(p[1], []).append(entry(k, v))
    elif p[0] == "radio_korven":
        data["korven"].setdefault(p[1], []).append(entry(k, v))
    elif re.match(r"^(m\d\d|s\d)$", p[0]):  # the missions and the extra sorties S1, S2
        mm = data["missions"].setdefault(p[0], {"briefing": [], "radio": {}})
        if p[1] == "brief":
            mm["briefing"].append(entry(k, v))
        elif p[1] == "radio":
            name = ".".join(p[2:])  # m19.radio.phase2.start -> "phase2.start"
            group, prev = last_trig.get(p[0], ("", ""))
            if group and CONT.match(name) and base(name) in (group, base(group), prev, base(prev)):
                trig = group
            else:
                trig = name
            mm["radio"].setdefault(trig, []).append(entry(k, v))
            last_trig[p[0]] = (trig, name)
        else:
            mm.setdefault(p[1], []).append(entry(k, v))
used = sorted({e for e in (uk[k][1].get("speaker") for k in uk if isinstance(uk[k][1], dict)) if e})
data["speakers"] = {s.upper(): "C_NAME_" + s.upper() for s in used}

# ---------------------------------------------------------------- write

with open(CSV, encoding="utf-8", newline="") as f:
    old = list(csv.reader(f))
gen = {k for k, _, _ in rows}


def generated(key):
    # the rows this script owns: JSON keys (dotted, lower case), the old
    # DIALOGUES.md rows (D_*), the old ratings (C_RATE_*) and the speaker names
    return key in gen or key.startswith("D_") or key.startswith("C_RATE_") or ("." in key and key[:1].islower()) \
        or (key.startswith("C_NAME_") and key != "C_NAME_LIDA_FULL")


kept = [old[0]] + [r for r in old[1:] if r and not generated(r[0])]
for sid, (n_en, n_uk) in SPEAKERS.items():
    if sid == "caption":
        continue  # a caption has no speaker name (radio.gd shows none)
    kept.append(["C_NAME_" + sid.upper(), n_en, n_uk])
kept += [list(r) for r in rows]
with open(CSV, "w", encoding="utf-8", newline="") as f:
    w = csv.writer(f, lineterminator="\n")
    for r in kept:
        w.writerow(r)
with open(OUT, "w", encoding="utf-8") as f:
    json.dump(data, f, ensure_ascii=False, indent="\t")
    f.write("\n")
n_m = sum(len(m["radio"]) for m in data["missions"].values())
print("%d keys, %d rows -> %s; %d cutscenes, %d Радіо Корвен, %d missions (%d radio triggers) -> %s" % (
    len(uk), len(rows), CSV, len(data["cutscenes"]), len(data["korven"]), len(data["missions"]), n_m, OUT))
