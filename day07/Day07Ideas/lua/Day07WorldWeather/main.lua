-- Day07WorldWeather（世界のお天気玉）
-- 晴れ・くもり・雨のボタンのどれかを「使う」と、今日の気分として VCIストレージに保存する。
-- 1人1つ（あとから押し直すと、新しいほうになる）。日付は日本時間で区切る（os.time() に 9時間足して計算）。
-- 玉の色は、いろんなルームの人が今日押した気分をまぜた色。横の3本の柱は、その割合。
-- VCIストレージはルーム専用。スタジオでは動かない（玉は灰色のまま）。
--
-- 保存：key = "w" + プレイヤーID、値 = "種類;日の番号"（種類 1 晴れ／2 くもり／3 雨）、タグ = "w"
-- 同期変数：mix = 今日の数 "晴れ,くもり,雨"、voteAt = 押された回数（押したら、保存が届くまで読むのを待つ）
-- version 0.2：押したらすぐ、その気分を mix に入れて玉の色に出す（保存が届くのは10秒くらいあと）

local READ_FIRST = 3        -- 置いてから、はじめて読むまで（秒）
local READ_INTERVAL = 30    -- 読む間隔（秒）
local READ_AFTER_VOTE = 12  -- 押してから読むまで（保存は届くまで最大10秒くらいかかる）
local BAR_MAX = 0.4         -- 割合の柱：100% で 40cm
local FADE = 0.06           -- 玉の色を、毎フレーム近づける割合（version 0.2：0.03 → 0.06。点滅はさせない）

local KIND_COLORS = {
    Color.__new(1.00, 0.85, 0.40, 1), -- 晴れ
    Color.__new(0.85, 0.87, 0.90, 1), -- くもり
    Color.__new(0.45, 0.60, 1.00, 1), -- 雨
}
local NONE_COLOR = Color.__new(0.60, 0.60, 0.60, 1)
local BUTTONS = { SunButton = 1, CloudButton = 2, RainButton = 3 }
local BARS = { vci.assets.GetTransform("SunBar"), vci.assets.GetTransform("CloudBar"), vci.assets.GetTransform("RainBar") }

local pip = nil
do
    local s = vci.assets.GetTransform("PipSound").GetAudioSources()
    if s ~= nil and s[1] ~= nil then pip = s[1] end
end

local function today()
    local ok, t = pcall(function() return os.time() end)
    if not ok or type(t) ~= "number" then return 0 end
    return math.floor((math.floor(t) + 9 * 3600) / 86400)
end

local myId = nil
pcall(function() myId = vci.vc.room.GetLocalPlayer().GetId() end)

-- ───── 読む（VCI 全体の持ち主と、押した人）─────
local nextRead = os.clock() + READ_FIRST
local reading = false
local cache = { others = nil, myVote = nil } -- 前に読んだときの「ほかの人の数」と「じぶんの気分」

local function parseMix(text)
    local c = {}
    for n in string.gmatch(tostring(text or ""), "[^,]+") do table.insert(c, tonumber(n) or 0) end
    return { c[1] or 0, c[2] or 0, c[3] or 0 }
end

local function readVotes()
    reading = true
    local ok = pcall(function()
        vci.storage.GetValuesFromTag("w", function(result, list)
            reading = false
            if result == nil or not result.isSuccess or list == nil then return end
            local d = today()
            local counts = { 0, 0, 0 }
            local others = { 0, 0, 0 }
            local mine = nil
            for _, kv in ipairs(list) do
                local kind, day = string.match(tostring(kv.value), "^(%d);(%d+)")
                kind, day = tonumber(kind), tonumber(day)
                if kind ~= nil and kind >= 1 and kind <= 3 and day == d then
                    counts[kind] = counts[kind] + 1
                    if myId ~= nil and tostring(kv.key) == "w" .. myId then
                        mine = kind
                    else
                        others[kind] = others[kind] + 1
                    end
                end
            end
            -- version 0.2：押したときに、すぐ色を出すために覚えておく
            cache.others = others
            cache.myVote = mine
            vci.state.Set("mix", counts[1] .. "," .. counts[2] .. "," .. counts[3])
        end)
    end)
    if not ok then reading = false end
end

-- ───── 押す ─────
local pressedAt = {}
local voterRead = false -- 押した人は、VCI の持ち主でなくても1回読む
local buttonBodies = {}
for name, _ in pairs(BUTTONS) do buttonBodies[name] = vci.assets.GetTransform(name .. "Body") end

function onUse(item)
    local kind = BUTTONS[item]
    if kind == nil then return end
    pressedAt[item] = os.clock()
    if pip ~= nil then pip.Play(0.5, false) end
    if myId == nil then return end
    pcall(function()
        vci.storage.SetWithTag("w" .. myId, kind .. ";" .. today(), "w", function(result) end)
    end)

    -- version 0.2：保存が届くのを待たずに、押した気分をすぐ玉の色に入れる（同じルームのみんなにも見える）
    local counts
    if cache.others ~= nil then
        counts = { cache.others[1], cache.others[2], cache.others[3] }
    else
        counts = parseMix(vci.state.Get("mix"))
        if cache.myVote ~= nil then counts[cache.myVote] = math.max(0, counts[cache.myVote] - 1) end
    end
    counts[kind] = counts[kind] + 1
    cache.myVote = kind
    vci.state.Set("mix", counts[1] .. "," .. counts[2] .. "," .. counts[3])
    -- 保存が届く前に、古い数で上書きしないよう、みんなの「次に読む時刻」をおくらせる
    vci.state.Set("voteAt", (tonumber(vci.state.Get("voteAt")) or 0) + 1)

    nextRead = os.clock() + READ_AFTER_VOTE
    voterRead = true
end

-- ───── 毎フレーム ─────
local shownMix = nil
local targetColor = NONE_COLOR
local currentColor = NONE_COLOR
local orb = vci.assets.GetTransform("Orb")
local pulseStart = nil
local seenVoteAt = tonumber(vci.state.Get("voteAt")) or 0

function updateAll()
    local now = os.clock()
    -- だれかが押したら、保存が届くまで読むのを待つ（古い数で、押した色を消さないように）
    local voteAt = tonumber(vci.state.Get("voteAt")) or 0
    if voteAt ~= seenVoteAt then
        seenVoteAt = voteAt
        nextRead = math.max(nextRead, now + READ_AFTER_VOTE)
    end

    if not reading and now >= nextRead then
        if vci.assets.IsMine or voterRead then
            voterRead = false
            nextRead = now + READ_INTERVAL
            readVotes()
        end
    end

    -- 押したボタンは、0.3秒だけ少し小さくなる。
    -- version 0.2：じぶんが今日えらんだ気分のボタンは、少し大きく見せる（その人の画面だけ）
    for name, kind in pairs(BUTTONS) do
        local k = (pressedAt[name] ~= nil and now - pressedAt[name] < 0.3) and 0.75 or 1
        if k == 1 and cache.myVote == kind then k = 1.3 end
        buttonBodies[name].SetLocalScale(
            (name == "RainButton") and Vector3.__new(0.1 * k, 0.05 * k, 0.1 * k) or Vector3.__new(0.1 * k, 0.1 * k, 0.1 * k))
    end

    local mix = tostring(vci.state.Get("mix") or "0,0,0")
    if mix ~= shownMix then
        if shownMix ~= nil then pulseStart = now end -- 数が変わったら、玉が ぽわん とふくらむ
        shownMix = mix
        local c = {}
        for n in string.gmatch(mix, "[^,]+") do table.insert(c, tonumber(n) or 0) end
        local total = (c[1] or 0) + (c[2] or 0) + (c[3] or 0)
        if total == 0 then
            targetColor = NONE_COLOR
        else
            local r, g, b = 0, 0, 0
            for k = 1, 3 do
                local w = (c[k] or 0) / total
                r = r + KIND_COLORS[k].r * w
                g = g + KIND_COLORS[k].g * w
                b = b + KIND_COLORS[k].b * w
            end
            targetColor = Color.__new(r, g, b, 1)
        end
        for k = 1, 3 do
            local share = (total > 0) and ((c[k] or 0) / total) or 0
            BARS[k].SetLocalScale(Vector3.__new(0.06, math.max(share * BAR_MAX, 0.01), 0.06))
        end
    end

    -- ぽわん：0.6秒で 1.2倍までふくらんで、もどる
    if pulseStart ~= nil then
        local t = (now - pulseStart) / 0.6
        local s = 0.4
        if t >= 1 then
            pulseStart = nil
        else
            s = 0.4 * (1 + 0.2 * math.sin(t * math.pi))
        end
        orb.SetLocalScale(Vector3.__new(s, s, s))
    end

    -- 色は少しずつ変える（version 0.2：前より速く、1秒くらいで変わる）
    currentColor = Color.Lerp(currentColor, targetColor, FADE)
    vci.assets.material.SetColor("OrbMat", currentColor)
end
