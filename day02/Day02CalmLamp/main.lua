-- Day02CalmLamp（おちつきランプ）
-- 持ったまま USE するたびに、ランプのかさの色が
--   やわらかい白 → 青緑 → 冷たい青 → やわらかい白 … と変わる。
--
-- しくみ：
--   今の色の番号を「アイテム内同期変数」（vci.state）に入れて、全員で共有する。
--   それぞれの人のパソコンでは、その番号の色に向かって、2秒かけてゆっくり色を変える。
--   同期変数は後から部屋に入ってきた人にも届くので、全員が同じ色を見られる。
--
-- 目にやさしくするための決まり（docs/knowledge/safety-rules.md「2-2. 光の点滅」より）：
--   ・色はぱっと切り替えず、2秒かけてゆっくり変える（すばやく押されても点滅にならない）
--   ・USE は1秒に1回まで受け付ける
--   ・あざやかな赤や、白⇔黒のような明るさの差が大きい色は使わない
--     （3色とも明るさが近い、うすい色にしている）

-- さらに、USE している間（ボタンを押している間）は、かさが呼吸するように
-- ふわっと大きく・小さくなる（光は点滅させない。大きさだけをゆっくり変える）。
--   ・1回ふくらんでしぼむのに 1.6 秒（ゆっくり）
--   ・大きさの変化は ±12% まで（人の視界をふさぐほど大きくならない）
--   ・動き始め・止まるときも 0.4 秒かけてなめらかに（急にガクッと変わらない）

-- 色（この順番で変わる）
-- design-2026.md「2. 色」：Pantone の白（Cloud Dancer）、WGSN/Coloro の青緑（Transformative Teal）、
-- Pinterest の冷たい青（Cool Blue）をイメージした、うすい色。正確な公式の色の値ではない。
local COLORS = {
    Color.__new(0.93, 0.92, 0.89, 1), -- やわらかい白
    Color.__new(0.62, 0.85, 0.82, 1), -- うすい青緑
    Color.__new(0.72, 0.84, 0.95, 1), -- 冷たい青
}

local MATERIAL_NAME = "LampShadeMaterial" -- かさのマテリアルの名前（Unity の中の名前と同じ）
local STATE_KEY = "colorIndex"            -- 同期変数の名前
local FADE_SECONDS = 2.0                  -- 色を変えるのにかける時間（秒）
local USE_INTERVAL = 1.0                  -- 次の USE を受け付けるまでの時間（秒）

-- ふわっと動く設定
local SHADE_NAME = "Shade"         -- かさのオブジェクトの名前（Unity の中の名前と同じ）
local SHADE_SIZE = 0.14            -- かさのふだんの大きさ（Day02CalmLampBuilder.cs の ShadeSize と同じ）
local PULSE_KEY = "pulsing"        -- 「今ふわふわ動いているか」の同期変数の名前
local PULSE_PERIOD = 1.6           -- 1回ふくらんでしぼむのにかける時間（秒）
local PULSE_AMOUNT = 0.12          -- 大きさの変化の幅（0.12 = ±12%）
local PULSE_RAMP = 0.4             -- 動き始め・止まるのにかける時間（秒）

-- 番号が正しいか確かめる（まだ決まっていないときや、おかしな値のときは 1 = やわらかい白）
local function normalizeIndex(value)
    if type(value) ~= "number" then
        return 1
    end
    local index = math.floor(value)
    if index < 1 or index > #COLORS then
        return 1
    end
    return index
end

-- 今の表示の状態（自分のパソコンの中だけ）
local targetIndex = normalizeIndex(vci.state.Get(STATE_KEY))
local currentColor = COLORS[targetIndex]
local fromColor = currentColor
local fadeStart = nil      -- 色を変え始めた時刻（変えている途中でなければ nil）
local lastUseTime = -100   -- 最後に USE を受け付けた時刻

-- 読み込まれたときは、今の色をそのまま表示する（ゆっくり変える必要はない）
vci.assets.material.SetColor(MATERIAL_NAME, currentColor)

-- 指定した番号の色に向かって、ゆっくり変え始める
local function startFade(index)
    if index == targetIndex and fadeStart == nil then
        return
    end
    fromColor = currentColor -- 今見えている色から始める（途中で変わっても色が飛ばない）
    targetIndex = index
    fadeStart = os.clock()
end

-- 誰かが色を変えたら（同期変数が変わったら）、自分の表示も変え始める
vci.state.Bind(STATE_KEY, function(newValue)
    startFade(normalizeIndex(newValue))
end)

-- ふわっと動く状態（自分のパソコンの中だけ）
local shade = vci.assets.GetTransform(SHADE_NAME)
local isPulsing = vci.state.Get(PULSE_KEY) == true -- 動いているべきか（同期変数のコピー）
local pulseStrength = 0       -- 今の動きの強さ（0 = 止まっている、1 = いっぱいに動いている）
local pulseTime = 0           -- 動きの経過時間（秒）
local lastUpdateTime = os.clock()

-- 誰かが USE を始めた／やめたら、自分の表示も動かす／止める
vci.state.Bind(PULSE_KEY, function(newValue)
    isPulsing = (newValue == true)
end)

-- 動いている状態を同期変数に入れる（自分のパソコンにもすぐ反映する）
local function setPulsing(value)
    isPulsing = value
    vci.state.Set(PULSE_KEY, value)
end

-- 持ったまま USE したとき：ふわふわ動き始める。あわせて、次の色の番号を同期変数に入れる
function onUse(subItemName)
    setPulsing(true)

    local now = os.clock()
    if now - lastUseTime < USE_INTERVAL then
        return -- すばやく何度も押されたときは、色は変えない
    end
    lastUseTime = now

    local current = normalizeIndex(vci.state.Get(STATE_KEY))
    local nextIndex = current % #COLORS + 1
    vci.state.Set(STATE_KEY, nextIndex)
    startFade(nextIndex)
end

-- USE をやめたとき（USE 中に手放したときも呼ばれる）：ふわふわを止める
function onUnuse(subItemName)
    setPulsing(false)
end

-- 手を離したときも、念のため止める
function onUngrab(subItemName)
    setPulsing(false)
end

-- かさの大きさを、ふわっと大きく・小さくする
local function updatePulse(now)
    local dt = now - lastUpdateTime
    lastUpdateTime = now
    if dt < 0 or dt > 0.5 then
        dt = 0 -- 時間が飛んだときは、急に動かないようにする
    end

    -- 動きの強さを、0.4 秒かけてなめらかに上げ下げする
    local step = dt / PULSE_RAMP
    if isPulsing then
        pulseStrength = math.min(1, pulseStrength + step)
    else
        pulseStrength = math.max(0, pulseStrength - step)
    end

    if pulseStrength <= 0 then
        if pulseTime ~= 0 then
            pulseTime = 0
            shade.SetLocalScale(Vector3.__new(SHADE_SIZE, SHADE_SIZE, SHADE_SIZE))
        end
        return
    end

    pulseTime = pulseTime + dt
    local wave = math.sin(pulseTime / PULSE_PERIOD * 2 * math.pi) -- -1 〜 1 をゆっくり行き来する
    local size = SHADE_SIZE * (1 + PULSE_AMOUNT * pulseStrength * wave)
    shade.SetLocalScale(Vector3.__new(size, size, size))
end

-- 全員のパソコンで定期的に実行
function updateAll()
    local now = os.clock()
    updatePulse(now)

    -- 色を変えている途中なら、少しずつ色を進める
    if fadeStart == nil then
        return
    end
    local t = (now - fadeStart) / FADE_SECONDS
    if t >= 1 then
        t = 1
        fadeStart = nil
    end
    currentColor = Color.Lerp(fromColor, COLORS[targetIndex], t)
    vci.assets.material.SetColor(MATERIAL_NAME, currentColor)
end
