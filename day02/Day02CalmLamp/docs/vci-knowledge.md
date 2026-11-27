# VCI 基礎知識

- **このファイルを書いた日**：2026-11-26
- **UniVCI の最新リリース**：v0.45.3
  - リリースページの表示は「26 Nov」（年は表示なし）。添付ファイル `UniVCI-0.45.3.unitypackage` のアップロード日時は 2026-11-19
  - 出典：https://github.com/virtual-cast/VCI/releases/latest ／ https://github.com/virtual-cast/VCI/releases/expanded_assets/v0.45.3
- **推奨されている Unity のバージョン**：Unity 6000.3.27f2（UniVCI v0.45.3 のリリースノートより）
  - 出典：https://github.com/virtual-cast/VCI/releases/latest
- **UniVCI v0.45.3 が使う UniVRM**：v0.131.3（UniVRM の最新は v0.131.4 だが、UniVCI が指定しているのは v0.131.3）
  - 出典：https://github.com/virtual-cast/VCI/releases/latest

> このファイルには、公式ページに書いてあることだけを書いています。公式ページで確認できなかったことは「**未確認**」と書いています。
> 内容は上の日付時点のものです。新しいVCIを作り始めるときは、リリースページで最新版が変わっていないか確認してください。

---

## 1. 用語

| 用語 | 意味 | 出典 |
|---|---|---|
| VCI | VirtualCast で使うアイテムの形式 | https://developer.virtualcast.jp/vci-docs/ |
| UniVCI | Unity で VCI を作るためのライブラリ（GitHub の virtual-cast/VCI）。ライセンスは MIT | https://github.com/virtual-cast/VCI |
| UniVRM | Unity で VRM（3Dアバター形式）を扱う標準実装。glTF 2.0 も扱える。ライセンスは MIT。UniVCI はこれを使っている（依存ライブラリ） | https://github.com/vrm-c/UniVRM ／ https://github.com/virtual-cast/VCI |
| VirtualCastToolKit（VCTK） | VirtualCast のコンテンツを作るための公式の Unity 拡張ツール。設定済みの Unity プロジェクトが配布されていて、Unity から VirtualCast にアップロードできる | https://developer.virtualcast.jp/vctk/ |
| VCIObject | VCI の一番上（ルート）につけるコンポーネント。タイトルや作者名などの情報とスクリプトを持つ | https://developer.virtualcast.jp/vci-docs/manual/components/VCIObject.html |
| SubItem | VCISubItem コンポーネントがついた GameObject。掴む（Grab）・使う（Use）ことができる部品 | https://developer.virtualcast.jp/vci-docs/manual/behavior/sub_item.html |
| Lua | VCI のスクリプトに使う言語。VCI スクリプトは Lua 5.2 に準拠 | https://developer.virtualcast.jp/vci-docs/manual/scripting/index.html |

UniVCI のその他の依存ライブラリ：Effekseer（エフェクト）、NAudio（音声）。
出典：https://github.com/virtual-cast/VCI

UniVCI は Edit Mode（再生ボタンを押していない状態）で使う前提で作られていて、Play Mode での動作は保証されていない。
出典：https://github.com/virtual-cast/VCI

---

## 2. 作業環境の準備（UniVCI・UniVRM を Unity プロジェクトに入れる方法）

公式に書かれている方法は次の3つ。

### 方法A：VirtualCastToolKit を使う（VCI Documentation の「Getting Started」の方法）

VCI Documentation の入門ページは、この方法で説明している。OS は Windows が前提。
VirtualCastToolKit のページにも「with UniVCI」と書かれていて、UniVCI がついてくる（UniVRM がついてくるかは**未確認**）。
UniVCI のリリースノートでも、作業環境の準備には VirtualCastToolKit がおすすめと書かれている。

手順（出典：https://developer.virtualcast.jp/vci-docs/getting_started/index.html）

1. https://unity.com/download から Unity Hub をダウンロードする
2. Unity Hub をインストールする
3. https://developer.virtualcast.jp/vctk から VirtualCastToolKit（**プロジェクト版**）をダウンロードする
4. ダウンロードしたファイルを展開（解凍）する
5. Unity Hub で「Open」をクリックし、展開したフォルダの中の「VCToolKit」フォルダを選ぶ
6. 必要なバージョンの Unity のインストールを求められるので、インストールする
   - Visual Studio Community は最初からチェックが入っているが、VCI 作りには不要なのでチェックを外してよい
7. インストールが終わったら「Open "VCToolKit"」をクリックする（Unity の起動に時間がかかることがある）
8. Unity の上のメニューから「VCToolKit」→「Settings」を選ぶ
9. 画面の案内に従って VirtualCast にログインする

補足：
- VirtualCastToolKit にはこのほか「パッケージ版」のダウンロードもある（使い方は**未確認**）。出典：https://developer.virtualcast.jp/vctk/
- VirtualCastToolKit のページに書かれている Unity のバージョン・UniVCI のバージョンは「v0.0.0」「Unity 2000.0.0f0」のような仮の表示になっていて、**未確認**。

### 方法B：unitypackage を入れる（UniVCI v0.45.3 のリリースノートの方法）

出典：https://github.com/virtual-cast/VCI/releases/latest

0. 前のバージョンの UniVCI から更新するときは、前のバージョンのファイルを**完全に削除してから**入れる
1. 先に UniVRM **v0.131.3** を入れる
   - ダウンロード先：https://github.com/vrm-c/UniVRM/releases/tag/v0.131.3
   - UniVRM の README には、VRM 1.0 用は `VRM-0.XXX.X-YYYY.unitypackage`、VRM 0.x 用は `UniVRM-0.XXX.X-YYYY.unitypackage` という名前で配布されると書かれている（出典：https://github.com/vrm-c/UniVRM）。UniVCI でどちらを入れるべきかは**未確認**（方法C の一覧では両方とも入れている）
2. 次に UniVCI v0.45.3 の unitypackage を入れる
   - ファイル：`UniVCI-0.45.3.unitypackage`（17.5 MB）
   - ダウンロード先：https://github.com/virtual-cast/VCI/releases/download/v0.45.3/UniVCI-0.45.3.unitypackage
   - 出典：https://github.com/virtual-cast/VCI/releases/expanded_assets/v0.45.3
3. unitypackage の入れ方：UniVRM のリリースページには「ファイルを Unity のプロジェクトにドラッグ＆ドロップしてインポートする」と書かれている（出典：https://github.com/vrm-c/UniVRM/releases/latest）

### 方法C：Packages/manifest.json に書き足す（UPM、UniVCI v0.45.3 のリリースノートの方法）

出典：https://github.com/virtual-cast/VCI/releases/latest

Unity プロジェクトの `Packages/manifest.json` の `dependencies` の中に、次の6行を書き足す。

```json
"com.virtualcast.univci": "https://github.com/virtual-cast/VCI.git?path=/Assets/VCI#v0.45.3",
"com.thirdparty.naudio": "https://github.com/virtual-cast/VCI.git?path=/Assets/NAudio#v0.45.3",
"com.thirdparty.effekseer": "https://github.com/virtual-cast/VCI.git?path=/Assets/Effekseer#v0.45.3",
"com.vrmc.gltf": "https://github.com/vrm-c/UniVRM.git?path=/Packages/UniGLTF#v0.131.3",
"com.vrmc.univrm": "https://github.com/vrm-c/UniVRM.git?path=/Packages/VRM#v0.131.3",
"com.vrmc.vrm": "https://github.com/vrm-c/UniVRM.git?path=/Packages/VRM10#v0.131.3",
```

注意：
- UniVRM は v0.131.0 から、パッケージの場所が `Assets/...` から `Packages/...` に変わった。古い説明（`path=/Assets/...`）をそのまま使わないこと。出典：https://github.com/vrm-c/UniVRM/releases/latest
- manifest.json を直接書く代わりに、Unity のメニュー「Window」→「Package Manager」→ 左上の「+」→「Add package from git URL...」で URL を1つずつ入れる方法もある（UniVRM のリリースページに書かれている方法）。出典：https://github.com/vrm-c/UniVRM/releases/latest

### 確認できなかったこと
- カラースペース（Linear / Gamma）などのプロジェクト設定：**未確認**
- 方法A〜Cのどれを使うべきかの公式な推奨：リリースノートでは VirtualCastToolKit がおすすめとされている。それ以上の比較は**未確認**

---

## 3. VCI の作り方（Unity での組み立て方）

### 3-1. 入門：はじめての VCI（色が変わるキューブ）

出典：https://developer.virtualcast.jp/vci-docs/getting_started/index.html

1. Hierarchy（ヒエラルキー）ウィンドウの何もないところを右クリックし、「VCI」→「Simple VCI」を選ぶ
2. キューブが作られる
3. Hierarchy で「VCIObject」を選び、Inspector（インスペクター）の「VCI Object」で
   - 「Title」に `MyFirstVCI`
   - 「Author」に自分のハンドルネーム
   を入れる
4. 「VCI Object」の「Title」をクリックして開き、「main.lua」のソース欄に次のコードを貼り付ける（ページ上の表記は「Sourcs」）

```lua
function updateAll()
    local _, h = math.modf(os.clock() / 10)
    local c = Color.HSVToRGB(h, 0.5, 1)
    vci.assets.material.SetColorFromIndex(0, c)
end
```

### 3-2. VCI の基本の構造

**VCIObject（ルート）**
VCI のルートを決めて、情報（メタ情報）を持つコンポーネント。主な項目：
出典：https://developer.virtualcast.jp/vci-docs/manual/components/VCIObject.html

| グループ | 項目 | 意味 |
|---|---|---|
| Infomation | Title | VCI の名前 |
| | Version | VCI のバージョン |
| | Author | 作者名 |
| | Contact Information | 作者の連絡先 |
| | Reference | 元になった作品がある場合の参照URLなど |
| | Thumbnail | サムネイル画像 |
| | Description | VCI の説明 |
| Model Data License | Model Data License Type / Other License Url | モデルデータのライセンス |
| Script License | Script License Type / Other License Url | スクリプトのライセンス |
| Script Settings | Script Enable Debugging | ホットリロードなどのデバッグ機能を使えるようにする。スクリプトを非公開にしたいときはオフ |
| Scripts | Name / Text Asset / File Path / Source | スクリプト（下の「4. Lua スクリプト」を参照） |

ライセンスの種類として何を選べるかは**未確認**。

**SubItem（掴める部品）**
出典：https://developer.virtualcast.jp/vci-docs/manual/behavior/sub_item.html ／ https://developer.virtualcast.jp/vci-docs/manual/components/VCISubItem.html

- VCISubItem コンポーネントがついた GameObject が SubItem になる
- SubItem には必ず Rigidbody がつき、何もしなければ物理演算（重力など）に従って動く
- 掴んだときに物理演算なしで動かしたいときは、Rigidbody の「Use Gravity」をオフ、「Is Kinematic」をオンにする
- VCISubItem の主な項目：
  - Grabable：掴めるか
  - Scalable：両手で掴んで拡大縮小できるか
  - Uniform Scaling：拡大縮小するときに XYZ の比率を保つか
  - Attractable：引き寄せられるか
  - Group Id：同じ Group Id の SubItem は所有権が一緒に動く（0 はどれとも一緒にしない）

**Collider（当たり判定）**
出典：https://developer.virtualcast.jp/vci-docs/manual/physics/collider.html

- 使える種類：BoxCollider、SphereCollider、CapsuleCollider、MeshCollider
- 共通の項目：Is Trigger、Material（PhysicsMaterial）
- VCI で使えるレイヤー：
  - Default：アバターの体（HumanoidParts）とも、Character とも当たる
  - VCIAccessory：アバターの体（HumanoidParts）とだけ当たる
  - VCIItem：Character とだけ当たる
  - VCIPickUp：どちらとも当たらない
  - （スタジオではレイヤーの機能は使えない）

**Rigidbody で使える項目**：Use Gravity、Is Kinematic、Mass、Drag、Angular Drag、Interpolate、Collision Detection、Constraints（Freeze Position / Freeze Rotation）
出典：https://developer.virtualcast.jp/vci-docs/manual/physics/rigidbody.html

### 3-3. 音をつける

出典：https://developer.virtualcast.jp/vci-docs/manual/audio/index.html

1. 音声ファイルを Project ウィンドウにドラッグして入れる
2. Hierarchy で、音を鳴らすオブジェクトを選ぶ（**VCI のルートオブジェクトより下**のオブジェクトであること）
3. Inspector で「Audio Source」コンポーネントを追加する
4. Audio Source の「Audio Clip」に音声ファイルを設定する

- 使える形式：Unity が対応している形式。WAV と MP3 はそのまま入る。それ以外は VCI 出力時に WAV に変換される
- WAV の条件：サンプルレート 44100Hz または 48000Hz、ビット深度 8 / 16 / 24、チャンネル数 1 または 2
- 使える Audio Source の項目：Pitch、Spatial Blend（0 だとどこでも同じ音量、1 だと距離で音量が変わる）、Min Distance、Max Distance

### 3-4. その他の機能（マニュアルの目次）

アニメーション、オーディオ、インタラクション（装着・引き寄せ・SubItem）、エフェクト、ロケーション（ライトベイク・出現位置）、LOD Group、マテリアル、ネットワーク、OSC通信、写真撮影用カメラ、物理演算、スクリプティング、揺れ物、スタジオ通知、テキスト。
出典：https://developer.virtualcast.jp/vci-docs/manual/index.html

---

## 4. VCI の書き出し方（VirtualCast に持っていく方法）

### VirtualCast にアップロードする（Getting Started の方法）

出典：https://developer.virtualcast.jp/vci-docs/getting_started/index.html

1. VCIObject を選んだ状態で、Inspector の一番下の「Add Component」をクリックし、検索欄で「TsoItemDescriptor」（ページ上の表記のまま）を探して追加する
2. 追加したコンポーネントの「VCIをVirtualCastにアップロードする」ボタンをクリックする
3. アップロードできたら、VirtualCast を起動する
4. アイテムメニューに「MyFirstVCI」があることを確認する
5. 「MyFirstVCI」を選ぶと、色が変わるキューブが出てくる

### 注意
- UniVCI v0.45.3 で出力した VCI は、**VirtualCast 2.7.14a 以降**でしか使えない。出典：https://github.com/virtual-cast/VCI/releases/latest

### 確認できなかったこと
- `.vci` ファイルとしてパソコンに保存する方法（メニュー名、保存先）：**未確認**
- アップロード以外の方法で VirtualCast に読み込む方法：**未確認**

---

## 5. Lua スクリプト

### 5-1. スクリプトを VCI に入れる方法

出典：https://developer.virtualcast.jp/vci-docs/manual/scripting/embed.html

- VCIObject コンポーネントの「Scripts」に追加する。入れ方は3つ：
  1. Unity に入れた Lua ファイル（TextAsset）を指定する
  2. Lua ファイルのパス（File Path）を指定する
  3. テキスト欄（Source）に直接書く
- **`main` という名前のスクリプトが最初に実行される**（エントリーポイント）。`main` 以外の名前のスクリプトはモジュール扱い
- 空の Lua ファイルは、Project ウィンドウで右クリック →「Create」→「VCI」→「Lua Script」で作れる
- 外部エディタは Visual Studio Code と、拡張機能 lua-language-server がおすすめとされている（出典：https://developer.virtualcast.jp/vci-docs/manual/scripting/index.html）
- `main.lua` の関数の外に書いたコードは、アイテムが読み込まれたときに1回だけ実行される（Unity の Start のようなイベントはない）（出典：https://developer.virtualcast.jp/vci-docs/api/events/index.html）

### 5-2. 「USE したとき」に何かをさせる方法（onUse）

出典：https://developer.virtualcast.jp/vci-docs/api/events/onUse.html

- 書き方：`onUse(subItemName)`
  - `subItemName`（string）：USE された SubItem の名前
- プレイヤーが SubItem を USE したときに実行される
- その SubItem の**所有権を持っている状態**で USE したときに実行される（＝USE した人の側で動く）
- `onUse()` と `onUnuse()` は必ずセットで実行される
- **USE できる条件**：SubItem が掴める状態であること
  - SubItem 自身か、その子オブジェクトに Collider がついている
  - VCISubItem の Grabbable がオン
- コントローラーのどのボタンが USE になるか：**未確認**

公式の例（名前を表示するだけ）：

```lua
function onUse(subItemName)
    print("onUse : "..subItemName)
end
```

**例：USE したらマテリアルの色を緑にする**
出典：https://developer.virtualcast.jp/vci-docs/api/classes/ExportMaterial/SetColor.html

```lua
function onUse(subitem_name)
    vci.assets.material.SetColor("Material1", Color.green)
end
```

- `SetColor(name, color)`：`name` はマテリアルの名前、`color` は色
- この関数は USE した人の画面だけで変わる。**全員の画面で変えたいとき**は `_ALL_` がついた `vci.assets.material._ALL_SetColor(name, color)` を使う（出典：https://developer.virtualcast.jp/vci-docs/api/classes/ExportMaterial/_ALL_SetColor.html）
- 番号で指定する `SetColorFromIndex(index, color)`、`_ALL_SetColorFromIndex(index, color)` もある（出典：https://developer.virtualcast.jp/vci-docs/api/classes/ExportMaterial/_ALL_SetColorFromIndex.html）

**音を鳴らす方法**（公式の例。onUse の中に入れれば USE で音が鳴る）
出典：https://developer.virtualcast.jp/vci-docs/api/classes/ExportTransform/GetAudioSources.html

```lua
local t = vci.assets.GetTransform("AudioSource1")
local audioSources = t.GetAudioSources()
if audioSources ~= nil and audioSources[1] ~= nil then
    audioSources[1].Play(1, false)
else
    print("AudioSource1 に AudioSource がアタッチされていません")
end
```

- `vci.assets.GetTransform(name)`：名前（または `/` から始まるパス）でオブジェクトを取得する（出典：https://developer.virtualcast.jp/vci-docs/api/classes/ExportAssets/GetTransform.html）
- `GetAudioSources()`：そのオブジェクトについている Audio Source の一覧を返す
- `Play(volumeScale, isLoop)`：`volumeScale` は音量（0〜1）、`isLoop` はくり返すかどうか。同じ Audio Source が再生中なら止めて最初から鳴らす。ループ再生は `Stop` で止める（出典：https://developer.virtualcast.jp/vci-docs/api/classes/ExportAudioSource/Play.html）
- 全員に聞こえるように鳴らすには `_ALL_Play(volumeScale, isLoop)` を使う（出典：https://developer.virtualcast.jp/vci-docs/api/classes/ExportAudioSource/_ALL_Play.html）
- 公式ページに「onUse の中で音を鳴らす」例そのものはない。上の2つを組み合わせて使う

### 5-3. ほかのイベント

出典：https://developer.virtualcast.jp/vci-docs/api/events/index.html と各ページ

| イベント | いつ実行されるか | どこで実行されるか |
|---|---|---|
| `onUse(subItemName)` | SubItem を USE したとき | SubItem の所有者 |
| `onUnuse(subItemName)` | USE をやめたとき（USE 中に所有権を失ったときも） | SubItem の所有者 |
| `onGrab(subItemName)` | SubItem を掴んだとき（掴んだ人に所有権が移ってから実行） | SubItem の所有者 |
| `onUngrab(subItemName)` | 掴むのをやめたとき（掴んでいる間に所有権を失ったときも） | SubItem の所有者 |
| `onTriggerEnter` / `onTriggerExit` | どちらかの Collider の IsTrigger がオンのときに触れた／離れた | SubItem の所有者 |
| `onCollisionEnter` / `onCollisionExit` | どちらの Collider も IsTrigger がオフのときにぶつかった／離れた | SubItem の所有者 |
| `update()` | 定期的に | VCI 全体の所有者のパソコンだけ |
| `updateAll()` | 定期的に | 全プレイヤーのパソコン |

onTriggerEnter などの引数（かっこの中身）：**未確認**

### 5-4. 所有権と「全員に反映する」しくみ

- **VCI 全体の所有権**：VCI を出した人が持つ。その人がいないときは、一番最初に参加したプレイヤーが持つ（出典：https://developer.virtualcast.jp/vci-docs/manual/networking/vci_ownership.html）
- **SubItem の所有権**：SubItem の状態を変えてよい権利。SubItem を掴むと、掴んだ人に所有権が移る（出典：https://developer.virtualcast.jp/vci-docs/manual/networking/sub_item_ownership.html）
- **ALL 関数**（名前に `_ALL_` がつく関数）：誰か1人のパソコンで実行すると、同じ空間にいるほかのプレイヤーのパソコンでも実行される（出典：https://developer.virtualcast.jp/vci-docs/manual/networking/all_func.html）
  - ネットワークの負担が大きいので、`update()` や `updateAll()` の中でくり返し呼ばないこと
  - あとから入ってきた人には反映されない。ずっと残したい状態は `vci.state`（アイテム内同期変数）を使うのがおすすめとされている
  - `vci.message`（メッセージの送受信）を使う方法もある（詳しい使い方は**未確認**）

### 5-5. 使わないほうがよい古い関数（非推奨）

出典：https://developer.virtualcast.jp/vci-docs/api/classes/ExportAssets/index.html

| 古い関数 | 代わりに使うもの |
|---|---|
| `vci.assets.GetSubItem` | `vci.assets.GetTransform` |
| `vci.assets._ALL_SetMaterialColorFromName` など | `vci.assets.material._ALL_SetColor` など（ExportMaterial） |
| `vci.assets.PlayAudioFromName` / `_ALL_PlayAudioFromName`、`vci.assets.audio` | `GetAudioSources()` で取った Audio Source の `Play` / `_ALL_Play`（ExportAudioSource） |
| `vci.assets.PlayAnimationFromName` など | ExportAnimation（使い方は**未確認**） |

### 5-6. デバッグ（動作の確認）

出典：https://developer.virtualcast.jp/vci-docs/manual/scripting/console.html

`print` の内容やエラーは「ItemConsole」に表示される。見る手順：
1. VCIObject の「Script Enable Debugging」をオンにして、VirtualCast にアップロードする
2. VirtualCast のアプリのメニューで「VCIデバッグ」をオンにする
3. VirtualCast で VCI を出すと、コンソールが空間の中に出てくる（自分にだけ見える）

ほかに、VCIデバッグモード（HMD なしで試す）、ホットリロード、Webコンソール、デバッガーがある（使い方は**未確認**）。
出典：https://developer.virtualcast.jp/vci-docs/manual/scripting/index.html

---

## 6. 参考リンク

- UniVCI（GitHub）：https://github.com/virtual-cast/VCI
- UniVCI リリース一覧：https://github.com/virtual-cast/VCI/releases
- UniVRM（GitHub）：https://github.com/vrm-c/UniVRM
- VCI Documentation：https://developer.virtualcast.jp/vci-docs/
  - Getting Started：https://developer.virtualcast.jp/vci-docs/getting_started/index.html
  - マニュアル：https://developer.virtualcast.jp/vci-docs/manual/index.html
  - API リファレンス：https://developer.virtualcast.jp/vci-docs/api/index.html
  - Lua 5.2 リファレンス：https://developer.virtualcast.jp/vci-docs/lua_reference.html
- VirtualCastToolKit：https://developer.virtualcast.jp/vctk/
- VirtualCast Wiki：https://wiki.virtualcast.jp/wiki/
- 問い合わせ：公式 Discord https://discord.gg/jtsXVVA ／ フォーム https://virtualcast.jp/contact/
