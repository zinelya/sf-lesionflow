# Container Recipes & Build Registry for sf-lesionflow

This directory contains Dockerfiles, build instructions, and provenance records for the 14 lesion segmentation algorithms integrated into `sf-lesionflow`.

---

## 1. Master Container Registry

| Pipeline Process | Directory | Image | Build Type | Model Weights Sourcing |
| :--- | :--- | :--- | :--- | :--- |
| `SEGMENTATION_LST_AI` | — | `jqmcginnis/lst-ai:v2.0.0rc1-cpu` | Upstream Public | Pre-baked in upstream image |
| `SEGMENTATION_FLAMES` | [`flames/`](flames/) | `frheault/sf-lesionflow-flames:1.0.0` | Custom Dockerfile | Auto-fetched from [Zenodo Record 17955359](https://zenodo.org/records/17955359/files/Dataset004_WML.zip) |
| `SEGMENTATION_TRUENET` | [`truenet/`](truenet/) | `frheault/sf-lesionflow-truenet:1.0.0` | Custom Dockerfile | **Pre-download required** ([Google Drive](https://drive.google.com/drive/folders/1iqO-hd27NSHHfKun125Rt-2fh1l9EiuT)) |
| `SEGMENTATION_FAST_OUTLIER` | [`fast_outlier/`](fast_outlier/) | `frheault/sf-lesionflow-fast_outlier:1.0.0` | Custom Dockerfile | None (Unsupervised FSL + Python math) |
| `SEGMENTATION_WMH_SYNTHSEG` | — | `stanislasthoumyre/wmh-synthseg-minimal:1.0.0` | Custom Public | Pre-baked in DockerHub image |
| `SEGMENTATION_EMORY_ROBUST` | [`emory_robust/`](emory_robust/) | `emorycn2l/emory_robust_wmh:v1.2` | Upstream Public | Pre-baked in DockerHub image (~25 GB) |
| `SEGMENTATION_MARS_WMH` | [`mars_wmh/`](mars_wmh/) | `ghcr.io/miac-research/wmh-nnunet:1.0.2` | Upstream Public | Pre-baked in MIAC GHCR image |
| `SEGMENTATION_HYPERMAPP3R` | [`hypermapp3r/`](hypermapp3r/) | `mgoubran/hypermapper:latest` | Upstream Public | Pre-baked in DockerHub image |
| `SEGMENTATION_SAMSEG` | [`samseg/`](samseg/) | `freesurfer/freesurfer:7.4.1` | Upstream Public | Pre-baked in official FreeSurfer image |
| `SEGMENTATION_SEGCSVD` | [`segcsvd/`](segcsvd/) | `frheault/sf-lesionflow-segcsvd:rc03` | Custom (pre-built, no local source) | Pre-baked in image |
| `SEGMENTATION_BAWIL` | [`bawil/`](bawil/) | `frheault/sf-lesionflow-bawil:1.0.0` | Custom Dockerfile | Auto-fetched from [Hugging Face](https://huggingface.co/Bawil/wmh_leverage_normal_abnormal_segmentation) |
| `SEGMENTATION_MIMOSA` | [`mimosa/`](mimosa/) | `frheault/sf-lesionflow-mimosa:1.0.0` | Custom Dockerfile | Pretrained model (`mimosa_model_No_PD_T2`) bundled in `mimosa` R package, on `adigherman/neuroconductor-release` |
| `SEGMENTATION_SHIVAI` | — | `stanislasthoumyre/shivai:2.0.0` | Custom Public | Pre-baked in DockerHub image |
| `SEGMENTATION_MINDGLIDE` | [`mindglide/`](mindglide/) | `frheault/sf-lesionflow-mindglide:1.0.0` | Custom Dockerfile | Auto-fetched from [Hugging Face](https://huggingface.co/MS-PINPOINT/mindglide), baked in at build time |

---

## 2. Pushing Custom Images to DockerHub

After rebuilding a custom image locally, retag and push manually:

```bash
# Login once
docker login -u frheault

# Example: retag local build to DockerHub name and push
docker tag ms_chus/flames:latest frheault/sf-lesionflow-flames:1.0.0
docker push frheault/sf-lesionflow-flames:1.0.0
```

Keep version tags in sync with the `container` directives in `lib/AlgorithmSelection.groovy`.

---

## 3. Build Instructions for Custom Containers

### A. FLAMeS (`frheault/sf-lesionflow-flames:1.0.0`)
Build the FLAMeS container. The build process installs PyTorch CPU and downloads the 5-fold model weights from Zenodo:
```bash
docker build -t ms_chus/flames:latest dockerfiles/flames/
docker tag ms_chus/flames:latest frheault/sf-lesionflow-flames:1.0.0
```

### B. TrueNet (`frheault/sf-lesionflow-truenet:1.0.0`)
Download TrueNet weights from Google Drive into the build context before building the image:
```bash
# 1. Install gdown if needed
pip install gdown

# 2. Download Oxford TrueNet model weights
gdown --folder https://drive.google.com/drive/folders/1iqO-hd27NSHHfKun125Rt-2fh1l9EiuT -O dockerfiles/truenet/models

# 3. Build the Docker image
docker build -t ms_chus/truenet:latest dockerfiles/truenet/
docker tag ms_chus/truenet:latest frheault/sf-lesionflow-truenet:1.0.0
```
Note: `.gitignore` excludes `dockerfiles/truenet/models/` from version control.

### C. FAST Outlier (`frheault/sf-lesionflow-fast_outlier:1.0.0`)
Build the unsupervised FAST outlier container:
```bash
docker build -t ms_chus/fast_outlier:latest dockerfiles/fast_outlier/
docker tag ms_chus/fast_outlier:latest frheault/sf-lesionflow-fast_outlier:1.0.0
```

### D. MIMoSA (`frheault/sf-lesionflow-mimosa:1.0.0`)
Build the MIMoSA container on `adigherman/neuroconductor-release`. The base image includes R, FSL, and the pre-installed `mimosa` package:
```bash
docker build -t ms_chus/mimosa:latest dockerfiles/mimosa/
docker tag ms_chus/mimosa:latest frheault/sf-lesionflow-mimosa:1.0.0
```

### E. BAWIL (`frheault/sf-lesionflow-bawil:1.0.0`)
Build the BAWIL container. The build process downloads the pretrained Keras model from Hugging Face. Consult [`bawil/README.md`](bawil/) for dependency details:
```bash
docker build -t ms_chus/bawil:latest dockerfiles/bawil/
docker tag ms_chus/bawil:latest frheault/sf-lesionflow-bawil:1.0.0
```

### F. SegCSVD (`frheault/sf-lesionflow-segcsvd:rc03`)
SegCSVD has no local Dockerfile — it is sourced from a pre-existing image. Once available locally:
```bash
docker tag segcsvd_rc03:latest frheault/sf-lesionflow-segcsvd:rc03
docker push frheault/sf-lesionflow-segcsvd:rc03
```

### G. mindGlide (`frheault/sf-lesionflow-mindglide:1.0.0`)
Build the mindGlide container. The build process installs PyTorch with CUDA 11.8 support, MONAI, mindGlide v1.3.0, and bakes in model weights from Hugging Face (`MS-PINPOINT/mindglide`). Consult [`mindglide/README.md`](mindglide/) for architecture and validation details:
```bash
docker build -t frheault/sf-lesionflow-mindglide:1.0.0 dockerfiles/mindglide/
```

---

## 4. Pulling Upstream and Custom Public Images

Pull pre-compiled images for algorithms that use external or pre-pushed public images:

```bash
# LST-AI (official upstream image, v2.0.0rc1 CPU)
docker pull jqmcginnis/lst-ai:v2.0.0rc1-cpu

# WMH-SynthSeg minimal (custom public image)
docker pull stanislasthoumyre/wmh-synthseg-minimal:1.0.0

# SHiVAi (custom public image)
docker pull stanislasthoumyre/shivai:2.0.0

# Emory Robust WMH (~25 GB)
docker pull emorycn2l/emory_robust_wmh:v1.2

# MARS-WMH
docker pull ghcr.io/miac-research/wmh-nnunet:1.0.2

# HyperMapp3r
docker pull mgoubran/hypermapper:latest

# FreeSurfer (SAMSEG + PREPROC_SYNTHSEG)
docker pull freesurfer/freesurfer:7.4.1

# SegCSVD
docker pull frheault/sf-lesionflow-segcsvd:rc03
```

---

## 5. Standard Operating Procedure (SOP): Adding a New Algorithm

Follow these steps to integrate a new algorithm into `sf-lesionflow`:

1. **Create Subdirectory**:
   Create a directory for the algorithm using lowercase snake_case:
   ```bash
   mkdir -p dockerfiles/<new_algo>/
   ```

2. **Add Dockerfile & Sourcing**:
   * Custom container: add `dockerfiles/<new_algo>/Dockerfile`. Fetch model weights from permanent public URLs (Zenodo, OSF, Hugging Face, or GitHub Releases).
   * Existing image: add `dockerfiles/<new_algo>/README.md` documenting image source, size, base image, and citations.

3. **Build & Push to DockerHub**:
   ```bash
   docker build -t ms_chus/<new_algo>:latest dockerfiles/<new_algo>/
   docker tag ms_chus/<new_algo>:latest frheault/sf-lesionflow-<new_algo>:<version>
   docker push frheault/sf-lesionflow-<new_algo>:<version>
   ```

4. **Update this Master README**:
   * Add the process entry to the **Master Container Registry** table in Section 1.
   * Add build commands to Section 3 or pull commands to Section 4.

5. **Wire into Nextflow**:
   * Add the algorithm identifier to `lib/AlgorithmSelection.groovy`.
   * Add process routing to `nextflow.config` and `conf/base.config`.
   * Add the image to `PUBLIC_IMAGES` in `dockerfiles/build_offline_containers.sh`.
