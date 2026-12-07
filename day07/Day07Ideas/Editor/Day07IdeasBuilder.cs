using System;
using System.Collections.Generic;
using System.IO;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using VCI;

/// <summary>
/// Day07Ideas：アイデア9個を、1つずつ別の VCI に組み立てて、Output フォルダに .vci を書き出す。
/// 形は Unity の基本の形（箱・球・円柱）と色だけ。音は、ここで波を計算して WAV を作る。
///
/// コマンドから実行する：
///   Unity.exe -batchmode -quit -projectPath (このプロジェクト) -executeMethod Day07IdeasBuilder.BuildAll
/// Unity の画面からは、上のメニュー「Day07」→「9個とも組み立てて書き出す」でも実行できる。
/// </summary>
public static class Day07IdeasBuilder
{
    private const string BaseFolder = "Assets/Day07Ideas";
    private const string Author = "かみのそら";
    private const string Version = "0.1";

    // VR で試したあとに直したもの（ここにないものは Version のまま）
    private static readonly Dictionary<string, string> Versions = new Dictionary<string, string>
    {
        { "Day07ColorMemory", "0.2" },
        { "Day07BombPass", "0.2" },
        { "Day07Xylophone", "0.2" },
        { "Day07Tower", "0.2" },
        { "Day07WorldTarget", "0.2" },
        { "Day07WorldWeather", "0.2" },
    };

    // 今組み立てている VCI のフォルダ（マテリアル・音の置き場所に使う）
    private static string _folder;

    // 公開用で書き出すか（true：Script Enable Debugging をオフにして、Output_Public に出す）
    private static bool _public;

    /// <summary>
    /// 公開用：Script Enable Debugging をオフにして、Output_Public フォルダに書き出す（バージョンは同じ）。
    ///   Unity.exe -batchmode -quit -projectPath (このプロジェクト) -executeMethod Day07IdeasBuilder.BuildAllPublic
    /// </summary>
    [MenuItem("Day07/9個とも公開用に書き出す（Output_Public）")]
    public static void BuildAllPublic()
    {
        _public = true;
        try { BuildAll(); }
        finally { _public = false; }
    }

    [MenuItem("Day07/9個とも組み立てて書き出す")]
    public static void BuildAll()
    {
        var builds = new List<(string name, string title, string description, Action<Transform> build)>
        {
            ("Day07Balloon", "ふうせんポンポン", "ラケットで風船を打ち上げて、落とさずに何回続くかを数えます。横の柱が今の回数、白い板がいちばんの記録です。", BuildBalloon),
            ("Day07ColorMemory", "色おぼえ柱", "白い台を棒でさわるとスタート。4本の柱が光った順番に、柱を棒でさわります。正解すると1つずつ長くなります。", BuildColorMemory),
            ("Day07BombPass", "ばくだんパス", "ばくだんを持って「使う」とスタート。手渡しで回して、ポンとはじけたときに持っていた人の負けです。", BuildBombPass),
            ("Day07TogetherButton", "せーの！ボタン", "はなれた2つのボタンを、2人でいっしょに「使う」と、真ん中の玉が大きくなります。", BuildTogetherButton),
            ("Day07Xylophone", "ぽこぽこ木琴", "バチで8本の板をたたくと、ドレミファソラシドの音が鳴ります。音はみんなに聞こえます。", BuildXylophone),
            ("Day07Tower", "つみ箱タワー", "右の棚にある20個の箱を、台の上に積み上げます。横の柱が今の高さ、白い板がいちばんの記録です。", BuildTower),
            ("Day07WorldTarget", "世界の的当て", "球を的に投げます。的に5回当てたときの合計点が記録になり、ほかのルームの人も含めた上位5人の点が柱の高さで出ます（ルーム専用）。", BuildWorldTarget),
            ("Day07WorldWeather", "世界のお天気玉", "晴れ・くもり・雨のボタンから、今日の気分を1つ押します。玉の色は、いろんなルームで押された気分をまぜた色になります（ルーム専用）。", BuildWorldWeather),
            ("Day07WorldPost", "世界ポスト", "スタンプを「使う」と色が変わります。ポストの上の口に入れると、どこかのだれかが入れた色のスタンプが届きます（ルーム専用）。", BuildWorldPost),
        };

        var failed = new List<string>();
        foreach (var b in builds)
        {
            try
            {
                BuildAndExport(b.name, b.title, b.description, b.build);
            }
            catch (Exception e)
            {
                failed.Add(b.name);
                Debug.LogError($"[Day07] EXPORT FAILED {b.name}: {e}");
            }
        }

        if (failed.Count > 0)
        {
            Debug.LogError("[Day07] FAILED: " + string.Join(", ", failed));
            if (Application.isBatchMode) EditorApplication.Exit(1);
        }
        else
        {
            Debug.Log("[Day07] ALL EXPORT OK");
        }
    }

    private static void BuildAndExport(string name, string title, string description, Action<Transform> build)
    {
        AssetDatabase.Refresh();
        _folder = BaseFolder + "/" + name;
        EnsureFolder(_folder);
        EnsureFolder(_folder + "/Materials");
        EnsureFolder(_folder + "/Audio");

        var scene = EditorSceneManager.NewScene(NewSceneSetup.DefaultGameObjects, NewSceneMode.Single);

        var root = new GameObject(name);
        var vciObject = root.AddComponent<VCIObject>();
        var luaPath = _folder + "/main.lua";
        var luaAsset = AssetDatabase.LoadAssetAtPath<TextAsset>(luaPath);
        if (luaAsset == null) throw new Exception("main.lua が読み込めません: " + luaPath);

        vciObject.Meta = new VCIMeta
        {
            title = title,
            author = Author,
            version = Versions.TryGetValue(name, out var v) ? v : Version,
            description = description,
            modelDataLicenseType = VciMetaLicenseType.CC0,
            scriptLicenseType = VciMetaLicenseType.CC0,
            // 確かめる用はオン（エラーを ItemConsole で見られる）。公開用はオフ（safety-rules.md「VCIを作るときに使えること」9番）
            scriptEnableDebugging = !_public,
        };
        vciObject.Scripts = new List<VciScript> { new VciScript { name = "main", textAsset = luaAsset } };

        build(root.transform);

        EditorSceneManager.SaveScene(scene, _folder + "/" + name + ".unity");

        EditorVciValidator.ValidateVciRequirements(root);
        var bytes = VciEditorExporter.Export(root);
        var projectDir = Directory.GetParent(Application.dataPath).FullName;
        var outputDir = Path.Combine(projectDir, _public ? "Output_Public" : "Output");
        Directory.CreateDirectory(outputDir);
        var outputPath = Path.Combine(outputDir, name + ".vci");
        File.WriteAllBytes(outputPath, bytes);
        Debug.Log($"[Day07] EXPORT OK: {outputPath} ({bytes.Length} bytes)");
    }

    // ───────────────────────── 1. ふうせんポンポン ─────────────────────────
    private static void BuildBalloon(Transform root)
    {
        // 風船とラケットは Group Id を同じにして、ラケットを持った人が風船も動かす（所有権が一緒に動く）
        var balloon = AddSubItem(root, "Balloon", new Vector3(0f, 1.2f, 0.5f), kinematic: false, layer: "Default", groupId: 1);
        var rb = balloon.GetComponent<Rigidbody>();
        rb.mass = 0.1f;
        rb.linearDamping = 3f; // 空気の抵抗を大きくして、ゆっくり落ちるようにする
        AddVisual(balloon.transform, PrimitiveType.Sphere, "BalloonBody", Vector3.zero, Vector3.one * 0.3f, Mat("BalloonMat", new Color(1f, 0.6f, 0.72f)));
        balloon.AddComponent<SphereCollider>().radius = 0.15f;

        var paddle = AddSubItem(root, "Paddle", new Vector3(0.4f, 1.0f, 0.2f), kinematic: true, layer: "Default", groupId: 1);
        AddVisual(paddle.transform, PrimitiveType.Cube, "PaddleFace", new Vector3(0f, 0.12f, 0f), new Vector3(0.25f, 0.25f, 0.03f), Mat("PaddleMat", new Color(0.4f, 0.8f, 0.85f)));
        AddVisual(paddle.transform, PrimitiveType.Cylinder, "PaddleGrip", new Vector3(0f, -0.08f, 0f), new Vector3(0.035f, 0.08f, 0.035f), Mat("GripMat", new Color(0.95f, 0.95f, 0.9f)));
        var pc = paddle.AddComponent<BoxCollider>();
        pc.center = new Vector3(0f, 0.12f, 0f);
        pc.size = new Vector3(0.25f, 0.25f, 0.06f);

        // 回数の柱（1回 3cm）といちばんの記録の板
        var stand = AddEmpty(root, "Stand", new Vector3(-0.6f, 0f, 0.5f));
        AddVisual(stand, PrimitiveType.Cube, "StandBase", new Vector3(0f, 0.01f, 0f), new Vector3(0.2f, 0.02f, 0.2f), Mat("StandMat", new Color(0.3f, 0.32f, 0.38f)));
        AddBar(stand, "CountBar", new Vector3(0f, 0.02f, 0f), 0.06f, Mat("CountMat", new Color(1f, 0.85f, 0.4f)));
        AddVisual(stand, PrimitiveType.Cube, "BestMark", new Vector3(0f, 0.02f, 0f), new Vector3(0.14f, 0.008f, 0.14f), Mat("BestMat", Color.white));

        AddSound(stand, "PonSound", "pon", 0.3f, t => Tone(t, 700f, 900f, 0.3f, 0.09f));
        AddSound(stand, "MissSound", "miss", 0.5f, t => Tone(t, 260f, 170f, 0.5f, 0.18f));
    }

    // ───────────────────────── 2. 色おぼえ柱 ─────────────────────────
    private static void BuildColorMemory(Transform root)
    {
        var colors = new[]
        {
            new Color(1f, 0.55f, 0.6f), new Color(0.5f, 0.85f, 0.55f), new Color(0.5f, 0.7f, 1f), new Color(1f, 0.9f, 0.45f),
        };
        for (var i = 0; i < 4; i++)
        {
            // 柱そのものを「さわる場所」にする（棒が入ると onTriggerEnter が動く）
            var x = -0.45f + i * 0.3f;
            var pad = AddVisual(root, PrimitiveType.Cylinder, "Pad" + (i + 1), new Vector3(x, 0.5f, 0.6f), new Vector3(0.2f, 0.5f, 0.2f),
                Mat("PadMat" + (i + 1), new Color(colors[i].r * 0.45f, colors[i].g * 0.45f, colors[i].b * 0.45f)), keepCollider: true);
            pad.GetComponent<Collider>().isTrigger = true;
        }

        var start = AddVisual(root, PrimitiveType.Cube, "StartPad", new Vector3(0.75f, 0.5f, 0.6f), new Vector3(0.2f, 1.0f, 0.2f),
            Mat("StartMat", Color.white), keepCollider: true);
        start.GetComponent<Collider>().isTrigger = true;

        var stick = AddSubItem(root, "Stick", new Vector3(0f, 1.1f, 0.2f), kinematic: true, layer: "Default");
        AddVisual(stick.transform, PrimitiveType.Cylinder, "StickBody", Vector3.zero, new Vector3(0.03f, 0.2f, 0.03f), Mat("StickMat", new Color(0.95f, 0.95f, 0.9f)));
        AddVisual(stick.transform, PrimitiveType.Sphere, "StickTip", new Vector3(0f, 0.2f, 0f), Vector3.one * 0.06f, Mat("TipMat", new Color(0.75f, 0.6f, 1f)));
        var sc = stick.AddComponent<CapsuleCollider>();
        sc.radius = 0.03f;
        sc.height = 0.46f;

        // 何問目まで進んだかの柱（1つ 5cm）
        var stand = AddEmpty(root, "Stand", new Vector3(-0.8f, 0f, 0.6f));
        AddVisual(stand, PrimitiveType.Cube, "StandBase", new Vector3(0f, 0.01f, 0f), new Vector3(0.16f, 0.02f, 0.16f), Mat("StandMat", new Color(0.3f, 0.32f, 0.38f)));
        AddBar(stand, "LevelBar", new Vector3(0f, 0.02f, 0f), 0.06f, Mat("LevelMat", new Color(1f, 0.85f, 0.4f)));

        AddSound(root, "BeepSound", "beep", 0.4f, t => Tone(t, 660f, 660f, 0.4f, 0.15f));
        AddSound(root, "FailSound", "fail", 0.6f, t => Tone(t, 300f, 180f, 0.6f, 0.25f));
    }

    // ───────────────────────── 3. ばくだんパス ─────────────────────────
    private static void BuildBombPass(Transform root)
    {
        var bomb = AddSubItem(root, "Bomb", new Vector3(0f, 1.1f, 0.4f), kinematic: true, layer: "VCIPickUp");
        AddVisual(bomb.transform, PrimitiveType.Sphere, "BombBody", Vector3.zero, Vector3.one * 0.2f, Mat("BombMat", new Color(0.95f, 0.92f, 0.82f)));
        AddVisual(bomb.transform, PrimitiveType.Cylinder, "Fuse", new Vector3(0f, 0.11f, 0f), new Vector3(0.02f, 0.03f, 0.02f), Mat("FuseMat", new Color(0.45f, 0.35f, 0.3f)));
        bomb.AddComponent<SphereCollider>().radius = 0.1f;

        AddSound(bomb.transform, "PopSound", "pop", 0.5f, Pop);
        AddSound(bomb.transform, "StartSound", "pip", 0.15f, t => Tone(t, 1200f, 1200f, 0.15f, 0.05f));
    }

    // ───────────────────────── 4. せーの！ボタン ─────────────────────────
    private static void BuildTogetherButton(Transform root)
    {
        // 真ん中の玉（台の上）
        AddVisual(root, PrimitiveType.Cylinder, "OrbStand", new Vector3(0f, 0.45f, 0.8f), new Vector3(0.25f, 0.45f, 0.25f), Mat("StandMat", new Color(0.3f, 0.32f, 0.38f)));
        var orbRoot = AddEmpty(root, "OrbRoot", new Vector3(0f, 1.1f, 0.8f));
        AddVisual(orbRoot, PrimitiveType.Sphere, "Orb", Vector3.zero, Vector3.one * 0.15f, Mat("OrbMat", new Color(0.6f, 0.9f, 0.85f)));

        // 左右に 1m ずつはなしたボタン（つかんで「使う」）
        AddButton(root, "ButtonA", new Vector3(-1.0f, 1.0f, 0.8f), Mat("ButtonAMat", new Color(1f, 0.6f, 0.7f)));
        AddButton(root, "ButtonB", new Vector3(1.0f, 1.0f, 0.8f), Mat("ButtonBMat", new Color(0.55f, 0.7f, 1f)));

        AddSound(orbRoot, "ClickSound", "click", 0.08f, t => Tone(t, 1500f, 1500f, 0.08f, 0.02f));
        AddSound(orbRoot, "ChimeSound", "chime", 0.9f, Chime);
    }

    // ───────────────────────── 5. ぽこぽこ木琴 ─────────────────────────
    private static void BuildXylophone(Transform root)
    {
        // ドレミファソラシド（C5〜C6）
        var freqs = new[] { 523.25f, 587.33f, 659.25f, 698.46f, 783.99f, 880.00f, 987.77f, 1046.50f };
        AddVisual(root, PrimitiveType.Cube, "Frame", new Vector3(0f, 0.45f, 0.6f), new Vector3(1.0f, 0.9f, 0.3f), Mat("FrameMat", new Color(0.55f, 0.42f, 0.32f)));
        for (var i = 0; i < 8; i++)
        {
            var x = -0.42f + i * 0.12f;
            var length = 0.42f - i * 0.025f;
            var color = Color.HSVToRGB(i / 8f, 0.4f, 1f);
            var bar = AddVisual(root, PrimitiveType.Cube, "Bar" + (i + 1), new Vector3(x, 0.93f, 0.6f), new Vector3(0.1f, 0.04f, length),
                Mat("BarMat" + (i + 1), color), keepCollider: true);
            bar.GetComponent<Collider>().isTrigger = true;
            var f = freqs[i];
            AddSoundOn(bar, "note" + (i + 1), 0.9f, t => Bell(t, f, 0.9f));
        }

        AddMallet(root, "Mallet1", new Vector3(-0.2f, 1.1f, 0.3f), Mat("MalletMat1", new Color(1f, 0.6f, 0.7f)));
        AddMallet(root, "Mallet2", new Vector3(0.2f, 1.1f, 0.3f), Mat("MalletMat2", new Color(0.55f, 0.7f, 1f)));
    }

    private static void AddMallet(Transform root, string name, Vector3 pos, Material headMat)
    {
        var mallet = AddSubItem(root, name, pos, kinematic: true, layer: "Default");
        AddVisual(mallet.transform, PrimitiveType.Cylinder, name + "Handle", Vector3.zero, new Vector3(0.02f, 0.15f, 0.02f), Mat("HandleMat", new Color(0.95f, 0.95f, 0.9f)));
        AddVisual(mallet.transform, PrimitiveType.Sphere, name + "Head", new Vector3(0f, 0.17f, 0f), Vector3.one * 0.05f, headMat);
        // version 0.2：当たり判定をバチ全体にする（頭だけだと、たたき方が不自然だったため）。
        // 持ち手は細長いカプセル、頭は少し大きめの球
        var handle = mallet.AddComponent<CapsuleCollider>();
        handle.direction = 1; // y 方向にのびる
        handle.center = new Vector3(0f, 0.01f, 0f);
        handle.height = 0.34f;
        handle.radius = 0.02f;
        var head = mallet.AddComponent<SphereCollider>();
        head.center = new Vector3(0f, 0.17f, 0f);
        head.radius = 0.035f;
    }

    // ───────────────────────── 6. つみ箱タワー ─────────────────────────
    private const int TowerBoxCount = 20; // main.lua の BOX_COUNT と同じにする

    private static void BuildTower(Transform root)
    {
        // 台：上の面が高さ 0.05m
        AddVisual(root, PrimitiveType.Cube, "Base", new Vector3(0f, 0.025f, 0.8f), new Vector3(0.8f, 0.05f, 0.8f),
            Mat("BaseMat", new Color(0.3f, 0.32f, 0.38f)), keepCollider: true);
        // version 0.2：箱を 8個 → 20個にした。台はあけておき、右の棚に 2列×5行×2段 で置く
        AddVisual(root, PrimitiveType.Cube, "Shelf", new Vector3(0.85f, 0.025f, 0.91f), new Vector3(0.5f, 0.05f, 1.15f),
            Mat("ShelfMat", new Color(0.45f, 0.47f, 0.52f)), keepCollider: true);
        for (var i = 0; i < TowerBoxCount; i++)
        {
            var col = i % 2;
            var row = (i / 2) % 5;
            var layer = i / 10;
            var x = 0.74f + col * 0.22f;
            var z = 0.45f + row * 0.23f;
            var y = 0.151f + layer * 0.201f;
            var box = AddSubItem(root, "Box" + (i + 1), new Vector3(x, y, z), kinematic: false, layer: "Default");
            box.GetComponent<Rigidbody>().mass = 0.5f;
            AddVisual(box.transform, PrimitiveType.Cube, "Box" + (i + 1) + "Body", Vector3.zero, Vector3.one * 0.2f,
                Mat("BoxMat" + (i + 1), Color.HSVToRGB((i % 10) / 10f, 0.35f, 1f)));
            box.AddComponent<BoxCollider>().size = Vector3.one * 0.2f;
        }

        var stand = AddEmpty(root, "Stand", new Vector3(-0.7f, 0f, 0.8f));
        AddVisual(stand, PrimitiveType.Cube, "StandBase", new Vector3(0f, 0.025f, 0f), new Vector3(0.16f, 0.05f, 0.16f), Mat("StandMat", new Color(0.3f, 0.32f, 0.38f)));
        // 柱は台の上の面（0.05m）から、本当の高さと同じ長さでのびる
        AddBar(stand, "HeightBar", new Vector3(0f, 0.05f, 0f), 0.06f, Mat("HeightMat", new Color(1f, 0.85f, 0.4f)));
        AddVisual(stand, PrimitiveType.Cube, "BestMark", new Vector3(0f, 0.05f, 0f), new Vector3(0.14f, 0.008f, 0.14f), Mat("BestMat", Color.white));

        AddSound(stand, "ChimeSound", "chime", 0.9f, Chime);
    }

    // ───────────────────────── 7. 世界の的当て ─────────────────────────
    private static void BuildWorldTarget(Transform root)
    {
        // 的：2m 先（version 0.2：3m → 2m、直径 0.6m → 0.9m にして当てやすくした）。円柱を横に倒して、丸い面をこちらに向ける。点は中心からのきょりで決める（Lua）
        var target = AddEmpty(root, "TargetRoot", new Vector3(0f, 1.3f, 2.0f));
        var face = AddVisual(target, PrimitiveType.Cylinder, "Target", Vector3.zero, new Vector3(0.9f, 0.02f, 0.9f),
            Mat("TargetMat", Color.white), keepCollider: true);
        face.transform.localRotation = Quaternion.Euler(90f, 0f, 0f);
        // 円柱の当たり判定（カプセル）は、うすい円柱だと球になってしまうので、うすい箱にかえる
        UnityEngine.Object.DestroyImmediate(face.GetComponent<Collider>());
        face.AddComponent<BoxCollider>().size = new Vector3(1f, 2f, 1f);
        // 色の輪（見た目だけ。少しだけ手前に出す）
        AddRing(target, "Ring3", 0.57f, -0.022f, Mat("Ring3Mat", new Color(0.5f, 0.7f, 1f)));
        AddRing(target, "Ring5", 0.27f, -0.024f, Mat("Ring5Mat", new Color(1f, 0.55f, 0.6f)));
        AddVisual(root, PrimitiveType.Cylinder, "TargetPole", new Vector3(0f, 0.43f, 2.03f), new Vector3(0.05f, 0.43f, 0.05f), Mat("PoleMat", new Color(0.3f, 0.32f, 0.38f)));

        // 球をのせる台と、球の置き場所
        AddVisual(root, PrimitiveType.Cube, "Tray", new Vector3(0.5f, 0.85f, 0.3f), new Vector3(0.4f, 0.04f, 0.16f),
            Mat("TrayMat", new Color(0.3f, 0.32f, 0.38f)), keepCollider: true);
        AddVisual(root, PrimitiveType.Cube, "TrayLeg", new Vector3(0.5f, 0.42f, 0.3f), new Vector3(0.05f, 0.83f, 0.05f), Mat("TrayMat", new Color(0.3f, 0.32f, 0.38f)));
        for (var i = 0; i < 3; i++)
        {
            var home = new Vector3(0.38f + i * 0.12f, 0.93f, 0.3f);
            AddEmpty(root, "Home" + (i + 1), home);
            var ball = AddSubItem(root, "Ball" + (i + 1), home, kinematic: false, layer: "Default");
            ball.GetComponent<Rigidbody>().mass = 0.2f;
            AddVisual(ball.transform, PrimitiveType.Sphere, "Ball" + (i + 1) + "Body", Vector3.zero, Vector3.one * 0.08f, Mat("BallMat", new Color(1f, 0.85f, 0.4f)));
            ball.AddComponent<SphereCollider>().radius = 0.04f;
        }

        // 得点板（的の横）：当てた回数の玉5つ、今の点、じぶんの記録、上位5人
        var board = AddEmpty(root, "Board", new Vector3(1.2f, 0f, 2.0f));
        AddVisual(board, PrimitiveType.Cube, "BoardBase", new Vector3(0.35f, 0.01f, 0f), new Vector3(0.9f, 0.02f, 0.2f), Mat("BoardMat", new Color(0.3f, 0.32f, 0.38f)));
        for (var i = 0; i < 5; i++)
        {
            AddVisual(board, PrimitiveType.Sphere, "HitDot" + (i + 1), new Vector3(i * 0.12f, 1.9f, 0f), Vector3.one * 0.08f,
                Mat("HitDotMat" + (i + 1), new Color(0.4f, 0.4f, 0.4f)));
        }
        // 柱は 1点 = 6cm（25点で 1.5m）
        AddBar(board, "ScoreBar", new Vector3(0f, 0.02f, 0f), 0.08f, Mat("ScoreMat", new Color(1f, 0.85f, 0.4f)));
        AddBar(board, "MyBestBar", new Vector3(0.14f, 0.02f, 0f), 0.08f, Mat("MyBestMat", new Color(1f, 0.6f, 0.75f)));
        for (var i = 0; i < 5; i++)
        {
            AddBar(board, "TopBar" + (i + 1), new Vector3(0.3f + i * 0.1f, 0.02f, 0f), 0.06f, Mat("TopMat", new Color(0.6f, 0.85f, 1f)));
        }

        AddSound(target, "HitSound", "pon", 0.3f, t => Tone(t, 700f, 900f, 0.3f, 0.09f));
        AddSound(target, "ChimeSound", "chime", 0.9f, Chime);
    }

    private static void AddRing(Transform parent, string name, float diameter, float z, Material mat)
    {
        var ring = AddVisual(parent, PrimitiveType.Cylinder, name, new Vector3(0f, 0f, z), new Vector3(diameter, 0.002f, diameter), mat);
        ring.transform.localRotation = Quaternion.Euler(90f, 0f, 0f);
    }

    // ───────────────────────── 8. 世界のお天気玉 ─────────────────────────
    private static void BuildWorldWeather(Transform root)
    {
        AddVisual(root, PrimitiveType.Cylinder, "OrbStand", new Vector3(0f, 0.45f, 0.8f), new Vector3(0.25f, 0.45f, 0.25f), Mat("StandMat", new Color(0.3f, 0.32f, 0.38f)));
        AddVisual(root, PrimitiveType.Sphere, "Orb", new Vector3(0f, 1.15f, 0.8f), Vector3.one * 0.4f, Mat("OrbMat", new Color(0.6f, 0.6f, 0.6f)));

        // 気分の割合の柱（晴れ・くもり・雨）
        var bars = AddEmpty(root, "Bars", new Vector3(0.4f, 0f, 0.8f));
        AddVisual(bars, PrimitiveType.Cube, "BarsBase", new Vector3(0.1f, 0.01f, 0f), new Vector3(0.3f, 0.02f, 0.12f), Mat("StandMat", new Color(0.3f, 0.32f, 0.38f)));
        AddBar(bars, "SunBar", new Vector3(0f, 0.02f, 0f), 0.06f, Mat("SunBarMat", new Color(1f, 0.85f, 0.4f)));
        AddBar(bars, "CloudBar", new Vector3(0.1f, 0.02f, 0f), 0.06f, Mat("CloudBarMat", new Color(0.85f, 0.87f, 0.9f)));
        AddBar(bars, "RainBar", new Vector3(0.2f, 0.02f, 0f), 0.06f, Mat("RainBarMat", new Color(0.45f, 0.6f, 1f)));

        // ボタン（つかんで「使う」）。晴れ＝黄色い球、くもり＝白い箱、雨＝青い円柱
        AddButton(root, "SunButton", new Vector3(-0.3f, 1.0f, 0.3f), Mat("SunMat", new Color(1f, 0.85f, 0.4f)), PrimitiveType.Sphere);
        AddButton(root, "CloudButton", new Vector3(0f, 1.0f, 0.3f), Mat("CloudMat", new Color(0.85f, 0.87f, 0.9f)), PrimitiveType.Cube);
        AddButton(root, "RainButton", new Vector3(0.3f, 1.0f, 0.3f), Mat("RainMat", new Color(0.45f, 0.6f, 1f)), PrimitiveType.Cylinder);

        AddSound(root, "PipSound", "pip", 0.15f, t => Tone(t, 1200f, 1200f, 0.15f, 0.05f));
    }

    // ───────────────────────── 9. 世界ポスト ─────────────────────────
    private static void BuildWorldPost(Transform root)
    {
        var postColor = Mat("PostMat", new Color(1f, 0.55f, 0.55f));
        AddVisual(root, PrimitiveType.Cylinder, "PostLeg", new Vector3(0f, 0.35f, 0.8f), new Vector3(0.12f, 0.35f, 0.12f), postColor);
        AddVisual(root, PrimitiveType.Cube, "PostBody", new Vector3(0f, 0.95f, 0.8f), new Vector3(0.35f, 0.5f, 0.3f), postColor, keepCollider: true);
        // 上の口：さわると「入れた」になる（見た目は黒いすき間）
        var slot = AddVisual(root, PrimitiveType.Cube, "Slot", new Vector3(0f, 1.22f, 0.8f), new Vector3(0.22f, 0.04f, 0.06f),
            Mat("SlotMat", new Color(0.1f, 0.1f, 0.12f)), keepCollider: true);
        var slotCol = (BoxCollider)slot.GetComponent<Collider>();
        slotCol.isTrigger = true;
        slotCol.size = new Vector3(1.2f, 3f, 2f); // 少し広めにして、入れやすくする

        // 届いたスタンプをのせる台と、届いたスタンプ（見た目だけ）
        AddVisual(root, PrimitiveType.Cube, "ReceiveTray", new Vector3(0f, 0.78f, 0.6f), new Vector3(0.3f, 0.02f, 0.14f), Mat("TrayMat", new Color(0.95f, 0.95f, 0.9f)));
        AddVisual(root, PrimitiveType.Cube, "Received", new Vector3(0f, 0.83f, 0.6f), Vector3.one * 0.08f, Mat("ReceivedMat", new Color(0.5f, 0.5f, 0.5f)));
        // 状態のランプ（灰＝まだ、黄＝届くのを待っている、緑＝届いた）
        AddVisual(root, PrimitiveType.Sphere, "Lamp", new Vector3(0.12f, 1.12f, 0.64f), Vector3.one * 0.06f, Mat("LampMat", new Color(0.55f, 0.55f, 0.55f)));

        AddEmpty(root, "StampHome", new Vector3(-0.35f, 1.0f, 0.4f));
        var stamp = AddSubItem(root, "Stamp", new Vector3(-0.35f, 1.0f, 0.4f), kinematic: true, layer: "Default");
        AddVisual(stamp.transform, PrimitiveType.Cube, "StampBody", Vector3.zero, Vector3.one * 0.08f, Mat("StampMat", new Color(1f, 0.55f, 0.65f)));
        stamp.AddComponent<BoxCollider>().size = Vector3.one * 0.08f;

        AddSound(root, "PipSound", "pip", 0.15f, t => Tone(t, 1200f, 1200f, 0.15f, 0.05f));
        AddSound(root, "ChimeSound", "chime", 0.9f, Chime);
    }

    // ───────────────────────── 組み立ての道具 ─────────────────────────

    private static Transform AddEmpty(Transform parent, string name, Vector3 pos)
    {
        var go = new GameObject(name);
        go.transform.SetParent(parent, false);
        go.transform.localPosition = pos;
        return go.transform;
    }

    // 基本の形を置く。keepCollider = false のときは当たり判定を消す（見た目だけ）
    private static GameObject AddVisual(Transform parent, PrimitiveType type, string name, Vector3 pos, Vector3 scale, Material mat, bool keepCollider = false)
    {
        var part = GameObject.CreatePrimitive(type);
        part.name = name;
        part.transform.SetParent(parent, false);
        part.transform.localPosition = pos;
        part.transform.localScale = scale;
        if (!keepCollider) UnityEngine.Object.DestroyImmediate(part.GetComponent<Collider>());
        part.GetComponent<MeshRenderer>().sharedMaterial = mat;
        return part;
    }

    // のびる柱：(name) の大きさ y を Lua で変えると、下の端から上へのびる。
    // 中の箱は (name) の中で 0.5 上にずらしてあるので、(name) の大きさ y = 柱の長さ（m）になる
    private static void AddBar(Transform parent, string name, Vector3 pos, float width, Material mat)
    {
        var pivot = AddEmpty(parent, name, pos);
        pivot.localScale = new Vector3(width, 0.01f, width); // 大きさ0にはしない（vci-knowledge.md「4. 注意」）
        AddVisual(pivot, PrimitiveType.Cube, name + "Body", new Vector3(0f, 0.5f, 0f), Vector3.one, mat);
    }

    // SubItem（つかめる部品）。kinematic = true のときは、手をはなすとその場に浮かぶ
    private static GameObject AddSubItem(Transform parent, string name, Vector3 pos, bool kinematic, string layer, int groupId = 0)
    {
        var item = new GameObject(name);
        item.transform.SetParent(parent, false);
        item.transform.localPosition = pos;
        var layerIndex = LayerMask.NameToLayer(layer);
        item.layer = layerIndex >= 0 ? layerIndex : 0;

        var rb = item.AddComponent<Rigidbody>();
        rb.useGravity = !kinematic;
        rb.isKinematic = kinematic;
        rb.interpolation = RigidbodyInterpolation.Interpolate;

        var subItem = item.AddComponent<VCISubItem>();
        subItem.Grabbable = true;
        subItem.Scalable = false;
        subItem.Attractable = true;
        subItem.GroupId = groupId;
        subItem.InitializeKey();
        return item;
    }

    // つかんで「使う」ボタン（10cm）。手をはなすとその場に浮かぶ。アバターとは当たらない
    private static void AddButton(Transform parent, string name, Vector3 pos, Material mat, PrimitiveType shape = PrimitiveType.Cube)
    {
        var item = AddSubItem(parent, name, pos, kinematic: true, layer: "VCIPickUp");
        var size = shape == PrimitiveType.Cylinder ? new Vector3(0.1f, 0.05f, 0.1f) : Vector3.one * 0.1f;
        AddVisual(item.transform, shape, name + "Body", Vector3.zero, size, mat);
        item.AddComponent<BoxCollider>().size = Vector3.one * 0.1f;
    }

    private static Material Mat(string name, Color color)
    {
        var path = $"{_folder}/Materials/{name}.mat";
        var material = AssetDatabase.LoadAssetAtPath<Material>(path);
        if (material == null)
        {
            material = new Material(Shader.Find("Standard")) { name = name };
            AssetDatabase.CreateAsset(material, path);
        }
        material.color = color;
        material.SetFloat("_Glossiness", 0.4f);
        EditorUtility.SetDirty(material);
        AssetDatabase.SaveAssets();
        return material;
    }

    private static void EnsureFolder(string path)
    {
        if (AssetDatabase.IsValidFolder(path)) return;
        var parent = Path.GetDirectoryName(path).Replace('\\', '/');
        EnsureFolder(parent);
        AssetDatabase.CreateFolder(parent, Path.GetFileName(path));
    }

    // ───────────────────────── 音 ─────────────────────────

    // 音を鳴らすための空の部品を作り、AudioSource をつける
    private static void AddSound(Transform parent, string objectName, string clipName, float seconds, Func<float, float> wave)
    {
        var go = new GameObject(objectName);
        go.transform.SetParent(parent, false);
        AddSoundOn(go, clipName, seconds, wave);
    }

    private static void AddSoundOn(GameObject go, string clipName, float seconds, Func<float, float> wave)
    {
        var path = $"{_folder}/Audio/{clipName}.wav";
        WriteWav(path, seconds, wave);
        AssetDatabase.ImportAsset(path, ImportAssetOptions.ForceUpdate);
        var clip = AssetDatabase.LoadAssetAtPath<AudioClip>(path);
        if (clip == null) throw new Exception("音のファイルが読み込めません: " + path);

        var source = go.AddComponent<AudioSource>();
        source.clip = clip;
        source.playOnAwake = false; // 読み込んだときには鳴らさない
        source.loop = false;        // 鳴り続けない
        source.spatialBlend = 1f;   // 近くで聞こえ、遠くでは小さくなる
        source.minDistance = 1.5f;
        source.maxDistance = 15f;
    }

    // 高さが from から to へ変わる、すぐ消える音
    private static float Tone(float t, float from, float to, float seconds, float decay)
    {
        var k = Mathf.Clamp01(t / seconds);
        var freq = Mathf.Lerp(from, to, k);
        // 高さが変わる音は、位相をつなげるために平均の高さで近似する
        var phase = 2f * Mathf.PI * (from * t + (to - from) * t * k * 0.5f);
        return Mathf.Sin(phase) * Mathf.Exp(-t / decay) * (freq > 0 ? 1f : 0f);
    }

    // 木琴の音：基本の音＋少しだけ高い響き
    private static float Bell(float t, float freq, float seconds)
    {
        var v = Mathf.Sin(2f * Mathf.PI * freq * t) + 0.2f * Mathf.Sin(2f * Mathf.PI * freq * 4f * t) * Mathf.Exp(-t / 0.05f);
        return v * Mathf.Exp(-t / 0.3f);
    }

    // ド→ソの「ポロン」
    private static float Chime(float t)
    {
        var v = 0f;
        foreach (var n in new[] { (f: 1046.5f, s: 0f), (f: 1568f, s: 0.09f) })
        {
            var lt = t - n.s;
            if (lt < 0f) continue;
            v += Mathf.Sin(2f * Mathf.PI * n.f * lt) * Mathf.Exp(-lt / 0.22f);
        }
        return v * 0.7f;
    }

    // 「ポン」：低い音と、小さなザッという音
    private static readonly System.Random NoiseRandom = new System.Random(7);
    private static float Pop(float t)
    {
        var low = Mathf.Sin(2f * Mathf.PI * Mathf.Lerp(180f, 70f, Mathf.Clamp01(t / 0.2f)) * t) * Mathf.Exp(-t / 0.1f);
        var noise = ((float)NoiseRandom.NextDouble() * 2f - 1f) * Mathf.Exp(-t / 0.04f);
        return low * 0.8f + noise * 0.5f;
    }

    // 44100Hz・16bit・モノラルの WAV を書く（vci-knowledge.md「3-3. 音をつける」）。音量は小さめ
    private static void WriteWav(string assetPath, float seconds, Func<float, float> wave)
    {
        const int sampleRate = 44100;
        var count = (int)(sampleRate * seconds);
        var samples = new short[count];
        for (var i = 0; i < count; i++)
        {
            var t = i / (float)sampleRate;
            var attack = Mathf.Clamp01(t / 0.004f);              // 鳴り始めのプチッを防ぐ
            var tail = Mathf.Clamp01((seconds - t) / 0.03f);      // 終わりで静かに 0 にする
            var v = wave(t) * attack * tail * 0.3f;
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
            w.Write(16);
            w.Write((short)1);          // PCM
            w.Write((short)1);          // モノラル
            w.Write(sampleRate);
            w.Write(sampleRate * 2);    // 1秒あたりのバイト数
            w.Write((short)2);          // 1サンプルのバイト数
            w.Write((short)16);         // ビット深度
            w.Write(System.Text.Encoding.ASCII.GetBytes("data"));
            w.Write(dataBytes);
            foreach (var s in samples) w.Write(s);
        }
    }
}
