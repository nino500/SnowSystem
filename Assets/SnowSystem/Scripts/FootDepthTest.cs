using System;
using System.Collections;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Experimental.Rendering;
using UnityEngine.UI;

public class FootDepthTest : MonoBehaviour
{

    public Camera bottomUpCamera;
    public GameObject target;

    public float worldY;


    public float fadeSpeed;
    public float bermsStrength;
    public float maxBermsHeight;
    public Material accumulateMaterial;
    public Material BlurAndSubtractMaterial;
    
    
    public RenderTexture tempRT;
    public RenderTexture pingRT;
    public RenderTexture pongRT;
    public RenderTexture blurRT;
    
    public RawImage debugUI;
    
    private readonly int GlobalSnowTrackID = Shader.PropertyToID("_GlobalSnowTrack");
    
    // Start is called before the first frame update
    void Start()
    {
        //1.RT
        pingRT = CreatePersistRT(1024);
        pongRT = CreatePersistRT(1024);
        blurRT = CreatePersistRT(1024);
        
        
        //2.设置地底正交相机
        if (bottomUpCamera == null||tempRT == null) return;
        
        
        bottomUpCamera.targetTexture = tempRT;

        Vector3 targetPosition = target.transform.position;
        float GroundSize = target.GetComponent<MeshCollider>().bounds.size.x;
        
        bottomUpCamera.orthographic = true;
        bottomUpCamera.orthographicSize = GroundSize / 2.0f;


        bottomUpCamera.transform.position = new Vector3(targetPosition.x,worldY,targetPosition.z);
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
        return rt;
    }
    
    
    
    // Update is called once per frame
    void Update()
    {
        
    }


    private void LateUpdate()
    {
        
        if (bottomUpCamera == null || accumulateMaterial == null) return;
        
        bottomUpCamera.Render();
        
        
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
}
