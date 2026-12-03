using System;
using System.Collections.Generic;
using System.IO;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using VCI;

/// <summary>
/// Day04Check（「みんなでそだつ木」を作る前に確かめる VCI）を組み立てて、.vci ファイルに書き出す。
/// 仕様：docs/specs/shared-tree.md「5-4. 作る前に確かめること」「0回目」
///
/// コマンドから実行する：
///   Unity.exe -batchmode -quit -projectPath (このプロジェクト) -executeMethod Day04CheckBuilder.BuildAndExport
/// Unity の画面からは、上のメニュー「Day04」→「確かめるVCIを組み立てる」でも実行できる。
/// </summary>
public static class Day04CheckBuilder
{
    private const string Folder = "Assets/Day04Check";
    private const string ScenePath = Folder + "/Day04Check.unity";
    private const string LuaPath = Folder + "/main.lua";
    private const string MaterialFolder = Folder + "/Materials";
    private const string OutputFileName = "Day04Check.vci";

    [MenuItem("Day04/確かめるVCIを組み立てる")]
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

            Debug.Log($"[Day04Check] EXPORT OK: {outputPath} ({bytes.Length} bytes)");
        }
        catch (Exception e)
        {
            Debug.LogError("[Day04Check] EXPORT FAILED: " + e);
            if (Application.isBatchMode) EditorApplication.Exit(1);
            throw;
        }
    }

    private static GameObject BuildVci()
    {
        var root = new GameObject("Day04Check");
        var vciObject = root.AddComponent<VCIObject>();

        var luaAsset = AssetDatabase.LoadAssetAtPath<TextAsset>(LuaPath);
        if (luaAsset == null) throw new Exception("main.lua が読み込めません: " + LuaPath);

        vciObject.Meta = new VCIMeta
        {
            title = "Day04Check",
            author = "かみのそら",
            version = "0.2",
            description = "「みんなでそだつ木」を作る前に、保存のしくみなどを確かめるためのVCIです。結果は板のランプの色で見せます。",
            modelDataLicenseType = VciMetaLicenseType.CC0,
            scriptLicenseType = VciMetaLicenseType.CC0,
            // 結果を ItemConsole で見るために、確かめる VCI ではオンにする（公開する本体ではオフにする）
            scriptEnableDebugging = true,
        };
        vciObject.Scripts = new List<VciScript>
        {
            new VciScript { name = "main", textAsset = luaAsset },
        };

        EnsureFolder(MaterialFolder);
        BuildLampBoard(root.transform);

        // ピンク＝保存してまとめて読む、ラベンダー＝消す（main.lua の onUse と名前を合わせる）。
        // ランプの色（灰・黄・緑・赤）とまぎれないように、ちがう色にする
        AddButton(root.transform, "CheckWrite", new Vector3(-0.15f, 1.0f, 0f),
            GetOrCreateMaterial("WriteMaterial", new Color(1.00f, 0.70f, 0.85f)));
        AddButton(root.transform, "CheckClear", new Vector3(0.15f, 1.0f, 0f),
            GetOrCreateMaterial("ClearMaterial", new Color(0.75f, 0.68f, 1.00f)));
        // 水色＝「これは私が置いた」と名乗る（ランプ7〜9で、名乗りが残るかを見る）
        AddButton(root.transform, "CheckMark", new Vector3(0.45f, 1.0f, 0f),
            GetOrCreateMaterial("MarkMaterial", new Color(0.55f, 0.85f, 1.00f)));

        return root;
    }

    // ランプの数（main.lua のランプ 1〜9 と同じにする）
    private const int LampCount = 9;

    // 板の上に、左から 1〜6 のランプを並べる。ランプの下に、番号の数だけ白い点をつける。
    // 板はうすくして、ランプと点が板の表からも裏からも見えるようにする
    private static void BuildLampBoard(Transform root)
    {
        var boardMat = GetOrCreateMaterial("BoardMaterial", new Color(0.25f, 0.28f, 0.35f));
        var dotMat = GetOrCreateMaterial("DotMaterial", Color.white);

        var board = new GameObject("LampBoard");
        board.transform.SetParent(root, false);
        board.transform.localPosition = new Vector3(0f, 1.3f, 0f);
        AddPart(board.transform, PrimitiveType.Cube, "Board", new Vector3(0f, -0.05f, 0f), new Vector3(1.27f, 0.4f, 0.01f), boardMat);

        for (var n = 1; n <= LampCount; n++)
        {
            var x = -0.56f + (n - 1) * 0.14f;
            // ランプは最初は灰色（main.lua でも、読み込まれたときに灰色にする）
            var lampMat = GetOrCreateMaterial("Lamp" + n + "Material", new Color(0.55f, 0.55f, 0.55f));
            AddPart(board.transform, PrimitiveType.Sphere, "Lamp" + n, new Vector3(x, 0.05f, 0f), Vector3.one * 0.09f, lampMat);

            // 番号の点：2列で、下から積む（例：5 は 2+2+1）
            for (var d = 0; d < n; d++)
            {
                var dx = (d % 2 == 0 ? -0.015f : 0.015f);
                if (n % 2 == 1 && d == n - 1) dx = 0f; // 奇数の最後の1個は真ん中
                var dy = -0.07f - (d / 2) * 0.03f;
                AddPart(board.transform, PrimitiveType.Sphere, "Lamp" + n + "Dot" + (d + 1),
                    new Vector3(x + dx, dy, 0f), Vector3.one * 0.02f, dotMat);
            }
        }
    }

    private static GameObject AddPart(Transform parent, PrimitiveType type, string name,
        Vector3 position, Vector3 scale, Material material)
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

    // つかんで「使う」ボタンを押す、小さな箱（10cm）。手を離すとその場に浮かぶ
    private static void AddButton(Transform root, string name, Vector3 position, Material material)
    {
        var item = new GameObject(name);
        item.transform.SetParent(root, false);
        item.transform.localPosition = position;
        item.layer = LayerMask.NameToLayer("VCIPickUp"); // アバターとは当たらない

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
