Shader "Custom/TexelSnapping/SnowAccumulate"
{
    Properties
    {
        [HideInInspector] _MainTex ("Previous Trail", 2D) = "black" {}
        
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
            
            
            
            
            
            HLSLPROGRAM

            #pragma vertex vert
            #pragma fragment frag

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

            
            //这一帧的RT
            TEXTURE2D(_TempRT);
            SAMPLER(sampler_TempRT);
            
            
            //上一帧积累的pingRT
            TEXTURE2D(_MainTex);
            float4 _MainTex_TexelSize; // Unity自动填入：(1/宽, 1/高, 宽, 高)
            SAMPLER(sampler_MainTex);
            float _FadeAmount;
            float _BermsStrength;
            float _MaxBermsHeight;
            float2 _DeltaUV;
            
            
            struct Attributes
            {
                float3 positionOS : POSITION;
                float2 uv         : TEXCOORD0;
            };

            struct Varyings
            {
                float4 positionHCS : SV_POSITION;
                float2 uv          : TEXCOORD0;
            };

            Varyings vert(Attributes input)
            {
                Varyings output;

                output.positionHCS =
                    TransformObjectToHClip(input.positionOS);

                output.uv = input.uv;
                   

                return output;
            }

            
            half4 frag(Varyings input) : SV_Target
            {
                float2 prevUV = input.uv + _DeltaUV;
                float4 prevSample = 0.0;
                if (prevUV.x >= 0.0 && prevUV.x < 1.0 && prevUV.y >= 0.0 && prevUV.y < 1.0)
                {
                  prevSample = max(0.0, SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, prevUV));
                }
                
               //1.R通道，存储累计脚印深度
                float currentDepth = SAMPLE_TEXTURE2D(_TempRT,sampler_TempRT,float2(input.uv.x,1.0-input.uv.y)).r;
                float prevDepth = max(0.0,prevSample.r - _FadeAmount);
                float finalDepth = max(currentDepth,prevDepth);
                
                
                //3.B通道，压实度。深度超过6cm就计满1。随时间回复
                
                float prevComp = max(0.0, prevSample.b - 3.0*_FadeAmount);
                float currComp = saturate(currentDepth/0.06);
                float compaction = max(prevComp,currComp);
                
                
                
                return half4(finalDepth,0.0,compaction,1.0);
                
            }
            ENDHLSL
        }
    }

    FallBack "Hidden/Universal Render Pipeline/FallbackError"
}
