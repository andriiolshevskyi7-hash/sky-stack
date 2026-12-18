#!/usr/bin/env python3
"""Reads the script for people, docs/campaign/DIALOGUES.md, into the lines
the localization files hold (docs/localization/uk/uk_*.json), the keys as
tools/gen_locale.py expects them:

  common.<trigger>[.<speaker>]   0.1, the battle radio's pool (variants)
  grade.<n>                      0.2, the Gramps' marks (variants)
  lida.<trigger>                 0.3, the upgrades screen
  cut.<scene>.<NN>[_2]           a cutscene's lines in order (a line broken
                                 by a stage note into two: NN, NN_2)
  radio_korven.<when>.<NN>       the Radio Korven's lines
  m<NN>.brief.<NN>               a mission's briefing
  m<NN>.radio[.phaseN].<trigger> its battle radio (the table's triggers)
  m<NN>.final_grade.<NN>         the final mark (mission 19)
  s<N>.brief / s<N>.radio        the extra sorties S1, S2

    python3 tools/dialogues_to_locale.py DIALOGUES.md out.json

writes {key: {"speaker", "text" | "variants", "radio_noise", "act"}} (act:
the file the key belongs in: act1..act5, common). Stage notes [ ... ] are
not lines; the scene names map to the ids in SCENES (a new scene: add it).
"""
import json
import re
import sys

# the speakers' names in the script -> ids (tools/gen_locale.py SPEAKERS)
NAMES = {
    "ДІД": "ded", "ІНІЙ": "iniy", "ПЕЛЬМЕНЬ": "pelmen", "ЛІДА": "lida", "ВАРГА": "varga",
    "БАРОН ШТОРМ": "baron", "БАРОН": "baron", "ШТОРМ": "baron", "ТІТКА ГАННА": "hanna", "ГАННА": "hanna",
    "ГРЕЙ": "grey", "ОКТАВІАН ГРЕЙ": "grey", "РАДІО КОРВЕН": "radio_korven",
    "АДМІРАЛ КОРНІЙЧУК": "korniychuk", "ГЕНЕРАЛ КОВТУН": "kovtun", "КОВТУН": "kovtun",
    "ПІЛОТ ТРАНСПОРТНИКА": "transport_pilot", "ДИСПЕТЧЕР": "dispatcher", "ДИСПЕТЧЕР БАЗИ": "dispatcher",
    "ОПЕРАТОР ПРОЖЕКТОРІВ": "searchlight_op", "БУЛЬДОЗЕР": "buldozer", "ЛЕЙТЕНАНТ БОЙКО": "buldozer",
    "ЯКІР": "yakir", "МИРОН": "myron", "ШТУРМАН МИРОН": "myron", "СТАС": "stas", "ТИМКО": "tymko", "СТРІЛЕЦЬ ТИМКО": "tymko", "БОРТМЕХАНІК СТАС": "stas", "ШТОРМ БАРОН": "baron",
    "КАПІТАН «ГОРДОГО»": "gordyi_captain", "ВАХТОВИЙ": "gordyi_watch",
    "КОРВЕНСЬКИЙ ПІЛОТ": "korven_pilot", "РЕЗЕРВНА ЛАНКА": "reserve_flight",
    "НЕВІДОМИЙ ГОЛОС В ЕФІРІ": "unknown_radio_voice", "НЕВІДОМИЙ ГОЛОС": "unknown_radio_voice",
    "НЕВІДОМИЙ": "unknown_radio_voice",
    "ЛАСТІВКА": "lastivka", "ЛИС": "lys", "ПУСТЕЛЬНИК": "hermit", "АДМІРАЛ ВЕЙЛ": "veil", "ВЕЙЛ": "veil",
    "РУДИЙ": "rudyi", "ПОЛКОВНИК РУДИЙ": "rudyi", "ОЛЕСЬ": "oles", "МАШИНІСТ": "machinist",
}

# the scenes (### Заставка «…» or a bold line in a mission) -> ids
SCENES = {
    "Гордий": "gordyi", "Аеродром, ранок": "aerodrome_morning", "Сирена": "siren", "Куля": "bullet",
    "Відступ": "retreat", "Шпиталь": "hospital", "Куля в сейфі": "bullet_in_safe", "Полярна ніч": "polar_night",
    "Сарай": "barn", "Холодна кава": "cold_coffee", "Без кави": "no_coffee", "Між берегами": "on_ice",
    "Цитадель": "citadel", "Ніч перед штурмом": "night_before_assault", "Епілог": "epilogue",
    # new in 3.0
    "Пошта": "mail", "Порожній стілець": "empty_chair", "Запасна машина": "spare_plane", "Вальс": "waltz",
    "Старий ведений": "old_wingman", "Дві чашки": "two_cups", "Перепустка": "pass_318",
    "Інший берег": "other_shore", "Наказ Вейла": "veil_order", "Новосілля": "housewarming",
    "Четвертий ангар": "fourth_hangar", "Ціна": "price",
}

QUOTE = re.compile(r"«")


def segments(s):
    """The «…» spans at the top level (nested «» kept inside), in order."""
    out, depth, cur = [], 0, ""
    for ch in s:
        if ch == "«":
            if depth > 0:
                cur += ch
            depth += 1
        elif ch == "»":
            depth -= 1
            if depth > 0:
                cur += ch
            elif depth == 0:
                out.append(cur.strip())
                cur = ""
            else:
                depth = 0
        elif depth > 0:
            cur += ch
    return [x for x in out if x]


def strip_notes(s):
    return re.sub(r"\s*\[[^\]]*\]\s*", " ", s).strip()


def speaker(who):
    """'ДІД (до Інія, тихіше)' -> ('ded', noise?)"""
    w = who.strip().strip("*").strip()
    m = re.match(r"^(.*?)\s*\((.*)\)\s*$", w)
    mod = ""
    if m:
        w, mod = m.group(1).strip(), m.group(2)
    if w.startswith("[") or w != w.upper():  # a note in bold, not a name
        return None, False
    sid = NAMES.get(w)
    if sid is None:
        raise SystemExit("unknown speaker: %r" % who)
    noise = bool(re.search(r"радіо|з землі|з моря|рації|ефір|по зв", mod))
    return sid, noise


def main(src, dst):
    lines = open(src, encoding="utf-8").read().split("\n")
    out = {}
    act = "common"
    ctx = None  # ("common", table) | ("scene", id) | ("mission", mid, part)
    mission = None
    counters = {}
    phase = ""

    def put(key, sid, text, noise, variants=None):
        if key in out:
            raise SystemExit("key twice: " + key)
        v = {"speaker": sid}
        if variants:
            v["variants"] = variants
        else:
            v["text"] = text
        v["radio_noise"] = noise
        v["act"] = act
        out[key] = v

    def seq(prefix, sid, segs, noise):
        n = counters.get(prefix, 0) + 1
        counters[prefix] = n
        for i, t in enumerate(segs):
            put("%s.%02d%s" % (prefix, n, "" if i == 0 else "_%d" % (i + 1)), sid, t, noise)

    pool_rows = []
    on_air = None
    conts = {}
    for raw in lines:
        s = raw.strip()
        h2 = re.match(r"^## (\d+)\.", s)
        if h2:
            n = int(h2.group(1))
            act = "common" if n == 0 else "act%d" % max(1, n - 1) if n <= 6 else act
            ctx = None
            continue
        if s.startswith("#") or s.startswith("**"):
            on_air = None
        if s.startswith("### "):
            t = s[4:]
            mission, phase = None, ""
            if t.startswith("0.1"):
                ctx = ("pool",)
            elif t.startswith("0.2"):
                ctx = ("grade",)
            elif t.startswith("0.3"):
                ctx = ("lida",)
            elif t.startswith("7"):
                ctx = None
            else:
                mm = re.match(r"^Місія (\d+)\.", t)
                ms = re.match(r"^Додатковий виліт S(\d)\.", t)
                sc = re.match(r"^Заставка «([^»]+)»", t)
                if mm:
                    mission = "m%02d" % int(mm.group(1))
                    ctx = ("mission", mission, None)
                elif ms:
                    mission = "s%d" % int(ms.group(1))
                    ctx = ("mission", mission, None)
                elif sc:
                    if sc.group(1) not in SCENES:
                        raise SystemExit("no id for the scene «%s»" % sc.group(1))
                    ctx = ("scene", SCENES[sc.group(1)])
                elif t.startswith("Сцена після титрів"):
                    ctx = ("scene", "post_credits")
                else:
                    ctx = None
            continue
        bold = re.match(r"^\*\*([^*]+)\*\*", s)
        if bold and ctx is not None:
            b = bold.group(1).strip()
            rk = re.match(r"^Радіо Корвен \((.*)\)", b)
            if rk:
                w = rk.group(1)
                m1 = re.search(r"після місії (\d+)", w)
                m2 = re.search(r"кінець акту (\d+)", w)
                when = "after_m%02d" % int(m1.group(1)) if m1 else "end_act%s" % m2.group(1) if m2 else "epilogue"
                ctx = ("korven", when, ctx)
                continue
            if ctx[0] == "korven":
                ctx = ctx[2]
            if ctx[0] in ("mission",) or (ctx[0] == "scene" and mission):
                mid = mission
                sc = re.match(r"^Заставка «([^»]+)»", b)
                if b.startswith("Брифінг"):
                    ctx = ("mission", mid, "brief")
                elif b.startswith("Радіо"):
                    ph = re.search(r"фаза (\d)", b)
                    phase = "phase%s." % ph.group(1) if ph and ph.group(1) != "1" else ""
                    ctx = ("mission", mid, "radio")
                elif sc:
                    if sc.group(1) not in SCENES:
                        raise SystemExit("no id for the scene «%s»" % sc.group(1))
                    ctx = ("scene", SCENES[sc.group(1)])
                elif b.startswith("Заставка після місії") or b.startswith("Після посадки") or b.startswith("Після місії"):
                    ctx = ("scene", "after_" + mid)
                elif b.startswith("Заставка перед брифінгом"):
                    ctx = ("scene", "before_" + mid)
                elif b.startswith("Заставка між фазами"):
                    ctx = ("scene", "between_phases_" + mid)
                elif b.startswith("Оцінка Діда (фінальна"):
                    ctx = ("mission", mid, "final_grade")
                elif b.startswith("Оцінка Діда"):
                    ctx = ("scene", "grade_" + mid)
                elif b.startswith("Додаткова коротка сцена") and "Варг" in b:
                    ctx = ("scene", "varga_trust")
                elif b.startswith("На поверненні"):
                    ctx = ("scene", "return_" + mid)
                elif b.startswith("["):
                    pass  # an editor's note
                else:
                    raise SystemExit("what is the part «%s» of %s?" % (b, mid))
            continue
        if ctx is None:
            continue
        # table rows
        if s.startswith("|"):
            cells = [c.strip() for c in s.strip("|").split("|")]
            if not cells or set(cells[0]) <= set("-: ") or cells[0] in ("Тригер", "Оцінка", "Персонаж", "Місія"):
                continue
            if ctx[0] == "pool":
                pool_rows.append(cells)
            elif ctx[0] == "grade":
                if not segments(cells[1]):
                    continue  # (10: the final scene's only)
                put("grade.%s" % cells[0], "ded", None, False, [strip_notes(x) for x in segments(cells[1])])
            elif ctx[0] == "lida":
                segs = [strip_notes(x) for x in segments(cells[1])]
                if len(segs) == 1:
                    put("lida." + cells[0], "lida", segs[0], False)
                else:
                    put("lida." + cells[0], "lida", None, False, segs)
            elif ctx[0] == "mission" and len(cells) >= 3:
                trig, who, text = cells[0], cells[1], cells[2]
                sid, noise = speaker(who)
                segs = segments(text)
                if sid is None or not segs:
                    continue
                if re.search(r"з землі|по радіо|по рації", who):
                    noise = True
                # a line split by a stage note: trig, trig_part_2, ...
                for i, t in enumerate(segs):
                    key = "%s.radio.%s%s" % (ctx[1], phase, trig if i == 0 else "%s_part_%d" % (trig, i + 1))
                    put(key, sid, strip_notes(t), noise)
            continue
        # a stage note: is a radio set on? the people it names are in the room
        if s.startswith("[") and ctx and ctx[0] == "scene":
            cap = re.search(r"газет[^«]*«([^»]+)»", s)
            if cap:  # a newspaper's headline: a caption
                put("cut.%s.newspaper" % ctx[1], "caption", cap.group(1).strip(), False)
            if re.search(r"ефір|радіостанц", s) and not re.search(r"вимика|тиша|Тиша", s):
                names = [n[:4] for n in re.findall(r"[А-ЯІЇЄҐ][а-яіїєґ'’]+", s)]
                on_air = "|".join(names) or "^$"
            else:
                on_air = None
            continue
        # dialogue lines
        dl = re.match(r"^-?\s*\*\*([^*]+?):\*\*\s*(.*)$", s)
        if dl:
            sid, noise = speaker(dl.group(1))
            segs = [strip_notes(x) for x in segments(dl.group(2))]
            if sid is None or not segs:
                continue
            if ctx[0] == "scene" and not noise and on_air and not re.search(on_air, dl.group(1).split("(")[0], re.I):
                noise = True  # heard through the set the stage note shows
            if ctx[0] == "korven" or (sid == "radio_korven" and ctx == ("scene", "epilogue")):
                seq("radio_korven." + (ctx[1] if ctx[0] == "korven" else "epilogue"), sid, [" ".join(segs)], noise)
            elif ctx[0] == "scene":
                seq("cut." + ctx[1], sid, segs, noise)
            elif ctx[0] == "mission" and ctx[2] in ("brief", "final_grade"):
                seq("%s.%s" % (ctx[1], ctx[2]), sid, segs, noise)
            elif ctx[0] == "mission":  # lines after the radio table: a short scene after it
                seq("cut.after_" + ctx[1], sid, segs, noise)
            continue
        # a newspaper's headline in a stage note: a caption
        cap = re.search(r"газет[^«]*«([^»]+)»", s)
        if cap and ctx[0] == "scene":
            put("cut.%s.newspaper" % ctx[1], "caption", cap.group(1).strip(), False)
    # the pool: a trigger with several speakers gets the speaker in its key
    by = {}
    for c in pool_rows:
        by.setdefault(c[0], []).append(c)
    for trig, rows in by.items():
        for c in rows:
            sid, noise = speaker(c[1])
            segs = [strip_notes(x) for x in segments(c[2])]
            key = "common.%s%s" % (trig, "." + sid if len(rows) > 1 else "")
            act = "common"
            if len(segs) == 1:
                put(key, sid, segs[0], noise)
            else:
                put(key, sid, None, noise, segs)
    json.dump(out, open(dst, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print("%d lines -> %s" % (len(out), dst))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
