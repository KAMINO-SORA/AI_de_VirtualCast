-- Day07Balloon（ふうせんポンポン）
-- ラケットで風船を打ち上げる。ラケットに当たるたびに1回ふえる。
-- 風船が止まったら（床に落ちたら）0回にもどる。
-- 回数といちばんの記録は vci.state に入れて、みんなの画面で同じにする。

local STEP = 0.03        -- 柱の長さ：1回で 3cm
local MAX_SHOW = 50      -- 柱は 50回分まで
local HIT_GAP = 0.25     -- 同じ当たりを2回数えないための間（秒）
local STILL_SECONDS = 1.0 -- 風船がこの秒数止まっていたら「落ちた」

local balloon = vci.assets.GetTransform("Balloon")
local bar = vci.assets.GetTransform("CountBar")
local bestMark = vci.assets.GetTransform("BestMark")

local function firstSource(name)
    local s = vci.assets.GetTransform(name).GetAudioSources()
    if s ~= nil and s[1] ~= nil then return s[1] end
    return nil
end
local ponSound = firstSource("PonSound")
local missSound = firstSource("MissSound")

local function num(v) if type(v) == "number" then return v end return 0 end

-- ───── 数える（風船かラケットの持ち主のパソコンで動く）─────
local lastHit = 0
local held = false

local function addHit()
    local now = os.clock()
    if now - lastHit < HIT_GAP then return end
    lastHit = now
    local n = num(vci.state.Get("hits")) + 1
    vci.state.Set("hits", n)
    if n > num(vci.state.Get("best")) then
        vci.state.Set("best", n)
    end
end

function onCollisionEnter(item, other)
    other = tostring(other)
    if (item == "Paddle" and string.find(other, "Balloon", 1, true))
        or (item == "Balloon" and string.find(other, "Paddle", 1, true)) then
        addHit()
    end
end

function onGrab(item)
    if item == "Balloon" then held = true end
end

function onUngrab(item)
    if item == "Balloon" then held = false end
end

-- ───── 毎フレーム ─────
local lastClock = os.clock()
local stillTime = 0
local shownHits = num(vci.state.Get("hits"))
local shownBest = -1

local function showBar(n)
    local k = math.min(n, MAX_SHOW)
    bar.SetLocalScale(Vector3.__new(0.06, math.max(k * STEP, 0.01), 0.06))
end

local function showBest(n)
    bestMark.SetLocalPosition(Vector3.__new(0, 0.02 + math.min(n, MAX_SHOW) * STEP, 0))
end

showBar(shownHits)

function updateAll()
    local now = os.clock()
    local dt = now - lastClock
    lastClock = now

    -- 落ちたか：風船を動かしているパソコンだけで調べる
    if balloon.IsMine then
        local v = balloon.GetVelocity()
        local speed = math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z)
        if not held and speed < 0.05 then
            stillTime = stillTime + dt
        else
            stillTime = 0
        end
        if stillTime >= STILL_SECONDS and num(vci.state.Get("hits")) > 0 then
            vci.state.Set("hits", 0)
        end
    end

    -- 見た目と音：みんなのパソコンで、同期変数を見て合わせる
    local hits = num(vci.state.Get("hits"))
    if hits ~= shownHits then
        if hits > shownHits then
            if ponSound ~= nil then ponSound.Play(0.6, false) end
        elseif hits == 0 then
            if missSound ~= nil then missSound.Play(0.5, false) end
        end
        shownHits = hits
        showBar(hits)
    end

    local best = num(vci.state.Get("best"))
    if best ~= shownBest then
        shownBest = best
        showBest(best)
    end
end
