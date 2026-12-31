# The Math Behind Liquid Glass

A complete technical breakdown of how the **Antigravity Quickshell** Liquid Glass shader achieves crisp, physical-feeling refraction, chromatic dispersion, internal caustics, and readable typography across light and dark wallpapers — extracted directly from [`components/apple_glass.frag`](../components/apple_glass.frag), [`components/liquid_glass.frag`](../components/liquid_glass.frag), [`components/LiquidGlassSurface.qml`](../components/LiquidGlassSurface.qml), and [`components/WallpaperBackdropProvider.qml`](../components/WallpaperBackdropProvider.qml).

> **Note:** Everything below runs in a single **GLSL 440 fragment pass** (compiled via `qsb-qt6` to Vulkan/OpenGL/Metal) with zero extra render passes per widget.

---

## 1. Pipeline Overview

Rather than relying on a flat CSS `backdrop-filter: blur()`, our glass treats every UI card or pill as a **real 3D curved meniscus lens** sitting over a live screen-space backdrop texture:

```mermaid
flowchart LR
    A["Offscreen Backdrop<br/>(Wallpaper + Parallax or Gradient Orbs)"] --> B["Signed Distance Field<br/>(Rounded Box + Antialiasing)"]
    B --> C["Bevel Profile<br/>(edgeT & lensCurve)"]
    C --> D["3D Surface Normal N<br/>(Flat Core, Curved Rim)"]
    D --> E["Refraction Offset<br/>(R / G / B Dispersion)"]
    E --> F["9-Tap Frosted Sampling<br/>(Sharp Rim, Creamy Core)"]
    F --> G["Vibrancy & Adaptive Tint<br/>(Rec. 709 Luma + uPopupFrost)"]
    G --> H["Fresnel, Blinn-Phong & Caustics<br/>(TIR Opposite-Side Bounce)"]
    H --> I["Premultiplied Output<br/>fragColor"]
```

---

## 2. Coordinate Space & Rounded-Box SDF

Every fragment starts in pixel space centered on the widget:

$$
\mathbf{p} = \text{uv} \odot \mathbf{S}, \qquad
\mathbf{h} = \frac{\mathbf{S}}{2}, \qquad
\mathbf{x} = \mathbf{p} - \mathbf{h}, \qquad
r = \min(u_{\text{radius}},\, h_x,\, h_y)
$$

where $\mathbf{S} = (W, H)$ is the widget size in pixels and $r$ is the clamped corner radius.

### Exact Rounded-Box Signed Distance Function

$$
\mathbf{q} = |\mathbf{x}| - \mathbf{h} + r
$$

$$
d(\mathbf{x}) = \min(\max(q_x, q_y),\, 0) + \left\|\max(\mathbf{q}, \mathbf{0})\right\|_2 - r
$$

- $d < 0$: inside the glass shape
- $d = 0$: on the exact perimeter
- $d > 0$: outside the shape

```glsl
float sdRoundedBox(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + r;
    return min(max(q.x, q.y), 0.0) + length(max(q, vec2(0.0))) - r;
}
```

### Sub-Pixel Antialiasing & Edge Distance

$$
\alpha_{\text{aa}} = 1 - \text{smoothstep}(-0.75,\, 0.75,\, d)
$$

$$
d_{\text{edge}} = \max(0,\, -d)
$$

Fragments with $\alpha_{\text{aa}} \le 0$ exit immediately with `vec4(0.0)`.

---

## 3. Outward SDF Gradient Direction ($\hat{\mathbf{e}}$)

To bend light perpendicular to the glass boundary (both along flat edges and around rounded corners), we compute the exact analytic outward normal $\hat{\mathbf{e}} \in \mathbb{R}^2$ of the SDF:

$$
\mathbf{q} = |\mathbf{x}| - (\mathbf{h} - r\mathbf{1})
$$

$$
\hat{\mathbf{e}} =
\begin{cases}
\dfrac{\mathbf{q}}{\|\mathbf{q}\|_2} \odot \operatorname{sign}(\mathbf{x}) & \text{if } q_x > 0 \text{ and } q_y > 0 \quad \text{(rounded corner)} \\[10pt]
\big(\operatorname{sign}(x),\, 0\big) & \text{if } q_x > q_y \quad \text{(left / right edge)} \\[6pt]
\big(0,\, \operatorname{sign}(y)\big) & \text{otherwise} \quad \text{(top / bottom edge)}
\end{cases}
$$

- At a corner, $\hat{\mathbf{e}}$ fans smoothly across $90^\circ$, producing continuous circular lens distortion.
- On flat sides, $\hat{\mathbf{e}}$ is purely horizontal or vertical, bending wallpaper edges inward cleanly like a bevelled glass slab.

---

## 4. Adaptive Meniscus Bevel Profile

A single bevel width looks wrong on both a `36px` TopBar pill and a `400px` desktop widget. We adapt the bevel width $w_{\text{bevel}}$ and curvature exponent $\gamma$ by the widget's smallest dimension $m = \min(W, H)$:

| Surface Class | Condition | Bevel Width $w_{\text{bevel}}$ | Curve Exponent $\gamma$ | Base Slope $s_0$ | Max Refraction $k_{\text{ref}}$ |
| :--- | :--- | :--- | :---: | :---: | :---: |
| **Small Pill** | $m \le 48\text{ px}$ | $\operatorname{clamp}(0.22\,m,\, 5,\, 8)$ | `1.85` | `0.85` | `7.0 px` |
| **Arc Card** | $48 < m \le 100\text{ px}$ | $\operatorname{clamp}(0.22\,m,\, 10,\, 14)$ | `1.85` | `1.05` | `14.0 px` |
| **Desktop / Modal Card** | $m > 100\text{ px}$ | $\operatorname{clamp}(\min(1.8\,r,\, 0.28\,m),\, 18,\, 38)$ | `1.45` | `1.55` | $\operatorname{clamp}(0.16\,m,\, 8,\, 56)$ |

### Normalized Bevel Coordinate & Lens Curve

$$
t_{\text{edge}} = 1 - \operatorname{clamp}\!\left(\frac{d_{\text{edge}}}{w_{\text{bevel}}},\, 0,\, 1\right)
$$

$$
c_{\text{lens}} = t_{\text{edge}}^{\,\gamma}
$$

- In the **interior** ($d_{\text{edge}} \ge w_{\text{bevel}}$): $t_{\text{edge}} = 0 \implies c_{\text{lens}} = 0$. The surface is optically flat so text stays razor-sharp and glare-free.
- At the **rim** ($d_{\text{edge}} = 0$): $t_{\text{edge}} = 1 \implies c_{\text{lens}} = 1$. Curvature peaks sharply, bending light dramatically.
- Using $\gamma > 1$ creates a **liquid meniscus** profile: flat center accelerating into a steep glass lip.

---

## 5. 3D Surface Normal Reconstruction ($\mathbf{N}$)

The shader promotes the 2D bevel profile into a 3D unit normal vector $\mathbf{N}$ facing the viewer $\mathbf{V} = (0, 0, 1)$.

### Interactive Hover / Press Modulation

$$
s_{\text{base}} = s_0 + \Delta_{\text{hover}}\,u_{\text{hover}} - \Delta_{\text{press}}\,u_{\text{pressed}}
$$

- Hovering slightly raises the meniscus tension (sharper reflections & refraction).
- Pressing gently flattens the lens (tactile compression).

### Exact Slope-to-Normal Mapping

$$
s = c_{\text{lens}} \cdot s_{\text{base}}
$$

$$
N_z = \sqrt{\max\!\big(0.02,\; 1 - \min(0.95,\; 0.55\,s^2)\big)}
$$

$$
\mathbf{N} = \operatorname{normalize}\!\big(\hat{e}_x\,s,\; \hat{e}_y\,s,\; N_z\big)
$$

**Why clamp $0.55\,s^2 \le 0.95$ and $N_z \ge \sqrt{0.02}$?**
It prevents grazing-angle division singularities at the outermost pixel while keeping steep rim normals ($\mathbf{N}_{xy}$ dominant) for strong Fresnel reflections and specular bands.

---

## 6. Refraction & RGB Chromatic Dispersion

This is the heart of the Liquid Glass illusion.

### Physical Motivation (Snell's Law)

Snell's law states:

$$
n_1 \sin\theta_i = n_2 \sin\theta_t
$$

For a viewer directly overhead ($\mathbf{V} = (0,0,1)$), a curved glass bevel of slope $s$ tilts the surface normal outward along $\hat{\mathbf{e}}$, pulling light rays **from deeper beneath the opposite side** — i.e., shifting the sample coordinate **inward along $-\hat{\mathbf{e}}$**.

Instead of running an expensive 3D raymarch, we map the screen-space UV directly and compute the exact inward meniscus displacement:

$$
\mathbf{u}_{\text{screen}} = \operatorname{clamp}\!\left(\frac{\mathbf{u}_{\text{rect.xy}} + \mathbf{p}}{\max(\mathbf{1},\, \mathbf{S}_{\text{screen}})},\; 0.001,\; 0.999\right)
$$

$$
\Delta \mathbf{p}_{\text{ref}} = -\hat{\mathbf{e}} \cdot c_{\text{lens}} \cdot k_{\text{ref}} \cdot \big(1 + 0.18\,u_{\text{hover}}\big)
$$

$$
\Delta \mathbf{u}_{\text{ref}} = \frac{\Delta \mathbf{p}_{\text{ref}}}{\max(\mathbf{1},\, \mathbf{S}_{\text{screen}})}
$$

- **Why the minus sign (`-edgeDir`)?**
  Because $\hat{\mathbf{e}}$ points **outward** from the widget center. Negating it bends rays **inward**, magnifying and wrapping the background around the glass rim just like a real convex water droplet or thick crystal edge.
- **Why scale by `c_lens`?**
  The center stays undistorted (`c_lens = 0`), while the curved lip pulls in distant wallpaper features (`c_lens -> 1`).

### RGB Chromatic Dispersion (Abbe-Style Wavelength Splitting)

Real glass has a slightly different **index of refraction (IOR)** for each wavelength — shorter wavelengths (blue) bend **more** than longer wavelengths (red):

$$
n_{\text{blue}} > n_{\text{green}} > n_{\text{red}}
$$

We simulate this directly by sampling the R, G, and B channels at **three slightly different refraction multipliers**:

$$
\mathbf{u}_R = \operatorname{clamp}\!\big(\mathbf{u}_{\text{screen}} + 0.82\,\Delta\mathbf{u}_{\text{ref}},\; 0.001,\; 0.999\big)
$$

$$
\mathbf{u}_G = \operatorname{clamp}\!\big(\mathbf{u}_{\text{screen}} + 1.00\,\Delta\mathbf{u}_{\text{ref}},\; 0.001,\; 0.999\big)
$$

$$
\mathbf{u}_B = \operatorname{clamp}\!\big(\mathbf{u}_{\text{screen}} + 1.20\,\Delta\mathbf{u}_{\text{ref}},\; 0.001,\; 0.999\big)
$$

That $\approx \pm 19\%$ spectral spread around green produces subtle, authentic prism rainbows **exclusively** along high-contrast edges caught inside the curved bevel — zero rainbow fringing in the flat interior.

---

## 7. Variable-Focus 9-Tap Optical Diffusion

If the entire widget were razor-sharp, text would become unreadable over noisy wallpapers. If the entire widget were heavily blurred, the rim lensing would look mushy.

So we **invert blur radius against curvature**:

$$
\sigma_{\text{blur}} = \operatorname{mix}(0.0075,\; 0.0004,\; c_{\text{lens}})
$$

- **Core** ($c_{\text{lens}} = 0$): creamy diffusion ($\sigma = 0.0075$ UV ≈ `14 px` on 1080p) for legibility.
- **Rim** ($c_{\text{lens}} = 1$): razor-sharp lensing ($\sigma = 0.0004$ UV) so refracted edges sparkle cleanly.

### 9-Tap Normalized Kernel

```glsl
vec3 sampleFrosted(vec2 uv, float spread) {
    vec2 o1 = vec2(spread, 0.0);
    vec2 o2 = vec2(0.0, spread);
    vec2 d1 = vec2(spread * 0.72,  spread * 0.72);
    vec2 d2 = vec2(spread * 0.72, -spread * 0.72);
    vec3 c = texture(uBackdrop, uv).rgb * 0.24;
    c += (texture(uBackdrop, uv + o1).rgb + texture(uBackdrop, uv - o1).rgb
        + texture(uBackdrop, uv + o2).rgb + texture(uBackdrop, uv - o2).rgb) * 0.12;
    c += (texture(uBackdrop, uv + d1).rgb + texture(uBackdrop, uv - d1).rgb
        + texture(uBackdrop, uv + d2).rgb + texture(uBackdrop, uv - d2).rgb) * 0.07;
    return c;
}
```

Check the weight sum (exact energy conservation):

$$
0.24 + 4 \times 0.12 + 4 \times 0.07 = 0.24 + 0.48 + 0.28 = 1.00
$$

And the diagonal factor $0.72 \approx \frac{1}{\sqrt{2}} \approx 0.7071$ makes the 8 outer taps sit cleanly on a **circle**, eliminating square box-blur artifacts.

---

## 8. Vibrancy Boost & Adaptive Frosted Tinting

Blurring and tinting naturally desaturate colors and make glass look "muddy gray." We apply a **Rec. 709 luminance-preserving saturation boost (+18%)**:

$$
Y = 0.2126\,R + 0.7152\,G + 0.0722\,B
$$

$$
\mathbf{C}_{\text{vib}} = \operatorname{clamp}\!\big(\operatorname{mix}(\mathbf{1}Y,\; \mathbf{C}_{\text{ref}},\; 1.18),\; 0,\; 1\big)
$$

Then we blend an adaptive tint that behaves differently for **crystal desktop glass** vs **overlay popups/HUDs** (controlled by `uPopupFrost`):

$$
m_{\text{core}} = 1 - 0.70\,c_{\text{lens}}
$$

$$
\alpha_{\text{crystal}} = \operatorname{mix}(0.10,\; 0.04,\; \operatorname{smoothstep}(0.25,\, 0.75,\, Y)) \cdot m_{\text{core}}
$$

$$
\alpha_{\text{popup}} = u_{\text{popupFrost}} \cdot (1 - 0.22\,c_{\text{lens}})
$$

$$
\alpha_{\text{total}} = \operatorname{clamp}\!\big(\max(\alpha_{\text{crystal}},\, \alpha_{\text{popup}}),\; 0,\; 0.88\big)
$$

$$
\mathbf{C}_{\text{tint}} =
\begin{cases}
(0.03,\, 0.04,\, 0.07) & u_{\text{popupFrost}} \le 0.01 \quad \text{(crystal mode)} \\
u_{\text{TintColor.rgb}} & u_{\text{popupFrost}} > 0.01 \quad \text{(adaptive light/dark frost)}
\end{cases}
$$

$$
\mathbf{C}_{\text{body}} = \operatorname{mix}(\mathbf{C}_{\text{vib}},\; \mathbf{C}_{\text{tint}},\; \alpha_{\text{total}})
$$

- On bright wallpapers (`regionLuma > 0.48`), `LiquidGlassSurface.qml` switches `uTintColor` to cool ice-white `(0.95, 0.97, 1.0)` and foreground text to `#0F172A`.
- On dark wallpapers, `uTintColor` follows `Theme.bgModal` with bright text.
- Notice `alpha_popup` fades slightly at the rim (`1 - 0.22 * c_lens`), keeping the outer glass lip optically transparent even on frosted modals!

---

## 9. Fresnel, Specular Lighting & Internal Caustics

### Schlick-Style Fresnel Rim

$$
F = \big(\operatorname{clamp}(1 - N_z,\; 0,\; 1)\big)^{2.8}
$$

Flat interiors have $N_z \approx 1 \implies F \approx 0$. Steep glass edges have smaller $N_z \implies F$ rises smoothly, catching theme tint and ambient light.

### Key Light (Blinn-Phong Overhead Shoulder)

With key light $\mathbf{L}_1 = \operatorname{normalize}(-0.30, -0.82, 0.49)$ and halfway vector $\mathbf{H}_1 = \operatorname{normalize}(\mathbf{L}_1 + \mathbf{V})$:

$$
\lambda_{\text{spec}} = \operatorname{mix}(1.0,\, 0.65,\, \operatorname{smoothstep}(0.40,\, 0.85,\, Y)) \cdot \begin{cases} 1.0 & u_{\text{popupFrost}} \le 0.01 \\ 0.45 & u_{\text{popupFrost}} > 0.01 \end{cases}
$$

$$
S_{\text{sharp}} = \max(0,\, \mathbf{N}\cdot\mathbf{H}_1)^{96} \cdot (0.50 + 0.18\,u_{\text{hover}}) \cdot \lambda_{\text{spec}}
$$

$$
S_{\text{soft}} = \max(0,\, \mathbf{N}\cdot\mathbf{H}_1)^{28} \cdot (0.14 + 0.07\,u_{\text{hover}}) \cdot \lambda_{\text{spec}}
$$

Using two exponents (`96` sharp glint + `28` silky shoulder) mimics real curved glass much better than a single lobe. Attenuating by $\lambda_{\text{spec}}$ over bright wallpapers prevents blown-out white glare.

### Opposite-Side Total Internal Reflection (Caustic Band)

Real light entering the top of a glass slab reflects internally and exits as a soft glowing band on the **bottom-right bevel**. We model this with a counter-light $\mathbf{L}_2 = \operatorname{normalize}(0.30, 0.80, 0.52)$ and a mid-bevel bandpass mask:

$$
\mathbf{H}_2 = \operatorname{normalize}(\mathbf{L}_2 + \mathbf{V})
$$

$$
B_{\text{caustic}} = \operatorname{smoothstep}(0.12,\, 0.55,\, t_{\text{edge}}) \cdot \big(1 - \operatorname{smoothstep}(0.75,\, 1.0,\, t_{\text{edge}})\big)
$$

$$
C_{\text{TIR}} = \Big(\max(0,\, \mathbf{N}\cdot\mathbf{H}_2)^{28} \cdot 0.34 + B_{\text{caustic}} \cdot F \cdot 0.24\Big) \cdot \lambda_{\text{caustic}}
$$

where $\lambda_{\text{caustic}} = 0.40$ on pills/arc cards, $0.55$ on frosted popups, and $1.0$ on desktop widgets.

### Crisp 1px Outer Edge Rim

$$
R_{\text{outer}} = \operatorname{smoothstep}(1.3,\, 0.25,\, d_{\text{edge}}) \cdot \big(0.24 + 0.30\,\max(0,\, \mathbf{N}_{xy}\cdot \mathbf{L}_{1,xy})\big)
$$

### Final Color Composition (Premultiplied Alpha)

$$
\mathbf{C}_{\text{final}} = \mathbf{C}_{\text{body}} + \mathbf{u}_{\text{accent}} \cdot (0.14\,F + 0.22\,C_{\text{TIR}}) + \mathbf{1} \cdot (S_{\text{soft}} + S_{\text{sharp}} + 0.55\,C_{\text{TIR}} + R_{\text{outer}})
$$

$$
\mathbf{fragColor} = \big(\operatorname{clamp}(\mathbf{C}_{\text{final}},\, 0,\, 1)\,\alpha_{\text{aa}},\;\; \alpha_{\text{aa}}\big) \cdot u_{\text{Opacity}}
$$

---

## 10. Bonus: The "Plastic" Fallback Mode (`liquid_glass.frag`)

When no backdrop texture is used (lighter mode / **Plastic** surface style), `liquid_glass.frag` uses a full **convex dome normal** instead of a meniscus bevel:

$$
d_{\text{norm}} = \operatorname{clamp}\!\left(\frac{d_{\text{edge}}}{r},\, 0,\, 1\right)
$$

$$
N_z = \sqrt{\max\!\big(0.001,\; 1 - (1 - d_{\text{norm}})^2\big)}, \qquad
\mathbf{N}_{xy} = \hat{\mathbf{e}} \cdot (1 - d_{\text{norm}})^{1.1} \cdot 0.85
$$

It skips texture reads entirely and blends a translucent jewel-toned body with Fresnel (`pow(1 - N.z, 3.5)`), overhead dual-lobe specular (`24` + `72`), and floor bounce (`32`).

---

## 11. Real-World Bugs We Solved to Get It Right

If you're rebuilding this for the web, these 4 subtle bugs made the biggest visual difference:

1. **Dark theme base bleeding behind bright images:**
   If the offscreen backdrop stage renders an opaque dark `Theme.bgBase` rectangle while the wallpaper image is still decoding asynchronously (`asynchronous: true`), the shader captures solid dark color while the UI's luminance probe already flipped text to dark `#0F172A` — creating unreadable dark-on-dark cards.
   *Fix:* Only show `Theme.bgBase` in Gradient mode, and load cached local media-art backdrops synchronously (`asynchronous: false`).
2. **Gradient mode mismatch:**
   The glass backdrop stage must mirror **everything** the background renders — including procedural ambient glow orbs and parallax offsets (`scale: 1.08`, synced `Translate`) — otherwise moving a widget in Gradient mode refracts the wrong hidden image.
3. **Glare & unreadable text on small pills / popups:**
   Applying full desktop refraction and specular strength to `36px` pills or dense modals washes out labels. Tightening `bevelW` + `lensCurve` exponent (`1.85`), attenuating specular by `luma`, and adding `uPopupFrost` solved legibility instantly.
4. **Hard white rim on light wallpapers:**
   Full-strength white specular over a white/cream wallpaper turns muddy. Attenuating specular by `smoothstep(0.40, 0.85, luma)` keeps glass crisp across both pitch-black and bright daylight scenes.

---

## 12. Porting Notes for a Website (WebGL2 / WebGPU)

Since WebGL2 doesn't expose raw pixels *behind* an HTML `<div>` directly to a custom fragment shader:

- **Option A — Canvas/WebGL Background + Overlay Planes:** Render your page wallpaper/gradient/media into a WebGL framebuffer (`uBackdrop`), then render each glass card quad using the exact GLSL above passing its DOM bounding rect as `uRect = (x, y, w, h)` and viewport as `uScreenSize`. *(Closest 1:1 match to our Quickshell pipeline!)*
- **Option B — SVG `<feDisplacementMap>` Fallback:** For DOM-only glass cards over arbitrary scrollable HTML, generate a radial meniscus normal map as a data-URI PNG/Canvas and apply it via an SVG filter referenced by `backdrop-filter: url(#liquid-glass)`.
- **Performance Tip:** The entire `apple_glass.frag` shader uses just **27 texture reads per pixel** (9 taps × 3 RGB channels) — easily 120 FPS on integrated GPUs. On mobile or large cards, you can cut that to **11 reads** by using the 9-tap frosted sample for green and single-tap offsets for R and B (virtually indistinguishable).

---

*Extracted directly from the Antigravity Quickshell shader pipeline.*
