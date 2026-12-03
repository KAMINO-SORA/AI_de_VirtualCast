-- Day04Check：「みんなでそだつ木」を作る前に、公式資料でわからなかったことを確かめる VCI
-- 仕様：docs/specs/shared-tree.md「5-4. 作る前に確かめること」「0回目」
--
-- 結果は、板の上の6つのランプの色で見せる（ItemConsole にも print で出す）。
--   灰色：まだ確かめていない
--   黄色：途中。または、もう一度入り直すなどしないとわからない
--   緑  ：OK
--   赤  ：だめ
-- ランプは左から 1〜6。ランプの下の白い点の数が、番号。
--   1：同じ人のIDが、次に入ったときも同じか
--   2：今の日時がとれるか
--   3：同じルームなら、ルームの目印（ルームキー）がいつも同じか
--   4：全員が出たあとも、置いたVCIがルームに残るか
--   5：たくさんの記録（300件）をまとめて読めるか
--   6：ほかの人が、自分のVCI（別のルームに出したもの）で残した記録が見えるか
--   （ここから v0.2 で追加。木の持ち主が入れかわる不具合の原因を調べる）
--   7：このパソコンが「VCIの持ち主」か（緑＝そう、黄＝ちがう）
--   8：このパソコンで update() が最初に動いた瞬間に、「名乗り」が見えたか
--      （緑＝見えた、赤＝空だった、灰＝update() が動かなかった＝VCIの持ち主ではない）
--   9：読み込まれてから10秒たったあと、「名乗り」が見えるか（ずっと見張って色を変える）
--      （緑＝ほかの人の名乗り、黄＝自分の名乗り、赤＝名乗りがない）
-- 色は、それぞれのパソコンで別々に決める（見ている人ごとの結果）。
--
-- 部品：
--   CheckWrite（ピンクの箱）    ：つかんで「使う」→ 練習用のデータを300件保存し、終わったらまとめて読む（ランプ5）
--   CheckClear（ラベンダーの箱）：つかんで「使う」→ 練習用のデータを300件消す
--   CheckMark（水色の箱）       ：つかんで「使う」→ 「これは私が置いた」という名乗りを vci.state に入れる
--                                 （自動では入れない。木のプログラムのように、勝手に上書きしないため）

local BULK_COUNT = 300          -- 練習用データの件数（木では約490人×2件を予定）
local BULK_PER_SECOND = 20      -- 1秒に何件ずつ送るか
local BULK_TAG = "bulk"
local VISIT_TAG = "visit"

-- ───────────── ランプ ─────────────

local GRAY, YELLOW, GREEN, RED = "gray", "yellow", "green", "red"
local LAMP_COLORS = {
    gray = Color.__new(0.55, 0.55, 0.55, 1),
    yellow = Color.__new(1.00, 0.85, 0.20, 1),
    green = Color.__new(0.25, 0.85, 0.35, 1),
    red = Color.__new(0.95, 0.25, 0.25, 1),
}
local LAMP_WORDS = { gray = "まだ", yellow = "途中", green = "OK", red = "だめ" }

local function setLamp(n, state, why)
    -- その人の画面だけで変える（_ALL_ を使わない）
    vci.assets.material.SetColor("Lamp" .. n .. "Material", LAMP_COLORS[state])
    print("[Day04Check] ランプ" .. n .. "：" .. LAMP_WORDS[state] .. "　" .. (why or ""))
end

for n = 1, 9 do setLamp(n, GRAY, "") end

-- ───────────── 小さな道具 ─────────────

local function log(text)
    print("[Day04Check] " .. text)
end

local function safe(name, fn)
    local ok, result = pcall(fn)
    if not ok then
        log(name .. "：エラー " .. tostring(result))
        return nil
    end
    return result
end

local function dateText(t)
    if type(t) ~= "number" then return "（時刻なし）" end
    local s = safe("os.date", function() return os.date("!%Y-%m-%d %H:%M:%S", t + 9 * 3600) end)
    if s == nil then return tostring(t) end
    return s .. "（日本時間）"
end

-- ルームキーをそのまま保存しないように、計算で別の文字に変える（仕様書 5-1）
local function hashText(text)
    local h = 5381
    for i = 1, #text do
        h = (h * 33 + string.byte(text, i)) % 4294967296
    end
    return string.format("%08x", math.floor(h))
end

local function resultText(result)
    if result == nil then return "結果なし" end
    if result.isSuccess then return "成功" end
    return "失敗 " .. tostring(result.errorType) .. " " .. tostring(result.errorMessage)
end

-- 保存する文字の形：名前|時刻|ルームの目印（名前の中の | は / にかえる）
local function packVisit(name, t, room)
    return string.gsub(tostring(name), "|", "/") .. "|" .. tostring(t) .. "|" .. tostring(room)
end

local function unpackVisit(text)
    local name, t, room = string.match(tostring(text), "^(.*)|([^|]*)|([^|]*)$")
    return name, tonumber(t), room
end

-- ───────────── ランプ2：今の日時 ─────────────

local t0 = safe("os.time", function() return os.time() end)
if type(t0) == "number" and t0 > 1700000000 and t0 < 4000000000 then
    setLamp(2, GREEN, "os.time() = " .. tostring(t0) .. " → " .. dateText(t0))
else
    setLamp(2, RED, "os.time() = " .. tostring(t0))
    t0 = nil
end

-- ───────────── 自分とルーム ─────────────

local me = safe("GetLocalPlayer", function() return vci.vc.room.GetLocalPlayer() end)
local myId, myName = nil, nil
if me ~= nil then
    myId = safe("GetId", function() return me.GetId() end)
    myName = safe("GetName", function() return me.GetName() end)
    log("あなたの名前 = " .. tostring(myName) .. "、ID = " .. tostring(myId)
        .. "、種類 = " .. tostring(safe("GetUserType", function() return me.GetUserType() end))
        .. "、オーナー = " .. tostring(safe("IsRoomOwner", function() return me.IsRoomOwner() end)))
end

local roomKey = safe("GetRoomKey", function() return vci.vc.room.GetRoomKey() end)
local roomMark = nil
if roomKey ~= nil and tostring(roomKey) ~= "" then
    roomMark = hashText(tostring(roomKey))
    log("ルームの目印 = " .. roomMark)
else
    setLamp(3, RED, "ルームキーがとれません")
end

-- ───────────── ランプ1・3・6：前に来たときの記録とくらべる ─────────────

local function checkVisitors()
    vci.storage.GetValuesFromTag(VISIT_TAG, function(result, list)
        log("来た人の一覧の読み込み：" .. resultText(result))
        if list == nil then return end
        local others = 0
        local sameNameOtherId = false
        for _, kv in ipairs(list) do
            local name, t, room = unpackVisit(kv.value)
            log("  " .. tostring(kv.key) .. "：" .. tostring(name) .. " / " .. dateText(t) .. " / " .. tostring(room))
            if kv.key ~= "v" .. tostring(myId) then
                if name == tostring(myName) then
                    sameNameOtherId = true
                else
                    others = others + 1
                end
            end
        end
        -- 同じ名前なのに、ちがう ID の記録がある → ID が変わった
        if sameNameOtherId then
            setLamp(1, RED, "同じ名前で、ちがうIDの記録があります")
        end
        if others > 0 then
            setLamp(6, GREEN, "ほかの人の記録が " .. others .. " 件見えます")
        else
            setLamp(6, YELLOW, "ほかの人の記録はまだありません")
        end
    end)
end

if myId ~= nil and myName ~= nil then
    local key = "v" .. tostring(myId)
    setLamp(1, YELLOW, "前の記録を読んでいます")
    vci.storage.Get(key, function(result, value)
        local hasPrev = result ~= nil and result.isSuccess and value ~= nil
        if hasPrev then
            local _, prevT, prevRoom = unpackVisit(value)
            setLamp(1, GREEN, "このIDの前の記録があります（" .. dateText(prevT) .. "）")
            if roomMark ~= nil then
                if prevRoom == roomMark then
                    setLamp(3, GREEN, "前と同じ目印です")
                else
                    -- 同じルームに入り直したのに目印がちがう → ルームキーが変わる
                    setLamp(3, RED, "前の目印 " .. tostring(prevRoom) .. " と、今の目印 " .. roomMark .. " がちがいます")
                end
            end
        else
            setLamp(1, YELLOW, "はじめての記録です。入り直すとわかります（" .. resultText(result) .. "）")
            if roomMark ~= nil then setLamp(3, YELLOW, "入り直すとわかります") end
        end
        vci.storage.SetWithTag(key, packVisit(myName, t0, roomMark), VISIT_TAG, function(r)
            log("来た記録の保存：" .. resultText(r))
            if r == nil or not r.isSuccess then
                setLamp(6, RED, "保存できません：" .. resultText(r))
                return
            end
            checkVisitors()
        end)
    end)
else
    setLamp(1, RED, "名前かIDがとれません（スタジオかゲストかもしれません）")
    setLamp(6, RED, "名前かIDがとれません")
end

-- ───────────── ランプ4：置いたままのVCIが残るか ─────────────
-- 最初に置いた時刻を vci.state に入れておく。読み込まれてから少し待って（同期を待つため）、
-- 自分が来る前から置かれていたなら OK。

local stateReady = false
local loadedAtClock = os.clock()
local lamp4Done = false

-- ───────────── ランプ7・8・9：名乗りが残るか（v0.2）─────────────
-- 名乗りは vci.state の "markId"（ID）と "markName"（名前）に入れる。

local MARK_MESSAGE = "Day04Check.mark"

local function markText()
    return tostring(vci.state.Get("markName")) .. "（" .. tostring(vci.state.Get("markId")) .. "）"
end

function update()
    -- VCI 全体の持ち主のパソコンだけで動く
    if not stateReady then
        stateReady = true
        -- ランプ8：最初に動いた瞬間に、名乗りが見えるか（名乗りには何も書きこまない）
        local after = string.format("%.1f", os.clock() - loadedAtClock)
        if vci.state.Get("markId") ~= nil then
            setLamp(8, GREEN, "最初の update()（読み込みから " .. after .. " 秒）で名乗りが見えました：" .. markText())
        else
            setLamp(8, RED, "最初の update()（読み込みから " .. after .. " 秒）では名乗りが空でした")
        end
        if vci.state.Get("placedAt") == nil then
            vci.state.Set("placedAt", os.time())
        end
    end
end

-- 名乗りの箱を使った人から届く。VCIの持ち主のパソコンだけが vci.state に書く
vci.message.On(MARK_MESSAGE, function(sender, name, message)
    if not vci.assets.IsMine then return end
    local id, who = string.match(tostring(message), "^([^|]*)|(.*)$")
    if id == nil or id == "" then return end
    vci.state.Set("markId", id)
    vci.state.Set("markName", who)
    log("名乗りを入れました：" .. tostring(who) .. "（" .. tostring(id) .. "）")
end)

local lastLamp7, lastLamp9 = nil, nil
local lastWatchSec = -1

local function watchMark()
    local sec = math.floor(os.clock())
    if sec == lastWatchSec then return end
    lastWatchSec = sec
    local elapsed = os.clock() - loadedAtClock

    -- ランプ7：このパソコンが VCI の持ち主か（変わったら色を変える）
    local mine = vci.assets.IsMine and true or false
    if mine ~= lastLamp7 then
        lastLamp7 = mine
        if mine then
            setLamp(7, GREEN, "このパソコンが VCI の持ち主です")
        else
            setLamp(7, YELLOW, "このパソコンは VCI の持ち主ではありません")
        end
    end

    -- ランプ9：10秒たってから、名乗りが見えるかを見張る
    if elapsed < 10 then return end
    local id = vci.state.Get("markId")
    local now9
    if id == nil then
        now9 = RED
    elseif tostring(id) == tostring(myId) then
        now9 = YELLOW
    else
        now9 = GREEN
    end
    if now9 ~= lastLamp9 then
        lastLamp9 = now9
        local why = "読み込みから " .. math.floor(elapsed) .. " 秒："
        if now9 == RED then
            setLamp(9, RED, why .. "名乗りがありません")
        elseif now9 == YELLOW then
            setLamp(9, YELLOW, why .. "自分の名乗りです " .. markText())
        else
            setLamp(9, GREEN, why .. "ほかの人の名乗りです " .. markText())
        end
    end
end

local function checkLamp4()
    local placedAt = vci.state.Get("placedAt")
    if type(placedAt) == "number" and type(t0) == "number" and placedAt < t0 - 5 then
        setLamp(4, GREEN, "前から置かれていました（置いた時刻 " .. dateText(placedAt) .. "）")
    else
        setLamp(4, YELLOW, "新しく置かれました。全員が出てから入り直すとわかります")
    end
end

-- ───────────── ランプ5：たくさん保存して、まとめて読む ─────────────

local job = nil
local filler = string.rep("x", 900)  -- 1件 約900文字（木の記録の大きさに近づける）

local function readBulk()
    local started = os.clock()
    vci.storage.GetValuesFromTag(BULK_TAG, function(result, list)
        local n, bytes = 0, 0
        if list ~= nil then
            for _, kv in ipairs(list) do
                n = n + 1
                bytes = bytes + #tostring(kv.value)
            end
        end
        local why = resultText(result) .. "、" .. n .. " 件、約" .. math.floor(bytes / 1024)
            .. "KB、約" .. math.floor(os.clock() - started) .. "秒"
        if result ~= nil and result.isSuccess and n >= BULK_COUNT then
            setLamp(5, GREEN, why)
        else
            setLamp(5, RED, why)
        end
    end)
end

local function startJob(kind)
    if job ~= nil then
        log("まだ前の作業が終わっていません（" .. job.done .. "/" .. BULK_COUNT .. "）")
        return
    end
    job = { kind = kind, next = 1, done = 0, ok = 0, ng = 0, startedAt = os.clock(), lastSend = -1, firstError = nil }
    if kind == "write" then
        setLamp(5, YELLOW, "保存しています（" .. BULK_COUNT .. "件）")
    else
        log("練習用データを消しています（" .. BULK_COUNT .. "件）")
    end
end

local function onJobResult(result)
    if job == nil then return end
    job.done = job.done + 1
    if result ~= nil and result.isSuccess then
        job.ok = job.ok + 1
    else
        job.ng = job.ng + 1
        if job.firstError == nil then job.firstError = resultText(result) end
    end
    if job.done >= BULK_COUNT then
        local kind = job.kind
        local summary = "成功 " .. job.ok .. "、失敗 " .. job.ng .. "、約" .. math.floor(os.clock() - job.startedAt) .. "秒"
            .. (job.firstError and ("、最初の失敗：" .. job.firstError) or "")
        local allOk = job.ng == 0
        job = nil
        if kind == "write" then
            if allOk then
                log("保存が終わりました：" .. summary .. "。まとめて読みます")
                readBulk()
            else
                setLamp(5, RED, "保存で失敗しました：" .. summary)
            end
        else
            log("消し終わりました：" .. summary)
            setLamp(5, GRAY, "練習用データを消しました")
        end
    end
end

function updateAll()
    watchMark()

    -- ランプ4：読み込まれてから3秒待って確かめる
    if not lamp4Done and os.clock() - loadedAtClock > 3 then
        lamp4Done = true
        checkLamp4()
    end

    if job == nil then return end
    local sec = math.floor(os.clock())
    if sec == job.lastSend then return end
    job.lastSend = sec
    local last = math.min(job.next + BULK_PER_SECOND - 1, BULK_COUNT)
    for i = job.next, last do
        local key = "b" .. i
        if job.kind == "write" then
            vci.storage.SetWithTag(key, tostring(i) .. ":" .. filler, BULK_TAG, onJobResult)
        else
            vci.storage.Delete(key, onJobResult)
        end
    end
    job.next = last + 1
end

-- つかんで「使う」を押したとき（押した人のパソコンで動く）
function onUse(name)
    if name == "CheckWrite" then
        startJob("write")
    elseif name == "CheckClear" then
        startJob("clear")
    elseif name == "CheckMark" then
        if myId == nil or myName == nil then
            log("名前かIDがとれないので、名乗れません")
            return
        end
        vci.message.Emit(MARK_MESSAGE, tostring(myId) .. "|" .. tostring(myName))
        log("名乗りを送りました")
    end
end
