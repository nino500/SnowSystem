Shader "SnowSystem/WriteFootDepth"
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
                float2 uv;
                if (!TryWorldToUV(input.positionWS,uv)) return 0.0;
    
                //2.
                //在高度图中取出归一化高度，还原成真实世界高度Y
                float heightY = SampleTopDownY(uv);
                //3.算出覆雪mask
                float skyOcclusion =  smoothstep(heightY-0.45,heightY-0.15,input.positionWS.y);
                
                //4.算出雪地世界高度
                float surfaceY = heightY;
                float topY = surfaceY + _GlobalSnowThickness;
                
                float d = smoothstep(0.0,max(1e-4,_GlobalSnowThickness),topY - input.positionWS.y)*_GlobalSnowThickness;
                float depth = d*skyOcclusion;
                //snowMask遮罩，如果被遮挡那么直接为0，depth计入0
                
                
                
                
                return half4(depth,0.0,0.0,1.0);
            }

            ENDHLSL
        }
    }

    FallBack "Hidden/Universal Render Pipeline/FallbackError"
}