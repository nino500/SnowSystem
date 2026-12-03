Shader "SnowSystem/SnowTrailAccumulate"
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

            
            float GetCombineDepth(float2 uv)
            {
                
                float prev = max(0.0, SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, uv).r - _FadeAmount);
                float current = SAMPLE_TEXTURE2D(_TempRT,sampler_TempRT,float2(uv.x,1.0-uv.y)).r ;
                
                float res = max(prev,current);
                
                return res;
            }
            
            
            float GetBerms(float2 uv,float2 offset,float depth)
            {
                float depL = GetCombineDepth(uv - float2(offset.x,0.0));
                float depR = GetCombineDepth(uv + float2(offset.x,0.0));
                float depU = GetCombineDepth(uv + float2(0.0,offset.y));
                float depD = GetCombineDepth(uv - float2(0.0,offset.y));
                
                float avgNeighbor = 0.25*(depD+depL+depR+depU);
                
                float berms  = clamp((avgNeighbor - depth)*_BermsStrength,0.0,_MaxBermsHeight);
                return berms;
            }
            
          
            
            
            
            half4 frag(Varyings input) : SV_Target
            {
                
               //1.R通道，存储累计脚印深度
                float finalDepth = GetCombineDepth(input.uv);
                
                //2.G通道，存储Berms边缘隆起，之后采样并通过snowmask过滤
                float2  offset = _MainTex_TexelSize.xy * 3.0;
                float berms = GetBerms(input.uv,offset,finalDepth);
             
                //3.B通道，压实度。深度超过6cm就计满1。随时间回复
                float prevComp = max(0.0, SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, input.uv).b - _FadeAmount*3.0);
                float newComp = saturate(SAMPLE_TEXTURE2D(_TempRT,sampler_TempRT,float2(input.uv.x,1.0-input.uv.y)).r/0.06) ;
                
                float compaction = max(prevComp,newComp);
                
                
                
                return half4(finalDepth,berms,compaction,1.0);
                
            }
            ENDHLSL
        }
    }

    FallBack "Hidden/Universal Render Pipeline/FallbackError"
}
