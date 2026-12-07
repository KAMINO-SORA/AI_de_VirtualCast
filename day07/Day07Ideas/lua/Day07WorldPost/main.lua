-- Day07WorldPost（世界ポスト）
-- スタンプを持って「使う」と色が変わる（6色）。スタンプをポストの上の口に入れると：
--   1. じぶんのスタンプの色を VCIストレージに保存する（1人1枚。入れ直すと新しい色になる）
--   2. ほかの人が入れたスタンプ（新しいほうから30枚）の中から1枚をえらび、その色のスタンプが台に届く
-- ランプ：灰＝まだ／黄＝届くのを待っている／緑＝届いた／赤＝だれのスタンプもなかった・保存できなかった
-- VCIストレージはルーム専用。スタジオでは、入れるとランプが赤になる。
--
-- 保存：key = "s" + プレイヤーID、値 = "色の番号;時刻"、タグ = "post"
-- 同期変数：stampColor（手元のスタンプの色）、status（ランプ 0〜3）、got（届いた色。0＝まだ）

local PICK_FROM = 30     -- 新しいほうから何枚の中からえらぶか
local POST_GAP = 3       -- 続けて入れられない間（秒）

local COLORS = {
    Color.__new(1.00, 0.55, 0.65, 1), -- ピンク
    Color.__new(1.00, 0.72, 0.40, 1), -- オレンジ
    Color.__new(1.00, 0.92, 0.45, 1), -- 黄
    Color.__new(0.50, 0.85, 0.55, 1), -- 緑
    Color.__new(0.50, 0.70, 1.00, 1), -- 青
    Color.__new(0.75, 0.60, 1.00, 1), -- むらさき
}
local GRAY = Color.__new(0.50, 0.50, 0.50, 1)
local LAMP = {
    [0] = Color.__new(0.55, 0.55, 0.55, 1), -- 灰：まだ
    [1] = Color.__new(1.00, 0.85, 0.30, 1), -- 黄：待っている
    [2] = Color.__new(0.40, 0.85, 0.45, 1), -- 緑：届いた
    [3] = Color.__new(0.95, 0.40, 0.40, 1), -- 赤：だめだった
}

local stamp = vci.assets.GetTransform("Stamp")
local stampHome = vci.assets.GetTransform("StampHome")

local function firstSource(name)
    local s = vci.assets.GetTransform(name).GetAudioSources()
    if s ~= nil and s[1] ~= nil then return s[1] end
    return nil
end
local pip = firstSource("PipSound")
local chime = firstSource("ChimeSound")

pcall(function() math.randomseed(math.floor(os.time())) end)

local function num(v) if type(v) == "number" then return v end return 0 end
local function colorIndex(v)
    local n = math.floor(num(v))
    if n < 1 or n > #COLORS then return 1 end
    return n
end

local myId = nil
pcall(function() myId = vci.vc.room.GetLocalPlayer().GetId() end)

-- ───── 色を変える ─────
function onUse(item)
    if item ~= "Stamp" then return end
    local c = colorIndex(vci.state.Get("stampColor")) % #COLORS + 1
    vci.state.Set("stampColor", c)
end

-- ───── ポストに入れる（スタンプの持ち主のパソコン）─────
local lastPost = -100
local busy = false

local function receive()
    local ok = pcall(function()
        vci.storage.GetValuesFromTag("post", function(result, list)
            busy = false
            if result == nil or not result.isSuccess or list == nil then
                vci.state.Set("status", 3)
                return
            end
            local mine = "s" .. tostring(myId)
            local candidates = {}
            for _, kv in ipairs(list) do -- 新しい順に届く
                if tostring(kv.key) ~= mine then
                    local c = tonumber(string.match(tostring(kv.value), "^(%d+);"))
                    if c ~= nil and c >= 1 and c <= #COLORS then table.insert(candidates, c) end
                    if #candidates >= PICK_FROM then break end
                end
            end
            if #candidates == 0 then
                vci.state.Set("status", 3) -- まだ、ほかのだれも入れていない
                return
            end
            vci.state.Set("got", candidates[math.random(1, #candidates)])
            vci.state.Set("status", 2)
        end)
    end)
    if not ok then
        busy = false
        vci.state.Set("status", 3)
    end
end

local function post()
    local now = os.clock()
    if busy or now - lastPost < POST_GAP then return end
    lastPost = now

    -- スタンプは手からはなして、もとの場所にもどす
    stamp.ForceUngrab()
    stamp.SetPosition(stampHome.GetPosition())
    if pip ~= nil then pip.Play(0.5, false) end

    if myId == nil then
        vci.state.Set("status", 3) -- ルームでないので保存できない
        return
    end
    busy = true
    vci.state.Set("status", 1)
    local value = colorIndex(vci.state.Get("stampColor")) .. ";" .. string.format("%d", math.floor(os.time()))
    local ok = pcall(function()
        vci.storage.SetWithTag("s" .. myId, value, "post", function(result)
            if result ~= nil and result.isSuccess then
                receive()
            else
                busy = false
                vci.state.Set("status", 3)
            end
        end)
    end)
    if not ok then
        busy = false
        vci.state.Set("status", 3)
    end
end

function onTriggerEnter(item, other)
    if item == "Stamp" and string.find(tostring(other), "Slot", 1, true) then
        post()
    end
end

-- ───── 見た目と音（みんなのパソコン）─────
local shownColor, shownStatus, shownGot = nil, nil, nil

function updateAll()
    local c = colorIndex(vci.state.Get("stampColor"))
    if c ~= shownColor then
        shownColor = c
        vci.assets.material.SetColor("StampMat", COLORS[c])
    end
    local status = math.floor(num(vci.state.Get("status")))
    if status ~= shownStatus then
        if shownStatus ~= nil and status == 2 and chime ~= nil then chime.Play(0.5, false) end
        shownStatus = status
        vci.assets.material.SetColor("LampMat", LAMP[status] or LAMP[0])
    end
    local got = math.floor(num(vci.state.Get("got")))
    if got ~= shownGot then
        shownGot = got
        vci.assets.material.SetColor("ReceivedMat", (got >= 1 and got <= #COLORS) and COLORS[got] or GRAY)
    end
end
