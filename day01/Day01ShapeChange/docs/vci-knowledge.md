# VCI 基礎知識

- **このファイルを書いた日付**：2026-11-26
- **UniVCI の最新リリース**：v0.44.0（2025-09-12 公開）
  - 出典：https://github.com/virtual-cast/VCI/releases/tag/v0.44.0
- **推奨されている Unity のバージョン**（2つの公式ページで値が違うので両方書く）
  - UniVCI v0.44.0 のリリースノート：「Unity 6000.2.2f1 を推奨します。」
    - 出典：https://github.com/virtual-cast/VCI/releases/tag/v0.44.0
  - VirtualCastToolKit（VCTK）のページ：VCTK v1.5.3 / UniVCI v0.44.0 / Unity 6000.2.6f2
    - 出典：https://developer.virtualcast.jp/vctk/ （ページが読み込むデータ https://developer.virtualcast.jp/vctk/variables.json の値）
  - VCTK のプロジェクト版を使う場合は、Unity Hub がプロジェクトに合うバージョンを案内してくれる（下の「2-1」）。
  - **値が違う理由**（2026-11-26 追記）：VCTK に同梱されている `Assets/VirtualCastToolKit/CHANGELOG.md` に、次のように書かれている。
    - `[1.5.0]`：「UniVCI を v0.44.0 にアップデート」「Unity を 6000.2.2f1 にアップデート」
    - `[1.5.3]`：「Unity を 6000.2.6f2 にアップデート（セキュリティ修正 CVE-2025-59489）」
    - つまり、UniVCI v0.44.0 のリリースノートの 6000.2.2f1 は、その後の VCTK 1.5.3 で、セキュリティ修正のため 6000.2.6f2 に更新されている。**VCTK 1.5.3 を使う場合は 6000.2.6f2 を使う。**
    - 出典：VCTK プロジェクト版 v1.5.3（https://developer.virtualcast.jp/vctk/ からダウンロードした `VCToolKit_v1.5.3.zip`）の中の `Assets/VirtualCastToolKit/CHANGELOG.md`。このフォルダーでは `Day01ShapeChange/Assets/VirtualCastToolKit/CHANGELOG.md` で確認できる。
- **UniVCI と組み合わせる UniVRM のバージョン**：v0.124.0（UniVRM の最新版 v0.131.4 ではない点に注意）
  - 出典：https://github.com/virtual-cast/VCI/releases/tag/v0.44.0

> このファイルは、上の3つの公式情報源（UniVRM・UniVCI・VCI Documentation）と、そこから案内されている公式ページだけを元に書いています。
> 書かれていないことや確認できなかったことは「未確認」と書いています。

---

## 1. 用語

| 用語 | 意味 | 出典 |
|---|---|---|
| VCI | バーチャルキャスト用アイテム。UniVCI の配布パッケージを Unity Editor に入れると作れる | https://github.com/virtual-cast/VCI |
| UniVCI | VCI の作成環境（Unity 用パッケージ）。UniVRM・Effekseer・NAudio に依存する | https://github.com/virtual-cast/VCI |
| UniVRM | 3D アバター形式 VRM の Unity 向け標準実装。VRM 1.0 / VRM 0.x / glTF 2.0 などを扱う | https://github.com/vrm-c/UniVRM |
| VirtualCastToolKit（VCTK） | 「バーチャルキャストのコンテンツ制作をサポートする公式 Unity Editor 拡張ツール」。セットアップ済みプロジェクトの配布、Unity からのアップロード、負荷の目安（統計情報）の表示ができる | https://developer.virtualcast.jp/vctk/ |
| SubItem | VCI の中で、掴んだり Use したりできる部品。`VCISubItem` コンポーネントで定義する | https://developer.virtualcast.jp/vci-docs/manual/components/VCISubItem.html |
| Use（USE） | SubItem に対してプレイヤーが行う操作。Use すると Lua の `onUse` が呼ばれる。Use するには SubItem が掴める設定になっている必要がある。VirtualCast の中で具体的にどのボタンを押すかなど、「Use」そのものの定義は**未確認** | https://developer.virtualcast.jp/vci-docs/api/events/onUse.html |

**注意**：UniVCI の README には、Edit Mode での利用を想定して開発されており、「Play Mode での動作は保証されません」とある（Play Mode＝Unity の再生ボタンを押した状態）。公式チュートリアルでの動作確認は、VirtualCast にアップロードして行っている（4章）。
- 出典：https://github.com/virtual-cast/VCI

---

## 2. UniVCI・UniVRM を Unity プロジェクトに入れる方法

公式が勧めている方法は **VirtualCastToolKit（VCTK）のプロジェクト版** を使う方法。UniVCI v0.44.0 のリリースノートに「VCI 等、バーチャルキャストのコンテンツ制作環境の導入は **VirtualCastToolKit** を推奨します。」とある。
- 出典：https://github.com/virtual-cast/VCI/releases/tag/v0.44.0

VCTK のページには「はじめてのユーザーはプロジェクト版の使用を推奨します。」とある。
- 出典：https://developer.virtualcast.jp/vctk/

### 2-1. おすすめ：VCTK プロジェクト版（UniVCI・UniVRM が最初から入っている）

出典：https://developer.virtualcast.jp/vci-docs/getting_started/index.html と https://developer.virtualcast.jp/vctk/

1. Unity Hub を https://unity.com/ja/download からダウンロードしてインストールする。
2. https://developer.virtualcast.jp/vctk/ の「プロジェクト版」の「ダウンロード」から zip（`VCToolKit_v1.5.3.zip`）をダウンロードし、展開する。
3. 展開したフォルダーの中の **VCToolKit** フォルダーがプロジェクトフォルダーになる。フォルダー名がそのままプロジェクト名になるので、必要なら名前を変える。
   - このフォルダーでは、VCI ごとに `VCI_Projects/<英数字の名前>/` に置く（CLAUDE.md のルール）。
4. Unity Hub を起動し、**Open** をクリックして、そのフォルダーを選ぶ。
5. 合うバージョンの Unity が入っていなければ、画面の指示に従ってインストールする。Visual Studio Community は VCI 作成には不要なので、チェックを外してよい。
6. 「**Open "VCToolKit"**」をクリックすると Unity が起動する（時間がかかることがある）。起動したらインストール完了。
7. 上部メニューの **VCToolKit** → **Settings**（VCTK ページの表記は `VCToolKit > Settings...`）を選び、画面の指示に従って VirtualCast にログインする。

- Getting Started には「OSはWindowsを想定しています。」とある。
- VCTK を使うには「バーチャルキャスト」利用規約（https://virtualcast.jp/terms-of-virtualcast ）に同意する必要がある（出典：https://developer.virtualcast.jp/vctk/ ）。
- プロジェクト版に UniVCI・UniVRM が入っていることは、VCTK のアップデート手順に出てくるフォルダー名（`VCI`, `VRM`, `UniGLTF`, `VRMShaders` など）から読み取れる。中身の正確な一覧は**未確認**。

### 2-2. 既にある Unity プロジェクトに入れる場合（パッケージ版・unitypackage・UPM）

#### VCTK パッケージ版
出典：https://developer.virtualcast.jp/vctk/
1. 依存ライブラリを、それぞれの指示に従ってプロジェクトに入れる：UniTask、UniRx、UniVCI。
2. パッケージ版 VCTK（`VCToolKit_v1.5.3.unitypackage`）をダウンロードし、Unity Editor にドラッグ＆ドロップしてインポートする。

#### UniVCI を unitypackage で入れる
出典：https://github.com/virtual-cast/VCI/releases/tag/v0.44.0
1. 先に **UniVRM v0.124.0** のパッケージを入れる（https://github.com/vrm-c/UniVRM/releases/tag/v0.124.0 からダウンロード）。
2. 次に **UniVCI-0.44.0.unitypackage** をプロジェクトにインポートする。
- **重要**：アップデートするときは、古いバージョンのファイルを完全に削除してから入れる。
- UniVRM v0.124.0 のどの unitypackage を入れればよいか（ファイル名）は、UniVCI のリリースノートには書かれていない。**未確認**。
  - 参考：UniVRM 公式（https://vrm.dev/en/univrm/ ）には、v0.81.0 以降は `UniGLTF_VRMShaders` と `UniVRM`（VRM1 の場合は `VRM`）の2つの unitypackage が必要とある。一方、UniVRM の README（https://github.com/vrm-c/UniVRM ）の最新の説明はファイル名の付け方が異なる。v0.124.0 での正確なファイル名は**未確認**。

#### UniVCI を UPM（git URL）で入れる
出典：https://github.com/virtual-cast/VCI/releases/tag/v0.44.0

プロジェクトの `Packages/manifest.json` の `dependencies` に次を追記する。

```json
    "com.virtualcast.univci": "https://github.com/virtual-cast/VCI.git?path=/Assets/VCI#v0.44.0",
    "com.thirdparty.naudio": "https://github.com/virtual-cast/VCI.git?path=/Assets/NAudio#v0.44.0",
    "com.thirdparty.effekseer": "https://github.com/virtual-cast/VCI.git?path=/Assets/Effekseer#v0.44.0",
    "com.vrmc.vrmshaders": "https://github.com/vrm-c/UniVRM.git?path=/Assets/VRMShaders#v0.124.0",
    "com.vrmc.gltf": "https://github.com/vrm-c/UniVRM.git?path=/Assets/UniGLTF#v0.124.0",
    "com.vrmc.univrm": "https://github.com/vrm-c/UniVRM.git?path=/Assets/VRM#v0.124.0",
    "com.vrmc.vrm": "https://github.com/vrm-c/UniVRM.git?path=/Assets/VRM10#v0.124.0",
```

- UniVRM 単体の UPM 導入は、Unity Editor の `Package Manager` → `+` → `Add package from git URL...` からもできる（出典：https://github.com/vrm-c/UniVRM ）。
- UPM で入れた場合に VCTK のアップロード機能が使えるかは**未確認**。

### 2-3. UniVRM の対応 Unity バージョン（参考）
出典：https://github.com/vrm-c/UniVRM
- 最新の UniVRM は v0.128.0 から Unity 2022.3 LTS 以降に対応。
- VCI で使うのは UniVCI が指定する v0.124.0。v0.124.0 単体の対応 Unity バージョンは**未確認**。

---

## 3. VCI の作り方（Unity での組み立て方）

### 3-1. いちばん簡単な VCI（公式チュートリアル）
出典：https://developer.virtualcast.jp/vci-docs/getting_started/index.html

1. **Hierarchy** ビューの何もないところで右クリックし、**VCI** → **Simple VCI** を選ぶ。Cube（立方体）ができる。
2. Hierarchy の **VCIObject** を選び、**Inspector** の **VCI Object** で
   - **Title** に `MyFirstVCI`
   - **Author** に自分のハンドルネーム
   を入力する。
3. **VCI Object** の **Title** をクリックして展開し、**main.lua** の **Sourcs**（ページの表記のまま。Source のことと思われる）に次のコードを貼り付ける。

```lua
function updateAll()
    local _, h =  math.modf(os.clock() / 10)
    local c = Color.HSVToRGB(h, 0.5, 1)
    vci.assets.material.SetColorFromIndex(0, c)
end
```

これは、色が少しずつ変わる立方体になるサンプル。

- 「Simple VCI」で作った Cube に、最初から VCISubItem・Collider・Rigidbody が付いているか（掴めるか）は**未確認**。

### 3-2. VCIObject（VCI のいちばん上のオブジェクト）
出典：https://developer.virtualcast.jp/vci-docs/manual/components/VCIObject.html

「VCIのルートを定義し、メタ情報を保持するコンポーネント」。主な項目：

- 情報：**Title**（VCI の名前）、**Version**（VCI のバージョン）、**Author**（著作者名）、Contact Information、Reference、Thumbnail、Description
- ライセンス：Model Data License Type、Script License Type
- **Script Enable Debugging**：ホットリロードなどのデバッグ機能を有効にする
- **Scripts**：Name / Text Asset / File Path / Source（Lua スクリプトの指定。4章）
- どの項目が「必須」かは**未確認**。

### 3-3. VCISubItem（掴める部品）
出典：https://developer.virtualcast.jp/vci-docs/manual/components/VCISubItem.html

「SubItem として扱われるオブジェクトを定義するコンポーネント」。

| 項目 | 意味 |
|---|---|
| Grabable | 掴めるか（onUse のページでは `Grabbable` と表記） |
| Scalable | 両手で掴んで拡大縮小できるか |
| Uniform Scaling | 拡大縮小のとき XYZ の比率を保つか |
| Attractable | 引き寄せを有効にするか |
| Group Id | 同じ Group ID の SubItem は所有権が同期する。0（初期値）はどれとも同期しない |
| Camera Mask（ルームのみ） | カメラアイテムに映るかどうか |

**掴める（＝Use できる）条件**：「自身を含む子孫にColliderがアタッチされており、かつSubItemの `Grabbable` が `true`」であること。
- 出典：https://developer.virtualcast.jp/vci-docs/api/events/onUse.html

### 3-4. Collider と Rigidbody
- 使える Collider：BoxCollider、SphereCollider、CapsuleCollider、MeshCollider。共通項目は Is Trigger と Material。
- VCI で使えるレイヤー：Default、VCIAccessory、VCIItem、VCIPickUp。「VCIをスタジオで利用する場合、レイヤー機能は利用できません」。
  - 出典：https://developer.virtualcast.jp/vci-docs/manual/physics/collider.html
- Rigidbody の項目：Use Gravity、Is Kinematic、Mass、Drag、Angular Drag、Interpolate、Collision Detection、Constraints（Freeze Position / Rotation）。
  - 出典：https://developer.virtualcast.jp/vci-docs/manual/physics/rigidbody.html
- 体に装着できるアイテムにする場合：SubItem を掴める設定にして **VCIAttachable** を付ける。推奨設定は Rigidbody の「Use Gravity」オフ・「Is Kinematic」オン、Collider の「Is Trigger」オン。
  - 出典：https://developer.virtualcast.jp/vci-docs/manual/behavior/attachment.html

### 3-5. 負荷の目安（統計情報）
出典：https://developer.virtualcast.jp/vctk/

アップロード前に、`TsoItemDescriptor` の「**統計情報を表示する**」ボタンで負荷の目安を見られる。値が白は許容範囲、黄色は注意、赤は警告。

| 項目 | 注意 | 警告 |
|---|---|---|
| GameObject | 500 | 1000 |
| MeshRenderer | 20 | 40 |
| SkinnedMeshRender | 5 | 10 |
| Material | 20 | 40 |
| Texture | 10 | 20 |
| Total Texture Pixel | 1024x1024 * 10 | 1024x1024 * 20 |
| Total Polygon | 50000 | 100000 |
| Collider | 25 | 50 |
| SubMesh | 25 | 50 |

---

## 4. VCI の書き出し方・VirtualCast での確認

公式ドキュメントに載っている方法は、VCTK を使って **Unity から直接 VirtualCast にアップロードする** 方法。

### 4-1. アップロード手順
出典：https://developer.virtualcast.jp/vci-docs/getting_started/index.html と https://developer.virtualcast.jp/vctk/

1. （最初の1回）上部メニュー **VCToolKit** → **Settings...** でログインしておく。
2. Hierarchy で、アップロードしたい VCI のルート（`VCIObject` が付いたオブジェクト）を選ぶ。
3. Inspector の一番下の **Add Component** をクリックし、検索欄に `TsoItemDescriptor` と入力して、出てきた **TsoItemDescriptor** をクリックする。
4. `TsoItemDescriptor` の **Type** をアイテムまたはロケーションにする（VCTK ページの記載）。
5. 「**VCIをVirtualCastにアップロードする**」（VCTK ページでは「アップロードする」）ボタンをクリックする。
6. 成功したら VirtualCast を起動し、アイテムメニューに VCI（例：`MyFirstVCI`）が追加されているか確認する。選ぶと空間に出てくる。

### 4-2. 注意・未確認のこと
- 既知の問題：`TsoItemDescriptor` で ItemID を指定して上書きアップロードする機能があるが、VCTK 経由でアップロードしていない VCI は上書きできない問題がある（出典：https://developer.virtualcast.jp/vctk/ ）。
- `.vci` ファイルとしてパソコンに書き出すメニュー名・保存先：**未確認**。
- 書き出したファイルをフォルダーに置いて VirtualCast で読み込む方法：**未確認**。
- VirtualCast の Web サイトからアップロードする方法：**未確認**。

---

## 5. Lua スクリプトで「USE したとき」に何かをさせる方法

### 5-1. スクリプトの基本
- VCI スクリプトは **Lua 5.2** に準拠。一部の組み込み関数は制限されている。
  - 出典：https://developer.virtualcast.jp/vci-docs/manual/scripting/index.html
- 推奨エディター：Visual Studio Code と lua-language-server（同上）。

### 5-2. スクリプトを VCI に入れる方法
出典：https://developer.virtualcast.jp/vci-docs/manual/scripting/embed.html

VCIObject コンポーネントの **Scripts** に追加する。指定方法は次の3つのどれか。
1. Unity にインポートした Lua ファイル（TextAsset）を参照する
2. Lua ファイルへのファイルパスを入力する
3. テキスト欄（Source）にスクリプトを直接入力する

- **`main` という名前のスクリプトが最初に実行される**（エントリーポイント）。`main` 以外の名前はモジュールとして扱われる（出典：https://developer.virtualcast.jp/vci-docs/manual/components/VCIObject.html ）。
- 空の Lua ファイルは、**Project** ビューで右クリック → **Create** → **VCI** → **Lua Script** で作れる。

### 5-3. onUse / onUnuse
出典：https://developer.virtualcast.jp/vci-docs/api/events/onUse.html 、https://developer.virtualcast.jp/vci-docs/api/events/onUnuse.html

- `onUse(subItemName)`：「プレイヤーがSubItemをUseした時に実行されます。」
- `onUnuse(subItemName)`：「プレイヤーがSubItemをUseし終えた時に実行されます。」Use 中に SubItem の所有権を失った場合などにも呼ばれる。
- 引数 `subItemName`（string）：Use された SubItem の名前。SubItem が複数あるときは、これで区別できる。
- **誰のパソコンで動くか**：SubItem の所有権を持っているプレイヤーのところだけで実行される。
- `onUse()` と `onUnuse()` は必ずセットで実行される。
- **Use できる条件**：SubItem が掴める設定になっていること（3-3 の条件：Collider があり、Grabbable が true）。

公式サンプル（Use すると SubItem の名前をコンソールに出す）：

```lua
function onUse(subItemName)
    print("onUse : "..subItemName)
end
```

```lua
function onUnuse(subItemName)
    print("onUnuse : "..subItemName)
end
```

### 5-4. 所有権（だれのパソコンで動くか）
- **SubItem の所有権**：「SubItemの状態を排他的に変更する権限」。SubItem を Grab（掴む）と、所有権は掴んだプレイヤーに移る。`onGrab`・`onUse` などは所有権を持つプレイヤーのところで動く。
  - 出典：https://developer.virtualcast.jp/vci-docs/manual/networking/sub_item_ownership.html
- **VCI 全体の所有権**：VCI を空間に出したプレイヤーが持つ。その人がいないときは、場にいる人のうち最初に参加した人が持つ。影響するのは一部のイベント関数（`update`）だけ。`updateAll` は全プレイヤーで動く。
  - 出典：https://developer.virtualcast.jp/vci-docs/manual/networking/vci_ownership.html 、https://developer.virtualcast.jp/vci-docs/api/events/index.html

**大事なポイント**：`onUse` は Use した人のところでしか動かない。全員に同じこと（音を鳴らすなど）を起こしたいときは、メッセージ（5-5）や同期変数（5-6）を使う。

### 5-5. USE したら全員のところで効果音を鳴らす（公式サンプル）
出典：https://developer.virtualcast.jp/vci-docs/manual/networking/message.html

「ひとりのプレイヤーが Use したときに、すべてのプレイヤーのクライアントで効果音を鳴らす例」。`Sounds` という名前のオブジェクトに AudioSource が3つ付いている前提。

```lua
--- 鳴らす効果音のリストを取得します。
--- "Sounds" には3つの AudioSource がアタッチされています。
local sounds = vci.assets.GetTransform("Sounds").GetAudioSources()

--- メッセージの名前を定義します。
local message_name = "PlaySound"

--- 送信者は、鳴らす効果音のインデックスをランダムに選び、メッセージで送信します。
function onUse(objectName)
    local sound_index = math.random(1, #sounds)
    vci.message.EmitWithId(message_name, sound_index, vci.assets.GetInstanceId())
    -- vci.message.EmitToSelf(message_name, sound_index) とも書けます。
    print("メッセージを送信しました。"..tostring(sound_index))
end

--- 受信者は、受信したインデックスを基に効果音を鳴らします。
function OnReceivePlaySound(sender, name, message)
    local sound_index = message
    sounds[sound_index].Play(1, false)
    print("メッセージを受信しました。"..tostring(sound_index))
end

--- 受信関数を登録します。
vci.message.On(message_name, OnReceivePlaySound)
```

- 自分の VCI 自身に送る：`EmitWithId` / `EmitToSelf`。ほかの VCI に送る：`Emit`。
- メッセージで送れる容量は約 4000 byte まで。
- 音を鳴らす基本（`GetTransform` → `GetAudioSources` → `Play(音量, ループするか)`）：https://developer.virtualcast.jp/vci-docs/manual/audio/index.html
- 音を使う場合は音のファイルが必要。CLAUDE.md のルールにより、外部の音素材はユーザーが頼んだときだけ使う。

### 5-6. USE したら数を増やす（アイテム内同期変数の公式サンプル）
出典：https://developer.virtualcast.jp/vci-docs/manual/networking/item_sync_variables.html

- 変数は全プレイヤーに同期される。初期値は `nil`。合計 16KiB まで。
- ルームでは変数が保持され、スタジオでは初期化される。
- `Set()` を呼んだときに通信が起き、`Get()` は手元のキャッシュを返す。
- ページ本文では `ExportState.Set()` / `ExportState.Get()`、サンプルでは `vci.state.Set()` / `vci.state.Get()` と書かれている。

```lua
-- アイテム内同期変数 "var1" に値が設定されていない場合、初期化
if vci.assets.IsMine then
    if vci.state.Get("var1") == nil then
        vci.state.Set("var1", 0)
    end
end

-- アイテム内同期変数 "var1" のローカルキャッシュ
local localVar1

-- 値が変化したらコンソールに表示する
function updateAll()
    local syncedVar1 = vci.state.Get("var1")
    if localVar1 ~= syncedVar1 then
        print("var1: " ..tostring(syncedVar1))
        localVar1 = syncedVar1
    end
end

-- Useするとアイテム内同期変数 "var1" の値を1増やす
function onUse(usedSubItemName)
    vci.state.Set("var1", localVar1 + 1)
end
```

- 公式の、USE で色を変えるサンプル：**未確認**（見つかったのは 3-1 の、時間で色が変わる `updateAll` の例だけ）。

### 5-7. デバッグ（動作確認）のしかた
- **コンソール**：`print` の出力とスクリプトのエラーは「ItemConsole」に出る。
  1. VCIObject の **Script Enable Debugging** をオンにしてアップロードする。
  2. VirtualCast のメニューで「VCIデバッグ」を有効にする。
  3. VCI を出すと、コンソールが空間内に出てくる（自分にだけ見える）。
  - 出典：https://developer.virtualcast.jp/vci-docs/manual/scripting/console.html
- **ホットリロード**（PC 版 VirtualCast）：Script Enable Debugging をオンにしてアップロードし、VirtualCast で VCI を出したあと、VS Code で `%USERPROFILE%/AppData/LocalLow/VirtualCast/VirtualCast/EmbeddedScriptWorkspace` を開く。`_main.lua` のように `_` で始まるファイルを `main.lua` に名前変更して編集すると、VirtualCast に反映される。
  - 出典：https://developer.virtualcast.jp/vci-docs/manual/scripting/hot_reload.html
- **デバッガー**：VS Code と拡張機能「MoonSharp Debugger」を使い、ブレークポイントやステップ実行ができる。ホットリロードできる VCI が対象。
  - 出典：https://developer.virtualcast.jp/vci-docs/manual/scripting/debugger.html

---

## 6. その他の公式情報源

- VCI Documentation 目次：https://developer.virtualcast.jp/vci-docs/
  - Getting Started / API Reference（https://developer.virtualcast.jp/vci-docs/api/index.html ）/ Manual（https://developer.virtualcast.jp/vci-docs/manual/index.html ）/ Lua 5.2 Reference
- 公式 Discord：https://discord.gg/jtsXVVA （出典：https://github.com/virtual-cast/VCI ）
- UniVCI のライセンス：MIT License（サブフォルダーに LICENSE.txt がある場合はそちらが優先）（出典：https://github.com/virtual-cast/VCI ）

## 7. 未確認のことのまとめ

- `.vci` ファイルをパソコンに書き出す方法・保存先、それを VirtualCast で読み込む方法
- VirtualCast の Web サイトからのアップロード方法
- 「Simple VCI」の Cube に最初から付いているコンポーネント
- VCIObject のどの項目が必須か
- unitypackage で入れる場合の UniVRM v0.124.0 の正確なファイル名、v0.124.0 の対応 Unity バージョン
- UPM で入れた場合に VCTK のアップロード機能が使えるか
- USE で色を変える公式サンプル
- 「Use」という操作そのものの公式の定義
