Shader "Hidden/BlurAndSubtract"
{
    Properties
    {
        _MainTex ("Input Texture", 2D) = "black" {}
        _RawDepthTex ("Raw Depth", 2D) = "black" {}
        _BlurRadius ("Blur Radius", Float) = 0.004
        _RimIntensity ("Rim Intensity", Float) = 2.5
        _DepthIntensity ("Depth Intensity", Float) = 1.0
        _BermsBound("Berms Bound",Range(1.5,2)) = 0.1 
    }

    HLSLINCLUDE
    #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

    struct Attributes
    {
        float4 positionOS : POSITION;
        float2 uv : TEXCOORD0;
    };

    struct Varyings
    {
        float4 positionCS : SV_POSITION;
        float2 uv : TEXCOORD0;
    };

    TEXTURE2D(_MainTex);
    SAMPLER(sampler_MainTex);
    

    CBUFFER_START(UnityPerMaterial)
        float4 _MainTex_TexelSize;
        float _BlurRadius;
        float _BermsBound;
        float _RimIntensity;
        float _DepthIntensity;
    CBUFFER_END

    Varyings Vert(Attributes input)
    {
        Varyings output;
        output.positionCS = TransformObjectToHClip(input.positionOS.xyz);
        output.uv = input.uv;
        return output;
    }

   
    ENDHLSL

    SubShader
    {
        Tags { "RenderType" = "Opaque" "RenderPipeline" = "UniversalPipeline" }
        Cull Off ZWrite Off ZTest Always

        // Pass 0: 水平高斯模糊
        Pass
        {
            Name "HorizontalBlur"
            HLSLPROGRAM
            #pragma vertex Vert
            #pragma fragment FragHorizontal

            half4 FragHorizontal(Varyings input) : SV_Target
            {
                static const half weights[4] = { 0.26, 0.20, 0.12, 0.05 };
                
                half4 depth = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, input.uv);
                
                half blur_s = depth.r * weights[0];
                for (int i = 1; i < 4; i++)
                {
                    float2 offset = float2(1.0,0.0) * (_MainTex_TexelSize.x*_BlurRadius * i);
                    blur_s += SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, input.uv + offset).r * weights[i];
                    blur_s += SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, input.uv - offset).r * weights[i];
                }
                
                half blur_b = depth.r * weights[0];
                for (int i = 1; i < 4; i++)
                {
                    float2 offset = float2(1.0,0.0) * (_BermsBound*_MainTex_TexelSize.x*_BlurRadius * i);
                    blur_b += SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, input.uv + offset).r * weights[i];
                    blur_b += SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, input.uv - offset).r * weights[i];
                }
                
                
                return half4(depth.r,blur_s,depth.b,blur_b);
               
            }
            ENDHLSL
        }

        // Pass 1: 垂直高斯模糊+ 最终合成
        Pass
        {
            Name "VerticalBlur"
            HLSLPROGRAM
            #pragma vertex Vert
            #pragma fragment FragVertical

            half4 FragVertical(Varyings input) : SV_Target
            {
                static const half weights[4] = { 0.26, 0.20, 0.12, 0.05 };
                
                half4 depth = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, input.uv);
                
                half blur_s = depth.g * weights[0];
                for (int i = 1; i < 4; i++)
                {
                    float2 offset = float2(0.0,1.0) * (_MainTex_TexelSize.y*_BlurRadius * i);
                    blur_s += SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, input.uv + offset).g * weights[i];
                    blur_s += SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, input.uv - offset).g * weights[i];
                }
                
                half blur_b = depth.a * weights[0];
                for (int i = 1; i < 4; i++)
                {
                    float2 offset = float2(0.0,1.0) * (_BermsBound*_MainTex_TexelSize.y*_BlurRadius * i);
                    blur_b += SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, input.uv + offset).a * weights[i];
                    blur_b += SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, input.uv - offset).a * weights[i];
                }
                
                
                
                //合成berms图
                // 核心公式：模糊图减去原图，Clamp到0以上得到边缘隆起
                half rim = saturate(blur_b - blur_s) * _RimIntensity;
                
                
                return half4(blur_s*_DepthIntensity,rim,depth.b,1.0);
            }
            ENDHLSL
        }

      
    }
}
