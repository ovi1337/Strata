#!/bin/sh
# Qwen4-35B-A3B-UNCENSORED (dealignai GGUF) with Strata, on a Mac or Linux.  Windows: DEALIGN-QWEN4.bat.
#
#   ./dealign-qwen4.sh [--quant Q4_K_M|Q6_K|IQ2_XXS|Q8_0] [--dir DIR] [--no-vision] [setup.py options, e.g. --port 8095 --context 65536]
#
# 1. downloads the quant (and the picture reader) from huggingface.co/dealignai/Qwen4-35B-A3B-UNCENSORED-GGUF, resumable, SHA-256 checked
# 2. runs ./setup.sh for the Qwen4-35B-A3B family with that ONE file as both shards (--gguf-file shard1=F --gguf-file shard2=F):
#    the file holds the trunk and the PLE/engram table; setup prepares the trunk view and the pack and fetches the ready-made
#    q4_lite engine (Metal, CUDA, ROCm or SYCL) - nothing is compiled.
# Sizes: Q4_K_M 37 GB (32 GB Mac / 24 GB card), Q6_K 51 GB (48 GB Mac), IQ2_XXS 22 GB (16 GB), Q8_0 59 GB (64 GB Mac).
set -eu
ROOT=$(cd "$(dirname "$0")" && pwd)
REPO=dealignai/Qwen4-35B-A3B-UNCENSORED-GGUF
QUANT=Q4_K_M
DIR="$HOME/models/qwen4-35b-a3b-dealign"
VISION=1
while [ $# -gt 0 ]; do
  case "$1" in
    --quant) QUANT="$2"; shift 2 ;;
    --dir) DIR="$2"; shift 2 ;;
    --no-vision) VISION=0; shift ;;
    -h|--help) sed -n 2,11p "$0"; exit 0 ;;
    *) break ;;
  esac
done
case "$QUANT" in Q4_K_M|Q6_K|IQ2_XXS|Q8_0) ;; *) echo "unknown --quant $QUANT (Q4_K_M, Q6_K, IQ2_XXS, Q8_0)" >&2; exit 2 ;; esac
mkdir -p "$DIR"

fetch() {   # fetch <file in the repo>: resumable download, then the SHA-256 the Hub publishes for it
  name=$1; dst="$DIR/$name"
  want=$(curl -sf "https://huggingface.co/api/models/$REPO/paths-info/main" -d "paths=$name" | sed -n 's/.*"lfs":{"oid":"\([0-9a-f]\{64\}\)".*/\1/p')
  if [ -f "$dst.ok" ] && [ -n "$want" ] && [ "$(cat "$dst.ok")" = "$want" ]; then echo "  [ok] $name (checked before)"; return 0; fi
  echo "  downloading $name ..."
  curl -fL -C - --retry 5 --retry-delay 5 -o "$dst" "https://huggingface.co/$REPO/resolve/main/$name"
  if [ -z "$want" ]; then echo "  [!] no published SHA-256 for $name: not checked"; return 0; fi
  echo "  checking $name (SHA-256) ..."
  got=$( (shasum -a 256 "$dst" 2>/dev/null || sha256sum "$dst") | cut -d' ' -f1)
  [ "$got" = "$want" ] || { echo "  [X] $name: SHA-256 $got, expected $want - delete it and run this again" >&2; exit 1; }
  echo "$want" > "$dst.ok"
  echo "  [ok] $name"
}

echo "== Qwen4-35B-A3B-UNCENSORED $QUANT -> $DIR"
FILE="Qwen4-35B-A3B-$QUANT.gguf"
fetch "$FILE"
if [ "$VISION" = 1 ]; then fetch mmproj-Qwen4-35B-A3B-BF16.gguf; fi

cd "$ROOT"
# --model UD-Q4_K_XL names the GGUF build path of the family (one engine, one preparation); the files are the ones given here
exec ./setup.sh --family qwen4-35b-a3b --model UD-Q4_K_XL --gguf-dir "$DIR" \
     --gguf-file "shard1=$DIR/$FILE" --gguf-file "shard2=$DIR/$FILE" --mtp off "$@"
