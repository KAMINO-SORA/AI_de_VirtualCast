-- Day10Gift：設置型ギフト「応援トロフィー」
-- 仕様：docs/specs/day10-gift.md
--
-- ・トロフィーを USE して名乗った人を、VCI ストレージに「応援してくれている人」として記録する（1人1つの key）
-- ・1つのトロフィーで最初に名乗った人が、そのトロフィーの持ち主になる。ほかの人は名乗れない（Day04SharedTree と同じ）
--   新しく出したトロフィーを名乗れるのは、今の「VCI の持ち主」（ふつうは出した人）だけ
--   持ち主は、ルームごとに VCI ストレージにも保存し、アイテムの更新で vci.state が消えたときは、位置で前の持ち主に戻す
-- ・配信者のルームでは、だれが置いたものでも「看板」の姿になり、名前と人数を出す
--   配信者のルーム ＝ 配信者が今いるルーム、または、前に「配信者がオーナー」と判定して覚えてあるルーム
-- ・配信者本人は、USE しても記録しない。人数にも入れない
--
-- ストレージを読む・書く、ルームを判定するのは、VCI 全体の所有者のパソコン（update）だけ。
-- 結果は vci.state に書き、全員のパソコン（updateAll）が見た目を変える。

-- ───────────── 設定（組み立てプログラムが、版ごとにこの3行を書きかえる）─────────────
local STREAMER_ID = "40d9596982b0050b"
local CHECK_MODE = false
local COUNT_STREAMER = false

-- ───────────── きまり ─────────────
local FAN_TAG = "fans"          -- 応援してくれている人の記録につけるタグ
local FAN_PREFIX = "f"          -- 記録の key："f" + プレイヤーの記号
local ROOM_PREFIX = "r"         -- 配信者のルームの key："r" + ルームキーの記号
local OWN_PREFIX = "o"          -- トロフィーの持ち主の key："o" + ルームキーの記号 + プレイヤーの記号（タグは "o" + ルームキーの記号）
local ASK_MESSAGE = "Day10Gift.ask"    -- 「このルームで、持ち主のいるトロフィーはどれ？」
local HERE_MESSAGE = "Day10Gift.here"  -- 「この人のトロフィーが置いてあります」（ask への返事）
local LOOK_DELAY = 3            -- 読みこんでから、前の持ち主をさがし始めるまで（秒）
local ASK_WAIT = 2              -- ask の返事を待つ時間（秒）
local MATCH_UNTIL = 20          -- 位置が合わないとき、読みこみから何秒まで、くらべなおすか
local MATCH_RETRY = 2           -- くらべなおす間隔（秒）
local RESTORE_RECENT = 300      -- 「少し前（5分）まで置いてあった」とみなす長さ（秒）
local RESTORE_DISTANCE = 0.3    -- 「位置が同じ」の近さ（m。横の位置だけでくらべる）
local HEARTBEAT = 60            -- 動かなくても「まだ置いてある」と保存する間隔（秒）
local SHOW_NAMES = 10           -- 看板に出す名前の数（新しい順）
local NAME_SHOW_CHARS = 8       -- 看板に出す名前の長さ（こえたら「…」）
local NAME_SAVE_CHARS = 40      -- 保存する名前の長さ
local JUDGE_INTERVAL = 5        -- ルームの判定（秒）
local READ_INTERVAL = 30        -- 看板の記録を読み直す（秒）
local RETRY_INTERVAL = 10       -- 失敗したときのやり直し（秒）
local WAIT_LIMIT = 40           -- 返事が来ないとき、あきらめてやり直すまで（秒）
local HIDE = Vector3.__new(0.0001, 0.0001, 0.0001) -- 隠す（当たり判定がある部品なので 0 にはしない）
local SHOW = Vector3.__new(1, 1, 1)

local function now() return os.clock() end

-- ───────────── 小さな道具 ─────────────

local function safe(fn)
    local ok, result = pcall(fn)
    if ok then return result end
    return nil
end

-- ID をくらべやすい形にする（英数字だけ・小文字・頭の 0 を取る）
-- Webページの ID と VR の中の ID で、頭の 0 の有無がちがっても同じとみなすため
local function normId(id)
    local s = string.lower(tostring(id or ""))
    s = string.gsub(s, "[^%w]", "")
    s = string.gsub(s, "^0+", "")
    return s
end

local STREAMER_NORM = normId(STREAMER_ID)

local function isStreamerId(id)
    local n = normId(id)
    return n ~= "" and n == STREAMER_NORM
end

-- 文字から8文字の記号（16進数）を作る（Day06 キットと同じ）
local function hash8(s)
    local h = 5381
    for i = 1, #s do h = (h * 33 + string.byte(s, i)) % 4294967296 end
    local hex, out = "0123456789abcdef", ""
    for _ = 1, 8 do
        local d = h % 16
        out = string.sub(hex, d + 1, d + 1) .. out
        h = math.floor(h / 16)
    end
    return out
end

-- プレイヤーの記号（key の一部。半角英数字だけ）
local function playerKey(id)
    local n = normId(id)
    if n == "" then n = hash8(tostring(id or "")) end
    if #n > 60 then n = string.sub(n, 1, 60) end
    return n
end

-- UTF-8 の文字ごとに分ける
local function utf8Chars(s)
    local t = {}
    for ch in string.gmatch(s, "[\1-\127\194-\244][\128-\191]*") do t[#t + 1] = ch end
    return t
end

local function cutChars(s, n, mark)
    local c = utf8Chars(s)
    if #c <= n then return table.concat(c) end
    if mark then return table.concat(c, "", 1, n - 1) .. "…" end
    return table.concat(c, "", 1, n)
end

-- 名前をきれいにする（改行・タブなどを空白に、前後の空白を取る）
local function cleanName(name)
    local s = tostring(name or "")
    s = string.gsub(s, "%c", " ")
    s = string.gsub(s, "^%s+", "")
    s = string.gsub(s, "%s+$", "")
    if s == "" then s = "（名前なし）" end
    return cutChars(s, NAME_SAVE_CHARS, false)
end

-- vci.state に、変わったときだけ書く
local function setState(key, value)
    if vci.state.Get(key) ~= value then vci.state.Set(key, value) end
end

local function isKeyNotFound(r)
    return r ~= nil and r.errorType == vci.storage.errorTypes.KeyNotFound
end

local function isTagNotFound(r)
    return r ~= nil and r.errorType == vci.storage.errorTypes.TagNotFound
end

-- ───────────── ルームかどうか・ルームの記号 ─────────────

local inRoom = safe(function() return vci.vc.GetSpaceType() == ExportVcSpaceType.Room end) == true
local roomHash = nil
if inRoom then
    local k = safe(function() return vci.vc.room.GetRoomKey() end)
    if k ~= nil and tostring(k) ~= "" then roomHash = hash8(tostring(k)) end
end

local function localPlayer()
    if not inRoom then return nil end
    return safe(function() return vci.vc.room.GetLocalPlayer() end)
end

local function allPlayers()
    if not inRoom then return {} end
    return safe(function() return vci.vc.room.GetAllPlayers() end) or {}
end

-- ───────────── 部品 ─────────────

local myKey = nil            -- このパソコンの人の記号
do
    local me = localPlayer()
    if me ~= nil then
        local id = safe(function() return me.GetId() end)
        if id ~= nil then myKey = playerKey(id) end
    end
end

local gift = vci.assets.GetTransform("Gift")
local trophyGroup = vci.assets.GetTransform("TrophyGroup")
local signGroup = vci.assets.GetTransform("SignGroup")
local hintTrophy = vci.assets.GetTransform("HintTrophyGroup")
local hintSign = vci.assets.GetTransform("HintSignGroup")

local function setTexts(base, text)
    vci.assets.SetText(base .. "Front", text)
    vci.assets.SetText(base .. "Back", text)
end

-- ───────────── ランプ（確かめ用の版だけ）─────────────

local GRAY, YELLOW, GREEN, RED = "gray", "yellow", "green", "red"
local LAMP_COLORS = {
    gray = Color.__new(0.55, 0.55, 0.55, 1),
    yellow = Color.__new(1.00, 0.85, 0.20, 1),
    green = Color.__new(0.25, 0.85, 0.35, 1),
    red = Color.__new(0.95, 0.25, 0.25, 1),
}
local lampNow = {}

local function setLamp(n, color)
    if not CHECK_MODE then return end
    if lampNow[n] == color then return end
    lampNow[n] = color
    vci.assets.material.SetColor("Lamp" .. n .. "Material", LAMP_COLORS[color]) -- そのパソコンだけ
end

-- ───────────── VCI 全体の所有者のパソコンの仕事（update）─────────────

local nextJudge = 0
local nextRequestCheck = 0
local roomLoad = "none"      -- none / busy / yes / no / fail（覚えてあるか）
local roomLoadAt = 0
local roomSave = "none"      -- none / busy / ok / fail（覚えさせたか）
local roomSaveAt = 0
local saving = {}            -- [記号] = 送った時刻
local retryAt = {}           -- [記号] = やり直してよい時刻
local reading = false
local readAt = 0
local nextRead = 0

local function startRoomLoad()
    roomLoad = "busy"
    roomLoadAt = now()
    vci.storage.Get(ROOM_PREFIX .. roomHash, function(r, v)
        if r ~= nil and r.isSuccess then roomLoad = "yes"
        elseif isKeyNotFound(r) then roomLoad = "no"
        else roomLoad = "fail"; roomLoadAt = now() end
    end)
end

local function startRoomSave()
    roomSave = "busy"
    roomSaveAt = now()
    vci.storage.Set(ROOM_PREFIX .. roomHash, "1", function(r)
        if r ~= nil and r.isSuccess then
            roomSave = "ok"
            roomLoad = "yes"
        else
            roomSave = "fail"
            roomSaveAt = now()
        end
    end)
end

-- 名乗りを保存する
local function startFanSave(pk, name)
    saving[pk] = now()
    vci.storage.SetWithTag(FAN_PREFIX .. pk, name, FAN_TAG, function(r)
        saving[pk] = nil
        if r ~= nil and r.isSuccess then
            -- 保存中にもう一度名乗っていたら（名前が変わっていたら）、そのまま次も保存する
            if vci.state.Get("q" .. pk) == name then vci.state.Set("q" .. pk, "") end
            vci.state.Set("a" .. pk, "ok")
            nextRead = 0 -- すぐ読み直す
        else
            vci.state.Set("a" .. pk, "ng")
            retryAt[pk] = now() + RETRY_INTERVAL
        end
    end)
end

-- 看板の記録を読む
local function startRead()
    reading = true
    readAt = now()
    setState("read", "busy")
    vci.storage.GetValuesFromTag(FAN_TAG, function(r, list)
        reading = false
        if r ~= nil and (r.isSuccess or isTagNotFound(r)) then
            local names, count, hasStreamer = {}, 0, false
            if r.isSuccess and list ~= nil then
                for _, kv in ipairs(list) do -- 保存した日時が新しい順
                    local key = tostring(kv.key or "")
                    local pk = string.sub(key, #FAN_PREFIX + 1)
                    local streamer = isStreamerId(pk)
                    if streamer then hasStreamer = true end
                    if COUNT_STREAMER or not streamer then
                        count = count + 1
                        if #names < SHOW_NAMES then
                            names[#names + 1] = cutChars(cleanName(kv.value), NAME_SHOW_CHARS, true)
                        end
                    end
                end
            end
            setState("names", table.concat(names, "\n"))
            setState("count", count)
            setState("hasStreamer", hasStreamer)
            setState("read", "ok")
            nextRead = now() + READ_INTERVAL
        else
            setState("read", "fail")
            nextRead = now() + RETRY_INTERVAL
        end
    end)
end

local function judgeRoom()
    local streamerHere, streamerOwner = false, false
    for _, p in pairs(allPlayers()) do
        local id = safe(function() return p.GetId() end)
        if isStreamerId(id) then
            streamerHere = true
            if safe(function() return p.IsRoomOwner() end) == true then streamerOwner = true end
        end
    end

    if roomHash ~= nil then
        -- 配信者がオーナーのルーム → 覚えておく（ルームキーそのものではなく、記号で）
        if streamerOwner and roomLoad ~= "yes" and roomSave ~= "busy" and roomSave ~= "ok"
            and (roomSave ~= "fail" or now() - roomSaveAt >= RETRY_INTERVAL) then
            startRoomSave()
        end
        -- 覚えてあるかを調べる（読みこんだあと1回。失敗したら30秒あけてやり直す）
        if roomLoad == "none" or (roomLoad == "fail" and now() - roomLoadAt >= 30) then
            startRoomLoad()
        end
    end

    setState("here", streamerHere)
    setState("remember", roomLoad)
    setState("sign", streamerHere or roomLoad == "yes")
end

-- ───────────── トロフィーの持ち主（VCI 全体の所有者のパソコン）─────────────

local function osTime()
    local t = safe(function() return os.time() end)
    if type(t) ~= "number" then return 0 end
    return math.floor(t)
end

local function ownTag() return OWN_PREFIX .. roomHash end
local function ownKey(pk) return OWN_PREFIX .. roomHash .. pk end

-- 持ち主の記録の文字："1|x|z|時刻|名前"
local function ownValue(name)
    local p = gift.GetPosition()
    return string.format("1|%.2f|%.2f|%d|%s", p.x, p.z, osTime(), tostring(name or ""))
end

local function parseOwn(v)
    local ver, x, z, t, name = string.match(tostring(v or ""), "^(%d+)|([%-%d%.]+)|([%-%d%.]+)|(%d+)|(.*)$")
    if ver == nil then return nil end
    return { x = tonumber(x), z = tonumber(z), time = tonumber(t), name = name }
end

local activeIds = {}         -- ask に返事をくれた、持ち主のいるトロフィーの持ち主
local listening = false      -- 返事を集めているところか
local loadedAt = now()
local look = nil             -- 前の持ち主さがし { done, list, err, askUntil, startAt, retryAt }
local lookTries = 0
local claimJob = nil         -- 名乗りの受けつけ中 { pk, name, id, untilT }
local beat = { busy = false, at = -1000, x = nil, z = nil, key = nil }

vci.message.On(ASK_MESSAGE, function(sender, name, message)
    if not vci.assets.IsMine then return end -- 返事は、そのトロフィーの VCI 全体の所有者のパソコンだけ
    local own = vci.state.Get("own")
    if type(own) == "string" and own ~= "" then vci.message.Emit(HERE_MESSAGE, own) end
end)

vci.message.On(HERE_MESSAGE, function(sender, name, message)
    if listening and type(message) == "string" and message ~= "" then activeIds[message] = true end
end)

local function askActive(t)
    activeIds = {}
    listening = true
    vci.message.Emit(ASK_MESSAGE, "ask")
    return t + ASK_WAIT
end

local function allowText(list)
    if #list == 0 then return "" end
    return "," .. table.concat(list, ",") .. ","
end

local function isAllowed(pk)
    if pk == myKey then return true end -- 今の VCI の持ち主（このパソコンの人）
    local a = vci.state.Get("allow")
    return type(a) == "string" and string.find(a, "," .. pk .. ",", 1, true) ~= nil
end

-- 前の持ち主をさがす（アイテムの更新で vci.state が消えたとき用。Day04SharedTree と同じ考え方）
local function finishLook(t)
    local p = gift.GetPosition()
    local nowT = osTime()
    local prefix = ownTag()
    local best, bestDist = nil, RESTORE_DISTANCE
    local allow = {}
    for _, kv in ipairs(look.list or {}) do
        local key = tostring(kv.key or "")
        if string.sub(key, 1, #prefix) == prefix then
            local pk = string.sub(key, #prefix + 1)
            local rec = parseOwn(kv.value)
            if pk ~= "" and rec ~= nil and not activeIds[pk] and nowT - rec.time <= RESTORE_RECENT then
                local dx, dz = rec.x - p.x, rec.z - p.z
                local d = math.sqrt(dx * dx + dz * dz)
                if d <= bestDist then best, bestDist = { pk = pk, name = rec.name }, d end
                allow[#allow + 1] = pk
            end
        end
    end
    if best == nil and #allow > 0 and t - loadedAt < MATCH_UNTIL then
        look.retryAt = t + MATCH_RETRY -- トロフィーの位置が届くのがおそいことがあるので、少し待ってくらべなおす
        return
    end
    look = nil
    listening = false
    if best ~= nil then
        setState("ownName", best.name)
        setState("own", best.pk)
        setState("restored", true)
    else
        setState("allow", allowText(allow)) -- 更新の前にこのルームで置いてあった人も、名乗れるようにする
    end
    setState("looked", true)
end

local function updateLook(t)
    if vci.state.Get("looked") == true then return end
    if roomHash == nil then setState("looked", true); return end
    if look == nil then
        if t - loadedAt < LOOK_DELAY then return end
        lookTries = lookTries + 1
        look = { done = false, startAt = t }
        look.askUntil = askActive(t)
        vci.storage.GetValuesFromTag(ownTag(), function(r, list)
            if look == nil then return end
            if r ~= nil and r.isSuccess then look.list = list or {}
            elseif isTagNotFound(r) then look.list = {}
            else look.err = true end
            look.done = true
        end)
        return
    end
    if not look.done then
        if t - look.startAt > WAIT_LIMIT then look = nil end
        return
    end
    if t < look.askUntil then return end
    if look.retryAt ~= nil and t < look.retryAt then return end
    if look.err then
        look = nil
        listening = false
        if lookTries >= 3 then setState("looked", true) end -- 3回読めなければ、あきらめる（出した人だけ名乗れる）
        return
    end
    finishLook(t)
end

-- 持ち主の記録を保存する（動いたとき・1分ごと）
local function updateBeat(t)
    local own = vci.state.Get("own")
    if roomHash == nil or type(own) ~= "string" or own == "" then return end
    if beat.busy and t - beat.at > WAIT_LIMIT then beat.busy = false end
    if beat.busy then return end
    local p = gift.GetPosition()
    local moved = beat.x == nil or beat.key ~= own or math.abs(p.x - beat.x) + math.abs(p.z - beat.z) > 0.05
    if not ((moved and t - beat.at >= 3) or t - beat.at >= HEARTBEAT) then return end
    beat.busy, beat.at, beat.x, beat.z, beat.key = true, t, p.x, p.z, own
    vci.storage.SetWithTag(ownKey(own), ownValue(vci.state.Get("ownName")), ownTag(), function(r)
        beat.busy = false
        if r == nil or not r.isSuccess then beat.at = t - HEARTBEAT + RETRY_INTERVAL end
    end)
end

-- 持ち主になった人（または持ち主本人）の名乗りを、応援してくれている人の記録にする
local function proceedFan(pk, id, name)
    if isStreamerId(id) and not COUNT_STREAMER then
        vci.state.Set("q" .. pk, "")
        vci.state.Set("a" .. pk, "skip")
    elseif saving[pk] == nil and now() >= (retryAt[pk] or 0) then
        startFanSave(pk, name)
    end
end

local function deny(pk, why)
    vci.state.Set("q" .. pk, "")
    vci.state.Set("a" .. pk, why)
end

local function handleRequests(t)
    if vci.state.Get("looked") ~= true then return end

    -- 名乗りの受けつけ：同じルームに、同じ人のトロフィーがもうないかを聞いてから決める
    if claimJob ~= nil and t >= claimJob.untilT then
        local job = claimJob
        claimJob = nil
        listening = false
        local own = vci.state.Get("own")
        if type(own) == "string" and own ~= "" then
            if own ~= job.pk then deny(job.pk, "deny") end
        elseif activeIds[job.pk] then
            deny(job.pk, "dup")
        else
            vci.state.Set("ownName", job.name)
            vci.state.Set("own", job.pk)
            beat.at = -1000 -- すぐ保存する
        end
    end

    for _, p in pairs(allPlayers()) do
        local id = safe(function() return p.GetId() end)
        if id ~= nil then
            local pk = playerKey(id)
            local name = vci.state.Get("q" .. pk)
            if type(name) == "string" and name ~= "" then
                local own = vci.state.Get("own")
                if type(own) ~= "string" or own == "" then
                    if claimJob == nil then
                        if not isAllowed(pk) then
                            deny(pk, "deny")
                        else
                            claimJob = { pk = pk, name = name, untilT = askActive(t) }
                        end
                    end
                elseif own ~= pk then
                    deny(pk, "deny")
                else
                    if vci.state.Get("ownName") ~= name then vci.state.Set("ownName", name); beat.at = -1000 end
                    proceedFan(pk, id, name)
                end
            end
        end
    end
end

function update()
    if not inRoom then return end
    local t = now()

    -- 返事が来ないまま長くたったら、やり直せるようにする
    for pk, at in pairs(saving) do
        if t - at > WAIT_LIMIT then saving[pk] = nil end
    end
    if reading and t - readAt > WAIT_LIMIT then reading = false end
    if roomLoad == "busy" and t - roomLoadAt > WAIT_LIMIT then roomLoad = "fail" end
    if roomSave == "busy" and t - roomSaveAt > WAIT_LIMIT then roomSave = "fail" end

    if t >= nextJudge then
        nextJudge = t + JUDGE_INTERVAL
        judgeRoom()
        if myKey ~= nil then setState("vo", myKey) end -- 今の VCI の持ち主（ヒントの文に使う）
    end

    updateLook(t)

    if t >= nextRequestCheck then
        nextRequestCheck = t + 0.5
        handleRequests(t)
        updateBeat(t)
    end

    -- 看板の姿のとき（確かめ用の版では、いつでも）、記録を読む
    if (vci.state.Get("sign") == true or CHECK_MODE) and not reading and t >= nextRead then
        startRead()
    end
end

-- ───────────── 名乗る（USE した人のパソコン）─────────────

local localStatus = "none"   -- none / sent / notroom
local hintUntil = 0          -- この時刻まで、ヒントを出す
local grabbing = false
local lastUse = -100

function onUse(subItemName)
    if subItemName ~= "Gift" then return end
    local t = now()
    if t - lastUse < 3 then return end -- 続けて押したときは1回だけ
    lastUse = t
    hintUntil = t + 10

    local me = localPlayer()
    if me == nil then localStatus = "notroom"; return end
    local id = safe(function() return me.GetId() end)
    if id == nil then localStatus = "notroom"; return end
    myKey = playerKey(id)

    local name = cleanName(safe(function() return me.GetName() end))
    vci.state.Set("a" .. myKey, "wait")
    vci.state.Set("q" .. myKey, name)
    localStatus = "sent"
end

function onGrab(subItemName)
    if subItemName ~= "Gift" then return end
    grabbing = true
end

function onUngrab(subItemName)
    if subItemName ~= "Gift" then return end
    grabbing = false
    hintUntil = math.max(hintUntil, now() + 3)
end

-- ───────────── 見た目（全員のパソコン）─────────────

local shownSign = nil
local shownBoard = nil
local shownHint = nil
local shownHintGroup = nil
local shownCheck = nil

local function myAnswer()
    if myKey == nil then return nil end
    return vci.state.Get("a" .. myKey)
end

local function ownerText()
    local own = vci.state.Get("own")
    if type(own) ~= "string" or own == "" then return nil end
    if own == myKey then return "あなたのトロフィーです" end
    return tostring(vci.state.Get("ownName") or "") .. "さんの\nトロフィーです"
end

local function hintText()
    local t = now()
    if not grabbing and t > hintUntil then return "" end
    if not inRoom or localStatus == "notroom" then return "ルームでだけ\n名乗れます" end
    if vci.state.Get("looked") ~= true then return "じゅんび中…" end
    local a = myAnswer()
    if a == "wait" then return "名乗っています…" end
    if a == "ng" then return "うまくいかないので\nもう一度ためしています…" end
    if a == "dup" then return "このルームには、もう\nあなたのトロフィーがあります" end
    if a == "skip" then return "あなたのトロフィーです\n配信者さんは人数に入れません" end
    if a == "ok" and localStatus == "sent" then return "あなたのトロフィーになりました\n応援ありがとう！" end
    local o = ownerText()
    if o ~= nil then
        if a == "ok" then return o .. "\n応援ありがとう！" end
        return o
    end
    local vo = vci.state.Get("vo")
    local allow = vci.state.Get("allow")
    if myKey ~= nil and (vo == myKey or (type(allow) == "string" and string.find(allow, "," .. myKey .. ",", 1, true))) then
        return "USE すると、あなたのトロフィーになり\n看板に名前がのります"
    end
    return "このトロフィーは、出した人が\nUSE すると名乗れます"
end

local function boardTexts(count, namesText)
    if count == nil then
        return { title = "応援してくれているみなさん", count = "", left = "", right = "", more = "", wait = "よみこみ中…" }
    end
    if count == 0 then
        return { title = "応援してくれているみなさん", count = "", left = "", right = "", more = "", wait = "はじめての応援を\n待っています" }
    end
    local names = {}
    for line in string.gmatch(namesText or "", "[^\n]+") do names[#names + 1] = line end
    local left, right = {}, {}
    for i, n in ipairs(names) do
        if i <= 5 then left[#left + 1] = n else right[#right + 1] = n end
    end
    local more = ""
    if count > #names then more = "ほか " .. tostring(count - #names) .. " 人" end
    return {
        title = "応援してくれているみなさん",
        count = tostring(count) .. " 人",
        left = table.concat(left, "\n"),
        right = table.concat(right, "\n"),
        more = more,
        wait = "",
    }
end

local function updateBoard()
    local count = vci.state.Get("count")
    if type(count) ~= "number" then count = nil end
    local namesText = vci.state.Get("names")
    local key = tostring(count) .. "|" .. tostring(namesText)
    if key == shownBoard then return end
    shownBoard = key
    local b = boardTexts(count, namesText)
    setTexts("SignTitle", b.title)
    setTexts("SignCount", b.count)
    setTexts("SignNamesLeft", b.left)
    setTexts("SignNamesRight", b.right)
    setTexts("SignMore", b.more)
    setTexts("SignWait", b.wait)
end

local function lampForRemember(v)
    if v == "yes" then return GREEN end
    if v == "no" then return RED end
    if v == "busy" then return YELLOW end
    if v == "fail" then return RED end
    return GRAY
end

local function updateCheck()
    if not CHECK_MODE then return end
    local me = localPlayer()
    local myId = me ~= nil and tostring(safe(function() return me.GetId() end) or "") or ""

    -- 1：このパソコンの人は配信者か
    if myId == "" then setLamp(1, GRAY)
    elseif isStreamerId(myId) then setLamp(1, GREEN) else setLamp(1, RED) end

    -- 2：配信者が今このルームにいるか
    local here = vci.state.Get("here")
    if here == nil then setLamp(2, GRAY) elseif here then setLamp(2, GREEN) else setLamp(2, RED) end

    -- 3：このルームを覚えているか
    if vci.state.Get("here") == true and vci.state.Get("remember") ~= "yes" then
        setLamp(3, YELLOW) -- 配信者がいるのに、まだ覚えていない（オーナーでないか、保存中）
    else
        setLamp(3, lampForRemember(vci.state.Get("remember")))
    end

    -- 4：自分の名乗りの保存
    local a = myAnswer()
    if a == "skip" or a == "ok" then setLamp(4, GREEN)
    elseif a == "wait" then setLamp(4, YELLOW)
    elseif a == "ng" or a == "deny" or a == "dup" then setLamp(4, RED)
    else setLamp(4, GRAY) end

    -- 5：看板の記録を読めたか
    local rd = vci.state.Get("read")
    if rd == "ok" then setLamp(5, GREEN) elseif rd == "busy" then setLamp(5, YELLOW)
    elseif rd == "fail" then setLamp(5, RED) else setLamp(5, GRAY) end

    -- 6：記録に配信者が入っていないか
    local hs = vci.state.Get("hasStreamer")
    if hs == nil then setLamp(6, GRAY) elseif hs then setLamp(6, RED) else setLamp(6, GREEN) end

    -- 札：自分の ID・人数・ルームの記号・自分の名乗りの結果
    local count = vci.state.Get("count")
    local info = "ID " .. (myId ~= "" and myId or "?") ..
        "\n人数 " .. (type(count) == "number" and tostring(count) or "?") ..
        "  ルーム " .. (roomHash or "なし") ..
        "\n名乗り " .. tostring(a or "まだ") ..
        "  持ち主 " .. cutChars(tostring(vci.state.Get("ownName") or "なし"), 8, true) ..
        (vci.state.Get("restored") == true and "(戻した)" or "") ..
        (COUNT_STREAMER and "  ソロ版" or "")
    if info ~= shownCheck then
        shownCheck = info
        setTexts("CheckInfo", info)
    end
end

function updateAll()
    local sign = inRoom and vci.state.Get("sign") == true
    if sign ~= shownSign then
        shownSign = sign
        if sign then
            trophyGroup.SetLocalScale(HIDE)
            signGroup.SetLocalScale(SHOW)
        else
            signGroup.SetLocalScale(HIDE)
            trophyGroup.SetLocalScale(SHOW)
        end
        shownHintGroup = nil
    end
    if sign then updateBoard() end

    -- ヒント（このパソコンの人だけが見る）
    local h = hintText()
    if h ~= shownHint then
        shownHint = h
        setTexts("HintTrophy", h)
        setTexts("HintSign", h)
    end
    local group = (h ~= "") and (sign and "sign" or "trophy") or "none"
    if group ~= shownHintGroup then
        shownHintGroup = group
        hintTrophy.SetLocalScale(group == "trophy" and SHOW or HIDE)
        hintSign.SetLocalScale(group == "sign" and SHOW or HIDE)
    end

    updateCheck()
end

-- はじめは、トロフィーの姿。ヒントは隠す
signGroup.SetLocalScale(HIDE)
hintTrophy.SetLocalScale(HIDE)
hintSign.SetLocalScale(HIDE)
for n = 1, 6 do setLamp(n, GRAY) end
