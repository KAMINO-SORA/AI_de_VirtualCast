-- Day07BombPass（ばくだんパス）
-- ばくだんを持って「使う」とスタート。だれかが持っている時間の合計が8〜20秒のどこかになると「ポン」とはじける（version 0.2）。
-- はじけたときに持っていた人は、ばくだんが手からはなれる（その人の負け）。
-- 時間をはかるのは VCI 全体の持ち主のパソコンだけ。状態は vci.state に入れる。
--   phase：0 = まだ／1 = 動いている／2 = はじけた
-- 安全のため、点滅はさせない。動いている間は、ゆっくり ぷるぷる ゆれるだけ。

local MIN_SECONDS = 8
local MAX_SECONDS = 20

local bomb = vci.assets.GetTransform("Bomb")
local body = vci.assets.GetTransform("BombBody")

local function firstSource(name)
    local s = vci.assets.GetTransform(name).GetAudioSources()
    if s ~= nil and s[1] ~= nil then return s[1] end
    return nil
end
local popSound = firstSource("PopSound")
local startSound = firstSource("StartSound")

pcall(function() math.randomseed(math.floor(os.time())) end)

local function num(v) if type(v) == "number" then return v end return 0 end

local COLORS = {
    [0] = Color.__new(0.95, 0.92, 0.82, 1), -- まだ：クリーム色
    [1] = Color.__new(1.00, 0.65, 0.35, 1), -- 動いている：オレンジ
    [2] = Color.__new(0.35, 0.35, 0.38, 1), -- はじけた：灰色
}

function onUse(item)
    if item ~= "Bomb" then return end
    if num(vci.state.Get("phase")) == 1 then return end
    vci.state.Set("dur", math.random(MIN_SECONDS, MAX_SECONDS))
    vci.state.Set("phase", 1)
end

-- ───── だれが持っているか（version 0.2）─────
-- 持った人のパソコンで、自分の目印を holder に書く。はなしたときは、まだ自分が holder なら "" にもどす
-- （手渡しで、次の人が先に書いたときに、消してしまわないように）。
local myMark = nil
pcall(function() myMark = vci.vc.room.GetLocalPlayer().GetId() end)
if myMark == nil then myMark = "p" .. tostring(math.random(1, 999999999)) end
myMark = tostring(myMark)

function onGrab(item)
    if item == "Bomb" then vci.state.Set("holder", myMark) end
end

function onUngrab(item)
    if item == "Bomb" and vci.state.Get("holder") == myMark then
        vci.state.Set("holder", "")
    end
end

local function someoneHolds()
    local h = vci.state.Get("holder")
    return type(h) == "string" and h ~= ""
end

-- ───── 時間をはかる（VCI 全体の持ち主）─────
-- version 0.2：だれかが持っている間だけ時間が進む（だれも持っていないときは、はじけない）
local held = 0       -- 持たれていた時間の合計（秒）
local lastClock = nil

local function runTimer(now)
    local dt = (lastClock ~= nil) and (now - lastClock) or 0
    lastClock = now
    if num(vci.state.Get("phase")) ~= 1 then
        held = 0
        return
    end
    if someoneHolds() then held = held + dt end
    if held >= num(vci.state.Get("dur")) then
        vci.state.Set("phase", 2)
        held = 0
    end
end

-- ───── 見た目と音（みんなのパソコン）─────
local shownPhase = -1
local popStart = nil

local function setBodyScale(k)
    body.SetLocalScale(Vector3.__new(0.2 * k, 0.2 * k, 0.2 * k))
end

function updateAll()
    local now = os.clock()
    if vci.assets.IsMine then runTimer(now) end

    local phase = num(vci.state.Get("phase"))
    if phase ~= shownPhase then
        local first = (shownPhase == -1)
        shownPhase = phase
        vci.assets.material.SetColor("BombMat", COLORS[phase] or COLORS[0])
        if not first then
            if phase == 1 and startSound ~= nil then startSound.Play(0.5, false) end
            if phase == 2 then
                if popSound ~= nil then popSound.Play(0.6, false) end
                popStart = now
                -- 持っていた人の手から、はなす（持っている人のパソコンだけで効く）
                if bomb.IsMine then bomb.ForceUngrab() end
            end
        end
        if phase ~= 1 and popStart == nil then setBodyScale(1) end
    end

    if phase == 1 then
        -- だれかが持っている間（時間が進んでいる間）だけ、ゆっくり ぷるぷる（1秒に1.5回）
        if someoneHolds() then
            setBodyScale(1 + 0.06 * math.sin(now * 2 * math.pi * 1.5))
        else
            setBodyScale(1)
        end
    elseif popStart ~= nil then
        -- はじけた：0.15秒でふくらんで、0.4秒で少し小さくもどる
        local t = now - popStart
        if t < 0.15 then
            setBodyScale(1 + 0.5 * (t / 0.15))
        elseif t < 0.55 then
            setBodyScale(1.5 - 0.7 * ((t - 0.15) / 0.4))
        else
            setBodyScale(0.8)
            popStart = nil
        end
    end
end
