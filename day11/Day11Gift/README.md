# Day11Gift：応援が増えるほど盛り上がる設置型ギフト（11日目）

「[AIを使ってVirtualCastを使いこなす Advent Calendar 2026](https://qiita.com/advent-calendar/2026/virtualcast-ai)」11日目の配布物です。
記事：【TODO：記事のリンク】

VirtualCast の商品ページ（どちらも 0 VCC）
- [応援トロフィー 2026冬](https://virtualcast.jp/products/0cea344ea85babed9d30c50e4432b8f64d3072278f4a4567031d3baea45b85fc)（公開版）
- [応援トロフィー 2026冬（ソロ確認）](https://virtualcast.jp/products/0c570c4ad1e645b8954299dd0f86e250d0dad3d4f9253dedd697c7588b1cb79d)（アカウント1つで全部の段階を見られる版）

10日目の設置型ギフト（応援トロフィー）を土台にして、**置いてくれた人が増えるほど演出やできることが増え、3か月ごとのシーズンで区切る**設置型ギフトを、Claude（AI）と作るためのキットと材料です。

- 人数で 木 → 銅 → 銀 → 金 に変わるトロフィー（買った人のルーム）
- 配信者のルームでは看板。名前・人数・「銅の盾まで あと3人」・NEW・記念の盾（銅・銀・金。配信者が好きな場所に動かせる）
- 配信者が看板を USE すると演出 ON。段階が上がると、紙吹雪・ファンファーレ・「10人達成！」・盾が上から降りてくる
- 50人で、配信者が手につけられる「金の星」（振ると虹色のキラキラ）
- シーズン（3か月）が終わると、記念の姿になる

※ VirtualCast公式とは関係のない、かみのそら個人の配布物です。

## 中身

| フォルダ・ファイル | 中身 | まとめてダウンロード |
|---|---|---|
| `vci/Day11Gift.vci` | 公開用の .vci（かみのそら向け。配信者のIDに、かみのそらのIDが入っています） | [Day11Gift.zip](../Day11Gift.zip) |
| `vci/Day11Gift_Solo.vci` | ソロ確認版（人数・日付・姿のスイッチつき。配信者も人数に数える。看板が50人になったときの姿を、アカウント1つで見られる見本） | 同上 |
| `lua/main.lua` | VCI のスクリプト（いちばん上の8行は、組み立てプログラムが版ごとに書きかえます） | 同上 |
| `kit/day11/` | 11日目のキット：仕様書（season-gift-spec.md）、知識ファイル（season-gift-knowledge.md）、動いた例（examples/：main.lua・組み立てプログラム）、README | [day11-kit.zip](../day11-kit.zip) |
| `Day11ShieldSample/` | 見た目の材料：盾（銅・銀・金）、木のトロフィー（TrophyWood.fbx・木目）、金の星、ファンファーレの音、エフェクト2つ（Effekseer 公式サンプル、CC0） | [Day11ShieldSample.zip](../Day11ShieldSample.zip) |

10日目の配布物（[day10](../../day10)）の `Day10Gift` と `Day10TrophySample` も使います。

## 使い方

1. `day11-kit.zip` を展開して、中の `kit` フォルダを `VCI_Projects/docs/` にコピーする（`VCI_Projects/docs/kit/day11/` ができます。あなたのほかのファイルは上書きしません）
2. `Day11ShieldSample.zip` を展開して、`VCI_Projects/Day11ShieldSample/` に置く
3. `docs/kit/day11/season-gift-spec.md` の「0. 書きかえるところ」を、自分のもの（配信者のID・作者名・アイテム名・シーズン名・日付）にする
4. Claude Code に、記事の頼む文で頼む

くわしくは記事と `kit/day11/README.md` を見てください。

## 気をつけること

- `vci/` の .vci は、かみのそら向けです。自分のギフトにするときは、記事のとおりに自分のIDを入れて作ってください
- examples と lua の ID は「＜あなたのID＞」にしてあります。仕様書に書いた自分のIDで、Claude が書きかえます
- 看板には、名乗った人の表示名が出ます。ストアの説明に書いてください
- エフェクトを使うときは、VCI とストアの説明に「Effekseer」「BrokenDesk」「日陰者ピエール」の名前を書いてください（Effekseer 公式のお願い）
- 盾・トロフィーに、ほかの会社のロゴや実在の賞の名前は入れないでください
- お金やストアのルールについては、わたしは専門家ではありません。VirtualCast の公式のガイドラインを見てください

## ライセンス

`LICENSE.txt` を見てください（キットは MIT-0、材料は CC0、エフェクトはそれぞれの作者による CC0）。
