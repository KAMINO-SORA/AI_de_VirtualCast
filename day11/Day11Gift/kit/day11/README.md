# 11日目キット：シーズン制の設置型ギフト（応援トロフィー 2026冬）

- 作った人：かみのそら（下書き：Claude）
- 作った日：2026-12-15
- ライセンス：MIT-0（下の「ライセンス」を見てください）

10日目の設置型ギフト（応援トロフィー）を土台にして、**置いてくれた人が増えるほど演出が増え、できることも増えていき、3か月ごとのシーズンで区切る**設置型ギフトを、Claude（AI）といっしょに作るためのキットです。

- 人数で 木 → 銅 → 銀 → 金 に変わるトロフィー
- 配信者のルームでは看板。名前・人数・「銅の盾まで あと3人」・NEW・記念の盾（銅・銀・金。配信者が好きな場所に動かせて、置いた場所は保存される）
- 金（50人）になると、看板の横に「金の星」。配信者が手につけて振ると、虹色のキラキラ
- 配信者が看板を USE すると演出 ON。段階が上がると、紙吹雪・ファンファーレ・「10人達成！」・盾が上から降りてくる

> **VR で確かめたところ**（2026-12-15）：version 1.0 のテスト版で、人数スイッチの全段階・達成演出・日付スイッチ・金の星を手につけて振る、が動きました。
> そのあと version 1.1 で、金の星を看板の側へ移し、盾を動かせるようにし、音とエフェクトの大きさを直しました。1.1 も VR で確かめて動きました。
> version 1.2 で、ファンファーレをさらに小さく（0.1）し、つかめるところ（当たり判定）を見えている形にそわせました。1.2 も VR で確かめて、問題ありませんでした。

---

## 中身

```
docs/kit/day11/
├── README.md                    … このファイル
├── season-gift-spec.md          … 仕様書。【書きかえる】ところを自分のものにして使う
├── season-gift-knowledge.md     … 知識：試作でわかったこと（10日目のしくみも、これだけで読める）
└── examples/
    ├── main.lua                 … VCI のスクリプト（3つの版の元。いちばん上の8行を組み立てプログラムが書きかえる）
    ├── Test11GiftBuilder.cs     … Unity の組み立てプログラム（3つの版の .vci を書き出す・写真を撮る）
    └── Test11Gift.Editor.asmdef … 組み立てプログラムの設定（参照：VCI・UniVCI.Editor・UniGLTF・TextMeshPro・Effekseer）
```

## 使い方

1. 材料を用意する：`Day10TrophySample`（トロフィー）と `Day11ShieldSample`（盾・木目・金の星・ファンファーレ・エフェクト）。自分の材料がなければ、そのまま使えます。
2. `season-gift-spec.md` の「0. 書きかえるところ」を、自分のもの（配信者の ID・作者名・アイテム名・シーズン名・日付）にする。
3. Claude などの AI に、次のように頼む：
   「`docs/kit/day11/season-gift-spec.md` の仕様で、設置型ギフトを作ってください。作り方は `season-gift-knowledge.md` と `examples/` を見てください」
4. AI が Unity のプロジェクトを用意し、`examples/` をもとに組み立てて、3つの版（テスト版・ソロ確認版・公開版）の `.vci` を書き出します。
5. テスト版をアップロードして、VR で確かめる（下の「確かめ方」）。
6. 公開版をアップロードする。テスト版・公開版は**別のアイテム**にする。次のシーズンは、新しいアイテムにする（記録が分かれる）。

### 例をそのまま使うとき（Unity）

1. VirtualCastToolKit（プロジェクト版）を展開した Unity プロジェクトに、`Assets/（名前）/` を作る。
2. その中に `main.lua`、`Editor/` に `Test11GiftBuilder.cs` と `Test11Gift.Editor.asmdef` を入れる。
3. 材料を、次の場所に入れる（組み立てプログラムが、この場所を読みます）：
   - `Trophy/`：`Trophy.fbx`・`trophy_colors.png`・`wappen.png`（Day10TrophySample）、`TrophyWood.fbx`・`trophy_wood.png`（Day11ShieldSample）
   - `Shield/`：`Shield.fbx`・`shield_bronze.png`・`shield_silver.png`・`shield_gold.png`・`wappen.png`
   - `Star/`：`GoldStar.fbx`・`gold_star.png`
   - `Effects/`：`foot_smoke3/`・`Benediction/`（フォルダの形のまま）
   - `Sound/`：`fanfare.wav`
4. `Assets/TextMesh Pro`（TMP Essential Resources）を入れる。
5. フォルダ名を `Test11Gift` 以外にしたときは、`Test11GiftBuilder.cs` の `Folder` を直す。
6. 上のメニュー「Test11」→「1. 写真を撮る」→「2. ギフトを組み立てて書き出す」。`Output/` に3つの `.vci` ができる。

## 確かめ方（テスト版・アカウント1つ）

VR で確かめるのは、次の3つだけです。結果は札のランプと見た目でわかります（コンソールは見なくてよい）。

1. **人数スイッチ（青）**で 0→1→4→10→25 人と進め、看板の段階と、演出 ON のときの達成演出（文字・紙吹雪・音・盾が降りる）を見る。OFF にして 50 人にし、ON にすると「留守のあいだに…」と金の盾
2. **日付スイッチ（オレンジ）**で、シーズンの前（宣伝・盾なし）とあと（「最終 50 人」・盾3つ・キラキラなし）
3. 50人の看板の横の**金の星**を手につけて振る（ランプ5・6が緑）
4. **盾**を好きな場所に動かし、アイテムの更新のあとも、その場所にもどるかを見る

トロフィーの姿は、**姿スイッチ（緑）**で見られます。

くわしい手順は、試作のプロジェクトの `Test11Gift/README.md` にあります。

## 気をつけること

- 看板は配信に映ります。名乗る（USE する）と表示名が出ることを、ストアの説明に書いてください。
- エフェクトの作者（Effekseer、BrokenDesk、日陰者ピエール）の名前を、VCI とストアの説明に書いてください（Effekseer 公式のお願い）。
- 盾・トロフィーに、ほかの会社のロゴ（動画サイトの再生ボタンの形など）や実在の賞の名前は入れないでください。
- 強い点滅や、まぶしい光は出さないでください。金の星のキラキラは、手を速く動かしたときだけ出し、色はパステルの虹色をゆっくり変え、明るさを少しおさえ、続けて8秒までにしてあります。

## ライセンス

このキットの文章・`examples/` のプログラム：**MIT-0**（https://opensource.org/license/MIT-0 ）

```
MIT No Attribution

Copyright 2026 かみのそら

Permission is hereby granted, free of charge, to any person obtaining a copy of this
software and associated documentation files (the "Software"), to deal in the Software
without restriction, including without limitation the rights to use, copy, modify,
merge, publish, distribute, sublicense, and/or sell copies of the Software, and to
permit persons to whom the Software is furnished to do so.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED,
INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A
PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT
HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION
OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE
SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
```

材料（`Day10TrophySample`・`Day11ShieldSample`）は、それぞれの `LICENSE.txt` を見てください（形・画像・音は CC0、エフェクトはそれぞれの作者による CC0）。このキットには材料そのものは入っていません。
