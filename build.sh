#!/bin/bash
set -eu
cd "$(dirname "$0")"
mkdir -p build
export DEVELOPER_DIR=/Library/Developer/CommandLineTools
SDK="${AE_SDK:-../AfterEffectsSDK/Examples}"
P="HILO Analog 6.1.plugin/Contents"
mkdir -p "$P/MacOS" "$P/Resources"
cp Info.plist "$P/Info.plist"
Rez HILO.r -useDF -d __MACH__ -d __arm64__ -i "$SDK/Headers" -i "$SDK/Resources" -o "$P/Resources/HILO Analog 6.1.rsrc"
flags=(-std=c++17 -O3 -fobjc-arc -fblocks -fvisibility=hidden -I"$SDK/Headers" -I"$SDK/Headers/SP" -I"$SDK/Util" -framework Foundation -framework Metal -framework MetalPerformanceShaders -framework CoreFoundation -Wno-deprecated-declarations -Wno-multichar)
{ echo 'static const char lightSource[] = R"HILO('; echo "#include <metal_stdlib>"; echo "using namespace metal;"; echo "#define RO device const"; echo "#define RW device"; cat Light.inc Light.metal; echo ')HILO";'; } > Shader.hpp
clang++ "${flags[@]}" -bundle HILO.mm -o "$P/MacOS/HILO Analog 6.1"
codesign --force --sign - "HILO Analog 6.1.plugin"
codesign --verify --strict "HILO Analog 6.1.plugin"
if [[ "${1:-}" == test ]]; then clang++ "${flags[@]}" Test.mm -o build/test61 && build/test61; fi
