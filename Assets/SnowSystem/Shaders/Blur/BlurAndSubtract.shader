Shader "Hidden/BlurAndSubtract"
{
    Properties
    {
        _MainTex ("Input Texture", 2D) = "black" {}
        _RawDepthTex ("Raw Depth", 2D) = "black" {}
        _BlurRadius ("Blur Radius", Float) = 0.004
        _RimIntensity ("Rim Intensity", Float) = 2.5
        _DepthIntensity ("Depth Intensity", Float) = 1.0
        _BermsBound("Berms Bound",Range(1.5,2)) = 1.5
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
    
    
    float4 SampleRT(float2 uv, float2 offset)
    {
        return SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, uv + offset);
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
                
                half blur_depth = depth.r * weights[0];
                half blur_depth_sdf = saturate(depth.r/0.03) * weights[0];
                for (int i = 1; i < 4; i++)
                {
                    float2 offset = float2(1.0,0.0) * (_MainTex_TexelSize.x*_BlurRadius * i);
                    
                    float r = SampleRT(input.uv ,offset).r;
                    float l = SampleRT(input.uv ,-offset).r;
                    
                    
                    blur_depth +=  r* weights[i];
                    blur_depth +=   l * weights[i];
                    
                    
                    float depth_sdf_r = saturate(r/0.03);
                    float depth_sdf_l = saturate(l/0.03);
                    
                    blur_depth_sdf += depth_sdf_r*weights[i];
                    blur_depth_sdf += depth_sdf_l*weights[i];
                    
    
                   
                }
                
                
              
                
                return half4(blur_depth,blur_depth_sdf,depth.b,1.0);
               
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
                
                float blur_depth = depth.r * weights[0];
                float blur_depth_sdf = depth.g * weights[0];
                for (int i = 1; i < 4; i++)
                {
                    float2 offset = float2(0.0,1.0) * (_MainTex_TexelSize.y*_BlurRadius * i);
                    
                    float u = SampleRT(input.uv ,offset).r;
                    float d = SampleRT(input.uv ,-offset).r;
                    
                    
                    blur_depth +=  u* weights[i];
                    blur_depth +=   d * weights[i];
                    
                    
                    float depth_sdf_r = SampleRT(input.uv ,offset).g;
                    float depth_sdf_l = SampleRT(input.uv ,-offset).g;
                    
                    blur_depth_sdf += depth_sdf_r*weights[i];
                    blur_depth_sdf += depth_sdf_l*weights[i];
    
                
                }
                
                
                return half4(blur_depth*_DepthIntensity,blur_depth_sdf,depth.b,1.0);
            }
            ENDHLSL
        }

      
    }
}
