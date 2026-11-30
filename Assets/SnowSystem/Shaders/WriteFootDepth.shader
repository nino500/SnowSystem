Shader "Custom/WriteFootDepth"
{
    Properties
    {
   
    }

    SubShader
    {
        Tags
        {
            "RenderType" = "Opaque"
            "RenderPipeline" = "UniversalPipeline"
            "Queue" = "Geometry"
        }

        Pass
        {
            Name "Unlit"
            Tags
            {
                "LightMode" = "UniversalForward"
            }

            
            Cull Off
            ZWrite On
            ZTest LEqual
            
            HLSLPROGRAM

            #pragma vertex vert
            #pragma fragment frag

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Assets/SnowSystem/Shaders/Includes/SnowCommon.hlsl"
       

            struct Attributes
            {
                float3 positionOS : POSITION;
                float2 uv         : TEXCOORD0;
            };

            struct Varyings
            {
                float4 positionHCS : SV_POSITION;
                float2 uv          : TEXCOORD0;
                float3 positionWS:TEXCOORD1;
            };

            Varyings vert(Attributes input)
            {
                Varyings output;

                
                output.positionWS = TransformObjectToWorld(input.positionOS.xyz);
                
                output.positionHCS =
                    TransformObjectToHClip(input.positionOS.xyz);
                output.uv = input.uv;

                return output;
            }

            half4 frag(Varyings input) : SV_Target
            {
                 //1.
                 //世界坐标映射到uv范围
                //雪地的位置由transform中心决定，所以这里的算的相对位置也是相对中心的
                //uv范围也要补偿成中心，所以加0.5
                float2 uv = (input.positionWS.xz - _SnowWorldArea.xy)*_SnowWorldArea.w+0.5;
                if (uv.x < 0.0||uv.x> 1.0||uv.y < 0.0||uv.y> 1.0) return 1.0;
    
                //2.
                //在高度图中取出归一化高度，还原成真实世界高度Y
                float normalHeight = SAMPLE_TEXTURE2D_LOD(_TopDownHeightRT,sampler_TopDownHeightRT,uv,0).r;
                float heightY = normalHeight*_TopDownHeightRange.y + _TopDownHeightRange.x;
                
                //3.算出覆雪mask
                float skyOcclusion =  smoothstep(heightY-0.45,heightY-0.15,input.positionWS.y);
                
                
                //4.算出雪地世界高度
                float surfaceY = heightY*skyOcclusion;
                float topY = surfaceY + _GlobalSnowThickness;
                
                float depth = clamp(topY - input.positionWS.y, 0.0,_GlobalSnowThickness);
                
                
                
                
                return half4(depth,0.0,0.0,1.0);
            }

            ENDHLSL
        }
    }

    FallBack "Hidden/Universal Render Pipeline/FallbackError"
}