-- Day04SharedTree（みんなでそだつ木）
-- 仕様：docs/specs/shared-tree.md
-- 木・じょうろ・実・音・キラキラは Day03GrowingTree（docs/specs/growing-tree.md）と同じ。
-- 6回目（version 1.1）：見た目を上げた。形は Blender で作り、育つときのキラキラは Effekseer の青い蝶（仕様書「6回目」）
-- 6回目のつづき（version 1.2）：蝶は、木に実がなっている間だけ出す（後から来た人にも見える）。じょうろを床から出した
-- Day04 で足したもの（このファイルの「Day04」と書いたところ）：
--   ・出した木は「持ち主なし」で始まり、水をあげて名乗ると「〇〇さんの木」になる（仕様書 2-1-2）
--   ・アイテムの更新で持ち主なしに戻った木は、前の持ち主に自動で戻す（仕様書 2-1-3）
--   ・木は人とルームの組みあわせごとに1本。VCIストレージに保存して、同じルームに出し直すと続きから育つ
--   ・自分がオーナーのルームでは 1 倍、ほかの人のルームでは 2 倍の速さで育つ
--   ・同じルームのほかの木に、水をおすそわけする（オーナー 0.3／ほかの人 0.6）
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

-- 育つときのキラキラ（6回目：Effekseer の青い蝶。仕様書「6回目：見た目を上げる」）
-- 大きさは段階ごとに変える（大きな木で 0.3 倍。Day04EffectCheck で、0.5 倍でも大きいかもしれない、とわかった）
-- （Lua は1つの関数でローカル変数が200個までなので、1つの表にまとめる）
local GROW = {}
GROW.SCALES = { 0.08, 0.12, 0.18, 0.24, 0.30 }
GROW.HEIGHT = 0.55                -- 出す高さ（その段階の木の高さの何倍か）
GROW.SPEED = 1.0                  -- 速さ（1倍でよい、とかみのそらさん）
-- version 1.2：蝶は、木に実がなっている間だけ出し続ける（後から来た人にも見える）。実を全部収穫したら止める。
-- 実がない段階で育ったときは、少しのあいだだけ出して止める（蝶のエフェクトは、止めないと出続けるため）
GROW.BURST_SECONDS = 4.0          -- 育ったときに、蝶を出す長さ（秒）
GROW.FADE_SECONDS = 5.0           -- 止めたあと、残った蝶が飛んでいくのを待つ長さ（秒）。過ぎたら消す

-- 同期変数の名前
local STAGE_KEY = "stage"
local WATER_KEY = "water"
local WATERING_KEY = "watering"

-- ───── Day04：自分の木・保存・おすそわけの設定 ─────
local OWNER_ID_KEY = "ownerId"       -- 木の持ち主の ID（nil＝持ち主なし、""＝ゲストの木）
local OWNER_NAME_KEY = "ownerName"   -- 木の持ち主の名前
local LOADED_KEY = "loaded"          -- 保存データを読み終わったか（読み終わるまで水やりしても育たない）
local INSTANCE_KEY = "instanceId"    -- この1本の木の目印（おすそわけで、自分から自分に送らないため）
local LOOKED_KEY = "looked"          -- 持ち主なしの木で、前の持ち主をさがし終わったか（仕様書 2-1-3）
local CLAIM_NAME_KEY = "claimName"   -- 持ち主なしの木の札に出す、名乗れる人（今の VCI の持ち主）の名前
local ALLOW_IDS_KEY = "allowIds"     -- 自動で戻せなかったとき、ほかに名乗れる人の ID（「,」でつなぐ）
local CLAIMING_KEY = "claiming"      -- 名乗りを受けて、保存データを読んでいるところか

local CLAIM = {} -- 名乗りのしくみの設定（ローカル変数の数をへらすため、1つにまとめる）
CLAIM.CLAIM_MESSAGE = "Day04SharedTree.claim"   -- 水やりした人から、持ち主なしの木へ「名乗りたい」
CLAIM.ASK_MESSAGE = "Day04SharedTree.ask"       -- 「このルームで動いている木の持ち主は？」
CLAIM.HERE_MESSAGE = "Day04SharedTree.here"     -- 「この持ち主の木が動いています」（ask への返事）
CLAIM.NOTICE_MESSAGE = "Day04SharedTree.notice" -- 名乗れなかった人へのお知らせ
CLAIM.CLAIM_SEND_INTERVAL = 3.0      -- 水やりしている人が、名乗りを送る間隔（秒）
CLAIM.ASK_WAIT = 2.0                 -- ask の返事を待つ時間（秒）
CLAIM.LOOK_DELAY = 3.0               -- 置いてから、前の持ち主をさがし始めるまで（秒）
CLAIM.RESTORE_RECENT = 300           -- 「少し前まで動いていた」の長さ（秒。仕様書 3-2）
CLAIM.RESTORE_DISTANCE = 0.3         -- 「位置が同じ」の近さ（m。横の位置だけでくらべる。仕様書 3-2）
CLAIM.MATCH_UNTIL = 20.0             -- 場所が合わないとき、読み込みから何秒まで、くらべなおすか
CLAIM.MATCH_RETRY = 2.0              -- くらべなおす間隔（秒）
CLAIM.NOTE_KEY = "lookNote"          -- 確かめるあいだだけ：前の持ち主をさがした結果（札の3行目に出す）
CLAIM.HEARTBEAT_INTERVAL = 60.0      -- 変わったところがなくても「まだ置いてある」と保存する間隔（秒）
CLAIM.NOTICE_SECONDS = 6.0           -- お知らせを札に出しておく時間（秒）

local requestClaim = nil             -- 持ち主なしの木に水やりしたとき、名乗りを送る（下で作る）
local showNotice = nil               -- 札に、少しのあいだお知らせを出す（下の「名前の札」で作る）
local HV = {}                        -- Day04 3回目：めずらしい色と収穫の記録（設定と関数をまとめる）
local DEBUG_VIEW = false             -- 確かめるあいだだけ、札に数を出す。公開の前に false にする（仕様書「5回目」）

local OWNER_ROOM_RATE = 1.0          -- 自分がオーナーのルームで水やりしたときの速さ（仕様書 2-2）
local VISITOR_ROOM_RATE = 2.0        -- ほかの人のルームで水やりしたときの速さ
local OWNER_ROOM_SHARE = 0.3         -- 自分がオーナーのルームで、同じルームのほかの木に届く分
local VISITOR_ROOM_SHARE = 0.6       -- ほかの人のルームで、同じルームのほかの木に届く分
local SHARE_SEND_INTERVAL = 1.0      -- おすそわけをまとめて送る間隔（秒）
local SHARE_MESSAGE = "Day04SharedTree.roomWater" -- 同じルームの木どうしで送るメッセージの名前

local SAVE_CHECK_INTERVAL = 10.0     -- 変わったところがあれば保存する間隔（秒）
local SAVE_TAG = "tree"              -- 保存するときのタグ（あとでまとめて読むため）
local SAVE_FORMAT = "3"              -- 保存する文字の形の番号（2：ルームごとの木。位置・時刻・おすそわけ・名前も入れる。3：収穫の記録も入れる）

-- ───── Day04 2回目：ちがうルームへのおすそわけの設定（仕様書 2-2・5-2）─────
local OTHER_ROOM_SHARE_OWNER = 0.6   -- 自分のルームで水やりしたとき、ほかのルームの木に届く分
local OTHER_ROOM_SHARE_VISITOR = 1.2 -- ほかの人のルームで水やりしたとき、そのほかのルームの木に届く分
local MY_ROOM_BONUS_VISITOR = 1.8    -- ほかの人のルームで水やりしたとき、自分のルームの木にだけ上乗せする分（3 − 1.2）
local PLAYER_TAG = "p"               -- 人ごとの記録のタグ
local PLAYER_FORMAT = "2"            -- 人ごとの記録の、文字の形の番号（2：色ごとの収穫数も入れる。1 も読める）
local PLAYER_FLUSH_INTERVAL = 15.0   -- 水やり中に、人ごとの記録へまとめて書く間隔（秒）
local PLAYER_FLUSH_AFTER_STOP = 3.0  -- 水やりをやめてから、記録へ書くまで（秒）
local ROOM_HISTORY_MAX = 8           -- 「どのルームから配ったか」を覚えておくルームの数
local SHARE_READ_FIRST = 5.0         -- 置いてから、はじめて全員の記録を読むまで（秒）
local SHARE_READ_INTERVAL = 60.0     -- 全員の記録を読む間隔（秒）
local SHARE_BASE_KEY = "shareBase"   -- 前に読んだときの、この木に届く分の合計（同期変数。ルームに残る）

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

-- ───── 育つときのキラキラ（6回目：青い蝶）─────
GROW.effect = vci.assets.GetEffekseerEmitter("GrowEffect")
GROW.t = vci.assets.GetTransform("GrowEffect")
if GROW.effect == nil then
    print("GrowEffect のエフェクトが見つかりません")
end

pcall(function()
    math.randomseed(math.floor(os.clock() * 100000))
end)

-- 蝶を出す・止めるのは、それぞれの人の画面の中だけ（Play・StopRoot・Stop は自分の画面だけ）。
-- 段階と実の状態は同期変数で全員に届くので、全員が同じように判断して、それぞれの画面で出す
GROW.on = false        -- 自分の画面で、蝶を出しているか
GROW.burstEnd = nil    -- 育ったときだけ出す蝶を、止める時刻
GROW.killAt = nil      -- 止めたあと、残った蝶を消す時刻

-- その段階の木の大きさに合わせて、蝶の大きさと高さを決める
GROW.place = function(s)
    setScale(GROW.t, GROW.SCALES[s])
    GROW.t.SetLocalPosition(Vector3.__new(0, STAGE_HEIGHTS[s] * GROW.HEIGHT, 0))
end

GROW.play = function()
    if GROW.on then
        return
    end
    if GROW.killAt ~= nil then
        GROW.killAt = nil
        GROW.effect.Stop() -- 前に止めた蝶が残っていたら消してから出す（2重に出さない）
    end
    GROW.effect.Play()
    GROW.effect.SetSpeed(GROW.SPEED)
    GROW.on = true
end

GROW.stop = function(now)
    if not GROW.on then
        return
    end
    GROW.on = false
    GROW.effect.StopRoot() -- 新しい蝶を出すのをやめる（今いる蝶は、そのまま飛んでいく）
    GROW.killAt = now + GROW.FADE_SECONDS
end

-- 木が育ったとき：新しい段階の木の大きさに合わせて、蝶を少しのあいだ出す
local function startSparkles(newStage)
    if GROW.effect == nil then
        return
    end
    GROW.place(newStage)
    if GROW.on then
        return -- もう出ている（大きさだけ合わせる）
    end
    GROW.play()
    GROW.burstEnd = os.clock() + GROW.BURST_SECONDS
end

-- 毎フレーム：実がなっている間は出し続け、実がなくなったら止める
local function updateSparkles(now)
    if GROW.effect == nil then
        return
    end
    -- 実がなっているか（GROW.wantOn は、実の部品を用意したあとで作る）
    local want = GROW.wantOn ~= nil and GROW.wantOn()
    if want then
        if not GROW.on then
            GROW.place(MAX_STAGE)
            GROW.play()
        end
        GROW.burstEnd = nil
    elseif GROW.burstEnd == nil then
        GROW.stop(now)
    elseif now >= GROW.burstEnd then
        GROW.burstEnd = nil
        GROW.stop(now)
    end
    if GROW.killAt ~= nil and now >= GROW.killAt then
        GROW.killAt = nil
        GROW.effect.Stop()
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
    -- Day04 3回目：めずらしい色（仕様書 2-3・3-2）
    Color.__new(1.00, 0.82, 0.38, 1), -- 6 金（やわらかい黄金色）
    Color.__new(0.86, 0.89, 0.95, 1), -- 7 銀（白っぽい銀色）
    Color.__new(1.00, 0.75, 0.85, 1), -- 8 虹（ここの色は使わない。updateFruits で色を移り変わらせる）
}

-- ───── Day04 3回目：めずらしい色と収穫の記録の設定（ローカル変数をふやさないよう、HV にまとめる）─────
HV.GOLD, HV.SILVER, HV.RAINBOW = 6, 7, 8
HV.NORMAL_COUNT = 5                   -- ふつうの色の数（赤・青・黄・橙・紫）
HV.COLOR_COUNT = 8
HV.COLOR_NAMES = { "赤", "青", "黄", "橙", "紫", "金", "銀", "虹" }
-- 出やすさ（%）。仕様書 3-2：金2%・銀2%・虹1%
HV.BASE_RATE = { [6] = 2, [7] = 2, [8] = 1 }
-- 確かめるあいだだけ、出やすくする（金20%・銀20%・虹10%）。公開の前に false にする（仕様書「5回目」）
HV.TEST_RARE = false
HV.TEST_RATE = { [6] = 20, [7] = 20, [8] = 10 }
HV.BOOST_PER_FRUIT = 0.1              -- ほかの人がその週にその色を収穫した1個ごとに、上がる量（%）
HV.BOOST_MAX_TIMES = 3                -- 上がるのは、もとの何倍まで
HV.GLOW = { [6] = Color.__new(0.45, 0.33, 0.08, 1), [7] = Color.__new(0.30, 0.32, 0.36, 1) } -- 金・銀のほんのり光る色
HV.RAINBOW_SECONDS = 6.0              -- 虹色が1周する時間（秒）。点滅させず、ゆっくり変える
HV.RAINBOW_SATURATION = 0.45          -- 虹色のあざやかさ（パステル寄り）
-- 確かめるあいだだけ：「今週」を5分ごとに区切る（月曜0時を待たずに、今週の数が0に戻るのを見るため。4回目）。
-- 公開の前に nil にする（仕様書「5回目」）。nil のときは、日本時間の月曜0時で区切る
HV.TEST_WEEK_SECONDS = nil

-- 虹色：時間とともに色相を回す（i は実の番号。実ごとに少しずらす）
HV.rainbowColor = function(i, now)
    local h = ((now / HV.RAINBOW_SECONDS) + i * 0.17) % 1
    local s, v = HV.RAINBOW_SATURATION, 1.0
    local k = h * 6
    local sector = math.floor(k) % 6
    local f = k - math.floor(k)
    local p, q, t = v * (1 - s), v * (1 - s * f), v * (1 - s * (1 - f))
    local r, g, b
    if sector == 0 then r, g, b = v, t, p
    elseif sector == 1 then r, g, b = q, v, p
    elseif sector == 2 then r, g, b = p, v, t
    elseif sector == 3 then r, g, b = p, q, v
    elseif sector == 4 then r, g, b = t, p, v
    else r, g, b = v, p, q end
    return Color.__new(r, g, b, 1)
end
local RIPEN_SECONDS = 2.0             -- 熟すときに色を変えるのにかける時間（秒）。ぱっと変えない
local FRUIT_POP_SECONDS = 0.6         -- 実がぽこっとなるのにかける時間（秒）
local FRUIT_POP_DELAY = 0.7           -- 大きな木になってから実がなるまでの待ち時間（秒）
local GEM_SCALE = { x = 1, y = 1, z = 1 } -- 宝石の大きさ（6回目：形そのものが本当の大きさ。Builder の Gem と同じ）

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

-- 実の色の番号（1〜8）。わからないときは 1（赤）
HV.colorIndexOf = function(i)
    local c = vci.state.Get(fruitColorKey(i))
    if type(c) ~= "number" then
        return 1
    end
    c = math.floor(c)
    if c < 1 or c > #RIPE_COLORS then
        return 1
    end
    return c
end

local function ripeColorOf(i)
    local c = HV.colorIndexOf(i)
    if c == HV.RAINBOW then
        return HV.rainbowColor(i, os.clock()) -- 虹は、今の時刻の色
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

-- 金・銀の実だけ、ほんのり光らせる（ほかは光らせない）。その人のパソコンの中だけで変える
HV.setGlow = function(f, colorIndex)
    local glow = (colorIndex ~= nil) and HV.GLOW[colorIndex] or nil
    if f.glow == glow then
        return
    end
    f.glow = glow
    pcall(function()
        vci.assets.material.SetEmissionColor(f.material, glow or Color.__new(0, 0, 0, 1))
    end)
end

-- 6回目：虹の実だけ、カット面のテクスチャを右半分（虹のマス）にずらす。ほかの実は左半分（白っぽいマス）。
-- その人のパソコンの中だけで変える（全員のパソコンで、それぞれ同じように変える）
HV.setFacets = function(f, rainbow)
    if f.facetsRainbow == rainbow then
        return
    end
    f.facetsRainbow = rainbow
    pcall(function()
        vci.assets.material.SetTextureOffset(f.material, Vector2.__new(rainbow and 0.5 or 0, 0))
    end)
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
        HV.setGlow(f, nil)
        return
    end

    if newState == FRUIT_GREEN then
        HV.setGlow(f, nil)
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
    HV.setGlow(f, HV.colorIndexOf(i))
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
            HV.setGlow(fr, HV.colorIndexOf(i))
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

-- version 1.2：大きな木に、実（緑・熟した）が1つでもついている間は、蝶を出し続ける。
-- もいだ実（手に持っている・浮かべている）は、木についていないので数えない
GROW.wantOn = function()
    if stage ~= MAX_STAGE then
        return false
    end
    for i = 1, FRUIT_COUNT do
        local s = fruits[i].state
        if s == FRUIT_GREEN or s == FRUIT_RIPE then
            return true
        end
    end
    return false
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
-- Day04：大きな木なのに実がない場所（保存データから続きを出したとき、もがれていた実）も、また緑の実になる
local function canAdvanceFruits()
    for i = 1, FRUIT_COUNT do
        local s = fruits[i].state
        if s == FRUIT_GREEN or (s == FRUIT_PICKED and not isFruitHeld(i))
            or (s == FRUIT_NONE and stage >= MAX_STAGE) then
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
            vci.state.Set(fruitColorKey(i), HV.pickColor()) -- 色を先に決めてから熟す（めずらしい色もある。3回目）
            setFruitState(i, FRUIT_RIPE)
        elseif (s == FRUIT_PICKED and not isFruitHeld(i)) or (s == FRUIT_NONE and stage >= MAX_STAGE) then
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
        HV.onPicked(i) -- 収穫を記録する（3回目）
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

        local rainbow = (f.state == FRUIT_RIPE or f.state == FRUIT_PICKED) and HV.colorIndexOf(i) == HV.RAINBOW
        HV.setFacets(f, rainbow)

        -- ゆっくり熟す
        if f.colorStart ~= nil then
            local t = (now - f.colorStart) / RIPEN_SECONDS
            if t >= 1 then
                t = 1
                f.colorStart = nil
            end
            if rainbow then
                f.colorTo = HV.rainbowColor(i, now) -- 虹は、動いている色に向かって熟す
            end
            setFruitColor(f, Color.Lerp(f.colorFrom, f.colorTo, t))
        elseif rainbow then
            -- 虹色：ゆっくり色が移り変わる（6秒で1周。点滅させない。仕様書 2-3）
            setFruitColor(f, HV.rainbowColor(i, now))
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

-- ───── Day04：自分の木かどうか・どのくらいの速さか ─────
local function isLoaded()
    return vci.state.Get(LOADED_KEY) == true
end

-- このパソコンの人が、今いるルームのオーナーか（わからないときは nil）
local function localIsRoomOwner()
    local ok, result = pcall(function()
        return vci.vc.room.GetLocalPlayer().IsRoomOwner()
    end)
    if ok then return result == true end
    return nil
end

local iAmRoomOwner = localIsRoomOwner()
-- 水やりしたときの速さと、同じルームのほかの木に届く分（仕様書 2-2）
local myRate = (iAmRoomOwner == false) and VISITOR_ROOM_RATE or OWNER_ROOM_RATE
local myShareRate = (iAmRoomOwner == false) and VISITOR_ROOM_SHARE or OWNER_ROOM_SHARE
-- ちがうルームの木に届く分（2回目）
local myOtherRoomRate = (iAmRoomOwner == false) and OTHER_ROOM_SHARE_VISITOR or OTHER_ROOM_SHARE_OWNER
local myRoomBonusRate = (iAmRoomOwner == false) and MY_ROOM_BONUS_VISITOR or 0

-- 自分の記録に、まだ書いていない分（水やりしている人のパソコンでためる）
local unsentBroadcast = 0  -- ほかのルームの木の全部に届く分
local unsentBonus = 0      -- 自分のルームの木にだけ上乗せする分
local lastWateringAt = -1000

-- 水をためる（seconds：ふつうの速さで水やりした秒数にすると何秒分か）。
-- 段階が上がる・実が進むときは、ここで同期変数も書く。何も起きないとき（実が全部熟している）は false
local function addProgress(seconds, now)
    if stage >= MAX_STAGE and not canAdvanceFruits() then
        return false -- 大きな木で、実が全部熟しているときは、水をあげても何も起きない
    end

    if stage < MAX_STAGE then
        water = water + seconds / STAGE_WATER_SECONDS
    else
        water = water + seconds / FRUIT_WATER_SECONDS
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
    end
    return true
end

-- 同じルームのほかの木に送る分（まだ送っていない分）
local shareToSend = 0
local lastShareSend = 0

-- 自分が水やりしているときだけ、水をためる
local function updateWater(now, dt)
    if not iAmWatering then
        return
    end
    if not isNearTree() then
        return -- 遠くでは、水の粒は出るけれど育たない
    end
    if not isLoaded() then
        -- 持ち主なしの木に水やりしたら、名乗りを送る（育たない。仕様書 2-1-2）
        if vci.state.Get(OWNER_ID_KEY) == nil and requestClaim ~= nil then
            requestClaim(now)
        end
        return
    end

    -- 同じルームのほかの木へのおすそわけ（この木が育たないときも届ける）
    shareToSend = shareToSend + dt * myShareRate
    -- ちがうルームの木へのおすそわけ（自分の記録に書いて届ける。2回目）
    unsentBroadcast = unsentBroadcast + dt * myOtherRoomRate
    unsentBonus = unsentBonus + dt * myRoomBonusRate
    lastWateringAt = now

    if not addProgress(dt * myRate, now) then
        return
    end

    if water > 0 and now - lastWaterSync >= WATER_SYNC_INTERVAL then
        lastWaterSync = now
        vci.state.Set(WATER_KEY, water)
    end
end

-- おすそわけを、まとめて送る（水やりしている人のパソコンで。1秒に1回まで）
local function sendShare(now)
    if shareToSend <= 0 or now - lastShareSend < SHARE_SEND_INTERVAL then
        return
    end
    lastShareSend = now
    local amount = shareToSend
    shareToSend = 0
    vci.message.Emit(SHARE_MESSAGE, { from = tostring(vci.state.Get(INSTANCE_KEY)), seconds = amount })
end

-- おすそわけを受け取る。受け取った分は、この木を動かしているパソコン（VCI 全体の持ち主）がためる
local pendingShare = 0

vci.message.On(SHARE_MESSAGE, function(sender, name, message)
    if type(message) ~= "table" then
        return
    end
    if not vci.assets.IsMine then
        return -- 1本の木につき、1台のパソコンだけで受け取る
    end
    if tostring(message.from) == tostring(vci.state.Get(INSTANCE_KEY)) then
        return -- 自分の木から送ったものは受け取らない
    end
    local s = tonumber(message.seconds)
    if s ~= nil and s > 0 and s < 60 then
        pendingShare = pendingShare + s
    end
end)

-- ためておいたおすそわけで育てる（だれかがこの木に水やりしている間は、待つ。
-- 水やりしている人のパソコンが、たまった水の量を書いているので、まざらないようにする）
-- たくさんの水を、1段階ずつ順番に使う（ちがうルームから、まとめて届くことがあるため。2回目）。
-- 実が全部熟して、もう何も起きなくなったら、のこりは使わない
local function applyAmount(seconds, now)
    local guard = 0
    while seconds > 0.0001 and guard < 200 do
        guard = guard + 1
        if stage >= MAX_STAGE and not canAdvanceFruits() then
            break
        end
        local per = (stage < MAX_STAGE) and STAGE_WATER_SECONDS or FRUIT_WATER_SECONDS
        local need = (1 - water) * per
        local chunk = math.min(seconds, need + 0.0001)
        addProgress(chunk, now)
        seconds = seconds - chunk
    end
    if water > 0 then
        vci.state.Set(WATER_KEY, water)
    end
end

local function applyPendingShare(now)
    if pendingShare <= 0 or not isLoaded() or isWatering then
        return
    end
    local amount = pendingShare
    pendingShare = 0
    water = normalizeWater(vci.state.Get(WATER_KEY))
    applyAmount(amount, now)
end

-- ───── Day04：保存と、続きから ─────
local function safeTime()
    local ok, t = pcall(function() return os.time() end)
    if ok and type(t) == "number" then return t end
    return 0
end

-- ───── Day04 3回目：収穫の記録の道具 ─────
-- 「今週」の番号：日本時間の月曜0時で区切る（仕様書 3-2）。1970年1月1日は木曜日なので、4日目（1月5日）が最初の月曜
HV.weekOf = function(t)
    if HV.TEST_WEEK_SECONDS ~= nil then
        return math.floor(t / HV.TEST_WEEK_SECONDS) -- 確かめるあいだだけ：短い間隔で「今週」を区切る（4回目）
    end
    local day = math.floor((t + 9 * 3600) / 86400)
    return math.floor((day - 4) / 7)
end

-- 木のデータの「週の番号/gotAll/gotWeek/roomAll」を、数と表に分ける（4回目：看板で使う）
HV.splitTreeCounts = function(text)
    local wid, a, w, r = string.match(tostring(text or ""), "^(%d*)/([^/]*)/([^/]*)/([^/]*)$")
    return tonumber(wid) or 0, HV.parseCounts(a), HV.parseCounts(w), HV.parseCounts(r)
end

-- 色ごとの数（8つ）を "1,0,2,…" の文字にする・文字から戻す
HV.parseCounts = function(text)
    local list = {}
    for n in string.gmatch(tostring(text or ""), "[^,]+") do
        table.insert(list, tonumber(n) or 0)
    end
    for c = 1, HV.COLOR_COUNT do
        list[c] = math.floor(list[c] or 0)
    end
    return list
end

HV.joinCounts = function(list)
    local parts = {}
    for c = 1, HV.COLOR_COUNT do
        parts[c] = string.format("%d", math.floor(list[c] or 0))
    end
    return table.concat(parts, ",")
end

HV.sum = function(list)
    local n = 0
    for c = 1, HV.COLOR_COUNT do n = n + (list[c] or 0) end
    return n
end

-- この木の収穫の記録（vci.state に入れて、木のデータといっしょに保存する）
--   gotAll  ：ほかの人に、もいでもらった数（ずっと）。木の持ち主のランキングに入る
--   gotWeek ：ほかの人に、もいでもらった数（今週）。gotWeekId の週の数
--   roomAll ：この木でもがれた数（だれがもいでも数える）。ルームの合計に使う
HV.GOT_KEY, HV.GOTW_KEY, HV.GOTWID_KEY, HV.ROOM_KEY = "gotAll", "gotWeek", "gotWeekId", "roomAll"

-- 保存する形：週の番号/gotAll/gotWeek/roomAll
HV.treeCountsText = function()
    local wid = vci.state.Get(HV.GOTWID_KEY)
    return string.format("%d", math.floor(tonumber(wid) or 0))
        .. "/" .. HV.joinCounts(HV.parseCounts(vci.state.Get(HV.GOT_KEY)))
        .. "/" .. HV.joinCounts(HV.parseCounts(vci.state.Get(HV.GOTW_KEY)))
        .. "/" .. HV.joinCounts(HV.parseCounts(vci.state.Get(HV.ROOM_KEY)))
end

HV.setTreeCounts = function(text)
    local wid, a, w, r = string.match(tostring(text or ""), "^(%d*)/([^/]*)/([^/]*)/([^/]*)$")
    vci.state.Set(HV.GOTWID_KEY, tonumber(wid) or 0)
    vci.state.Set(HV.GOT_KEY, HV.joinCounts(HV.parseCounts(a)))
    vci.state.Set(HV.GOTW_KEY, HV.joinCounts(HV.parseCounts(w)))
    vci.state.Set(HV.ROOM_KEY, HV.joinCounts(HV.parseCounts(r)))
end

-- 保存場所のエラーの種類（errorType）は数で届く。名前は vci.storage.errorTypes の表で引く（version 0.7）
-- 出典：https://developer.virtualcast.jp/vci-docs/api/classes/ExportStorage/errorTypes.html
local function storageErrorNumber(name)
    local ok, v = pcall(function() return vci.storage.errorTypes[name] end)
    if ok then return v end
    return nil
end

local function resultFailedBecauseNotFound(result)
    local keyNotFound = storageErrorNumber("KeyNotFound")
    if keyNotFound ~= nil and result.errorType == keyNotFound then
        return true
    end
    local text = tostring(result.errorType) .. " " .. tostring(result.errorMessage)
    return string.find(text, "KeyNotFound") ~= nil or string.find(string.lower(text), "not found") ~= nil
end

-- 読んだ結果が「まだ保存されていない」か（version 0.6）。
-- 成功なのに値が空のときも「まだない」とする（version 0.5 では、これを失敗あつかいにしていた）
local function isMissing(result, value)
    if result == nil then
        return false
    end
    if result.isSuccess then
        return value == nil or value == ""
    end
    return resultFailedBecauseNotFound(result)
end

-- 読めなかった理由を、短い文字にする（札に出すため）
local function failText(result)
    if result == nil then
        return "結果なし"
    end
    local names = { "ConflictedCall", "ExceededBatchCapacity", "ExceededStorageCapacity", "KeyNotFound",
        "TagNotFound", "NetworkError", "ServerError", "Undefined" }
    for _, n in ipairs(names) do
        local v = storageErrorNumber(n)
        if v ~= nil and result.errorType == v then
            return tostring(result.errorType) .. " " .. n
        end
    end
    return tostring(result.errorType)
end

-- 保存する文字：形の番号;段階;たまった水;実の状態5つ;実の色5つ;木の位置x,y,z;おすそわけを最後に受け取ったところ;保存した時刻;持ち主の名前
-- 実の状態は 0 = なし／1 = 緑／2 = 熟した。もがれた実は 0 にする（また出したとき、水やりでまた緑の実になる）
-- 位置と時刻は、アイテムの更新のあとに前の持ち主をさがすのに使う（仕様書 2-1-3）
local function encodeTree(withTime)
    local fs, cs = "", ""
    for i = 1, FRUIT_COUNT do
        local s = fruits[i].state
        if s ~= FRUIT_GREEN and s ~= FRUIT_RIPE then
            s = FRUIT_NONE
        end
        fs = fs .. tostring(s)
        local c = vci.state.Get(fruitColorKey(i))
        if type(c) ~= "number" or c < 1 or c > #RIPE_COLORS then
            c = 1
        end
        cs = cs .. tostring(math.floor(c))
    end
    local p = tree.GetPosition()
    local base = vci.state.Get(SHARE_BASE_KEY)
    local text = SAVE_FORMAT .. ";" .. stage .. ";" .. string.format("%.3f", normalizeWater(vci.state.Get(WATER_KEY)))
        .. ";" .. fs .. ";" .. cs
        .. ";" .. string.format("%.1f,%.1f,%.1f", p.x, p.y, p.z)
        .. ";" .. ((type(base) == "number") and string.format("%.2f", base) or "")
        .. ";" .. HV.treeCountsText() -- 3回目：この木の収穫の記録
    if withTime then
        local name = string.gsub(tostring(vci.state.Get(OWNER_NAME_KEY) or ""), ";", "/")
        -- os.time() は小数つきの数を返すので、整数にしてから書く（version 0.10）
        text = text .. ";" .. string.format("%d", math.floor(safeTime())) .. ";" .. name
    end
    return text
end

-- 保存した文字を読む（形がちがうときは nil）
-- 形の番号 2（version 0.10 まで）と 3（収穫の記録つき。version 0.11）の両方を読む
local function parseTree(text)
    local fmt, st, w, fs, cs, x, y, z, base, counts, t, name = string.match(tostring(text),
        -- 時刻は、小数つきでも読めるようにする（version 0.9 までの記録は小数つき。version 0.10）
        "^(3);(%d+);([%d%.]+);(%d+);(%d+);([%-%d%.]+),([%-%d%.]+),([%-%d%.]+);([%d%.]*);([%d,/]*);([%d%.]+);(.*)$")
    if fmt == nil then
        fmt, st, w, fs, cs, x, y, z, base, t, name = string.match(tostring(text),
            "^(2);(%d+);([%d%.]+);(%d+);(%d+);([%-%d%.]+),([%-%d%.]+),([%-%d%.]+);([%d%.]*);([%d%.]+);(.*)$")
        counts = ""
    end
    if fmt == nil then
        return nil
    end
    return { x = tonumber(x), y = tonumber(y), z = tonumber(z), base = tonumber(base),
        time = tonumber(t) or 0, name = name, counts = counts }
end

-- 保存した文字から、木の状態を戻す（VCI 全体の持ち主のパソコンで）
local function applySaved(text)
    local fmt, st, w, fs, cs = string.match(tostring(text), "^(%d+);(%d+);([%d%.]+);(%d+);(%d+)")
    if fmt ~= SAVE_FORMAT and fmt ~= "2" then
        print("保存データの形がちがうので、はじめから育てます：" .. tostring(text))
        return
    end
    local rec = parseTree(text)
    HV.setTreeCounts(rec and rec.counts or "") -- 3回目：この木の収穫の記録を戻す
    local savedStage = normalizeStage(tonumber(st))
    if savedStage ~= stage then
        vci.state.Set(STAGE_KEY, savedStage)
        showStage(savedStage) -- ぷるんと、保存していた大きさまで育つ
    end
    water = normalizeWater(tonumber(w))
    vci.state.Set(WATER_KEY, water)
    if savedStage >= MAX_STAGE then
        for i = 1, FRUIT_COUNT do
            local s = tonumber(string.sub(fs, i, i))
            local c = tonumber(string.sub(cs, i, i))
            if c ~= nil and c >= 1 and c <= #RIPE_COLORS then
                vci.state.Set(fruitColorKey(i), c) -- 色を先に決めてから、実の状態を戻す
            end
            if s == FRUIT_GREEN or s == FRUIT_RIPE then
                setFruitState(i, s)
            end
        end
    end
end

-- ───── Day04 2回目：ちがうルームへのおすそわけ ─────
-- しくみ（仕様書 5-2）：
--   ・水やりした人は、自分の記録（VCIストレージの "p" + ID）に、配ったおすそわけの合計を書いていく。
--       b    ：ほかのルームの木の全部に届く分の合計
--       x    ：自分のルーム（自分がオーナーのルーム）の木にだけ上乗せする分の合計
--       from ：b のうち、どのルームで水やりして配ったか（そのルームの木には、ルームの中で直接届けたので、引く）
--   ・置かれている木は、ときどき全員の記録を読み、「この木に届く分の合計」を計算する。
--     前に読んだときから増えた分だけ育つ。前に読んだときの合計は vci.state に残すので、
--     だれもいないあいだに届いた分も、だれかが入ったときにまとめて届く。

-- ルームキーをそのまま保存しないように、計算で別の文字（ルームの目印）に変える（仕様書 5-1）
local function hashText(text)
    local h = 5381
    for i = 1, #text do
        h = (h * 33 + string.byte(text, i)) % 4294967296
    end
    return string.format("%08x", math.floor(h))
end

local roomMark = nil
pcall(function()
    local key = vci.vc.room.GetRoomKey()
    if key ~= nil and tostring(key) ~= "" then
        roomMark = hashText(tostring(key))
    end
end)

local myId, myName = nil, nil
pcall(function()
    local me = vci.vc.room.GetLocalPlayer()
    if tostring(me.GetUserType()) ~= "Anonymous" then
        myId = tostring(me.GetId())
        myName = tostring(me.GetName())
    end
end)
if myId == "" or myId == "nil" then myId = nil end

-- 人ごとの記録の文字：
--   形の番号|名前|最後に書いた時刻|自分のルームの目印|b|x|ルーム:分,ルーム:分,…|今週の番号|収穫（ずっと、色ごと）|収穫（今週、色ごと）
--   形の番号 1（version 0.10 まで）は、うしろの3つがない。読むときは 0 とする
local function parsePlayer(text)
    text = tostring(text)
    local parts, start = {}, 1
    while true do
        local i = string.find(text, "|", start, true)
        if i == nil then
            table.insert(parts, string.sub(text, start))
            break
        end
        table.insert(parts, string.sub(text, start, i - 1))
        start = i + 1
    end
    local fmt = parts[1]
    if (fmt ~= "1" and fmt ~= PLAYER_FORMAT) or #parts < 7 then
        return nil
    end
    local rec = { name = parts[2], seen = tonumber(parts[3]) or 0, own = parts[4],
        b = tonumber(parts[5]) or 0, x = tonumber(parts[6]) or 0, from = {}, order = {},
        week = tonumber(parts[8]) or 0, all = HV.parseCounts(parts[9]), wk = HV.parseCounts(parts[10]) }
    for room, v in string.gmatch(parts[7], "(%w+):([%d%.]+)") do
        if rec.from[room] == nil then
            table.insert(rec.order, room)
        end
        rec.from[room] = tonumber(v) or 0
    end
    return rec
end

local function encodePlayer(rec)
    local parts = {}
    for _, room in ipairs(rec.order) do
        table.insert(parts, room .. ":" .. string.format("%.2f", rec.from[room] or 0))
    end
    local name = string.gsub(tostring(rec.name or ""), "|", "/")
    return PLAYER_FORMAT .. "|" .. name .. "|" .. string.format("%d", math.floor(rec.seen or 0)) .. "|" .. tostring(rec.own or "")
        .. "|" .. string.format("%.2f", rec.b) .. "|" .. string.format("%.2f", rec.x) .. "|" .. table.concat(parts, ",")
        .. "|" .. string.format("%d", math.floor(rec.week or 0))
        .. "|" .. HV.joinCounts(rec.all or {}) .. "|" .. HV.joinCounts(rec.wk or {})
end

-- 3回目：もいだ実で、まだ自分の記録に書いていない数（色ごと。もいだ人のパソコンでためる）
HV.pendingPick = HV.parseCounts("")
HV.lastPickAt = -1000

-- 自分の記録に、まだ書いていない分を足して書く（水やりした人のパソコンで）。
-- 同じパソコンで木が2本以上動いていることもあるので、書く前に毎回読み直して、足してから書く
local flushing = false
local lastFlush = 0

local function flushPlayer(now)
    if flushing or myId == nil or roomMark == nil then
        return
    end
    local hasShare = unsentBroadcast > 0 or unsentBonus > 0
    local hasPick = HV.sum(HV.pendingPick) > 0
    if not hasShare and not hasPick then
        return
    end
    local watering = (now - lastWateringAt) < 0.5
    if watering and now - lastFlush < PLAYER_FLUSH_INTERVAL then
        return -- 水やり中は、15秒に1回
    end
    if hasShare and not watering and now - lastWateringAt < PLAYER_FLUSH_AFTER_STOP then
        return -- 水やりをやめたら、3秒待ってから
    end
    if hasPick and now - HV.lastPickAt < PLAYER_FLUSH_AFTER_STOP then
        return -- 実をもいだら、3秒待ってから（続けてもいだ分をまとめる）
    end
    flushing = true
    lastFlush = now
    local dB, dX = unsentBroadcast, unsentBonus
    unsentBroadcast, unsentBonus = 0, 0
    local dPick = HV.pendingPick
    HV.pendingPick = HV.parseCounts("")

    local function giveBack()
        unsentBroadcast = unsentBroadcast + dB
        unsentBonus = unsentBonus + dX
        for c = 1, HV.COLOR_COUNT do
            HV.pendingPick[c] = HV.pendingPick[c] + dPick[c]
        end
        flushing = false
    end

    vci.storage.Get(PLAYER_TAG .. myId, function(result, value)
        local rec = nil
        if result ~= nil and result.isSuccess and value ~= nil and value ~= "" then
            rec = parsePlayer(value)
        elseif not isMissing(result, value) then
            print("自分の記録が読めませんでした：" .. tostring(result and result.errorType))
            giveBack()
            return
        end
        if rec == nil then
            rec = { b = 0, x = 0, from = {}, order = {}, week = 0, all = HV.parseCounts(""), wk = HV.parseCounts("") }
        end
        rec.name = myName
        rec.seen = safeTime()
        -- 3回目：もいだ実の数を、色ごとに足す（今週が変わっていたら、今週の数は0からにする）
        local thisWeek = HV.weekOf(rec.seen)
        if rec.week ~= thisWeek then
            rec.week = thisWeek
            rec.wk = HV.parseCounts("")
        end
        for c = 1, HV.COLOR_COUNT do
            rec.all[c] = rec.all[c] + dPick[c]
            rec.wk[c] = rec.wk[c] + dPick[c]
        end
        if iAmRoomOwner == true then
            rec.own = roomMark
        end
        rec.b = rec.b + dB
        rec.x = rec.x + dX
        -- このルームから配った分を足して、いちばん前にする（古いルームは、多すぎたら消す）
        rec.from[roomMark] = (rec.from[roomMark] or 0) + dB
        local order = { roomMark }
        for _, room in ipairs(rec.order) do
            if room ~= roomMark and #order < ROOM_HISTORY_MAX then
                table.insert(order, room)
            end
        end
        local from = {}
        for _, room in ipairs(order) do
            from[room] = rec.from[room]
        end
        rec.order, rec.from = order, from

        vci.storage.SetWithTag(PLAYER_TAG .. myId, encodePlayer(rec), PLAYER_TAG, function(r)
            if r == nil or not r.isSuccess then
                print("自分の記録に書けませんでした：" .. tostring(r and r.errorType))
                giveBack()
                return
            end
            flushing = false
            -- 確かめるあいだだけ：もいだ人の札に、自分の収穫の記録を出す（公開の前に消す）
            if DEBUG_VIEW and HV.sum(dPick) > 0 and showNotice ~= nil then
                showNotice("あなたの収穫 ずっと" .. HV.sum(rec.all) .. " 今週" .. HV.sum(rec.wk)
                    .. "\n金" .. rec.all[HV.GOLD] .. " 銀" .. rec.all[HV.SILVER] .. " 虹" .. rec.all[HV.RAINBOW])
            end
        end)
    end)
end

-- 全員の記録を読んで、この木に届く分を計算する（VCI 全体の持ち主のパソコンで）
local nextShareRead = os.clock() + SHARE_READ_FIRST
local reading = false

local function readShares(now)
    if reading or roomMark == nil or now < nextShareRead then
        return
    end
    reading = true
    nextShareRead = now + SHARE_READ_INTERVAL
    vci.storage.GetValuesFromTag(PLAYER_TAG, function(result, list)
        reading = false
        if result == nil or not result.isSuccess or list == nil then
            return
        end
        local total = 0
        local thisWeek = HV.weekOf(safeTime())
        local ownerId = tostring(vci.state.Get(OWNER_ID_KEY))
        local rare = { 0, 0, 0 } -- 3回目：ほかの人が今週収穫した、金・銀・虹の数
        for _, kv in ipairs(list) do
            local rec = parsePlayer(kv.value)
            if rec ~= nil then
                total = total + rec.b - (rec.from[roomMark] or 0)
                if rec.own == roomMark then
                    total = total + rec.x
                end
                if rec.week == thisWeek and tostring(kv.key) ~= PLAYER_TAG .. ownerId then
                    rare[1] = rare[1] + rec.wk[HV.GOLD]
                    rare[2] = rare[2] + rec.wk[HV.SILVER]
                    rare[3] = rare[3] + rec.wk[HV.RAINBOW]
                end
            end
        end
        local rareText = rare[1] .. "," .. rare[2] .. "," .. rare[3]
        if vci.state.Get(HV.BOOST_KEY) ~= rareText then
            vci.state.Set(HV.BOOST_KEY, rareText) -- 水やりする人のパソコンでも使えるように、同期変数に入れる
        end
        local base = vci.state.Get(SHARE_BASE_KEY)
        if type(base) == "number" then
            local d = total - base
            if d > 0 then
                pendingShare = pendingShare + d
            end
            -- 減ったとき（長く来ていない人の記録を消したときなど）は、減った分を無視する（仕様書 5-3）
        end
        -- はじめて読んだとき（新しく置いた木）は、今の合計から数え始める（しまっていた間の分は届かない）
        vci.state.Set(SHARE_BASE_KEY, total)
    end)
end

-- ───── Day04 3回目：めずらしい色を選ぶ・収穫を数える ─────
HV.BOOST_KEY = "rareBoost"           -- ほかの人が今週収穫した 金,銀,虹 の数（同期変数）
HV.PICK_MESSAGE = "Day04SharedTree.picked" -- もいだ人から、木を動かしているパソコンへ「この色をもいだ」

-- 熟すときの色を選ぶ（仕様書 2-3・3-2）。めずらしい色は、ほかの人が今週収穫した数だけ出やすくなる（もとの3倍まで）
HV.pickColor = function()
    local boost = HV.parseCounts(vci.state.Get(HV.BOOST_KEY))
    local rates = HV.TEST_RARE and HV.TEST_RATE or HV.BASE_RATE
    local roll = math.random() * 100
    local sum = 0
    for k, c in ipairs({ HV.GOLD, HV.SILVER, HV.RAINBOW }) do
        local base = rates[c]
        local rate = math.min(base * HV.BOOST_MAX_TIMES, base + HV.BOOST_PER_FRUIT * (boost[k] or 0))
        sum = sum + rate
        if roll < sum then
            return c
        end
    end
    return math.random(1, HV.NORMAL_COUNT) -- のこりは、ふつうの5色で分ける
end

-- 熟した実をもいだとき（もいだ人のパソコンで）
HV.onPicked = function(i)
    local c = HV.colorIndexOf(i)
    if myId ~= nil then
        HV.pendingPick[c] = HV.pendingPick[c] + 1 -- 自分の記録には、あとでまとめて書く
        HV.lastPickAt = os.clock()
    end
    local target = vci.state.Get(INSTANCE_KEY)
    if target ~= nil then
        vci.message.Emit(HV.PICK_MESSAGE, { target = tostring(target), color = c, picker = myId or "" })
    end
end

-- 木を動かしているパソコンが、この木の収穫の記録を数える（仕様書 2-4）
vci.message.On(HV.PICK_MESSAGE, function(sender, name, message)
    if not vci.assets.IsMine or type(message) ~= "table" then return end
    if tostring(message.target) ~= tostring(vci.state.Get(INSTANCE_KEY)) then return end
    local ownerId = vci.state.Get(OWNER_ID_KEY)
    if type(ownerId) ~= "string" or ownerId == "" then return end -- 持ち主なし・ゲストの木は数えない（保存しないため）
    local c = math.floor(tonumber(message.color) or 0)
    if c < 1 or c > HV.COLOR_COUNT then return end
    local room = HV.parseCounts(vci.state.Get(HV.ROOM_KEY))
    room[c] = room[c] + 1
    vci.state.Set(HV.ROOM_KEY, HV.joinCounts(room))
    if tostring(message.picker) ~= ownerId then
        -- ほかの人がもいだ：木の持ち主にも1個（自分の木を自分でもいだときは、もいだ人の記録だけ。仕様書 2-4）
        local got = HV.parseCounts(vci.state.Get(HV.GOT_KEY))
        got[c] = got[c] + 1
        vci.state.Set(HV.GOT_KEY, HV.joinCounts(got))
        local thisWeek = HV.weekOf(safeTime())
        local gotW = HV.parseCounts(vci.state.Get(HV.GOTW_KEY))
        if tonumber(vci.state.Get(HV.GOTWID_KEY)) ~= thisWeek then
            gotW = HV.parseCounts("")
            vci.state.Set(HV.GOTWID_KEY, thisWeek)
        end
        gotW[c] = gotW[c] + 1
        vci.state.Set(HV.GOTW_KEY, HV.joinCounts(gotW))
    end
end)

-- ───── Day04：名乗り・保存・前の持ち主に戻す（仕様書 2-1-2・2-1-3・5-1）─────
-- 保存の key：t + ルームの目印（8文字）+ 持ち主の ID。人とルームの組みあわせごとに1本
local function treeKey(id)
    return "t" .. tostring(roomMark) .. tostring(id)
end

local lastSavedText = nil -- 前に保存した中身（時刻をのぞく）
local lastSaveAt = -1000  -- 前に保存した時刻（os.clock）

-- 持ち主を決める（VCI 全体の持ち主のパソコンで）
local function finishClaim(id, name)
    if vci.state.Get(INSTANCE_KEY) == nil then
        vci.state.Set(INSTANCE_KEY, tostring(math.random(1, 999999999)) .. "-" .. tostring(safeTime()))
    end
    pendingShare = 0 -- 持ち主なしのあいだに届いた分は使わない（仕様書 2-2）
    vci.state.Set(OWNER_NAME_KEY, name)
    vci.state.Set(OWNER_ID_KEY, id)
    vci.state.Set(CLAIMING_KEY, false)
    vci.state.Set(LOADED_KEY, true)
    lastSavedText = nil
end

-- 「このルームで動いている木の持ち主は？」と聞いて、返事を集める（VCI 全体の持ち主のパソコンで）
local activeIds = {}
local askUntil = -1

local function askActive(now)
    activeIds = {}
    askUntil = now + CLAIM.ASK_WAIT
    vci.message.Emit(CLAIM.ASK_MESSAGE, "ask")
end

vci.message.On(CLAIM.ASK_MESSAGE, function(sender, name, message)
    if not vci.assets.IsMine then return end
    local id = vci.state.Get(OWNER_ID_KEY)
    if type(id) == "string" and id ~= "" then
        vci.message.Emit(CLAIM.HERE_MESSAGE, id)
    end
end)

vci.message.On(CLAIM.HERE_MESSAGE, function(sender, name, message)
    if vci.assets.IsMine and os.clock() <= askUntil + 1 then
        activeIds[tostring(message)] = true
    end
end)

local function listHas(text, id)
    for part in string.gmatch(tostring(text or ""), "[^,]+") do
        if part == id then return true end
    end
    return false
end

-- 前の持ち主をさがす（置いてから少しあと。仕様書 2-1-3）
local look = nil   -- { phase = "wait" / "ask", list = 読んだ木のデータ, listDone = 読み終わったか }
local loadedAtClock = os.clock()

-- 場所くらべ（version 0.8）：木は重力で床に落ちて立つので、更新のあとしばらくは高さがちがうことがある。
-- そのため、横の位置（x・z）だけでくらべる。木は横には動かない（Rigidbody で x・z を固定）。
-- 合わなくても、木の位置が届くのがおそいことがあるので、読み込みから 20秒までは、2秒ごとにくらべなおす。
local function finishLook(nowClock)
    local now = safeTime()
    local p = tree.GetPosition()
    local prefix = "t" .. tostring(roomMark)
    local best, bestDist = nil, CLAIM.RESTORE_DISTANCE
    local allow = {}
    for _, kv in ipairs(look.list or {}) do
        local key = tostring(kv.key)
        if string.sub(key, 1, #prefix) == prefix then
            local id = string.sub(key, #prefix + 1)
            local rec = parseTree(kv.value)
            if id ~= "" and rec ~= nil and rec.x ~= nil and not activeIds[id] and now - rec.time <= CLAIM.RESTORE_RECENT then
                local dx, dz = rec.x - p.x, rec.z - p.z
                local d = math.sqrt(dx * dx + dz * dz)
                if d <= bestDist then
                    best, bestDist = { id = id, value = kv.value, rec = rec }, d
                end
                table.insert(allow, id)
            end
        end
    end

    -- 確かめるあいだだけ：さがした結果を札に出す（公開の前に消す。仕様書「5回目」）
    -- version 0.9：どこで数がへったかがわかるように、ふるいにかける順に数を出す
    --   全：タグ tree で読めた数／ルーム：このルームの木／読めた：形が合った／動：今動いている木（はずす）
    --   5分：5分以内に保存された／最新：いちばん新しい保存が何秒前か
    --   形が合わない記録があれば、その終わりの部分を出す（時刻などの書き方を見るため）
    local nAll, nRoom, nParsed, nActive, nRecent = 0, 0, 0, 0, 0
    local newest, badTail, nearest = nil, nil, nil
    for _, kv in ipairs(look.list or {}) do
        nAll = nAll + 1
        local key = tostring(kv.key)
        if string.sub(key, 1, #prefix) == prefix then
            nRoom = nRoom + 1
            local id = string.sub(key, #prefix + 1)
            local rec = parseTree(kv.value)
            if rec == nil or rec.x == nil then
                if badTail == nil then
                    local v = tostring(kv.value)
                    badTail = string.sub(v, math.max(1, #v - 30))
                end
            else
                nParsed = nParsed + 1
                local age = now - rec.time
                if newest == nil or age < newest then newest = age end
                if activeIds[id] then
                    nActive = nActive + 1
                elseif age <= CLAIM.RESTORE_RECENT then
                    nRecent = nRecent + 1
                    local d = math.sqrt((rec.x - p.x) ^ 2 + (rec.z - p.z) ^ 2)
                    if nearest == nil or d < nearest then nearest = d end
                end
            end
        end
    end
    vci.state.Set(CLAIM.NOTE_KEY, (look.err and ("読めない " .. look.err .. "\n") or "")
        .. string.format("全%d ルーム%d 読めた%d 動%d 5分%d", nAll, nRoom, nParsed, nActive, nRecent)
        .. (newest and string.format(" 最新%d秒前", math.floor(newest)) or "")
        .. (nearest and string.format("\n近い%.1fm 高さ%.1f", nearest, p.y) or string.format("\n高さ%.1f", p.y))
        .. (badTail and ("\n" .. badTail) or ""))

    if best == nil and #allow > 0 and nowClock - loadedAtClock < CLAIM.MATCH_UNTIL then
        look.retryAt = nowClock + CLAIM.MATCH_RETRY -- 少し待って、くらべなおす
        return
    end
    look = nil

    if best ~= nil then
        -- 自動で前の持ち主に戻す。おすそわけは、保存してあったところから数える
        print("前の持ち主に戻します：" .. tostring(best.rec.name))
        applySaved(best.value)
        if best.rec.base ~= nil then
            vci.state.Set(SHARE_BASE_KEY, best.rec.base)
        end
        finishClaim(best.id, best.rec.name or "")
        vci.state.Set(LOOKED_KEY, true)
        return
    end

    vci.state.Set(ALLOW_IDS_KEY, table.concat(allow, ","))
    vci.state.Set(LOOKED_KEY, true)
    if myId == nil then
        finishClaim("", "") -- VCI の持ち主がゲスト：名乗らずに育つ。保存しない（仕様書 2-1-2）
    end
end

local function updateLook(now)
    if vci.state.Get(LOOKED_KEY) == true then
        return
    end
    if look == nil then
        if now - loadedAtClock < CLAIM.LOOK_DELAY then
            return
        end
        if roomMark == nil then
            vci.state.Set(LOOKED_KEY, true)
            if myId == nil then finishClaim("", "") end
            return
        end
        look = { list = nil, listDone = false }
        askActive(now)
        vci.storage.GetValuesFromTag(SAVE_TAG, function(result, list)
            if look == nil then return end
            if result ~= nil and result.isSuccess and list ~= nil then
                look.list = list
            else
                print("木のデータが読めませんでした：" .. tostring(result and result.errorType))
                look.err = failText(result) -- 確かめるあいだだけ、札に出す
            end
            look.listDone = true
        end)
        return
    end
    if look.listDone and now > askUntil and (look.retryAt == nil or now >= look.retryAt) then
        if vci.state.Get(OWNER_ID_KEY) ~= nil then
            look = nil -- さがしているあいだに、持ち主が届いた
            return
        end
        finishLook(now)
    end
end

-- 名乗りを受け取る（VCI 全体の持ち主のパソコンで）
local claimJob = nil   -- { id, name, phase = "ask" / "load" }

vci.message.On(CLAIM.CLAIM_MESSAGE, function(sender, name, message)
    if not vci.assets.IsMine or type(message) ~= "table" then return end
    if tostring(message.target) ~= tostring(vci.state.Get(INSTANCE_KEY)) then return end -- ほかの木あて
    if vci.state.Get(OWNER_ID_KEY) ~= nil or vci.state.Get(LOOKED_KEY) ~= true or claimJob ~= nil then return end
    local id, who = tostring(message.id or ""), tostring(message.name or "")
    if id == "" then return end
    -- 名乗れるのは、今の VCI の持ち主と、自動で戻せなかった前の持ち主（仕様書 2-1-2・2-1-3）
    if id ~= myId and not listHas(vci.state.Get(ALLOW_IDS_KEY), id) then
        vci.message.Emit(CLAIM.NOTICE_MESSAGE, { to = id, text = "この木は、出した人が\n水をあげると名乗れます" })
        return
    end
    claimJob = { id = id, name = who, phase = "ask" }
    vci.state.Set(CLAIMING_KEY, true)
    askActive(os.clock())
end)

local function updateClaimJob(now)
    if claimJob == nil or claimJob.phase ~= "ask" or now <= askUntil then
        return
    end
    local job = claimJob
    if activeIds[job.id] then
        -- 同じルームに、この人の木がもう動いている（仕様書 2-1）
        claimJob = nil
        vci.state.Set(CLAIMING_KEY, false)
        vci.message.Emit(CLAIM.NOTICE_MESSAGE, { to = job.id, text = "このルームには、もう\nあなたの木があります" })
        return
    end
    job.phase = "load"
    vci.storage.Get(treeKey(job.id), function(result, value)
        if claimJob ~= job then return end
        claimJob = nil
        if result ~= nil and result.isSuccess and value ~= nil and value ~= "" then
            applySaved(value) -- このルームの木の続きから
        elseif not isMissing(result, value) then
            -- 読めなかった：データがあるかもしれないので、芽から始めない（上書きしてしまうため）
            print("保存データが読めませんでした：" .. failText(result) .. " " .. tostring(result and result.errorMessage))
            vci.state.Set(CLAIMING_KEY, false) -- もう一度水をあげると、また読む
            vci.message.Emit(CLAIM.NOTICE_MESSAGE, { to = job.id, text = "読みこめませんでした\n" .. failText(result) })
            return
        end
        vci.state.Set(SHARE_BASE_KEY, false) -- しまっていたあいだの分は届かない（次に読んだときの合計から数える）
        finishClaim(job.id, job.name)
    end)
end

-- 持ち主なしの木に水やりしたとき、名乗りを送る（水やりしている人のパソコンで）
local lastClaimSend = -1000
requestClaim = function(now)
    if myId == nil or now - lastClaimSend < CLAIM.CLAIM_SEND_INTERVAL then
        return
    end
    local target = vci.state.Get(INSTANCE_KEY)
    if target == nil or vci.state.Get(LOOKED_KEY) ~= true or vci.state.Get(CLAIMING_KEY) == true then
        return
    end
    lastClaimSend = now
    vci.message.Emit(CLAIM.CLAIM_MESSAGE, { target = tostring(target), id = myId, name = myName })
end

vci.message.On(CLAIM.NOTICE_MESSAGE, function(sender, name, message)
    if type(message) == "table" and myId ~= nil and tostring(message.to) == myId and showNotice ~= nil then
        showNotice(tostring(message.text))
    end
end)

-- 変わったところがあれば保存する。変わっていなくても、1分ごとに「まだ置いてある」と保存する
local lastSaveCheck = 0

local function saveIfChanged(now)
    if now - lastSaveCheck < SAVE_CHECK_INTERVAL then
        return
    end
    lastSaveCheck = now
    local id = vci.state.Get(OWNER_ID_KEY)
    if type(id) ~= "string" or id == "" or not isLoaded() or roomMark == nil then
        return
    end
    local text = encodeTree(false)
    if text == lastSavedText and now - lastSaveAt < CLAIM.HEARTBEAT_INTERVAL then
        return
    end
    lastSavedText = text
    lastSaveAt = now
    vci.storage.SetWithTag(treeKey(id), encodeTree(true), SAVE_TAG, function(result)
        if result == nil or not result.isSuccess then
            print("保存できませんでした：" .. tostring(result and result.errorType) .. " " .. tostring(result and result.errorMessage))
            lastSavedText = nil -- 次の確認のときに、もう一度保存する
        end
    end)
end

-- VCI 全体の持ち主のパソコンだけで、くり返し動く
function update()
    local now = os.clock()
    if vci.state.Get(INSTANCE_KEY) == nil then
        vci.state.Set(INSTANCE_KEY, tostring(math.random(1, 999999999)) .. "-" .. tostring(safeTime()))
    end
    if vci.state.Get(OWNER_ID_KEY) == nil then
        -- 持ち主なし：前の持ち主をさがす → 名乗りを待つ
        updateLook(now)
        updateClaimJob(now)
        if vci.state.Get(LOOKED_KEY) == true and myName ~= nil and vci.state.Get(CLAIM_NAME_KEY) ~= myName then
            vci.state.Set(CLAIM_NAME_KEY, myName) -- 札に出す「名乗れる人」（VCI の持ち主が変わったら書きかえる）
        end
        return
    end
    readShares(now)
    applyPendingShare(now)
    saveIfChanged(now)
end

-- ───── Day04：名前の札 ─────
local labelFront = vci.assets.GetTransform("NameLabelFront")
local labelBack = vci.assets.GetTransform("NameLabelBack")
local nameBoard = vci.assets.GetTransform("NameBoard")
local LABEL_ABOVE = 0.25     -- 木のてっぺんから、どれだけ上に出すか（m）
local LABEL_GAP = 0.012      -- 文字を板から、どれだけ離すか（m）。表と裏が重ならないように
local BOARD_HEIGHT = 0.24    -- 板の高さ（m）
local BOARD_DEPTH = 0.01     -- 板の厚さ（m）
local BOARD_CHAR_WIDTH = 0.18  -- 日本語1文字あたりの板の幅（m）。英数字はその6割（version 0.3 で 0.13 から広げた）
local BOARD_MARGIN = 0.25    -- 板の左右のよゆう（合計、m）

local LINE_HEIGHT = 0.15     -- 1行の高さの目安（m。文字の大きさが1倍のとき）
local SMALL_TEXT = 0.6       -- 持ち主なしの案内やお知らせは、文字を小さくする（長いので）

-- 文字の長さと行の数に合わせて、板の大きさを変える（文字が出ないときは板もかくす）
local function fitBoard(text, scale)
    if text == "" then
        nameBoard.SetLocalScale(Vector3.__new(0, 0, 0))
        return
    end
    local longest, lines = 0, 0
    for line in string.gmatch(text, "[^\n]+") do
        lines = lines + 1
        local count = 0
        for i = 1, #line do
            local b = string.byte(line, i)
            if b < 0x80 then
                count = count + 0.6      -- 英数字
            elseif b >= 0xC0 then
                count = count + 1        -- 日本語など（1文字の始まりのバイトだけ数える）
            end
        end
        longest = math.max(longest, count)
    end
    local width = math.max(0.4, math.min(3.0, longest * BOARD_CHAR_WIDTH * scale + BOARD_MARGIN))
    local height = math.max(BOARD_HEIGHT, lines * LINE_HEIGHT * scale + 0.09)
    nameBoard.SetLocalScale(Vector3.__new(width, height, BOARD_DEPTH))
end

local noticeText, noticeUntil = nil, nil

local function updateLabelText()
    local text, scale = "", 1
    if noticeText ~= nil then
        text, scale = noticeText, SMALL_TEXT
    elseif isLoaded() then
        local name = vci.state.Get(OWNER_NAME_KEY)
        if type(name) == "string" and name ~= "" then
            text = name .. "さんの木"
            if DEBUG_VIEW then
                -- 確かめるあいだだけ：この木の収穫の記録（公開の前に消す。仕様書「5回目」）
                local got = HV.parseCounts(vci.state.Get(HV.GOT_KEY))
                local gotW = HV.parseCounts(vci.state.Get(HV.GOTW_KEY))
                local room = HV.parseCounts(vci.state.Get(HV.ROOM_KEY))
                text = text .. "\nもいでもらった " .. HV.sum(got) .. "（今週" .. HV.sum(gotW) .. "）"
                    .. "\nこの木でもがれた " .. HV.sum(room)
                    .. "（金" .. room[HV.GOLD] .. " 銀" .. room[HV.SILVER] .. " 虹" .. room[HV.RAINBOW] .. "）"
                scale = 0.7
            end
        end
    elseif vci.state.Get(LOOKED_KEY) ~= true or vci.state.Get(CLAIMING_KEY) == true then
        text = "よみこみ中…"
    else
        -- 持ち主なし（仕様書 2-1-2）
        local who = vci.state.Get(CLAIM_NAME_KEY)
        if type(who) == "string" and who ~= "" then
            text = who .. "さんが水をあげると\n" .. who .. "さんの木になります"
        else
            text = "持ち主なしの木です"
        end
        local note = vci.state.Get(CLAIM.NOTE_KEY) -- 確かめるあいだだけ（公開の前に消す）
        if DEBUG_VIEW and type(note) == "string" and note ~= "" then
            text = text .. "\n" .. note
        end
        scale = SMALL_TEXT
    end
    -- その人の画面だけで書きかえる（名前は同期変数で全員に届くので、全員がそれぞれ書きかえる）
    vci.assets.SetText("NameLabelFront", text)
    vci.assets.SetText("NameLabelBack", text)
    setScale(labelFront, scale)
    setScale(labelBack, scale)
    fitBoard(text, scale)
end

-- 名乗れなかったときなど、その人の札にだけ、少しのあいだお知らせを出す
showNotice = function(text)
    noticeText = text
    noticeUntil = os.clock() + CLAIM.NOTICE_SECONDS
    updateLabelText()
end

updateLabelText()
vci.state.Bind(OWNER_NAME_KEY, function() updateLabelText() end)
vci.state.Bind(LOADED_KEY, function() updateLabelText() end)
vci.state.Bind(LOOKED_KEY, function() updateLabelText() end)
vci.state.Bind(CLAIM_NAME_KEY, function() updateLabelText() end)
vci.state.Bind(CLAIMING_KEY, function() updateLabelText() end)
vci.state.Bind(CLAIM.NOTE_KEY, function() updateLabelText() end)
vci.state.Bind(HV.GOT_KEY, function() updateLabelText() end)
vci.state.Bind(HV.GOTW_KEY, function() updateLabelText() end)
vci.state.Bind(HV.ROOM_KEY, function() updateLabelText() end)

local function updateLabelPosition()
    if noticeUntil ~= nil and os.clock() > noticeUntil then
        noticeText, noticeUntil = nil, nil
        updateLabelText()
    end
    local p = tree.GetPosition()
    local u = tree.GetNormalizedUp()
    local h = STAGE_HEIGHTS[stage] + LABEL_ABOVE
    local cx, cy, cz = p.x + u.x * h, p.y + u.y * h, p.z + u.z * h
    nameBoard.SetPosition(Vector3.__new(cx, cy, cz))
    -- 表の文字（表から読む）は板の手前（木の後ろ向き側）、裏の文字は板の向こう側に置く
    local f = tree.GetNormalizedForward()
    labelFront.SetPosition(Vector3.__new(cx - f.x * LABEL_GAP, cy - f.y * LABEL_GAP, cz - f.z * LABEL_GAP))
    labelBack.SetPosition(Vector3.__new(cx + f.x * LABEL_GAP, cy + f.y * LABEL_GAP, cz + f.z * LABEL_GAP))
end

-- ───── Day04 4回目：看板（仕様書 2-5・3-2）─────
-- 木の根元から 1.5m 横に立つ。約8秒ごとに「今週」→「ずっと」→「あなたの記録」→「このルーム」と切りかわる。
-- 数は、見ている人それぞれのパソコンで、約1分ごとに保存場所から読んで数える（見ている人ごとに「あなたの記録」がちがうため）。
-- ローカル変数をふやさないよう、SIGN にまとめる
local SIGN = {
    board = vci.assets.GetTransform("Sign"),
    textFront = vci.assets.GetTransform("SignTextFront"),
    textBack = vci.assets.GetTransform("SignTextBack"),
    SIDE = 1.5,              -- 木の根元から横にどれだけ離すか（m）
    CENTER_HEIGHT = 1.0,     -- 板のまん中の高さ（地面から、m）
    GAP = 0.013,             -- 文字を板から離す（m）
    PAGE_SECONDS = 8.0,      -- ページを切りかえる間隔（秒）
    READ_FIRST = 3.0,        -- 読み込んでから、はじめて数を読むまで（秒）
    READ_INTERVAL = 60.0,    -- 数を読みなおす間隔（秒）
    TOP = 10,                -- ランキングに出す人数
    NAME_CHARS = 8,          -- 名前は、この文字数までにする（板からはみ出さないように）
    -- 確かめるあいだだけ：ランキングに足す練習用の人の数（保存場所には書かない。看板の上だけ）。公開の前に 0 にする
    TEST_FAKE_PEOPLE = 0, 
    data = nil, nextRead = os.clock() + 3.0, reading = false, shownText = nil,
}

-- 名前を短くする（日本語も1文字ずつ数える）
SIGN.shortName = function(name)
    local out, n = "", 0
    for ch in string.gmatch(tostring(name or ""), "[\1-\127\194-\244][\128-\191]*") do
        n = n + 1
        if n > SIGN.NAME_CHARS then
            return out .. "…"
        end
        out = out .. ch
    end
    return out
end

-- 点数の高い順にならべて、順位をつける（同じ点数は同じ順位）
SIGN.rank = function(people, field)
    local list = {}
    for id, p in pairs(people) do
        if p[field] > 0 then
            table.insert(list, { id = id, name = p.name, score = p[field] })
        end
    end
    table.sort(list, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        return tostring(a.name) < tostring(b.name)
    end)
    local rankOf = {}
    for k, e in ipairs(list) do
        if k > 1 and list[k - 1].score == e.score then
            e.rank = list[k - 1].rank
        else
            e.rank = k
        end
        rankOf[e.id] = e.rank
    end
    return list, rankOf
end

-- 保存場所から読んだ記録で、人ごとの数（ずっと・今週・色ごと）と、このルームの合計を数える
SIGN.compute = function(playerList, treeList)
    local thisWeek = HV.weekOf(safeTime())
    local people = {}
    local function person(id)
        if people[id] == nil then
            people[id] = { name = "", all = 0, week = 0, colors = HV.parseCounts("") }
        end
        return people[id]
    end
    for _, kv in ipairs(playerList or {}) do
        local rec = parsePlayer(kv.value)
        local key = tostring(kv.key)
        if rec ~= nil and string.sub(key, 1, 1) == PLAYER_TAG then
            local p = person(string.sub(key, 2))
            if rec.name ~= nil and rec.name ~= "" then p.name = rec.name end
            p.all = p.all + HV.sum(rec.all)
            if rec.week == thisWeek then p.week = p.week + HV.sum(rec.wk) end
            for c = 1, HV.COLOR_COUNT do p.colors[c] = p.colors[c] + rec.all[c] end
        end
    end
    local room = HV.parseCounts("")
    for _, kv in ipairs(treeList or {}) do
        local key = tostring(kv.key)
        local rec = parseTree(kv.value)
        if rec ~= nil and #key > 9 then
            -- key：t + ルームの目印（8文字）+ 持ち主の ID
            local p = person(string.sub(key, 10))
            if p.name == "" and rec.name ~= nil then p.name = rec.name end
            local wid, got, gotW, roomCounts = HV.splitTreeCounts(rec.counts)
            p.all = p.all + HV.sum(got)
            if wid == thisWeek then p.week = p.week + HV.sum(gotW) end
            for c = 1, HV.COLOR_COUNT do p.colors[c] = p.colors[c] + got[c] end
            if string.sub(key, 2, 9) == tostring(roomMark) then
                for c = 1, HV.COLOR_COUNT do room[c] = room[c] + roomCounts[c] end
            end
        end
    end
    -- 確かめるあいだだけ：練習用の人（看板の上だけ。保存場所には書かない）
    for k = 1, SIGN.TEST_FAKE_PEOPLE do
        people["test" .. k] = { name = "れんしゅう" .. k, all = 3 * (SIGN.TEST_FAKE_PEOPLE + 1 - k),
            week = SIGN.TEST_FAKE_PEOPLE + 1 - k, colors = HV.parseCounts("") }
    end
    local weekList, weekRank = SIGN.rank(people, "week")
    local allList, allRank = SIGN.rank(people, "all")
    SIGN.data = { people = people, weekList = weekList, weekRank = weekRank,
        allList = allList, allRank = allRank, room = room }
end

SIGN.read = function(now)
    if SIGN.reading or now < SIGN.nextRead then
        return
    end
    SIGN.reading = true
    SIGN.nextRead = now + SIGN.READ_INTERVAL
    vci.storage.GetValuesFromTag(PLAYER_TAG, function(r1, players)
        local okPlayers = (r1 ~= nil and r1.isSuccess) or (r1 ~= nil and resultFailedBecauseNotFound(r1))
        vci.storage.GetValuesFromTag(SAVE_TAG, function(r2, trees)
            SIGN.reading = false
            if not okPlayers then
                players = {}
            end
            SIGN.compute(players, trees)
        end)
    end)
end

SIGN.colorLine = function(counts, from, to)
    local parts = {}
    for c = from, to do
        table.insert(parts, HV.COLOR_NAMES[c] .. counts[c])
    end
    return table.concat(parts, " ")
end

SIGN.rankingPage = function(title, list, unit)
    local lines = { title }
    if #list == 0 then
        table.insert(lines, "")
        table.insert(lines, "まだ記録がありません")
    end
    for k = 1, math.min(SIGN.TOP, #list) do
        local e = list[k]
        table.insert(lines, string.format("%2d位 ", e.rank) .. SIGN.shortName(e.name) .. "  " .. e.score .. unit)
    end
    return table.concat(lines, "\n")
end

SIGN.pageText = function(page)
    local d = SIGN.data
    if d == nil then
        return "よみこみ中…"
    end
    local text
    if page == 0 then
        text = SIGN.rankingPage("今週の収穫ランキング", d.weekList, "個")
    elseif page == 1 then
        text = SIGN.rankingPage("ずっとの収穫ランキング", d.allList, "個")
    elseif page == 2 then
        if myId == nil then
            text = "あなたの記録\n\nゲストのときは\n記録されません"
        else
            local me = d.people[myId] or { all = 0, week = 0, colors = HV.parseCounts("") }
            text = "あなたの記録\n\n今週 " .. me.week .. "個"
                .. (d.weekRank[myId] and ("（" .. d.weekRank[myId] .. "位）") or "")
                .. "\nずっと " .. me.all .. "個"
                .. (d.allRank[myId] and ("（" .. d.allRank[myId] .. "位）") or "")
                .. "\n\n" .. SIGN.colorLine(me.colors, 1, 5)
                .. "\n" .. SIGN.colorLine(me.colors, 6, 8)
        end
    else
        text = "このルームの合計\n\n" .. HV.sum(d.room) .. "個"
            .. "\n\n" .. SIGN.colorLine(d.room, 1, 5)
            .. "\n" .. SIGN.colorLine(d.room, 6, 8)
    end
    if DEBUG_VIEW and HV.TEST_WEEK_SECONDS ~= nil and page >= 2 then
        -- 確かめるあいだだけ：次の「今週」の区切りまで（公開の前に消す）
        -- ランキングの画面は10行ならんでいっぱいなので、行が少ない画面にだけ出す
        local t = safeTime()
        local left = HV.TEST_WEEK_SECONDS - (math.floor(t) % HV.TEST_WEEK_SECONDS)
        text = text .. "\n\n（テスト）区切りまで あと" .. left .. "秒"
    end
    return text
end

SIGN.update = function(now)
    -- 板と文字を、木の横に動かす（木は回らないので、向きは組み立てたときのまま）
    local p = tree.GetPosition()
    local r = tree.GetNormalizedRight()
    local u = tree.GetNormalizedUp()
    local f = tree.GetNormalizedForward()
    local cx = p.x + r.x * SIGN.SIDE + u.x * SIGN.CENTER_HEIGHT
    local cy = p.y + r.y * SIGN.SIDE + u.y * SIGN.CENTER_HEIGHT
    local cz = p.z + r.z * SIGN.SIDE + u.z * SIGN.CENTER_HEIGHT
    SIGN.board.SetPosition(Vector3.__new(cx, cy, cz))
    SIGN.textFront.SetPosition(Vector3.__new(cx - f.x * SIGN.GAP, cy - f.y * SIGN.GAP, cz - f.z * SIGN.GAP))
    SIGN.textBack.SetPosition(Vector3.__new(cx + f.x * SIGN.GAP, cy + f.y * SIGN.GAP, cz + f.z * SIGN.GAP))

    SIGN.read(now)
    -- 文字は、0.5秒に1回だけ作りなおし、変わったときだけ書きかえる
    local tick = math.floor(now * 2)
    if tick == SIGN.lastTick then
        return
    end
    SIGN.lastTick = tick
    local page = math.floor(now / SIGN.PAGE_SECONDS) % 4
    local text = SIGN.pageText(page)
    if text ~= SIGN.shownText then
        SIGN.shownText = text
        vci.assets.SetText("SignTextFront", text)
        vci.assets.SetText("SignTextBack", text)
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
    sendShare(now)           -- Day04：同じルームのほかの木へのおすそわけ
    flushPlayer(now)         -- Day04 2回目：ちがうルームの木へのおすそわけを、自分の記録に書く
    updateLabelPosition()    -- Day04：名前の札を木の上に
    SIGN.update(now)         -- Day04 4回目：看板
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
