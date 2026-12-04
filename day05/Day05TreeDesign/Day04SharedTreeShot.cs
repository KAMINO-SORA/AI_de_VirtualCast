using System.IO;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;

/// <summary>
/// 組み立てた「みんなでそだつ木」を Unity の中で写真にして、Preview/unity_*.png に保存する（見た目の確認用。VCI には入らない）。
/// 段階5だけを見せ、実を枝先の下（main.lua の fruitSlots と同じ場所）に置いて撮る。シーンは保存しない。
///   Unity.exe -batchmode -quit -projectPath (このプロジェクト) -executeMethod Day04SharedTreeShot.Take
/// </summary>
public static class Day04SharedTreeShot
{
    [MenuItem("Day04/みんなでそだつ木の写真を撮る")]
    public static void Take()
    {
        EditorSceneManager.OpenScene("Assets/Day04SharedTree/Day04SharedTree.unity");
        for (var s = 1; s <= 4; s++) GameObject.Find("Stage" + s).SetActive(false);
        for (var i = 1; i <= 5; i++)
        {
            var k = i - 1;
            var theta = (72f * k + 10f) * Mathf.Deg2Rad;
            var reach = 0.85f + 0.05f * (k % 2) + 0.05f;
            GameObject.Find("Fruit" + i).transform.position =
                new Vector3(Mathf.Sin(theta) * reach, 1.85f + 0.04f * k - 0.42f, Mathf.Cos(theta) * reach);
        }
        var can = GameObject.Find("WateringCan");
        can.transform.localPosition = new Vector3(0.5f, 0.08f, 0.2f); // 組み立てたときと同じ場所

        var projectDir = Directory.GetParent(Application.dataPath).FullName;
        Shoot(new Vector3(3.4f, 1.9f, -5.8f), new Vector3(0.5f, 1.3f, 0f), 40f, Path.Combine(projectDir, "Preview", "unity_overview.png"));
        Shoot(new Vector3(0.75f, 0.3f, -0.45f), new Vector3(0.5f, 0.1f, 0.2f), 30f, Path.Combine(projectDir, "Preview", "unity_can.png"));
        // 熟した色を、写真のときだけ材料のコピーにかける（アセットは変えない）
        var ripe = new[] { new Color(1f, 0.55f, 0.7f), new Color(1f, 0.8f, 0.3f), new Color(0.85f, 0.88f, 0.92f), Color.white, new Color(0.5f, 0.7f, 1f) };
        for (var i = 1; i <= 5; i++)
        {
            var body = GameObject.Find("Fruit" + i).transform.Find("Gem" + i + "/Body").GetComponent<MeshRenderer>();
            var m = new Material(body.sharedMaterial);
            m.color = ripe[i - 1];
            if (i == 4) m.mainTextureOffset = new Vector2(0.5f, 0f);
            body.sharedMaterial = m;
            Debug.Log($"[Day04SharedTreeShot] Fruit{i} pos={body.transform.position} bounds={body.bounds} active={body.gameObject.activeInHierarchy} " +
                      $"enabled={body.enabled} scale={body.transform.lossyScale} mesh={body.GetComponent<MeshFilter>().sharedMesh?.vertexCount}");
        }
        for (var i = 1; i <= 2; i++)
        {
            var f = GameObject.Find("Fruit" + i).transform.position;
            var outDir = new Vector3(f.x, 0f, f.z).normalized;
            Shoot(f + outDir * 0.5f + new Vector3(0f, -0.1f, 0f), f, 30f, Path.Combine(projectDir, "Preview", "unity_fruit" + i + ".png"));
        }
        Shoot(new Vector3(1.6f, 0.9f, -2.6f), new Vector3(0f, 1.45f, 0f), 45f, Path.Combine(projectDir, "Preview", "unity_fruits_all.png"));
    }

    private static void Shoot(Vector3 from, Vector3 to, float fov, string path)
    {
        var go = new GameObject("ShotCamera");
        var cam = go.AddComponent<Camera>();
        cam.transform.position = from;
        cam.transform.LookAt(to);
        cam.fieldOfView = fov;
        cam.clearFlags = CameraClearFlags.SolidColor;
        cam.backgroundColor = new Color(0.08f, 0.14f, 0.2f);
        var rt = new RenderTexture(1600, 1000, 24);
        cam.targetTexture = rt;
        cam.Render();
        RenderTexture.active = rt;
        var tex = new Texture2D(rt.width, rt.height, TextureFormat.RGB24, false);
        tex.ReadPixels(new Rect(0, 0, rt.width, rt.height), 0, 0);
        tex.Apply();
        File.WriteAllBytes(path, tex.EncodeToPNG());
        RenderTexture.active = null;
        Object.DestroyImmediate(go);
        Debug.Log("[Day04SharedTreeShot] WROTE " + path);
    }
}
