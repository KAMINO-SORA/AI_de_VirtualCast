using System;
using System.Collections.Generic;
using System.IO;
using UnityEditor;
using UnityEditor.SceneManagement;
using TMPro;
using UnityEngine;
using VCI;

/// <summary>
/// Day04SharedTree（みんなでそだつ木）の VCI を組み立てて、.vci ファイルに書き出す。
/// 仕様：docs/specs/shared-tree.md（木・じょうろ・実・音・キラキラは docs/specs/growing-tree.md と同じ）
/// Day03GrowingTree の組み立てプログラムをもとにして、名前の札（「〇〇さんの木」）を足した。
///
/// コマンドから実行する：
///   Unity.exe -batchmode -quit -projectPath (このプロジェクト) -executeMethod Day04SharedTreeBuilder.BuildAndExport
/// Unity の画面からは、上のメニュー「Day04」→「みんなでそだつ木を組み立てる」でも実行できる。
///
/// 形はすべて Unity に最初から入っている Cylinder（円柱）と Sphere（球）だけで作る。
/// </summary>
public static class Day04SharedTreeBuilder
{
    private const string Folder = "Assets/Day04SharedTree";
    private const string ScenePath = Folder + "/Day04SharedTree.unity";
    private const string LuaPath = Folder + "/main.lua";
    private const string MaterialFolder = Folder + "/Materials";
    private const string OutputFileName = "Day04SharedTree.vci";

    // 水の粒の数（main.lua の DROP_COUNT と同じにする）
    private const int DropCount = 10;

    // 色（パステル寄り。design-2026.md「2. 色」）
    private static readonly Color LeafColor = new Color(0.72f, 0.92f, 0.72f);   // ミント（うすい黄緑寄り）
    private static readonly Color TrunkColor = new Color(0.68f, 0.52f, 0.40f);  // やわらかい茶色
    private static readonly Color SoilColor = new Color(0.60f, 0.48f, 0.40f);   // 盛り土
    private static readonly Color CanColor = new Color(0.98f, 0.76f, 0.82f);    // じょうろ（パステルピンク）
    private static readonly Color WaterColor = new Color(0.62f, 0.86f, 0.98f);  // 水の粒（水色）

    // キラキラ（2回目）。main.lua の SPARKLE_COUNT と同じにする
    private const int SparkleCount = 20;
    private static readonly Color[] SparkleColors =
    {
        new Color(1.00f, 0.72f, 0.82f), // ピンク
        new Color(0.66f, 0.88f, 1.00f), // 水色
        new Color(1.00f, 0.94f, 0.62f), // レモン
        new Color(0.80f, 0.72f, 1.00f), // ラベンダー
        new Color(0.70f, 1.00f, 0.84f), // ミント
    };

    // 育つ音（2回目）。AIがプログラムで作る WAV
    private const string AudioFolder = Folder + "/Audio";
    private const string GrowSoundPath = AudioFolder + "/GrowChime.wav";

    private static Material leafMat, trunkMat, soilMat, canMat, waterMat;

    [MenuItem("Day04/みんなでそだつ木を組み立てる")]
    public static void BuildAndExport()
    {
        try
        {
            AssetDatabase.Refresh();

            var scene = EditorSceneManager.NewScene(NewSceneSetup.DefaultGameObjects, NewSceneMode.Single);
            var root = BuildVci();
            EditorSceneManager.SaveScene(scene, ScenePath);

            EditorVciValidator.ValidateVciRequirements(root);
            var bytes = VciEditorExporter.Export(root);

            var projectDir = Directory.GetParent(Application.dataPath).FullName;
            var outputDir = Path.Combine(projectDir, "Output");
            Directory.CreateDirectory(outputDir);
            var outputPath = Path.Combine(outputDir, OutputFileName);
            File.WriteAllBytes(outputPath, bytes);

            Debug.Log($"[Day04SharedTree] EXPORT OK: {outputPath} ({bytes.Length} bytes)");
        }
        catch (Exception e)
        {
            Debug.LogError("[Day04SharedTree] EXPORT FAILED: " + e);
            if (Application.isBatchMode) EditorApplication.Exit(1);
            throw;
        }
    }

    private static GameObject BuildVci()
    {
        // ルート：VCIObject（タイトル・作者・ライセンス・スクリプト）
        var root = new GameObject("Day04SharedTree");
        var vciObject = root.AddComponent<VCIObject>();

        var luaAsset = AssetDatabase.LoadAssetAtPath<TextAsset>(LuaPath);
        if (luaAsset == null) throw new Exception("main.lua が読み込めません: " + LuaPath);

        vciObject.Meta = new VCIMeta
        {
            title = "みんなでそだつ木",
            author = "かみのそら",
            version = "1.0",
            description = "ルームごとに育つ、あなたの木です。出したあと、じょうろで水をあげると、あなたの木になります。芽から大きな木まで5段階で育ち、宝石のような実がなります。同じルームに出し直すと、続きから育ちます。同じルームのほかの木にも、水が少しおすそわけされます。ほかの人のルームで水をあげると、2倍の速さで育ちます。実は5色のほかに、めずらしい金・銀・虹の色もあります。木のそばの看板に、収穫のランキング（今週・ずっと）と、このルームの合計が出ます。木の上とランキングには、表示名が出ます。",
            modelDataLicenseType = VciMetaLicenseType.CC0,
            scriptLicenseType = VciMetaLicenseType.CC0,
            // safety-rules.md「1-3」：ストアガイドラインでは公開時にオフがおすすめ
            scriptEnableDebugging = false,
        };
        vciObject.Scripts = new List<VciScript>
        {
            new VciScript { name = "main", textAsset = luaAsset },
        };

        EnsureFolder(MaterialFolder);
        leafMat = GetOrCreateMaterial("LeafMaterial", LeafColor, 0.45f);
        trunkMat = GetOrCreateMaterial("TrunkMaterial", TrunkColor, 0.1f);
        soilMat = GetOrCreateMaterial("SoilMaterial", SoilColor, 0.05f);
        canMat = GetOrCreateMaterial("CanMaterial", CanColor, 0.6f);
        waterMat = GetOrCreateMaterial("WaterMaterial", WaterColor, 0.85f);

        BuildTree(root.transform);
        BuildWateringCan(root.transform);
        BuildFruits(root.transform);
        BuildNameLabels(root.transform);
        BuildSign(root.transform);

        return root;
    }

    // ───────────────────────── 看板（Day04 4回目）─────────────────────────

    // 木の根元から約1.5m横の地面に立つ、幅約60cmの立て札（仕様書 3-2）。つかめない（コライダーなし）。
    // 板と柱は1つのまとまり「Sign」にして、Lua で木の横に動かす。
    // 文字は公式マニュアルどおり VCI のルートのすぐ下に置き（表向き・裏向きの2枚）、Lua で板の前後に動かす。
    private static void BuildSign(Transform root)
    {
        var font = AssetDatabase.LoadAssetAtPath<TMP_FontAsset>(
            "Assets/VirtualCastToolKit/Fonts/NotoSansCJK-Bold_SDF.asset");
        if (font == null) throw new Exception("フォント NotoSansCJK-Bold_SDF が読み込めません");

        var boardMat = GetOrCreateMaterial("SignBoardMaterial", new Color(1.00f, 0.96f, 0.86f), 0.2f); // 名前の札と同じクリーム色
        var postMat = GetOrCreateMaterial("SignPostMaterial", new Color(0.55f, 0.40f, 0.28f), 0.1f);   // 木の柱

        var sign = new GameObject("Sign");
        sign.transform.SetParent(root, false);
        sign.transform.localPosition = new Vector3(1.5f, 1.0f, 0f); // 板のまん中（地面から1m）。Lua で動かす
        AddPart(sign.transform, PrimitiveType.Cube, "SignPlate", Vector3.zero, new Vector3(0.6f, 0.85f, 0.02f), boardMat);
        // 柱：板の下から地面まで（円柱は高さ2なので、半分の大きさにする）
        AddPart(sign.transform, PrimitiveType.Cylinder, "SignPost", new Vector3(0f, -0.7125f, 0f),
            new Vector3(0.05f, 0.2875f, 0.05f), postMat);

        AddSignText(root, "SignTextFront", 0f, font);
        AddSignText(root, "SignTextBack", 180f, font);
    }

    private static void AddSignText(Transform root, string name, float yaw, TMP_FontAsset font)
    {
        var go = new GameObject(name);
        go.transform.SetParent(root, false);
        go.transform.localPosition = new Vector3(1.5f, 1.0f, 0f);
        go.transform.localRotation = Quaternion.Euler(0f, yaw, 0f);
        var rt = go.AddComponent<RectTransform>();
        var tmp = go.AddComponent<TextMeshPro>();
        tmp.font = font;
        tmp.text = "よみこみ中…";        // Lua で書きかえる
        tmp.fontSize = 0.42f;           // 文字の高さ 約4cm（12行ほど入る）
        tmp.color = new Color(0.36f, 0.25f, 0.18f); // こげ茶
        tmp.textWrappingMode = TextWrappingModes.NoWrap;
        tmp.overflowMode = TextOverflowModes.Overflow;
        tmp.alignment = TextAlignmentOptions.TopLeft;
        tmp.richText = false;           // 名前の中の「<」などを、文字の飾りとして読まないように
        rt.sizeDelta = new Vector2(0.54f, 0.79f); // 板より少し小さく（ふちを空ける）
    }

    // ───────────────────────── 名前の札（Day04 で追加）─────────────────────────

    // 「〇〇さんの木」と出す文字。公式マニュアルどおり、VCI のルートのすぐ下に TextMeshPro を置く
    // （https://developer.virtualcast.jp/vci-docs/manual/text/index.html）。
    // 文字は片面からしか読めないので、表向きと裏向きの2枚にする。位置は Lua で木の上に動かす。
    // 木は回転しないので、向きはここで決めたまま（裏向きは 180 度まわしておく）。
    // TextMeshPro を使うには、Unity についてくる「TMP Essential Resources」（設定ファイルなど）が必要。
    // 入っていなければ入れる（Unity に最初から入っているもの。外部の素材ではない）。
    // 入れたあとは Unity が読み込み直すので、もう一度このメニュー（コマンド）を実行する。
    [MenuItem("Day04/文字の部品の基本ファイルを入れる")]
    public static void ImportTmpEssentials()
    {
        if (AssetDatabase.IsValidFolder("Assets/TextMesh Pro"))
        {
            Debug.Log("[Day04SharedTree] TMP Essential Resources はもう入っています");
            return;
        }
        var cache = Path.Combine(Directory.GetParent(Application.dataPath).FullName, "Library", "PackageCache");
        foreach (var dir in Directory.GetDirectories(cache, "com.unity.ugui@*"))
        {
            var package = Path.Combine(dir, "Package Resources", "TMP Essential Resources.unitypackage");
            if (File.Exists(package))
            {
                AssetDatabase.ImportPackage(package, false);
                AssetDatabase.Refresh();
                Debug.Log("[Day04SharedTree] TMP Essential Resources を入れました: " + package);
                return;
            }
        }
        throw new Exception("TMP Essential Resources が見つかりません");
    }

    private static void BuildNameLabels(Transform root)
    {
        if (!AssetDatabase.IsValidFolder("Assets/TextMesh Pro"))
            throw new Exception("先にメニュー「Day04」→「文字の部品の基本ファイルを入れる」を実行してください");

        // VirtualCastToolKit についてくるフォント（VCI で使えるのはこのフォントだけ）
        var font = AssetDatabase.LoadAssetAtPath<TMP_FontAsset>(
            "Assets/VirtualCastToolKit/Fonts/NotoSansCJK-Bold_SDF.asset");
        if (font == null) throw new Exception("フォント NotoSansCJK-Bold_SDF が読み込めません");

        // 表と裏の文字が重なって見えないように、間にクリーム色の板をはさむ（version 0.2）。
        // 板の幅は、名前の長さに合わせて Lua で変える（このまとまりの大きさを変える）
        var boardMat = GetOrCreateMaterial("NameBoardMaterial", new Color(1.00f, 0.96f, 0.86f), 0.2f);
        var board = new GameObject("NameBoard");
        board.transform.SetParent(root, false);
        board.transform.localPosition = new Vector3(0f, 0.4f, 0f);
        board.transform.localScale = new Vector3(1.0f, 0.2f, 0.01f);
        AddPart(board.transform, PrimitiveType.Cube, "NameBoardPlate", Vector3.zero, Vector3.one, boardMat);

        AddNameLabel(root, "NameLabelFront", 0f, font);
        AddNameLabel(root, "NameLabelBack", 180f, font);
    }

    private static void AddNameLabel(Transform root, string name, float yaw, TMP_FontAsset font)
    {
        var go = new GameObject(name);
        go.transform.SetParent(root, false);
        go.transform.localPosition = new Vector3(0f, 0.4f, 0f);
        go.transform.localRotation = Quaternion.Euler(0f, yaw, 0f);
        var rt = go.AddComponent<RectTransform>();
        var tmp = go.AddComponent<TextMeshPro>();
        tmp.font = font;
        tmp.text = "よみこみ中…";        // Lua で書きかえる
        tmp.fontSize = 1.2f;            // 文字の高さ 約12cm
        tmp.color = new Color(0.36f, 0.25f, 0.18f); // こげ茶（クリーム色の板の上で読みやすく）
        tmp.textWrappingMode = TextWrappingModes.NoWrap;
        tmp.overflowMode = TextOverflowModes.Overflow;
        tmp.alignment = TextAlignmentOptions.Center;
        rt.sizeDelta = new Vector2(2f, 0.3f);
    }

    // ───────────────────────── 実（3回目）─────────────────────────

    // 実の数（main.lua の FRUIT_COUNT と同じにする）
    private const int FruitCount = 5;
    // 緑の実の色（main.lua の FRUIT_GREEN と同じにする）
    private static readonly Color FruitGreen = new Color(0.42f, 0.80f, 0.48f);

    private static void BuildFruits(Transform root)
    {
        for (var i = 1; i <= FruitCount; i++)
        {
            // 実は1個ずつ「持てる部品（SubItem）」。どこに置くかは Lua で決める（木の枝先の下）
            var fruit = new GameObject("Fruit" + i);
            fruit.transform.SetParent(root, false);
            fruit.transform.localPosition = new Vector3(0f, 1.5f, 0f);
            fruit.layer = LayerMask.NameToLayer("VCIPickUp"); // アバターとは当たらない

            var rb = fruit.AddComponent<Rigidbody>();
            rb.useGravity = false; // 手を離すと、その場に浮かぶ
            rb.isKinematic = true;

            var subItem = fruit.AddComponent<VCISubItem>();
            subItem.Grabbable = true;    // 緑の実は Lua の ForceUngrab ですぐ手から離れる
            subItem.Scalable = false;
            // 最初は引き寄せできない。熟したら Lua の SetAttractable で引き寄せできるようにする
            subItem.Attractable = false;
            subItem.InitializeKey();

            var col = fruit.AddComponent<BoxCollider>();
            col.size = new Vector3(0.08f, 0.10f, 0.08f);

            // 実ごとに別のマテリアル（熟した色が1個ずつちがうので）
            var mat = GetOrCreateMaterial("FruitMaterial" + i, FruitGreen, 0.9f);
            mat.SetFloat("_Metallic", 0.2f);
            // Day04 3回目：金・銀の実をほんのり光らせるため、Emission を使えるようにしておく。
            // 最初は黒（光らない）。Lua の vci.assets.material.SetEmissionColor で色を入れる
            mat.EnableKeyword("_EMISSION");
            mat.SetColor("_EmissionColor", Color.black);
            mat.globalIlluminationFlags = MaterialGlobalIlluminationFlags.None;
            EditorUtility.SetDirty(mat);

            // ダイヤ型の宝石：立方体を、角が上下に来るように傾けて、少し縦長にする（高さ約8.7cm）。
            // 大きさ 0 で書き出すと中の位置が消えるので、ふつうの大きさで書き出し、読み込まれたときに Lua で隠す
            var gem = new GameObject("Gem" + i);
            gem.transform.SetParent(fruit.transform, false);
            gem.transform.localScale = new Vector3(0.045f, 0.05f, 0.045f);
            var cube = AddPart(gem.transform, PrimitiveType.Cube, "Cube", Vector3.zero, Vector3.one, mat);
            cube.transform.localRotation = Quaternion.FromToRotation(new Vector3(1f, 1f, 1f).normalized, Vector3.up);
        }
        AssetDatabase.SaveAssets();
    }

    // ───────────────────────── 木 ─────────────────────────

    private static void BuildTree(Transform root)
    {
        // 木は SubItem にする。つかめないが、重力で床に落ちて立つ（仕様書 3-2b）。
        // 横に動かない・倒れないように、位置の X・Z と回転を固定する。
        var tree = new GameObject("Tree");
        tree.transform.SetParent(root, false);
        tree.transform.localPosition = Vector3.zero;

        var rb = tree.AddComponent<Rigidbody>();
        rb.useGravity = true;
        rb.isKinematic = false;
        rb.mass = 5f;
        rb.constraints = RigidbodyConstraints.FreezePositionX | RigidbodyConstraints.FreezePositionZ
                         | RigidbodyConstraints.FreezeRotation;

        var subItem = tree.AddComponent<VCISubItem>();
        subItem.Grabbable = false;   // 木はつかめない
        subItem.Scalable = false;
        subItem.Attractable = false; // 引き寄せもできない
        subItem.InitializeKey();

        // 床に立つための当たり判定は、根元の盛り土だけ。
        // VCIPickUp レイヤー：アバターとは当たらない（人を押したり、通せんぼしたりしない）
        tree.layer = LayerMask.NameToLayer("VCIPickUp");
        var col = tree.AddComponent<BoxCollider>();
        col.size = new Vector3(0.36f, 0.06f, 0.36f);
        col.center = new Vector3(0f, 0.03f, 0f);

        // 根元の盛り土（どの段階でも出ている）
        AddPart(tree.transform, PrimitiveType.Sphere, "Mound",
            new Vector3(0f, 0f, 0f), new Vector3(0.40f, 0.08f, 0.40f), soilMat);

        BuildStage1(NewStage(tree.transform, 1));
        BuildStage2(NewStage(tree.transform, 2));
        BuildStage3(NewStage(tree.transform, 3));
        BuildStage4(NewStage(tree.transform, 4));
        BuildStage5(NewStage(tree.transform, 5));

        BuildGrowSound(tree.transform);
        BuildSparkles(tree.transform);
    }

    // ───────────────────────── 育つ音（2回目）─────────────────────────

    private static void BuildGrowSound(Transform tree)
    {
        EnsureFolder(AudioFolder);
        WriteChimeWav(GrowSoundPath);
        AssetDatabase.ImportAsset(GrowSoundPath, ImportAssetOptions.ForceUpdate);
        var clip = AssetDatabase.LoadAssetAtPath<AudioClip>(GrowSoundPath);
        if (clip == null) throw new Exception("音のファイルが読み込めません: " + GrowSoundPath);

        var go = new GameObject("GrowSound");
        go.transform.SetParent(tree, false);
        go.transform.localPosition = new Vector3(0f, 0.5f, 0f);
        var source = go.AddComponent<AudioSource>();
        source.clip = clip;
        source.playOnAwake = false; // 読み込んだときには鳴らさない
        source.loop = false;        // 鳴り続けない
        source.spatialBlend = 1f;   // 近くで聞こえ、遠くでは小さくなる
        source.minDistance = 1.5f;
        source.maxDistance = 15f;
    }

    // やさしい「ポロン」というチャイムの音を、音の波を計算して作る。
    // 2つの音（ド→ソ）を少しずらして鳴らし、どちらもすぐに小さくなって消える。
    // VCI で使える WAV：44100Hz・16bit・モノラル（vci-knowledge.md「3-3. 音をつける」）
    private static void WriteChimeWav(string assetPath)
    {
        const int sampleRate = 44100;
        const float seconds = 0.9f;
        var count = (int)(sampleRate * seconds);
        var samples = new short[count];

        var notes = new[]
        {
            (freq: 1046.5f, start: 0.00f), // ド（C6）
            (freq: 1568.0f, start: 0.09f), // ソ（G6）
        };

        for (var i = 0; i < count; i++)
        {
            var t = i / (float)sampleRate;
            var v = 0f;
            foreach (var n in notes)
            {
                var lt = t - n.start;
                if (lt < 0f) continue;
                var attack = Mathf.Clamp01(lt / 0.006f);       // 鳴り始めのプチッという音を防ぐ
                var decay = Mathf.Exp(-lt / 0.22f);             // すぐに小さくなる
                var tone = Mathf.Sin(2f * Mathf.PI * n.freq * lt)
                           + 0.25f * Mathf.Sin(2f * Mathf.PI * n.freq * 2f * lt); // 少しだけ鈴っぽい響き
                v += tone * attack * decay;
            }
            // 最後の 0.1 秒で静かに 0 にする
            var tail = Mathf.Clamp01((seconds - t) / 0.1f);
            v *= 0.28f * tail; // 音量は小さめ（safety-rules.md「VCIを作るときに使えること」3番）
            samples[i] = (short)(Mathf.Clamp(v, -1f, 1f) * short.MaxValue);
        }

        var projectDir = Directory.GetParent(Application.dataPath).FullName;
        var fullPath = Path.Combine(projectDir, assetPath);
        using (var w = new BinaryWriter(File.Create(fullPath)))
        {
            var dataBytes = count * 2;
            w.Write(System.Text.Encoding.ASCII.GetBytes("RIFF"));
            w.Write(36 + dataBytes);
            w.Write(System.Text.Encoding.ASCII.GetBytes("WAVE"));
            w.Write(System.Text.Encoding.ASCII.GetBytes("fmt "));
            w.Write(16);              // fmt チャンクの長さ
            w.Write((short)1);        // PCM
            w.Write((short)1);        // モノラル
            w.Write(sampleRate);
            w.Write(sampleRate * 2);  // 1秒あたりのバイト数
            w.Write((short)2);        // 1サンプルのバイト数
            w.Write((short)16);       // 16bit
            w.Write(System.Text.Encoding.ASCII.GetBytes("data"));
            w.Write(dataBytes);
            foreach (var s in samples) w.Write(s);
        }
    }

    // ───────────────────────── キラキラ（2回目）─────────────────────────

    private static void BuildSparkles(Transform tree)
    {
        var mats = new Material[SparkleColors.Length];
        for (var c = 0; c < SparkleColors.Length; c++)
        {
            mats[c] = GetOrCreateMaterial("SparkleMaterial" + (c + 1), SparkleColors[c], 0.8f);
            // ほんのり光らせる（Standard の Emission。点滅はさせない）
            mats[c].EnableKeyword("_EMISSION");
            mats[c].SetColor("_EmissionColor", SparkleColors[c] * 0.6f);
            mats[c].globalIlluminationFlags = MaterialGlobalIlluminationFlags.None;
            EditorUtility.SetDirty(mats[c]);
        }
        AssetDatabase.SaveAssets();

        // 大きさ 0 で書き出すと中の部品の位置が消えるので、小さな大きさで書き出し、読み込まれたときに Lua で隠す
        var group = new GameObject("Sparkles");
        group.transform.SetParent(tree, false);
        for (var i = 1; i <= SparkleCount; i++)
        {
            var mat = mats[(i - 1) % mats.Length];
            var star = new GameObject("Sparkle" + i);
            star.transform.SetParent(group.transform, false);
            star.transform.localPosition = new Vector3(0f, 0.5f, 0f);
            star.transform.localScale = Vector3.one * 0.05f;
            // 細長い球を3本、たて・よこ・おくに十字に組んで、どこから見ても星っぽくする
            AddPart(star.transform, PrimitiveType.Sphere, "X", Vector3.zero, new Vector3(1f, 0.16f, 0.16f), mat);
            AddPart(star.transform, PrimitiveType.Sphere, "Y", Vector3.zero, new Vector3(0.16f, 1f, 0.16f), mat);
            AddPart(star.transform, PrimitiveType.Sphere, "Z", Vector3.zero, new Vector3(0.16f, 0.16f, 1f), mat);
        }
    }

    // 段階ごとの姿のまとまり。どの段階をいつ見せるかは Lua で切りかえる。
    // 注意：ここで大きさを 0 にして書き出すと、中の部品の位置が書き出されず、全部が真ん中に
    // 集まってしまう（1回目の VR 確認で「球にトゲトゲ」になった原因）。
    // だから書き出すときはすべて大きさ 1 のままにして、読み込まれたときに Lua で隠す。
    private static Transform NewStage(Transform tree, int stage)
    {
        var go = new GameObject("Stage" + stage);
        go.transform.SetParent(tree, false);
        go.transform.localScale = Vector3.one;
        return go.transform;
    }

    // 段階1：芽（約10cm）。細いくきに、ふたば
    private static void BuildStage1(Transform s)
    {
        Branch(s, "Stem", new Vector3(0f, 0f, 0f), new Vector3(0f, 0.075f, 0f), 0.008f);
        var left = AddPart(s, PrimitiveType.Sphere, "LeafL",
            new Vector3(-0.022f, 0.08f, 0f), new Vector3(0.045f, 0.012f, 0.026f), leafMat);
        left.transform.localRotation = Quaternion.Euler(0f, 0f, 25f);
        var right = AddPart(s, PrimitiveType.Sphere, "LeafR",
            new Vector3(0.022f, 0.08f, 0f), new Vector3(0.045f, 0.012f, 0.026f), leafMat);
        right.transform.localRotation = Quaternion.Euler(0f, 0f, -25f);
    }

    // 段階2：苗木（約40cm）。細い幹に、小さな葉っぱのかたまりが1つ
    private static void BuildStage2(Transform s)
    {
        Branch(s, "Trunk", Vector3.zero, new Vector3(0f, 0.27f, 0f), 0.025f);
        LeafCluster(s, "Leaves", new Vector3(0f, 0.30f, 0f), 0.17f);
    }

    // 段階3：若木（約1m）。幹が2本の枝に分かれる
    private static void BuildStage3(Transform s)
    {
        Branch(s, "Trunk", Vector3.zero, new Vector3(0f, 0.62f, 0f), 0.05f);
        var fork = new Vector3(0f, 0.42f, 0f);
        Branch(s, "BranchL", fork, new Vector3(-0.24f, 0.66f, 0.04f), 0.032f);
        Branch(s, "BranchR", fork, new Vector3(0.24f, 0.70f, -0.04f), 0.032f);
        LeafCluster(s, "LeavesL", new Vector3(-0.26f, 0.70f, 0.04f), 0.26f);
        LeafCluster(s, "LeavesR", new Vector3(0.26f, 0.74f, -0.04f), 0.26f);
        LeafCluster(s, "LeavesTop", new Vector3(0f, 0.82f, 0f), 0.30f);
    }

    // 段階4：木（約2m）。枝が3本に増える
    private static void BuildStage4(Transform s)
    {
        Branch(s, "Trunk", Vector3.zero, new Vector3(0f, 1.30f, 0f), 0.10f);
        var fork = new Vector3(0f, 0.80f, 0f);
        for (var i = 0; i < 3; i++)
        {
            var dir = Quaternion.Euler(0f, 120f * i + 20f, 0f) * Vector3.forward;
            var end = new Vector3(0f, 1.30f + 0.05f * i, 0f) + dir * 0.50f;
            Branch(s, "Branch" + i, fork, end, 0.06f);
            LeafCluster(s, "Leaves" + i, end + new Vector3(0f, 0.04f, 0f), 0.52f);
        }
        LeafCluster(s, "LeavesTop", new Vector3(0f, 1.66f, 0f), 0.58f);
    }

    // 段階5：大きな木（約3m）。枝が5本に広がり、枝先ごとに丸い葉っぱのかたまり
    private static void BuildStage5(Transform s)
    {
        Branch(s, "Trunk", Vector3.zero, new Vector3(0f, 2.10f, 0f), 0.16f);
        for (var i = 0; i < 5; i++)
        {
            var dir = Quaternion.Euler(0f, 72f * i + 10f, 0f) * Vector3.forward;
            var start = new Vector3(0f, 1.05f + 0.05f * i, 0f);
            var end = new Vector3(0f, 1.85f + 0.04f * i, 0f) + dir * (0.85f + 0.05f * (i % 2));
            Branch(s, "Branch" + i, start, end, 0.08f);
            LeafCluster(s, "Leaves" + i, end + new Vector3(0f, 0.05f, 0f), 0.78f);
        }
        LeafCluster(s, "LeavesTop", new Vector3(0f, 2.55f, 0f), 0.90f);
    }

    // 2点を結ぶ枝（円柱）
    private static void Branch(Transform parent, string name, Vector3 from, Vector3 to, float diameter)
    {
        var dir = to - from;
        var part = AddPart(parent, PrimitiveType.Cylinder, name,
            (from + to) / 2f, new Vector3(diameter, dir.magnitude / 2f, diameter), trunkMat);
        part.transform.localRotation = Quaternion.FromToRotation(Vector3.up, dir.normalized);
    }

    // 丸い葉っぱのかたまり：大きな球1つ＋小さな球2つで、ころんとした形にする
    private static void LeafCluster(Transform parent, string name, Vector3 center, float size)
    {
        var group = new GameObject(name);
        group.transform.SetParent(parent, false);
        group.transform.localPosition = center;
        AddPart(group.transform, PrimitiveType.Sphere, "Main", Vector3.zero, Vector3.one * size, leafMat);
        AddPart(group.transform, PrimitiveType.Sphere, "Sub1",
            new Vector3(size * 0.34f, -size * 0.14f, size * 0.18f), Vector3.one * size * 0.62f, leafMat);
        AddPart(group.transform, PrimitiveType.Sphere, "Sub2",
            new Vector3(-size * 0.30f, -size * 0.10f, -size * 0.22f), Vector3.one * size * 0.58f, leafMat);
    }

    // ───────────────────────── じょうろ ─────────────────────────

    private static void BuildWateringCan(Transform root)
    {
        // じょうろ：つかめる SubItem。手を離してもその場に浮かぶ
        var can = new GameObject("WateringCan");
        can.transform.SetParent(root, false);
        can.transform.localPosition = new Vector3(0.5f, 0f, 0.2f);
        can.transform.localRotation = Quaternion.Euler(0f, -90f, 0f); // 注ぎ口を木のほうに向ける

        var rb = can.AddComponent<Rigidbody>();
        rb.useGravity = false;
        rb.isKinematic = true;

        var subItem = can.AddComponent<VCISubItem>();
        subItem.Grabbable = true;
        subItem.Scalable = false;   // safety-rules.md「VCIを作るときに使えること」4番
        subItem.Attractable = true; // 手が届かない場所にあっても、引き寄せられる
        subItem.InitializeKey();

        // つかむための当たり判定（胴と持ち手を囲む箱）
        var col = can.AddComponent<BoxCollider>();
        col.size = new Vector3(0.13f, 0.17f, 0.14f);
        col.center = new Vector3(0f, 0.02f, -0.005f);

        // 胴：直径12cm・高さ13cm
        AddPart(can.transform, PrimitiveType.Cylinder, "Body",
            Vector3.zero, new Vector3(0.12f, 0.065f, 0.12f), canMat);
        // ふた（少し平たい球で、丸っこく）
        AddPart(can.transform, PrimitiveType.Sphere, "Lid",
            new Vector3(0f, 0.065f, 0f), new Vector3(0.12f, 0.03f, 0.12f), canMat);

        // 持ち手：2本の柱と、上の横棒
        Rod(can.transform, "HandlePostBack", new Vector3(0f, 0.06f, -0.045f), new Vector3(0f, 0.105f, -0.045f), 0.016f, canMat);
        Rod(can.transform, "HandlePostFront", new Vector3(0f, 0.06f, 0.025f), new Vector3(0f, 0.105f, 0.025f), 0.016f, canMat);
        Rod(can.transform, "HandleBar", new Vector3(0f, 0.105f, -0.052f), new Vector3(0f, 0.105f, 0.032f), 0.018f, canMat);

        // 注ぎ口：胴の下のほうから、前ななめ上へ
        var spoutFrom = new Vector3(0f, -0.03f, 0.05f);
        var spoutTo = new Vector3(0f, 0.07f, 0.17f);
        Rod(can.transform, "Spout", spoutFrom, spoutTo, 0.016f, canMat);
        // はす口（注ぎ口の先の丸いところ）
        var rose = AddPart(can.transform, PrimitiveType.Cylinder, "Rose",
            spoutTo, new Vector3(0.036f, 0.008f, 0.036f), canMat);
        rose.transform.localRotation = Quaternion.FromToRotation(Vector3.up, (spoutTo - spoutFrom).normalized);

        // 水が出る位置の目印（見えない空のオブジェクト）
        var tip = new GameObject("SpoutTip");
        tip.transform.SetParent(can.transform, false);
        tip.transform.localPosition = spoutTo + (spoutTo - spoutFrom).normalized * 0.012f;

        // 水の粒：じょうろの子どもに置いておき、Lua で位置を動かす。
        // 大きさ 0 で書き出すと位置が消えるおそれがあるので、ふつうの大きさで書き出し、読み込まれたときに Lua で隠す
        var drops = new GameObject("Drops");
        drops.transform.SetParent(can.transform, false);
        for (var i = 1; i <= DropCount; i++)
        {
            AddPart(drops.transform, PrimitiveType.Sphere, "Drop" + i,
                tip.transform.localPosition, Vector3.one * 0.015f, waterMat);
        }
    }

    private static void Rod(Transform parent, string name, Vector3 from, Vector3 to, float diameter, Material mat)
    {
        var dir = to - from;
        var part = AddPart(parent, PrimitiveType.Cylinder, name,
            (from + to) / 2f, new Vector3(diameter, dir.magnitude / 2f, diameter), mat);
        part.transform.localRotation = Quaternion.FromToRotation(Vector3.up, dir.normalized);
    }

    // ───────────────────────── 共通 ─────────────────────────

    private static GameObject AddPart(Transform parent, PrimitiveType type, string name,
        Vector3 position, Vector3 scale, Material material)
    {
        var part = GameObject.CreatePrimitive(type);
        part.name = name;
        part.transform.SetParent(parent, false);
        part.transform.localPosition = position;
        part.transform.localScale = scale;

        // 当たり判定は SubItem の箱にまとめるので、部品ごとの当たり判定は消す
        var partCollider = part.GetComponent<Collider>();
        if (partCollider != null) UnityEngine.Object.DestroyImmediate(partCollider);

        part.GetComponent<MeshRenderer>().sharedMaterial = material;
        return part;
    }

    private static Material GetOrCreateMaterial(string name, Color color, float smoothness)
    {
        var path = $"{MaterialFolder}/{name}.mat";
        var material = AssetDatabase.LoadAssetAtPath<Material>(path);
        if (material == null)
        {
            material = new Material(Shader.Find("Standard")) { name = name };
            AssetDatabase.CreateAsset(material, path);
        }
        material.color = color;
        material.SetFloat("_Glossiness", smoothness);
        EditorUtility.SetDirty(material);
        AssetDatabase.SaveAssets();
        return material;
    }

    private static void EnsureFolder(string path)
    {
        if (AssetDatabase.IsValidFolder(path)) return;
        var parent = Path.GetDirectoryName(path).Replace('\\', '/');
        AssetDatabase.CreateFolder(parent, Path.GetFileName(path));
    }
}
