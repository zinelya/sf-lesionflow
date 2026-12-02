process SEGMENTATION_LST_AI {
    tag "$meta.id"
    label 'process_gpu'
    container "${ task.ext.gpu ?
        "jqmcginnis/lst-ai:v2.0.0rc1" :
        "jqmcginnis/lst-ai:v2.0.0rc1-cpu"}"
    containerOptions((workflow.containerEngine == 'docker') ? '--entrypoint "" --user $(id -u):$(id -g)' : '')

    input:
    tuple val(meta), path(t1), path(flair)

    output:
    tuple val(meta), path("*__space-flair_label-WMlesion_desc-lst_mask.nii.gz") , emit: lesion_mask
    tuple val(meta), path("*__mask_lesion_stats.csv")                           , emit: lesion_stats  , optional: true
    tuple val(meta), path("*__space-flair_seg-WMlesion_desc-lst_probseg.nii.gz"), emit: probability_map
    tuple val(meta), path("*__space-flair_label-WMlesion_desc-lst_dseg.nii.gz") , emit: lesion_dseg      , optional: true
    tuple val(meta), path("*__annotated_lesion_stats.csv")                      , emit: lesion_stats_dseg, optional: true
    path "versions.yml", emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def prefix = task.ext.prefix ?: "${meta.id}"
    def device = task.ext.gpu ? "--device 0" : "--device cpu"
    def nthreads = task.ext.single_thread ? 1 : task.cpus
    def threshold = task.ext.threshold != null ? "--threshold ${task.ext.threshold}" : ""
    def lesion_threshold = task.ext.lesion_threshold != null ? "--lesion_threshold ${task.ext.lesion_threshold}" : ""
    def clipping = task.ext.clipping ? "--clipping ${task.ext.clipping}" : ""
    def stripped = task.ext.stripped ? "--stripped" : ""
    def segment_only = task.ext.segment_only ? "--segment_only" : ""
    def fast_mode = task.ext.fast_mode ? "--fast-mode" : ""

    """
    export OMP_NUM_THREADS=$nthreads
    export MKL_NUM_THREADS=$nthreads
    export OPENBLAS_NUM_THREADS=$nthreads
    export ITK_GLOBAL_DEFAULT_NUMBER_OF_THREADS=$nthreads

    lst \
        $device \
        --t1 $t1 \
        --flair $flair \
        --output lst_output \
        --temp lst_temp \
        --threads $nthreads \
        --probability_map \
        $threshold \
        $lesion_threshold \
        $clipping \
        $stripped \
        $segment_only \
        $fast_mode

    # LST-AI v2.0.0rc1 writes all results to lst_temp/, not lst_output/
    # Mask: *space-flair_seg-lst.nii.gz (lowercase flair)
    mv \$(ls lst_temp/*space-flair_seg-lst.nii.gz) ${prefix}__space-flair_label-WMlesion_desc-lst_mask.nii.gz

    # Stats CSV: absent when --segment_only is used
    if [[ -f lst_temp/lesion_stats.csv ]]; then
        mv lst_temp/lesion_stats.csv ${prefix}__mask_lesion_stats.csv
    fi

    # Probability map: *space-FLAIR_seg-lst_prob.nii.gz (uppercase FLAIR)
    mv \$(ls lst_temp/*space-FLAIR_seg-lst_prob.nii.gz) ${prefix}__space-flair_seg-WMlesion_desc-lst_probseg.nii.gz

    # Annotated segmentation: optional, only produced without --segment_only
    ANNOT=\$(ls lst_temp/*space-flair_desc-annotated_seg-lst.nii.gz 2>/dev/null || true)
    if [[ -n "\$ANNOT" ]]; then
        mv "\$ANNOT" ${prefix}__space-flair_label-WMlesion_desc-lst_dseg.nii.gz
        if [[ -f lst_temp/annotated_lesion_stats.csv ]]; then
            mv lst_temp/annotated_lesion_stats.csv ${prefix}__annotated_lesion_stats.csv
        fi
    fi

    rm -rf lst_temp lst_output

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        lst-ai: \$(pip show lst-ai 2>/dev/null | sed -n 's/^Version: //p')
    END_VERSIONS
    """

    stub:
    """
    lst -h

    touch test__space-flair_label-WMlesion_desc-lst_mask.nii.gz
    touch test__mask_lesion_stats.csv
    touch test__space-flair_seg-WMlesion_desc-lst_probseg.nii.gz

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        lst-ai: \$(pip show lst-ai 2>/dev/null | sed -n 's/^Version: //p')
    END_VERSIONS
    """
}
