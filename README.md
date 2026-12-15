# AI_de_VirtualCast

Qiitaのアドベントカレンダー「[AIを使ってVirtualCastを使いこなす Advent Calendar 2026](https://qiita.com/advent-calendar/2026/virtualcast-ai)」の記事で作ったものを置いています。

開発経験がなくても、ClaudeとChatGPTに手伝ってもらいながら、VirtualCastのアイテム「VCI」を作っていくカレンダーです。

※ VirtualCast公式とは関係のない、かみのそら個人のリポジトリです。

## 中身

| 日 | フォルダ | 記事 | 中身 |
|---|---|---|---|
| 1日目 | [day01](day01) | 【TODO：記事のリンク】 | USEすると形が変わるVCI（Day01ShapeChange.vci）、main.lua、基盤のCLAUDE.md・docs/vci-knowledge.md |
| 2日目 | [day02](day02) | 【TODO：記事のリンク】 | 目にやさしい「おちつきランプ」のVCI（Day02CalmLamp.vci）、main.lua、知識ファイルのルールを足したCLAUDE.md、docs/vci-knowledge.md（VirtualCastToolKit v1.6.0 版）、4つの知識ファイル（docs/knowledge/） |
| 3日目 | [day03](day03) | 【TODO：記事のリンク】 | 水やりで育って実がなる「そだつ木」のVCI（Day03GrowingTree.vci）、main.lua、Unityで組み立てるスクリプト（Day03GrowingTreeBuilder.cs）、仕様書（docs/specs/growing-tree.md） |
| 4日目 | [day04](day04) | 【TODO：記事のリンク】 | ほかのルームの人とも育てられる「みんなでそだつ木」のVCI（Day04SharedTree.vci）、main.lua、Unityで組み立てるスクリプト（Day04SharedTreeBuilder.cs）、仕様書（docs/specs/shared-tree.md）、ストアの説明文（store-text.md）、4日目までに書き足したCLAUDE.md・docs/vci-knowledge.md、確かめるための小さなVCI（check/Day04Check） |
| 5日目 | [day05](day05) | 【TODO：記事のリンク】 | 4日目の木の見た目を上げた「みんなでそだつ木」version 1.2（Day04SharedTree.vci）、main.lua、Unityで組み立てるスクリプト、Blenderで形とテクスチャを作るスクリプト（Blender/）、作った形とテクスチャ（Models/・Textures/）、蝶のキラキラ（Effekseer公式サンプル「HATO-Springhascome」、作者：HATOさん、CC0）、完成イメージの画像（preview/）、5日目までに書き足したCLAUDE.md・docs/vci-knowledge.md、キラキラを確かめる小さなVCI（check/Day04EffectCheck） |
| 7日目 | [day07](day07) | 【TODO：記事のリンク】 | Claude Codeに1回の頼みでまとめて作ってもらった9個のVCI（ふうせんポンポン・色おぼえ柱・ばくだんパス・せーの！ボタン・ぽこぽこ木琴・つみ箱タワー・世界の的当て・世界のお天気玉・世界ポスト）。公開用の .vci（vci/）、9個の main.lua（lua/）、組み立てスクリプト（Editor/Day07IdeasBuilder.cs）、改造のしかた（README.md）。改造の土台にするUnityの中身（シーン・マテリアル・音）は zip にだけ入れています |
| 8日目 | [day08](day08) | [記事](https://qiita.com/KAMINO-SORA/items/d2df5b5994da0f335ff6) | 音ゲーVCI「リズムパネル」。本体（RhythmPanel.vci）と、曲を足すカセット3つ（オリジナル曲・YouTube・ニコニコ動画）。説明（README.md）、ライセンスと曲の権利の説明（LICENSE.txt） |
| 9日目 | [day09](day09) | [記事](https://qiita.com/KAMINO-SORA/items/e5389f4f0ed05fe76e11) | 好きな曲の譜面とカセットを作る「譜面づくり」。9日目のキット（day09-kit.zip：README・譜面の決まり・タップの記録から譜面を作るプログラム）、タップ記録ページ「[Rhythm Panel Chart Studio](https://rhythm-panel-studio.kamino-sora.workers.dev/)」のソース（tap-page/index.html）、例の譜面とカセット2つ（ニコニコ動画 sm25153892・YouTube U9n0k8Zj0c8）、ライセンスと曲の権利の説明（LICENSE.txt） |
| 10日目 | [day10](day10) | [記事](https://qiita.com/KAMINO-SORA/items/2c9e451101193dc862a2) | 配信者さんへの設置型ギフト「応援トロフィー」。公開用（Day10Gift.vci、かみのそら向け）と確かめ用（Day10Gift_Solo.vci）、main.lua、見本の材料（Day10TrophySample.zip：トロフィーの形・色・ロゴの画像）、説明（README.md）、ライセンス（LICENSE.txt） |
| 11日目 | [day11](day11) | 【TODO：記事のリンク】 | 応援が増えるほど盛り上がる設置型ギフト「応援トロフィー 2026冬」（シーズン制）。公開用（Day11Gift.vci、かみのそら向け）と確かめ用（Day11Gift_Solo.vci）、main.lua、11日目のキット（day11-kit.zip：仕様書・知識ファイル・動いた例の main.lua と組み立てプログラム）、見た目の材料（Day11ShieldSample.zip：盾・木のトロフィー・金の星・ファンファーレ・Effekseer 公式サンプルのエフェクト2つ）、まとめてダウンロード（Day11Gift.zip）、説明（Day11Gift/README.md）、ライセンス（Day11Gift/LICENSE.txt） |

- `images` フォルダは、配布物ではなく、記事の画像の置き場所です（`images/day10/` のように日ごとに分けています）
- それぞれのフォルダに、zip（まとめてダウンロードする用）と、zipを展開したもの（ブラウザで読む用）を置いています
- AIの結果が記事と違ってうまくいかないときは、ここのファイルを使って記事の続きを進めてください
- 3日目の仕様書（docs/specs/growing-tree.md）は、Claudeの質問が記事と違ってうまく進まないときに、自分の VCI_Projects/docs/specs/ に置いて使えます
- 4日目・5日目の木は、VCIストレージ（保存場所）を使っています。保存場所はアップロードしたVCIごとに分かれています。かみのそらの商品ページから取得した木どうしはつながります。自分でアップロードした木は、自分でアップロードした木どうしでつながります
- 5日目の蝶のキラキラは、Effekseer 公式サンプル「HATO-Springhascome」（作者：HATOさん、CC0）を使っています。使うときは「Effekseer / HATO」と書いてください
- 7日目の9個は、デザインなしの試作です。改造して、自分のオリジナルにしてください。世界の的当て・お天気玉・ポストもVCIストレージを使っていて、保存場所はアップロードしたVCIごとに分かれます
- 9日目のキット（day09-kit.zip）は、展開して中の `kit` フォルダを `VCI_Projects/docs/` にコピーして使います。例のカセットに入っているのは譜面と動画IDだけで、曲と動画の権利はそれぞれの作者・権利者にあります
- 10日目の .vci は、かみのそら向けです（配信者のIDとして、かみのそらのIDが入っています）。自分のギフトにするときは、記事のとおりに自分のIDを入れて作ってください。見本の材料（Day10TrophySample.zip）は、展開して `VCI_Projects/Day10TrophySample/` に置いて使います
- 11日目のキット（day11-kit.zip）は、展開して中の `kit` フォルダを `VCI_Projects/docs/` にコピーして使います。見た目の材料（Day11ShieldSample.zip）は、展開して `VCI_Projects/Day11ShieldSample/` に置きます。エフェクトは Effekseer 公式サンプルの foot_smoke3（作者：BrokenDesk、CC0）と Benediction（作者：日陰者ピエール、CC0）です。使うときは「Effekseer / BrokenDesk / 日陰者ピエール」と書いてください
- 8日目のオリジナル曲（Blue Circuit・Starlight Dash・Midnight Overdrive）は、Claudeがプログラムで作った曲で、CC0 です。YouTube・ニコニコ動画のカセットに入っているのは譜面と動画IDだけで、曲と動画の権利はそれぞれの作者・権利者にあります。遊ぶときは、VirtualCast の Webページの「設定」→「Webビデオプレイヤー」に元の動画のURLを登録してください（動画IDの一覧は day08 の LICENSE.txt にあります）
- 2日目の知識ファイル（docs/knowledge/）は、かみのそらがClaudeに調べてまとめてもらったものです。内容は無保証です。法律などの判断が必要なときは、元の資料や専門家に確認してください

## ライセンス

それぞれのフォルダの `LICENSE.txt` に従います。

- コード・Lua・プロンプト：[MIT-0](https://opensource.org/license/MIT-0)
- VCI・3Dモデル・画像（他の方の素材をのぞく）：[CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/deed.ja)

自由にコピー・改造・再配布して使ってください（連絡は不要です）。
VirtualCastToolKit・UniVCI・UniVRM はここには入っていません。[公式ページ](https://developer.virtualcast.jp/vctk/)から入手してください。
かみのそらが推奨・関与しているかのような表示はご遠慮ください。内容は無保証です。
