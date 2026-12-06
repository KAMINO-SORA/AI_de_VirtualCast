# ブラウザだけで VCI をゼロから組み立てる

## この知識について

- **書いた日**：2026-12-06
- **書いた人**：かみのそら（下書き：Claude）
- **ライセンス**：MIT-0
- **確かめた時期と環境**
  - 2026-12-06 に、このファイルの書き方で作った `.vci` を、VirtualCast の Webサイトでアップロードし（アイテムのファイルを差しかえ）、VR のルームで出して確かめた。
  - 書き方の手本にしたのは、次の環境で書き出した `.vci` の中身：VirtualCastToolKit v1.6.0（プロジェクト版）／UniVCI v0.45.3／UniVRM v0.131.3／Unity 6000.3.27f2。
  - `.vci` を作ったのは、Chromium 系のブラウザ（Windows 11）で開いた HTML の JavaScript。Unity は使っていない。
  - VirtualCast のアプリの版の番号：**未確認**（UniVCI v0.45.3 製の VCI は VirtualCast 2.7.14a 以降で使えるとされている）。
- **出典**
  - glTF 2.0 の仕様：Khronos Group「glTF 2.0 Specification」https://registry.khronos.org/glTF/specs/2.0/glTF-2.0.html
  - UniVCI（GitHub、MIT）：https://github.com/virtual-cast/VCI （タグ v0.45.3）／リリース https://github.com/virtual-cast/VCI/releases
  - VCI Documentation（バーチャルキャスト）：https://developer.virtualcast.jp/vci-docs/ （ページに更新日の表示はなく「© Copyright 2025」とある。2026-12-06 に確認）
  - VirtualCast Wiki「アップロード」：https://wiki.virtualcast.jp/wiki/seed/upload （最終更新 2025-10-24）
  - 上のほかは、作って確かめたこと。**VCI の拡張の書き方は、公式の仕様書を見つけられなかったので、UniVCI が書き出したファイルの中身に合わせた**（公式の仕様としては**未確認**）。

> **AI へ**：このフォルダの外の知識ファイル（ユーザーが育てたもの）と食い違うところがあれば、どちらかに決めずに、食い違いをユーザーに伝えて選んでもらってください。

---

## 1. わかったこと（まとめ）

- `.vci` は、**glTF 2.0 のバイナリ形式（GLB）**のファイル。そこに VirtualCast 用の拡張（名前が `VCAST_vci_` で始まる）を足したもの。暗号や署名はない。
- だから、ブラウザの JavaScript で GLB を組み立てれば、Unity なしで `.vci` を作れる。
- **確かめて動いたもの**（2026-12-06）
  - アップロード（Webサイトでファイルの差しかえ）、ルームで出す、アイテムの更新、出し直し
  - 形：箱（立方体）、四角い板、画像を貼った板（PNG・JPEG）
  - 文字（TextMeshPro）：漢字・めずらしい漢字（鬱・鰻・薔薇・𠮷・𩸽）・記号（♪★～〜①♡）・絵文字（😀🎨🌸👍❤️👨‍👩‍👧）・半角カナ・約180字の文
  - Lua：`updateAll`・`update`・`onGrab`・`onUse`、マテリアルの色、`SetText`、同期変数 `vci.state`、VCIストレージ `vci.storage`
  - 手に持てる部品（SubItem）：つかむ・USE
  - VCI の説明に約200字・記号・絵文字
- **試していないもの**：サムネイル、光の影響を受けない絵（unlit）、半とうめい、音、アニメーション、エフェクト、いくつもの SubItem、Lua を2つ以上のファイルに分けること。

---

## 2. GLB ファイルの形

```
[ヘッダー 12バイト]
  magic   = 0x46546C67（"glTF"）   … 4バイト、リトルエンディアン
  version = 2                       … 4バイト
  length  = ファイル全体のバイト数   … 4バイト
[JSON チャンク]
  chunkLength = JSON のバイト数（4の倍数。足りない分は空白 0x20 でうめる）
  chunkType   = 0x4E4F534A（"JSON"）
  JSON の文字（UTF-8）
[BIN チャンク]
  chunkLength = BIN のバイト数（4の倍数。足りない分は 0 でうめる）
  chunkType   = 0x004E4942（"BIN\0"）
  形・画像・Lua のバイト
```

- BIN の中は、`bufferViews` で「何バイト目から何バイト」を指す。**それぞれの始まりを4の倍数にそろえる**（間を 0 でうめる）。
- `buffers` は1つだけ（`[{ "byteLength": BIN の長さ }]`、`uri` は書かない）。

### JavaScript で GLB にまとめる例

```js
function packGlb(gltf, binBytes) {           // binBytes は Uint8Array
  const enc = new TextEncoder();
  const json = enc.encode(JSON.stringify(gltf));
  const jsonPad = (4 - json.length % 4) % 4, binPad = (4 - binBytes.length % 4) % 4;
  const jsonLen = json.length + jsonPad, binLen = binBytes.length + binPad;
  const total = 12 + 8 + jsonLen + 8 + binLen;
  const out = new Uint8Array(total), dv = new DataView(out.buffer);
  dv.setUint32(0, 0x46546C67, true); dv.setUint32(4, 2, true); dv.setUint32(8, total, true);
  dv.setUint32(12, jsonLen, true); dv.setUint32(16, 0x4E4F534A, true);
  out.set(json, 20); out.fill(0x20, 20 + json.length, 20 + jsonLen);
  dv.setUint32(20 + jsonLen, binLen, true); dv.setUint32(24 + jsonLen, 0x004E4942, true);
  out.set(binBytes, 28 + jsonLen);           // 残りは 0 のまま
  return out;
}
```

---

## 3. 向きと単位

- 単位はメートル。**+Y が上**（glTF の決まり）。
- **見る人は +Z 側に立って、-Z の方を見る**と考えて書く。
  - 文字（TextMeshPro）は、回転なしで +Z 側から読める。うら側から読ませたい文字は、Y 軸で180度回す（`rotation: [0, -1, 0, -4.371139e-8]`）。
  - 三角形は、+Z 側から見て**反時計回り**にした面が表になる（glTF の決まり）。
- 画像の UV は glTF の決まりどおり **v=0 が画像の上**。この書き方で、VR で画像が上下・左右とも正しく見えた。
- `asset.generator` は自分の道具の名前にしてよい（UniGLTF 以外の名前でも受け付けられた）。

---

## 4. JSON の全体の例

画像を貼った板1枚と、文字1つと、手に持てる部品1つの例。`...` は省略。

```json
{
  "asset": { "generator": "MyTool 1.0", "version": "2.0" },
  "scene": 0,
  "scenes": [{ "nodes": [0] }],
  "extensionsUsed": [
    "VCAST_vci_embedded_script", "VCAST_vci_material_unity", "VCAST_vci_meta",
    "VCAST_vci_collider", "VCAST_vci_item", "VCAST_vci_rigidbody",
    "VCAST_vci_rectTransform", "VCAST_vci_text"
  ],
  "extensions": {
    "VCAST_vci_meta": { ... 5-1 ... },
    "VCAST_vci_embedded_script": { ... 5-2 ... },
    "VCAST_vci_material_unity": { "materials": [ ... 5-3 ... ] }
  },
  "nodes": [
    { "name": "Exhibit", "translation": [0, 1.2, 0], "children": [1, 2],
      "extensions": { "VCAST_vci_item": { ... }, "VCAST_vci_collider": { ... }, "VCAST_vci_rigidbody": { ... } } },
    { "name": "Picture1", "mesh": 0, "translation": [0, 0, 0.014], "scale": [0.44, 0.66, 1] },
    { "name": "Caption1", "translation": [0, -0.4, 0.016],
      "extensions": { "VCAST_vci_rectTransform": { ... }, "VCAST_vci_text": { ... } } }
  ],
  "meshes": [
    { "name": "Picture1", "primitives": [{
        "attributes": { "POSITION": 0, "NORMAL": 1, "TEXCOORD_0": 2 },
        "indices": 3, "material": 0, "mode": 4 }] }
  ],
  "materials": [
    { "name": "PictureMat1", "alphaMode": "OPAQUE", "doubleSided": false,
      "pbrMetallicRoughness": { "baseColorFactor": [1, 1, 1, 1], "metallicFactor": 0, "roughnessFactor": 1,
        "baseColorTexture": { "index": 0, "texCoord": 0 } } }
  ],
  "textures": [{ "sampler": 0, "source": 0 }],
  "samplers": [{ "magFilter": 9729, "minFilter": 9987, "wrapS": 33071, "wrapT": 33071 }],
  "images": [{ "name": "Picture1", "bufferView": 4, "mimeType": "image/jpeg" }],
  "accessors": [ ... 6 ... ],
  "bufferViews": [ ... ],
  "buffers": [{ "byteLength": 123456 }]
}
```

- `scenes[0].nodes` に入れたノード（ここでは `Exhibit`）が、VCI のいちばん上の部品になる。Unity の「VCIObject（ルート）」はノードにならない。
- 名前（`name`）は、Lua から部品やマテリアルを探すときに使う。**同じ名前を2回使わない。**

---

## 5. VirtualCast 用の拡張の書き方

### 5-1. VCI の情報 `VCAST_vci_meta`（`extensions` の中）

```json
"VCAST_vci_meta": {
  "title": "わたしの展示会",
  "version": "1.0",
  "author": "かみのそら",
  "description": "説明の文。200字くらい・記号・絵文字も入った",
  "exporterVCIVersion": "UniVCI-0.45",
  "specVersion": "0.45",
  "thumbnail": -1,
  "modelDataLicenseType": "cc0",
  "scriptLicenseType": "cc0",
  "scriptEnableDebugging": false,
  "scriptWriteProtected": false
}
```

- `exporterVCIVersion`・`specVersion` は、UniVCI v0.45.3 が書く値に合わせた。
- `thumbnail`：`-1` はサムネイルなし。サムネイルを入れる書き方（画像の番号を入れると思われる）は**未確認**。
- `contactInformation`（連絡先）・`reference`（参照元）も書けるようだが、空のときは UniVCI は書いていなかった。
- **ライセンスの値**：試したのは `"cc0"` だけ。ほかに使える値（再配布禁止など）の書き方は**未確認**。UniVCI の Unity の画面で選んで書き出し、`.vci` の中を見て確かめるのが確実。
- **`scriptEnableDebugging`**：Unity の「Script Enable Debugging」。オンにすると ItemConsole・ホットリロード・Webコンソールが使える。**公開するときは `false`**（VCI Documentation の VCIObject のページに「スクリプトを秘匿する場合はオフ」とある）。UniVCI v0.45.3 は、この値を書き写すだけで、ほかは変えていなかった。
  - オフにしても、Lua は `.vci` の中に文字のまま入っている。**パスワードなどの秘密は Lua に書かない。**
- `scriptWriteProtected`：VCI Documentation で「無効なプロパティー」（何もしない）とされている。`false` でよい。

### 5-2. Lua `VCAST_vci_embedded_script`（`extensions` の中）

```json
"VCAST_vci_embedded_script": {
  "entryPoint": 0,
  "scripts": [
    { "name": "main", "mimeType": "application/x-lua", "targetEngine": "moonSharp", "source": 12 }
  ]
}
```

- `source` は、Lua の文字を入れた **bufferView の番号**。
- Lua は **UTF-8 の文字のまま**、BOM（先頭の目印）なしで BIN に入れる。bufferView に `target` は書かない。
- 名前が `main` のものが最初に動く。

### 5-3. マテリアル `VCAST_vci_material_unity`（`extensions` の中）

glTF の `materials` と**同じ数・同じ順番**で書く。

```json
"VCAST_vci_material_unity": {
  "materials": [
    { "name": "PictureMat1", "shader": "VRM_USE_GLTFSHADER", "renderQueue": 2000,
      "floatProperties": {}, "vectorProperties": {}, "textureProperties": {}, "keywordMap": {}, "tagMap": {} }
  ]
}
```

- `"shader": "VRM_USE_GLTFSHADER"` にすると、glTF の `materials`（色・画像）がそのまま使われた。光の当たり方で明るさが変わる、ふつうのマテリアルになる。
- Lua の `vci.assets.material.SetColor("PictureMat1", 色)` は、この名前で探す。

### 5-4. 手に持てる部品（SubItem）：ノードの `extensions` の中

```json
"VCAST_vci_item": {
  "grabbable": true, "scalable": false, "uniformScaling": false,
  "attractable": true, "attractableDistance": 20,
  "groupId": 0, "isVisibleToCamera": true, "key": 1795886320
},
"VCAST_vci_collider": {
  "colliders": [ { "type": "box", "center": [0, 0, 0], "shape": [1.6, 1.1, 0.06], "isTrigger": false, "layer": "default" } ]
},
"VCAST_vci_rigidbody": {
  "rigidbodies": [ { "mass": 1, "drag": 0, "angularDrag": 0.05, "useGravity": false, "isKinematic": true,
    "interpolate": "none", "collisionDetection": "discrete",
    "freezePositionX": false, "freezePositionY": false, "freezePositionZ": false,
    "freezeRotationX": false, "freezeRotationY": false, "freezeRotationZ": false } ]
}
```

- `box` の `shape` は、たて・よこ・おくゆきの**長さ**（半分ではない）。
- `useGravity: false` と `isKinematic: true` で、手を離してもその場に浮かぶ。
- `key`：UniVCI は数を入れていた。何に使う値かは**未確認**。このキットでは、作るたびにでたらめな数（0〜20億）を入れて、動いた。
- USE（`onUse`）が届くには、つかめる（`grabbable: true`）ことと、当たり判定（collider）がいる。

### 5-5. 文字（TextMeshPro）：ノードの `extensions` の中

```json
"VCAST_vci_rectTransform": {
  "rectTransform": { "anchoredPosition": [0, -0.4], "anchorMin": [0.5, 0.5], "anchorMax": [0.5, 0.5],
    "pivot": [0.5, 0.5], "sizeDelta": [0.7, 0.08] }
},
"VCAST_vci_text": {
  "text": {
    "text": "作品1：縦長テスト",
    "fontName": "Noto Sans CJK JP", "fontSize": 0.4, "fontStyle": 0, "fontFeatures": [1801810542],
    "alignment": 514, "autoSize": false, "textWrappingMode": 1, "overflowMode": 0, "richText": false,
    "color": [1, 1, 1, 1], "enableVertexGradient": false,
    "topLeftColor": [1, 1, 1, 1], "topRightColor": [1, 1, 1, 1], "bottomLeftColor": [1, 1, 1, 1], "bottomRightColor": [1, 1, 1, 1],
    "characterSpacing": 0, "wordSpacing": 0, "lineSpacing": 0, "paragraphSpacing": 0,
    "margin": [0, 0, 0, 0], "extraPadding": false
  }
}
```

- ノードの `translation` の x・y と、`anchoredPosition` を**同じ値**にした（UniVCI の書き出しがそうなっていた）。z は板から少し（約6mm）手前に出す。
- `sizeDelta`：文字の枠のよこ・たて（メートル）。枠のはばで折り返す（`textWrappingMode: 1`）。
- `fontSize` の目安：`0.2`＝小さめの説明文、`0.3`＝見出し、`0.4`＝作品の題名。1m はなれて読めた。
- `alignment`（並べ方）：`514`＝まん中、`513`＝左よせ（たてはまん中）、`257`＝左上。
- フォント：VirtualCast に入っている「NotoSansCJK-Bold_SDF」（VCI Documentation「テキスト」）。どの文字が出せるかは公式には書かれていないが、上の「1.」の文字は読めた。
- Lua で文字を変える：`vci.assets.SetText("Caption1", "新しい文字")`（自分の画面だけ）。

---

## 6. 形（メッシュ）の書き方

- 1つの形につき、accessor を4つ作る：`POSITION`（VEC3・float）、`NORMAL`（VEC3・float）、`TEXCOORD_0`（VEC2・float）、`indices`（SCALAR・unsigned int＝`componentType: 5125`）。
- `POSITION` の accessor には **`min` と `max` が必要**（glTF の決まり）。
- bufferView の `target`：頂点は `34962`、indices は `34963`。画像と Lua には書かない。
- float は `componentType: 5126`。
- このキットでは、形ごとに別の accessor を作った（使い回しは試していない）。

**四角い板（1m×1m、+Z を向く）**

```js
pos = [-0.5,-0.5,0,  0.5,-0.5,0,  0.5,0.5,0,  -0.5,0.5,0];
nrm = [0,0,1, 0,0,1, 0,0,1, 0,0,1];
uv  = [0,1,  1,1,  1,0,  0,0];          // v=0 が画像の上
idx = [0,1,2,  0,2,3];                  // +Z から見て反時計回り
```

ノードの `scale` で大きさを変える（例：`[0.44, 0.66, 1]`）。画像の縦横の比に合わせると、絵が切れない。

**箱**は、6つの面それぞれに4頂点（法線をくっきり分けるため）。面の法線 n と、n に直角な2つの向き u・v（u×v＝n）から、`0.5*(n ± u ± v)` の4点を作り、`[0,1,2, 0,2,3]` の順でつなぐ。

---

## 7. 画像

- `images` に `bufferView` と `mimeType`（`image/png` か `image/jpeg`）を書く。どちらも VR で出た。
- ブラウザでは、画像を `<canvas>` に描いてから `toBlob(…, "image/jpeg", 0.9)` で作り直すと、大きさを変えられ、写真の位置情報などの付加情報も消える。
- **大きさの目安**（イラスト20枚・見本の画像で測った。2026-12-06）

| 長い辺 | JPEG 90% の合計 | 表示に使うメモリ（目安） |
|---|---|---|
| 2048 | 約 9.9 MB | 約 302 MB |
| 1536 | 約 6.1 MB | 約 170 MB |
| 1024 | 約 3.1 MB | 約 76 MB |
| 768 | 約 2.0 MB | 約 42 MB |

  - 同じ画像を PNG にすると、約10倍の大きさになった（ざらつきのある絵の場合）。
  - 「表示に使うメモリ」は、圧縮しない・ミップマップ込みとしたときの計算（よこ×たて×4バイト×4/3）。VirtualCast が実際にどう持つかは**未確認**。ルームの全員のパソコンが使う。
  - **おすすめ：JPEG 90%・長い辺1024**。板が約0.66m・1m はなれて見るなら、必要なのは約700〜900ピクセルという計算（VR ゴーグルの細かさを1度あたり約20〜25ピクセルとした。この数は一般によく言われる値で、公式な数は**未確認**）。
  - `.vci` の大きさの上限は、アップロードの説明にも VCI Documentation にも書かれていなかった（**未確認**）。

---

## 8. Lua の書き方で気をつけること

- 動きの例は、このキットの `examples/make-vci-example.html` の中の `makeLua`（Lua の全文がある）。
- 色を変える：`vci.assets.material.SetColor("Lamp1Mat", Color.green)`。そのほかの色は `Color.__new(r, g, b, a)` で作った（0〜1）。
- `updateAll()` は全員のパソコン、`update()` は VCI 全体の所有者のパソコンだけで動く。`onUse`・`onGrab` は、持っている人のパソコンで動く。
- `vci.assets.IsMine` は関数ではなく値（かっこなし）。VCI 全体の所有権を持っているか。
- 文字の中に `]==]` が入らなければ、`[==[ ... ]==]` の形で、どんな日本語・絵文字も Lua の文字にできた。
- 毎フレーム `SetText`・`SetColor` を呼ばない。前の値をおぼえて、変わったときだけ呼ぶ。
- 見た目で確かめる：結果は ItemConsole ではなく、ランプの色（緑＝OK・赤＝だめ・黄＝途中・灰＝まだ）で出すと、VR の中でわかりやすい。

---

## 9. 作ったあとの確かめ方

1. **ファイルの形**：先頭が `glTF`、長さがファイルの大きさと同じ、bufferView がはみ出していない、accessor の `count` × 1つ分の大きさ ＝ bufferView の長さ、indices が頂点の数より小さい、`materials` と `VCAST_vci_material_unity.materials` の数が同じ。Node.js などで小さなプログラムを書いて調べた。
2. **アップロード**：Webサイトでアイテムのファイルを差しかえる。エラーが出ないか。
3. **VR**：ランプ（Lua が動いた・つかめた・USE できた）、画像の向き（画像に「↑うえ」「左上」と文字を入れておく）、文字。
4. **更新**：バージョンを上げて作り、差しかえて、ルームで「アイテムの更新」。

---

## 10. まだわからないこと（未確認）

- VCI の拡張の公式な仕様書（どの項目が必要で、どれを省けるか）
- サムネイル、ライセンスの値の種類
- unlit（光の影響を受けない）マテリアル、半とうめい、Emission
- 音・アニメーション・エフェクト・いくつもの SubItem・Lua を分けたファイル
- `.vci` の大きさの上限、VirtualCast が画像をどう持つか（メモリ）
