is_log_level_list=(
    trace
    debug
    info
    warn
    error
    fatal
    panic
    none
    del
)
log_set() {
    if [[ $1 ]]; then
        for v in ${is_log_level_list[@]}; do
            [[ $(grep -E -i "^${1,,}$" <<<$v) ]] && is_log_level_use=$v && break
        done
        [[ ! $is_log_level_use ]] && {
            err "Unrecognized log argument: $@ \nUse hy log [${is_log_level_list[@]}] to change log settings.\nUse del to remove current logs or none to disable logging."
        }
        case $is_log_level_use in
        del)
            rm -rf $is_log_dir/*.log
            msg "\n $(_green Current logs removed. To disable logging, run hy log none)\n"
            ;;
        none)
            rm -rf $is_log_dir/*.log
            cat <<<$(jq '.log={"disabled":true}' $is_config_json) >$is_config_json
            ;;
        *)
            cat <<<$(jq '.log={output:"'$is_log_dir'/access.log",level:"'$is_log_level_use'","timestamp":true}' $is_config_json) >$is_config_json
            ;;
        esac

        manage restart &
        [[ $1 != 'del' ]] && msg "\nUpdated log level to: $(_green $is_log_level_use)\n"
    else
        if [[ -f $is_log_dir/access.log ]]; then
            msg "\n Press $(_green Ctrl+C) to exit.\n"
            tail -f $is_log_dir/access.log
        else
            err "Could not find the log file."
        fi
    fi
}