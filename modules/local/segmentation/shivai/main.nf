process SEGMENTATION_SHIVAI {
    tag "$meta.id"
    label 'process_gpu'
    container 'stanislasthoumyre/shivai:2.0.0'

    input:
    tuple val(meta), path(t1), path(flair), path(swi)

    output:
    tuple val(meta), path("${meta.id}__space-flair_seg-wmh_desc-shivai_dseg.nii.gz")     , emit: binary_mask
    tuple val(meta), path("${meta.id}__space-flair_seg-wmh_desc-shivai_probseg.nii.gz")  , emit: probability_map , optional: true
    path "versions.yml"                                                                  , emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def input_type        = task.ext.input_type                                                                      ?: 'standard'
    // When ext.use_cpu is explicitly false (GPU mode), default brain_seg to shiva_gpu.
    // ext.brain_seg always wins if set explicitly.
    def use_cpu_flag      = task.ext.use_cpu != null ? task.ext.use_cpu : true
    def use_cpu           = use_cpu_flag ? '--use_cpu' : ''
    def brain_seg         = task.ext.brain_seg                                                                       ?: (use_cpu_flag ? 'shiva' : 'shiva_gpu')
    def threshold         = task.ext.threshold         != null ? "--threshold ${task.ext.threshold}"               : ''
    def threshold_pvs     = task.ext.threshold_pvs     != null ? "--threshold_pvs ${task.ext.threshold_pvs}"       : ''
    def threshold_wmh     = task.ext.threshold_wmh     != null ? "--threshold_wmh ${task.ext.threshold_wmh}"       : ''
    def threshold_cmb     = task.ext.threshold_cmb     != null ? "--threshold_cmb ${task.ext.threshold_cmb}"       : ''
    def threshold_lac     = task.ext.threshold_lac     != null ? "--threshold_lac ${task.ext.threshold_lac}"       : ''
    def min_pvs_size      = task.ext.min_pvs_size      != null ? "--min_pvs_size ${task.ext.min_pvs_size}"         : ''
    def min_wmh_size      = task.ext.min_wmh_size      != null ? "--min_wmh_size ${task.ext.min_wmh_size}"         : ''
    def min_cmb_size      = task.ext.min_cmb_size      != null ? "--min_cmb_size ${task.ext.min_cmb_size}"         : ''
    def min_lac_size      = task.ext.min_lac_size      != null ? "--min_lac_size ${task.ext.min_lac_size}"         : ''
    def final_dimensions  = task.ext.final_dimensions          ? "--final_dimensions ${task.ext.final_dimensions}" : ''
    def voxels_size       = task.ext.voxels_size               ? "--voxels_size ${task.ext.voxels_size}"           : ''
    def voxels_tolerance  = task.ext.voxels_tolerance          ? "--voxels_tolerance ${task.ext.voxels_tolerance}" : ''
    def threads           = task.ext.single_thread             ? 1                                                 : (task.ext.ai_threads ?: task.cpus)
    """
    export OMP_NUM_THREADS=${threads}
    export ITK_GLOBAL_DEFAULT_NUMBER_OF_THREADS=${threads}
    export PATH="/opt/shivai-venv/bin:/opt/SynthSeg/scripts:/opt/ants-2.4.3/bin:\$PATH"

    mkdir -p shiva_input/${meta.id}/t1
    cp ${t1} shiva_input/${meta.id}/t1/T1.nii.gz

    if [[ -f "${flair}" ]]; then
        mkdir -p shiva_input/${meta.id}/flair
        cp ${flair} shiva_input/${meta.id}/flair/FLAIR.nii.gz
    fi

    if [[ -f "${swi}" ]]; then
        mkdir -p shiva_input/${meta.id}/swi
        cp ${swi} shiva_input/${meta.id}/swi/SWI.nii.gz
    fi

    shiva \
        --in shiva_input \
        --out shiva_out \
        --prediction WMH \
        --input_type ${input_type} \
        --brain_seg ${brain_seg} \
        --model /opt/shivai/models \
        --config /opt/shivai/shiva_config.yaml \
        ${use_cpu} \
        ${threshold} \
        ${threshold_pvs} \
        ${threshold_wmh} \
        ${threshold_cmb} \
        ${threshold_lac} \
        ${min_pvs_size} \
        ${min_wmh_size} \
        ${min_cmb_size} \
        ${min_lac_size} \
        ${final_dimensions} \
        ${voxels_size} \
        ${voxels_tolerance}

    for seg in pvs wmh lac; do
        seg_dir="shiva_out/results/segmentations/\${seg}_segmentation/${meta.id}"
        if [[ -f "\${seg_dir}/labelled_\${seg}_flair-native-space.nii.gz" ]]; then
            cp "\${seg_dir}/labelled_\${seg}_flair-native-space.nii.gz" \
               "${meta.id}__space-flair_seg-\${seg}_desc-shivai_dseg.nii.gz"
        elif [[ -f "\${seg_dir}/labelled_\${seg}_t1-native-space.nii.gz" ]]; then
            cp "\${seg_dir}/labelled_\${seg}_t1-native-space.nii.gz" \
               "${meta.id}__space-t1_seg-\${seg}_desc-shivai_dseg.nii.gz"
        fi
    done

    find shiva_out/results/segmentations/wmh_segmentation/${meta.id} \\
        -name "*wmh_map.nii.gz" \\
        -exec cp {} ${meta.id}__space-flair_seg-wmh_desc-shivai_probseg.nii.gz  \\; 2>/dev/null || true

    cmb_file="shiva_out/results/segmentations/cmb_segmentation_swi-space/${meta.id}/labelled_cmb_swi-native-space.nii.gz"
    if [[ -f "\${cmb_file}" ]]; then
        cp "\${cmb_file}" "${meta.id}__space-swi_seg-cmb_desc-shivai_dseg.nii.gz"
    fi

    if [[ -f "$flair" ]]; then
        for seg in pvs wmh lac; do
            out="${meta.id}__space-flair_seg-\${seg}_desc-shivai_dseg.nii.gz"
            if [[ -f "\$out" ]]; then
                antsApplyTransforms -d 3 \
                    -i  "\$out" \
                    -r  "$flair" \
                    -o  "\$out" \
                    --interpolation NearestNeighbor
            fi
        done
        for seg in pvs wmh lac; do
            out="${meta.id}__space-flair_seg-\${seg}_desc-shivai_probseg.nii.gz"
            if [[ -f "\$out" ]]; then
                antsApplyTransforms -d 3 \
                    -i  "\$out" \
                    -r  "$flair" \
                    -o  "\$out" \
                    --interpolation linear
            fi
        done
    fi

    for seg in pvs wmh lac; do
        out="${meta.id}__space-t1_seg-\${seg}_desc-shivai_dseg.nii.gz"
        if [[ -f "\$out" ]]; then
            antsApplyTransforms -d 3 \
                -i  "\$out" \
                -r  "$t1" \
                -o  "\$out" \
                --interpolation NearestNeighbor
        fi
    done

    if [[ -f "$swi" ]]; then
        out="${meta.id}__space-swi_seg-cmb_desc-shivai_dseg.nii.gz"
        if [[ -f "\$out" ]]; then
            antsApplyTransforms -d 3 \
                -i  "\$out" \
                -r  "$swi" \
                -o  "\$out" \
                --interpolation NearestNeighbor
        fi
    fi

    rm -rf shiva_input shiva_out .cache

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        shivai: \$(shiva --version 2>/dev/null | grep -oE '^[0-9]+(\\.[0-9]+)+\$' | tail -n 1)
    END_VERSIONS
    """

    stub:
    """
    shiva -h

    touch ${meta.id}__space-FLAIR_seg-wmh_desc-shivai_dseg.nii.gz
    touch ${meta.id}__space-FLAIR_seg-wmh_desc-shivai_probseg.nii.gz

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        shivai: \$(shiva --version 2>/dev/null | grep -oE '^[0-9]+(\\.[0-9]+)+\$' | tail -n 1)
    END_VERSIONS
    """
}
