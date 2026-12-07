-- Day07Tower（つみ箱タワー）
-- 台の上に積んだ箱の、いちばん上の高さを柱で見せる。白い板はいちばんの記録。
-- 高さをはかるのは VCI 全体の持ち主のパソコン（0.2秒ごと）。
-- 数えるのは：台の上（中心から横に 0.5m 以内）にあって、だれも持っていなくて、止まっている箱。

local BOX_COUNT = 20       -- version 0.2：8個 → 20個（Day07IdeasBuilder.cs の TowerBoxCount と同じ）
local HALF = 0.1           -- 箱の半分の大きさ（m）
local NEAR = 0.5           -- 台の中心から横に何 m 以内を「台の上」とするか
local MEASURE_GAP = 0.2    -- はかる間隔（秒）
local BASE_TOP = 0.025     -- 台の中心から上の面まで（m）

local base = vci.assets.GetTransform("Base")
local bar = vci.assets.GetTransform("HeightBar")
local bestMark = vci.assets.GetTransform("BestMark")
local boxes = {}
for i = 1, BOX_COUNT do boxes[i] = vci.assets.GetTransform("Box" .. i) end

local function firstSource(name)
    local s = vci.assets.GetTransform(name).GetAudioSources()
    if s ~= nil and s[1] ~= nil then return s[1] end
    return nil
end
local chime = firstSource("ChimeSound")

local function num(v) if type(v) == "number" then return v end return 0 end

-- 持っている箱は数えない（持った人のパソコンで、同期変数に書く）
function onGrab(item)
    if string.match(item, "^Box%d+$") then vci.state.Set("held" .. item, true) end
end

function onUngrab(item)
    if string.match(item, "^Box%d+$") then vci.state.Set("held" .. item, false) end
end

-- ───── はかる（VCI 全体の持ち主）─────
local nextMeasure = 0

local function measure()
    local b = base.GetPosition()
    local top = b.y + BASE_TOP
    local h = 0
    for i = 1, BOX_COUNT do
        local t = boxes[i]
        if vci.state.Get("heldBox" .. i) ~= true then
            local p = t.GetPosition()
            local dx, dz = p.x - b.x, p.z - b.z
            local v = t.GetVelocity()
            local speed = math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z)
            if dx * dx + dz * dz <= NEAR * NEAR and speed < 0.1 then
                h = math.max(h, p.y + HALF - top)
            end
        end
    end
    h = math.floor(h * 100 + 0.5) / 100 -- 1cm 単位
    if h ~= num(vci.state.Get("h")) then vci.state.Set("h", h) end
    if h > num(vci.state.Get("best")) then vci.state.Set("best", h) end
end

-- ───── 見た目と音（みんなのパソコン）─────
local shownH = -1
local shownBest = -1

function updateAll()
    local now = os.clock()
    if vci.assets.IsMine and now >= nextMeasure then
        nextMeasure = now + MEASURE_GAP
        measure()
    end

    local h = num(vci.state.Get("h"))
    if h ~= shownH then
        shownH = h
        bar.SetLocalScale(Vector3.__new(0.06, math.max(h, 0.01), 0.06))
    end
    local best = num(vci.state.Get("best"))
    if best ~= shownBest then
        if shownBest >= 0 and best > shownBest and chime ~= nil then chime.Play(0.4, false) end
        shownBest = best
        bestMark.SetLocalPosition(Vector3.__new(0, 0.05 + best, 0))
    end
end
