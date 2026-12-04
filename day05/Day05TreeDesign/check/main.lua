-- Day04EffectCheck：青い蝶のキラキラ（Effekseer）が VirtualCast で動くかを確かめる
-- 仕様：docs/specs/shared-tree.md「6回目：見た目を上げる」
-- ピンクの箱を「使う」→ 3つ（0.5倍・1倍・2倍）とも出る
-- ミントの箱を「使う」→ 速さが 1 → 0.5 → 0.25 → 2 倍と変わる
-- どちらも、使った人の画面だけで動く（_ALL_ をつけない。本番の木も、それぞれの画面で出す）

local NAMES = { "Butterfly05", "Butterfly10", "Butterfly20" }
local SPEEDS = { 1.0, 0.5, 0.25, 2.0 }
local speedIndex = 1

local emitters = {}
for i, name in ipairs(NAMES) do
    emitters[i] = vci.assets.GetEffekseerEmitter(name)
    if emitters[i] == nil then
        print("エフェクトが見つかりません: " .. name)
    else
        print("エフェクト: " .. name .. " / " .. tostring(emitters[i].EffectName))
    end
end

local function showSpeed()
    local text = "はやさ " .. tostring(SPEEDS[speedIndex]) .. " ばい"
    vci.assets.SetText("SpeedLabelFront", text)
    vci.assets.SetText("SpeedLabelBack", text)
end

local function playAll()
    for i = 1, #NAMES do
        local e = emitters[i]
        if e ~= nil then
            e.Play()
            e.SetSpeed(SPEEDS[speedIndex]) -- 出したあとにも、速さを入れなおす
        end
    end
end

function onUse(name)
    if name == "PlayButton" then
        playAll()
    elseif name == "SpeedButton" then
        speedIndex = speedIndex % #SPEEDS + 1
        showSpeed()
        for i = 1, #NAMES do
            if emitters[i] ~= nil then emitters[i].SetSpeed(SPEEDS[speedIndex]) end
        end
    end
end

showSpeed()
