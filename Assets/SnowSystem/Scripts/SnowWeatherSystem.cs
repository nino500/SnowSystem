using System;
using System.Collections;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.VFX;
public class SnowWeatherSystem : MonoBehaviour
{
    [Header("头顶相机记录高度图")]
    public Camera topDownCamera;
    public GameObject target;
    public float maxWorldY = 35f;
    public float minWordY = -5f;
    public RenderTexture heightRT;

    [Header("覆雪参数")] public float _GlobalSnowProgress = 0.4f;//全局雪进度

    public float maxSnowThickness = 0.5f;

    [Header("雪花粒子")] public VisualEffect vfx;
    public GameObject player;
    public float _Frequency;

//id转换
    //高度RT参数
   private readonly int snowWorldAreaId = Shader.PropertyToID("_SnowWorldArea");
   private readonly int topDownHeightRangeId = Shader.PropertyToID("_TopDownHeightRange");
   private readonly int TopDownHeightRTId = Shader.PropertyToID("_TopDownHeightRT");
   
   //雪地参数
   private readonly int GlobalSnowCoverageId = Shader.PropertyToID("_GlobalSnowCoverage");  
   private readonly int GlobalSnowThicknessId = Shader.PropertyToID("_GlobalSnowThickness");
    
   //vfx spawn center
   
   private readonly int SpawnCenterId = Shader.PropertyToID("_SpawnCenter");
   private readonly int SnowWindParamId = Shader.PropertyToID("_SnowWindParam");
    
   
    void Start()
    {
        Setup();
    }


    void Setup()
    {
        
        
        
        if (topDownCamera == null||heightRT == null) return;
        
        Vector3 targetPosition = target.transform.position;
        float GroundSize = target.GetComponent<MeshCollider>().bounds.size.x;
        
        topDownCamera.orthographic = true;
        topDownCamera.orthographicSize = GroundSize / 2.0f;


        topDownCamera.transform.position = new Vector3(targetPosition.x,maxWorldY,targetPosition.z);

        topDownCamera.transform.rotation = Quaternion.Euler(90f, 0f, 0f);
        
        topDownCamera.nearClipPlane = 0.1f;
        topDownCamera.farClipPlane = maxWorldY - minWordY;

        topDownCamera.clearFlags = CameraClearFlags.SolidColor;
        topDownCamera.backgroundColor = Color.black;
        
        
        Vector4 _SnowWorldArea = new Vector4(targetPosition.x,targetPosition.z,GroundSize,1f/GroundSize); //xy为场景中心位置， z为区域边长，w为1/边长
        Vector4 _TopDownHeightRange =  new Vector4(minWordY,maxWorldY-minWordY-0.1f,0.0f,0.0f);//相机深度范围.x为底面高度，y为总范围
        
 

        //上传全局参数
        Shader.SetGlobalVector(snowWorldAreaId,_SnowWorldArea);
        Shader.SetGlobalVector(topDownHeightRangeId,_TopDownHeightRange);
        Shader.SetGlobalTexture(TopDownHeightRTId,heightRT);
        
        
        vfx.SetVector4(snowWorldAreaId,_SnowWorldArea);
        vfx.SetVector4(topDownHeightRangeId,_TopDownHeightRange);
        vfx.SetTexture(TopDownHeightRTId,heightRT);
        
        topDownCamera.Render();
        topDownCamera.enabled = false;
    }

    void Update()
    {        
        
        float _GlobalSnowCoverage  = Mathf.Clamp01(_GlobalSnowProgress/0.4f);
        float SnowThicknessFactor = Mathf.Clamp01((_GlobalSnowProgress-0.4f)/0.6f);

        float epsThickness = _GlobalSnowCoverage * 0.1f;
        float thickness = SnowThicknessFactor * maxSnowThickness;
        Shader.SetGlobalFloat(GlobalSnowThicknessId,Mathf.Max(epsThickness,thickness));
        Shader.SetGlobalFloat(GlobalSnowCoverageId,_GlobalSnowCoverage);
        
        
        Vector3 position = player.transform.position;
        Vector3 offset = new Vector3(0f, 2f, 0f);
        Vector3 _SpawnCenter = position + offset;
        
        vfx.SetVector3(SpawnCenterId,_SpawnCenter);
        vfx.SetFloat(GlobalSnowThicknessId,Mathf.Max(epsThickness,thickness));

        Vector4 Force = new Vector4(Mathf.PerlinNoise(Time.time * _Frequency, 0),0.0f,0.0f,0.0f);
        vfx.SetVector4(SnowWindParamId,Force);
        

    }
}
