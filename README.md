# HILO Analog

A native analog film effect for Adobe Premiere on Apple Silicon. Apply it to a clip or adjustment layer. Look presets load editable controls for film response, optical diffusion, grain and motion.

**6.1 beta** · macOS arm64 · SDR Rec.709 · experimental Metal acceleration

## Build and test

Install Apple's Command Line Tools and obtain the Adobe After Effects C++ SDK separately. Set AE_SDK to its Examples directory containing Headers, Resources and Util.

```sh
export AE_SDK="/path/to/AfterEffectsSDK/Examples"
bash build.sh test
```

The script generates Shader.hpp from Light.inc and Light.metal, builds an ad-hoc signed bundle and runs a simulated host test. It uses the SDK headers locally. No Adobe SDK or compiled plug-in is included.

## Install

Quit Adobe video apps. Copy only **HILO Analog 6.1.plugin** into the following folder, then restart Premiere.

```text
/Library/Application Support/Adobe/Common/Plug-ins/7.0/MediaCore/
```

Search for HILO Analog 6.1 in Effects. Older versions can remain installed. To uninstall, quit Adobe apps and remove this version's bundle.

## First grade

1. Choose a Look first. Changing it reloads the grouped slider values.
2. Keep Camera Input at Rec.709 for converted footage. Select a matching log input only for unconverted full-range signals.
3. Choose a Diffusion Filter and adjust Filter Strength. CineBloom uses its own grade menu.
4. Compare individual modules with their Enable switches. Return View to Full Image and Pass to All for the complete effect.

## Metal and testing

Metal Batch processes light scatter and lens softening in one command buffer with CPU fallback. Color, grain and movement run on CPU. This is a CPU-hosted effect with internal Metal kernels.

With Studio 500T and Mix at 100, select Metal Test. A green corner indicates a completed Metal batch. Orange indicates CPU processing or no active light effects. **Switch back to Metal Batch before export** to remove the marker.

Tests cover host callbacks, presets, alpha, bypass, timing and shared light calculations. A hardware frame count of zero means only the CPU and emulated kernels were tested. GPU speed and real-time playback are unverified.

Film and lens names describe creative approximations. The profiles are not measured reproductions. Input transform references are available at [Antler Post](https://antlerpost.com/colour-spaces/).
