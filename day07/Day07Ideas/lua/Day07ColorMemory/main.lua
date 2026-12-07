-- Day07ColorMemory（色おぼえ柱）
-- 白い台を棒でさわるとスタート。柱が光った順番に、柱を棒でさわる。
-- 全部合うと1つ長くなって、また光る。まちがえると柱が暗くなっておしまい（白い台でもう一度）。
-- ゲームを進めるのは、棒の持ち主のパソコン。状態は vci.state に入れて、みんなの画面で同じにする。
--   phase：0 = まだ／1 = 光って見せている／2 = さわる番／3 = まちがえた
--   seq  ：光る順番（"1423" のような文字）
--   lit  ：今光っている柱（0 = なし）、litId：光らせた回数（同じ柱が続けて光ったときも音を鳴らすため）

local STEP_SECONDS = 0.8   -- 1つ見せる間隔（秒）
local LIT_SECONDS = 0.5    -- そのうち光っている長さ（秒）
local TOUCH_LIT = 0.3      -- さわったときに光る長さ（秒）
local TOUCH_GAP = 0.3      -- 同じさわりを2回数えないための間（秒）
local NEXT_WAIT = 1.0      -- 全部合ってから、次を見せ始めるまで（秒）
local LEVEL_STEP = 0.05    -- 進み具合の柱：1つで 5cm

local stick = vci.assets.GetTransform("Stick")
local levelBar = vci.assets.GetTransform("LevelBar")

local BRIGHT = {
    Color.__new(1.00, 0.55, 0.60, 1),
    Color.__new(0.50, 0.85, 0.55, 1),
    Color.__new(0.50, 0.70, 1.00, 1),
    Color.__new(1.00, 0.90, 0.45, 1),
}
local DIM_RATE = 0.45
local FAIL_COLOR = Color.__new(0.25, 0.25, 0.28, 1)
local PITCH = { 1.0, 1.25, 1.5, 2.0 } -- 柱ごとの音の高さ（ド・ミ・ソ・ド）

local function firstSource(name)
    local s = vci.assets.GetTransform(name).GetAudioSources()
    if s ~= nil and s[1] ~= nil then return s[1] end
    return nil
end
local beep = firstSource("BeepSound")
local failSound = firstSource("FailSound")

pcall(function() math.randomseed(math.floor(os.time())) end)

local function num(v) if type(v) == "number" then return v end return 0 end
local function seqText() return tostring(vci.state.Get("seq") or "") end

-- ───── ゲームを進める（棒の持ち主のパソコン）─────
local showStart = nil
local inputPos = 1
local litOffAt = nil
local lastTouch = {}


-- version 0.2：ゲームを進めるパソコンでは、今の値を自分の中にも持っておく。
-- （vci.state に書いた直後に読むと、前の値が返ることがあり、見せる順番がとぶ原因になりそうなため）
local my = { phase = nil, seq = nil, lit = 0, litId = 0, step = 0 }

local function setLit(n)
    if n == 0 then
        if my.lit ~= 0 then vci.state.Set("lit", 0) end
        my.lit = 0
        return
    end
    -- 同じ柱が続けて光るときも、毎回「光らせた回数」をふやして、音と光を出し直す
    my.litId = math.max(my.litId, num(vci.state.Get("litId"))) + 1
    my.lit = n
    vci.state.Set("lit", n)
    vci.state.Set("litId", my.litId)
end

local function setPhase(p)
    my.phase = p
    vci.state.Set("phase", p)
end

local function setSeq(s)
    my.seq = s
    vci.state.Set("seq", s)
end

-- 見せ始める：前にさわって光っていた柱は消してから、1つ目から順番に見せる
local function beginShow(wait)
    setLit(0)
    litOffAt = nil
    my.step = 0
    setPhase(1)
    showStart = os.clock() + wait
end

local function startGame()
    setSeq(tostring(math.random(1, 4)))
    beginShow(0.5)
end

local function touchPad(n)
    if my.phase ~= 2 then return end
    local seq = my.seq or ""
    local want = tonumber(string.sub(seq, inputPos, inputPos))
    if want == n then
        setLit(n)
        litOffAt = os.clock() + TOUCH_LIT
        inputPos = inputPos + 1
        if inputPos > #seq then
            -- 全部合った：1つ足して、また見せる（さわった光は NEXT_WAIT の前に消える）
            setSeq(seq .. tostring(math.random(1, 4)))
            local offAt = litOffAt
            beginShow(NEXT_WAIT)
            my.lit = n          -- さわった柱は少しのあいだ光らせておき、
            litOffAt = offAt    -- 見せ始める前に消す
            vci.state.Set("lit", n)
        end
    else
        setLit(0)
        setPhase(3)
    end
end

function onTriggerEnter(item, other)
    if item ~= "Stick" then return end
    other = tostring(other)
    local now = os.clock()
    if now - (lastTouch[other] or 0) < TOUCH_GAP then return end
    lastTouch[other] = now

    if string.find(other, "StartPad", 1, true) then
        if my.phase == 0 or my.phase == 3 then startGame() end
        return
    end
    local n = tonumber(string.match(other, "^Pad(%d)$"))
    if n ~= nil then touchPad(n) end
end

local function runGame(now)
    -- さわって光らせた柱を消す
    if litOffAt ~= nil and now >= litOffAt then
        litOffAt = nil
        setLit(0)
    end
    if my.phase ~= 1 or showStart == nil then return end
    local seq = my.seq or ""
    local t = now - showStart
    if t < 0 then return end
    local k = math.floor(t / STEP_SECONDS) + 1
    if k > #seq then
        setLit(0)
        setPhase(2)
        inputPos = 1
        showStart = nil
        return
    end
    if (t % STEP_SECONDS) < LIT_SECONDS then
        if my.step ~= k then
            my.step = k -- k 番目を光らせる（1つずつ、かならず1回）
            setLit(tonumber(string.sub(seq, k, k)) or 0)
        end
    elseif my.lit ~= 0 then
        setLit(0)
    end
end

-- ───── 見た目と音（みんなのパソコン）─────
local shownLitId = num(vci.state.Get("litId"))
local shownKey = nil
local shownPhase = num(vci.state.Get("phase"))

local function paint()
    local phase = num(vci.state.Get("phase"))
    local lit = num(vci.state.Get("lit"))
    local key = phase .. ":" .. lit
    if key == shownKey then return end
    shownKey = key
    for i = 1, 4 do
        local c
        if phase == 3 then
            c = FAIL_COLOR
        elseif i == lit then
            c = BRIGHT[i]
        else
            local b = BRIGHT[i]
            c = Color.__new(b.r * DIM_RATE, b.g * DIM_RATE, b.b * DIM_RATE, 1)
        end
        vci.assets.material.SetColor("PadMat" .. i, c)
    end
    -- 白い台：スタートできるときだけ白、遊んでいる間は暗く
    local startColor = (phase == 0 or phase == 3) and Color.__new(1, 1, 1, 1) or Color.__new(0.35, 0.35, 0.38, 1)
    vci.assets.material.SetColor("StartMat", startColor)
    local level = (phase == 0) and 0 or #seqText()
    levelBar.SetLocalScale(Vector3.__new(0.06, math.max(level * LEVEL_STEP, 0.01), 0.06))
end

function updateAll()
    local now = os.clock()
    if stick.IsMine then
        if my.phase == nil then
            -- 棒の持ち主になったとき：みんなの値から続ける（見せている途中なら、はじめから見せ直す）
            my.phase = num(vci.state.Get("phase"))
            my.seq = seqText()
            my.lit = num(vci.state.Get("lit"))
            my.litId = num(vci.state.Get("litId"))
            if my.phase == 1 then beginShow(0.5) end
            if my.phase == 2 then inputPos = 1 end
        end
        runGame(now)
    else
        my.phase = nil -- 持ち主でなくなったら、次に持ち主になったときに読み直す
    end

    local litId = num(vci.state.Get("litId"))
    if litId ~= shownLitId then
        shownLitId = litId
        local lit = num(vci.state.Get("lit"))
        if beep ~= nil and lit >= 1 and lit <= 4 then
            beep.SetPitch(PITCH[lit])
            beep.Play(0.5, false)
        end
    end
    local phase = num(vci.state.Get("phase"))
    if phase ~= shownPhase then
        if phase == 3 and failSound ~= nil then failSound.Play(0.5, false) end
        shownPhase = phase
    end
    paint()
end
