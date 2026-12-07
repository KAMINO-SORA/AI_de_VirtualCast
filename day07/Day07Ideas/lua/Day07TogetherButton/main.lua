-- Day07TogetherButton（せーの！ボタン）
-- 左右のボタン A・B を、ほぼ同時（0.8秒以内）に「使う」と、真ん中の玉が1つ大きくなる。
-- 10段階まで大きくなると金色になり、次に成功すると小さくもどる。
-- 押したことは vci.state の数（pressA・pressB）を1ふやして知らせる。
-- 同時かどうかは、VCI 全体の持ち主のパソコンが、数がふえたのを受け取った時刻でくらべる。

local WINDOW = 0.8   -- 「同時」とみなす時間（秒）
local MAX_SIZE = 10

local function firstSource(name)
    local s = vci.assets.GetTransform(name).GetAudioSources()
    if s ~= nil and s[1] ~= nil then return s[1] end
    return nil
end
local click = firstSource("ClickSound")
local chime = firstSource("ChimeSound")
local orb = vci.assets.GetTransform("Orb")
local buttonA = vci.assets.GetTransform("ButtonABody")
local buttonB = vci.assets.GetTransform("ButtonBBody")

local function num(v) if type(v) == "number" then return v end return 0 end

function onUse(item)
    if item == "ButtonA" then
        vci.state.Set("pressA", num(vci.state.Get("pressA")) + 1)
    elseif item == "ButtonB" then
        vci.state.Set("pressB", num(vci.state.Get("pressB")) + 1)
    end
end

-- ───── 同時かを決める（VCI 全体の持ち主）─────
local judgeA = num(vci.state.Get("pressA"))
local judgeB = num(vci.state.Get("pressB"))
local timeA, timeB = nil, nil

local function judge(now)
    local a, b = num(vci.state.Get("pressA")), num(vci.state.Get("pressB"))
    if a ~= judgeA then judgeA = a; timeA = now end
    if b ~= judgeB then judgeB = b; timeB = now end
    if timeA ~= nil and timeB ~= nil then
        if math.abs(timeA - timeB) <= WINDOW then
            local size = num(vci.state.Get("size"))
            if size >= MAX_SIZE then size = 0 else size = size + 1 end
            vci.state.Set("size", size)
            timeA, timeB = nil, nil
        end
    end
    -- 古い押しは忘れる
    if timeA ~= nil and now - timeA > WINDOW then timeA = nil end
    if timeB ~= nil and now - timeB > WINDOW then timeB = nil end
end

-- ───── 見た目と音（みんなのパソコン）─────
local seenA = num(vci.state.Get("pressA"))
local seenB = num(vci.state.Get("pressB"))
local glowA, glowB = 0, 0
local shownSize = -1
local GOLD = Color.__new(1.00, 0.82, 0.38, 1)
local MINT = Color.__new(0.60, 0.90, 0.85, 1)

local function pressScale(t, glowUntil, now)
    -- 押したら 0.3 秒だけ、少しへこむ
    if now < glowUntil then return 0.75 end
    return 1
end

function updateAll()
    local now = os.clock()
    if vci.assets.IsMine then judge(now) end

    local a, b = num(vci.state.Get("pressA")), num(vci.state.Get("pressB"))
    if a ~= seenA then
        seenA = a; glowA = now + 0.3
        if click ~= nil then click.Play(0.5, false) end
    end
    if b ~= seenB then
        seenB = b; glowB = now + 0.3
        if click ~= nil then click.Play(0.5, false) end
    end
    local ka = pressScale(nil, glowA, now)
    local kb = pressScale(nil, glowB, now)
    buttonA.SetLocalScale(Vector3.__new(0.1, 0.1 * ka, 0.1))
    buttonB.SetLocalScale(Vector3.__new(0.1, 0.1 * kb, 0.1))

    local size = num(vci.state.Get("size"))
    if size ~= shownSize then
        if shownSize >= 0 and size > shownSize and chime ~= nil then
            chime.SetPitch(1 + size * 0.05)
            chime.Play(0.5, false)
        end
        shownSize = size
        local s = 0.15 + size * 0.06
        orb.SetLocalScale(Vector3.__new(s, s, s))
        vci.assets.material.SetColor("OrbMat", (size >= MAX_SIZE) and GOLD or MINT)
    end
end
