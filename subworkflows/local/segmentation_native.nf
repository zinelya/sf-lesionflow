// Phase 2 (Native) Subworkflow: Level A Independent Algorithm Execution
//
// Runs the 6 native-compatible algorithms directly on raw BIDS data —
// no MNI registration, no skull-stripping from the pipeline's side.
// Each algorithm handles its own preprocessing.
//
// Activated with --native_space.  LESION_FINALIZE is applied here using
// the raw FLAIR as the reference template and no brain mask.

include { SEGMENTATION_WMH_SYNTHSEG } from '../../modules/local/segmentation/wmh_synthseg/main'
include { SEGMENTATION_SHIVAI        } from '../../modules/local/segmentation/shivai/main'
include { SEGMENTATION_LST_AI         } from '../../modules/local/segmentation/lst_ai/main'
include { SEGMENTATION_SAMSEG        } from '../../modules/local/segmentation/samseg/main'
include { SEGMENTATION_MARS_WMH      } from '../../modules/local/segmentation/mars_wmh/main'
include { SEGMENTATION_MINDGLIDE     } from '../../modules/local/segmentation/mindglide/main'
include { LESION_FINALIZE            } from '../../modules/local/lesion_finalize'

workflow SEGMENTATION_NATIVE {
    take:
    ch_t1          // channel: [meta, t1]       — raw BIDS T1w
    ch_flair       // channel: [meta, flair]    — raw BIDS FLAIR
    ch_fs_license  // channel: single-value     — FreeSurfer license (SAMSEG)

    main:

    // Helper: merge binary + probability outputs and tag with algorithm name.
    // Keeps only entries where the binary mask is present (ext.when may silence
    // an algorithm, producing no output items).
    def tagged = { String algo, ch_bin, ch_prob ->
        ch_bin.join(ch_prob, remainder: true)
              .filter  { it[1] != null }
              .map     { meta, bin, prob -> [meta, algo, bin, prob ?: []] }
    }

    // --- WMH-SynthSeg (raw unstripped FLAIR) ---
    SEGMENTATION_WMH_SYNTHSEG(ch_flair)

    // --- SHIVA-WMH (raw T1 + raw FLAIR; SWI not available → empty slot) ---
    SEGMENTATION_SHIVAI(
        ch_t1.join(ch_flair)
             .map { meta, t1, flair -> [meta, t1, flair, []] }
    )

    // --- LST-AI (raw T1 + raw FLAIR; ext.stripped=false → HD-BET skull-strip internally) ---
    SEGMENTATION_LST_AI(ch_t1.join(ch_flair))

    // --- SAMSEG (raw T1 + raw FLAIR + FS license) ---
    SEGMENTATION_SAMSEG(
        ch_t1.join(ch_flair)
             .combine(ch_fs_license)
    )

    // --- MARS-WMH (raw T1 + raw FLAIR) ---
    SEGMENTATION_MARS_WMH(ch_t1.join(ch_flair))

    // --- mindGlide (raw FLAIR) ---
    SEGMENTATION_MINDGLIDE(ch_flair)

    // --- Merge all algorithm outputs into one labelled channel ---
    ch_lesions_native = tagged.call('wmh_synthseg', SEGMENTATION_WMH_SYNTHSEG.out.binary_mask, SEGMENTATION_WMH_SYNTHSEG.out.probability_map)
        .mix(tagged.call('shivai',    SEGMENTATION_SHIVAI.out.binary_mask,    SEGMENTATION_SHIVAI.out.probability_map))
        .mix(tagged.call('lst_ai',    SEGMENTATION_LST_AI.out.lesion_mask,    SEGMENTATION_LST_AI.out.probability_map))
        .mix(tagged.call('samseg',    SEGMENTATION_SAMSEG.out.binary_mask,    SEGMENTATION_SAMSEG.out.probability_map))
        .mix(tagged.call('mars_wmh',  SEGMENTATION_MARS_WMH.out.binary_mask,  SEGMENTATION_MARS_WMH.out.probability_map))
        .mix(tagged.call('mindglide', SEGMENTATION_MINDGLIDE.out.binary_mask, SEGMENTATION_MINDGLIDE.out.probability_map))

    // Grid check, dtype normalization, BIDS naming & JSON sidecar.
    // No brain masking in native mode (brainmask=[]).
    // Raw FLAIR is used as the voxel-grid reference template.
    ch_finalize_in = ch_lesions_native
        .combine(ch_flair, by: 0)
        .map { meta, algo, binary, prob, flair -> [meta, algo, binary, prob, [], flair] }

    LESION_FINALIZE(ch_finalize_in)

    emit:
    // Raw per-algorithm outputs — caller (main.nf) groups with groupSorted using
    // the parse-time active_algorithms.size() constant (same pattern as SEGMENTATION).
    lesion_finalize_masks    = LESION_FINALIZE.out.mask     // [meta, algo, mask]
    lesion_finalize_sidecars = LESION_FINALIZE.out.sidecar  // [meta, algo, sidecar]
}
