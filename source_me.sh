# Source from any directory. The historical Makefiles use the variant as home.
mrv_variant=${1:-configurable_cpu}
case "$mrv_variant" in
    single_cycle|multi_cycle|configurable_cpu)
        mrv_repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
        export MRV_CPU_HOME="$mrv_repo_root/$mrv_variant"
        unset mrv_repo_root mrv_variant
        ;;
    *)
        printf 'Variant must be single_cycle, multi_cycle, or configurable_cpu\n' >&2
        unset mrv_variant
        return 2
        ;;
esac
