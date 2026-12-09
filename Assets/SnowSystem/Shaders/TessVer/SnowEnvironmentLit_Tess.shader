Shader "SnowSystem/SnowEnvironmentLit_Tess"
{
    Properties
    {
         [Toggle(_ENABLE_VERTEX_SNOW)] _EnableVertexSnow("Enable Vertex Snow (仅地面勾上)", Float) = 1

        [Header(Base Surface)]
        _BaseMap ("Base Albedo", 2D) = "white" {}
        _BaseColor ("Base Color", Color) = (1,1,1,1)
        [NoScaleOffset] _BaseNormalMap ("Base Normal (GL)", 2D) = "bump" {}
        [NoScaleOffset] _BaseRoughnessMap ("Base Roughness (Linear)", 2D) = "white" {}
        [NoScaleOffset] _BaseHeightMap ("Base Height (Linear)", 2D) = "gray" {}
        _BaseTiling ("Base Tiling", Float) = 1.0

        [Header(Snow Surface)]
        _SnowMap ("Snow Albedo", 2D) = "white" {}
        _SnowColor ("Snow Tint (严禁纯白)", Color) = (0.82, 0.85, 0.90, 1)
        [NoScaleOffset] _SnowNormalMap ("Snow Normal (GL)", 2D) = "bump" {}
        [NoScaleOffset] _SnowRoughnessMap ("Snow Roughness (Linear)", 2D) = "white" {}
        _SnowTiling ("Snow Tiling", Float) = 1.0
        _TrackNormalStrength("重构法线强度",Float) = 1.0
        
        [Header(Adaptive Tessellation)]
        _TessFactor ("脚印细分倍率 (1=关闭, 8~12=丝滑)", Range(1, 16)) = 8
        _TessMaxDistance ("最远细分距离 (米)", Range(5, 50)) = 25
        
        
        
        
        [Header(Compaction and Ice Crust)]
        _TrackEraseStrength ("踩踏露底强度 (地面0=纯雪冰坑, 台阶1=露石)", Range(0, 1)) = 0.0
        _CompactedSmoothness ("压实冰壳光滑度 (高光)", Range(0, 1)) = 0.82
        _CompactedTint ("压实冰壳冷蓝调", Color) = (0.68, 0.78, 0.92, 1)

        [Header(Snow Masking)]
        _SlopeThreshold ("坡度阈值", Range(0, 1)) = 0.55
        _SlopeSmoothness ("坡度过渡柔和度", Range(0.01, 0.5)) = 0.2
        _HeightContrast ("砖缝填充锐度", Range(0.01, 1)) = 0.15
    }
    SubShader
    {
        Tags { "RenderType"="Opaque"
            "RenderPipeline" = "UniversalPipeline"
            "Queue" = "Geometry"
        }

        HLSLINCLUDE
        
        #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
        CBUFFER_START(UnityPerMaterial)
        
        
        float _BaseTiling;
        float _SnowTiling;
        
        float3 _BaseColor;
        float3 _SnowColor;
        
        
        float _HeightContrast;
        float _SlopeThreshold;
        float _SlopeSmoothness;
        float _TrackNormalStrength;
        
        float _TrackEraseStrength;
        float _CompactedSmoothness;
        half4 _CompactedTint;
        
        float _TessFactor;
        float _TessMaxDistance;
        
        CBUFFER_END
        
        
        //提供雪地顶点偏移函数
        #include "Assets/SnowSystem/Shaders/Includes/SnowCommon.hlsl"
        
        
        
        
        
        
        
        
        
        
        ENDHLSL
        


        Pass
        {
            Name "ForwardLit"
            Tags {"LightMode" = "UniversalForward"}
            
            HLSLPROGRAM
            
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
            #include "Assets/SnowSystem/Shaders/Includes/SnowShading.hlsl"
            #pragma target 4.6 //硬件曲面细分最低要求Shading Model 4.6
            
            #pragma vertex TessVert
            
            #pragma  hull HullProgram
            #pragma  domain  DomainProgram
            
            
            #pragma fragment LitPassFrag
            #pragma shader_feature_local _ENABLE_VERTEX_SNOW
            
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE _MAIN_LIGHT_SHADOWS_SCREEN
            #pragma multi_compile _ _ADDITIONAL_LIGHTS_VERTEX _ADDITIONAL_LIGHTS
            #pragma multi_compile_fragment _ _ADDITIONAL_LIGHT_SHADOWS
            #pragma multi_compile_fragment _ _SHADOWS_SOFT
            #pragma multi_compile_fog
            
            
            TEXTURE2D(_BaseMap);          SAMPLER(sampler_BaseMap);
            TEXTURE2D(_BaseNormalMap);    SAMPLER(sampler_BaseNormalMap);
            TEXTURE2D(_BaseRoughnessMap); SAMPLER(sampler_BaseRoughnessMap);
            TEXTURE2D(_BaseHeightMap);    SAMPLER(sampler_BaseHeightMap);

            TEXTURE2D(_SnowMap);          SAMPLER(sampler_SnowMap);
            TEXTURE2D(_SnowNormalMap);    SAMPLER(sampler_SnowNormalMap);
            TEXTURE2D(_SnowRoughnessMap); SAMPLER(sampler_SnowRoughnessMap);

            struct Attributes
            {
                float2 baseUV:TEXCOORD0;
                float4 positionOS:POSITION;
                float3 normalOS:NORMAL;
                float4 tangentOS:TANGENT;
            };

            
            // 1. 细分控制点结构体 (用于 Vertex -> Hull -> Domain 透传)
            struct ControlPoint
            {
                float2 baseUV:TEXCOORD0;
                float4 positionOS:INTERNALTESSPOS;
                float3 normalOS:NORMAL;
                float4 tangentOS:TANGENT;
            };
            
            struct TessellationFactors
            {
                float edge[3] : SV_TessFactor;
                float inside  : SV_InsideTessFactor;
            };
            
          
            struct Varyings
            {
                float2 baseUV:TEXCOORD0;
                float4 positionCS:SV_POSITION;
                float3 basePosWS:TEXCOORD1;
                float3 finalPosWS:TEXCOORD2;
                float3 normalWS:TEXCOORD3;
                float4 tangentWS:TEXCOORD4;
                float  fogFactor   : TEXCOORD5;
                #if defined(REQUIRES_VERTEX_SHADOW_COORD_INTERPOLATOR)
                    float4 shadowCoord : TEXCOORD6;
                #endif
                
                
            };
            
            
            
            
            // 第一站：只透传，不做位移！
            ControlPoint TessVert(Attributes input)
            {
                ControlPoint output;
                output.positionOS = input.positionOS;
                output.normalOS   = input.normalOS;
                output.tangentOS  = input.tangentOS;
                output.baseUV         = input.baseUV;
                return output;
            }
            
            
             // 第二站(A)：决策函数 —— 算出三角形 3 条边和内部各切几刀
            TessellationFactors PatchConstantFunc(InputPatch<ControlPoint, 3> patch)
            {
                TessellationFactors f;
                
                #if defined(_ENABLE_VERTEX_SNOW)
                float3 p0 = TransformObjectToWorld(patch[0].positionOS.xyz);
                float3 p1 = TransformObjectToWorld(patch[1].positionOS.xyz);
                float3 p2 = TransformObjectToWorld(patch[2].positionOS.xyz);
                
                //HLSL中 edge[0] 是0号点的对边也就是p1-p2
                f.edge[0] = GetEdgeTessFactor(p1,p2,1.0,_TessFactor,_TessMaxDistance);
                f.edge[1] = GetEdgeTessFactor(p2, p0, 1.0, _TessFactor, _TessMaxDistance);
                f.edge[2] = GetEdgeTessFactor(p0, p1, 1.0, _TessFactor, _TessMaxDistance);
                f.inside = max(f.edge[0],max(f.edge[1],f.edge[2]));
                #else
                
                //台阶，走廊不细分
                f.edge[0] = f.edge[1] = f.edge[2] = 1.0;
                f.inside = 1.0;
                
                
                #endif
                
                
                return f;
            }
            
            
            // 第二站(B)：Hull 着色器标准模板
            [domain("tri")]
            [outputcontrolpoints(3)]
            [outputtopology("triangle_cw")]
            [partitioning("fractional_odd")] // 平滑过渡细分，防止镜头移动时网格突然跳变
            [patchconstantfunc("PatchConstantFunc")]
            ControlPoint HullProgram(InputPatch<ControlPoint, 3> patch, uint id : SV_OutputControlPointID)
            {
                return patch[id];
            }
            
                // 第四站：Domain 着色器 —— 给新诞生的高密顶点赋予真实雪坑偏移！
            [domain("tri")]
            Varyings DomainProgram(TessellationFactors factors, OutputPatch<ControlPoint, 3> patch, float3 bary : SV_DomainLocation)
            {
                Attributes data = (Attributes)0;
                
                //重心坐标插值算出新顶点的属性
                #define INTERP(field) data.field = patch[0].field * bary.x + patch[1].field * bary.y + patch[2].field * bary.z;
                INTERP(positionOS)
                INTERP(normalOS)
                INTERP(tangentOS)
                INTERP(baseUV)
                #undef INTERP
                
                
                
                
                
                Varyings output = (Varyings)0;
                VertexNormalInputs normalInputs = GetVertexNormalInputs(data.normalOS,data.tangentOS);
                float3 basePosWS = TransformObjectToWorld(data.positionOS.xyz);
                float3 finalPosWS = basePosWS;
                
                finalPosWS.y += GetSnowVertexOffset(basePosWS,normalInputs.normalWS,_SlopeThreshold,_SlopeSmoothness);
                
                
                
                output.finalPosWS = finalPosWS;
                output.basePosWS = basePosWS;
                output.normalWS = normalInputs.normalWS;
                output.baseUV = data.baseUV;
                output.positionCS = TransformWorldToHClip(finalPosWS);
                output.tangentWS =  float4(normalInputs.tangentWS,data.tangentOS.w);
                output.fogFactor = ComputeFogFactor(output.positionCS.z);
                
                #if defined(REQUIRES_VERTEX_SHADOW_COORD_INTERPOLATOR)
                output.shadowCoord = TransformWorldToShadowCoord(finalPosWS);
                #endif
                return output;
            }
            
            
            
            half4 LitPassFrag(Varyings input):SV_Target
        {
            
            
            
           
            float2 baseUV = input.baseUV * _BaseTiling;
            float2 snowUV = input.baseUV * _SnowTiling;
            
                half3 baseAlbedo = SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, baseUV).rgb * _BaseColor.rgb;
                half3 baseNormalTS = UnpackNormal(SAMPLE_TEXTURE2D(_BaseNormalMap, sampler_BaseNormalMap, baseUV));
                half  baseRough = SAMPLE_TEXTURE2D(_BaseRoughnessMap, sampler_BaseRoughnessMap, baseUV).r;
                half  baseHeight = SAMPLE_TEXTURE2D(_BaseHeightMap, sampler_BaseHeightMap, baseUV).r;

                half3 snowAlbedo = SAMPLE_TEXTURE2D(_SnowMap, sampler_SnowMap, snowUV).rgb * _SnowColor.rgb;
                half3 snowNormalTS = UnpackNormal(SAMPLE_TEXTURE2D(_SnowNormalMap, sampler_SnowNormalMap, snowUV));
                half  snowRough = SAMPLE_TEXTURE2D(_SnowRoughnessMap, sampler_SnowRoughnessMap, snowUV).r;            
            
            
            
            float4 shadowCoord = float4(0.0,0.0,0.0,0.0); 
                  #if defined(REQUIRES_VERTEX_SHADOW_COORD_INTERPOLATOR)
                shadowCoord = input.shadowCoord;
            #elif defined(MAIN_LIGHT_CALCULATE_SHADOWS)
                shadowCoord = TransformWorldToShadowCoord(input.finalPosWS);
            #endif
            
                 
         
            
            Light mainLight = GetMainLight(shadowCoord);
            float3 viewDirWS = GetWorldSpaceNormalizeViewDir(input.finalPosWS);
            
            float3 normalWS = normalize(input.normalWS);
         
             
            float3 macroNormalWS = GetReconstructedSnowNormal(input.basePosWS,normalWS,
                _SlopeThreshold,_SlopeSmoothness,_TrackNormalStrength);
            
       
            
                SnowSurfaceOutput snowSurface = GetSnowSurfaceOutput(baseAlbedo,baseNormalTS,1.0-baseRough,
                    snowAlbedo,snowNormalTS,1.0-snowRough,baseHeight,_HeightContrast,
                    input.basePosWS,input.normalWS,macroNormalWS,_SlopeThreshold,_SlopeSmoothness,
                    mainLight,viewDirWS,
                    _TrackEraseStrength,_CompactedSmoothness,_CompactedTint.rgb); //用原始网格法线，主要参与坡度过滤
            
            
            SurfaceData surfaceData = (SurfaceData)0;
            surfaceData.albedo = snowSurface.albedo;
            surfaceData.smoothness = snowSurface.smoothness;
            surfaceData.occlusion = 1.0;
            surfaceData.alpha = 1.0;
            surfaceData.normalTS = snowSurface.normalTS;
            surfaceData.metallic = 0.04;
            surfaceData.emission = snowSurface.emission; //snow sss
            
            
                  
            float4 tangentWS = normalize(input.tangentWS);
            float3 bitangentWS = cross(normalWS,tangentWS.xyz)*tangentWS.w*GetOddNegativeScale();
            float3x3 TBN = float3x3(tangentWS.xyz,bitangentWS,normalWS);
            
            float3 microNormalWS = TransformTangentToWorld(snowSurface.normalTS,TBN,true);
            
            float3 finalNormalWS = normalize(float3(
                macroNormalWS.x + (microNormalWS.x - normalWS.x),
                macroNormalWS.y,
                macroNormalWS.z + (microNormalWS.z - normalWS.z)
                )
                ); // 组合重构法线和细节/贴图法线！
            
          
            
            InputData inputData  = (InputData)0;
            inputData.positionWS = input.finalPosWS;
            inputData.positionCS = input.positionCS;
            inputData.normalWS = NormalizeNormalPerPixel(finalNormalWS);
           
            
            inputData.viewDirectionWS = GetWorldSpaceNormalizeViewDir(input.finalPosWS);
            inputData.bakedGI = SampleSH(inputData.normalWS);
            inputData.normalizedScreenSpaceUV = GetNormalizedScreenSpaceUV(input.positionCS);
            inputData.shadowMask = half4(1.0,1.0,1.0,1.0);
            inputData.shadowCoord = shadowCoord;
            inputData.fogCoord = input.fogFactor;
            
      
            
            half4 color = UniversalFragmentPBR(inputData,surfaceData);
            color.rgb = MixFog(color.rgb,inputData.fogCoord);
            return color;
        }
        
            ENDHLSL
            
            
        }

        Pass
        {
            Name "ShadowCaster"
            Tags {"LightMode" = "ShadowCaster"}
            
            
            
            ZWrite On
            ColorMask 0
            ZTest LEqual
            
            HLSLPROGRAM
            #include "Packages/com.unity.render-pipelines.core/ShaderLibrary/CommonMaterial.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Shadows.hlsl"
            
            #pragma vertex ShadowCasterVertex
             #pragma target 4.6 //硬件曲面细分最低要求Shading Model 4.6
            
            #pragma  hull HullProgram
            #pragma  domain  DomainProgram
            
            
            
            
            #pragma fragment ShadowCasterFragment
            #pragma shader_feature_local _ENABLE_VERTEX_SNOW
            
            #pragma multi_compile  _ _CASTING_PUNCTUAL_LIGHT_SHADOW
             // ★ ：这里不要用 multi_compile_vertex，改用 multi_compile 确保 Domain 阶段也能识别点光源阴影关键字
            float3 _LightDirection;
            float3 _LightPosition;
        
            struct Attributes
            {
                float4 positionOS:POSITION;
                float3 normalOS:NORMAL;
            };


          

            struct ControlPoint
            {
                float4 positionOS:INTERNALTESSPOS;
                float3 normalOS:NORMAL;
            };
            
            struct TessellationFactors
            {
                float edge[3] : SV_TessFactor;
                float inside  : SV_InsideTessFactor;
            };
            
              struct Varyings
            {
                float4 positionCS:SV_POSITION;
            };
            
            // 第一站：只透传，不做位移！
            ControlPoint ShadowCasterVertex(Attributes input)
            {
                ControlPoint output;
                output.positionOS = input.positionOS;
                output.normalOS = input.normalOS;
                return output;
            }
            
             // 第二站(A)：决策函数 —— 算出三角形 3 条边和内部各切几刀
            TessellationFactors PatchConstantFunc(InputPatch<ControlPoint, 3> patch)
            {
                TessellationFactors f;
                
                #if defined(_ENABLE_VERTEX_SNOW)
                float3 p0 = TransformObjectToWorld(patch[0].positionOS.xyz);
                float3 p1 = TransformObjectToWorld(patch[1].positionOS.xyz);
                float3 p2 = TransformObjectToWorld(patch[2].positionOS.xyz);
                
                //HLSL中 edge[0] 是0号点的对边也就是p1-p2
                f.edge[0] = GetEdgeTessFactor(p1,p2,1.0,_TessFactor,_TessMaxDistance);
                f.edge[1] = GetEdgeTessFactor(p2, p0, 1.0, _TessFactor, _TessMaxDistance);
                f.edge[2] = GetEdgeTessFactor(p0, p1, 1.0, _TessFactor, _TessMaxDistance);
                f.inside = max(f.edge[0],max(f.edge[1],f.edge[2]));
                #else
                
                //台阶，走廊不细分
                f.edge[0] = f.edge[1] = f.edge[2] = 1.0;
                f.inside = 1.0;
                
                
                #endif
                
                
                return f;
            }
            
              
            // 第二站(B)：Hull 着色器标准模板
            [domain("tri")]
            [outputcontrolpoints(3)]
            [outputtopology("triangle_cw")]
            [partitioning("fractional_odd")] // 平滑过渡细分，防止镜头移动时网格突然跳变
            [patchconstantfunc("PatchConstantFunc")]
            ControlPoint HullProgram(InputPatch<ControlPoint, 3> patch, uint id : SV_OutputControlPointID)
            {
                return patch[id];
            }
            
            
            
            [domain("tri")]
            Varyings DomainProgram(TessellationFactors factors, OutputPatch<ControlPoint, 3> patch, float3 bary : SV_DomainLocation)
            {
                
               Attributes data = (Attributes)0;
                
                //重心坐标插值算出新顶点的属性
                #define INTERP(field) data.field = patch[0].field * bary.x + patch[1].field * bary.y + patch[2].field * bary.z;
                INTERP(positionOS)
                INTERP(normalOS)
                #undef INTERP
                
                
                
                Varyings output;
                float3 positionWS = TransformObjectToWorld(data.positionOS.xyz);
                float3 normalWS = TransformObjectToWorldNormal(data.normalOS,true);
                //法线重建
                float3 recNormalWS = GetReconstructedSnowNormal(positionWS,normalWS,_SlopeThreshold,_SlopeSmoothness,_TrackNormalStrength);
                //雪地顶点向上偏移
                positionWS.y += GetSnowVertexOffset(positionWS,normalWS,_SlopeThreshold,_SlopeSmoothness);
                
                //阴影兼容多光源
                #if defined(_CASTING_PUNCTUAL_LIGHT_SHADOW)
                    float3 lightDirection = normalize(_LightPosition - positionWS);
                
                #else
                    float3 lightDirection = _LightDirection;
                
                #endif
                
                
                
                //沿法线偏移和深度钳制，分别解决阴影痤疮和近平面裁剪问题
                float4 positionCS = TransformWorldToHClip(ApplyShadowBias(positionWS,recNormalWS,lightDirection));
                
                #if defined(UNITY_REVERSED_Z)
                
                    positionCS.z = min(positionCS.z,UNITY_NEAR_CLIP_VALUE);
                #else
                    positionCS.z = max(positionCS.z,UNITY_NEAR_CLIP_VALUE);
                
                #endif
                
                
                output.positionCS = positionCS;
                return output;
            }
          
            half4 ShadowCasterFragment(Varyings input):SV_Target
            {
                return 0;
            }
            
            ENDHLSL
        }


        Pass
        {
            Name "DepthOnly"
            Tags {"LightMode" = "DepthOnly"}
            
            ColorMask r
            ZWrite On
            
            HLSLPROGRAM
                
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #pragma vertex DepthVertex
            #pragma fragment DepthFragment
            #pragma shader_feature_local _ENABLE_VERTEX_SNOW


            struct Attributes
            {
                float4 positionOS:POSITION;
                float3 normalOS:NORMAL;
            };


            struct Varyings
            {
                float4 positionCS:SV_POSITION;
            };
            
            
            Varyings DepthVertex(Attributes input)
            {
                Varyings output;
                float3 positionWS = TransformObjectToWorld(input.positionOS.xyz);
                float3 normalWS = TransformObjectToWorldNormal(input.normalOS);
                
                positionWS.y += GetSnowVertexOffset(positionWS,normalWS,_SlopeThreshold,_SlopeSmoothness);
                
                float4 positionCS = TransformWorldToHClip(positionWS);
                
                output.positionCS = positionCS;
                return output;
                
            }
            
            half4 DepthFragment(Varyings input):SV_Target
            {
                return 0;
            }
            
        
            ENDHLSL
            
        }
    }

   


}
