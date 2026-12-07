-- Day07WorldTarget（世界の的当て）
-- 球を2m先の的に投げる。まん中（赤）5点、青の輪 3点、白 1点（version 0.2：的を近く・大きくした）。
-- 的に5回当てたら、その合計点（25点まで）が1回の記録。
-- じぶんの最高点を VCIストレージ（ルームをまたいで残る保存場所）に保存し、
-- ほかのルームの人も含めた上位5人の点を、柱の高さで見せる（名前は出さない）。
-- VCIストレージはルーム専用。スタジオでは、保存とランキングは動かない。
--
-- 同期変数（vci.state）：hits（今回当てた数）、score（今回の点）、top（上位5人の点 "25,20,…"）
-- 保存（VCIストレージ）：key = "b" + プレイヤーID、値 = 最高点（数）、タグ = "best"

local HITS_PER_GAME = 5
local POINT_STEP = 0.06      -- 柱：1点で 6cm
local RETURN_AFTER_THROW = 4 -- 投げてから、球が台にもどるまで（秒）
local RETURN_AFTER_HIT = 0.7 -- 的に当たってから、球が台にもどるまで（秒）
local RESULT_SECONDS = 3     -- 5回当てたあと、結果を見せておく時間（秒）
local READ_FIRST = 3         -- 置いてから、はじめてランキングを読むまで（秒）
local READ_INTERVAL = 60     -- ランキングを読む間隔（秒）
local READ_AFTER_SAVE = 12   -- 保存してから読むまで（保存は届くまで最大10秒くらいかかる）

local target = vci.assets.GetTransform("Target")
local balls, homes = {}, {}
for i = 1, 3 do
    balls[i] = vci.assets.GetTransform("Ball" .. i)
    homes[i] = vci.assets.GetTransform("Home" .. i)
end
local scoreBar = vci.assets.GetTransform("ScoreBar")
local myBestBar = vci.assets.GetTransform("MyBestBar")
local topBars = {}
for i = 1, 5 do topBars[i] = vci.assets.GetTransform("TopBar" .. i) end

local function firstSource(name)
    local s = vci.assets.GetTransform(name).GetAudioSources()
    if s ~= nil and s[1] ~= nil then return s[1] end
    return nil
end
local hitSound = firstSource("HitSound")
local chime = firstSource("ChimeSound")

local function num(v) if type(v) == "number" then return v end return 0 end

local function setBar(t, points)
    t.SetLocalScale(Vector3.__new(t.GetLocalScale().x, math.max(points * POINT_STEP, 0.01), t.GetLocalScale().z))
end

-- このパソコンの人の ID（ルームでないときは nil）
local myId = nil
pcall(function() myId = vci.vc.room.GetLocalPlayer().GetId() end)

-- ───── じぶんの最高点（このパソコンの中だけ）─────
local myBest = 0
local function readMyBest()
    if myId == nil then return end
    pcall(function()
        vci.storage.Get("b" .. myId, function(result, value)
            if result ~= nil and result.isSuccess then
                myBest = tonumber(value) or 0
                setBar(myBestBar, myBest)
            end
        end)
    end)
end
readMyBest()

-- ───── ランキングを読む ─────
local nextRead = os.clock() + READ_FIRST
local reading = false

local function readRanking()
    reading = true
    local ok = pcall(function()
        vci.storage.GetValuesFromTag("best", function(result, list)
            reading = false
            if result == nil or not result.isSuccess or list == nil then return end
            local scores = {}
            for _, kv in ipairs(list) do
                local s = tonumber(kv.value)
                if s ~= nil then table.insert(scores, s) end
            end
            table.sort(scores, function(a, b) return a > b end)
            local parts = {}
            for i = 1, math.min(5, #scores) do parts[i] = string.format("%d", scores[i]) end
            vci.state.Set("top", table.concat(parts, ","))
        end)
    end)
    if not ok then reading = false end
end

-- ───── 5回当てたら、記録する ─────
local resetAt = nil

local function finishGame(score)
    resetAt = os.clock() + RESULT_SECONDS
    if myId == nil or score <= myBest then return end
    myBest = score
    setBar(myBestBar, myBest)
    pcall(function()
        vci.storage.SetWithTag("b" .. myId, score, "best", function(result)
            -- 保存できたら、みんなにランキングを読み直してもらう
            if result ~= nil and result.isSuccess then
                vci.state.Set("saved", num(vci.state.Get("saved")) + 1)
            end
        end)
    end)
end

-- ───── 球（球の持ち主のパソコンで動く）─────
local returnAt = {}
local held = {}
local lastHitAt = {}

local function ballIndex(name)
    return tonumber(string.match(tostring(name), "^Ball(%d)$"))
end

function onGrab(item)
    local i = ballIndex(item)
    if i then held[i] = true; returnAt[i] = nil end
end

function onUngrab(item)
    local i = ballIndex(item)
    if i then held[i] = false; returnAt[i] = os.clock() + RETURN_AFTER_THROW end
end

function onCollisionEnter(item, other)
    local i = ballIndex(item)
    if i == nil or string.find(tostring(other), "Target", 1, true) == nil then return end
    local now = os.clock()
    if now - (lastHitAt[i] or 0) < 1 then return end
    lastHitAt[i] = now
    returnAt[i] = now + RETURN_AFTER_HIT

    local hits = num(vci.state.Get("hits"))
    if hits >= HITS_PER_GAME then return end -- 結果を見せている間は数えない

    -- 的の中心からのきょりで点を決める
    local p, c = balls[i].GetPosition(), target.GetPosition()
    local dx, dy, dz = p.x - c.x, p.y - c.y, p.z - c.z
    local d = math.sqrt(dx * dx + dy * dy + dz * dz)
    local points = 1
    if d < 0.15 then points = 5 elseif d < 0.29 then points = 3 end

    hits = hits + 1
    local score = num(vci.state.Get("score")) + points
    vci.state.Set("hits", hits)
    vci.state.Set("score", score)
    if hits >= HITS_PER_GAME then finishGame(score) end
end

local function returnBalls(now)
    for i = 1, 3 do
        if returnAt[i] ~= nil and now >= returnAt[i] and not held[i] and balls[i].IsMine then
            returnAt[i] = nil
            balls[i].SetPosition(homes[i].GetPosition())
            balls[i].SetVelocity(Vector3.__new(0, 0, 0))
            balls[i].SetAngularVelocity(Vector3.__new(0, 0, 0))
        end
    end
end

-- ───── 毎フレーム ─────
local shownHits, shownScore, shownTop = -1, -1, nil
local seenSaved = num(vci.state.Get("saved"))
local DOT_ON = Color.__new(1.00, 0.85, 0.40, 1)
local DOT_OFF = Color.__new(0.40, 0.40, 0.40, 1)

function updateAll()
    local now = os.clock()
    returnBalls(now)

    if resetAt ~= nil and now >= resetAt then
        resetAt = nil
        vci.state.Set("hits", 0)
        vci.state.Set("score", 0)
    end

    -- ランキングを読む（VCI 全体の持ち主）
    local saved = num(vci.state.Get("saved"))
    if saved ~= seenSaved then
        seenSaved = saved
        nextRead = math.min(nextRead, now + READ_AFTER_SAVE)
    end
    if vci.assets.IsMine and not reading and now >= nextRead then
        nextRead = now + READ_INTERVAL
        readRanking()
    end

    -- 見た目と音（みんなのパソコン）
    local hits = num(vci.state.Get("hits"))
    if hits ~= shownHits then
        if shownHits >= 0 and hits > shownHits then
            if hits >= HITS_PER_GAME then
                if chime ~= nil then chime.Play(0.5, false) end
            elseif hitSound ~= nil then
                hitSound.Play(0.5, false)
            end
        end
        shownHits = hits
        for i = 1, HITS_PER_GAME do
            vci.assets.material.SetColor("HitDotMat" .. i, (i <= hits) and DOT_ON or DOT_OFF)
        end
    end
    local score = num(vci.state.Get("score"))
    if score ~= shownScore then
        shownScore = score
        setBar(scoreBar, score)
    end
    local top = tostring(vci.state.Get("top") or "")
    if top ~= shownTop then
        shownTop = top
        local i = 0
        for s in string.gmatch(top, "[^,]+") do
            i = i + 1
            if i <= 5 then setBar(topBars[i], tonumber(s) or 0) end
        end
        for k = i + 1, 5 do setBar(topBars[k], 0) end
    end
end
