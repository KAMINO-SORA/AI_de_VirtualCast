-- Day03GrowingTree（そだつ木）　1回目：木とじょうろ ＋ 2回目：育つときの音とキラキラ
-- 仕様：docs/specs/growing-tree.md
--
-- じょうろを持ったまま「使う」ボタンを押している間、水色の粒が落ちる。
-- 木の近く（根元から横に 2m 以内）で水をあげると水がたまり、約10秒ごとに1段階育つ。
-- 芽(1) → 苗木(2) → 若木(3) → 木(4) → 大きな木(5)。段階が上がるときは、ぷるんと弾む。
--
-- みんなで同じものを見るしくみ（vci-knowledge.md「5-4」）：
--   段階・たまった水の量・水やり中かどうかを「アイテム内同期変数」（vci.state）に入れて共有する。
--   同期変数は、あとから部屋に入ってきた人にも届く。
--   動き（ぷるん・水の粒）は、それぞれの人のパソコンで同期変数を見て動かす。

-- ───── 設定 ─────
local MAX_STAGE = 5
local STAGE_HEIGHTS = { 0.10, 0.40, 1.00, 2.00, 3.00 } -- 段階ごとの高さの目安（m）。ぷるんの始まりの大きさに使う
local STAGE_WATER_SECONDS = 10.0  -- 1段階育つのに必要な水やりの時間（秒）
local NEAR_DISTANCE = 2.0         -- 「木の近く」：根元から横方向に何 m 以内か
local WATER_SYNC_INTERVAL = 0.5   -- たまった水の量を同期変数に書く間隔（秒）。ネットワークの負担を小さくする

local GROW_SECONDS = 0.8          -- ぷるんと次の姿になるのにかける時間（秒）
local BOUNCE = 1.4                -- ぷるんの弾む強さ（大きいほど行きすぎてから戻る）

local DROP_COUNT = 10             -- 水の粒の数（Day03GrowingTreeBuilder.cs の DropCount と同じ）
local DROP_SIZE = 0.015           -- 水の粒の大きさ（m）
local DROP_FALL = 0.55            -- 水の粒が落ちる長さ（m）
local DROP_PERIOD = 0.55          -- 1粒が落ちきるまでの時間（秒）

-- 育つときの音（2回目）
local SOUND_VOLUME = 0.6          -- 音量（0〜1）。小さめ（safety-rules.md「VCIを作るときに使えること」3番）
local SOUND_PITCH_STEP = 0.06     -- 段階が1つ上がるごとに、音を少しだけ高くする

-- キラキラ（2回目）
local SPARKLE_COUNT = 20          -- 粒の数（Day03GrowingTreeBuilder.cs の SparkleCount と同じ）
local SPARKLE_LIFE = 1.4          -- 1粒が出てから消えるまで（秒）
local SPARKLE_MAX_DELAY = 0.5     -- 粒ごとに出るタイミングをずらす最大の時間（秒）

-- 同期変数の名前
local STAGE_KEY = "stage"
local WATER_KEY = "water"
local WATERING_KEY = "watering"

-- Unity の中の名前と同じにする
local tree = vci.assets.GetTransform("Tree")
local can = vci.assets.GetTransform("WateringCan")
local spoutTip = vci.assets.GetTransform("SpoutTip")

local stages = {}
for i = 1, MAX_STAGE do
    stages[i] = vci.assets.GetTransform("Stage" .. i)
end

local drops = {}
local dropOffsets = {}
for i = 1, DROP_COUNT do
    drops[i] = vci.assets.GetTransform("Drop" .. i)
    -- 粒ごとに、少しずつ横にずらす（はす口から広がって落ちるように）
    local angle = (i - 1) / DROP_COUNT * 2 * math.pi
    local radius = 0.012 + (i % 3) * 0.008
    dropOffsets[i] = { x = math.cos(angle) * radius, z = math.sin(angle) * radius }
end

-- ───── 小さな道具 ─────
local function normalizeStage(value)
    if type(value) ~= "number" then
        return 1
    end
    local n = math.floor(value)
    if n < 1 or n > MAX_STAGE then
        return 1
    end
    return n
end

local function normalizeWater(value)
    if type(value) ~= "number" or value < 0 then
        return 0
    end
    return math.min(value, 1)
end

local function setScale(transform, s)
    transform.SetLocalScale(Vector3.__new(s, s, s))
end

-- 「ぷるん」：少し行きすぎてから、ぴたっと止まる動き（0〜1 の t を変換する）
local function easeOutBack(t)
    local c3 = BOUNCE + 1
    local u = t - 1
    return 1 + c3 * u * u * u + BOUNCE * u * u
end

-- ───── 育つときの音（2回目）─────
local growSound = nil
local soundSources = vci.assets.GetTransform("GrowSound").GetAudioSources()
if soundSources ~= nil and soundSources[1] ~= nil then
    growSound = soundSources[1]
else
    print("GrowSound に AudioSource がついていません")
end

-- それぞれの人のパソコンで鳴らす（Play は自分のパソコンだけで鳴る）。
-- 段階の同期変数は全員に届くので、全員のパソコンで1回ずつ鳴る。
local function playGrowSound(newStage)
    if growSound == nil then
        return
    end
    growSound.SetPitch(1 + SOUND_PITCH_STEP * (newStage - 2))
    growSound.Play(SOUND_VOLUME, false) -- false：くり返さない（鳴り続けない）
end

-- ───── キラキラ（2回目）─────
local sparkles = {}
for i = 1, SPARKLE_COUNT do
    sparkles[i] = { t = vci.assets.GetTransform("Sparkle" .. i), start = nil }
    setScale(sparkles[i].t, 0) -- 書き出すときは見える大きさなので、読み込まれたらすぐ隠す
end

pcall(function()
    math.randomseed(math.floor(os.clock() * 100000))
end)

-- 新しい段階の木の大きさに合わせて、まわりにキラキラを出す
local function startSparkles(newStage)
    local h = STAGE_HEIGHTS[newStage]
    local now = os.clock()
    for i = 1, SPARKLE_COUNT do
        local s = sparkles[i]
        local angle = math.random() * 2 * math.pi
        local radius = 0.15 + h * (0.25 + 0.25 * math.random()) -- 木のまわり（葉っぱのあたり）
        s.x = math.cos(angle) * radius
        s.z = math.sin(angle) * radius
        s.y = h * (0.25 + 0.75 * math.random())
        s.rise = 0.08 + h * 0.08             -- 消えるまでに少しのぼる
        s.size = 0.035 + h * 0.012           -- 大きな木ほど、少し大きな粒
        s.start = now + math.random() * SPARKLE_MAX_DELAY
        s.t.SetLocalPosition(Vector3.__new(s.x, s.y, s.z))
        setScale(s.t, 0)
    end
end

local function updateSparkles(now)
    for i = 1, SPARKLE_COUNT do
        local s = sparkles[i]
        if s.start ~= nil and now >= s.start then
            local t = (now - s.start) / SPARKLE_LIFE
            if t >= 1 then
                s.start = nil
                setScale(s.t, 0)
            else
                -- ふわっと大きくなって、ゆっくり小さくなる（なめらかなので点滅にならない）
                setScale(s.t, s.size * math.sin(math.pi * t))
                s.t.SetLocalPosition(Vector3.__new(s.x, s.y + s.rise * t, s.z))
            end
        end
    end
end

-- ───── 木の段階の表示（自分のパソコンの中だけ）─────
local stage = normalizeStage(vci.state.Get(STAGE_KEY))
local growStart = nil   -- ぷるんが始まった時刻（動いていなければ nil）
local growFrom = 1      -- ぷるんの始まりの大きさ

-- 読み込まれたときは、今の段階をそのまま表示する
for i = 1, MAX_STAGE do
    setScale(stages[i], (i == stage) and 1 or 0)
end

local function showStage(newStage)
    if newStage == stage then
        return
    end
    local oldStage = stage
    stage = newStage
    for i = 1, MAX_STAGE do
        if i ~= stage then
            setScale(stages[i], 0)
        end
    end
    -- 前の姿と同じくらいの大きさから始めて、ぷるんと新しい大きさまで育つ
    growFrom = STAGE_HEIGHTS[oldStage] / STAGE_HEIGHTS[stage]
    growStart = os.clock()
    setScale(stages[stage], growFrom)

    -- 育ったとき（大きくなったとき）だけ、音とキラキラ
    if stage > oldStage then
        playGrowSound(stage)
        startSparkles(stage)
    end
end

vci.state.Bind(STAGE_KEY, function(newValue)
    showStage(normalizeStage(newValue))
end)

-- ───── 実（3回目）─────
-- 実の状態：0 = まだなっていない／1 = 緑／2 = 熟した／3 = もがれた（木から離れている）
local FRUIT_NONE, FRUIT_GREEN, FRUIT_RIPE, FRUIT_PICKED = 0, 1, 2, 3
local FRUIT_COUNT = 5                 -- 実の数（Day03GrowingTreeBuilder.cs の FruitCount と同じ）
local FRUIT_WATER_SECONDS = 10.0      -- 実が1歩進む（もがれた→緑、緑→熟す）のに必要な水やりの時間（秒）
local FRUIT_GREEN_COLOR = Color.__new(0.42, 0.80, 0.48, 1) -- 緑の実（Builder の FruitGreen と同じ）
local RIPE_COLORS = {                 -- 熟した色（パステル寄り）
    Color.__new(1.00, 0.55, 0.60, 1), -- 赤
    Color.__new(0.55, 0.72, 1.00, 1), -- 青
    Color.__new(1.00, 0.90, 0.50, 1), -- 黄
    Color.__new(1.00, 0.70, 0.45, 1), -- 橙
    Color.__new(0.78, 0.60, 0.98, 1), -- 紫
}
local RIPEN_SECONDS = 2.0             -- 熟すときに色を変えるのにかける時間（秒）。ぱっと変えない
local FRUIT_POP_SECONDS = 0.6         -- 実がぽこっとなるのにかける時間（秒）
local FRUIT_POP_DELAY = 0.7           -- 大きな木になってから実がなるまでの待ち時間（秒）
local GEM_SCALE = { x = 0.045, y = 0.05, z = 0.045 } -- 宝石の大きさ（Builder の Gem と同じ）

-- 実がなる場所（木の根元からの位置）。段階5の枝先の、葉っぱのかたまりの下。
-- Day03GrowingTreeBuilder.cs の BuildStage5 と同じ計算
local fruitSlots = {}
for i = 1, FRUIT_COUNT do
    local k = i - 1
    local theta = math.rad(72 * k + 10)
    local dx, dz = math.sin(theta), math.cos(theta)
    local reach = 0.85 + 0.05 * (k % 2) + 0.05
    fruitSlots[i] = { x = dx * reach, y = 1.85 + 0.04 * k - 0.42, z = dz * reach }
end

local function fruitKey(i) return "fruit" .. i end
local function fruitColorKey(i) return "fruitColor" .. i end
local function fruitHeldKey(i) return "fruitHeld" .. i end

local function normalizeFruitState(value)
    if value == FRUIT_GREEN or value == FRUIT_RIPE or value == FRUIT_PICKED then
        return value
    end
    return FRUIT_NONE
end

local function ripeColorOf(i)
    local c = vci.state.Get(fruitColorKey(i))
    if type(c) ~= "number" then
        return RIPE_COLORS[1]
    end
    c = math.floor(c)
    if c < 1 or c > #RIPE_COLORS then
        return RIPE_COLORS[1]
    end
    return RIPE_COLORS[c]
end

local fruits = {}

local function setGemScale(f, k)
    f.gem.SetLocalScale(Vector3.__new(GEM_SCALE.x * k, GEM_SCALE.y * k, GEM_SCALE.z * k))
end

local function setFruitColor(f, color)
    f.color = color
    vci.assets.material.SetColor(f.material, color)
end

-- 実の見た目を、状態に合わせて変える（animate = false のときは、すぐにその姿にする）
local function applyFruitState(i, newState, animate)
    local f = fruits[i]
    local old = f.state
    f.state = newState
    local now = os.clock()

    -- 熟した実と、もいで浮かべた実だけ、引き寄せで取れるようにする（背の低いアバターでも収穫できるように）。
    -- SetAttractable はそのパソコンの中の設定なので、実の状態を受け取った全員のパソコンでそれぞれ設定する
    f.t.SetAttractable(newState == FRUIT_RIPE or newState == FRUIT_PICKED)

    if newState == FRUIT_NONE then
        f.popStart = nil
        f.colorStart = nil
        setGemScale(f, 0)
        return
    end

    if newState == FRUIT_GREEN then
        setFruitColor(f, FRUIT_GREEN_COLOR)
        f.colorStart = nil
        if animate and old ~= FRUIT_GREEN then
            -- ぽこっとなる（大きな木になったときは、木が育ちきるのを少し待つ）
            f.popStart = now + ((old == FRUIT_NONE) and FRUIT_POP_DELAY or 0)
            setGemScale(f, 0)
        else
            f.popStart = nil
            setGemScale(f, 1)
        end
        return
    end

    -- 熟した・もがれた：熟した色にする
    f.popStart = nil
    setGemScale(f, 1)
    local target = ripeColorOf(i)
    if animate and newState == FRUIT_RIPE and old == FRUIT_GREEN then
        f.colorFrom = f.color   -- 今の色から、ゆっくり熟した色へ
        f.colorTo = target
        f.colorStart = now
    else
        f.colorStart = nil
        setFruitColor(f, target)
    end
end

for i = 1, FRUIT_COUNT do
    local f = {
        t = vci.assets.GetTransform("Fruit" .. i),
        gem = vci.assets.GetTransform("Gem" .. i),
        material = "FruitMaterial" .. i,
        state = FRUIT_NONE,
        color = FRUIT_GREEN_COLOR,
    }
    fruits[i] = f
    -- 読み込まれたときは、今の状態をそのまま表示する
    applyFruitState(i, normalizeFruitState(vci.state.Get(fruitKey(i))), false)

    vci.state.Bind(fruitKey(i), function(newValue)
        local s = normalizeFruitState(newValue)
        if s ~= fruits[i].state then
            applyFruitState(i, s, true)
        end
    end)
    vci.state.Bind(fruitColorKey(i), function(newValue)
        -- 色の番号があとから届いたときも、正しい熟した色にする
        local fr = fruits[i]
        if fr.state == FRUIT_RIPE or fr.state == FRUIT_PICKED then
            if fr.colorStart ~= nil then
                fr.colorTo = ripeColorOf(i)
            else
                setFruitColor(fr, ripeColorOf(i))
            end
        end
    end)
end

local function isFruitHeld(i)
    return vci.state.Get(fruitHeldKey(i)) == true
end

-- 実の状態を変えて、全員に知らせる（自分のパソコンにもすぐ反映する）
local function setFruitState(i, newState)
    vci.state.Set(fruitKey(i), newState)
    applyFruitState(i, newState, true)
end

-- 大きな木になったとき：全部の実を緑にする
local function growGreenFruits()
    for i = 1, FRUIT_COUNT do
        if fruits[i].state == FRUIT_NONE then
            setFruitState(i, FRUIT_GREEN)
        end
    end
end

-- 水やりで進められる実があるか（緑の実、または手に持たれていない、もがれた実）
local function canAdvanceFruits()
    for i = 1, FRUIT_COUNT do
        local s = fruits[i].state
        if s == FRUIT_GREEN or (s == FRUIT_PICKED and not isFruitHeld(i)) then
            return true
        end
    end
    return false
end

-- 水やり1回分：緑の実は熟す、もがれた実（手に持たれていないもの）は木に戻って緑になる
local function advanceFruits()
    for i = 1, FRUIT_COUNT do
        local s = fruits[i].state
        if s == FRUIT_GREEN then
            vci.state.Set(fruitColorKey(i), math.random(1, #RIPE_COLORS)) -- 色を先に決めてから熟す
            setFruitState(i, FRUIT_RIPE)
        elseif s == FRUIT_PICKED and not isFruitHeld(i) then
            setFruitState(i, FRUIT_GREEN)
        end
    end
end

-- 実の名前（"Fruit3" など）から番号を取り出す。実でなければ nil
local function fruitIndexOf(subItemName)
    local n = string.match(subItemName, "^Fruit(%d+)$")
    if n == nil then
        return nil
    end
    n = tonumber(n)
    if n < 1 or n > FRUIT_COUNT then
        return nil
    end
    return n
end

-- 実をつかんだとき（つかんだ人のパソコンで実行される）
local function onGrabFruit(i)
    local s = fruits[i].state
    if s == FRUIT_RIPE then
        setFruitState(i, FRUIT_PICKED) -- 熟した実をもいだ
        vci.state.Set(fruitHeldKey(i), true)
    elseif s == FRUIT_PICKED then
        vci.state.Set(fruitHeldKey(i), true)
    else
        fruits[i].t.ForceUngrab() -- 緑の実・まだなっていない実は持てない（すぐ手から離れる）
    end
end

local function onUngrabFruit(i)
    vci.state.Set(fruitHeldKey(i), false) -- 手を離した実は、その場に浮かぶ
end

-- 木の根元からの位置を、世界の位置にする（木は出したときの向きのまま）
local function treeLocalToWorld(x, y, z)
    local p = tree.GetPosition()
    local r = tree.GetNormalizedRight()
    local u = tree.GetNormalizedUp()
    local fw = tree.GetNormalizedForward()
    return Vector3.__new(
        p.x + r.x * x + u.x * y + fw.x * z,
        p.y + r.y * x + u.y * y + fw.y * z,
        p.z + r.z * x + u.z * y + fw.z * z)
end

local function updateFruits(now)
    local treeRotation = nil
    for i = 1, FRUIT_COUNT do
        local f = fruits[i]

        -- 木についている実は、その実の所有権を持つ人が、枝先の下に置き直す（位置は全員に届く）
        if f.state ~= FRUIT_PICKED and f.t.IsMine then
            local slot = fruitSlots[i]
            f.t.SetPosition(treeLocalToWorld(slot.x, slot.y, slot.z))
            if treeRotation == nil then
                treeRotation = tree.GetRotation()
            end
            f.t.SetRotation(treeRotation)
        end

        -- ぽこっとなる
        if f.popStart ~= nil and now >= f.popStart then
            local t = (now - f.popStart) / FRUIT_POP_SECONDS
            if t >= 1 then
                t = 1
                f.popStart = nil
            end
            setGemScale(f, easeOutBack(t))
        end

        -- ゆっくり熟す
        if f.colorStart ~= nil then
            local t = (now - f.colorStart) / RIPEN_SECONDS
            if t >= 1 then
                t = 1
                f.colorStart = nil
            end
            setFruitColor(f, Color.Lerp(f.colorFrom, f.colorTo, t))
        end
    end
end

-- ───── 水やり ─────
local iAmWatering = false        -- 自分が水やりしているか
local isWatering = vci.state.Get(WATERING_KEY) == true -- 誰かが水やりしているか（水の粒を見せるか）
local water = normalizeWater(vci.state.Get(WATER_KEY)) -- 今の段階でたまった水の量（0〜1）
local lastWaterSync = 0

vci.state.Bind(WATERING_KEY, function(newValue)
    isWatering = (newValue == true)
end)

vci.state.Bind(WATER_KEY, function(newValue)
    if not iAmWatering then
        water = normalizeWater(newValue) -- 自分が水やりしていないときは、みんなの値に合わせる
    end
end)

local function setWatering(value)
    if iAmWatering == value then
        return
    end
    iAmWatering = value
    isWatering = value
    vci.state.Set(WATERING_KEY, value)
    if value then
        water = normalizeWater(vci.state.Get(WATER_KEY)) -- ほかの人がためた水から続ける
    else
        vci.state.Set(WATER_KEY, water) -- やめたときに、たまった量を残す
    end
end

-- じょうろを持ったまま「使う」ボタンを押したとき（押している間、水が出る）
function onUse(subItemName)
    if subItemName == "WateringCan" then
        setWatering(true)
    end
end

-- ボタンをはなしたとき
function onUnuse(subItemName)
    if subItemName == "WateringCan" then
        setWatering(false)
    end
end

-- 何かをつかんだとき（つかんだ人のパソコンで実行される）
function onGrab(subItemName)
    local i = fruitIndexOf(subItemName)
    if i ~= nil then
        onGrabFruit(i)
    end
end

-- 手をはなしたとき：じょうろなら水を止める。実なら、その場に浮かばせる
function onUngrab(subItemName)
    if subItemName == "WateringCan" then
        setWatering(false)
        return
    end
    local i = fruitIndexOf(subItemName)
    if i ~= nil then
        onUngrabFruit(i)
    end
end

-- じょうろの注ぎ口が、木の根元から横に 2m 以内か
local function isNearTree()
    local a = spoutTip.GetPosition()
    local b = tree.GetPosition()
    local dx = a.x - b.x
    local dz = a.z - b.z
    return dx * dx + dz * dz <= NEAR_DISTANCE * NEAR_DISTANCE
end

-- 自分が水やりしているときだけ、水をためる
local function updateWater(now, dt)
    if not iAmWatering then
        return
    end
    if stage >= MAX_STAGE and not canAdvanceFruits() then
        return -- 大きな木で、実が全部熟しているときは、水をあげても何も起きない
    end
    if not isNearTree() then
        return -- 遠くでは、水の粒は出るけれど育たない
    end

    if stage < MAX_STAGE then
        water = water + dt / STAGE_WATER_SECONDS
    else
        water = water + dt / FRUIT_WATER_SECONDS
    end

    if water >= 1 then
        water = 0
        vci.state.Set(WATER_KEY, 0)
        lastWaterSync = now
        if stage < MAX_STAGE then
            local nextStage = stage + 1
            vci.state.Set(STAGE_KEY, nextStage)
            showStage(nextStage)
            if nextStage == MAX_STAGE then
                growGreenFruits() -- 大きな木になったら、緑の実がなる
            end
        else
            advanceFruits() -- 緑の実は熟し、もがれた実は木に戻って緑になる
        end
        return
    end

    if now - lastWaterSync >= WATER_SYNC_INTERVAL then
        lastWaterSync = now
        vci.state.Set(WATER_KEY, water)
    end
end

-- ───── 水の粒の表示 ─────
local dropsVisible = false
local dropTime = 0

local function hideDrops()
    for i = 1, DROP_COUNT do
        setScale(drops[i], 0)
    end
end
hideDrops()

local function updateDrops(dt)
    if not isWatering then
        if dropsVisible then
            dropsVisible = false
            hideDrops()
        end
        return
    end
    dropsVisible = true
    dropTime = dropTime + dt

    local tip = spoutTip.GetPosition()
    for i = 1, DROP_COUNT do
        -- 粒ごとに落ちるタイミングをずらす（0〜1 をくり返す）
        local phase = (dropTime / DROP_PERIOD + (i - 1) / DROP_COUNT) % 1
        local spread = 0.4 + phase          -- 下に行くほど少し広がる
        local fall = DROP_FALL * phase * phase -- 下に行くほど速く落ちる
        local o = dropOffsets[i]
        drops[i].SetPosition(Vector3.__new(tip.x + o.x * spread, tip.y - fall, tip.z + o.z * spread))
        -- 落ちきる前に小さくなって消える（ぱっと消えない）
        local size = DROP_SIZE
        if phase > 0.8 then
            size = DROP_SIZE * (1 - phase) / 0.2
        end
        setScale(drops[i], size)
    end
end

-- ───── 毎フレーム（全員のパソコンで）─────
local lastTime = os.clock()

function updateAll()
    local now = os.clock()
    local dt = now - lastTime
    lastTime = now
    if dt < 0 or dt > 0.5 then
        dt = 0 -- 時間が飛んだときは、急に動かない
    end

    updateWater(now, dt)
    updateDrops(dt)
    updateSparkles(now)
    updateFruits(now)

    -- ぷるんと育つ
    if growStart ~= nil then
        local t = (now - growStart) / GROW_SECONDS
        if t >= 1 then
            t = 1
            growStart = nil
        end
        setScale(stages[stage], growFrom + (1 - growFrom) * easeOutBack(t))
    end
end
