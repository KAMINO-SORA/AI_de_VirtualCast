# 6日目キット：ブラウザだけで VCI を作る（イラスト展示会）

- 作った人：かみのそら（下書き：Claude）
- 作った日：2026-12-06
- ライセンス：MIT-0（下の「ライセンス」を見てください）

Unity を使わずに、**自分のパソコンに置いた HTML をブラウザで開くだけ**で、VirtualCast の VCI を作るためのキットです。
Claude（AI）といっしょに、イラスト展示会の VCI と、それを作る HTML を作ることを目指します。

---

## 中身

```
docs/kit/day06/
├── README.md                     … このファイル
├── illust-exhibition-spec.md     … 仕様書（イラスト展示会 VCI ＋ VCI を作る HTML）。書きかえて使う
├── vci-from-browser.md           … 知識：ブラウザだけで VCI（GLB）をゼロから組み立てる
├── vci-storage-rating.md         … 知識：VCIストレージで、ルームをまたぐ評価・オーナー・位置を保存する
└── examples/
    └── make-vci-example.html     … 動いた例：画像2枚と文字を入れて .vci を作る HTML
```

| ファイル | 何に使うか |
|---|---|
| `illust-exhibition-spec.md` | 作りたいものを決める仕様書。【書きかえOK】のところを変えると、あなたの展示会になる |
| `vci-from-browser.md` | `.vci` の中身（GLB と VirtualCast 用の拡張）の書き方。JSON の例つき。手元に `.vci` がなくても、これと例の HTML で組み立てられる |
| `vci-storage-rating.md` | VCIストレージの使い方と制限。オーナーをルームごとに保存するしかた（確かめ済み）、位置と評価の保存のしかた（設計案） |
| `examples/make-vci-example.html` | 試作の最後の版。VirtualCast のルームで動いたもの |

### 例の HTML で確かめたこと（2026-12-06）

- ブラウザだけで作った `.vci` を、VirtualCast の Webサイトでアップロードでき、ルームで出せた
- 画像（PNG・JPEG）、日本語（めずらしい漢字・記号・絵文字・長い文）
- つかむ・USE・Lua
- オーナー登録：VCI を出した人だけが登録でき、ほかの人に上書きされない。ルームごとに VCIストレージに保存され、アイテムの更新・出し直しのあとも残る
- 結果は、VCI の中のランプの色でわかる（緑＝OK、赤＝だめ、黄＝途中、灰＝まだ）

**まだ作っていないもの**：額縁を20個まで増やす、評価と棒グラフ、金・銀・銅、位置の保存、JSON の保存・読み込み。これは、仕様書をもとに Claude と作ります。

---

## 使い方

### 1. キットを置く

あなたの VCI を作るフォルダ（`CLAUDE.md` があるフォルダ）の中に、`docs/kit/day06/` をそのままコピーします。

```
あなたのフォルダ/
├── CLAUDE.md            ← あなたのもの（キットには入っていません）
├── docs/
│   ├── vci-knowledge.md ← あなたのもの（キットには入っていません）
│   └── kit/
│       └── day06/       ← ここにキットを置く
└── …
```

**このキットは、あなたの `CLAUDE.md` や知識ファイルを上書きしません。** キットには、それらと同じ名前のファイルは入っていません。`docs/kit/day06/` の中に置くだけです。

### 2. 例の HTML を試す（なくてもよい）

1. `examples/make-vci-example.html` をダブルクリックします。→ ブラウザでページが開きます。インターネットにはつながりません。
2. 「テスト画像を入れる」を押します。→ 縦長と横長の画像が2枚入ります。
3. 「作者」をあなたの名前に変えて、「VCIをつくる」を押します。→ `.vci` ファイルがダウンロードされます。
4. VirtualCast の Webサイトで、アイテムとしてアップロード（または、テスト用のアイテムのファイルを差しかえ）します。
5. **ルーム**で VCI を出します。→ 横3.3m の板が出て、ランプ1が緑になれば、Lua が動いています。

ランプの意味は、ページの中の VCI の板に書いてあります（「1 スクリプト」「4 登録された」など）。

### 3. 仕様書を書きかえて、Claude に頼む

1. `illust-exhibition-spec.md` を開いて、【書きかえOK】のところを、あなたの展示会に合わせて変えます。
2. Claude に、たとえば次のように頼みます。

```
docs/kit/day06/ の README.md と知識ファイルを読んでから、
illust-exhibition-spec.md の仕様で、イラスト展示会の VCI と、それを作る HTML を作ってください。
examples/make-vci-example.html をもとにしてください。
```

3. Claude は、作る前に質問をして、作り方の案を出してくれるはずです。区切りごとに VR で確かめて、ランプの色を伝えながら進めます。

### AI への注意（知識ファイルの頭にも書いてあります）

キットの知識ファイルと、あなたが育てた知識ファイル（`docs/vci-knowledge.md` など）が食い違うときは、AI はどちらかに決めずに、あなたに食い違いを伝えて選んでもらうようになっています。

---

## 確かめた環境

- 2026-12-06、VirtualCast のルームで確かめた（アプリの版の番号は未確認）
- `.vci` の書き方の手本：VirtualCastToolKit v1.6.0（プロジェクト版）／UniVCI v0.45.3／UniVRM v0.131.3／Unity 6000.3.27f2 で書き出した `.vci`
- HTML を開いたブラウザ：Chromium 系のブラウザ（Windows 11）

VirtualCast や UniVCI の新しい版では、動きが変わることがあります。うまくいかないときは、まず例の HTML で作った VCI のランプが緑になるかを確かめてください。

---

## ライセンス

このキットのファイル（README.md・illust-exhibition-spec.md・vci-from-browser.md・vci-storage-rating.md・examples/make-vci-example.html）は、**MIT No Attribution（MIT-0）**です。自由に使う・書きかえる・配ることができます。名前を書く必要もありません。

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

- 例の HTML が作る VCI の中のライセンスは、はじめ「CC0」になっています。あなたの作品を入れて公開するときは、仕様書のとおりに選べるようにしてください（VCI の中のライセンスの書き方は `vci-from-browser.md` の「5-1」）。
- VirtualCast・VCI・UniVCI は、それぞれの会社・作者のものです。UniVCI は MIT ライセンス（https://github.com/virtual-cast/VCI）。
