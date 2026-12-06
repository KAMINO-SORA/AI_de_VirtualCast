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
| 6日目 | [day06](day06) | 【TODO：記事のリンク】 | 画像と文字を入れるだけでイラスト展示会のVCIを作れるHTML（make-exhibition-vci.html。Unityは使わない）、6日目のキット（day06-kit.zip：仕様書・知識ファイル2つ・動いた例）、6日目のあとに書き足したdocs/vci-knowledge.md |

- それぞれのフォルダに、zip（まとめてダウンロードする用）と、zipを展開したもの（ブラウザで読む用）を置いています
- AIの結果が記事と違ってうまくいかないときは、ここのファイルを使って記事の続きを進めてください
- 3日目の仕様書（docs/specs/growing-tree.md）は、Claudeの質問が記事と違ってうまく進まないときに、自分の VCI_Projects/docs/specs/ に置いて使えます
- 4日目・5日目の木は、VCIストレージ（保存場所）を使っています。保存場所はアップロードしたVCIごとに分かれています。かみのそらの商品ページから取得した木どうしはつながります。自分でアップロードした木は、自分でアップロードした木どうしでつながります
- 5日目の蝶のキラキラは、Effekseer 公式サンプル「HATO-Springhascome」（作者：HATOさん、CC0）を使っています。使うときは「Effekseer / HATO」と書いてください
- 6日目のキット（day06-kit.zip）は、記事の最初にダウンロードして、中の kit フォルダを自分の VCI_Projects\docs\ にコピーして使います。あなたの CLAUDE.md や知識ファイルは上書きしません
- 6日目のHTMLで作ったVCIの「ライセンス」は、HTMLで選べます。ほかの人の絵を展示するときは、描いた人の許可をとってください
- 2日目の知識ファイル（docs/knowledge/）は、かみのそらがClaudeに調べてまとめてもらったものです。内容は無保証です。法律などの判断が必要なときは、元の資料や専門家に確認してください

## ライセンス

それぞれのフォルダの `LICENSE.txt` に従います。

- コード・Lua・プロンプト：[MIT-0](https://opensource.org/license/MIT-0)
- VCI・3Dモデル・画像（他の方の素材をのぞく）：[CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/deed.ja)

自由にコピー・改造・再配布して使ってください（連絡は不要です）。
VirtualCastToolKit・UniVCI・UniVRM はここには入っていません。[公式ページ](https://developer.virtualcast.jp/vctk/)から入手してください。
かみのそらが推奨・関与しているかのような表示はご遠慮ください。内容は無保証です。
