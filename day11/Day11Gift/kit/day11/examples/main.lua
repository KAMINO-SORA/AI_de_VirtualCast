-- Test11Gift：シーズン制の設置型ギフト「応援トロフィー」
-- 仕様：docs/kit/day11/season-gift-spec.md
-- 土台：Day10Gift（名乗り・持ち主・配信者のルームのしくみは、そのまま使う）
--
-- ・トロフィーを USE して名乗った人を、VCI ストレージに記録する（1人1つの key。値に「はじめて名乗った時刻」と名前）
-- ・人数で段階（0〜5）が決まる。段階でトロフィーの形・色、エフェクト、盾、金の星が変わる
-- ・配信者のルームでは看板の姿。配信者が看板を USE すると演出 ON / OFF。ON のときだけエフェクトと達成演出を出す
-- ・シーズンの前・中・あと で、名乗れるか・看板の姿が変わる（日付は Lua のいちばん上に書く）
--
-- ストレージを読む・書く、ルーム・日付を判定する、達成演出を決めるのは、VCI 全体の所有者のパソコン（update）だけ。
-- 結果は vci.state に書き、全員のパソコン（updateAll）が、それを見て見た目・エフェクト・音を「自分の画面だけ」で出す。

-- ───────────── 設定（組み立てプログラムが、版ごとにこの8行を書きかえる）─────────────
local STREAMER_ID = "＜あなたのID＞"
local LAMPS = false
local SWITCHES = false
local COUNT_STREAMER = false
local SEASON_NAME = "2026冬"
local SEASON_START = "2026-12-15"
local SEASON_END = "2027-03-14"
local PROMO = "このトロフィーをルームに置いて USE すると、ここに名前がのります"

-- ───────────── 段階（書きかえてもよい）─────────────
local STAGE_AT = { 1, 4, 10, 25, 50 }            -- 段階1〜5になる人数
local NEXT_LABEL = { "はじめての応援", "キラキラ", "銅の盾", "銀の盾", "金の盾" } -- 「◯◯まで あと◯人」
local TEST_COUNTS = { 0, 1, 4, 10, 25, 50 }       -- 人数スイッチ（本当の人数 → 0 → 1 → … → 50 → 本当の人数）
local TEST_PHASES = { "before", "in", "after" }  -- 日付スイッチ（本当の日付 → 前 → 中 → あと → 本当の日付）
local PHASE_NAME = { before = "シーズンの前", ["in"] = "シーズンの中", after = "シーズンのあと" }

-- ───────────── きまり ─────────────
local FAN_TAG = "fans"          -- 応援してくれている人の記録につけるタグ
local FAN_PREFIX = "f"          -- 記録の key："f" + プレイヤーの記号。値："2|はじめて名乗った時刻|名前"
local ROOM_PREFIX = "r"         -- 配信者のルームの key："r" + ルームキーの記号
local OWN_PREFIX = "o"          -- トロフィーの持ち主の key："o" + ルームキーの記号 + プレイヤーの記号
local CEL_KEY = "c"             -- 祝った段階（数の文字）
local MAX_KEY = "m"             -- 届いたいちばん上の段階と、盾をもらった日："段階|日3|日4|日5"
local POSE_PREFIX = "p"         -- 盾の置き場所の key："p" + ルームの記号 + 盾の段階（3〜5）。値は「看板から見た位置と向き」か "0"（看板の下）
local ASK_MESSAGE = "Test11Gift.ask"
local HERE_MESSAGE = "Test11Gift.here"
local LOOK_DELAY = 3
local ASK_WAIT = 2
local MATCH_UNTIL = 20
local MATCH_RETRY = 2
local RESTORE_RECENT = 300
local RESTORE_DISTANCE = 0.3
local HEARTBEAT = 60
local SHOW_NAMES = 10
local NAME_SHOW_CHARS = 8
local NAME_SAVE_CHARS = 40
local NEW_SECONDS = 3 * 3600    -- 名乗ってから3時間は NEW（1回の配信のあいだ見えるくらい）
local JUDGE_INTERVAL = 5
local READ_SIGN = 30            -- 看板のとき、記録を読み直す（秒）
local READ_TROPHY = 60          -- トロフィーのとき
local META_INTERVAL = 120       -- 祝った段階・届いた段階を読み直す（秒）
local RETRY_INTERVAL = 10
local WAIT_LIMIT = 40
local CEL_LEN = 9               -- 達成演出の文字を出す長さ（秒）
local DROP_START = 1.2          -- 達成演出が始まってから、1つ目の盾が降り始めるまで（秒）
local DROP_EACH = 1.6           -- 盾が1つ降りる長さ（秒）
local DROP_HEIGHT = 0.8         -- 盾が降りてくる高さ（m）
local SHAKE_SPEED = 1.2         -- 金の星：この速さ（m/秒）より速く動いたらキラキラ
local SHAKE_HOLD = 1.5          -- 遅くなってから、キラキラを止めるまで（秒）
local SPARKLE_MAX = 8           -- 続けてキラキラを出す長さの上限（秒）。そのあと2秒休む
local SPARKLE_SCALE = 0.18      -- 金の星のキラキラの大きさ（もとのエフェクトは左右に約1m）
local SPARKLE_SPEED = 0.9       -- 金の星のキラキラの速さ（少しゆっくりにして、長く残す）
local SPARKLE_HUE_CYCLE = 4     -- キラキラの色がひとまわりする時間（秒）。ゆっくり変えて、点滅にしない
local SPARKLE_SATURATION = 0.45 -- キラキラの色のこさ（0＝白、1＝こい色）。パステルの虹色
local SPARKLE_BRIGHTNESS = 0.9  -- キラキラの明るさ（1 より少し下げて、まぶしくしない）
local SPARKLE_ALPHA = 0.8       -- キラキラのとうめい度（1＝とうめいでない）
local FANFARE_VOLUME = 0.1      -- ファンファーレの音量（0〜1）。0.6、0.2 では大きかった（VR で確かめた）
local HIDE = Vector3.__new(0.0001, 0.0001, 0.0001) -- 隠す（当たり判定がある部品なので 0 にはしない）
local SHOW = Vector3.__new(1, 1, 1)

-- 盾の置き場所（看板の中の位置。組み立てプログラムと同じ数）
local SHIELD_X = { [3] = -0.33, [4] = 0.0, [5] = 0.33 }
local SHIELD_Y = 0.045
local SHIELD_Z = -0.15

-- 金の星・スイッチの「いつもの場所」（Gift から見た位置。x＝右、y＝上、z＝奥。表は -z）
local STAR_HOME = { 0.66, 0.12, -0.10 }  -- 看板の右（台の横）
local SWITCH_NAMES = { "CountSwitch", "DateSwitch", "FormSwitch" }
local SWITCH_HOME = { { -0.94, 0.03, -0.12 }, { -0.84, 0.03, -0.12 }, { -0.74, 0.03, -0.12 } } -- 札の下（左から 人数・日付・姿）

-- エフェクト（段階ごと）：色・大きさの倍率・速さ
local GLOW = {
    [2] = { color = Color.__new(1.00, 1.00, 1.00, 0.55), scale = 0.70, speed = 0.8 }, -- 小さな光の粒
    [3] = { color = Color.__new(1.00, 0.62, 0.38, 0.85), scale = 0.85, speed = 0.9 }, -- 銅色の粒
    [4] = { color = Color.__new(0.82, 0.90, 1.00, 0.90), scale = 1.00, speed = 1.0 }, -- 銀のきらめき
    [5] = { color = Color.__new(1.00, 0.82, 0.35, 1.00), scale = 1.15, speed = 1.1 }, -- 金（＋光の帯）
}
local SIGN_GLOW_SCALE = 0.75     -- 看板の足もとのエフェクトの、もとの大きさ
local SIGN_GLOW2_SCALE = 0.55    -- 看板の板のまわり（段階5の光の帯）
local TROPHY_GLOW_SCALE = 0.28
local TROPHY_GLOW2_SCALE = 0.18

local function now() return os.clock() end

-- ───────────── 小さな道具 ─────────────

local function safe(fn)
    local ok, result = pcall(fn)
    if ok then return result end
    return nil
end

local function normId(id)
    local s = string.lower(tostring(id or ""))
    s = string.gsub(s, "[^%w]", "")
    s = string.gsub(s, "^0+", "")
    return s
end

local STREAMER_NORM = normId(STREAMER_ID)

local function isStreamerId(id)
    local n = normId(id)
    return n ~= "" and n == STREAMER_NORM
end

local function hash8(s)
    local h = 5381
    for i = 1, #s do h = (h * 33 + string.byte(s, i)) % 4294967296 end
    local hex, out = "0123456789abcdef", ""
    for _ = 1, 8 do
        local d = h % 16
        out = string.sub(hex, d + 1, d + 1) .. out
        h = math.floor(h / 16)
    end
    return out
end

local function playerKey(id)
    local n = normId(id)
    if n == "" then n = hash8(tostring(id or "")) end
    if #n > 60 then n = string.sub(n, 1, 60) end
    return n
end

local function utf8Chars(s)
    local t = {}
    for ch in string.gmatch(s, "[\1-\127\194-\244][\128-\191]*") do t[#t + 1] = ch end
    return t
end

local function cutChars(s, n, mark)
    local c = utf8Chars(s)
    if #c <= n then return table.concat(c) end
    if mark then return table.concat(c, "", 1, n - 1) .. "…" end
    return table.concat(c, "", 1, n)
end

local function cleanName(name)
    local s = tostring(name or "")
    s = string.gsub(s, "%c", " ")
    s = string.gsub(s, "|", "｜") -- 記録の区切りに使うので
    s = string.gsub(s, "^%s+", "")
    s = string.gsub(s, "%s+$", "")
    if s == "" then s = "（名前なし）" end
    return cutChars(s, NAME_SAVE_CHARS, false)
end

local function setState(key, value)
    if vci.state.Get(key) ~= value then vci.state.Set(key, value) end
end

local function stateNum(key, default)
    local v = vci.state.Get(key)
    if type(v) == "number" then return v end
    return default
end

local function isKeyNotFound(r)
    return r ~= nil and r.errorType == vci.storage.errorTypes.KeyNotFound
end

local function isTagNotFound(r)
    return r ~= nil and r.errorType == vci.storage.errorTypes.TagNotFound
end

local function osTime()
    local t = safe(function() return os.time() end)
    if type(t) ~= "number" then return 0 end
    return math.floor(t)
end

-- ───────────── 日付（日本時間）─────────────
-- os.date は使えるかわからないので、日数の計算を自分でする（グレゴリオ暦）

local JST = 9 * 3600

local function daysFromCivil(y, m, d)
    if m <= 2 then y = y - 1 end
    local era = math.floor(y / 400)
    local yoe = y - era * 400
    local mp = (m + 9) % 12
    local doy = math.floor((153 * mp + 2) / 5) + d - 1
    local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
    return era * 146097 + doe - 719468
end

local function civilFromDays(z)
    z = z + 719468
    local era = math.floor(z / 146097)
    local doe = z - era * 146097
    local yoe = math.floor((doe - math.floor(doe / 1460) + math.floor(doe / 36524) - math.floor(doe / 146096)) / 365)
    local y = yoe + era * 400
    local doy = doe - (365 * yoe + math.floor(yoe / 4) - math.floor(yoe / 100))
    local mp = math.floor((5 * doy + 2) / 153)
    local d = doy - math.floor((153 * mp + 2) / 5) + 1
    local m = (mp < 10) and (mp + 3) or (mp - 9)
    if m <= 2 then y = y + 1 end
    return y, m, d
end

local function parseDate(s)
    local y, m, d = string.match(s, "^(%d+)%-(%d+)%-(%d+)$")
    return tonumber(y), tonumber(m), tonumber(d)
end

local START_Y, START_M, START_D = parseDate(SEASON_START)
local START_T = daysFromCivil(START_Y, START_M, START_D) * 86400 - JST          -- 始まりの日の 0:00（日本時間）
local END_T = (daysFromCivil(parseDate(SEASON_END)) + 1) * 86400 - JST          -- 終わりの日の次の日の 0:00
local START_LABEL = string.format("%d月%d日から\n応援できます", START_M, START_D)

local function dateText(t)
    local y, m, d = civilFromDays(math.floor((t + JST) / 86400))
    return string.format("%d.%02d.%02d", y, m, d)
end

local function realPhase(t)
    if t < START_T then return "before" end
    if t < END_T then return "in" end
    return "after"
end

local function stageOf(n)
    local s = 0
    for i, v in ipairs(STAGE_AT) do if (n or 0) >= v then s = i end end
    return s
end

-- ───────────── ルームかどうか・ルームの記号 ─────────────

local inRoom = safe(function() return vci.vc.GetSpaceType() == ExportVcSpaceType.Room end) == true
local roomHash = nil
if inRoom then
    local k = safe(function() return vci.vc.room.GetRoomKey() end)
    if k ~= nil and tostring(k) ~= "" then roomHash = hash8(tostring(k)) end
end

local function localPlayer()
    if not inRoom then return nil end
    return safe(function() return vci.vc.room.GetLocalPlayer() end)
end

local function allPlayers()
    if not inRoom then return {} end
    return safe(function() return vci.vc.room.GetAllPlayers() end) or {}
end

-- ───────────── 部品 ─────────────

local myKey = nil
local myIsStreamer = false
do
    local me = localPlayer()
    if me ~= nil then
        local id = safe(function() return me.GetId() end)
        if id ~= nil then
            myKey = playerKey(id)
            myIsStreamer = isStreamerId(id)
        end
    end
end

local gift = vci.assets.GetTransform("Gift")
local trophyGroup = vci.assets.GetTransform("TrophyGroup")
local signGroup = vci.assets.GetTransform("SignGroup")
local hintTrophy = vci.assets.GetTransform("HintTrophyGroup")
local hintSign = vci.assets.GetTransform("HintSignGroup")
local banner = vci.assets.GetTransform("CelBannerGroup")
local trophySets = {
    wood = vci.assets.GetTransform("TrophyWoodSet"),
    bronze = vci.assets.GetTransform("TrophyBronzeSet"),
    silver = vci.assets.GetTransform("TrophySilverSet"),
    gold = vci.assets.GetTransform("TrophyGoldSet"),
}
local shields = {}           -- 盾（つかめる部品。配信者が好きな場所に動かせる）
local shieldLooks = {}       -- 盾の見た目と当たり判定（隠すときは、これを小さくする）
for s = 3, 5 do
    shields[s] = vci.assets.GetTransform("Shield" .. s)
    shieldLooks[s] = vci.assets.GetTransform("Shield" .. s .. "Look")
end
local star = vci.assets.GetTransform("GoldStar")
local starModel = vci.assets.GetTransform("GoldStarModel")
local starPoint = vci.assets.GetTransform("StarEffectPoint")
local switches = {}
if SWITCHES then
    for i, n in ipairs(SWITCH_NAMES) do switches[i] = vci.assets.GetTransform(n) end
end

local function setTexts(base, text)
    vci.assets.SetText(base .. "Front", text)
    vci.assets.SetText(base .. "Back", text)
end

-- ───────────── 看板（Gift）から見た位置・向き ─────────────
-- Lua の資料に「ベクトルを回す計算」がないので、Gift の右・上・奥の向きを使って、x・y・z を自分で計算する

local function dot3(a, b) return a.x * b.x + a.y * b.y + a.z * b.z end

-- Gift から見た向き（右・上・奥の量）→ 世界の向き
local function giftDir(c)
    local r = gift.GetNormalizedRight()
    local u = gift.GetNormalizedUp()
    local f = gift.GetNormalizedForward()
    return Vector3.__new(
        r.x * c[1] + u.x * c[2] + f.x * c[3],
        r.y * c[1] + u.y * c[2] + f.y * c[3],
        r.z * c[1] + u.z * c[2] + f.z * c[3])
end

-- Gift から見た位置 → 世界の位置
local function giftPoint(off)
    local p = gift.GetPosition()
    local d = giftDir(off)
    return Vector3.__new(p.x + d.x, p.y + d.y, p.z + d.z)
end

-- 部品の今の場所を「Gift から見た位置と向き」の文字にする："1|位置x|y|z|奥の向きx|y|z|上の向きx|y|z"
local function encodePose(tr)
    local gp = gift.GetPosition()
    local r, u, f = gift.GetNormalizedRight(), gift.GetNormalizedUp(), gift.GetNormalizedForward()
    local p = tr.GetPosition()
    local d = Vector3.__new(p.x - gp.x, p.y - gp.y, p.z - gp.z)
    local tf, tu = tr.GetNormalizedForward(), tr.GetNormalizedUp()
    return string.format("1|%.3f|%.3f|%.3f|%.3f|%.3f|%.3f|%.3f|%.3f|%.3f",
        dot3(d, r), dot3(d, u), dot3(d, f), dot3(tf, r), dot3(tf, u), dot3(tf, f), dot3(tu, r), dot3(tu, u), dot3(tu, f))
end

local function decodePose(v)
    if type(v) ~= "string" then return nil end
    local n = {}
    for x in string.gmatch(v, "[^|]+") do n[#n + 1] = tonumber(x) end
    if #n ~= 10 or n[1] ~= 1 then return nil end
    return { pos = { n[2], n[3], n[4] }, f = { n[5], n[6], n[7] }, u = { n[8], n[9], n[10] } }
end

-- ───────────── ランプ（テスト版だけ）─────────────

local GRAY, YELLOW, GREEN, RED = "gray", "yellow", "green", "red"
local LAMP_COLORS = {
    gray = Color.__new(0.55, 0.55, 0.55, 1),
    yellow = Color.__new(1.00, 0.85, 0.20, 1),
    green = Color.__new(0.25, 0.85, 0.35, 1),
    red = Color.__new(0.95, 0.25, 0.25, 1),
}
local lampNow = {}

local function setLamp(n, color)
    if not LAMPS then return end
    if lampNow[n] == color then return end
    lampNow[n] = color
    vci.assets.material.SetColor("Lamp" .. n .. "Material", LAMP_COLORS[color]) -- そのパソコンだけ
end

-- ───────────── 今の表示に使う値（全員のパソコンで、vci.state から計算）─────────────
-- スイッチは表示だけを変える（VCI ストレージには書かない）

local function view()
    local v = {}
    local tc = SWITCHES and stateNum("tc", 0) or 0
    local td = SWITCHES and stateNum("td", 0) or 0
    local tf = SWITCHES and stateNum("tf", 0) or 0
    v.realCount = stateNum("count", nil)
    v.override = tc > 0
    v.count = v.override and TEST_COUNTS[tc] or v.realCount
    v.realPhase = vci.state.Get("phase")
    v.phase = (td > 0) and TEST_PHASES[td] or v.realPhase
    v.datesTest = td > 0
    v.form = tf
    v.sign = (tf == 2) or (tf == 0 and inRoom and vci.state.Get("sign") == true)
    if v.override then
        v.reached = stageOf(v.count)
    else
        v.reached = math.max(stageOf(v.count or 0), stateNum("max", 0))
    end
    v.stage = stageOf(v.count or 0) -- 今の人数での段階（エフェクトに使う）
    if v.phase == "before" then v.reached = 0; v.stage = 0 end
    v.cel = v.override and stateNum("tcel", 0) or stateNum("cel", 0)
    v.show = vci.state.Get("show") == true
    local own = vci.state.Get("own")
    v.owned = type(own) == "string" and own ~= ""
    return v
end

-- ───────────── VCI 全体の所有者のパソコンの仕事（update）─────────────

local nextJudge = 0
local nextRequestCheck = 0
local roomLoad = "none"
local roomLoadAt = 0
local roomSave = "none"
local roomSaveAt = 0
local saving = {}
local retryAt = {}
local reading = false
local readAt = 0
local nextRead = 0
local meta = { cel = nil, max = nil, dates = { "-", "-", "-" }, busy = false, at = -1000, next = 0 }
local celSave = { want = nil, busy = false, at = 0 }
local maxSave = { want = nil, busy = false, at = 0 }
local loadedAt = now()
local firstUpdate = true
local prevShow = false
local prevTc = 0

local function startRoomLoad()
    roomLoad = "busy"
    roomLoadAt = now()
    vci.storage.Get(ROOM_PREFIX .. roomHash, function(r, v)
        if r ~= nil and r.isSuccess then roomLoad = "yes"
        elseif isKeyNotFound(r) then roomLoad = "no"
        else roomLoad = "fail"; roomLoadAt = now() end
    end)
end

local function startRoomSave()
    roomSave = "busy"
    roomSaveAt = now()
    vci.storage.Set(ROOM_PREFIX .. roomHash, "1", function(r)
        if r ~= nil and r.isSuccess then
            roomSave = "ok"
            roomLoad = "yes"
        else
            roomSave = "fail"
            roomSaveAt = now()
        end
    end)
end

-- 記録の値："2|はじめて名乗った時刻|名前"
local function parseFan(v)
    local t, name = string.match(tostring(v or ""), "^2|(%d+)|(.*)$")
    if t == nil then return 0, tostring(v or "") end
    return tonumber(t), name
end

-- 名乗りを保存する。前に名乗っていたら、はじめての時刻はそのまま（応援番号が変わらないように）
local function startFanSave(pk, name)
    saving[pk] = now()
    vci.storage.Get(FAN_PREFIX .. pk, function(r0, v0)
        local first = osTime()
        if r0 ~= nil and r0.isSuccess then
            local t0 = parseFan(v0)
            if t0 > 0 then first = t0 end
        elseif not isKeyNotFound(r0) then
            saving[pk] = nil
            vci.state.Set("a" .. pk, "ng")
            retryAt[pk] = now() + RETRY_INTERVAL
            return
        end
        vci.storage.SetWithTag(FAN_PREFIX .. pk, "2|" .. tostring(first) .. "|" .. name, FAN_TAG, function(r)
            saving[pk] = nil
            if r ~= nil and r.isSuccess then
                if vci.state.Get("q" .. pk) == name then vci.state.Set("q" .. pk, "") end
                vci.state.Set("a" .. pk, "ok")
                nextRead = 0
            else
                vci.state.Set("a" .. pk, "ng")
                retryAt[pk] = now() + RETRY_INTERVAL
            end
        end)
    end)
end

local function datesText(d) return table.concat(d, "|") end

-- 届いた段階を保存する（盾をもらった日もいっしょに）
local function wantMaxSave(stage, dates)
    maxSave.want = tostring(stage) .. "|" .. datesText(dates)
end

-- 記録を読み、人数・名前・応援番号・盾の日を出す
local function startRead()
    reading = true
    readAt = now()
    setState("read", "busy")
    vci.storage.GetValuesFromTag(FAN_TAG, function(r, list)
        reading = false
        if r ~= nil and (r.isSuccess or isTagNotFound(r)) then
            local fans, hasStreamer = {}, false
            if r.isSuccess and list ~= nil then
                for _, kv in ipairs(list) do
                    local key = tostring(kv.key or "")
                    local pk = string.sub(key, #FAN_PREFIX + 1)
                    local streamer = isStreamerId(pk)
                    if streamer then hasStreamer = true end
                    if COUNT_STREAMER or not streamer then
                        local t, name = parseFan(kv.value)
                        fans[#fans + 1] = { pk = pk, t = t, name = name }
                    end
                end
            end
            -- はじめて名乗った順（同じ時刻なら key の順）
            table.sort(fans, function(a, b)
                if a.t ~= b.t then return a.t < b.t end
                return a.pk < b.pk
            end)
            local count = #fans
            local own = vci.state.Get("own")
            local myNo = 0
            for i, f in ipairs(fans) do if f.pk == own then myNo = i end end
            -- 看板の名前は新しい順。NEW は名乗ってから3時間
            local names, flags, nowT = {}, {}, osTime()
            for i = count, math.max(1, count - SHOW_NAMES + 1), -1 do
                names[#names + 1] = cutChars(cleanName(fans[i].name), NAME_SHOW_CHARS, true)
                flags[#flags + 1] = (nowT - fans[i].t <= NEW_SECONDS) and "1" or "0"
            end
            setState("names", table.concat(names, "\n"))
            setState("newFlags", table.concat(flags))
            setState("count", count)
            setState("myNo", myNo)
            setState("hasStreamer", hasStreamer)
            setState("read", "ok")
            -- 届いた段階が上がっていたら、保存する（盾の日は、その人数めの人が名乗った日）
            if meta.max ~= nil then
                local s = stageOf(count)
                if s > meta.max then
                    for k = 3, 5 do
                        if s >= k and meta.dates[k - 2] == "-" then meta.dates[k - 2] = dateText(fans[STAGE_AT[k]].t) end
                    end
                    meta.max = s
                    setState("max", s)
                    setState("dates", datesText(meta.dates))
                    wantMaxSave(s, meta.dates)
                end
            end
            local sign = vci.state.Get("sign") == true
            nextRead = now() + (sign and READ_SIGN or READ_TROPHY)
        else
            setState("read", "fail")
            nextRead = now() + RETRY_INTERVAL
        end
    end)
end

-- 祝った段階・届いた段階を読む
local function startMeta()
    meta.busy = true
    meta.at = now()
    local left = 2
    local function done()
        left = left - 1
        if left == 0 then meta.busy = false; meta.next = now() + META_INTERVAL end
    end
    vci.storage.Get(CEL_KEY, function(r, v)
        if r ~= nil and r.isSuccess then
            local c = tonumber(v) or 0
            if meta.cel == nil or c > meta.cel then meta.cel = c end
        elseif isKeyNotFound(r) then
            if meta.cel == nil then meta.cel = 0 end
        end
        if meta.cel ~= nil then setState("cel", meta.cel) end
        done()
    end)
    vci.storage.Get(MAX_KEY, function(r, v)
        if r ~= nil and r.isSuccess then
            local s, d3, d4, d5 = string.match(tostring(v or ""), "^(%d+)|([^|]*)|([^|]*)|([^|]*)$")
            s = tonumber(s) or 0
            if meta.max == nil or s > meta.max then
                meta.max = s
                meta.dates = { d3 or "-", d4 or "-", d5 or "-" }
            end
        elseif isKeyNotFound(r) then
            if meta.max == nil then meta.max = 0 end
        end
        if meta.max ~= nil then
            setState("max", meta.max)
            setState("dates", datesText(meta.dates))
            nextRead = 0 -- 読めたら、人数とくらべる
        end
        done()
    end)
end

local function updateSaves(t)
    for _, job in ipairs({ { celSave, CEL_KEY }, { maxSave, MAX_KEY } }) do
        local s, key = job[1], job[2]
        if s.busy and t - s.at > WAIT_LIMIT then s.busy = false end
        if s.want ~= nil and not s.busy and t >= s.at then
            local value = s.want
            s.busy = true
            s.at = t
            vci.storage.Set(key, value, function(r)
                s.busy = false
                if r ~= nil and r.isSuccess then
                    if s.want == value then s.want = nil end
                else
                    s.at = now() + RETRY_INTERVAL
                end
            end)
        end
    end
end

-- 盾の置き場所（vci.state の sp3〜sp5）を、ルームごとに VCI ストレージに保存する。
-- アイテムの更新・出し直しで vci.state が消えていたら、ストレージから戻す
local poseStore = { [3] = {}, [4] = {}, [5] = {} }

local function updatePoseStore(t)
    if roomHash == nil then return end
    for s = 3, 5 do
        local ps = poseStore[s]
        local key = POSE_PREFIX .. roomHash .. s
        if ps.busy and t - ps.at > WAIT_LIMIT then ps.busy = false end
        if not ps.busy and ps.loaded ~= true and t >= (ps.retryAt or 0) then
            ps.busy, ps.at = true, t
            vci.storage.Get(key, function(r, v)
                ps.busy = false
                if r ~= nil and (r.isSuccess or isKeyNotFound(r)) then
                    local saved = (r.isSuccess and tostring(v or "0")) or "0"
                    ps.loaded, ps.saved = true, saved
                    if vci.state.Get("sp" .. s) == nil then
                        setState("sp" .. s, saved == "0" and "" or saved) -- 消えていたので、保存したものに戻す
                    end
                else
                    ps.retryAt = now() + RETRY_INTERVAL
                end
            end)
        elseif ps.loaded == true and not ps.busy and t >= (ps.retryAt or 0) then
            local cur = vci.state.Get("sp" .. s)
            if type(cur) == "string" then
                local value = (cur == "") and "0" or cur
                if value ~= ps.saved then
                    ps.busy, ps.at = true, t
                    vci.storage.Set(key, value, function(r)
                        ps.busy = false
                        if r ~= nil and r.isSuccess then ps.saved = value else ps.retryAt = now() + RETRY_INTERVAL end
                    end)
                end
            end
        end
    end
end

local function judgeRoom()
    local streamerHere, streamerOwner = false, false
    for _, p in pairs(allPlayers()) do
        local id = safe(function() return p.GetId() end)
        if isStreamerId(id) then
            streamerHere = true
            if safe(function() return p.IsRoomOwner() end) == true then streamerOwner = true end
        end
    end

    if roomHash ~= nil then
        if streamerOwner and roomLoad ~= "yes" and roomSave ~= "busy" and roomSave ~= "ok"
            and (roomSave ~= "fail" or now() - roomSaveAt >= RETRY_INTERVAL) then
            startRoomSave()
        end
        if roomLoad == "none" or (roomLoad == "fail" and now() - roomLoadAt >= 30) then
            startRoomLoad()
        end
    end

    setState("here", streamerHere)
    setState("remember", roomLoad)
    setState("sign", streamerHere or roomLoad == "yes")
    setState("phase", realPhase(osTime()))
    -- 配信者がルームを出たら、演出は OFF にもどす（また入ったときは「おとなしい姿」から）
    if not streamerHere and vci.state.Get("show") == true then vci.state.Set("show", false) end
end

-- 達成演出を出すかを決める（配信者のルームの看板・シーズンの中・演出 ON のときだけ）
local function judgeCelebration()
    local v = view()
    local tc = SWITCHES and stateNum("tc", 0) or 0
    if tc ~= prevTc then
        if prevTc == 0 then setState("tcel", 0) end -- テスト表示を始めたら、テストで祝った段階は0から
        prevTc = tc
    end
    if v.override and v.reached < v.cel then setState("tcel", v.reached) end -- スイッチで下げたら、また祝えるように

    local showOn = v.show
    local justOn = showOn and not prevShow
    prevShow = showOn
    if not (v.sign and v.phase == "in" and showOn) then return end
    if not v.override and meta.cel == nil then return end -- 祝った段階をまだ読めていない
    if v.count == nil then return end
    local celebrated = v.override and stateNum("tcel", 0) or meta.cel
    if v.reached <= celebrated then return end

    vci.state.Set("celFrom", celebrated)
    vci.state.Set("celTo", v.reached)
    vci.state.Set("celAway", justOn) -- ON にしたときに、もう上がっていた ＝ 留守のあいだ
    for s = 3, 5 do
        if not v.override and s > celebrated and s <= v.reached then setState("sp" .. s, "") end -- 降りてくる盾は、看板の下から
    end
    vci.state.Set("celId", stateNum("celId", 0) + 1)
    if v.override then
        setState("tcel", v.reached)
    else
        meta.cel = v.reached
        setState("cel", v.reached)
        celSave.want = tostring(v.reached)
    end
end

-- ───────────── トロフィーの持ち主（Day10Gift と同じ）─────────────

local function ownTag() return OWN_PREFIX .. roomHash end
local function ownKey(pk) return OWN_PREFIX .. roomHash .. pk end

local function ownValue(name)
    local p = gift.GetPosition()
    return string.format("1|%.2f|%.2f|%d|%s", p.x, p.z, osTime(), tostring(name or ""))
end

local function parseOwn(v)
    local ver, x, z, t, name = string.match(tostring(v or ""), "^(%d+)|([%-%d%.]+)|([%-%d%.]+)|(%d+)|(.*)$")
    if ver == nil then return nil end
    return { x = tonumber(x), z = tonumber(z), time = tonumber(t), name = name }
end

local activeIds = {}
local listening = false
local look = nil
local lookTries = 0
local claimJob = nil
local beat = { busy = false, at = -1000, x = nil, z = nil, key = nil }

vci.message.On(ASK_MESSAGE, function(sender, name, message)
    if not vci.assets.IsMine then return end
    local own = vci.state.Get("own")
    if type(own) == "string" and own ~= "" then vci.message.Emit(HERE_MESSAGE, own) end
end)

vci.message.On(HERE_MESSAGE, function(sender, name, message)
    if listening and type(message) == "string" and message ~= "" then activeIds[message] = true end
end)

local function askActive(t)
    activeIds = {}
    listening = true
    vci.message.Emit(ASK_MESSAGE, "ask")
    return t + ASK_WAIT
end

local function allowText(list)
    if #list == 0 then return "" end
    return "," .. table.concat(list, ",") .. ","
end

local function isAllowed(pk)
    if pk == myKey then return true end
    local a = vci.state.Get("allow")
    return type(a) == "string" and string.find(a, "," .. pk .. ",", 1, true) ~= nil
end

local function finishLook(t)
    local p = gift.GetPosition()
    local nowT = osTime()
    local prefix = ownTag()
    local best, bestDist = nil, RESTORE_DISTANCE
    local allow = {}
    for _, kv in ipairs(look.list or {}) do
        local key = tostring(kv.key or "")
        if string.sub(key, 1, #prefix) == prefix then
            local pk = string.sub(key, #prefix + 1)
            local rec = parseOwn(kv.value)
            if pk ~= "" and rec ~= nil and not activeIds[pk] and nowT - rec.time <= RESTORE_RECENT then
                local dx, dz = rec.x - p.x, rec.z - p.z
                local d = math.sqrt(dx * dx + dz * dz)
                if d <= bestDist then best, bestDist = { pk = pk, name = rec.name }, d end
                allow[#allow + 1] = pk
            end
        end
    end
    if best == nil and #allow > 0 and t - loadedAt < MATCH_UNTIL then
        look.retryAt = t + MATCH_RETRY
        return
    end
    look = nil
    listening = false
    if best ~= nil then
        setState("ownName", best.name)
        setState("own", best.pk)
        setState("restored", true)
        nextRead = 0
    else
        setState("allow", allowText(allow))
    end
    setState("looked", true)
end

local function updateLook(t)
    if vci.state.Get("looked") == true then return end
    if roomHash == nil then setState("looked", true); return end
    if look == nil then
        if t - loadedAt < LOOK_DELAY then return end
        lookTries = lookTries + 1
        look = { done = false, startAt = t }
        look.askUntil = askActive(t)
        vci.storage.GetValuesFromTag(ownTag(), function(r, list)
            if look == nil then return end
            if r ~= nil and r.isSuccess then look.list = list or {}
            elseif isTagNotFound(r) then look.list = {}
            else look.err = true end
            look.done = true
        end)
        return
    end
    if not look.done then
        if t - look.startAt > WAIT_LIMIT then look = nil end
        return
    end
    if t < look.askUntil then return end
    if look.retryAt ~= nil and t < look.retryAt then return end
    if look.err then
        look = nil
        listening = false
        if lookTries >= 3 then setState("looked", true) end
        return
    end
    finishLook(t)
end

local function updateBeat(t)
    local own = vci.state.Get("own")
    if roomHash == nil or type(own) ~= "string" or own == "" then return end
    if beat.busy and t - beat.at > WAIT_LIMIT then beat.busy = false end
    if beat.busy then return end
    local p = gift.GetPosition()
    local moved = beat.x == nil or beat.key ~= own or math.abs(p.x - beat.x) + math.abs(p.z - beat.z) > 0.05
    if not ((moved and t - beat.at >= 3) or t - beat.at >= HEARTBEAT) then return end
    beat.busy, beat.at, beat.x, beat.z, beat.key = true, t, p.x, p.z, own
    vci.storage.SetWithTag(ownKey(own), ownValue(vci.state.Get("ownName")), ownTag(), function(r)
        beat.busy = false
        if r == nil or not r.isSuccess then beat.at = t - HEARTBEAT + RETRY_INTERVAL end
    end)
end

local function proceedFan(pk, id, name)
    if isStreamerId(id) and not COUNT_STREAMER then
        vci.state.Set("q" .. pk, "")
        vci.state.Set("a" .. pk, "skip")
    elseif saving[pk] == nil and now() >= (retryAt[pk] or 0) then
        startFanSave(pk, name)
    end
end

local function deny(pk, why)
    vci.state.Set("q" .. pk, "")
    vci.state.Set("a" .. pk, why)
end

local function handleRequests(t)
    if vci.state.Get("looked") ~= true then return end

    -- シーズンの中でなければ、名乗れない（表示のテストで「中」にしていても、本当の日付が外なら名乗れない）
    local v = view()
    local open = v.phase == "in" and v.realPhase == "in"

    if claimJob ~= nil and t >= claimJob.untilT then
        local job = claimJob
        claimJob = nil
        listening = false
        local own = vci.state.Get("own")
        if type(own) == "string" and own ~= "" then
            if own ~= job.pk then deny(job.pk, "deny") end
        elseif activeIds[job.pk] then
            deny(job.pk, "dup")
        elseif not open then
            deny(job.pk, "closed")
        else
            vci.state.Set("ownName", job.name)
            vci.state.Set("own", job.pk)
            beat.at = -1000
        end
    end

    for _, p in pairs(allPlayers()) do
        local id = safe(function() return p.GetId() end)
        if id ~= nil then
            local pk = playerKey(id)
            local name = vci.state.Get("q" .. pk)
            if type(name) == "string" and name ~= "" then
                local own = vci.state.Get("own")
                if not open then
                    deny(pk, "closed")
                elseif type(own) ~= "string" or own == "" then
                    if claimJob == nil then
                        if not isAllowed(pk) then
                            deny(pk, "deny")
                        else
                            claimJob = { pk = pk, name = name, untilT = askActive(t) }
                        end
                    end
                elseif own ~= pk then
                    deny(pk, "deny")
                else
                    if vci.state.Get("ownName") ~= name then vci.state.Set("ownName", name); beat.at = -1000 end
                    proceedFan(pk, id, name)
                end
            end
        end
    end
end

function update()
    if not inRoom then return end
    local t = now()

    -- 読みこんですぐにこのパソコンが持ち主になった（だれもいないルームに入った・出したばかり）なら、
    -- 演出は OFF から（全員が出ても vci.state は残るため）
    if firstUpdate then
        firstUpdate = false
        if t - loadedAt < 10 and vci.state.Get("show") == true then vci.state.Set("show", false) end
        prevShow = false
    end

    for pk, at in pairs(saving) do
        if t - at > WAIT_LIMIT then saving[pk] = nil end
    end
    if reading and t - readAt > WAIT_LIMIT then reading = false end
    if meta.busy and t - meta.at > WAIT_LIMIT then meta.busy = false end
    if roomLoad == "busy" and t - roomLoadAt > WAIT_LIMIT then roomLoad = "fail" end
    if roomSave == "busy" and t - roomSaveAt > WAIT_LIMIT then roomSave = "fail" end

    if t >= nextJudge then
        nextJudge = t + JUDGE_INTERVAL
        judgeRoom()
        if myKey ~= nil then setState("vo", myKey) end
    end

    updateLook(t)

    if t >= nextRequestCheck then
        nextRequestCheck = t + 0.5
        handleRequests(t)
        updateBeat(t)
        judgeCelebration()
        updateSaves(t)
        updatePoseStore(t)
    end

    if not meta.busy and t >= meta.next then startMeta() end
    if not reading and t >= nextRead then startRead() end
end

-- ───────────── USE（USE した人のパソコン）─────────────

local localStatus = "none"   -- none / sent / notroom / closed / showOn / showOff
local hintUntil = 0
local grabbing = false
local lastUse = -100
local starGrabbed = false
local starReleasedAt = -100
local switchGrabbed = {}
local shieldGrabbed = {}
local shieldReleasedAt = {}
local shieldBackOnRelease = {} -- 持ったまま USE した → 離したら看板の下にもどす
local switchReleasedAt = {}
local lastSwitchUse = -100

local function claim(me)
    local id = safe(function() return me.GetId() end)
    if id == nil then localStatus = "notroom"; return end
    myKey = playerKey(id)
    local name = cleanName(safe(function() return me.GetName() end))
    vci.state.Set("a" .. myKey, "wait")
    vci.state.Set("q" .. myKey, name)
    localStatus = "sent"
end

local function useGift()
    local t = now()
    if t - lastUse < 1.5 then return end
    lastUse = t
    hintUntil = t + 8

    local me = localPlayer()
    if me == nil then localStatus = "notroom"; return end
    local v = view()

    -- 配信者が看板を USE → 演出 ON / OFF
    if v.sign and myIsStreamer then
        local on = not v.show
        vci.state.Set("show", on)
        localStatus = on and "showOn" or "showOff"
        -- ソロ確認版では、配信者も名乗れる（まだだれのものでもないとき）
        if COUNT_STREAMER and on and not v.owned and v.phase == "in" then claim(me); localStatus = "showOn" end
        return
    end

    if v.phase ~= "in" then localStatus = "closed"; return end
    claim(me)
end

local function useSwitch(i)
    local t = now()
    if t - lastSwitchUse < 0.5 then return end
    lastSwitchUse = t
    if i == 1 then
        vci.state.Set("tc", (stateNum("tc", 0) + 1) % (#TEST_COUNTS + 1))
    elseif i == 2 then
        vci.state.Set("td", (stateNum("td", 0) + 1) % (#TEST_PHASES + 1))
    else
        vci.state.Set("tf", (stateNum("tf", 0) + 1) % 3)
    end
end

local function shieldNumber(subItemName)
    for s = 3, 5 do
        if subItemName == "Shield" .. s then return s end
    end
    return nil
end

function onUse(subItemName)
    if subItemName == "Gift" then useGift(); return end
    local s = shieldNumber(subItemName)
    if s ~= nil then shieldBackOnRelease[s] = true; return end
    for i, n in ipairs(SWITCH_NAMES) do
        if subItemName == n then useSwitch(i); return end
    end
end

function onGrab(subItemName)
    if subItemName == "Gift" then grabbing = true; return end
    if subItemName == "GoldStar" then
        -- 金の星をつかめる（手につけられる）のは配信者だけ
        if not myIsStreamer then
            safe(function() star.ForceUngrab() end)
            return
        end
        starGrabbed = true
        return
    end
    local s = shieldNumber(subItemName)
    if s ~= nil then
        -- 盾を動かせるのは配信者だけ（ほかの人が持つと、すぐ手から離れる）
        if not myIsStreamer then
            safe(function() shields[s].ForceUngrab() end)
            return
        end
        shieldGrabbed[s] = true
        shieldBackOnRelease[s] = false
        return
    end
    for i, n in ipairs(SWITCH_NAMES) do
        if subItemName == n then switchGrabbed[i] = true end
    end
end

function onUngrab(subItemName)
    if subItemName == "Gift" then
        grabbing = false
        hintUntil = math.max(hintUntil, now() + 3)
        return
    end
    if subItemName == "GoldStar" then starGrabbed = false; starReleasedAt = now(); return end
    local s = shieldNumber(subItemName)
    if s ~= nil then
        if not shieldGrabbed[s] then return end
        shieldGrabbed[s] = false
        shieldReleasedAt[s] = now()
        -- 離したところに置く（vci.state に「置いた」と書く）。持ったまま USE していたら、看板の下にもどす
        vci.state.Set("sp" .. s, shieldBackOnRelease[s] and "" or encodePose(shields[s]))
        shieldBackOnRelease[s] = false
        return
    end
    for i, n in ipairs(SWITCH_NAMES) do
        if subItemName == n then switchGrabbed[i] = false; switchReleasedAt[i] = now() end
    end
end

-- ───────────── エフェクト（全員のパソコンで、自分の画面だけに出す）─────────────

local fx = {}

local function fxGet(name)
    local f = fx[name]
    if f == nil then
        f = { em = vci.assets.GetEffekseerEmitter(name), tr = vci.assets.GetTransform(name), on = false, key = nil, stopAt = nil }
        fx[name] = f
    end
    return f
end

-- want：出すか。look：{ color, scale, speed, key（あれば、これが変わったときだけ色などを入れ直す）}
local function fxSet(name, want, look)
    local f = fxGet(name)
    if f.em == nil then return end
    if want then
        local key = look.key or (tostring(look.scale) .. "|" .. tostring(look.speed) .. "|" .. tostring(look.color))
        if not f.on then
            f.tr.SetLocalScale(Vector3.__new(look.scale, look.scale, look.scale))
            f.em.Stop()
            f.em.SetLoop(true)
            f.em.Play()
            f.em.SetAllColor(look.color)
            f.em.SetSpeed(look.speed)
            f.on, f.key, f.stopAt = true, key, nil
        elseif f.key ~= key then
            f.tr.SetLocalScale(Vector3.__new(look.scale, look.scale, look.scale))
            f.em.SetAllColor(look.color)
            f.em.SetSpeed(look.speed)
            f.key = key
        end
    elseif f.on then
        f.em.StopRoot() -- 新しく出すのをやめる。今出ているものは、5秒後に消す
        f.on, f.key, f.stopAt = false, nil, now() + 5
    end
    if not f.on and f.stopAt ~= nil and now() >= f.stopAt then
        f.em.Stop()
        f.stopAt = nil
    end
end

local function glowLook(stage, base)
    local g = GLOW[stage]
    return { color = g.color, scale = base * g.scale, speed = g.speed }
end

-- ───────────── 見た目（全員のパソコン）─────────────

local shown = {}             -- いま出している文字・姿（変わったときだけ書きかえる）
local seenCelId = nil        -- 見た達成演出の番号（読みこんだときのものは、出さない）
local cel = nil              -- いま出している達成演出 { start, from, to, away }
local shieldState = {}       -- [段階] = "hide" / "show" / "drop"
local lastStarPos = nil
local lastStarT = nil
local starSpeed = 0
local sparkle = { on = false, lastFast = -100, since = 0, restUntil = 0, ever = false, nextColor = 0 }
local nextPlace = 0

local function once(key, value, fn)
    if shown[key] == value then return end
    shown[key] = value
    fn()
end

local function myAnswer()
    if myKey == nil then return nil end
    return vci.state.Get("a" .. myKey)
end

local function ownerText()
    local own = vci.state.Get("own")
    if type(own) ~= "string" or own == "" then return nil end
    if own == myKey then return "あなたのトロフィーです" end
    return tostring(vci.state.Get("ownName") or "") .. "さんの\nトロフィーです"
end

local function hintText(v)
    local t = now()
    if not grabbing and t > hintUntil then return "" end
    if not inRoom or localStatus == "notroom" then return "ルームでだけ\n名乗れます" end
    if localStatus == "showOn" then return "演出をはじめました\nもう一度 USE でおわります" end
    if localStatus == "showOff" then return "演出をおわりました" end
    if v.sign and myIsStreamer then return "USE すると\n演出がはじまります" end
    if v.phase == "before" then return START_LABEL end
    if v.phase == "after" then return SEASON_NAME .. " のシーズンは\nおわりました" end
    if vci.state.Get("looked") ~= true then return "じゅんび中…" end
    local a = myAnswer()
    if a == "wait" then return "名乗っています…" end
    if a == "ng" then return "うまくいかないので\nもう一度ためしています…" end
    if a == "dup" then return "このルームには、もう\nあなたのトロフィーがあります" end
    if a == "closed" then return "いまは名乗れません\n（シーズンの外）" end
    if a == "skip" then return "あなたのトロフィーです\n配信者さんは人数に入れません" end
    if a == "ok" and localStatus == "sent" then return "あなたのトロフィーになりました\n応援ありがとう！" end
    local o = ownerText()
    if o ~= nil then
        if a == "ok" then return o .. "\n応援ありがとう！" end
        return o
    end
    local vo = vci.state.Get("vo")
    local allow = vci.state.Get("allow")
    if myKey ~= nil and (vo == myKey or (type(allow) == "string" and string.find(allow, "," .. myKey .. ",", 1, true))) then
        return "USE すると、あなたのトロフィーになり\n看板に名前がのります"
    end
    return "このトロフィーは、出した人が\nUSE すると名乗れます"
end

-- 表示に使う名前（テスト表示のときはダミー）
local function boardNames(v)
    if v.override then
        local names, flags = {}, {}
        for i = v.count, math.max(1, v.count - SHOW_NAMES + 1), -1 do
            names[#names + 1] = string.format("テスト%02d", i)
            flags[#flags + 1] = (#names <= 2) and "1" or "0"
        end
        return names, table.concat(flags)
    end
    local names = {}
    for line in string.gmatch(tostring(vci.state.Get("names") or ""), "[^\n]+") do names[#names + 1] = line end
    return names, tostring(vci.state.Get("newFlags") or "")
end

local function updateBoard(v)
    local count = v.count
    local names, flags = boardNames(v)
    local key = table.concat({ tostring(count), tostring(v.phase), tostring(v.reached), tostring(v.stage),
        tostring(v.show), table.concat(names, ","), flags, tostring(myIsStreamer) }, "|")
    if key == shown.board then return end
    shown.board = key

    local title, countText, nextText, more, wait, hint = SEASON_NAME .. "  応援してくれているみなさん", "", "", "", "", ""
    local left, right, newL, newR = {}, {}, {}, {}
    if count == nil then
        wait = "よみこみ中…"
    elseif v.phase == "before" or count == 0 then
        wait = PROMO
        if v.phase == "before" then title = SEASON_NAME .. "  " .. string.gsub(START_LABEL, "\n", "") end
    else
        if v.phase == "after" then
            title = SEASON_NAME .. "  応援ありがとうございました"
            countText = "最終 " .. tostring(count) .. " 人"
        else
            countText = tostring(count) .. " 人"
            local s = stageOf(count)
            if s < #STAGE_AT then
                nextText = NEXT_LABEL[s + 1] .. "まで あと " .. tostring(STAGE_AT[s + 1] - count) .. " 人"
            end
        end
        for i, n in ipairs(names) do
            local isNew = v.phase == "in" and string.sub(flags, i, i) == "1"
            if i <= 5 then
                left[#left + 1] = n; newL[#newL + 1] = isNew and "NEW" or ""
            else
                right[#right + 1] = n; newR[#newR + 1] = isNew and "NEW" or ""
            end
        end
        if count > #names then more = "ほか " .. tostring(count - #names) .. " 人" end
    end
    if v.phase == "in" then
        hint = v.show and "演出中（配信者が USE でおわります）" or "配信者が USE すると演出がはじまります"
    end
    setTexts("SignTitle", title)
    setTexts("SignCount", countText)
    setTexts("SignNext", nextText)
    setTexts("SignNamesLeft", table.concat(left, "\n"))
    setTexts("SignNamesRight", table.concat(right, "\n"))
    setTexts("SignNewLeft", table.concat(newL, "\n"))
    setTexts("SignNewRight", table.concat(newR, "\n"))
    setTexts("SignMore", more)
    setTexts("SignWait", wait)
    setTexts("SignShowHint", hint)
end

-- 盾の刻印（盾ごとに、もらった日）
local function updateEngraving(v)
    local dates = {}
    if v.override then
        local today = dateText(osTime())
        dates = { today, today, today }
    else
        for d in string.gmatch(tostring(vci.state.Get("dates") or "-|-|-"), "[^|]+") do dates[#dates + 1] = d end
    end
    for s = 3, 5 do
        local d = dates[s - 2] or "-"
        if d == "-" then d = "" end
        once("eng" .. s, d, function()
            vci.assets.SetText("Shield" .. s .. "Line1", SEASON_NAME)
            vci.assets.SetText("Shield" .. s .. "Line2", tostring(STAGE_AT[s]) .. "人達成")
            vci.assets.SetText("Shield" .. s .. "Line3", d)
        end)
    end
end

local function startCelebration(v)
    local from, to = stateNum("celFrom", 0), stateNum("celTo", 0)
    cel = { start = now(), from = from, to = to, away = vci.state.Get("celAway") == true, drops = {} }
    for s = 3, 5 do
        if s > from and s <= to then cel.drops[#cel.drops + 1] = s end
    end
    local n = tostring(STAGE_AT[to] or 0)
    local text = cel.away and ("留守のあいだに\n" .. n .. "人になりました！") or (n .. "人達成！")
    setTexts("CelBanner", text)
    -- 紙吹雪（1回）とファンファーレ（この時だけ）
    local f = fxGet("CelebrateFx")
    if f.em ~= nil then
        f.em.Stop()
        f.em.SetLoop(false)
        f.em.Play()
    end
    local speaker = vci.assets.GetTransform("FanfareSpeaker")
    local sources = speaker and speaker.GetAudioSources() or nil
    if sources ~= nil and sources[1] ~= nil then sources[1].Play(FANFARE_VOLUME, false) end
end

local function updateCelebration(v)
    local id = stateNum("celId", 0)
    if seenCelId == nil then
        seenCelId = id -- 読みこむ前の達成演出は出さない（あとから来た人に、もう一度鳴らさない）
    elseif id > seenCelId then
        seenCelId = id
        if v.sign and v.phase == "in" then startCelebration(v) end
    end
    local active = cel ~= nil and now() - cel.start < CEL_LEN and v.sign
    once("banner", active, function() banner.SetLocalScale(active and SHOW or HIDE) end)
end

local function trophyKind(reached)
    if reached >= 5 then return "gold" end
    if reached == 4 then return "silver" end
    if reached == 3 then return "bronze" end
    return "wood"
end

local function updateTrophy(v)
    local kind = trophyKind(v.reached)
    once("kind", kind, function()
        for k, tr in pairs(trophySets) do tr.SetLocalScale(k == kind and SHOW or HIDE) end
    end)
    local no = stateNum("myNo", 0)
    if v.override then no = math.max(1, v.count) end
    local noText = (v.owned or v.override) and no > 0 and string.format("No.%03d", no) or nil
    local label
    if v.phase == "before" then
        label = START_LABEL
    elseif v.phase == "after" then
        label = SEASON_NAME .. "\n" .. (noText and ("応援者 " .. noText) or "シーズンおわり")
    else
        label = noText and ("応援者\n" .. noText) or (v.owned and "応援者\nNo.---" or "USE で\n応援できます")
    end
    once("label", label, function() setTexts("TrophyLabel", label) end)
end

-- 置いた場所（看板から見た位置と向き）に置く
local function placePose(tr, pose)
    local target = giftPoint(pose.pos)
    local wf = giftDir(pose.f)
    local p = tr.GetPosition()
    local dx, dy, dz = p.x - target.x, p.y - target.y, p.z - target.z
    if dx * dx + dy * dy + dz * dz > 0.00003 or dot3(wf, tr.GetNormalizedForward()) < 0.9995 then
        tr.SetPosition(target)
        tr.SetRotation(Quaternion.LookRotation(wf, giftDir(pose.u)))
    end
end

local function placeNear(tr, off)
    local target = giftPoint(off)
    local p = tr.GetPosition()
    local dx, dy, dz = p.x - target.x, p.y - target.y, p.z - target.z
    if dx * dx + dy * dy + dz * dz > 0.00003 then
        tr.SetPosition(target)
        tr.SetRotation(gift.GetRotation())
    end
end

-- 盾：見せる・隠す（全員）。降ろす・看板の下にもどす（その盾の持ち主のパソコンだけ）
-- 配信者が動かして離した盾（vci.state の sp3〜sp5 が true）は、その場所に置いたままにする
local function updateShields(v)
    local t = now()
    local celActive = cel ~= nil and t - cel.start < DROP_START + DROP_EACH * 3 + CEL_LEN
    for s = 3, 5 do
        local want = "hide"
        local y = SHIELD_Y
        if v.sign then
            if v.phase == "after" then
                if s <= v.reached then want = "show" end
            elseif v.phase == "in" then
                if s <= v.cel and s <= v.reached then want = "show" end
                if celActive then
                    for k, ds in ipairs(cel.drops) do
                        if ds == s then
                            local st = cel.start + DROP_START + (k - 1) * DROP_EACH
                            if t < st then
                                want = "hide"
                            elseif t < st + DROP_EACH then
                                local p = (t - st) / DROP_EACH
                                local e = 1 - (1 - p) * (1 - p) -- はじめは速く、着くときはゆっくり
                                y = SHIELD_Y + DROP_HEIGHT * (1 - e)
                                want = "drop"
                            end
                        end
                    end
                end
            end
        end
        local visible = want ~= "hide"
        if visible ~= shieldState[s] then
            shieldState[s] = visible
            shieldLooks[s].SetLocalScale(visible and SHOW or HIDE)
        end
        local mine = safe(function() return shields[s].IsMine end) == true
        if mine and not shieldGrabbed[s] then
            if want == "drop" then
                shields[s].SetPosition(giftPoint({ SHIELD_X[s], y, SHIELD_Z }))
                shields[s].SetRotation(gift.GetRotation())
            elseif t - (shieldReleasedAt[s] or -100) > 0.5 and t >= nextPlace then
                local pose = decodePose(vci.state.Get("sp" .. s))
                if pose ~= nil then
                    placePose(shields[s], pose)   -- 配信者が置いた場所（看板から見た位置と向き）
                else
                    placeNear(shields[s], { SHIELD_X[s], SHIELD_Y, SHIELD_Z }) -- 看板の下
                end
            end
        end
    end
end

-- 金の星：出すか・いつもの場所へもどす・振ったらキラキラ
local function updateStar(v)
    local t = now()
    -- 金の星は、配信者のルームの看板の横に出す（段階5から。シーズンのあとも記念に残す）
    local want = v.sign and v.phase ~= "before" and v.reached >= 5
    once("star", want, function() starModel.SetLocalScale(want and SHOW or HIDE) end)

    local attached = safe(function() return star.IsAttached end) == true
    local mine = safe(function() return star.IsMine end) == true
    if mine then
        if not want and attached then safe(function() star.DetachFromAvatar() end); attached = false end
        if not starGrabbed and not attached and t - starReleasedAt > 1.5 and t >= nextPlace then
            placeNear(star, STAR_HOME)
        end
    end

    -- 速さ（この画面で見えている動きから計算する）
    local p = starPoint.GetPosition()
    if lastStarPos ~= nil and lastStarT ~= nil and t > lastStarT then
        local dx, dy, dz = p.x - lastStarPos.x, p.y - lastStarPos.y, p.z - lastStarPos.z
        local sp = math.sqrt(dx * dx + dy * dy + dz * dz) / (t - lastStarT)
        starSpeed = starSpeed * 0.5 + sp * 0.5
    end
    lastStarPos, lastStarT = p, t

    local fast = want and attached and starSpeed > SHAKE_SPEED
    if fast then sparkle.lastFast = t end
    local on = want and attached and t - sparkle.lastFast < SHAKE_HOLD and t >= sparkle.restUntil
    if on and not sparkle.on then sparkle.since = t; sparkle.ever = true end
    if on and t - sparkle.since > SPARKLE_MAX then on = false; sparkle.restUntil = t + 2 end -- ずっと光り続けない
    if not attached then sparkle.ever = sparkle.ever and want end
    sparkle.on = on
    -- 色は、ゆっくり虹色に変える（パステル。急な点滅にならないように）
    local hue = (t / SPARKLE_HUE_CYCLE) % 1
    local c = Color.HSVToRGB(hue, SPARKLE_SATURATION, SPARKLE_BRIGHTNESS)
    local color = Color.__new(c.r, c.g, c.b, SPARKLE_ALPHA)
    fxSet("StarSparkle", on, { color = color, scale = SPARKLE_SCALE, speed = SPARKLE_SPEED, key = "star" }) -- 色は下で変える
    if on and t >= sparkle.nextColor then
        sparkle.nextColor = t + 0.1
        local f = fxGet("StarSparkle")
        if f.em ~= nil then f.em.SetAllColor(color) end
    end
    return attached
end

local function updateSwitches(v)
    if not SWITCHES then return end
    local t = now()
    for i, tr in ipairs(switches) do
        local mine = safe(function() return tr.IsMine end) == true
        if mine and not switchGrabbed[i] and t - (switchReleasedAt[i] or -100) > 0.5 and t >= nextPlace then
            placeNear(tr, SWITCH_HOME[i])
        end
    end
end

local function updateEffects(v)
    -- 看板：演出 ON・シーズンの中・段階2から。いまの人数に合わせる
    local signOn = v.sign and v.show and v.phase == "in" and v.stage >= 2
    fxSet("SignGlow", signOn, signOn and glowLook(v.stage, SIGN_GLOW_SCALE) or nil)
    fxSet("SignGlow2", signOn and v.stage >= 5, signOn and glowLook(5, SIGN_GLOW2_SCALE) or nil)
    -- トロフィー：段階2から（シーズンのあとは、届いた段階のまま）
    local tr = v.phase == "after" and v.reached or v.stage
    local trophyOn = (not v.sign) and v.phase ~= "before" and tr >= 2
    fxSet("TrophyGlow", trophyOn, trophyOn and glowLook(tr, TROPHY_GLOW_SCALE) or nil)
    fxSet("TrophyGlow2", trophyOn and tr >= 5, trophyOn and glowLook(5, TROPHY_GLOW2_SCALE) or nil)
end

local function lampForRead(rd)
    if rd == "ok" then return GREEN elseif rd == "busy" then return YELLOW elseif rd == "fail" then return RED end
    return GRAY
end

local function updateCheck(v, attached)
    if not SWITCHES then return end
    if LAMPS then
        -- 1：このパソコンの人は配信者か / 2：看板の姿か / 3：記録を読めたか / 4：名乗り / 5：星が手についているか / 6：振ってキラキラが出たか
        setLamp(1, myKey == nil and GRAY or (myIsStreamer and GREEN or RED))
        setLamp(2, v.sign and GREEN or RED)
        setLamp(3, lampForRead(vci.state.Get("read")))
        local a = myAnswer()
        if a == "skip" or a == "ok" then setLamp(4, GREEN)
        elseif a == "wait" then setLamp(4, YELLOW)
        elseif a == "ng" or a == "deny" or a == "dup" or a == "closed" then setLamp(4, RED)
        else setLamp(4, GRAY) end
        local starShown = shown.star == true
        setLamp(5, (not starShown) and GRAY or (attached and GREEN or YELLOW))
        setLamp(6, sparkle.ever and GREEN or GRAY)
    end
    local real = v.realCount
    local countLine = v.override
        and ("テスト表示：" .. tostring(v.count) .. "人（本当は" .. tostring(real or "?") .. "人）")
        or ("人数：" .. tostring(real or "?") .. "人（本当）")
    local dateLine = "日付：" .. tostring(PHASE_NAME[v.phase] or "?") .. (v.datesTest and "（テスト）" or "（本当）")
    local formLine = "姿：" .. (v.form == 1 and "トロフィー（テスト）" or (v.form == 2 and "看板（テスト）" or "自動"))
    local info = countLine .. "\n" .. dateLine .. "  " .. formLine ..
        "\n段階 " .. tostring(v.reached) .. "  演出 " .. (v.show and "ON" or "OFF") .. "  祝った段階 " .. tostring(v.cel) ..
        (COUNT_STREAMER and "  ソロ版" or "")
    once("check", info, function() setTexts("CheckInfo", info) end)
end

function updateAll()
    local v = view()

    once("form", v.sign, function()
        if v.sign then
            trophyGroup.SetLocalScale(HIDE)
            signGroup.SetLocalScale(SHOW)
        else
            signGroup.SetLocalScale(HIDE)
            trophyGroup.SetLocalScale(SHOW)
        end
        shown.hintGroup = nil
    end)

    if v.sign then
        updateBoard(v)
        updateEngraving(v)
    else
        updateTrophy(v)
    end
    updateCelebration(v)
    updateShields(v)
    updateEffects(v)
    local attached = updateStar(v)
    updateSwitches(v)
    if now() >= nextPlace then nextPlace = now() + 0.2 end

    local h = hintText(v)
    once("hint", h, function()
        setTexts("HintTrophy", h)
        setTexts("HintSign", h)
    end)
    local group = (h ~= "") and (v.sign and "sign" or "trophy") or "none"
    once("hintGroup", group, function()
        hintTrophy.SetLocalScale(group == "trophy" and SHOW or HIDE)
        hintSign.SetLocalScale(group == "sign" and SHOW or HIDE)
    end)

    updateCheck(v, attached)
end

-- はじめ：トロフィーの姿（木）。看板・ヒント・達成演出の文字・盾・金の星は隠す
signGroup.SetLocalScale(HIDE)
hintTrophy.SetLocalScale(HIDE)
hintSign.SetLocalScale(HIDE)
banner.SetLocalScale(HIDE)
for s = 3, 5 do shieldLooks[s].SetLocalScale(HIDE) end
starModel.SetLocalScale(HIDE)
for k, tr in pairs(trophySets) do tr.SetLocalScale(k == "wood" and SHOW or HIDE) end
for n = 1, 6 do setLamp(n, GRAY) end
