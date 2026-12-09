"""リズムパネル 譜面づくりセット：タップの記録から、構成表と3難易度の譜面を作る

使い方
  1回目（構成表と譜面を作る）
    python taps_to_chart.py 動画ID-taps.json --title "曲名"
  2回目から（タップ記録ページで直した構成表で作り直す）
    python taps_to_chart.py 動画ID-taps.json --structure 動画ID-structure.json

出力（--out で場所を変えられる。省略時は記録と同じフォルダ）
  動画ID-structure.json  構成表（タップ記録ページの⑤で読み込む）
  動画ID-easy.json / -normal.json / -hard.json  譜面（⑥で読み込む・カセットにする）
  動画ID-report.json      テンポ・密度・決まりの検査の結果

Python 3.8 以上。ほかのライブラリは使わない（Claude のチャットのコード実行でも動く）。
ライセンス：MIT-0（作者：かみのそら）
"""
import argparse, collections, json, math, os, sys
try: sys.stdout.reconfigure(encoding="utf-8", errors="replace")   # Windows のコンソールでも文字化けで止まらないように
except Exception: pass

ap = argparse.ArgumentParser(description="タップの記録から、構成表と3難易度の譜面を作る")
ap.add_argument("taps", help="タップ記録ページで保存した 動画ID-taps.json")
ap.add_argument("--structure", help="タップ記録ページで直した 動画ID-structure.json（2回目から）")
ap.add_argument("--title", help="曲名（譜面とカセットに入る。構成表にあればそれを使う）")
ap.add_argument("--short-end", type=float, help="ショートの終わり（秒）。省略時はサビが終わる区切りから自動")
ap.add_argument("--out", help="出力フォルダ")
ap.add_argument("--rules", help="決まりのファイル（省略時はこのプログラムと同じフォルダの chart-rules.md）")
args = ap.parse_args()

# ---------- 0. 決まりの数値（chart-rules.md の「数値の設定」から読む） ----------
DEFAULT_RULES = {
    "density": {"EASY": 1.0, "NORMAL": 1.8, "HARD": None},
    "minGapSec": {"EASY": 0.6, "NORMAL": 0.34, "HARD": 0.21},
    "hardKeepEighthsOnFastSongs": True,
    "nearSec": {"oneStep": 0.45, "twoSteps": 0.75},
    "doublesEveryBars": {"NORMAL": 4, "HARD": 4, "NORMAL_chorus": 4, "HARD_chorus": 2,
                         "NORMAL_laterChorus": 2, "HARD_laterChorus": 1},
    "doubleAtEnd": True,
    "doubleMinApart": 2,
    "laterChorusAddTaps": True,
    "repeatSameMelody": True,
    "markerLateBeats": 0.6,
    "shortEndAroundSec": 90,
}
def load_rules():
    import re
    path = args.rules or os.path.join(os.path.dirname(os.path.abspath(__file__)), "chart-rules.md")
    rules = json.loads(json.dumps(DEFAULT_RULES))
    if not os.path.exists(path): return rules, None
    text = open(path, encoding="utf-8").read()
    m = re.search(r"##\s*数値の設定.*?```json\s*(\{.*?\})\s*```", text, re.S)
    if not m: return rules, path
    try: given_rules = json.loads(m.group(1))
    except ValueError as e: sys.exit(f"{path} の「数値の設定」が JSON として読めません：{e}")
    for k, v in given_rules.items():
        if isinstance(v, dict) and isinstance(rules.get(k), dict): rules[k].update(v)
        else: rules[k] = v
    return rules, path
R, RULES_PATH = load_rules()

d = json.load(open(args.taps, encoding="utf-8"))
if d.get("format") != "rhythm-panel-taps":
    sys.exit("タップ記録ページで保存した記録（動画ID-taps.json）を指定してください")
given = json.load(open(args.structure, encoding="utf-8")) if args.structure else {}
OFF = d.get("tapOffsetMs", 0)
VID = d["videoId"]
OUT = args.out or os.path.dirname(os.path.abspath(args.taps))
TITLE = (args.title or given.get("title") or VID).strip()[:48]
median = lambda xs: sorted(xs)[len(xs) // 2] if len(xs) % 2 else sum(sorted(xs)[len(xs) // 2 - 1:len(xs) // 2 + 1]) / 2

def fit_line(xs, ys):
    n = len(xs); mx = sum(xs) / n; my = sum(ys) / n
    sxx = sum((x - mx) ** 2 for x in xs)
    k = sum((x - mx) * (y - my) for x, y in zip(xs, ys)) / sxx if sxx else 0
    return k, my - k * mx

# ---------- 1. テンポの地図 ----------
# 1回目の拍のタップに「半拍」単位で番号をつける（抜け・余分・裏拍への切りかえを見分ける）。
# 各拍の時刻は、前後 ±8 回のタップに直線を当てはめてならす。テンポが揺れる曲でも合う
def tempo_map(taps):
    b = sorted(taps)
    P0 = median([y - x for x, y in zip(b, b[1:])])
    idx2 = [0]; per = [P0]
    for i in range(1, len(b)):
        P = median(per[-8:]); k2 = round(2 * (b[i] - b[i - 1]) / P)
        if k2 < 1: idx2.append(None); continue               # 余分なタップ
        prev = [j for j in idx2 if j is not None][-1]
        idx2.append(prev + k2)
        if k2 == 2: per.append(b[i] - b[i - 1])
    keep = [i for i, j in enumerate(idx2) if j is not None]
    I2 = [idx2[i] for i in keep]
    if sum(x % 2 for x in I2) > len(I2) / 2: I2 = [x + 1 for x in I2]   # 多くのタップが表拍になる向き
    I = [x / 2 for x in I2]; T = [b[i] for i in keep]
    lo = math.floor(min(I)); I = [x - lo for x in I]
    N = int(max(I)) + 1; out = []
    for n in range(N):
        pts = [(x, y) for x, y in zip(I, T) if abs(x - n) <= 8]
        for _ in range(3):
            k, c = fit_line([p[0] for p in pts], [p[1] for p in pts])
            r = [y - (k * x + c) for x, y in pts]
            sd = (sum(v * v for v in r) / len(r)) ** .5
            ok = [p for p, v in zip(pts, r) if abs(v) < max(60, 2.5 * sd)]
            if len(ok) == len(pts) or len(ok) < 4: break
            pts = ok
        out.append(k * n + c)
    # 拍の間隔がまわりから6%以上ずれているところは、まわりの間隔にそろえる
    iv = [y - x for x, y in zip(out, out[1:])]
    med = [median(iv[max(0, i - 4):i + 5]) for i in range(len(iv))]
    iv = [m if abs(v - m) > 0.06 * m else v for v, m in zip(iv, med)]
    sm = [out[0]]
    for v in iv: sm.append(sm[-1] + v)
    # そろえたことでずれた分を、タップに合わせてゆっくり戻す
    def at(x):
        k = min(max(int(x), 0), N - 2); return sm[k] + (x - k) * (sm[k + 1] - sm[k])
    res = [t - at(x) for x, t in zip(I, T)]
    corr = [median([r for x, r in zip(I, res) if abs(x - n) <= 16] or [0]) for n in range(N)]
    pad_ = [corr[0]] * 16 + corr + [corr[-1]] * 16
    corr = [sum(pad_[i:i + 33]) / 33 for i in range(N)]
    return [a + c for a, c in zip(sm, corr)]

hits_raw = sorted(t - OFF for t in d["hit"]["taps"])
beat_taps = [t - OFF for t in d["beat"]["taps"]]
tap_beats = tempo_map(beat_taps)
Ptap = median([y - x for x, y in zip(tap_beats, tap_beats[1:])])

# ---------- 2. 1回目のタップが何拍ごとか ----------
# 2回目のタップが、1回目の間隔の 1/4・3/4 のところに多く乗っていれば、1回目は2拍ごと（半分の音符）
def frac_quarter(beats):
    n = 0
    for t in hits_raw:
        k = max(0, min(len(beats) - 2, next((i for i in range(len(beats) - 1) if beats[i + 1] > t), len(beats) - 2)))
        f = (t - beats[k]) / (beats[k + 1] - beats[k]) * 4
        if round(f) % 2 == 1 and abs(f - round(f)) < 0.3: n += 1
    return n / max(1, len(hits_raw))
TAP_EVERY = given.get("tapEvery") or (2 if frac_quarter(tap_beats) > 0.12 and 60000 / (Ptap / 2) <= 200 else 1)
if TAP_EVERY == 2:
    q = [tap_beats[0]]
    for a_, b_ in zip(tap_beats, tap_beats[1:]): q += [(a_ + b_) / 2, b_]
    tap_beats = q

def make_time(beats):
    n = len(beats)
    def beat_time(x):
        if x < 0: return beats[0] + x * (beats[1] - beats[0])
        if x >= n - 1: return beats[-1] + (x - (n - 1)) * (beats[-1] - beats[-2])
        k = int(x); return beats[k] + (x - k) * (beats[k + 1] - beats[k])
    def time_beat(t):
        if t < beats[0]: return (t - beats[0]) / (beats[1] - beats[0])
        if t >= beats[-1]: return n - 1 + (t - beats[-1]) / (beats[-1] - beats[-2])
        lo, hi = 0, n - 1
        while hi - lo > 1:
            m = (lo + hi) // 2
            if beats[m] <= t: lo = m
            else: hi = m
        return lo + (t - beats[lo]) / (beats[lo + 1] - beats[lo])
    return beat_time, time_beat

# ---------- 3. 小節の頭（拍の数え始め） ----------
# 区切りの印は、小節の頭より少し遅れて押されることが多い（0.6拍ほど）。印がいちばん小節の頭にそろう数え始めを選ぶ
_, tb0 = make_time(tap_beats)
marks = sorted((m[0] - OFF, m[1]) for m in d["beat"].get("markers", []))
merged = []
for t, k in marks:                                         # 2拍以内の押し直しは、早いほうの時刻・あとの種類
    if merged and tb0(t) - tb0(merged[-1][0]) < 2: merged[-1] = (merged[-1][0], k)
    else: merged.append((t, k))
LATE = R["markerLateBeats"]
def phase_cost(ph):
    c = 0
    for t, _ in merged:
        x = (tb0(t) - ph - LATE) % 4
        c += min(x, 4 - x)
    return c
FIRST = given.get("firstBarBeat")
if FIRST is None:
    FIRST = min(range(4), key=phase_cost) if merged else 0
BEATS = tap_beats[FIRST:]
beat_time, time_beat = make_time(BEATS)
Q = median([y - x for x, y in zip(BEATS, BEATS[1:])]); BPM = 60000 / Q
E = Q / 2; t0 = BEATS[0]
ivs = [y - x for x, y in zip(BEATS[2:-2], BEATS[3:-2])]
BPM_RANGE = [round(60000 / max(ivs), 1), round(60000 / min(ivs), 1)]

# ---------- 4. 2回目のタップを8分の位置に寄せる ----------
errs = sorted((time_beat(t) * 2 - round(time_beat(t) * 2)) * E for t in hits_raw)
BIAS = errs[len(errs) // 2]                                 # 2回目が全体に遅れていた分
user_double = set(); slots = []; prev = None
for t in hits_raw:
    g = round(time_beat(t - BIAS) * 2)
    if prev is not None and t - prev < 40: user_double.add(g)  # ほぼ同時の2つ押し＝両手のつもり
    elif g not in slots: slots.append(g)
    prev = t
slots = sorted(set(slots))
ms_of = lambda g: int(round(beat_time(g / 2)))
bar_of = lambda g: math.floor(g / 8) + 1                    # 1小節目の頭が拍0
slot_in_bar = lambda g: g % 8
def bar_ms(b): return int(round(beat_time((b - 1) * 4)))
def ms_bar(t): return round(time_beat(t) / 4) + 1            # いちばん近い小節の頭

# ---------- 5. 構成表 ----------
KIND_NAME = {"I": "前奏・間奏・後奏", "A": "Aメロ", "B": "Bメロ", "S": "サビ", "C": "そのほか"}
if given.get("sections"):
    # 直した構成表：区切りの時刻を、いちばん近い小節の頭にそろえて使う
    SECTIONS = []
    for s in sorted(given["sections"], key=lambda s: s["startMs"]):
        b = -1 if s["startMs"] <= 0 else ms_bar(s["startMs"])
        if SECTIONS and b <= SECTIONS[-1][0]: continue
        SECTIONS.append((b, s.get("kind", "I"), (s.get("group") or "").strip(), s.get("note", "")))
else:
    SECTIONS = []
    for t, k in merged:
        b = round((time_beat(t) - LATE) / 4) + 1
        if b < 1: b = -1
        if SECTIONS and b <= SECTIONS[-1][0]:
            SECTIONS[-1] = (SECTIONS[-1][0], k, k if k in "ABS" else "", ""); continue
        SECTIONS.append((b, k, k if k in "ABS" else "", ""))   # 同じ種類の区間は同じメロディとみなす（構成表で変えられる）
    if not SECTIONS or SECTIONS[0][0] != -1:
        SECTIONS.insert(0, (-1, "I", "", ""))
if SECTIONS[0][0] != -1: SECTIONS.insert(0, (-1, "I", "", ""))
def section_of(g):
    b = bar_of(g); cur = SECTIONS[0]
    for s in SECTIONS:
        if b >= s[0]: cur = s
    return cur
FIRST_S = next((s[0] for s in SECTIONS if s[1] == "S"), None)
last_hit_bar = bar_of(max(slots)) + 1
def sec_len(i):
    end = SECTIONS[i + 1][0] if i + 1 < len(SECTIONS) else last_hit_bar
    return end - max(SECTIONS[i][0], 1)
# 同じメロディ：同じ印の区間は、最初の区間を手本にする
SAME_MELODY = []
first_of = {}
for i, (b, k, g, n) in enumerate(SECTIONS):
    if not g or b < 1: continue
    if g in first_of:
        j = first_of[g]; nb = min(sec_len(i), sec_len(j)) // 2 * 2
        if nb >= 2: SAME_MELODY.append((b, SECTIONS[j][0], nb))
    else: first_of[g] = i

# 同じメロディのあとの区間には、手本の区間でたたいた打点も足す（同じ伴奏が鳴っているので、音のある瞬間）
LINK_UNIT = {}
for later, model, nbars in SAME_MELODY:
    shift = (later - model) * 8
    lo, hi = (model - 1) * 8, (model - 1 + nbars) * 8
    if R["laterChorusAddTaps"] and next(s[1] for s in SECTIONS if s[0] == later) == "S":   # 盛り上がり：サビだけ
        slots = sorted(set(slots) | {g + shift for g in slots if lo <= g < hi})
    for k in range(nbars // 2):
        LINK_UNIT[(later, k)] = (model, k)

dur_video = d.get("videoDurationMs") or (ms_of(max(slots)) + 5000)
last_ms = ms_of(max(slots))
DURATION = int(min(dur_video, last_ms + 3500))
# ショートの終わり：サビが終わる区切りのうち、90秒にいちばん近いところ（50〜130秒）
SHORT_FIXED = bool(args.short_end) or bool(given.get("shortEndFixed"))
if args.short_end: SHORT_END = int(args.short_end * 1000)
elif given.get("shortEndFixed") and given.get("shortEndMs"): SHORT_END = int(given["shortEndMs"])
else:
    cands = [bar_ms(SECTIONS[i + 1][0]) for i in range(len(SECTIONS) - 1) if SECTIONS[i][1] == "S"]
    aim = R["shortEndAroundSec"] * 1000; lo_, hi_ = aim - 40000, aim + 40000
    good = [t for t in cands if lo_ <= t <= hi_]
    allb = [bar_ms(s[0]) for s in SECTIONS[1:] if lo_ <= bar_ms(s[0]) <= hi_]
    SHORT_END = min(good or allb or [min(aim, DURATION - 5000)], key=lambda t: abs(t - aim))

# ---------- 6. 難易度ごとに打点を選ぶ ----------
BEAT_SLOTS = sorted(set(round(time_beat(t - OFF) * 2) for t in d["beat"]["taps"] if abs(time_beat(t - OFF) * 2 - round(time_beat(t - OFF) * 2)) * E < 120))
def prio(g):
    s = slot_in_bar(g)
    return {0: 5, 4: 4, 2: 3, 6: 3}.get(s, 1)

def pick(cands, min_gap):
    kept = []
    for g in sorted(cands, key=lambda g: (-prio(g), g)):
        if all(abs(ms_of(g) - ms_of(k)) >= min_gap for k in kept):
            kept.append(g)
    return sorted(kept)

LEVELS = {
    "EASY":   dict(cands=sorted(set([g for g in slots if slot_in_bar(g) in (0, 4)] + BEAT_SLOTS)), gap=R["minGapSec"]["EASY"] * 1000),
    "NORMAL": dict(cands=slots, gap=R["minGapSec"]["NORMAL"] * 1000),
    # 速い曲（8分が最短の間隔より短い）では、HARD だけ8分を残す（hardKeepEighthsOnFastSongs）
    "HARD":   dict(cands=slots, gap=min(R["minGapSec"]["HARD"] * 1000, E * 0.95) if R["hardKeepEighthsOnFastSongs"] else R["minGapSec"]["HARD"] * 1000),
}
RATE = {k: v for k, v in R["density"].items() if v}   # 4小節ごとに、この密度（打/秒）をこえないように減らす

def cap(level, chosen):
    if level not in RATE: return chosen
    chosen = sorted(chosen)
    blocks = collections.defaultdict(list)
    for g in chosen: blocks[math.floor(g / 32)].append(g)
    keep = []
    for b, gs in blocks.items():
        gs = list(gs)
        secs = (beat_time(b * 16 + 16) - beat_time(b * 16)) / 1000
        limit_n = int(RATE[level] * secs + 0.5)
        while len(gs) > limit_n:
            def crowd(g):
                i = gs.index(g); n = [x for x in (gs[i-1] if i else None, gs[i+1] if i+1 < len(gs) else None) if x is not None]
                return min(abs(g - x) for x in n) if n else 99
            gs.remove(min(gs, key=lambda g: (prio(g), crowd(g), -g)))
        keep += gs
    return sorted(keep)

# ---------- 7. 両手押しの場所 ----------
def doubles_for(level, chosen):
    if level == "EASY":
        return set()
    out = set(g for g in user_double if g in chosen)
    by_bar = collections.defaultdict(list)
    for g in chosen: by_bar[bar_of(g)].append(g)
    for b, gs in by_bar.items():
        if b < 1: continue
        kind, group = section_of(gs[0])[1], section_of(gs[0])[2]
        DB = R["doublesEveryBars"]
        every = DB.get(level) or 0
        if kind == "S":
            later = section_of(gs[0])[0] != FIRST_S
            every = DB.get(level + ("_laterChorus" if later else "_chorus")) or 0   # 盛り上がり：あとのサビは多く
        if every and (b - 1) % every == 0:
            first = min(gs)
            if slot_in_bar(first) <= 1:
                out.add(first)
    if R["doubleAtEnd"]: out.add(max(chosen))     # 最後
    return out

# ---------- 8. マスを決める（くり返し・流れ） ----------
rc = lambda p: divmod(p - 1, 5)
pad = lambda r, c: r * 5 + c + 1
cheb = lambda a, b: max(abs(rc(a)[0] - rc(b)[0]), abs(rc(a)[1] - rc(b)[1]))

def limit(gap):
    return 1 if gap < R["nearSec"]["oneStep"] * 1000 else (2 if gap < R["nearSec"]["twoSteps"] * 1000 else 9)

def legal(p, prev, prev2, gap):
    if p in prev or p in prev2: return False
    if prev and min(cheb(p, q) for q in prev) > limit(gap): return False
    return True

def partner(p, avoid):
    r, c = rc(p)
    for cc in ([4 - c] if abs(4 - c - c) >= 2 else []) + [0, 4, 1, 3]:
        q = pad(r, cc)
        if abs(cc - c) >= R["doubleMinApart"] and q not in avoid: return q
    return None

TRANSFORMS = [(fr, fc, dr, dc) for fr in (0, 1) for fc in (0, 1) for dr in (0, -1, 1, -2, 2) for dc in (0, -1, 1, -2, 2)]
TRANSFORMS.sort(key=lambda t: (abs(t[2]) + abs(t[3]), t[0] + t[1]))

def apply_t(p, t):
    fr, fc, dr, dc = t
    r, c = rc(p)
    if fr: r = 4 - r
    if fc: c = 4 - c
    r, c = r + dr, c + dc
    return pad(r, c) if 0 <= r <= 4 and 0 <= c <= 4 else None

def unit_key(g):
    b = bar_of(g)
    if b < 1: return (-99, math.floor(g / 16))
    sb = max(section_of(g)[0], 1)
    return (sb, (b - sb) // 2)
def unit_base(key):
    sb, k = key
    return k * 16 if sb == -99 else (sb - 1) * 8 + k * 16

def place(level, chosen, dbl):
    units = collections.defaultdict(list)
    for g in chosen: units[unit_key(g)].append(g)             # 区間の始まりから2小節ずつ
    memo = []                                                   # (形, {位置: マス})
    by_unit = {}
    st = dict(notes=[], prev=set(), prev2=set(), prev_ms=None, pos=(2, 1), dirn=(0, 1), orient=0)

    def flow_pad(ms, s):
        gap = ms - s["prev_ms"] if s["prev_ms"] is not None else 10 ** 6
        prev, prev2 = s["prev"], s["prev2"]
        if gap >= R["nearSec"]["twoSteps"] * 1000 or not prev:
            s["orient"] ^= 1                                    # 新しい線：横と縦を交互に
            cur = pad(*s["pos"])
            cands = [q for q in range(1, 26) if legal(q, prev, prev2, gap)]
            cands.sort(key=lambda q: (abs(cheb(q, cur) - 2), abs(rc(q)[0] - 2) + abs(rc(q)[1] - 2), q))
            p = cands[0]; r, c = rc(p)
            s["dirn"] = (0, 1 if c < 2 else -1) if s["orient"] == 0 else (1 if r < 2 else -1, 0)
            return p
        r, c = s["pos"]; dr, dc = s["dirn"]
        nr, nc = r + dr, c + dc
        if not (0 <= nr <= 4 and 0 <= nc <= 4):                 # 端：となりへずれて折り返す
            if dr == 0: nr, nc = r + (1 if r < 4 else -1), c
            else: nr, nc = r, c + (1 if c < 4 else -1)
            s["dirn"] = (-dr, -dc)
        p = pad(nr, nc)
        if not legal(p, prev, prev2, gap):
            cands = [q for q in range(1, 26) if legal(q, prev, prev2, gap)]
            cands.sort(key=lambda q: (cheb(q, pad(r, c)), q))
            p = cands[0]
        return p

    def put(g, p, s, want2=None, avoid=frozenset()):
        ms = ms_of(g)
        taken = {p}
        if g in dbl:
            q = None
            if want2 and want2 not in s["prev"] | s["prev2"] and want2 != p:
                q = want2                                         # 手本と同じ相方のマス
            if q is None:
                q = partner(p, s["prev"] | s["prev2"] | set(avoid))   # 次に来る手本のマスはあけておく
            if q: taken.add(q)
        for x in taken: s["notes"].append([ms, x])
        s["prev2"], s["prev"], s["prev_ms"], s["pos"] = s["prev"], taken, ms, rc(p)

    def run_unit(u, gs, tmpl, t, s):
        base = unit_base(u)
        s = dict(s, notes=list(s["notes"]))
        mine = {}
        for k, g in enumerate(gs):
            ms = ms_of(g); gap = ms - s["prev_ms"] if s["prev_ms"] is not None else 10 ** 6
            want = tmpl.get(g - base) if tmpl else None
            if want is not None:
                p = apply_t(want, t)
                if p is None or not legal(p, s["prev"], s["prev2"], gap):
                    return None
            else:
                nxt = next((h for h in gs[k + 1:] if tmpl and (h - base) in tmpl), None) if tmpl else None
                p = None
                if nxt is not None:
                    # 手本の打点のあいだに足す打点：次の手本のマスへ自然につながる場所に置く
                    target = apply_t(tmpl[nxt - base], t)
                    ngap = ms_of(nxt) - ms
                    soon = {apply_t(tmpl[h - base], t) for h in gs[k + 1:k + 3] if (h - base) in tmpl}
                    cands = [q for q in range(1, 26) if legal(q, s["prev"], s["prev2"], gap)
                             and target is not None and q not in soon and target not in s["prev"]
                             and (gs[k + 1] != nxt or cheb(q, target) <= limit(ngap))]
                    if cands:
                        cur = pad(*s["pos"])
                        p = min(cands, key=lambda q: (cheb(q, target) + cheb(q, cur), q))
                if p is None:
                    p = flow_pad(ms, s)
            w2 = None
            if tmpl and ("d", g - base) in tmpl:
                w2 = apply_t(tmpl[("d", g - base)], t)
            mine[g - base] = p
            nxt_pads = {apply_t(tmpl[h - base], t) for h in gs[k + 1:k + 3] if tmpl and (h - base) in tmpl} - {None}
            put(g, p, s, w2, nxt_pads)
            if g in dbl and len(s["prev"]) == 2:
                mine[("d", g - base)] = next(x for x in s["prev"] if x != p)
        return s, mine

    for u in sorted(units, key=unit_base):
        gs = units[u]
        base = unit_base(u)
        shape = {g - base for g in gs}
        tmpl, best = None, 0
        for sh, mp in memo:
            j = len(shape & sh) / len(shape | sh)
            if j > best: best, tmpl = j, mp
        res = None
        if R["repeatSameMelody"] and u in LINK_UNIT and LINK_UNIT[u] in by_unit:              # 同じメロディ：手本の区間の並びを使う
            for t in TRANSFORMS:
                res = run_unit(u, gs, by_unit[LINK_UNIT[u]], t, st)
                if res: break
        if not res and R["repeatSameMelody"] and best >= 0.75:
            for t in TRANSFORMS:                                # くり返し：同じ並び（だめなら反転・ずらし）
                res = run_unit(u, gs, tmpl, t, st)
                if res: break
        if not res:
            res = run_unit(u, gs, None, None, st)
        if best < 1.0:
            memo.append((shape, res[1]))                        # この形も、あとのくり返しの手本にする
        by_unit[u] = res[1]
        st = res[0]
    return sorted(st["notes"])

# ---------- 8b. 確かめる ----------
def check(notes, level):
    by = collections.defaultdict(set)
    for ms, p in notes: by[ms].add(p)
    ts = sorted(by)
    bad = []
    for i in range(1, len(ts)):
        gap = ts[i] - ts[i - 1]
        a, b = by[ts[i - 1]], by[ts[i]]
        if a & b: bad.append((ts[i], "同じマスが続く"))
        if i >= 2 and by[ts[i - 2]] & b: bad.append((ts[i], "A-B-A"))
        if min(cheb(x, y) for x in a for y in b) > limit(gap): bad.append((ts[i], f"間隔{gap}msで遠い"))
    for t in ts:
        if len(by[t]) == 2:
            x, y = sorted(by[t])
            if rc(x)[0] != rc(y)[0] or abs(rc(x)[1] - rc(y)[1]) < R["doubleMinApart"]: bad.append((t, "両手が近い"))
    gaps = [b - a for a, b in zip(ts, ts[1:])]
    span = (ts[-1] - ts[0]) / 1000
    return dict(level=level, notes=len(notes), times=len(ts), doubles=len(notes) - len(ts),
                density=round(len(ts) / span, 2), min_gap=min(gaps), problems=bad[:10], n_problems=len(bad))


# ---------- 9. 書き出す ----------
os.makedirs(OUT, exist_ok=True)
structure = {
    "format": "rhythm-panel-structure", "version": 1, "title": TITLE,
    "videoSource": d["videoSource"], "videoId": VID,
    "bpm": round(BPM, 2), "bpmRange": BPM_RANGE, "firstBeatMs": int(round(t0)), "beatsPerBar": 4,
    "tapEvery": TAP_EVERY, "firstBarBeat": FIRST, "shortEndMs": SHORT_END, "shortEndFixed": SHORT_FIXED,
    "bars": [bar_ms(b) for b in range(1, 1000) if bar_ms(b) < dur_video],
    "sections": [{"startMs": 0 if b < 1 else bar_ms(b), "bar": max(b, 0), "kind": k, "group": g,
                  "note": n or KIND_NAME.get(k, "")} for b, k, g, n in SECTIONS],
    "note": "group（同じメロディの印）が同じ区間は、最初の区間と同じたたき方になります。kind：I=前奏・間奏・後奏、A=Aメロ、B=Bメロ、S=サビ、C=そのほか",
}
report = {"title": TITLE, "rulesFile": RULES_PATH, "rules": R, "bpm": round(BPM, 2), "bpmRange": BPM_RANGE, "tapEvery": TAP_EVERY, "firstBarBeat": FIRST,
          "firstBarMs": round(t0), "tapOffsetMs": OFF, "hitBiasMs": round(BIAS),
          "hits": len(hits_raw), "userDoubles": sorted(ms_of(g) for g in user_double),
          "sections": [f"{'はじめ' if b < 1 else str(b) + '小節'}〜 {KIND_NAME.get(k, k)}{'（' + g + '）' if g else ''}" for b, k, g, n in SECTIONS],
          "sameMelody": [f"{a}小節から{n}小節 ＝ {m}小節からと同じ" for a, m, n in SAME_MELODY],
          "durationMs": DURATION, "shortEndMs": SHORT_END, "levels": []}
for level, cfg in LEVELS.items():
    chosen = cap(level, pick(cfg["cands"], cfg["gap"]))
    dbl = doubles_for(level, chosen)
    notes = place(level, chosen, dbl)
    chart = {"version": 1, "title": TITLE, "difficulty": level, "durationMs": DURATION,
             "shortEndMs": SHORT_END, "videoSource": d["videoSource"], "videoId": VID, "videoStartMs": 0,
             "notes": notes}
    with open(os.path.join(OUT, f"{VID}-{level.lower()}.json"), "w", encoding="utf-8") as f:
        json.dump(chart, f, ensure_ascii=False, separators=(",", ":"))
    report["levels"].append(check(notes, level))
with open(os.path.join(OUT, f"{VID}-structure.json"), "w", encoding="utf-8") as f:
    json.dump(structure, f, ensure_ascii=False, indent=1)
with open(os.path.join(OUT, f"{VID}-report.json"), "w", encoding="utf-8") as f:
    json.dump(report, f, ensure_ascii=False, indent=1)

# 人が読む要約
print(f"曲名：{TITLE}")
print(f"決まり：{os.path.basename(RULES_PATH) if RULES_PATH else '（ファイルなし。はじめの値）'}")
print(f"テンポ：約 {BPM:.1f} BPM（{BPM_RANGE[0]}〜{BPM_RANGE[1]}）" + ("、1回目は2拍ごと" if TAP_EVERY == 2 else ""))
print(f"ずれ：{OFF} ms、2回目の遅れ {round(BIAS)} ms")
print("構成：")
for line in report["sections"]: print("  " + line)
for line in report["sameMelody"]: print("  同じメロディ：" + line)
print(f"ショートの終わり：{SHORT_END / 1000:.1f} 秒 ／ FULL：{DURATION / 1000:.1f} 秒")
for r in report["levels"]:
    print(f"{r['level']:6s} 打点 {r['notes']}（両手押し {r['doubles']}）密度 {r['density']} 打/秒 最短 {r['min_gap'] / 1000:.2f} 秒 決まりの検査 {'OK' if not r['n_problems'] else str(r['n_problems']) + ' 件'}")
print(f"書き出した場所：{OUT}")
