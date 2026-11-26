-- Day01ShapeChange
-- 持ったまま USE するたびに、形が 立方体 → 球 → 円柱 → 立方体 … と変わる VCI。
--
-- しくみ：
--   ・今どの形かを「アイテム内同期変数」(vci.state) の "shapeIndex" に入れる。
--     この変数は一緒にいる全員に同期される。
--   ・USE した人（SubItem の所有権を持つ人）だけが onUse で番号を 1 つ進める。
--   ・全員のパソコンで動く updateAll が番号の変化に気づいたら、
--     その番号の形だけを表示し、ほかの形を非表示にする。
--     → だから、一緒にいる人にも同じ形が見える。

-- 形の順番（Unity の Hierarchy にあるオブジェクトの名前）
local SHAPE_NAMES = { "Cube", "Sphere", "Cylinder" }

-- アイテム内同期変数の名前
local STATE_KEY = "shapeIndex"

-- 形のオブジェクトを取っておく
local shapes = {}
for i, name in ipairs(SHAPE_NAMES) do
    shapes[i] = vci.assets.GetTransform(name)
end

-- 番号 index の形だけを表示する
local function showShape(index)
    for i, shape in ipairs(shapes) do
        shape.SetActive(i == index)
    end
end

-- 同期変数がまだ無いとき（最初）は 1 番（立方体）とみなす
local function getShapeIndex()
    local index = vci.state.Get(STATE_KEY)
    if type(index) ~= "number" or index < 1 or index > #SHAPE_NAMES then
        return 1
    end
    return index
end

-- いま表示している番号（この人のパソコンの中だけの値）
local shownIndex = getShapeIndex()
showShape(shownIndex)

-- 全員のパソコンで周期的に呼ばれる
function updateAll()
    local index = getShapeIndex()
    if index ~= shownIndex then
        shownIndex = index
        showShape(index)
    end
end

-- 持ったまま USE（トリガーを引く）したとき
function onUse(subItemName)
    local nextIndex = getShapeIndex() % #SHAPE_NAMES + 1
    vci.state.Set(STATE_KEY, nextIndex)
    print("形を変更: " .. SHAPE_NAMES[nextIndex])
end
