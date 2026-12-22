#!/bin/bash
# Imágenes con FLUX.1-schnell (Apache 2.0) en el procesador de la máquina de GitHub, sin cupos: ~10 min por imagen.
# gen.sh <pedidos.json> [i]  (i = solo ese pedido; si no existe, no hace nada)
set -e
mkdir -p out
[ -n "$2" ] && [ "$(python3 -c "import json;print(len(json.load(open('$1')))>$2)")" = False ] && exit 0
B=https://huggingface.co
mkdir -p m out; cd m
get(){ [ -f "$2" ] || curl -sSL --retry 5 -o "$2" "$B/$1"; ls -la "$2"; }
get city96/FLUX.1-schnell-gguf/resolve/main/flux1-schnell-Q4_K_S.gguf flux.gguf
get city96/t5-v1_1-xxl-encoder-gguf/resolve/main/t5-v1_1-xxl-encoder-Q4_K_M.gguf t5.gguf
get comfyanonymous/flux_text_encoders/resolve/main/clip_l.safetensors clip_l.safetensors
get Comfy-Org/Lumina_Image_2.0_Repackaged/resolve/main/split_files/vae/ae.safetensors ae.safetensors
cd ..
git clone -q --depth 1 --recursive https://github.com/leejet/stable-diffusion.cpp sdc
cmake -S sdc -B sdc/build -DCMAKE_BUILD_TYPE=Release >/dev/null
cmake --build sdc/build -j4 --target sd-cli >build.log 2>&1 || cmake --build sdc/build -j4 >build.log 2>&1
BIN=$(find sdc/build/bin -type f -executable \( -name sd-cli -o -name sd \) | head -1); echo "BIN $BIN"
python3 - "$1" "$BIN" "$2" <<'P'
import json,sys,subprocess,time
L=json.load(open(sys.argv[1])); L=[L[int(sys.argv[3])]] if sys.argv[3] else L
for p in L:
    t=time.time()
    c=[sys.argv[2],"--diffusion-model","m/flux.gguf","--vae","m/ae.safetensors","--clip_l","m/clip_l.safetensors","--t5xxl","m/t5.gguf","-p",p["prompt"],
       "--cfg-scale","1.0","--sampling-method","euler","--steps",str(p.get("pasos",4)),"-W",str(p["w"]),"-H",str(p["h"]),"-s",str(p["seed"]),"-t","4","-o","out/%s.png"%p["nombre"]]
    r=subprocess.run(c,capture_output=True,text=True)
    print(p["nombre"],r.returncode,int(time.time()-t),"s",flush=True)
    open("out/registro.txt","a").write("%s %s %ds\n%s\n"%(p["nombre"],r.returncode,time.time()-t,(r.stdout+r.stderr)[-1500:]))
P
