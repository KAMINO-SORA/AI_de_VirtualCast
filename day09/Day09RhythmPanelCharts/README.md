# 9日目：音ゲーVCI「リズムパネル」の譜面とカセットの作り方

「[AIを使ってVirtualCastを使いこなす Advent Calendar 2026](https://qiita.com/advent-calendar/2026/virtualcast-ai)」9日目の配布ファイルです。
作り方は記事を見てください：【TODO：9日目の記事のURL】
前回（8日目）の記事：[音ゲーVCI「リズムパネル」の遊び方](https://qiita.com/KAMINO-SORA/items/d2df5b5994da0f335ff6)

好きな曲（ニコニコ動画・YouTube）を聴きながらタップした記録から、Claude が構成表と3難易度（EASY・NORMAL・HARD）の譜面を作り、タップ記録ページ「[Rhythm Panel Chart Studio](https://rhythm-panel-studio.kamino-sora.workers.dev/)」でカセット（.vci）にします。

## 入っているもの

| フォルダ・ファイル | 中身 |
|---|---|
| `kit/day09/` | **9日目のキット**（`../day09-kit.zip` と同じ中身）。展開して、中の `kit` フォルダを `VCI_Projects/docs/` にコピーして使います |
| `kit/day09/README.md` | キットの説明（AI への説明と、作業の流れ） |
| `kit/day09/chart-rules.md` | 譜面の決まり（場所・密度・両手押し・くり返し・盛り上がり・流れ） |
| `kit/day09/taps_to_chart.py` | タップの記録から、構成表と3難易度の譜面を作るプログラム（Python 3.8 以上。ほかのライブラリは使いません） |
| `tap-page/index.html` | タップ記録ページ「Rhythm Panel Chart Studio」のソース。公開しているページ：https://rhythm-panel-studio.kamino-sora.workers.dev/ |
| `examples/sm25153892/` | 記事で作った例：ニコニコ動画 sm25153892「世界の選択 - Freedom Paradise- / 暁Records」。タップの記録・構成表・3難易度の譜面・カセット |
| `examples/U9n0k8Zj0c8/` | もう1つの例：YouTube U9n0k8Zj0c8「白金ディスコ【ゆっくりが歌う】【cover】 / くにおくん / 音楽」（テンポが揺れる曲・途中で裏拍をたたいた例） |
| `LICENSE.txt` | ライセンスと、曲の権利についての説明 |

- 例のカセットは、どちらも version 1.0.0、作者「かみのそら」、ライセンス CC0、デバッグはオフです
- 遊ぶには、8日目のリズムパネル本体が必要です（[day08](../../day08)）
- 例のカセットで遊ぶときは、VirtualCast の Webページの「設定」→「Webビデオプレイヤー」の「動画URL」に、元の動画のURLを登録してください
  - https://www.nicovideo.jp/watch/sm25153892
  - https://www.youtube.com/watch?v=U9n0k8Zj0c8

## タップ記録ページ（Rhythm Panel Chart Studio）でできること

https://rhythm-panel-studio.kamino-sora.workers.dev/ をブラウザで開いて使います。

1. ずれを測る（クリック音に合わせてたたく）
2. 1回目：拍と区切り（Space＝拍、0〜4＝前奏・間奏・後奏／Aメロ／Bメロ／サビ／そのほか）
3. 2回目：たたきたいところ全部（Space・F・J）
4. 記録を保存（`動画ID-taps.json`）
5. 構成表の確認（Claude が作った `動画ID-structure.json` を、動画と一緒に再生して確かめ・直す）
6. 譜面のプレビュー（5×5のマスが光る）と、カセット（.vci）の保存（VCI の情報を入れる。作者は自分の名前に）

記録・構成表・譜面は、ブラウザの中だけで扱い、どこにも送りません。

## ライセンス

- キット（`kit/day09/`）とタップ記録ページ：[MIT-0](https://opensource.org/license/MIT-0)
- 例のカセット（.vci）と譜面のデータ：[CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/deed.ja)

ニコニコ動画・YouTube の曲と動画の権利は、それぞれの作者・権利者にあります。くわしくは `LICENSE.txt` を見てください。
