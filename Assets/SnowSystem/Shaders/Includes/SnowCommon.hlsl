#ifndef SNOW_COMMON_INCLUDED 
#define SNOW_COMMON_INCLUDED

//本库主要给雪地系统提供全局参数和对应方法



//TD 正交相机渲染高度图
TEXTURE2D(_TopDownHeightRT);
SAMPLER(sampler_TopDownHeightRT);

//v0.3 BT 正交相机渲染脚底深度图
TEXTURE2D(_GlobalSnowTrack);
SAMPLER(sampler_GlobalSnowTrack);

float4 _GlobalSnowTrack_TexelSize; 
float4 _SnowWorldArea; //xy为场景中心位置， z为区域边长，w为1/边长
float4 _TopDownHeightRange;//相机深度范围x为底面高度，y为总范围
float _GlobalSnowThickness;//全局雪厚度
float _GlobalSnowCoverage;  // [v0.2 新增] 全局铺开率 (0~1)


float4 _SnowTrackArea; //滑动窗口中心位置，z为边长，w为1/边长

//-----------------------------------------1.通用工具函数-----------------------------------------
//v0.5 World->uv 归一化映射复用
bool TryWorldToUV(float3 basePosWS,out float2 uv)
{
    //1.
    //世界坐标映射到uv范围
    //雪地的位置由transform中心决定，所以这里的算的相对位置也是相对中心的
    //uv范围也要补偿成中心，所以加0.5
     uv = (basePosWS.xz - _SnowWorldArea.xy)*_SnowWorldArea.w+0.5;
    return (uv.x >= 0.0&&uv.x < 1.0&&uv.y >= 0.0&&uv.y < 1.0);
}


//v2.0 Texel-Snapping
bool TryWorldToTrackUV(float3 basePosWS, out float2 uv)
{
    //世界坐标映射到相机的uv范围，超出范围的截断
    uv = (basePosWS.xz - _SnowTrackArea.xy)*_SnowTrackArea.w+0.5;
   return (uv.x >= 0.0&&uv.x < 1.0&&uv.y >= 0.0&&uv.y < 1.0);
}



float GetTrackEdgeFade(float2 uv)
{
    float sdf =  distance(uv,float2(0.5,0.5));
    float Fade = 1 - smoothstep(0.42,0.49,sdf);
    return Fade;
}





//v0.5 获取世界高度
float SampleTopDownY(float2 uv)
{
    //在高度图中取出归一化高度，还原成真实世界高度Y
    float normalHeight = SAMPLE_TEXTURE2D_LOD(_TopDownHeightRT,sampler_TopDownHeightRT,uv,0).r;
    float topY = normalHeight*_TopDownHeightRange.y + _TopDownHeightRange.x;
    return topY;
}




//v0.1计算当前位置是否露天
float GetSkyOcclusion(float3 basePosWS)
{
    
    //1.world -> uv 归一化映射
    float2 uv;
    if (!TryWorldToUV(basePosWS,uv))return 1.0;
    
    //2.采样高度
    float topY = SampleTopDownY(uv);
    
    //3.
    //类shadodwmap方式，判断是否遮挡
    //给了一个容忍范围，在-0.45以下判断为被遮挡
    return smoothstep(topY-0.45,topY-0.15,basePosWS.y);

}

//v0.2 斜坡阈值遮罩，Shading和Vertex Offset都要用
float GetSnowSlopeMask(float3 normalWS,float threshold,float smoothness)
{
    return smoothstep(threshold-smoothness,threshold+smoothness,normalWS.y);
    
}


//v0.2 最终覆雪遮罩，综合遮蔽和坡度阈值
float GetSnowMask(float3 basePosWS,float3 normalWS,float slopeThreshold,float slopeSmoothness)
{
        float sky = GetSkyOcclusion(basePosWS);
        float slope = GetSnowSlopeMask(normalWS,slopeThreshold,slopeSmoothness);
    return sky*slope;
}


//统一使用UV采样入口
float4 SampleSnowTrack(float2 uv)
{
    return SAMPLE_TEXTURE2D_LOD(_GlobalSnowTrack,sampler_GlobalSnowTrack,uv,0);
}

//函数重载，给外界basePosWS接口，比如SnowShading模块

float4 SampleSnowTrack(float3 basePosWS)
{
    float2 uv;
    if (!TryWorldToTrackUV(basePosWS,uv))return 0.0; //v2.0修改成滑动窗口
    return SampleSnowTrack(uv)*GetTrackEdgeFade(uv);
}


//----------------------------------------2.雪地高度获取入口---------------------------


//v0.3 采样雪地轨迹图
//v0.4 新增berms通道
//v0.5 升级成计算最终雪高，给顶点偏移和法线复用。统一使用UV采样，方便基于TexelSize偏移。

//v2.0 基于模糊算法，计算归一化卷积作为berms参数
float GetSnowHeightByUV(float2 uv, float baseSnowHeight) //在覆雪基础上凹陷和边缘堆积
{
    //v2.0 snow-snapping fade
    float Fade = GetTrackEdgeFade(uv);
    if (Fade < 0.001) return baseSnowHeight;
    
    float4 snowTrack = SampleSnowTrack(uv);
    
    half blur_depth = snowTrack.r;
    half blur_depth_sdf = snowTrack.g;
    
    float avgNearDepth = blur_depth/max(blur_depth_sdf,0.05); //0.05防除0
    
    float bermsTerm = smoothstep(0.02,0.20,blur_depth_sdf)*(1.0-smoothstep(0.20,0.45,blur_depth_sdf));
    //v0.5 berms
    float berms = min(avgNearDepth*0.35,0.04)*bermsTerm*saturate(baseSnowHeight/0.1); //mask筛选，保证无雪的地方没有隆起
    
    
    
    //v0.5 depression
    float depression = avgNearDepth*smoothstep(0.28,0.82,blur_depth_sdf);
    
  
    
    return max(0.0,baseSnowHeight-depression*Fade) + berms*Fade;
    
}



//v0.2 顶点偏移接口：在覆雪遮罩下，根据全局雪厚度偏移顶点。
//条件编译。
//主相机和阴影相机都要使用
float GetSnowVertexOffset(float3 basePosWS,float3 normalWS,float slopeThreshold,float slopeSmoothness)
{
    
    #if defined(_ENABLE_VERTEX_SNOW)
    float snowMask = GetSnowMask(basePosWS,normalWS,slopeThreshold,slopeSmoothness);
    float baseSnowHeight =  _GlobalSnowThickness*snowMask;
    float2 uv;
    if (!TryWorldToTrackUV(basePosWS,uv))return baseSnowHeight;
    
    return GetSnowHeightByUV(uv,baseSnowHeight);
    #else
        return 0.0;
    #endif
    
}


//----------------------------------------3.重建法线--------------------
//v0.5 法线重建:需要区分物体（是否进行顶点偏移）
float3 GetReconstructedSnowNormal(float3 basePosWS,float3 normalWS,float slopeThreshold,
    float slopeSmoothness,float normalStrength)
{    
    float2 uv;
    float3 originalNormal = normalWS;
    if (!TryWorldToTrackUV(basePosWS,uv)) return originalNormal; 
        
    float snowMask = GetSnowMask(basePosWS,normalWS,slopeThreshold,slopeSmoothness);
    
    
    #if defined(_ENABLE_VERTEX_SNOW)
    float baseSnowHeight =  _GlobalSnowThickness*snowMask;
    #else
    float baseSnowHeight = min(0.025,_GlobalSnowCoverage*0.025)*snowMask; //根据进度给硬表面物体一个虚拟雪厚
    #endif
    if (baseSnowHeight < 0.001) return  originalNormal;
    
    
    
    float2 texelSize = _GlobalSnowTrack_TexelSize.x>0.0?_GlobalSnowTrack_TexelSize.xy:float2(1.0/1024,1.0/1024);
    
    float2 offset = texelSize;
    float worldSpan = _SnowTrackArea.z*offset.x*2.0;
    
    //开始邻近采样比较
    float hL  = GetSnowHeightByUV(uv - float2(offset.x,0.0),baseSnowHeight);
    float hR  = GetSnowHeightByUV(uv + float2(offset.x,0.0),baseSnowHeight);
    float hU  = GetSnowHeightByUV(uv + float2(0.0,offset.y),baseSnowHeight);
    float hD =  GetSnowHeightByUV(uv - float2(0.0,offset.y),baseSnowHeight);
    
    float dHdx  =(hR-hL)/worldSpan;
    float dHdz  =(hU-hD)/worldSpan;
    
    float3 RecNormal = normalize(float3(
                originalNormal.x - dHdx*normalStrength,
                originalNormal.y,
                originalNormal.z - dHdz*normalStrength)
    ); 
    
    return RecNormal;
    
    
    
    
}

//---------------------------------------4.曲面细分辅助函数------------------------


//判断世界坐标位置有没有交互痕迹
//作为01Mask判断，只要有痕迹，就拉满！
float GetPointTrackMask(float3 posWS)
{
    float2 uv;
    if (!TryWorldToTrackUV(posWS,uv))return 0.0;
    if (GetTrackEdgeFade(uv) < 0.01) return 0.0;
    float4 track = SampleSnowTrack(uv);
    return saturate((track.r+ track.g)*100.0);
}




//根据 距离 + 雪痕 获取细分因子
float GetEdgeTessFactor(float3 posWS_A,float3 posWS_B,float minTess,float maxTess,float maxDist)
{
    float3 mid = 0.5*(posWS_A + posWS_B);
    
    float dist = distance(mid,_WorldSpaceCameraPos);
    
    float tessFactor =  saturate(1.0 - (dist-0.4*maxDist)/(0.6*maxDist));//保证小于0.4maxDist时，细分最大
    if (tessFactor < 0.001) return minTess;
    float trackMask0 = max(GetPointTrackMask(posWS_A),GetPointTrackMask(posWS_B));
    float finalTrackMask = max(GetPointTrackMask(mid),trackMask0);
    
    return lerp(minTess,maxTess,finalTrackMask*tessFactor);
  
}



#endif
