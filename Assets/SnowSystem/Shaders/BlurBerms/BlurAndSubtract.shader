Shader "Hidden/BlurAndSubtract"
{
    Properties
    {
        _MainTex ("Input Texture", 2D) = "black" {}
        _RawDepthTex ("Raw Depth", 2D) = "black" {}
        _BlurRadius ("Blur Radius", Float) = 0.004
        _RimIntensity ("Rim Intensity", Float) = 2.5
        _DepthIntensity ("Depth Intensity", Float) = 1.0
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
                
                half col = depth.r * weights[0];
                for (int i = 1; i < 4; i++)
                {
                    float2 offset = float2(1.0,0.0) * (_BlurRadius * i);
                    col += SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, input.uv + offset).r * weights[i];
                    col += SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, input.uv - offset).r * weights[i];
                }
                
                return half4(depth.r,col,depth.b,1.0);
               
            }
            ENDHLSL
        }

        // Pass 1: 垂直高斯模糊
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
                
                half col = depth.g * weights[0];
                for (int i = 1; i < 4; i++)
                {
                    float2 offset = float2(0.0,1.0) * (_BlurRadius * i);
                    col += SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, input.uv + offset).g * weights[i];
                    col += SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, input.uv - offset).g * weights[i];
                }
                
                return half4(depth.r,col,depth.b,1.0);
            }
            ENDHLSL
        }

        // Pass 2: 相减提取边缘隆起并合成最终高度
        Pass
        {
            Name "CombineSnowRim"
            HLSLPROGRAM
            #pragma vertex Vert
            #pragma fragment FragCombine

            half4 FragCombine(Varyings input) : SV_Target
            {
                half4 RT = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, input.uv);
                
                half depth = RT.r;
                half blur = RT.g;
                

                // 核心公式：模糊图减去原图，Clamp到0以上得到边缘隆起
                half rim = saturate(blur - depth) * _RimIntensity;
                
                return half4(RT.r,rim,RT.b,1.0);
            }
            ENDHLSL
        }
    }
}
