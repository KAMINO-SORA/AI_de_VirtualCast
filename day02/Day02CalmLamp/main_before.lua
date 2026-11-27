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

-- 持ったまま USE したとき：次の色の番号を同期変数に入れる
function onUse(subItemName)
    local now = os.clock()
    if now - lastUseTime < USE_INTERVAL then
        return -- すばやく何度も押されたときは無視する
    end
    lastUseTime = now

    local current = normalizeIndex(vci.state.Get(STATE_KEY))
    local nextIndex = current % #COLORS + 1
    vci.state.Set(STATE_KEY, nextIndex)
    startFade(nextIndex)
end

-- 全員のパソコンで定期的に実行：色を変えている途中なら、少しずつ色を進める
function updateAll()
    if fadeStart == nil then
        return
    end
    local t = (os.clock() - fadeStart) / FADE_SECONDS
    if t >= 1 then
        t = 1
        fadeStart = nil
    end
    currentColor = Color.Lerp(fromColor, COLORS[targetIndex], t)
    vci.assets.material.SetColor(MATERIAL_NAME, currentColor)
end
