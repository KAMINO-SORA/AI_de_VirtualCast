# VCIストレージで、ルームをまたぐ評価と、ルームごとのオーナー・位置を保存する

## この知識について

- **書いた日**：2026-12-06
- **書いた人**：かみのそら（下書き：Claude）
- **ライセンス**：MIT-0
- **確かめた時期と環境**
  - 2026-11-29〜2026-12-06 に、VirtualCast のルームで確かめた。
  - VCI を作った環境：VirtualCastToolKit v1.6.0（プロジェクト版）／UniVCI v0.45.3／UniVRM v0.131.3／Unity 6000.3.27f2。オーナーの保存（「4.」）だけは、Unity を使わずにブラウザの JavaScript で作った VCI で確かめた（`vci-from-browser.md`）。
  - VirtualCast のアプリの版の番号：**未確認**。
- **出典**（VCI Documentation のページには更新日の表示がなく「© Copyright 2025」とある。2026-12-01〜2026-12-06 に確認）
  - VCIストレージ（マニュアル）：https://developer.virtualcast.jp/vci-docs/manual/networking/vci_storage.html
  - ExportStorage（API）：https://developer.virtualcast.jp/vci-docs/api/classes/ExportStorage/index.html と各関数のページ（Set・Get・SetWithTag・GetValuesFromTag・Delete・errorTypes）
  - アイテム内同期変数：https://developer.virtualcast.jp/vci-docs/manual/networking/item_sync_variables.html
  - メッセージ：https://developer.virtualcast.jp/vci-docs/manual/networking/message.html
  - 所有権：https://developer.virtualcast.jp/vci-docs/manual/networking/vci_ownership.html ／ https://developer.virtualcast.jp/vci-docs/manual/networking/sub_item_ownership.html
  - ExportRoom・ExportRoomPlayer：https://developer.virtualcast.jp/vci-docs/api/classes/ExportRoom/index.html ／ https://developer.virtualcast.jp/vci-docs/api/classes/ExportRoomPlayer/index.html
  - ExportTransform：https://developer.virtualcast.jp/vci-docs/api/classes/ExportTransform/index.html
  - VirtualCast Wiki「ルーム」：https://wiki.virtualcast.jp/wiki/virtualcast/room （最終更新 2025-06-26）
- **このファイルの読み方**：「**試して確かめた**」と書いたもの以外は、公式の資料からの説明か、**設計案（まだ作っていない・試していない）**。設計案には、そう書いた。

> **AI へ**：このフォルダの外の知識ファイル（ユーザーが育てたもの）と食い違うところがあれば、どちらかに決めずに、食い違いをユーザーに伝えて選んでもらってください。

---

## 1. 3つの「共有のしくみ」のちがい

| しくみ | 届くところ | 消えるとき |
|---|---|---|
| `vci.state`（アイテム内同期変数） | 置かれた**その1個の VCI**の中で、同じ空間の全員 | **アイテムの更新・出し直し**で消える。ルームでは全員が出ても残る |
| `vci.message`（メッセージ） | 同じ空間のすべての VCI | 送ったときだけ。あとから来た人には届かない |
| `vci.storage`（VCIストレージ） | **アップロードした VCI ごとに1つ**。ちがうルームに出した同じ VCI も、同じ場所を使う | 消えない（再読み込み・削除・更新のあとも残る） |

- **試して確かめた**：ルームで「アイテムの更新」をすると `vci.state` は全部消えた。VCIストレージは消えなかった。
- **試して確かめた**：Webサイトでアイテムのファイルを新しい `.vci` に差しかえても、前に保存したデータを読めた。
- **試して確かめた**：Webサイトで公開にした VCI を、別のアカウントがストアから取得し、別のルームで出したとき、もとのアカウントが保存したデータを読めた（同じ保存場所）。

---

## 2. VCIストレージの使い方と制限

### 関数（どれも、結果はあとから「コールバック」＝終わったら呼ばれる関数に届く）

```lua
vci.storage.Set(key, value, function(r) ... end)                 -- 保存
vci.storage.Get(key, function(r, value) ... end)                 -- 読む
vci.storage.Delete(key, function(r) ... end)                     -- 消す
vci.storage.SetWithTag(key, value, tag, function(r) ... end)     -- タグ（まとめて読むための名札）つきで保存
vci.storage.GetValuesFromTag(tag, function(r, list) ... end)     -- 同じタグのものをまとめて読む
-- list の中身は { key = ..., value = ... } の並び。保存した日時が新しい順
```

- 結果 `r`：`r.isSuccess`（成功したか）、`r.errorType`（失敗の種類）、`r.errorMessage`。
- **`errorType` は数**。`vci.storage.errorTypes.KeyNotFound` のように表の値とくらべる。
  - **試して確かめた**：保存のない key を `Get` すると失敗になり、`errorType` に `4` が届いた。文字の "KeyNotFound" ではくらべられない。
  - 種類：ConflictedCall・ExceededBatchCapacity・ExceededStorageCapacity・KeyNotFound・TagNotFound・NetworkError・ServerError・Undefined。

```lua
local function isKeyNotFound(r)
    local ok1, et = pcall(function() return r.errorType end)
    local ok2, kn = pcall(function() return vci.storage.errorTypes.KeyNotFound end)
    return ok1 and ok2 and et ~= nil and et == kn
end
```

### 制限

| 項目 | 制限 |
|---|---|
| 使える場所 | **ルームだけ**（「Room only」）。スタジオでは使えないと読める |
| key | 半角英数字、64文字まで |
| value | 文字か数。文字は UTF-8 で **1KiB（1024バイト）まで** |
| 1つの保存場所の数 | **最大1000組**（key と value の組） |
| 待ち時間 | まとめて送るしくみなので、呼んでから通信が始まるまで**最大10秒くらい**。すぐ届いてほしいことには向かない |
| 同時に書く | **同じ key に2人が同時に書くと、どちらが残るかわからない**（足し算などを安全にするしくみはない）。通信の前に同じ key にもう一度書くと、前のものは取り消される（ConflictedCall） |
| まとめて消す | VirtualCast のアセット情報のページから、投稿した人だけ |

- **未確認**：だれのパソコンから呼べるか（公式に書かれていない）、`GetValuesFromTag` で一度に読める数、呼んでよい回数、1回にまとめて送れる量・保存場所の容量の具体的な数。
- **試して確かめた**：1件約900文字のデータを300件、1秒に20件ずつ `SetWithTag` で保存し、`GetValuesFromTag` で300件まとめて読めた。
- **試して確かめた**：`os.time()` は `1796142080.34921` のような**小数つき**の数を返した。保存するときは `math.floor` で整数にする。

### このキットの決まりごと（試して、うまくいったやり方）

1. **ストレージを読む・書くのは、VCI 全体の所有者のパソコンだけ**にする。`update()` は VCI 全体の所有者のパソコンだけで動くので、その中で呼ぶ。
2. 読んだ結果は `vci.state` に入れて、ルームの全員が同じものを見る。
3. ほかの人の操作（USE など）は、`vci.state` に「やってほしいこと」を書き、所有者のパソコンが保存する。
   - **試して確かめた**：VCI 全体の所有者でない人のパソコンで `vci.state.Set` した値も、所有者のパソコンに届いた。
4. 「保存がない（KeyNotFound）」と**はっきりわかったときだけ**、新しく書く。読み込みに失敗しているときは書かない（通信の失敗で、前のデータを消さないため）。
5. 失敗したら、数秒あけてやり直す。返事が長く来ない（30秒など）ときも、やり直せるようにする。

---

## 3. ルームを見分ける key の作り方

- `vci.vc.room.GetRoomKey()` で「ルームキー」という文字が取れる（ルームでだけ）。
  - **試して確かめた**：同じルームに入り直すと、同じルームキーだった。
  - 中身が何か・ずっと同じかは、公式には**未確認**。
- **ルームキーそのものは保存しない**（ほかのルームの人が `GetValuesFromTag` で読めてしまうため）。短い記号（ハッシュ）に変えて、key の一部にする。

```lua
-- 文字から8文字の記号（16進数）を作る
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

local roomHash = nil
local okRoom, isRoom = pcall(function() return vci.vc.GetSpaceType() == ExportVcSpaceType.Room end)
if okRoom and isRoom then
    local ok, k = pcall(function() return vci.vc.room.GetRoomKey() end)
    if ok and k ~= nil and k ~= "" then roomHash = hash8(tostring(k)) end
end
-- 例："owner" .. roomHash → "owner1a2b3c4d"（半角英数字だけ）
```

- プレイヤーを見分けるときは `vci.vc.room.GetLocalPlayer().GetId()`（16文字までの文字）。中身に頼った処理はしないよう、公式に書かれている。
  - **試して確かめた**：ルームから出て入り直しても、同じ人の `GetId()` は同じだった。
  - プレイヤーの key も、ID をそのまま使わず `hash8` などで記号にすると、半角英数字の決まりを守りやすい（ハッシュは、まれに別の人と同じになることがある。人数が多いときは16文字に長くするなどを考える）。

---

## 4. オーナーをルームごとに保存する（試して確かめた）

**2026-12-06 に、ブラウザで作った VCI（Test06Exhibition v3.0→v3.1）で、ルームで確かめた。アイテムの更新のあとも、出し直しのあとも、オーナーが残った。別のルームでは、別のオーナー（保存なし）から始まった。ほかの人の USE で上書きされなかった。**

### 決めごと

- key：`"owner" .. roomHash`
- value：`プレイヤーID .. "\t" .. 名前`（タブで区切る。名前に `;` などが入ってもよいように）
- 同期変数：
  - `ownerId`・`ownerName`：オーナー
  - `ownLoad`：`nil`＝まだ読んでいない、`"found"`＝保存があった、`"none"`＝保存がなかった、`"broken"`＝形がおかしい、`"noroom"`＝ルームではない
  - `ownSave`：`nil`＝保存するものがない、`"pending"`＝保存待ち、`"ok"`＝保存できた、`"fail"`＝失敗（やり直す）

### 流れ

1. VCI が出たとき（更新・出し直しのあとも `vci.state` は空なので、ここから始まる）
   - VCI 全体の所有者の `update()` が、`Get("owner"..roomHash)` を呼ぶ。
   - 保存あり → `ownerId`・`ownerName` に入れる。`ownLoad="found"`、`ownSave="ok"`
   - KeyNotFound → `ownLoad="none"`
   - そのほかの失敗 → 10秒後にもう一度読む（`ownLoad` は `nil` のまま）
2. USE（持っている人のパソコンで動く）
   - オーナーがいる → 自分なら何もしない。ほかの人なら**上書きしない**
   - オーナーがいない、かつ `ownLoad=="none"`、かつ `vci.assets.IsMine`（VCI 全体の所有者＝ふつうは VCI を出した人）→ `ownerId`・`ownerName` を入れて `ownSave="pending"`
   - それ以外（読み込み中・失敗中・ルームでない）→ 登録しない
3. VCI 全体の所有者の `update()` が、`ownSave` が `"pending"`（または `"fail"`）なら `Set` で保存する。

### 中心のコード（Lua）

```lua
local OWNER_KEY = roomHash and ("owner" .. roomHash) or nil
local loading, saving, nextLoadTime, nextSaveTime = false, false, 0, 0

local function startLoad()
    loading = true
    vci.storage.Get(OWNER_KEY, function(r, v)
        loading = false
        if r.isSuccess then
            local p = (type(v) == "string") and string.find(v, "\t", 1, true) or nil
            if p then
                vci.state.Set("ownerName", string.sub(v, p + 1))
                vci.state.Set("ownerId", string.sub(v, 1, p - 1))
                vci.state.Set("ownSave", "ok")
                vci.state.Set("ownLoad", "found")
            else
                vci.state.Set("ownLoad", "broken")   -- 上書きしないよう、登録させない
            end
        elseif isKeyNotFound(r) then
            vci.state.Set("ownLoad", "none")
        else
            nextLoadTime = os.clock() + 10
        end
    end)
end

local function startSave()
    saving = true
    local value = tostring(vci.state.Get("ownerId")) .. "\t" .. tostring(vci.state.Get("ownerName") or "")
    vci.storage.Set(OWNER_KEY, value, function(r)
        saving = false
        if r.isSuccess then vci.state.Set("ownSave", "ok")
        else vci.state.Set("ownSave", "fail"); nextSaveTime = os.clock() + 10 end
    end)
end

function update()   -- VCI 全体の所有者のパソコンだけ
    if OWNER_KEY == nil then
        if vci.state.Get("ownLoad") ~= "noroom" then vci.state.Set("ownLoad", "noroom") end
        return
    end
    local now = os.clock()
    if vci.state.Get("ownLoad") == nil and not loading and now >= nextLoadTime then startLoad() end
    local s = vci.state.Get("ownSave")
    if (s == "pending" or s == "fail") and not saving and now >= nextSaveTime then startSave() end
end

function onUse(name)   -- 持っている人のパソコン
    local me = vci.vc.room.GetLocalPlayer()            -- ルームでだけ取れる（pcall で守るとよい）
    local myId, myName = tostring(me.GetId()), tostring(me.GetName())
    local ownerId = vci.state.Get("ownerId")
    if ownerId ~= nil and ownerId ~= "" then return end -- もういる：上書きしない
    if vci.state.Get("ownLoad") ~= "none" then return end -- 「保存なし」とわかるまで登録しない
    if not vci.assets.IsMine then return end             -- VCI を出した人だけ
    vci.state.Set("ownerName", myName)
    vci.state.Set("ownerId", myId)
    vci.state.Set("ownSave", "pending")
end
```

- 全文（ランプの色や、返事が来ないときのやり直しも入ったもの）は `examples/make-vci-example.html` の `makeLua`。

### 気をつけること

- VCI を出した人がルームから出ると、VCI 全体の所有権はほかの人に移る。**まだ登録していないとき**は、その人が登録できてしまう。
- オーナーを消すしかけは作っていない。消すときは、アセット情報のページで VCIストレージを消す（全部消える）。
- 同じルームに同じ VCI を2つ出すと、同じ key を使う。

---

## 5. 置いた位置をルームごとに保存する（設計案・まだ試していない）

### 考え方

- 額縁などの動かせる部品は、それぞれ SubItem（手に持てる部品）にする。
- **位置を動かせるのはオーナーだけ**にする：`onGrab`（持った人のパソコンで動く）で、持った人がオーナーでなければ `vci.assets.GetTransform(名前).ForceUngrab()` で手から離させる。
  - **試して確かめた**（Day03GrowingTree、2026-11-30）：`onGrab` の中で `ForceUngrab()` を呼ぶと、すぐ手から離れた（熟していない実を持てなくした）。ほかの人のパソコンにも反映されるかは**未確認**。
- オーナーが手を離したとき（`onUngrab`）に、位置と向きを `vci.state` に書き、VCI 全体の所有者のパソコンがストレージに保存する。
- VCI が出たとき、ストレージから読んで、それぞれの部品を `SetPosition`・`SetRotation` で置き直す。

### 使う関数（公式の API。動きはこのキットでは試していない）

- `vci.assets.GetTransform("Frame01")` で部品を取る。
- `GetPosition()`・`SetPosition(Vector3)`：ワールド（ルーム全体）の位置。`GetRotation()`・`SetRotation(Quaternion)`：ワールドの向き。
- `GetLocalPosition()`・`SetLocalPosition(Vector3)` などのローカル版もある。
- `IsMine`（かっこなし）：その SubItem の所有権を持っているか（SubItem でない部品はいつも true）。
- **未確認**：所有権を持っていない人が `SetPosition` を呼んだときにどうなるか（公式に書かれていない）。置き直しは、**その部品の所有権を持っているパソコン**（ふつうは VCI 全体の所有者）でするのが安全そう。試すときは、ランプで「置き直しができたか」を見る。

### 保存の形（案）

- key：`"pos" .. roomHash`（1ルーム1つ）
- value：部品ごとに「ID:x,y,z,向き(Y軸の角度)」を `;` でつなぐ。数は小数2〜3けたに丸める。

```
"f01:1.20,0.00,-3.50,90;f02:2.40,0.00,-3.50,90;panel:0.00,0.00,-2.00,0"
```

- 1部品あたり約30バイト → 21部品（額縁20＋説明パネル1）で約630バイト。1KiB に入る。
- 初めてのルーム（KeyNotFound）では、決まった並べ方で出す。
- イラストを消しても、その ID の位置は消さずに残す（もう一度入れたら戻る）。ただし 1KiB を超えそうなら、使っていない ID から消す。
- 向きを Y 軸の角度だけにすると短くなる。かたむけて置きたいなら、Quaternion の4つの数を保存する（1部品あたり約55バイト→21部品で約1.2KiB になり、1つの key に入らない。key を2つに分ける）。

---

## 6. ルームをまたぐ評価（設計案・まだ試していない）

### やりたいこと

- 「いいね」と評価軸（最大3つ）を、イラストごとに数える。
- 同じ VCI を出した**いくつものルームの合計**を出す。
- **同じ人は、同じイラストの同じ評価軸に、1日1回だけ**（日本時間の0時で区切る）。

### いちばん大事なこと：合計を1つの key に書かない

ストレージには、足し算を安全にするしくみがない。1つの key「合計」を、いくつものルームが「読んで、1足して、書く」と、同時に書いたときに片方が消える。

→ **ルームごとに、そのルームの数だけを保存し、読むときに全部のルームを足す。**

- key：`"cnt" .. roomHash`、タグ：`"cnt"`（`SetWithTag` で保存）
- value：イラストの ID ごとに、いいね・軸1・軸2・軸3 の数。例：

```
"f01:12,3,0,5;f02:4,1,1,0;f03:0,0,0,0"
```

  - 1イラストあたり約20バイト → 20イラストで約400バイト。消したイラストを残しても、1KiB に入る目安は40イラストくらい。
- そのルームの key に書くのは、そのルームの VCI 全体の所有者だけ → ルームの中で同時に書く人はいない。
- 合計：`GetValuesFromTag("cnt", ...)` で全部のルームの値を読んで、ID ごとに足す。15〜30秒ごとに読み直す（呼びすぎない）。
- 自分のルームの数は、`vci.state` にも入れておき、USE のたびにすぐ画面に出す（ストレージの保存は数秒ごとにまとめる）。
- 金・銀・銅：点数 ＝ いいね×1 ＋ 評価軸それぞれ×2 の合計（倍率は仕様で決める）。同じ点数なら、先に登録した ID（番号の小さいほう）を上にする。

### 1日1回：人ごとの保存

- key：`"u" .. hash(プレイヤーID)`（その人の記録。どのルームから評価しても同じ key）
- value：**今日の日の番号**と、**今日評価したもの**だけ。日が変わったら、中身は全部無効とみなす。

```
"20793;f01.0,f01.2,f05.1"     ← 日の番号;イラストID.評価軸（0=いいね、1〜3=軸）
```

- 日の番号（日本時間の0時区切り）：

```lua
local function todayJst()
    return math.floor((os.time() + 9 * 3600) / 86400)   -- os.time() は小数つきなので floor
end
```

  - **試して確かめた**：`os.time()` は今の時刻らしい数（1970年からの秒）を返した。それが日本時間か世界時間かは**未確認**（ふつう、1970年からの秒は世界時間で数える）。**それぞれのパソコンの時計で決まる**ので、時計がずれているパソコンでは区切りがずれる。
  - `os.date()` が使えるかは**未確認**。
- 流れ（案）：
  1. USE（評価したい人のパソコン）→ `vci.state` に「この人（ID）が、このイラストのこの軸を評価したい」を書く（同時に来ても消えないよう、人ごとの名前の同期変数にするなど工夫する）。
  2. VCI 全体の所有者のパソコンが、その人の key を `Get`（最大10秒くらい待つ）。
  3. 今日の番号で、まだその「イラスト.軸」がなければ → その人の key に追加して `Set`、ルームの数を1増やす。あれば → 「今日はもう評価しました」と出す。
  4. KeyNotFound → 初めての人。新しく作る。そのほかの失敗 → 評価しない（数がずれないように）。
- 1日の評価が多い人でも、20イラスト×4＝80個 × 約6バイト ＝ 約500バイトで、1KiB に入る。
- 待ち時間をへらすには、人がルームに入ったとき（`vci.vc.room.OnPlayerJoined`）や、最初に近づいたときに、先にその人の key を読んでおく。
- 同じ人が、2つのルームで同じ瞬間に評価すると、その人の key に2か所から書くことになり、片方が消えるかもしれない（めったにないが、起きると「1日1回」を少しこえることがある）。

### 保存の上限（1000組）の見つもり

| 使い道 | key の数 |
|---|---|
| オーナー（ルームごと） | ルームの数 R |
| 位置（ルームごと） | R |
| 評価の数（ルームごと） | R |
| 人ごとの「1日1回」の記録 | 評価したことのある人の数 P（**ずっと増える**） |

- 3R ＋ P ≦ 1000（ほかに使う key があれば、その分へらす）。
  - 例：ルーム 50 → 人は 850 人まで。ルーム 100 → 700 人まで。
- 人ごとの key は、日が変わると中身はいらなくなるが、**自動では消えない**。上限に近づいたときの対策（案）：
  - 人ごとの key を「日ごと」に分けない（日をまたいで同じ key を使い回す。上の形はそうなっている）。
  - 上限に近づいたら（`ExceededStorageCapacity` が返る）、評価を止めて、画面に出す。
  - 人を key ごとに分けず、ハッシュで数十個の「グループの key」にまとめる方法もある。ただし、同じグループの人が別のルームで同時に評価すると、片方が消えることがある。
- `GetValuesFromTag` で一度に読める数は**未確認**。ルームの数が多いときは、読めた数を画面に出して確かめる。
  - **試して確かめた**：300件はまとめて読めた（1件約900文字）。

### 試すときのランプ（案）

- 「自分のルームの数を保存できた」「全部のルームを読めた（読めたルームの数も出す）」「今日はもう評価した、と断れた」「日が変わったら、また評価できた」を、緑・黄・赤・灰で出す。
- 日の区切りは待てないので、試すときだけ「1日」を「5分」にする（`todayJst()` の 86400 を 300 にする）とよい。

---

## 7. まだわからないこと（未確認）

- ストレージを VCI 全体の所有者以外のパソコンから呼べるか
- `GetValuesFromTag` で一度に読める数、呼んでよい回数、容量の具体的な数
- 所有権を持っていない人が `SetPosition` を呼んだときの動き
- `ForceUngrab()` がほかの人のパソコンに反映されるか
- `os.time()` が日本時間か世界時間か、`os.date()` が使えるか
- ルームキーがずっと同じか（入り直しでは同じだった）
- スタジオで VCIストレージが使えるか
