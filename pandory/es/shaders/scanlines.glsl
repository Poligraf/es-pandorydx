// Pandory ES: scanlines (PICTURE EFFECT in GAME OPTIONS). One pass, a few instructions, made for the Mali-400.
// The dark lines follow the SCREEN's lines, not the game's: 224 game lines on 480 screen lines would give lines of uneven
// thickness. One dark line in every 2 (480, 600 lines) or 3 (720). A screen with less than 480 lines (a CRT TV mode, which has
// real scanlines) is left as it is.
#if defined(VERTEX)
attribute vec4 VertexCoord;
attribute vec4 TexCoord;
varying vec2 tex;
varying float period;
uniform mat4 MVPMatrix;
uniform vec2 FinalViewportSize;
uniform vec2 OutputSize;
void main()
{
    gl_Position = MVPMatrix * VertexCoord;
    tex = TexCoord.xy;
    period = floor(OutputSize.y / 236.0);
}
#elif defined(FRAGMENT)
#ifdef GL_ES
precision mediump float;
#endif
varying vec2 tex;
varying float period;
uniform sampler2D Texture;
void main()
{
    vec3 c = texture2D(Texture, tex).rgb;
    // the middle of a line is at n + 0.5: with 2 lines the dark one is at 0.25, with 3 at 0.17 (limits far from both, the GPU counts coarsely)
    float line = fract(gl_FragCoord.y / max(period, 1.0));
    float dark = period < 1.5 ? 1.0 : (line < (period < 2.5 ? 0.5 : 0.33) ? 0.55 : 1.12);
    gl_FragColor = vec4(c * dark, 1.0);
}
#endif
