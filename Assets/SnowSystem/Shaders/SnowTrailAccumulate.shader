Shader "Custom/SnowTrailAccumulate"
{
    Properties
    {
        [HideInInspector] _MainTex ("Previous Trail", 2D) = "black" {}
        _TempRT ("Temp RT", 2D) = "white" {}
        _FadeAmount("Fade Amount",Float) = 0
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
            SAMPLER(sampler_MainTex);
            float _FadeAmount;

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
                
                float prev = max(0.0, SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, input.uv).r - _FadeAmount);
                float current = SAMPLE_TEXTURE2D(_TempRT,sampler_TempRT,float2(input.uv.x,1.0-input.uv.y)).r ;
                
                float res = max(prev,current);
                
                return half4(res,res,res,1.0);
            }
            ENDHLSL
        }
    }

    FallBack "Hidden/Universal Render Pipeline/FallbackError"
}
