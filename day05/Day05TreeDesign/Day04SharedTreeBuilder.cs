using System;
using System.Collections.Generic;
using System.IO;
using Effekseer;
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
/// 6回目（version 1.1）：見た目を上げた（仕様書「6回目：見た目を上げる」）。
///   木・盛り土・実・じょうろの形は、Blender のプログラム（Day04SharedTree/Blender/export_models.py）が作った
///   Models/*.json を読んで Mesh にする。テクスチャ（Textures/*.png）も同じプログラムが作る。
///   育つときのキラキラは、Effekseer の公式サンプル「HATO-Springhascome」の青い蝶（Assets/Effects/ButterflyBlue）。
///   名札・看板・水の粒は、これまでどおり Unity の基本の形。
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
    private static readonly Color CanColor = new Color(0.98f, 0.76f, 0.82f);    // じょうろ（パステルピンク）
    private static readonly Color WaterColor = new Color(0.62f, 0.86f, 0.98f);  // 水の粒（水色）

    // 6回目：Blender で作った形とテクスチャ
    private const string ModelFolder = Folder + "/Models";
    private const string TextureFolder = Folder + "/Textures";
    private const string MeshFolder = Folder + "/Meshes";
    // 育つときのキラキラ（青い蝶）。大きさは main.lua で段階ごとに変える
    private const string GrowEffectFolder = "Assets/Effects/ButterflyBlue";

    // 育つ音（2回目）。AIがプログラムで作る WAV
    private const string AudioFolder = Folder + "/Audio";
    private const string GrowSoundPath = AudioFolder + "/GrowChime.wav";

    private static Material leafMat, trunkMat, soilMat, canMat, waterMat;
    private static Material canHoleMat, canRoseMat, stickerMat, stickerLeafMat, fruitStemMat, fruitLeafMat;
    private static Dictionary<string, Vector3> markers;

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
            version = "1.2",
            description = "ルームごとに育つ、あなたの木です。出したあと、じょうろで水をあげると、あなたの木になります。芽から大きな木まで5段階で育ち、宝石のような実がなります。同じルームに出し直すと、続きから育ちます。同じルームのほかの木にも、水が少しおすそわけされます。ほかの人のルームで水をあげると、2倍の速さで育ちます。実は5色のほかに、めずらしい金・銀・虹の色もあります。木のそばの看板に、収穫のランキング（今週・ずっと）と、このルームの合計が出ます。木の上とランキングには、表示名が出ます。育つときと実がなっている間の蝶のキラキラは、Effekseer の公式サンプル「HATO-Springhascome」（作者：HATO さん、CC0）を使っています。",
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
        EnsureFolder(MeshFolder);
        meshCache.Clear();
        SetupTextures();
        markers = LoadMarkers();

        // 色はテクスチャに入っているので、マテリアルの色は白にする（テクスチャの色がそのまま出る）
        leafMat = GetOrCreateMaterial("LeafMaterial", Color.white, 0.45f);
        SetTextures(leafMat, "LeafGradient", null);
        trunkMat = GetOrCreateMaterial("TrunkMaterial", Color.white, 0.15f);
        SetTextures(trunkMat, "BarkColor", "BarkNormal");
        soilMat = GetOrCreateMaterial("SoilMaterial", Color.white, 0.05f);
        SetTextures(soilMat, "SoilColor", "SoilNormal");
        canMat = GetOrCreateMaterial("CanMaterial", CanColor, 0.8f);       // つやのある、ほうろう風
        canRoseMat = GetOrCreateMaterial("CanRoseMaterial", new Color(0.80f, 0.52f, 0.60f), 0.7f);
        canRoseMat.SetFloat("_Metallic", 0.3f);
        canHoleMat = GetOrCreateMaterial("CanHoleMaterial", new Color(0.10f, 0.06f, 0.08f), 0.1f);
        stickerMat = GetOrCreateMaterial("StickerMaterial", new Color(1.00f, 0.98f, 0.93f), 0.5f);
        stickerLeafMat = GetOrCreateMaterial("StickerLeafMaterial", new Color(0.40f, 0.75f, 0.62f), 0.5f);
        fruitStemMat = GetOrCreateMaterial("FruitStemMaterial", new Color(0.45f, 0.55f, 0.30f), 0.4f);
        fruitLeafMat = GetOrCreateMaterial("FruitLeafMaterial", new Color(0.45f, 0.82f, 0.55f), 0.6f);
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

            // 実（しずく形の宝石、高さ約14cm）と、へたを囲む箱
            var col = fruit.AddComponent<BoxCollider>();
            col.size = new Vector3(0.09f, 0.17f, 0.09f);
            col.center = new Vector3(0f, 0.01f, 0f);

            // 実ごとに別のマテリアル（熟した色が1個ずつちがうので）。
            // テクスチャは「カット面」：左半分は白っぽいマス（色は Lua の SetColor でかける）、
            // 右半分は虹のマス（虹の実だけ、Lua の SetTextureOffset で 0.5 右にずらす）。
            // 実の形の UV は、左半分のマスのまん中だけを指している
            var mat = GetOrCreateMaterial("FruitMaterial" + i, FruitGreen, 0.9f);
            mat.SetFloat("_Metallic", 0.3f);
            mat.mainTexture = LoadTexture("FruitFacets");
            mat.mainTextureScale = Vector2.one;
            mat.mainTextureOffset = Vector2.zero;
            // Day04 3回目：金・銀の実をほんのり光らせるため、Emission を使えるようにしておく。
            // 最初は黒（光らない）。Lua の vci.assets.material.SetEmissionColor で色を入れる
            mat.EnableKeyword("_EMISSION");
            mat.SetColor("_EmissionColor", Color.black);
            mat.globalIlluminationFlags = MaterialGlobalIlluminationFlags.None;
            EditorUtility.SetDirty(mat);

            // しずく形の宝石＋へた＋小さな葉っぱ（6回目）。Gem の大きさ 1 が、ふつうの大きさ。
            // 大きさ 0 で書き出すと中の位置が消えるので、ふつうの大きさで書き出し、読み込まれたときに Lua で隠す
            var gem = new GameObject("Gem" + i);
            gem.transform.SetParent(fruit.transform, false);
            gem.transform.localScale = Vector3.one;
            AddMeshPart(gem.transform, "FruitGem", "Body", mat);
            AddMeshPart(gem.transform, "FruitStem", "Stem", fruitStemMat);
            AddMeshPart(gem.transform, "FruitLeaf", "Leaf", fruitLeafMat);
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

        // 根元の盛り土（どの段階でも出ている）。半径約70cm（6回目。看板には届かない）。
        // 当たり判定は上の箱のまま（見た目だけ広げる）
        AddMeshPart(tree.transform, "Mound", "Mound", soilMat);

        // 段階1〜5：Blender で作った幹・枝（木の皮）と葉のかたまり
        for (var s = 1; s <= 5; s++)
        {
            var stage = NewStage(tree.transform, s);
            AddMeshPart(stage, $"Stage{s}Bark", "Bark", trunkMat);
            AddMeshPart(stage, $"Stage{s}Leaves", "Leaves", leafMat);
        }

        BuildGrowSound(tree.transform);
        BuildGrowEffect(tree.transform);
    }

    // ───────────────────────── 育つときのキラキラ（6回目：青い蝶）─────────────────────────

    // Effekseer の公式サンプル「HATO-Springhascome」の青い蝶（aoi-chou）。編集ソフトでは直さず、そのまま使う。
    // 大きさは、この部品の大きさに合わせる（EmitterScale = Local）。段階ごとの大きさと場所は main.lua で変える。
    // 出すのは main.lua（それぞれの人の画面で Play）。読み込まれたときには出さない
    private static void BuildGrowEffect(Transform tree)
    {
        EffekseerEffectAsset effect = null;
        foreach (var guid in AssetDatabase.FindAssets("t:EffekseerEffectAsset", new[] { GrowEffectFolder }))
        {
            effect = AssetDatabase.LoadAssetAtPath<EffekseerEffectAsset>(AssetDatabase.GUIDToAssetPath(guid));
            if (effect != null) break;
        }
        if (effect == null) throw new Exception("キラキラのエフェクトが読み込めません: " + GrowEffectFolder);

        var go = new GameObject("GrowEffect");
        go.transform.SetParent(tree, false);
        go.transform.localPosition = new Vector3(0f, 1.5f, 0f);
        go.transform.localScale = Vector3.one * 0.3f; // Day04EffectCheck で、0.5倍でも大きいかもしれない、とわかった
        var emitter = go.AddComponent<EffekseerEmitter>();
        emitter.effectAsset = effect;
        emitter.playOnStart = false;
        emitter.isLooping = false;
        emitter.EmitterScale = EffekseerEmitterScale.Local;
    }

    // ───────────────────────── 6回目：Blender で作った形を読む ─────────────────────────

    [Serializable]
    private class MeshJson
    {
        public string name;
        public float[] vertices;
        public float[] normals;
        public float[] uvs;
        public int[] triangles;
    }

    [Serializable]
    private class MarkersJson
    {
        public string[] names;
        public float[] positions;
    }

    // Models/{name}.json を読んで、Meshes/{name}.asset にする（組み立てるたびに1回だけ作りなおす）。
    // 同じ形を何回も使う部品（実5個）は、作った形を使い回す。作りなおすと前の部品の形が消えるため
    private static readonly Dictionary<string, Mesh> meshCache = new Dictionary<string, Mesh>();

    private static Mesh LoadMesh(string name)
    {
        if (meshCache.TryGetValue(name, out var cached) && cached != null) return cached;
        var mesh = CreateMesh(name);
        meshCache[name] = mesh;
        return mesh;
    }

    private static Mesh CreateMesh(string name)
    {
        var jsonPath = $"{ModelFolder}/{name}.json";
        var full = Path.Combine(Directory.GetParent(Application.dataPath).FullName, jsonPath);
        if (!File.Exists(full)) throw new Exception("形のファイルがありません（先に Blender の export_models.py を実行）: " + jsonPath);
        var data = JsonUtility.FromJson<MeshJson>(File.ReadAllText(full));

        var n = data.vertices.Length / 3;
        var verts = new Vector3[n];
        var nrms = new Vector3[n];
        var uvs = new Vector2[n];
        for (var k = 0; k < n; k++)
        {
            verts[k] = new Vector3(data.vertices[k * 3], data.vertices[k * 3 + 1], data.vertices[k * 3 + 2]);
            nrms[k] = new Vector3(data.normals[k * 3], data.normals[k * 3 + 1], data.normals[k * 3 + 2]);
            uvs[k] = new Vector2(data.uvs[k * 2], data.uvs[k * 2 + 1]);
        }
        var mesh = new Mesh { name = name };
        if (n > 65000) mesh.indexFormat = UnityEngine.Rendering.IndexFormat.UInt32;
        mesh.vertices = verts;
        mesh.normals = nrms;
        mesh.uv = uvs;
        mesh.triangles = data.triangles;
        mesh.RecalculateBounds();
        mesh.RecalculateTangents(); // 凹凸（ノーマルマップ）に使う

        var assetPath = $"{MeshFolder}/{name}.asset";
        AssetDatabase.DeleteAsset(assetPath);
        AssetDatabase.CreateAsset(mesh, assetPath);
        return mesh;
    }

    private static GameObject AddMeshPart(Transform parent, string meshName, string objectName, Material material)
    {
        var go = new GameObject(objectName);
        go.transform.SetParent(parent, false);
        go.AddComponent<MeshFilter>().sharedMesh = LoadMesh(meshName);
        go.AddComponent<MeshRenderer>().sharedMaterial = material;
        return go;
    }

    private static Dictionary<string, Vector3> LoadMarkers()
    {
        var full = Path.Combine(Directory.GetParent(Application.dataPath).FullName, $"{ModelFolder}/Markers.json");
        var data = JsonUtility.FromJson<MarkersJson>(File.ReadAllText(full));
        var result = new Dictionary<string, Vector3>();
        for (var k = 0; k < data.names.Length; k++)
            result[data.names[k]] = new Vector3(data.positions[k * 3], data.positions[k * 3 + 1], data.positions[k * 3 + 2]);
        return result;
    }

    // テクスチャの読み込み設定：くり返して貼る。凹凸の画像はノーマルマップにする
    private static void SetupTextures()
    {
        foreach (var name in new[] { "BarkColor", "BarkNormal", "SoilColor", "SoilNormal", "LeafGradient", "FruitFacets" })
        {
            var path = $"{TextureFolder}/{name}.png";
            AssetDatabase.ImportAsset(path, ImportAssetOptions.ForceUpdate);
            var importer = AssetImporter.GetAtPath(path) as TextureImporter;
            if (importer == null) throw new Exception("テクスチャがありません（先に Blender の export_models.py を実行）: " + path);
            importer.textureType = name.EndsWith("Normal") ? TextureImporterType.NormalMap : TextureImporterType.Default;
            importer.wrapMode = name == "LeafGradient" ? TextureWrapMode.Clamp : TextureWrapMode.Repeat;
            importer.maxTextureSize = 256;
            importer.SaveAndReimport();
        }
    }

    private static Texture2D LoadTexture(string name)
    {
        var tex = AssetDatabase.LoadAssetAtPath<Texture2D>($"{TextureFolder}/{name}.png");
        if (tex == null) throw new Exception("テクスチャが読み込めません: " + name);
        return tex;
    }

    private static void SetTextures(Material mat, string color, string normal)
    {
        mat.mainTexture = LoadTexture(color);
        if (normal != null)
        {
            mat.SetTexture("_BumpMap", LoadTexture(normal));
            mat.SetFloat("_BumpScale", 1f);
            mat.EnableKeyword("_NORMALMAP");
        }
        EditorUtility.SetDirty(mat);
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

    // ───────────────────────── じょうろ ─────────────────────────

    private static void BuildWateringCan(Transform root)
    {
        // じょうろ：つかめる SubItem。手を離してもその場に浮かぶ
        var can = new GameObject("WateringCan");
        can.transform.SetParent(root, false);
        // 6回目 v1.2：じょうろの底は原点から約7cm下。床（土）に埋まらないよう 8cm 上に置く
        can.transform.localPosition = new Vector3(0.5f, 0.08f, 0.2f);
        can.transform.localRotation = Quaternion.Euler(0f, -90f, 0f); // 注ぎ口を木のほうに向ける

        var rb = can.AddComponent<Rigidbody>();
        rb.useGravity = false;
        rb.isKinematic = true;

        var subItem = can.AddComponent<VCISubItem>();
        subItem.Grabbable = true;
        subItem.Scalable = false;   // safety-rules.md「VCIを作るときに使えること」4番
        subItem.Attractable = true; // 手が届かない場所にあっても、引き寄せられる
        subItem.InitializeKey();

        // つかむための当たり判定（胴と持ち手を囲む箱。6回目の形に合わせた）
        var col = can.AddComponent<BoxCollider>();
        col.size = new Vector3(0.13f, 0.20f, 0.17f);
        col.center = new Vector3(0f, 0.03f, 0f);

        // 6回目：胴・口・注ぎ口・持ち手は1つの形（ピンク）。はす口・穴・シールは別の色
        AddMeshPart(can.transform, "CanBody", "Body", canMat);
        AddMeshPart(can.transform, "CanRose", "Rose", canRoseMat);
        AddMeshPart(can.transform, "CanHole", "Holes", canHoleMat);
        AddMeshPart(can.transform, "Sticker", "Sticker", stickerMat);
        AddMeshPart(can.transform, "StickerLeaf", "StickerLeaf", stickerLeafMat);

        // 水が出る位置の目印（見えない空のオブジェクト）。はす口の先（Blender のプログラムが書いた位置）
        var tip = new GameObject("SpoutTip");
        tip.transform.SetParent(can.transform, false);
        tip.transform.localPosition = markers["SpoutTip"];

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
