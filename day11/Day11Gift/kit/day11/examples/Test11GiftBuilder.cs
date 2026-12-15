using System;
using System.Collections.Generic;
using System.IO;
using System.Text.RegularExpressions;
using Effekseer;
using TMPro;
using UniGLTF.UniUnlit;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using VCI;

/// <summary>
/// シーズン制の設置型ギフト「応援トロフィー」（Test11Gift）を組み立てて、3つの版の .vci に書き出す。
/// 仕様：docs/kit/day11/season-gift-spec.md　／　土台：Day10Gift の Day10GiftBuilder.cs
///
/// コマンドから実行する（順番に）：
///   Unity.exe -batchmode -quit -projectPath (このプロジェクト) -executeMethod Test11GiftBuilder.TakeShots
///   Unity.exe -batchmode -quit -projectPath (このプロジェクト) -executeMethod Test11GiftBuilder.BuildAll
/// Unity の画面からは、上のメニュー「Test11」からも実行できる。
/// 「Assets/TextMesh Pro」（TMP Essential Resources）は、Day10Gift からコピーして入れてある。
/// </summary>
public static class Test11GiftBuilder
{
    // ───────── 【書きかえる】ところ ─────────
    private const string StreamerId = "＜あなたのID＞";      // 配信者の ID（Webページの「ルーム内でのプレイヤーID」）
    private const string TestStreamerId = "＜あなたのID＞";  // テスト版の配信者（確かめる人）
    private const string Author = "かみのそら";
    private const string ItemName = "応援トロフィー 2026冬";
    private const string SeasonName = "2026冬";
    private const string SeasonStart = "2026-12-15";          // 日本時間 0:00 から
    private const string SeasonEnd = "2027-03-14";            // 日本時間 23:59 まで
    private const string Promo = "このトロフィーをルームに置いて USE すると、ここに名前がのります";
    private const string Version = "1.0";
    private static readonly VciMetaLicenseType License = VciMetaLicenseType.CC0;

    private const string Folder = "Assets/Test11Gift";
    private const string GeneratedFolder = Folder + "/Generated";
    private const string MaterialFolder = Folder + "/Materials";
    private const string TemplateLuaPath = Folder + "/main.lua";
    private const string ScenePath = Folder + "/Test11Gift.unity";
    private const string ThumbnailPath = Folder + "/Thumbnail.png";
    private const string FontPath = "Assets/VirtualCastToolKit/Fonts/NotoSansCJK-Bold_SDF.asset";

    // VCI の説明文は 500 文字まで（書き出しのチェックで止まる）。確かめ用の版は、前に一言たすので、450 文字くらいまでにする
    private const string Description =
        "配信者さんへの応援のしるしに置く設置型ギフトです（" + SeasonName + "：" + SeasonStart + "〜" + SeasonEnd + "）。" +
        "置いたトロフィーを持って USE すると、あなたのトロフィーになり、応援した人として記録されます（1人は何個置いても1人）。" +
        "人数が増えるとトロフィーが木→銅→銀→金に変わります。50人になると、配信者さんは手につけられる金の星が使えます。" +
        "配信者さんのルームでは看板になり、名前（新しい順に10人）・人数・盾が並びます。配信に映るので、名前を出してよいときだけ USE してください。" +
        "配信者さんは数えません。シーズンが終わると名乗れません。ルーム専用。" +
        "形・画像・音：かみのそら（CC0）。エフェクト：Effekseer のサンプル foot_smoke3（BrokenDesk、CC0）・Benediction（日陰者ピエール、CC0）。" +
        "ロゴの文字：Dela Gothic One、Orbitron（SIL OFL 1.1）。";

    private class Variant
    {
        public string Key;          // ファイル名のうしろ
        public string Title;
        public bool Lamps;          // ランプ
        public bool Switches;       // 札・人数スイッチ・日付スイッチ・姿スイッチ
        public bool CountStreamer;  // 配信者も数える（ソロ確認版）
        public bool Debugging;      // Script Enable Debugging
        public string StreamerId;
    }

    private static readonly Variant[] Variants =
    {
        new Variant { Key = "Test", Title = ItemName + "（テスト）", Lamps = true, Switches = true, CountStreamer = false, Debugging = true, StreamerId = TestStreamerId },
        new Variant { Key = "Solo", Title = ItemName + "（ソロ確認）", Lamps = false, Switches = true, CountStreamer = true, Debugging = true, StreamerId = StreamerId },
        // 公開版は最後に組み立てる（シーンに残るのは公開版）
        new Variant { Key = "", Title = ItemName, Lamps = false, Switches = false, CountStreamer = false, Debugging = false, StreamerId = StreamerId },
    };

    // 色
    private static readonly Color Gold = new Color(0.97f, 0.72f, 0.20f);
    private static readonly Color Navy = new Color(0.09f, 0.12f, 0.29f);
    private static readonly Color TextWhite = new Color(1.00f, 0.98f, 0.94f);
    private static readonly Color TextGold = new Color(1.00f, 0.80f, 0.30f);
    private static readonly Color TextBlue = new Color(0.60f, 0.78f, 1.00f);
    private static readonly Color TextEngrave = new Color(1.00f, 0.86f, 0.55f);
    private static readonly Color Bronze = new Color(0.80f, 0.50f, 0.30f);
    private static readonly Color Silver = new Color(0.86f, 0.88f, 0.92f);

    // 看板の大きさ（m）。表は -z
    private const float SignWidth = 0.84f;
    private const float SignHeight = 0.80f;
    private const float SignBottom = 0.46f;   // 板の下のはし（下に盾を並べる台がある）
    private const float TextGap = 0.012f;
    private const float BaseHeight = 0.045f;

    // 盾の置き場所（main.lua の SHIELD_X / SHIELD_Y / SHIELD_Z と同じ数にする）
    private static readonly float[] ShieldX = { -0.33f, 0f, 0.33f };
    private const float ShieldY = 0.045f;
    private const float ShieldZ = -0.15f;
    private static readonly int[] ShieldPeople = { 10, 25, 50 };

    // 金の星・スイッチの、Gift から見た場所（main.lua の STAR_HOME / SWITCH_HOME と同じ数）
    private static readonly Vector3 StarHome = new Vector3(0.66f, 0.12f, -0.10f); // 看板の右（台の横）
    private static readonly Vector3[] SwitchHome = { new Vector3(-0.94f, 0.03f, -0.12f), new Vector3(-0.84f, 0.03f, -0.12f), new Vector3(-0.74f, 0.03f, -0.12f) };
    private static readonly string[] SwitchNames = { "CountSwitch", "DateSwitch", "FormSwitch" };
    private static readonly string[] SwitchLabels = { "人数", "日付", "姿" };
    private static readonly Color[] SwitchColors = { new Color(0.30f, 0.65f, 1.0f), new Color(0.95f, 0.55f, 0.25f), new Color(0.55f, 0.85f, 0.45f) };

    // エフェクトの大きさ（main.lua の *_GLOW_SCALE と同じ）
    private const float SignGlowScale = 0.75f;
    private const float SignGlow2Scale = 0.55f;
    private const float TrophyGlowScale = 0.28f;
    private const float TrophyGlow2Scale = 0.18f;
    private const float CelebrateScale = 0.05f;   // 0.5 では大きすぎた（VR で確かめた）
    private const float StarSparkleScale = 0.18f;  // main.lua の SPARKLE_SCALE と同じ

    private static TMP_FontAsset font;
    private static Material woodMat, bronzeMat, silverMat, goldMat, wappenMat, signGoldMat, navyMat, starMat;
    private static Material[] shieldMats;
    private static float trophyHeight;
    private static float trophyYaw;
    private static EffekseerEffectAsset glowFx, celebrateFx;

    // ───────────────────────── メニュー ─────────────────────────

    [MenuItem("Test11/2. ギフトを組み立てて書き出す（3つの版）")]
    public static void BuildAll() => Run(() => { foreach (var v in Variants) BuildOne(v); });

    [MenuItem("Test11/3. 公開版だけ組み立てて書き出す")]
    public static void BuildRelease() => Run(() => BuildOne(Variants[2]));

    [MenuItem("Test11/4. テスト版だけ組み立てて書き出す")]
    public static void BuildTest() => Run(() => BuildOne(Variants[0]));

    private static void Run(Action action)
    {
        try
        {
            AssetDatabase.Refresh();
            EnsureFolder(GeneratedFolder);
            action();
        }
        catch (Exception e)
        {
            Debug.LogError("[Test11Gift] EXPORT FAILED: " + e);
            if (Application.isBatchMode) EditorApplication.Exit(1);
            throw;
        }
    }

    private static void BuildOne(Variant v)
    {
        var luaPath = WriteLua(v);
        var scene = EditorSceneManager.NewScene(NewSceneSetup.DefaultGameObjects, NewSceneMode.Single);
        var root = BuildVci(v, luaPath);
        EditorSceneManager.SaveScene(scene, ScenePath);

        EditorVciValidator.ValidateVciRequirements(root);
        var bytes = VciEditorExporter.Export(root);

        var outputDir = Path.Combine(ProjectDir(), "Output");
        Directory.CreateDirectory(outputDir);
        var fileName = v.Key == "" ? "Test11Gift.vci" : "Test11Gift_" + v.Key + ".vci";
        var outputPath = Path.Combine(outputDir, fileName);
        File.WriteAllBytes(outputPath, bytes);
        Debug.Log($"[Test11Gift] EXPORT OK: {outputPath} ({bytes.Length} bytes)");
    }

    // main.lua のはじめの「設定」の8行を、版ごとに書きかえて保存する
    private static string WriteLua(Variant v)
    {
        var text = File.ReadAllText(TemplateLuaPath);
        text = ReplaceOnce(text, @"^local STREAMER_ID = "".*""\r?$", $"local STREAMER_ID = \"{v.StreamerId}\"");
        text = ReplaceOnce(text, @"^local LAMPS = (true|false)\r?$", "local LAMPS = " + (v.Lamps ? "true" : "false"));
        text = ReplaceOnce(text, @"^local SWITCHES = (true|false)\r?$", "local SWITCHES = " + (v.Switches ? "true" : "false"));
        text = ReplaceOnce(text, @"^local COUNT_STREAMER = (true|false)\r?$", "local COUNT_STREAMER = " + (v.CountStreamer ? "true" : "false"));
        text = ReplaceOnce(text, @"^local SEASON_NAME = "".*""\r?$", $"local SEASON_NAME = \"{SeasonName}\"");
        text = ReplaceOnce(text, @"^local SEASON_START = "".*""\r?$", $"local SEASON_START = \"{SeasonStart}\"");
        text = ReplaceOnce(text, @"^local SEASON_END = "".*""\r?$", $"local SEASON_END = \"{SeasonEnd}\"");
        text = ReplaceOnce(text, @"^local PROMO = "".*""\r?$", $"local PROMO = \"{Promo}\"");
        var path = $"{GeneratedFolder}/main_{(v.Key == "" ? "Release" : v.Key)}.lua";
        File.WriteAllText(path, text);
        AssetDatabase.ImportAsset(path, ImportAssetOptions.ForceUpdate);
        return path;
    }

    private static string ReplaceOnce(string text, string pattern, string replacement)
    {
        var re = new Regex(pattern, RegexOptions.Multiline);
        if (re.Matches(text).Count != 1) throw new Exception("main.lua の設定の行が見つかりません: " + pattern);
        return re.Replace(text, m => replacement, 1);
    }

    // ───────────────────────── 組み立て ─────────────────────────

    private static GameObject BuildVci(Variant v, string luaPath)
    {
        if (!AssetDatabase.IsValidFolder("Assets/TextMesh Pro"))
            throw new Exception("Assets/TextMesh Pro がありません（Day10Gift からコピーしてください）");
        font = AssetDatabase.LoadAssetAtPath<TMP_FontAsset>(FontPath);
        if (font == null) throw new Exception("フォント NotoSansCJK-Bold_SDF が読み込めません");

        var root = new GameObject("Test11Gift");
        var vciObject = root.AddComponent<VCIObject>();
        var luaAsset = AssetDatabase.LoadAssetAtPath<TextAsset>(luaPath);
        if (luaAsset == null) throw new Exception("main.lua が読み込めません: " + luaPath);

        vciObject.Meta = new VCIMeta
        {
            title = v.Title,
            author = Author,
            version = Version,
            description = v.Switches
                ? "確かめ用（スイッチは表示だけ変えます）。" + (v.CountStreamer ? "配信者も数えます。" : "") + Description
                : Description,
            modelDataLicenseType = License,
            scriptLicenseType = License,
            scriptEnableDebugging = v.Debugging,
            thumbnail = AssetDatabase.LoadAssetAtPath<Texture2D>(ThumbnailPath),
        };
        vciObject.Scripts = new List<VciScript> { new VciScript { name = "main", textAsset = luaAsset } };

        EnsureFolder(MaterialFolder);
        SetupMaterials();
        glowFx = LoadEffect(Folder + "/Effects/foot_smoke3/foot_smoke3");
        celebrateFx = LoadEffect(Folder + "/Effects/Benediction/Benediction");

        // つかめる部品（Gift）。トロフィーと看板は、その中で Lua が切りかえる
        var gift = NewSubItem("Gift", root.transform, Vector3.zero, true);

        BuildTrophy(gift.transform);
        BuildSign(gift.transform);
        BuildHint(gift.transform, "HintTrophyGroup", "HintTrophy", trophyHeight + 0.09f);
        BuildHint(gift.transform, "HintSignGroup", "HintSign", SignBottom + SignHeight + 0.42f);

        // エフェクト（Gift の子。Lua で出す・止める・色・大きさを変える）
        AddEmitter(gift.transform, "SignGlow", new Vector3(0f, 0.02f, -0.06f), SignGlowScale, glowFx);
        AddEmitter(gift.transform, "SignGlow2", new Vector3(0f, SignBottom + SignHeight / 2f, 0.03f), SignGlow2Scale, glowFx);
        AddEmitter(gift.transform, "TrophyGlow", new Vector3(0f, 0.01f, 0f), TrophyGlowScale, glowFx);
        AddEmitter(gift.transform, "TrophyGlow2", new Vector3(0f, trophyHeight * 0.55f, 0f), TrophyGlow2Scale, glowFx);
        AddEmitter(gift.transform, "CelebrateFx", new Vector3(0f, SignBottom + SignHeight + 0.15f, -0.05f), CelebrateScale, celebrateFx);

        // ファンファーレ（Lua で、達成演出のときだけ鳴らす）
        var speaker = new GameObject("FanfareSpeaker");
        speaker.transform.SetParent(gift.transform, false);
        speaker.transform.localPosition = new Vector3(0f, SignBottom + SignHeight / 2f, 0f);
        var audio = speaker.AddComponent<AudioSource>();
        audio.clip = AssetDatabase.LoadAssetAtPath<AudioClip>(Folder + "/Sound/fanfare.wav");
        if (audio.clip == null) throw new Exception("fanfare.wav が読み込めません");
        audio.playOnAwake = false;
        audio.loop = false;
        audio.spatialBlend = 1f;
        audio.minDistance = 2f;
        audio.maxDistance = 20f;

        // 盾（銅・銀・金）。ふだんは看板の下の台の手前。配信者がつかんで好きな場所に動かせる
        for (var i = 0; i < 3; i++) BuildShield(root.transform, i);
        BuildStar(root.transform);
        if (v.Switches)
        {
            BuildSwitches(root.transform);
            BuildCheck(gift.transform, v.Lamps);
        }
        return root;
    }

    private static GameObject NewSubItem(string name, Transform parent, Vector3 position, bool grabbable)
    {
        var go = new GameObject(name);
        go.transform.SetParent(parent, false);
        go.transform.localPosition = position;
        go.layer = LayerMask.NameToLayer("VCIPickUp"); // アバターとは当たらない
        var rb = go.AddComponent<Rigidbody>();
        rb.useGravity = false;
        rb.isKinematic = true;
        var subItem = go.AddComponent<VCISubItem>();
        subItem.Grabbable = grabbable;
        subItem.Scalable = false;
        subItem.Attractable = true;
        subItem.InitializeKey();
        return go;
    }

    private static void SetupMaterials()
    {
        var colors = LoadTexture(Folder + "/Trophy/trophy_colors.png");
        var bronzeTex = MakeRecolored(colors, Folder + "/Trophy/trophy_bronze.png", Bronze);
        var silverTex = MakeRecolored(colors, Folder + "/Trophy/trophy_silver.png", Silver);

        goldMat = GetOrCreateStandard("TrophyGoldMaterial", Color.white, 0.75f, 0.72f, colors);
        silverMat = GetOrCreateStandard("TrophySilverMaterial", Color.white, 0.80f, 0.75f, silverTex);
        bronzeMat = GetOrCreateStandard("TrophyBronzeMaterial", Color.white, 0.75f, 0.65f, bronzeTex);
        woodMat = GetOrCreateStandard("TrophyWoodMaterial", Color.white, 0f, 0.3f, LoadTexture(Folder + "/Trophy/trophy_wood.png"));
        wappenMat = GetOrCreateUnlit("WappenMaterial", LoadTexture(Folder + "/Trophy/wappen.png"));
        shieldMats = new[]
        {
            GetOrCreateStandard("ShieldBronzeMaterial", Color.white, 0.8f, 0.7f, LoadTexture(Folder + "/Shield/shield_bronze.png")),
            GetOrCreateStandard("ShieldSilverMaterial", Color.white, 0.8f, 0.7f, LoadTexture(Folder + "/Shield/shield_silver.png")),
            GetOrCreateStandard("ShieldGoldMaterial", Color.white, 0.8f, 0.7f, LoadTexture(Folder + "/Shield/shield_gold.png")),
        };
        starMat = GetOrCreateStandard("GoldStarMaterial", Color.white, 0.8f, 0.75f, LoadTexture(Folder + "/Star/gold_star.png"));
        signGoldMat = GetOrCreateStandard("SignGoldMaterial", Gold, 0.75f, 0.72f, null);
        navyMat = GetOrCreateStandard("SignNavyMaterial", Navy, 0.0f, 0.35f, null);
        AssetDatabase.SaveAssets();
    }

    // trophy_colors.png の金の部分（赤が強く青が弱いところ）だけを、銅・銀の色にした画像を作る
    // Trophy.fbx は面ごとに画像の1点の色を拾う作りなので、マテリアルの色をかけるだけでは銀にできない（金×灰＝くすんだ金）
    private static Texture2D MakeRecolored(Texture2D source, string path, Color target)
    {
        var src = new Texture2D(2, 2);
        src.LoadImage(File.ReadAllBytes(Path.Combine(ProjectDir(), AssetDatabase.GetAssetPath(source))));
        var px = src.GetPixels();
        for (var i = 0; i < px.Length; i++)
        {
            var c = px[i];
            if (c.r - c.b > 0.25f && c.r > 0.3f)
            {
                var k = Mathf.Clamp01(c.r / Gold.r);
                px[i] = new Color(target.r * k, target.g * k, target.b * k, c.a);
            }
        }
        src.SetPixels(px);
        src.Apply();
        File.WriteAllBytes(Path.Combine(ProjectDir(), path), src.EncodeToPNG());
        AssetDatabase.ImportAsset(path, ImportAssetOptions.ForceUpdate);
        return LoadTexture(path);
    }

    // トロフィー：木（TrophyWood.fbx）・銅・銀・金（Trophy.fbx）の4つ。Lua が段階で1つだけ見せる
    private static void BuildTrophy(Transform gift)
    {
        var group = new GameObject("TrophyGroup");
        group.transform.SetParent(gift, false);
        group.layer = gift.gameObject.layer;

        // 向き：ワッペンが表（-z）を向くように回す
        trophyYaw = 0f;
        var probe = PlaceTrophyModel(group.transform, "Probe", Folder + "/Trophy/Trophy.fbx", goldMat);
        var front = FindRenderer(probe, "Wappen").bounds.center.z - FindRenderer(probe, "TrophyBody").bounds.center.z;
        UnityEngine.Object.DestroyImmediate(probe);
        trophyYaw = front < 0 ? 0f : 180f;

        var sets = new (string name, string fbx, Material mat)[]
        {
            ("TrophyWoodSet", Folder + "/Trophy/TrophyWood.fbx", woodMat),
            ("TrophyBronzeSet", Folder + "/Trophy/Trophy.fbx", bronzeMat),
            ("TrophySilverSet", Folder + "/Trophy/Trophy.fbx", silverMat),
            ("TrophyGoldSet", Folder + "/Trophy/Trophy.fbx", goldMat),
        };
        Bounds b = default;
        foreach (var s in sets)
        {
            var set = new GameObject(s.name);
            set.transform.SetParent(group.transform, false);
            var inst = PlaceTrophyModel(set.transform, s.name.Replace("Set", ""), s.fbx, s.mat);
            b = Bounds(inst);
        }
        trophyHeight = b.size.y;

        // 当たり判定：全体を1つの箱で囲むと、細い柱の横などの何もない所までつかめてしまう。
        // そこで、形を高さで8つの帯に分け、それぞれの帯の頂点を囲む箱にする（星の形・細い柱にそう）
        var goldSet = group.transform.Find("TrophyGoldSet").gameObject;
        const int bands = 8;
        var y0 = b.min.y;
        for (var i = 0; i < bands; i++)
        {
            var y1 = b.min.y + b.size.y * (i + 1) / bands;
            var hb = VertexBounds(goldSet, y0, y1);
            if (hb == null) continue; // 頂点のない帯は、次の帯にふくめる
            AddHitBox(group.transform, "TrophyHit" + i, hb.Value);
            y0 = y1;
        }

        // 応援番号の札（トロフィーの前）
        var plate = new GameObject("TrophyLabelGroup");
        plate.transform.SetParent(group.transform, false);
        plate.transform.localPosition = new Vector3(0f, 0.03f, b.min.z - 0.04f);
        plate.transform.localRotation = Quaternion.Euler(30f, 0f, 0f); // 上の方を奥へ倒して、上を向ける（見おろして読みやすく）
        AddPart(plate.transform, PrimitiveType.Cube, "TrophyLabelPlate", Vector3.zero, new Vector3(0.13f, 0.05f, 0.008f), navyMat);
        AddPart(plate.transform, PrimitiveType.Cube, "TrophyLabelFrame", new Vector3(0f, 0f, 0.002f), new Vector3(0.14f, 0.06f, 0.006f), signGoldMat);
        AddSideText(plate.transform, "TrophyLabelFront", false, Vector2.zero, new Vector2(0.12f, 0.045f), 0.10f, TextGold, TextAlignmentOptions.Center, "USE で\n応援できます", 0f, 0.006f);
        AddHitBox(plate.transform, "TrophyHitLabel", new Bounds(plate.transform.position, Vector3.zero), new Vector3(0.14f, 0.06f, 0.014f));
        AddSideText(plate.transform, "TrophyLabelBack", true, Vector2.zero, new Vector2(0.12f, 0.045f), 0.10f, TextGold, TextAlignmentOptions.Center, "USE で\n応援できます", 0f, 0.008f);

        Debug.Log($"[Test11Gift] トロフィー：大きさ {b.size}、向き {trophyYaw}");
    }

    private static GameObject PlaceTrophyModel(Transform parent, string name, string fbxPath, Material bodyMat)
    {
        var model = AssetDatabase.LoadAssetAtPath<GameObject>(fbxPath);
        if (model == null) throw new Exception("読み込めません: " + fbxPath);
        var inst = (GameObject)UnityEngine.Object.Instantiate(model);
        inst.name = name;
        inst.transform.SetParent(parent, false);
        inst.transform.localRotation = Quaternion.Euler(0f, trophyYaw, 0f) * inst.transform.localRotation;
        foreach (var r in inst.GetComponentsInChildren<Renderer>())
        {
            if (r.name == "TrophyBody") SetAll(r, bodyMat);
            else if (r.name == "Wappen") SetAll(r, wappenMat);
            else Debug.LogWarning("[Test11Gift] 知らない部品: " + r.name);
        }
        // 底を原点に、まん中を xz の原点に（Gift は原点・回転なしで置いている）
        var b = Bounds(inst);
        inst.transform.localPosition -= new Vector3(b.center.x, b.min.y, b.center.z);
        // 4つのトロフィーで部品の名前が重ならないように
        foreach (var r in inst.GetComponentsInChildren<Renderer>()) r.gameObject.name = name + r.name;
        return inst;
    }

    // 看板：盾を並べる台・柱・紺の板・金の枠・上のワッペン・表と裏の文字・盾3つ・達成演出の文字
    private static void BuildSign(Transform gift)
    {
        var group = new GameObject("SignGroup");
        group.transform.SetParent(gift, false);
        group.layer = gift.gameObject.layer;
        var g = group.transform;

        var cy = SignBottom + SignHeight / 2f;
        var top = SignBottom + SignHeight;
        const float bar = 0.03f;

        AddPart(g, PrimitiveType.Cube, "SignBase", new Vector3(0f, BaseHeight / 2f, -0.07f), new Vector3(1.08f, BaseHeight, 0.36f), signGoldMat);
        AddPart(g, PrimitiveType.Cube, "SignPostLeft", new Vector3(-0.36f, (BaseHeight + SignBottom) / 2f, 0.02f), new Vector3(0.04f, SignBottom - BaseHeight, 0.04f), signGoldMat);
        AddPart(g, PrimitiveType.Cube, "SignPostRight", new Vector3(0.36f, (BaseHeight + SignBottom) / 2f, 0.02f), new Vector3(0.04f, SignBottom - BaseHeight, 0.04f), signGoldMat);
        AddPart(g, PrimitiveType.Cube, "SignBoard", new Vector3(0f, cy, 0f), new Vector3(SignWidth, SignHeight, 0.02f), navyMat);
        AddPart(g, PrimitiveType.Cube, "SignFrameTop", new Vector3(0f, top, 0f), new Vector3(SignWidth + bar, bar, 0.035f), signGoldMat);
        AddPart(g, PrimitiveType.Cube, "SignFrameBottom", new Vector3(0f, SignBottom, 0f), new Vector3(SignWidth + bar, bar, 0.035f), signGoldMat);
        AddPart(g, PrimitiveType.Cube, "SignFrameLeft", new Vector3(-SignWidth / 2f, cy, 0f), new Vector3(bar, SignHeight + bar, 0.035f), signGoldMat);
        AddPart(g, PrimitiveType.Cube, "SignFrameRight", new Vector3(SignWidth / 2f, cy, 0f), new Vector3(bar, SignHeight + bar, 0.035f), signGoldMat);

        const float w = 0.24f;
        var wy = top + w / 2f;
        var disk = AddPart(g, PrimitiveType.Cylinder, "SignWappenBack", new Vector3(0f, wy, 0f), new Vector3(w * 0.97f, 0.003f, w * 0.97f), navyMat);
        disk.transform.localRotation = Quaternion.Euler(90f, 0f, 0f);
        AddPart(g, PrimitiveType.Quad, "SignWappenFront", new Vector3(0f, wy, -0.005f), new Vector3(w, w, 1f), wappenMat);
        var back = AddPart(g, PrimitiveType.Quad, "SignWappenRear", new Vector3(0f, wy, 0.005f), new Vector3(w, w, 1f), wappenMat);
        back.transform.localRotation = Quaternion.Euler(0f, 180f, 0f);

        // 当たり判定：見えている部品（台・柱・板と枠・上のワッペン）だけ。
        // 前は看板全体を1つの箱で囲んでいて、柱のあいだや、盾が立つ手前の空間までつかめてしまい、盾をつかみにくかった
        AddHitBox(g, "SignHitBase", new Bounds(new Vector3(0f, BaseHeight / 2f, -0.07f), new Vector3(1.08f, BaseHeight, 0.36f)));
        AddHitBox(g, "SignHitPostLeft", new Bounds(new Vector3(-0.36f, (BaseHeight + SignBottom) / 2f, 0.02f), new Vector3(0.04f, SignBottom - BaseHeight, 0.04f)));
        AddHitBox(g, "SignHitPostRight", new Bounds(new Vector3(0.36f, (BaseHeight + SignBottom) / 2f, 0.02f), new Vector3(0.04f, SignBottom - BaseHeight, 0.04f)));
        AddHitBox(g, "SignHitBoard", new Bounds(new Vector3(0f, cy, 0f), new Vector3(SignWidth + bar, SignHeight + bar, 0.035f)));
        AddHitBox(g, "SignHitWappen", new Bounds(new Vector3(0f, wy, 0f), new Vector3(w, w, 0.012f)));

        var namesTop = top - 0.29f;
        const float namesH = 0.36f;
        foreach (var side in new[] { "Front", "Back" })
        {
            var flip = side == "Back";
            AddSideText(g, "SignTitle" + side, flip, new Vector2(0f, top - 0.055f), new Vector2(0.80f, 0.06f), 0.30f, TextGold, TextAlignmentOptions.Center, "");
            AddSideText(g, "SignCount" + side, flip, new Vector2(0f, top - 0.15f), new Vector2(0.78f, 0.11f), 0.85f, TextWhite, TextAlignmentOptions.Center, "");
            AddSideText(g, "SignNext" + side, flip, new Vector2(0f, top - 0.245f), new Vector2(0.78f, 0.05f), 0.26f, TextBlue, TextAlignmentOptions.Center, "");
            AddSideText(g, "SignNewLeft" + side, flip, new Vector2(-0.335f, namesTop - namesH / 2f), new Vector2(0.09f, namesH), 0.30f, TextGold, TextAlignmentOptions.TopRight, "", 25f);
            AddSideText(g, "SignNamesLeft" + side, flip, new Vector2(-0.145f, namesTop - namesH / 2f), new Vector2(0.27f, namesH), 0.30f, TextWhite, TextAlignmentOptions.TopLeft, "", 25f);
            AddSideText(g, "SignNewRight" + side, flip, new Vector2(0.055f, namesTop - namesH / 2f), new Vector2(0.09f, namesH), 0.30f, TextGold, TextAlignmentOptions.TopRight, "", 25f);
            AddSideText(g, "SignNamesRight" + side, flip, new Vector2(0.245f, namesTop - namesH / 2f), new Vector2(0.27f, namesH), 0.30f, TextWhite, TextAlignmentOptions.TopLeft, "", 25f);
            AddSideText(g, "SignMore" + side, flip, new Vector2(0f, SignBottom + 0.085f), new Vector2(0.78f, 0.05f), 0.24f, TextBlue, TextAlignmentOptions.Center, "");
            AddSideText(g, "SignShowHint" + side, flip, new Vector2(0f, SignBottom + 0.035f), new Vector2(0.78f, 0.04f), 0.18f, TextBlue, TextAlignmentOptions.Center, "");
            AddSideText(g, "SignWait" + side, flip, new Vector2(0f, cy - 0.04f), new Vector2(0.72f, 0.40f), 0.40f, TextGold, TextAlignmentOptions.Center, "よみこみ中…", 0f, TextGap, true);
        }


        // 達成演出の文字（板の手前に重ねる）
        var banner = new GameObject("CelBannerGroup");
        banner.transform.SetParent(g, false);
        banner.transform.localPosition = new Vector3(0f, cy + 0.08f, -0.05f);
        AddPart(banner.transform, PrimitiveType.Cube, "CelBannerFrame", Vector3.zero, new Vector3(0.80f, 0.30f, 0.008f), signGoldMat);
        AddPart(banner.transform, PrimitiveType.Cube, "CelBannerPlate", Vector3.zero, new Vector3(0.76f, 0.26f, 0.012f), navyMat);
        AddSideText(banner.transform, "CelBannerFront", false, Vector2.zero, new Vector2(0.74f, 0.24f), 0.50f, TextGold, TextAlignmentOptions.Center, "10人達成！");
        AddSideText(banner.transform, "CelBannerBack", true, Vector2.zero, new Vector2(0.74f, 0.24f), 0.50f, TextGold, TextAlignmentOptions.Center, "10人達成！");
    }

    // 盾：つかめる部品（Shield3〜5）。中の「Look」に見た目・刻印・当たり判定を入れ、Lua はこれを小さくして隠す
    private static void BuildShield(Transform root, int i)
    {
        var stage = i + 3;
        var holder = NewSubItem("Shield" + stage, root, new Vector3(ShieldX[i], ShieldY, ShieldZ), true);
        holder.GetComponent<VCISubItem>().Attractable = false; // 引き寄せで、うっかり動かないように

        var look = new GameObject("Shield" + stage + "Look");
        look.transform.SetParent(holder.transform, false);
        look.layer = holder.layer;

        var model = AssetDatabase.LoadAssetAtPath<GameObject>(Folder + "/Shield/Shield.fbx");
        if (model == null) throw new Exception("Shield.fbx が読み込めません");
        var inst = (GameObject)UnityEngine.Object.Instantiate(model);
        inst.name = "Shield" + stage + "Mesh";
        inst.transform.SetParent(look.transform, false);
        foreach (var r in inst.GetComponentsInChildren<Renderer>())
        {
            r.gameObject.name = "Shield" + stage + r.name; // 名前が重ならないように
            if (r.name.EndsWith("Wappen")) SetAll(r, wappenMat);
            else SetAll(r, shieldMats[i]);
        }
        // 当たり判定：本体と台座の2つ（見た目にそって）
        foreach (var r in inst.GetComponentsInChildren<Renderer>())
            if (!r.name.EndsWith("Wappen")) AddHitBox(look.transform, r.name + "Hit", r.bounds);

        // 刻印（README の目安の位置。名前板の 2mm 手前）
        AddText(look.transform, "Shield" + stage + "Line1", new Vector3(0f, 0.1315f, -0.018f), new Vector2(0.18f, 0.025f), 0.16f, TextEngrave, SeasonName);
        AddText(look.transform, "Shield" + stage + "Line2", new Vector3(0f, 0.1085f, -0.018f), new Vector2(0.18f, 0.03f), 0.24f, TextEngrave, ShieldPeople[i] + "人達成");
        AddText(look.transform, "Shield" + stage + "Line3", new Vector3(0f, 0.0815f, -0.018f), new Vector2(0.18f, 0.025f), 0.15f, TextEngrave, "2026.12.20");
    }

    // USE のやり方・お礼を出す札（そのパソコンの人だけに文字が出る）
    private static void BuildHint(Transform gift, string groupName, string textBase, float y)
    {
        var group = new GameObject(groupName);
        group.transform.SetParent(gift, false);
        group.transform.localPosition = new Vector3(0f, y, 0f);
        AddPart(group.transform, PrimitiveType.Cube, groupName + "Plate", Vector3.zero, new Vector3(0.44f, 0.11f, 0.008f), navyMat);
        AddSideText(group.transform, textBase + "Front", false, Vector2.zero, new Vector2(0.42f, 0.10f), 0.19f, TextWhite, TextAlignmentOptions.Center, "");
        AddSideText(group.transform, textBase + "Back", true, Vector2.zero, new Vector2(0.42f, 0.10f), 0.19f, TextWhite, TextAlignmentOptions.Center, "");
    }

    // 金の星：手につけられる SubItem。ふだんはトロフィーの横。Lua が出す・もどす・キラキラ
    private static void BuildStar(Transform root)
    {
        var star = NewSubItem("GoldStar", root, StarHome, true);
        var att = star.AddComponent<VCIAttachable>();
        att.AttachableHumanBodyBones = new[] { HumanBodyBones.RightHand, HumanBodyBones.LeftHand };
        att.AttachableDistance = 0.15f;
        att.Scalable = false;
        att.Offset = Vector3.zero;

        var modelGroup = new GameObject("GoldStarModel");
        modelGroup.transform.SetParent(star.transform, false);
        modelGroup.layer = star.layer;
        var model = AssetDatabase.LoadAssetAtPath<GameObject>(Folder + "/Star/GoldStar.fbx");
        if (model == null) throw new Exception("GoldStar.fbx が読み込めません");
        var inst = (GameObject)UnityEngine.Object.Instantiate(model);
        inst.name = "GoldStarMesh";
        inst.transform.SetParent(modelGroup.transform, false);
        Vector3? effectPoint = null;
        foreach (var t in inst.GetComponentsInChildren<Transform>())
        {
            if (t.name == "EffectPoint") effectPoint = star.transform.InverseTransformPoint(t.position);
            var r = t.GetComponent<Renderer>();
            if (r != null) SetAll(r, starMat);
        }
        foreach (var t in inst.GetComponentsInChildren<Transform>())
            if (t.name == "GoldStar") t.name = "GoldStarBody"; // SubItem と同じ名前にしない
        var col = modelGroup.AddComponent<BoxCollider>(); // 当たり判定は見た目といっしょに隠れる
        col.isTrigger = true; // 装着のおすすめ（マニュアル）
        col.size = new Vector3(0.10f, 0.10f, 0.05f);

        // キラキラを出す点（星の外。大きさが変わらないよう、見た目の子にはしない）
        var point = new GameObject("StarEffectPoint");
        point.transform.SetParent(star.transform, false);
        point.transform.localPosition = effectPoint ?? new Vector3(0f, 0.05f, 0f);
        AddEmitter(point.transform, "StarSparkle", Vector3.zero, StarSparkleScale, glowFx);
    }

    private static void BuildSwitches(Transform root)
    {
        var plateMat = GetOrCreateStandard("SwitchPlateMaterial", new Color(0.25f, 0.28f, 0.35f), 0f, 0.5f, null);
        for (var i = 0; i < SwitchNames.Length; i++)
        {
            var sw = NewSubItem(SwitchNames[i], root, SwitchHome[i], true);
            var mat = GetOrCreateStandard(SwitchNames[i] + "Material", SwitchColors[i], 0f, 0.4f, null);
            AddPart(sw.transform, PrimitiveType.Cube, SwitchNames[i] + "Body", Vector3.zero, Vector3.one * 0.06f, mat);
            var col = sw.AddComponent<BoxCollider>();
            col.size = Vector3.one * 0.07f;
            var label = new GameObject(SwitchNames[i] + "LabelGroup");
            label.transform.SetParent(sw.transform, false);
            label.transform.localPosition = new Vector3(0f, 0.065f, 0f);
            AddPart(label.transform, PrimitiveType.Cube, SwitchNames[i] + "LabelPlate", Vector3.zero, new Vector3(0.08f, 0.04f, 0.004f), plateMat);
            AddSideText(label.transform, SwitchNames[i] + "LabelFront", false, Vector2.zero, new Vector2(0.08f, 0.04f), 0.20f, TextWhite, TextAlignmentOptions.Center, SwitchLabels[i], 0f, 0.004f);
            AddSideText(label.transform, SwitchNames[i] + "LabelBack", true, Vector2.zero, new Vector2(0.08f, 0.04f), 0.20f, TextWhite, TextAlignmentOptions.Center, SwitchLabels[i], 0f, 0.004f);
        }
    }

    // ───────────────────────── 確かめ用のランプと札 ─────────────────────────

    private static void BuildCheck(Transform gift, bool lamps)
    {
        var plateMat = GetOrCreateStandard("CheckPlateMaterial", new Color(0.25f, 0.28f, 0.35f), 0f, 0.5f, null);
        var dotMat = GetOrCreateStandard("DotMaterial", Color.white, 0f, 0.5f, null);

        var group = new GameObject("CheckGroup");
        group.transform.SetParent(gift, false);
        group.transform.localPosition = new Vector3(-0.82f, 0.27f, -0.12f); // スイッチの上
        var g = group.transform;

        AddPart(g, PrimitiveType.Cube, "CheckPlate", Vector3.zero, new Vector3(0.58f, 0.24f, 0.008f), plateMat);
        if (lamps)
        {
            for (var n = 1; n <= 6; n++)
            {
                var x = -0.225f + (n - 1) * 0.09f;
                var lampMat = GetOrCreateStandard("Lamp" + n + "Material", new Color(0.55f, 0.55f, 0.55f), 0f, 0.5f, null);
                AddPart(g, PrimitiveType.Sphere, "Lamp" + n, new Vector3(x, 0.08f, -0.01f), Vector3.one * 0.05f, lampMat);
                for (var d = 0; d < n; d++)
                {
                    var dx = d % 2 == 0 ? -0.008f : 0.008f;
                    if (n % 2 == 1 && d == n - 1) dx = 0f;
                    var dy = 0.04f - (d / 2) * 0.014f;
                    AddPart(g, PrimitiveType.Sphere, "Lamp" + n + "Dot" + (d + 1), new Vector3(x + dx, dy, -0.006f), Vector3.one * 0.011f, dotMat);
                }
            }
        }
        var infoY = lamps ? -0.06f : 0f;
        var infoH = lamps ? 0.11f : 0.22f;
        AddSideText(g, "CheckInfoFront", false, new Vector2(0f, infoY), new Vector2(0.56f, infoH), 0.15f, TextWhite, TextAlignmentOptions.TopLeft, "");
        AddSideText(g, "CheckInfoBack", true, new Vector2(0f, infoY), new Vector2(0.56f, infoH), 0.15f, TextWhite, TextAlignmentOptions.TopLeft, "");
        AssetDatabase.SaveAssets();
    }

    // ───────────────────────── 写真（見た目の確認とサムネイル）─────────────────────────

    // 当たり判定の箱を、半透明の赤い箱で見せた写真（確かめ用。.vci には入らない）
    [MenuItem("Test11/5. 当たり判定の写真を撮る（確かめ用）")]
    public static void ShootHitBoxes()
    {
        try
        {
            AssetDatabase.Refresh();
            EnsureFolder(GeneratedFolder);
            var v = Variants[0];
            var luaPath = WriteLua(v);
            EditorSceneManager.NewScene(NewSceneSetup.DefaultGameObjects, NewSceneMode.Single);
            var root = BuildVci(v, luaPath);
            var gift = root.transform.Find("Gift");
            var mat = new Material(Shader.Find("Unlit/Color")) { color = new Color(1f, 0f, 0f) };
            foreach (var col in root.GetComponentsInChildren<BoxCollider>(true))
            {
                if (!col.gameObject.activeInHierarchy) continue;
                var box = GameObject.CreatePrimitive(PrimitiveType.Cube);
                UnityEngine.Object.DestroyImmediate(box.GetComponent<Collider>());
                box.transform.SetParent(col.transform, false);
                box.transform.localPosition = col.center;
                box.transform.localScale = col.size;
                box.GetComponent<MeshRenderer>().sharedMaterial = mat;
                // 線だけ見せるため、少し小さい黒をくりぬく代わりに、ワイヤーで描く
                box.GetComponent<MeshRenderer>().enabled = false;
                var lr = new GameObject("Wire").AddComponent<LineRenderer>();
                lr.transform.SetParent(box.transform, false);
                lr.useWorldSpace = false; lr.widthMultiplier = 0.004f; lr.sharedMaterial = mat; lr.loop = false;
                var c = new[] { new Vector3(-.5f,-.5f,-.5f), new Vector3(.5f,-.5f,-.5f), new Vector3(.5f,.5f,-.5f), new Vector3(-.5f,.5f,-.5f),
                                new Vector3(-.5f,-.5f,.5f), new Vector3(.5f,-.5f,.5f), new Vector3(.5f,.5f,.5f), new Vector3(-.5f,.5f,.5f) };
                var order = new[] { 0,1,2,3,0,4,5,1,5,6,2,6,7,3,7,4 };
                lr.positionCount = order.Length;
                for (var i = 0; i < order.Length; i++) lr.SetPosition(i, c[order[i]]);
            }
            var preview = Path.Combine(ProjectDir(), "Preview");
            var f = Vector3.back;
            var right = new Vector3(-0.6f, 0f, -0.6f);
            gift.Find("TrophyGroup").gameObject.SetActive(false);
            Shoot(gift.position + f * 1.6f + Vector3.up * 0.9f + Vector3.right * 0.9f, gift.position + Vector3.up * 0.45f, 40f, Path.Combine(preview, "hit_sign.png"), 1200, 1000);
            gift.Find("TrophyGroup").gameObject.SetActive(true);
            gift.Find("SignGroup").gameObject.SetActive(false);
            foreach (var n in new[] { "HintSignGroup", "HintTrophyGroup", "CheckGroup" }) gift.Find(n).gameObject.SetActive(false);
            for (var i = 3; i <= 5; i++) root.transform.Find("Shield" + i).gameObject.SetActive(false);
            root.transform.Find("GoldStar").gameObject.SetActive(false);
            foreach (var n in SwitchNames) root.transform.Find(n).gameObject.SetActive(false);
            Shoot(gift.position + f * 0.6f + Vector3.up * 0.35f + Vector3.right * 0.35f, gift.position + Vector3.up * 0.15f, 35f, Path.Combine(preview, "hit_trophy.png"), 1000, 1000);
            Debug.Log("[Test11Gift] HIT SHOTS OK");
        }
        catch (Exception e) { Debug.LogException(e); }
    }

    // キットの例では、この MenuItem が上の ShootHitBoxes に付いていたので、ここへ移した（2026-12-15 に直した）
    [MenuItem("Test11/1. 写真を撮る（見た目の確認・サムネイル）")]
    public static void TakeShots()
    {
        try
        {
            AssetDatabase.Refresh();
            EnsureFolder(GeneratedFolder);
            var v = Variants[0];
            var luaPath = WriteLua(v);
            EditorSceneManager.NewScene(NewSceneSetup.DefaultGameObjects, NewSceneMode.Single);
            var root = BuildVci(v, luaPath);
            var gift = root.transform.Find("Gift");
            var sign = gift.Find("SignGroup");
            var trophy = gift.Find("TrophyGroup");
            var star = root.transform.Find("GoldStar");
            var preview = Path.Combine(ProjectDir(), "Preview");
            Directory.CreateDirectory(preview);
            var f = Vector3.back; // 表

            // トロフィー：木・銅・銀・金（金は星つき）
            sign.gameObject.SetActive(false);
            gift.Find("HintSignGroup").gameObject.SetActive(false);
            gift.Find("HintTrophyGroup").gameObject.SetActive(false);
            gift.Find("CheckGroup").gameObject.SetActive(false);
            foreach (var n in SwitchNames) root.transform.Find(n).gameObject.SetActive(false);
            // 盾と金の星はトロフィーの手前に立ってしまい、トロフィーが写らなかったので隠す（2026-12-15 に直した）。
            // 金の星は配信者の看板の側だけに出す（仕様書 8章）ので、トロフィーの写真には入れない
            for (var i = 3; i <= 5; i++) root.transform.Find("Shield" + i).gameObject.SetActive(false);
            star.gameObject.SetActive(false);
            var kinds = new[] { "Wood", "Bronze", "Silver", "Gold" };
            var labels = new[] { "応援者\nNo.003", "応援者\nNo.012", "応援者\nNo.027", "応援者\nNo.051" };
            for (var k = 0; k < kinds.Length; k++)
            {
                foreach (var kk in kinds) trophy.Find("Trophy" + kk + "Set").gameObject.SetActive(kk == kinds[k]);
                SetTmp(trophy, "TrophyLabelFront", labels[k]);
                Shoot(gift.position + f * 0.85f + Vector3.up * 0.30f, gift.position + Vector3.up * 0.14f + Vector3.right * 0.05f, 35f,
                    Path.Combine(preview, "trophy_" + kinds[k].ToLower() + ".png"), 1200, 900);
                if (kinds[k] == "Gold")
                    Shoot(gift.position + f * 0.62f + Vector3.up * 0.28f, gift.position + Vector3.up * trophyHeight * 0.48f, 38f,
                        Path.Combine(ProjectDir(), ThumbnailPath), 512, 512);
            }
            star.gameObject.SetActive(false);
            for (var i = 3; i <= 5; i++) root.transform.Find("Shield" + i).gameObject.SetActive(false);
            Shoot(gift.position + f * 0.85f + Vector3.up * 0.30f, gift.position + Vector3.up * 0.14f, 35f, Path.Combine(preview, "trophy_label.png"), 1200, 900);
            for (var i = 3; i <= 5; i++) root.transform.Find("Shield" + i).gameObject.SetActive(true);
            star.gameObject.SetActive(true);

            // 看板（段階5：名前・NEW・盾3つ・金の星）
            trophy.gameObject.SetActive(false);
            sign.gameObject.SetActive(true);
            sign.Find("CelBannerGroup").gameObject.SetActive(false);
            foreach (var s in new[] { "Front", "Back" })
            {
                SetTmp(sign, "SignTitle" + s, SeasonName + "  応援してくれているみなさん");
                SetTmp(sign, "SignCount" + s, "52 人");
                SetTmp(sign, "SignNext" + s, "");
                SetTmp(sign, "SignNewLeft" + s, "NEW\nNEW\n\n\n");
                SetTmp(sign, "SignNamesLeft" + s, "かみのそら\nBさん\nとてもながいな…\nVR太郎\nにゃんこ");
                SetTmp(sign, "SignNewRight" + s, "");
                SetTmp(sign, "SignNamesRight" + s, "ゆき\nAlice\nそらいろ\nまる\nほしぞら");
                SetTmp(sign, "SignMore" + s, "ほか 42 人");
                SetTmp(sign, "SignShowHint" + s, "配信者が USE すると演出がはじまります");
                SetTmp(sign, "SignWait" + s, "");
            }
            SetTmp(root.transform, "Shield4Line3", "2027.01.08");
            SetTmp(root.transform, "Shield5Line3", "2027.02.11");
            Shoot(gift.position + f * 2.1f + Vector3.up * 0.75f, gift.position + Vector3.up * 0.68f, 40f, Path.Combine(preview, "sign.png"), 1600, 1100);
            Shoot(gift.position - f * 2.1f + Vector3.up * 0.75f, gift.position + Vector3.up * 0.68f, 40f, Path.Combine(preview, "sign_back.png"), 1600, 1100);
            Shoot(gift.position + f * 0.55f + Vector3.up * 0.22f, gift.position + Vector3.up * 0.2f, 40f, Path.Combine(preview, "shields.png"), 1600, 900);

            // 看板（段階2：あと◯人、盾なし）と達成演出の文字
            foreach (var s in new[] { "Front", "Back" })
            {
                SetTmp(sign, "SignCount" + s, "6 人");
                SetTmp(sign, "SignNext" + s, "銅の盾まで あと 4 人");
                SetTmp(sign, "SignNamesRight" + s, "");
                SetTmp(sign, "SignNewRight" + s, "");
                SetTmp(sign, "SignNamesLeft" + s, "かみのそら\nBさん\nとてもながいな…\nVR太郎\nにゃんこ");
                SetTmp(sign, "SignMore" + s, "ほか 1 人");
            }
            for (var i = 3; i <= 5; i++) root.transform.Find("Shield" + i).gameObject.SetActive(false);
            star.gameObject.SetActive(false);
            Shoot(gift.position + f * 2.1f + Vector3.up * 0.75f, gift.position + Vector3.up * 0.68f, 40f, Path.Combine(preview, "sign_stage2.png"), 1600, 1100);
            sign.Find("CelBannerGroup").gameObject.SetActive(true);
            SetTmp(sign, "CelBannerFront", "留守のあいだに\n10人になりました！");
            Shoot(gift.position + f * 2.1f + Vector3.up * 0.75f, gift.position + Vector3.up * 0.68f, 40f, Path.Combine(preview, "sign_celebrate.png"), 1600, 1100);
            sign.Find("CelBannerGroup").gameObject.SetActive(false);

            // 看板（0人）＋ テスト版の札とスイッチ
            foreach (var s in new[] { "Front", "Back" })
            {
                SetTmp(sign, "SignCount" + s, "");
                SetTmp(sign, "SignNext" + s, "");
                SetTmp(sign, "SignNewLeft" + s, "");
                SetTmp(sign, "SignNamesLeft" + s, "");
                SetTmp(sign, "SignMore" + s, "");
                SetTmp(sign, "SignWait" + s, Promo);
            }
            gift.Find("CheckGroup").gameObject.SetActive(true);
            foreach (var n in SwitchNames) root.transform.Find(n).gameObject.SetActive(true);
            SetTmp(gift, "CheckInfoFront", "テスト表示：10人（本当は1人）\n日付：シーズンの中（本当）  姿：自動\n段階 3  演出 ON  祝った段階 3");
            Shoot(gift.position + f * 2.4f + Vector3.up * 0.75f + Vector3.left * 0.25f, gift.position + Vector3.up * 0.6f + Vector3.left * 0.25f, 40f,
                Path.Combine(preview, "sign_zero_test.png"), 1600, 1100);

            AssetDatabase.ImportAsset(ThumbnailPath, ImportAssetOptions.ForceUpdate);
            var importer = (TextureImporter)AssetImporter.GetAtPath(ThumbnailPath);
            importer.isReadable = true;
            importer.textureCompression = TextureImporterCompression.Uncompressed;
            importer.SaveAndReimport();
        }
        catch (Exception e)
        {
            Debug.LogError("[Test11Gift] SHOT FAILED: " + e);
            if (Application.isBatchMode) EditorApplication.Exit(1);
            throw;
        }
    }

    private static void SetTmp(Transform parent, string name, string text)
    {
        foreach (var t in parent.GetComponentsInChildren<TextMeshPro>(true))
            if (t.name == name) { t.text = text; t.ForceMeshUpdate(); return; }
        throw new Exception("文字が見つかりません: " + name);
    }

    private static void Shoot(Vector3 from, Vector3 to, float fov, string path, int width, int height)
    {
        var go = new GameObject("ShotCamera");
        var cam = go.AddComponent<Camera>();
        cam.transform.position = from;
        cam.transform.LookAt(to);
        cam.fieldOfView = fov;
        cam.nearClipPlane = 0.05f;
        cam.clearFlags = CameraClearFlags.SolidColor;
        cam.backgroundColor = new Color(0.78f, 0.86f, 0.95f);
        var rt = new RenderTexture(width, height, 24);
        cam.targetTexture = rt;
        cam.Render();
        RenderTexture.active = rt;
        var tex = new Texture2D(width, height, TextureFormat.RGB24, false);
        tex.ReadPixels(new Rect(0, 0, width, height), 0, 0);
        tex.Apply();
        File.WriteAllBytes(path, tex.EncodeToPNG());
        RenderTexture.active = null;
        UnityEngine.Object.DestroyImmediate(go);
        Debug.Log("[Test11Gift] WROTE " + path);
    }

    // ───────────────────────── 小さな道具 ─────────────────────────

    private static EffekseerEffectAsset LoadEffect(string pathWithoutExt)
    {
        var assetPath = pathWithoutExt + ".asset";
        var asset = AssetDatabase.LoadAssetAtPath<EffekseerEffectAsset>(assetPath);
        if (asset == null)
        {
            AssetDatabase.ImportAsset(pathWithoutExt + ".efkefc", ImportAssetOptions.ForceUpdate);
            asset = AssetDatabase.LoadAssetAtPath<EffekseerEffectAsset>(assetPath);
        }
        if (asset == null) throw new Exception("エフェクトが読み込めません: " + pathWithoutExt);
        foreach (var texture in asset.textureResources)
            if (texture == null || texture.texture == null) throw new Exception("エフェクトの画像が読み込めません: " + texture?.path);
        return asset;
    }

    private static void AddEmitter(Transform parent, string name, Vector3 position, float scale, EffekseerEffectAsset asset)
    {
        var go = new GameObject(name);
        go.transform.SetParent(parent, false);
        go.transform.localPosition = position;
        go.transform.localScale = Vector3.one * scale;
        var emitter = go.AddComponent<EffekseerEmitter>();
        emitter.effectAsset = asset;
        emitter.playOnStart = false; // Lua で出す
        emitter.isLooping = false;
        emitter.EmitterScale = EffekseerEmitterScale.Local; // 部品の大きさに合わせる
    }

    // 板の表(-z)か裏(+z)に、文字を置く。裏の文字は 180 度まわし、x を逆にする
    private static void AddSideText(Transform parent, string name, bool back, Vector2 center, Vector2 size,
        float fontSize, Color color, TextAlignmentOptions align, string text, float lineSpacing = 0f, float gap = TextGap, bool wrap = false)
    {
        var go = new GameObject(name);
        go.transform.SetParent(parent, false);
        go.transform.localPosition = new Vector3(back ? -center.x : center.x, center.y, back ? gap : -gap);
        go.transform.localRotation = Quaternion.Euler(0f, back ? 180f : 0f, 0f);
        SetupTmp(go, size, fontSize, color, align, text, lineSpacing, wrap);
    }

    private static void AddText(Transform parent, string name, Vector3 position, Vector2 size, float fontSize, Color color, string text)
    {
        var go = new GameObject(name);
        go.transform.SetParent(parent, false);
        go.transform.localPosition = position;
        SetupTmp(go, size, fontSize, color, TextAlignmentOptions.Center, text, 0f, false);
    }

    private static void SetupTmp(GameObject go, Vector2 size, float fontSize, Color color, TextAlignmentOptions align, string text, float lineSpacing, bool wrap)
    {
        var rt = go.AddComponent<RectTransform>();
        var tmp = go.AddComponent<TextMeshPro>();
        tmp.font = font;
        tmp.text = text;
        tmp.fontSize = fontSize;
        tmp.color = color;
        tmp.textWrappingMode = wrap ? TextWrappingModes.Normal : TextWrappingModes.NoWrap;
        tmp.overflowMode = TextOverflowModes.Overflow;
        tmp.alignment = align;
        tmp.richText = false;   // 名前の中の「<」などを、文字の飾りとして読まないように
        tmp.lineSpacing = lineSpacing;
        rt.sizeDelta = size;
    }

    private static GameObject AddPart(Transform parent, PrimitiveType type, string name, Vector3 position, Vector3 scale, Material material)
    {
        var part = GameObject.CreatePrimitive(type);
        part.name = name;
        part.transform.SetParent(parent, false);
        part.transform.localPosition = position;
        part.transform.localScale = scale;
        UnityEngine.Object.DestroyImmediate(part.GetComponent<Collider>());
        part.GetComponent<MeshRenderer>().sharedMaterial = material;
        return part;
    }

    private static void SetAll(Renderer r, Material m)
    {
        var mats = new Material[r.sharedMaterials.Length];
        for (var i = 0; i < mats.Length; i++) mats[i] = m;
        r.sharedMaterials = mats;
    }

    private static Renderer FindRenderer(GameObject go, string name)
    {
        foreach (var r in go.GetComponentsInChildren<Renderer>()) if (r.name.EndsWith(name)) return r;
        throw new Exception("部品が見つかりません: " + name);
    }

    // 当たり判定の箱を、子の部品として足す（bounds は世界の位置。size を渡したときは大きさをそれにする）
    private static void AddHitBox(Transform parent, string name, Bounds worldBounds, Vector3? size = null)
    {
        var go = new GameObject(name);
        go.transform.SetParent(parent, false);
        go.layer = parent.gameObject.layer;
        go.transform.position = worldBounds.center;
        go.transform.rotation = parent.rotation;
        var col = go.AddComponent<BoxCollider>();
        var lossy = parent.lossyScale;
        col.size = size ?? new Vector3(worldBounds.size.x / lossy.x, worldBounds.size.y / lossy.y, worldBounds.size.z / lossy.z);
    }

    // 形の頂点のうち、高さが y0〜y1 のものを囲む箱（世界の位置）
    private static Bounds? VertexBounds(GameObject go, float y0, float y1)
    {
        var first = true;
        var b = new Bounds();
        foreach (var mf in go.GetComponentsInChildren<MeshFilter>())
        {
            foreach (var v in mf.sharedMesh.vertices)
            {
                var p = mf.transform.TransformPoint(v);
                if (p.y < y0 - 0.0001f || p.y > y1 + 0.0001f) continue;
                if (first) { b = new Bounds(p, Vector3.zero); first = false; } else b.Encapsulate(p);
            }
        }
        if (first) return null;
        if (b.min.y > y0) b.Encapsulate(new Vector3(b.center.x, y0, b.center.z)); // 帯のあいだにすき間を作らない
        if (b.max.y < y1) b.Encapsulate(new Vector3(b.center.x, y1, b.center.z));
        Debug.Log($"[Test11Gift] 当たり判定 {go.name} {y0:F3}〜{y1:F3}：中心 {b.center}、大きさ {b.size}");
        return b;
    }

    private static Bounds Bounds(GameObject go)
    {
        var rs = go.GetComponentsInChildren<Renderer>();
        var b = rs[0].bounds;
        foreach (var r in rs) b.Encapsulate(r.bounds);
        return b;
    }

    private static Texture2D LoadTexture(string path)
    {
        var tex = AssetDatabase.LoadAssetAtPath<Texture2D>(path);
        if (tex == null) throw new Exception("画像が読み込めません: " + path);
        return tex;
    }

    private static Material GetOrCreateStandard(string name, Color color, float metallic, float smoothness, Texture2D tex)
    {
        var material = GetOrCreate(name, "Standard");
        material.color = color;
        material.mainTexture = tex;
        material.SetFloat("_Metallic", metallic);
        material.SetFloat("_Glossiness", smoothness);
        EditorUtility.SetDirty(material);
        return material;
    }

    private static Material GetOrCreateUnlit(string name, Texture2D tex)
    {
        var material = GetOrCreate(name, UniUnlitUtil.ShaderName);
        material.mainTexture = tex;
        material.color = Color.white;
        UniUnlitUtil.SetRenderMode(material, UniUnlitRenderMode.Cutout);
        UniUnlitUtil.SetCullMode(material, UniUnlitCullMode.Back);
        UniUnlitUtil.ValidateProperties(material, true);
        EditorUtility.SetDirty(material);
        return material;
    }

    private static Material GetOrCreate(string name, string shaderName)
    {
        var path = $"{MaterialFolder}/{name}.mat";
        var material = AssetDatabase.LoadAssetAtPath<Material>(path);
        var shader = Shader.Find(shaderName);
        if (shader == null) throw new Exception("シェーダーが見つかりません: " + shaderName);
        if (material == null)
        {
            material = new Material(shader) { name = name };
            AssetDatabase.CreateAsset(material, path);
        }
        else if (material.shader != shader)
        {
            material.shader = shader;
        }
        return material;
    }

    private static string ProjectDir() => Directory.GetParent(Application.dataPath).FullName;

    private static void EnsureFolder(string path)
    {
        if (AssetDatabase.IsValidFolder(path)) return;
        var parent = Path.GetDirectoryName(path).Replace('\\', '/');
        AssetDatabase.CreateFolder(parent, Path.GetFileName(path));
    }
}
