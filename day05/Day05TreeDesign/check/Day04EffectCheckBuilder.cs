using System;
using System.Collections.Generic;
using System.IO;
using Effekseer;
using TMPro;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using VCI;

/// <summary>
/// Day04EffectCheck（青い蝶のキラキラが VirtualCast で動くかを確かめる VCI）を組み立てて、.vci ファイルに書き出す。
/// 仕様：docs/specs/shared-tree.md「6回目：見た目を上げる」
///
/// 大きさのちがう蝶を3つ並べる（0.5倍・1倍・2倍）。
/// ピンクの箱を「使う」と3つとも出る。ミントの箱を「使う」と、速さが 1 → 0.5 → 0.25 → 2 倍と変わる。
///
/// コマンドから実行する：
///   Unity.exe -batchmode -quit -projectPath (このプロジェクト) -executeMethod Day04EffectCheckBuilder.BuildAndExport
/// Unity の画面からは、上のメニュー「Day04」→「キラキラを確かめるVCIを組み立てる」でも実行できる。
/// </summary>
public static class Day04EffectCheckBuilder
{
    private const string Folder = "Assets/Day04EffectCheck";
    private const string ScenePath = Folder + "/Day04EffectCheck.unity";
    private const string LuaPath = Folder + "/main.lua";
    private const string MaterialFolder = Folder + "/Materials";
    private const string EffectFolder = "Assets/Effects/ButterflyBlue";
    private const string OutputFileName = "Day04EffectCheck.vci";

    // 名前と大きさ（main.lua と同じにする）
    private static readonly (string name, float scale, float x)[] Emitters =
    {
        ("Butterfly05", 0.5f, -1.3f),
        ("Butterfly10", 1.0f, 0.0f),
        ("Butterfly20", 2.0f, 1.6f),
    };

    [MenuItem("Day04/キラキラを確かめるVCIを組み立てる")]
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

            Debug.Log($"[Day04EffectCheck] EXPORT OK: {outputPath} ({bytes.Length} bytes)");
        }
        catch (Exception e)
        {
            Debug.LogError("[Day04EffectCheck] EXPORT FAILED: " + e);
            if (Application.isBatchMode) EditorApplication.Exit(1);
            throw;
        }
    }

    private static GameObject BuildVci()
    {
        var root = new GameObject("Day04EffectCheck");
        var vciObject = root.AddComponent<VCIObject>();

        var luaAsset = AssetDatabase.LoadAssetAtPath<TextAsset>(LuaPath);
        if (luaAsset == null) throw new Exception("main.lua が読み込めません: " + LuaPath);

        vciObject.Meta = new VCIMeta
        {
            title = "Day04EffectCheck",
            author = "かみのそら",
            version = "0.3",
            description = "「みんなでそだつ木」のキラキラ（青い蝶）が動くかを確かめるためのVCIです。キラキラ：Effekseer / HATO（Effekseer 公式サンプル HATO-Springhascome）。",
            modelDataLicenseType = VciMetaLicenseType.CC0,
            scriptLicenseType = VciMetaLicenseType.CC0,
            // version 0.3：確かめ用として公開したので、オフにした（safety-rules.md「1-3」：公開時はオフがおすすめ）
            scriptEnableDebugging = false,
        };
        vciObject.Scripts = new List<VciScript> { new VciScript { name = "main", textAsset = luaAsset } };

        EnsureFolder(MaterialFolder);

        var effect = LoadEffect();
        Debug.Log($"[Day04EffectCheck] effect={effect.name} textures={effect.textureResources.Length} " +
                  $"models={effect.modelResources.Length} materials={effect.materialResources.Length} " +
                  $"sounds={effect.soundResources.Length} curves={effect.curveResources.Length} scale={effect.Scale}");

        var font = AssetDatabase.LoadAssetAtPath<TMP_FontAsset>("Assets/VirtualCastToolKit/Fonts/NotoSansCJK-Bold_SDF.asset");
        if (font == null) throw new Exception("フォント NotoSansCJK-Bold_SDF が読み込めません");

        foreach (var (name, scale, x) in Emitters)
        {
            var go = new GameObject(name);
            go.transform.SetParent(root.transform, false);
            go.transform.localPosition = new Vector3(x, 1.2f, 0f);
            go.transform.localScale = Vector3.one * scale;
            var emitter = go.AddComponent<EffekseerEmitter>();
            emitter.effectAsset = effect;
            emitter.playOnStart = false;
            emitter.isLooping = false;
            emitter.EmitterScale = EffekseerEmitterScale.Local; // 部品の大きさに合わせる

            AddLabel(root.transform, name + "Label", new Vector3(x, 0.55f, 0f), scale + " ばい", font, 0.6f);
        }

        AddLabel(root.transform, "SpeedLabel", new Vector3(0f, 0.35f, 0f), "はやさ 1 ばい", font, 0.6f);

        // ピンク＝3つとも出す。ミント＝速さを変える（main.lua の onUse と名前を合わせる）
        AddButton(root.transform, "PlayButton", new Vector3(-0.15f, 0.9f, 0f),
            GetOrCreateMaterial("PlayMaterial", new Color(1.00f, 0.70f, 0.85f)));
        AddButton(root.transform, "SpeedButton", new Vector3(0.15f, 0.9f, 0f),
            GetOrCreateMaterial("SpeedMaterial", new Color(0.60f, 0.95f, 0.80f)));

        return root;
    }

    // .efkefc を入れると、Effekseer の部品が同じフォルダに EffekseerEffectAsset を作る
    private static EffekseerEffectAsset LoadEffect()
    {
        foreach (var guid in AssetDatabase.FindAssets("t:EffekseerEffectAsset", new[] { EffectFolder }))
        {
            var asset = AssetDatabase.LoadAssetAtPath<EffekseerEffectAsset>(AssetDatabase.GUIDToAssetPath(guid));
            if (asset != null) return asset;
        }
        throw new Exception("エフェクトが読み込めません（Unity が .efkefc を読めなかった）: " + EffectFolder);
    }

    // 表と裏の2枚の文字。重なって見えないように、間にこい紺色の板をはさむ（version 0.2）。
    // 表の文字は板の手前、裏の文字は板の奥に、板から少し離して置く
    private static void AddLabel(Transform root, string name, Vector3 pos, string text, TMP_FontAsset font, float size)
    {
        var board = GameObject.CreatePrimitive(PrimitiveType.Cube);
        board.name = name + "Board";
        board.transform.SetParent(root, false);
        board.transform.localPosition = pos;
        board.transform.localScale = new Vector3(0.8f, 0.14f, 0.01f);
        UnityEngine.Object.DestroyImmediate(board.GetComponent<Collider>());
        board.GetComponent<MeshRenderer>().sharedMaterial =
            GetOrCreateMaterial("LabelBoardMaterial", new Color(0.12f, 0.16f, 0.26f));

        for (var side = 0; side < 2; side++)
        {
            var go = new GameObject(name + (side == 0 ? "Front" : "Back"));
            go.transform.SetParent(root, false);
            go.transform.localPosition = pos + new Vector3(0f, 0f, side == 0 ? -0.012f : 0.012f);
            go.transform.localRotation = Quaternion.Euler(0f, side * 180f, 0f);
            var rt = go.AddComponent<RectTransform>();
            var tmp = go.AddComponent<TextMeshPro>();
            tmp.font = font;
            tmp.text = text;
            tmp.fontSize = size;
            tmp.color = Color.white;
            tmp.textWrappingMode = TextWrappingModes.NoWrap;
            tmp.overflowMode = TextOverflowModes.Overflow;
            tmp.alignment = TextAlignmentOptions.Center;
            rt.sizeDelta = new Vector2(1.0f, 0.2f);
        }
    }

    // つかんで「使う」ボタンを押す、小さな箱（10cm）。手を離すとその場に浮かぶ
    private static void AddButton(Transform root, string name, Vector3 position, Material material)
    {
        var item = new GameObject(name);
        item.transform.SetParent(root, false);
        item.transform.localPosition = position;
        item.layer = LayerMask.NameToLayer("VCIPickUp");

        var rb = item.AddComponent<Rigidbody>();
        rb.useGravity = false;
        rb.isKinematic = true;

        var subItem = item.AddComponent<VCISubItem>();
        subItem.Grabbable = true;
        subItem.Scalable = false;
        subItem.Attractable = true;
        subItem.InitializeKey();

        var col = item.AddComponent<BoxCollider>();
        col.size = Vector3.one * 0.1f;

        var cube = GameObject.CreatePrimitive(PrimitiveType.Cube);
        cube.name = name + "Box";
        cube.transform.SetParent(item.transform, false);
        cube.transform.localScale = Vector3.one * 0.1f;
        UnityEngine.Object.DestroyImmediate(cube.GetComponent<Collider>());
        cube.GetComponent<MeshRenderer>().sharedMaterial = material;
    }

    private static Material GetOrCreateMaterial(string name, Color color)
    {
        var path = $"{MaterialFolder}/{name}.mat";
        var material = AssetDatabase.LoadAssetAtPath<Material>(path);
        if (material == null)
        {
            material = new Material(Shader.Find("Standard")) { name = name };
            AssetDatabase.CreateAsset(material, path);
        }
        material.color = color;
        material.SetFloat("_Glossiness", 0.5f);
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
