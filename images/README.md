# MolCrafts prebuilt images

Every toolchain feature, preinstalled. Use these when you want one image for the whole ecosystem instead of composing features per repo.

| Image | Platforms | Base | Adds over the other |
|---|---|---|---|
| `ghcr.io/molcrafts/devcontainers/images/molcrafts-cpu` | `linux/amd64`, `linux/arm64` | Ubuntu 24.04 | — |
| `ghcr.io/molcrafts/devcontainers/images/molcrafts-cuda` | `linux/amd64` | **`nvidia/cuda:*-cudnn-devel-ubuntu24.04`** | nvcc · toolkit · cuDNN from NVIDIA |

```jsonc
{ "image": "ghcr.io/molcrafts/devcontainers/images/molcrafts-cpu:1" }
```

```jsonc
{
  "image": "ghcr.io/molcrafts/devcontainers/images/molcrafts-cuda:1",
  "hostRequirements": { "gpu": "optional" }
}
```

Tags: `latest`, the [`VERSION`](VERSION) file, and the commit SHA.

## What is in them

**CPU base:** `mcr.microsoft.com/devcontainers/base:ubuntu-24.04`  
**CUDA base:** `nvidia/cuda:12.8.1-cudnn-devel-ubuntu24.04` (official NVIDIA devel + cuDNN — not the broken `devcontainers/features/nvidia-cuda` package install on bare Ubuntu)

Both then add:

- `common-utils` (zsh as default shell), `git`, `github-cli`
- `node:1` at major **22**
- `python` — uv, CPython 3.14, ruff, ty, prek
- `rust` — rustfmt, clippy, rust-src, wasm32-unknown-unknown, wasm-pack, maturin
- `node` — corepack, biome
- `native` — CMake ≥ 4, Ninja, clang tooling, ccache, Doxygen
- `torch` — uv `torch-backend` resolution (`cpu` in the CPU image, `auto` in the CUDA image)

## PyTorch is not preinstalled

This is deliberate.

We do **not** use `nvcr.io/nvidia/pytorch` as the base: that image pins Python to whatever NGC ships (behind the 3.14 the ecosystem targets) and costs ~10 GB before a single MolCrafts tool is installed. Worse, a torch in the base image is a *different* environment from the project's `.venv`, and molnex links against torch at build time via `find_package(Torch)`. Two torches on one machine is an ABI mismatch waiting to happen.

The CUDA image uses NVIDIA's **CUDA toolkit** image only (`nvidia/cuda:…-cudnn-devel-…`) so `nvcc` / cuDNN come from the vendor, while torch still comes from `uv sync`.

Instead, resolution is preconfigured and the project's own lockfile owns the version:

```bash
uv sync --extra dev     # pulls the right wheel variant, no flags needed
```

The images mount a named volume at `~/.cache/uv`, so that download happens once and survives rebuilds. Same for the cargo registry and the npm cache.

## GPU access

`molcrafts-cuda` declares `"hostRequirements": {"gpu": "optional"}` rather than hardcoding `runArgs: ["--gpus", "all"]`. The CLI passes the GPU through when the host has one and still opens the container when it does not — the old config made the image unopenable on any machine without the NVIDIA runtime.

Verify inside the container:

```bash
nvidia-smi
nvcc --version
uv run python -c "import torch; print(torch.cuda.is_available())"   # after uv sync
```

## Building locally

```bash
devcontainer build --workspace-folder images/molcrafts-cpu --image-name molcrafts-cpu:local
```

This pulls the MolCrafts features from ghcr, so local edits under `features/src/` are **not** picked up. To test a feature change, use `devcontainer features test ./features -f <id>` instead.

## Releasing

`.github/workflows/release.yml` on a `v*` tag pushed to MolCrafts (the tag must point at a commit on `master`): publish features → verify meta-features against the fresh publish → build and push both images. Bump [`VERSION`](VERSION) first; it names the image tag. A `workflow_dispatch` run is a dry run that publishes nothing.
