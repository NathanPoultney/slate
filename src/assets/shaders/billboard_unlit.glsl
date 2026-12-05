
#version 330 core

#shader vertex
in vec3 vertexPosition;
in vec2 vertexTexCoord;
in vec4 vertexColour;

uniform mat4 mvp;

out vec2 fragTexCoord;
out vec4 fragColour;
out vec3 fragPosition;

void main() {
    fragTexCoord = vertexTexCoord;
    fragColour = vertexColour;
    fragPosition = vertexPosition;

    gl_Position = mvp * vec4(vertexPosition, 1.0);
}

#shader fragment
in vec2 fragTexCoord;
in vec4 fragColour;
in vec3 fragPosition;

uniform sampler2D texture0;
uniform vec4 colDiffuse;

uniform vec3 viewPos;
uniform vec4 fogColour;
uniform float fogStart;
uniform float fogEnd;
uniform float fogDensity;
uniform int fogMode; // 0 = Disabled, 1 = Linear, 2 = Exponential

out vec4 finalColour;

void main() {
    vec4 texelColour = texture(texture0, fragTexCoord);
    vec4 baseColour = texelColour * colDiffuse * fragColour;

    if (baseColour.a <= 0.01) {
        discard;
    }

    vec3 litColour = baseColour.rgb;

    if (fogMode > 0) {
        float distanceToCamera = length(viewPos - fragPosition);
        float fogFactor = 0.0;

        if (fogMode == 1) {
            fogFactor = clamp((distanceToCamera - fogStart) / max(0.001, fogEnd - fogStart), 0.0, 1.0);
        } else if (fogMode == 2) {
            float fogExponent = distanceToCamera * fogDensity;
            fogFactor = 1.0 - clamp(exp(-fogExponent * fogExponent), 0.0, 1.0);
        }

        litColour = mix(litColour, fogColour.rgb, fogFactor);
    }

    finalColour = vec4(litColour, baseColour.a);
}
