# Qwen4-35B-A3B-UNCENSORED (dealignai GGUF) with Strata

[dealignai/Qwen4-35B-A3B-UNCENSORED-GGUF](https://huggingface.co/dealignai/Qwen4-35B-A3B-UNCENSORED-GGUF) is a single-file GGUF of
Qwen4-35B-A3B (arch `qwen4exp`, 40 blocks, the PLE/engram table embedded, no in-file MTP block). `terminal/tools/qwen4_intake.py --hf`
reads it as **case B**: shape `q4_lite`, every quant type (Q4_K, Q6_K, Q5_1, BF16) supported on CUDA, HIP, SYCL and Metal.

Strata's setup knows Qwen4's GGUF build under Unsloth's two-shard names. The launchers below hand it the one dealignai file as both
shards (`--gguf-file shard1=F --gguf-file shard2=F`): setup writes the 40-block trunk view and the pack, reads the PLE table from the
original file (`--ple-gguf`), and fetches Strata's ready-made, signed q4_lite engine for the machine. Nothing is compiled.

## Run it

| | |
| --- | --- |
| **Windows** | `DEALIGN-QWEN4.bat` (or `DEALIGN-QWEN4.bat Q6_K --port 8095`) |
| **Mac / Linux** | `./dealign-qwen4.sh` (or `./dealign-qwen4.sh --quant Q6_K --port 8095`) |

The launcher downloads the quant and the picture reader into `~/models/qwen4-35b-a3b-dealign` (Windows: `%USERPROFILE%\models\...`,
`DEALIGN_DIR` overrides it), resumable and checked against the SHA-256 the Hub publishes, then runs `START-HERE.bat` / `setup.sh`.
Every option after the quant goes to setup (`--port`, `--context`, `--effort off|low|high|xhigh`, `--no-start`, ...).

| Quant | File | Fits |
| --- | ---: | --- |
| IQ2_XXS | 22 GB | 16 GB Mac / 12-16 GB card |
| **Q4_K_M** (default) | 37 GB | 32 GB Mac / 24 GB card |
| Q6_K | 51 GB | 48 GB Mac / 32 GB card |
| Q8_0 | 59 GB | 64 GB Mac / 48 GB card |

Setup also writes about 23 GB of prepared files (the trunk view and the pack) beside Strata's data. Switching quants: use a fresh
`--data-dir`, or delete the old pack (`packs/qwen4-35b-a3b-ud-q4_k_xl`), so the pack is made again from the new file.

The server is Strata's: OpenAI API on `http://127.0.0.1:<port>/v1`, Anthropic API on `/v1/messages`, chat page on `/`.

## Measured

Apple M4 Pro, 48 GB, macOS 27.2, Q4_K_M, 32K context, MTP off: 35-49 tok/s decode, about 70-85 tok/s prompt reading, about 2 minutes
to load. Answers checked by hand (code, German, arithmetic).

## Not wired yet

- **MTP drafting.** The Metal engine reads Strata's `MTP.strata` layout; dealignai's `mtp-*.gguf` is not converted. The launchers pass
  `--mtp off`; plain decode uses `--spec 2` lookup drafting.
- **DFlash2.** Blocked in Strata's engine for the Qwen4 geometry (docs/QWEN4_35B.md section 13).

## Release assets

The `Release` workflow (`.github/workflows/dealign-release.yml`, on a `dealign-v*` tag) builds the q4_lite engine from this tree for
macOS arm64 (Metal, `tools/packaging/mac/build_engine.sh` with `SHAPE=q4_lite`) and Windows x64 (CUDA 13,
`tools/packaging/build_cuda_windows.py cuda13` with `SHAPE=q4_lite`) and attaches them with the launchers and `SHA256SUMS.txt`.
These packages are **unsigned** (the launchers keep using Strata's signed engine). On a Mac, run
`xattr -dr com.apple.quarantine <folder>` after unpacking one.
