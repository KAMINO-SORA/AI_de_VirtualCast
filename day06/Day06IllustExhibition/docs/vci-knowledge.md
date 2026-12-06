# VCI 基礎知識

- **このファイルを書いた日**：2026-11-26
- **書き足した日**：2026-11-30（Day03GrowingTree でわかったこと：「4. 注意」の大きさ0の話、「5-7」）
- **書き足した日**：2026-12-01（ルームをまたぐ保存・ルームとプレイヤー・時刻・同じ空間での共有：「5-8」〜「5-11」「6」。参考リンクは「7」に移した）
- **書き足した日**：2026-12-05（Day04SharedTree の見た目の作業でわかったこと：「3-5」VR で見せる文字、「3-6」Effekseer、「3-7」Blender の形、「3-8」見た目で気をつけること。作って確かめたことには、そう書いた）
- **書き足した日**：2026-12-06（Day06IllustExhibition でわかったこと：「3-9」ライセンスの値の書き方、「3-10」Unity を使わずに HTML だけで作った VCI、「4. 注意」アップロードできるファイルの大きさ。「3-2」のライセンスの「未確認」を「3-9」を指すように直した）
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

ライセンスの種類として何を選べるかは、公式のページには書かれていない。UniVCI のプログラムで調べた値は「3-9」を見る。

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

### 3-5. VR で見せる文字（表と裏）

（2026-12-05 に書き足し。Day04EffectCheck で起きたこと。公式では**未確認**）

- 表から読む文字と、裏から読む文字（180度回したもの）を同じ場所に重ねると、VR では両方が透けて重なり、読みにくい。
- 対策：2枚の文字の**間に板をはさむ**。表の文字は板の手前、裏の文字は板の奥に、板から少し（約1cm）離して置く。板は文字が目立つ色（例：こい紺色）にする。

### 3-6. Effekseer のエフェクト（キラキラなど）を入れる

（2026-12-05 に書き足し。Day04SharedTree の「青い蝶」で確かめたこと）

**API の出典**：VCI Documentation「ExportEffekseer」 https://developer.virtualcast.jp/vci-docs/api/classes/ExportEffekseer/index.html （2026-12-05 に確認）

**素材を選ぶとき**
- Effekseer 公式のサンプル一覧（https://effekseer.github.io/en/contribute.html ）には、CC0 で配っているサンプルの欄がある。ただし一覧には「ほとんど（Almost all）」という書き方もあるので、使うサンプルがその欄に入っているかを1つずつ確かめる。一覧には「Effekseer と作った人の名前を書いてほしい」というお願いがある → VCI の説明文とストアの説明文に書く。
- zip の中にライセンスのファイルがないこともある（HATO-Springhascome にはなかった）。そのときは、一覧のページを根拠として記録しておく。
- VCI では、**特別なマテリアル（カスタムマテリアル）・背景のゆがみ・音**を使ったエフェクトは使えない。特別なマテリアルが入っていると、書き出しのチェックでエラーになる。
- 強い点滅や、まぶしい光が急に広がるものは避ける（`docs/knowledge/safety-rules.md`）。

**入れ方（編集ソフトは使わない）**
1. zip から、使う `.efkefc` と、それが使う画像（`texture/`）・形（`.efkmodel`）を、**フォルダの形のまま** `Assets/Effects/（名前）/` に入れる。
2. Unity が自動で `EffekseerEffectAsset` を作る。
3. エフェクトを出したい場所に空の GameObject を作り、`EffekseerEmitter` コンポーネントを付けて、`effectAsset` に入れる。`playOnStart` はオフ（Lua で出す）、`EmitterScale` は `Local`（部品の大きさに合わせる）。
4. 組み立てプログラム（Editor の C#）から `EffekseerEmitter` を使うときは、asmdef の参照に **`Effekseer`** を入れる（`EffekseerAssemblyDefinition` ではない）。
- このプロジェクトの Effekseer は `Packages/com.thirdparty.effekseer`（バージョン 1.52）。1.71 形式の `.efkefc` も読めて、VirtualCast でも動いた。公式ダウンロードページには「VirtualCast では 1.7 以前を使って」とあるので、新しい形式は、まず小さな確かめる VCI で試す。

**大きさ・速さを変える**
- 大きさ：Lua に大きさを変える関数はない。**エフェクトを付けた部品の大きさ（Scale）**で変わる（EmitterScale を Local にしたとき）。Lua で部品の大きさを変えても効く。
- 速さ：Lua の `SetSpeed(倍率)`。`Play()` のあとに呼ぶ。
- 目安（青い蝶、高さ約3mの木）：0.5倍でも大きかった。木の段階ごとに 0.08〜0.30倍にした。速さは1倍。

**Lua で動かす**
- `vci.assets.GetEffekseerEmitter("部品の名前")` で取り、`Play`・`PlayOneShot`・`Stop`・`StopRoot`・`SetSpeed`・`SetAllColor`・`SetLoop`・`SetPause`・`SetShow` を使う。
- 名前に `_ALL_` がついたものは全員の画面で、ついていないものは**自分の画面だけ**で動く。
- **ずっと出続けるエフェクトがある。**青い蝶は、止めるまで出続けた。「出したら止める」を必ず作る。
- 止め方：`StopRoot()` で新しく出すのをやめ（今出ているものはそのまま動く）、数秒（5秒）たったら `Stop()` で残りを消す。急に消えた感じはしなかった。
- **後から来た人にも見せたいとき**は、「出した瞬間」に頼らない。同期変数（段階・実の状態など）を毎フレーム見て、「出すべき状態なら出す・そうでなければ止める」と、それぞれの画面で判断する。2重に出さないよう、出しているかを覚えておく。

### 3-7. Blender で作った形を入れる

（2026-12-05 に書き足し。Day04SharedTree で使った方法。公式の方法ではない）

- Blender のプログラム（Python）で形を作り、頂点・法線・UV・三角形を JSON に書き出す。Unity の組み立てプログラムが JSON を読んで Mesh のアセット（`.asset`）にする。
- 向きの変換：Unity の (x, y, z) = Blender の (x, z, y)。y と z を入れかえると面の裏表が逆になるので、三角形の頂点の順番も逆にする。
- **同じ形を何個も使うとき（実5個など）は、Mesh のアセットを1回だけ作って使い回す。**使うたびにアセットを消して作り直すと、前に付けた部品の形が消える（Unity の写真で、実が1個しか見えなかった）。
- 書き出したあと、Unity の中でカメラを置いて写真（PNG）を撮るプログラムを作ると、VR に持っていく前に見た目を確かめられる。

### 3-8. 見た目で気をつけること

（2026-12-05 に書き足し。Day04SharedTree でわかったこと。公式では**未確認**のものを含む）

- **つかむ部品の原点と、形の底の位置を合わせる。**形の底が原点より下にあると、置いたときに床に埋まって見える（じょうろの底が原点より約7cm下にあり、埋まった）。
- Lua の `vci.assets.material.SetTextureOffset(マテリアル名, Vector2)` で、テクスチャをずらせる。1枚の画像に2種類の模様（左半分・右半分）を入れておき、ずらして切りかえることができる（虹の実で使った）。
- Lua の `SetColor` で色を変えると、とうめいさ（アルファ）が 1 になった。半とうめいの部品の色を Lua で変えるのは向かない。
- Lua でマテリアルの金属っぽさ（Metallic）やテクスチャそのものを変える関数は、見つからなかった（**未確認**）。
- 光らせたい（Emission）ときは、組み立てるときに Emission を使える設定にしておき、Lua の `SetEmissionColor` で色を入れる。どれくらい光って見えるかは、VirtualCast の設定によって変わる。

### 3-9. ライセンスの値の書き方

（2026-12-06 に書き足し。**公式では未確認。2026-12-06 に、Day06IllustExhibition を作るときに UniVCI のプログラムで調べたこと**）

- 公式のページ（VCIObject、https://developer.virtualcast.jp/vci-docs/manual/components/VCIObject.html 、「© Copyright 2025」、更新日の表示なし。2026-12-06 に確認）には、「Model Data License Type」「Script License Type」「Model Data Other License Url」「Script Other License Url」という項目名だけがあり、選べる値は書かれていない。
- 調べたもの：Day01ShapeChange に入っている UniVCI v0.45.3 のプログラム
  - `Packages/com.virtualcast.univci/UniVCI/Scripts/Components/VCIObject/VciMetaLicenseType.cs`（Unity の画面で選べるもの）
  - `Packages/com.virtualcast.univci/UniVCI/Scripts/Format/GltfExtensions/RootExtensions/glTF_VCAST_vci_meta.cs`（.vci のファイルの中に書く文字）
- .vci の中の `VCAST_vci_meta` の `modelDataLicenseType`・`scriptLicenseType` に書く文字（9つ）

| ファイルに書く文字 | Unity の画面での名前 | 意味 |
|---|---|---|
| `redistribution_prohibited` | Redistribution_Prohibited | 再配布禁止（Unity でのはじめの値） |
| `cc0` | CC0 | 権利を主張しない |
| `cc_by` | CC_BY | 表示 |
| `cc_by_nc` | CC_BY_NC | 表示・非営利 |
| `cc_by_sa` | CC_BY_SA | 表示・継承 |
| `cc_by_nc_sa` | CC_BY_NC_SA | 表示・非営利・継承 |
| `cc_by_nd` | CC_BY_ND | 表示・改変禁止 |
| `cc_by_nc_nd` | CC_BY_NC_ND | 表示・非営利・改変禁止 |
| `other` | Other | その他。`modelDataOtherLicenseUrl`・`scriptOtherLicenseUrl` に、条件を書いたページの URL を入れる |

- **VR で確かめたのは `cc0` だけ**（キットの例。2026-12-06）。Day06IllustExhibition の HTML では9つ全部を選べるようにしたが、`cc0` 以外の値で作った VCI がアップロード・ルームで使えるかは**未確認**。

### 3-10. Unity を使わずに、HTML だけで作った VCI

（2026-12-06 に書き足し。**公式では未確認。2026-12-06 に Day06IllustExhibition で確かめたこと**）

- .vci は glTF 2.0 のバイナリ形式（GLB）に VirtualCast 用の拡張を足したファイルなので、ブラウザの JavaScript だけで組み立てられる。書き方・確かめた環境・まだわからないことは、キット `docs/kit/day06/` の `vci-from-browser.md`・`vci-storage-rating.md` と `examples/make-vci-example.html` にくわしく書いてある（キット：かみのそら、2026-12-06、MIT-0）。
  - 公式のページ（VCI Documentation の VCIObject・SubItem・VCISubItem・VCIストレージ、VirtualCast Wiki「アップロード」https://wiki.virtualcast.jp/wiki/seed/upload 、最終更新 2025-10-24。2026-12-06 に確認）には、Unity を使わずに VCI を作ることや、.vci の中身の形は書かれていなかった。
- Day06IllustExhibition（`Day06IllustExhibition/make-exhibition-vci.html` で作った VCI）で、ルームで次のことが動いた。
  - VCIストレージ（「5-9」）への保存（オーナー・置いた位置・評価の数・人ごとの記録）
  - ルームで「アイテムの更新」をしたあと、また VCI を出し直したあとに、保存したものを読み直せた
  - 保存した位置に、額縁などの手に持てる部品を置き直せた（その部品の所有権を持っているパソコンで `SetPosition`・`SetRotation`。向きは `Quaternion.Euler(0, 角度, 0)` で作った）
- 手に持てる部品（SubItem）が101個（額縁20枚・評価ボタン80個・説明パネル1枚）の VCI でも、重くならずに動いた。評価ボタンは、額縁を動かすとついてきた（ボタンの所有権を持っているパソコンが、0.2秒ごとに置き直した）。
  - 公式のページには、手に持てる部品の数の上限や目安は書かれていなかった。
- 確かめたのは1つのアカウント・1つのルームだけ。ほかの人が額縁を持てないこと、ルームをまたいだ評価の合計、本当の「1日」（日本時間の0時）の区切りは、まだ確かめていない。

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
- **隠したい部品のまとまり（親）を大きさ（Scale）0 にして書き出さない。**大きさ0の親の中にある部品は位置が書き出されず、全部が真ん中に集まってしまった（UniVCI 0.45.3）。
  - 対策：書き出すときは大きさ1のままにしておき、VirtualCast で読み込まれたときに Lua で隠す。
  - **公式では未確認。2026-11-29 に Day03GrowingTree で起きたこと。**
  - 2026-11-30 に確認したページ（どれにも書かれていなかった）：マニュアルの目次 https://developer.virtualcast.jp/vci-docs/manual/index.html 、VCIObject のページ https://developer.virtualcast.jp/vci-docs/manual/components/VCIObject.html 、UniVCI の README https://github.com/virtual-cast/VCI 、GitHub の Issue で「scale」を検索した結果 https://github.com/virtual-cast/VCI/issues?q=scale
- **アップロードできるファイルの大きさ**：VirtualCast の Webサイトのアップロード画面に「100MBまでのファイルがアップロードできます」と出ていた（2026-12-06 に、Day06IllustExhibition のアップロードのときに見た）。
  - **公式では未確認。2026-12-06 に Day06IllustExhibition で確かめたこと。**公式Wiki「アップロード」https://wiki.virtualcast.jp/wiki/seed/upload （最終更新 2025-10-24。2026-12-06 に確認）には、大きさの上限は書かれていなかった。
  - 参考：Day06IllustExhibition の VCI は、イラスト20枚（JPEG 90%・長い辺1024）で約3〜4MB の見こみ（キット `docs/kit/day06/vci-from-browser.md` の「7」）。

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

### 5-7. 掴む・引き寄せを Lua で切り替える

（2026-11-30 に書き足し。公式ページで確認した日も 2026-11-30。どちらのページにも更新日の表示はない）

**`ForceUngrab()`：掴んでいる SubItem を強制的に手から離させる**
出典：https://developer.virtualcast.jp/vci-docs/api/classes/ExportTransform/ForceUngrab.html

- 書き方：`vci.assets.GetTransform("SubItem1").ForceUngrab()`（かっこの中には何も入れない）
- 実行したパソコンのプレイヤーにだけ効く
- 掴める SubItem でないときや、そのプレイヤーが掴んでいないときは何も起きない
- 所有者でないと使えないか、ほかの人のパソコンにも反映されるか：**未確認**
- 3日目（Day03GrowingTree）では、熟していない実を掴んだら、すぐ手から離れるようにした（＝熟した実だけ持てる）

**`SetAttractable(true/false)`：SubItem を引き寄せできるかを切り替える**
出典：https://developer.virtualcast.jp/vci-docs/api/classes/ExportTransform/SetAttractable.html ／ https://developer.virtualcast.jp/vci-docs/manual/behavior/attraction.html

- 書き方：`vci.assets.GetTransform("SubItem1").SetAttractable(true)`
- 引き寄せできるのは、VCISubItem がついていて、Grabbable がオンで、さらにこの設定が true のとき
- 最初の値は VCISubItem の「Attractable」の値。`vci.assets.SetSubItemAttractable` や `vci.assets._ALL_SetSubItemAttractable` でも変えられる
- ほかの人のパソコンにも反映されるか：**未確認**
- 3日目では、熟した実だけ引き寄せできるようにした。反映されるかがわからないので、念のため実の状態を受け取った全員のパソコンで、それぞれ `SetAttractable` を実行した

### 5-8. 同じ空間の中で共有するしくみ（3つのちがい）

（2026-12-01 に書き足し。developer.virtualcast.jp のページには更新日の表示がなく、「© Copyright 2025」とだけある）

| しくみ | どこまで届くか | 消えるとき | 出典 |
|---|---|---|---|
| `vci.state`（アイテム内同期変数） | 置かれた**その1個の VCI**の中で、同じ空間の全員 | VCI を再読み込み・削除したとき。ルームでは全員が出ても残る、スタジオでは初期化される | https://developer.virtualcast.jp/vci-docs/manual/networking/item_sync_variables.html |
| `vci.vc.studio.shared`（空間に紐づく変数） | 同じ空間（ルームやスタジオ）の中の、すべての VCI | ルームでは、その場から人がいなくなると初期化される。そのためルームでは使わないよう書かれている | https://developer.virtualcast.jp/vci-docs/manual/networking/global_sync_variables.html |
| `vci.message`（メッセージ） | `Emit` は、同じ空間のすべての VCI（別の人が出した同じ VCI も含む） | 送ったときだけ届く。あとから来た人には届かない | https://developer.virtualcast.jp/vci-docs/manual/networking/message.html |

- `vci.state` は1個の VCI あたり合計16KiB まで。
- メッセージは1回約4000バイトまで。`Emit` は負担が大きいので、くり返し（`update` の中など）呼ばない。
- メッセージと `_ALL_` 関数には通信量の制限があり、警告になる目安は初期設定で150回/秒。制限状態になると、しばらく呼び出しが無効になる（https://developer.virtualcast.jp/vci-docs/manual/networking/traffic_limit_spec/index.html）。
- 3つとも、**ちがうルームには届かない**（ちがうルームに届くと書かれたところはなかった）。
- **試してわかったこと（公式では未確認。2026-12-01 に Day04Check v0.2 で試した）**
  - 置いた人（Bさん）が出ていき、全員がいなくなったあとに、別の人（Aさん）だけで入った。この場合も、`vci.state` は残っていた。しかも、Aさんのパソコンで `update()` が最初に動いたときには、もう見えていた。
  - Webサイトでファイルを差しかえても、ルームに置いてある VCI は前のバージョンのまま出る。`vci.state` も残る。
  - ルームで「アイテムの更新」をして新しいバージョンにすると、**`vci.state` が全部消える**。公開したあとにファイルを直すと、更新したルームの VCI は、置いたばかりと同じ状態から始まる。VCI ストレージ（5-9）は消えない。
- 「だれが VCI を出したか」を教える機能や、「出したばかりか、前から置いてあったか」を見分ける機能は、公式資料に見つからなかった。わかるのは、今の VCI の持ち主（`vci.assets.IsMine`）だけ（2026-12-01 に確認。出典：https://developer.virtualcast.jp/vci-docs/api/events/index.html ／ https://developer.virtualcast.jp/vci-docs/manual/networking/vci_ownership.html）。

### 5-9. VCIストレージ（ルームをまたいで残る保存場所）

（2026-12-01 に書き足し）
出典：https://developer.virtualcast.jp/vci-docs/manual/networking/vci_storage.html ／ https://developer.virtualcast.jp/vci-docs/api/classes/ExportStorage/index.html と各関数のページ

- VirtualCast に**アップロードした VCI ごと**に1つの保存場所がある。同じ VCI をちがうルームで出していても、**同じ保存場所を使う**。
- VCI を再読み込み・削除しても、データは残る。
- **ルーム専用**（ページに「Room only」と書かれている）。スタジオで使えるかは**未確認**（使えないと読める）。
- 関数（どれも、結果があとからコールバック＝「終わったら呼ばれる関数」で届く）
  - `vci.storage.Set(key, value, callback)`：保存する
  - `vci.storage.Get(key, callback)`：読む。コールバックには結果と値が届く
  - `vci.storage.Delete(key, callback)`：消す
  - `vci.storage.SetWithTag(key, value, tag, callback)`：タグ（まとめて読むための名札）をつけて保存する
  - `vci.storage.GetValuesFromTag(tag, callback)`：同じタグのものをまとめて読む。保存した日時が新しい順に並んで届く
  - 結果（`ExportStorageResult`）には `isSuccess`・`errorType`・`errorMessage` がある
  - `errorType` は**数**。`vci.storage.errorTypes.KeyNotFound` のように、表の値とくらべる。種類は ConflictedCall・ExceededBatchCapacity・ExceededStorageCapacity・KeyNotFound・TagNotFound・NetworkError・ServerError・Undefined（それぞれの数は書かれていない）。出典：https://developer.virtualcast.jp/vci-docs/api/classes/ExportStorage/errorTypes.html（2026-12-02 に確認）
  - **試してわかったこと（2026-12-02 に Day04SharedTree で試した）**：保存されていない key を `Get` すると、失敗になり、`errorType` に 4 が届いた。文字の「KeyNotFound」では届かないので、文字でさがしてはいけない。
  - **試してわかったこと（2026-12-02 に Day04SharedTree で試した）**：`os.time()` は、`1796142080.34921` のような**小数つきの数**を返した。`tostring` で文字にすると小数も入る。保存するときは `math.floor` で整数にするか、読むときに小数つきでも読めるようにする。
- 制限
  - key：半角英数字64文字まで。value：文字列か数。文字列は UTF-8 で1KiB まで
  - 1つの保存場所に、最大1000組まで
  - 呼んでから通信が始まるまで、**最大10秒くらい**待たされる（まとめて送るしくみのため）。すぐに届いてほしいことには向かない
  - **同じ key に2人が同時に書くと、どちらが残るかわからない**（アトミック操作はできない）。通信が始まる前に同じ key に別の書き込みをすると、前のものは取り消される（`ConflictedCall`）
  - 1回にまとめて送れる量の上限（`ExceededBatchCapacity`）・保存場所の容量（`ExceededStorageCapacity`）の具体的な数：**未確認**
  - `GetValuesFromTag` で一度に読める件数・大きさの上限：**未確認**
  - 呼んでよい回数の上限：**未確認**（通信量の制限の対象には入っていない）
  - 1つの key に、2つ以上のタグをつけられるか：**未確認**
  - **試してわかったこと（公式では未確認。2026-12-01 に Day04Check で試した）**：1件約900文字のデータを300件、1秒に20件ずつ `SetWithTag` で保存し、`GetValuesFromTag` で300件まとめて読めた。
- 全部をまとめて消せるのは、VirtualCast のアセット情報のページから、投稿した人だけ。
- 公式は「ゲームのランキングやセーブデータ」に使うことを想定している。公式Wikiに「ルーム間ランキングサンプル」がある（https://wiki.virtualcast.jp/wiki/vci/sample/vcistorage/ranking 、最終更新 2023-08-03。中身は読んでいない）。
- ストアで配った VCI（ほかの人が取得したもの）も同じ保存場所を使うか：書かれたところは見つからなかった（公式では**未確認**）。
  - **試してわかったこと（2026-12-01 に Day04SharedTree で試した）**：Webサイトで、前にアップロードしたアイテムのファイルを新しい .vci に差しかえても、前に保存したデータをそのまま読めた（同じ保存場所を使っていた）。
  - **試してわかったこと（2026-12-01 に Day04Check で試した）**：Webサイトで公開にした VCI を、別のアカウントがストアから取得し、別のルームで出した。すると、もとのアカウントが保存した記録を読めた（同じ保存場所を使っていた）。

### 5-10. ルームとプレイヤーの情報

（2026-12-01 に書き足し。どれもルーム専用）
出典：https://developer.virtualcast.jp/vci-docs/api/classes/ExportRoom/index.html ／ https://developer.virtualcast.jp/vci-docs/api/classes/ExportRoomPlayer/index.html と各関数のページ

- `vci.vc.room.GetLocalPlayer()`：このパソコンのプレイヤーを取る
- `vci.vc.room.GetAllPlayers()`・`GetPlayerById(id)`：ルームの全員・ID からプレイヤーを取る
- プレイヤーの関数：`GetName()`（名前）、`GetId()`（ID）、`GetIsLocal()`（このパソコンの人か）、`GetUserType()`（例では "TSO" か "Anonymous"）、`IsRoomOwner()`（ルームのオーナーか）、`IsRoomAdmin()`
- `GetId()` は16文字までの文字列。中身に頼った処理はしないよう書かれている。次に入ったときも同じ ID か：公式では**未確認**
  - **試してわかったこと（2026-12-01 に Day04Check で試した）**：ルームから出て入り直しても、同じ人の `GetId()` は同じだった。同じルームに入り直すと、`GetRoomKey()` も同じだった。置いた VCI は、全員が出たあとも残っていて、`vci.state` も残っていた（そのルームの「ルームの状態更新」の設定は未確認）。
- `vci.vc.room.GetRoomKey()`：「ルームキー」という文字列を返す。中身が何か・ずっと同じか：**未確認**。ルームの名前を取る関数は見つからなかった
- `vci.vc.room.OnPlayerJoined(callback)`・`OnPlayerLeft(callback)`：人が入った・出たときに呼ばれる。届くのは `PlayerId` だけ
- 公式Wiki：ルームは退出してもなくならない（https://wiki.virtualcast.jp/wiki/virtualcast/room 、最終更新 2025-06-26）。「ルームの状態更新」が「許可」なら、アイテムの位置などが保存される。「不許可」だと全員が出たときに元に戻る（https://wiki.virtualcast.jp/wiki/virtualcast/room/state_update 、最終更新 2023-02-07）
- **全員が出たあとも、置いた VCI がルームに残るか**：書かれたところは見つからなかった（**未確認**）
- **VCI が消されたことを知るイベント**（onDestroy のようなもの）：見つからなかった。イベントは 5-3 の表のものだけ

### 5-11. 時刻

（2026-12-01 に書き足し）

- `os.clock()`：入門のサンプルで使われている（https://developer.virtualcast.jp/vci-docs/getting_started/index.html）
- `os.time()`：`vci.me.UnscaledTime` のページに「リアルタイムの時間を取得する関数として os.time() があります」とある（https://developer.virtualcast.jp/vci-docs/api/classes/ExportMe/UnscaledTime.html）。VCI の中で実際にどう動くか（日本時間か、など）：**未確認**
  - **試してわかったこと（公式では未確認。2026-12-01 に Day04Check で試した）**：VCI の中で `os.time()` を呼ぶと、今の時刻らしい数（1700000000 より大きく 4000000000 より小さい数）が返ってきた。
- `os.date()`：使えるか**未確認**
- `vci.me.Time`・`vci.me.UnscaledTime`：VirtualCast を起動してからの時間（https://developer.virtualcast.jp/vci-docs/api/classes/ExportMe/Time.html）。今の日付はわからない

---

## 6. 公開・配布

（2026-12-01 に書き足し）

- アップロード：公式Wiki https://wiki.virtualcast.jp/wiki/seed/upload （最終更新 2025-10-24）。公開・限定公開・非公開の細かい設定は、このページでは見つからなかった（**未確認**）
- ユーザーストア（https://virtualcast.jp/store/list）では、無料のものも「購入」の手順で取得し、インベントリに入る（https://wiki.virtualcast.jp/wiki/seed/use 、最終更新 2023-08-31）
- VR の中での購入：非公開のアイテムは買えない。無料のものは「取得」と表示される（https://wiki.virtualcast.jp/wiki/seed/purchasing 、最終更新 2024-10-23）
- ストアに出すときのルールは `docs/knowledge/safety-rules.md`「1-3. ユーザーストアガイドライン」を参照

---

## 7. 参考リンク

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
