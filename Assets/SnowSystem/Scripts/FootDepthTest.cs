using System;
using System.Collections;
using System.Collections.Generic;
using Unity.Mathematics;
using UnityEngine;
using UnityEngine.Experimental.Rendering;
using UnityEngine.UI;

public class FootDepthTest : MonoBehaviour
{
    [Header("相机参数")]
    public Camera bottomUpCamera;
    public GameObject target;
    public float canvasSize;
    public int resolution;
    
    public float worldY;

    [Header("雪地参数")]
    public float fadeSpeed;
    public float bermsStrength;
    public float maxBermsHeight;
    
    
    [Header("材质和RT")]
    public Material accumulateMaterial;
    public Material BlurAndSubtractMaterial;
    public RenderTexture tempRT;
    public RenderTexture pingRT;
    public RenderTexture pongRT;
    public RenderTexture blurRT;
    public RenderTexture displayRT;
    
    [Header("Debug")]
    public RawImage debugUI;
    public Mesh debugPlane;
    private readonly int GlobalSnowTrackID = Shader.PropertyToID("_GlobalSnowTrack");

    
    //滑动窗口相关参数
    private float meterPerPixel;
    private Vector2Int prevCameraGrid;
    private readonly int SnowTrackAreaId = Shader.PropertyToID("_SnowTrackArea");
    
    
    // Start is called before the first frame update
    void Start()
    {
        //1.RT
        pingRT = CreatePersistRT(resolution);
        pongRT = CreatePersistRT(resolution);
        blurRT = CreatePersistRT(resolution);

        
        //2.滑动窗口相关参数
        meterPerPixel = canvasSize / resolution;
        
        
        //3.设置地底正交相机
        if (bottomUpCamera == null||tempRT == null) return;
        
        
        bottomUpCamera.targetTexture = tempRT;

        Vector3 targetPosition = target.transform.position;
        
        
        bottomUpCamera.orthographic = true;
        bottomUpCamera.orthographicSize = canvasSize / 2.0f;
        
        
        Vector2 position = new Vector2(targetPosition.x, targetPosition.z)/meterPerPixel;
        int  gridX = Mathf.RoundToInt(position.x);
        int gridZ = Mathf.RoundToInt(position.y);
        
        prevCameraGrid = new Vector2Int(gridX,gridZ);
        
        bottomUpCamera.transform.position = new Vector3(gridX*meterPerPixel,worldY,gridZ*meterPerPixel);
        bottomUpCamera.transform.rotation = Quaternion.Euler(-90f, 0f, 0f);

        bottomUpCamera.nearClipPlane = 0.1f;
        bottomUpCamera.farClipPlane = 40f;

        bottomUpCamera.clearFlags = CameraClearFlags.SolidColor;
        bottomUpCamera.backgroundColor = Color.black;
        bottomUpCamera.enabled = false;
      
        
        
    }



    
    RenderTexture CreatePersistRT(int res)
    {
        var rt = new RenderTexture(res, res, 0, RenderTextureFormat.ARGBHalf);
        
        rt.filterMode = FilterMode.Bilinear;
        rt.wrapMode = TextureWrapMode.Clamp;
        rt.Create();
        RenderTexture.active = rt;
        GL.Clear(true, true, Color.clear);
        RenderTexture.active = null;
        
        
        return rt;
    }
    
    
    
    // Update is called once per frame
    void Update()
    {
        
    }


    private void LateUpdate()
    {
        
        if (bottomUpCamera == null || accumulateMaterial == null) return;
        
        Vector3 targetPosition = target.transform.position;
        Vector2 position = new Vector2(targetPosition.x, targetPosition.z)/meterPerPixel;
        int  gridX = Mathf.RoundToInt(position.x);
        int gridZ = Mathf.RoundToInt(position.y);
        Vector2Int currCameraGrid = new Vector2Int(gridX,gridZ);
        
        bottomUpCamera.transform.position = new Vector3(currCameraGrid.x*meterPerPixel,worldY,currCameraGrid.y*meterPerPixel);

         
    
        bottomUpCamera.Render();
        
        //历史UV偏移量
        float U = (currCameraGrid.x - prevCameraGrid.x)/(float)resolution;
        float V = (currCameraGrid.y - prevCameraGrid.y)/(float)resolution;
        Vector2 deltaUV = new Vector2(U, V); 
        
        
        prevCameraGrid = currCameraGrid;
        
        //上传相机数据，用于SnowGround采样
        Vector4 snowTrackArea = new Vector4(currCameraGrid.x*meterPerPixel,currCameraGrid.y*meterPerPixel,canvasSize,1f/canvasSize);
        Shader.SetGlobalVector(SnowTrackAreaId,snowTrackArea);
        
        accumulateMaterial.SetVector("_DeltaUV", deltaUV);
        accumulateMaterial.SetTexture("_TempRT", tempRT);
        accumulateMaterial.SetFloat("_FadeAmount",fadeSpeed*Time.deltaTime);
        accumulateMaterial.SetFloat("_BermsStrength",bermsStrength);
        accumulateMaterial.SetFloat("_MaxBermsHeight",maxBermsHeight);
        Graphics.Blit(pingRT,pongRT,accumulateMaterial);
        
        var temp = pongRT;
        pongRT = pingRT;
        pingRT = temp; //保留原始积累深度结果
        
        
        Graphics.Blit(pingRT,blurRT, BlurAndSubtractMaterial, 0);
        Graphics.Blit(blurRT, pongRT, BlurAndSubtractMaterial, 1);
        
       
        


        
        if (debugUI != null)
        {
            debugUI.texture =  pongRT;
        }
        
        
        Shader.SetGlobalTexture(GlobalSnowTrackID, pongRT);
    }


    private void OnDestroy()
    {
        if(pingRT != null)pingRT.Release();
        if(pongRT != null)pongRT?.Release();
        if(blurRT != null)blurRT?.Release();
        
    }

    private void OnDrawGizmos()
    {
        Gizmos.DrawWireMesh(debugPlane,0,target.transform.position);
    }
}
