#!/bin/bash

[[ -z "${PSP2BS_PATH}" ]] && { echo "[BS] PSP2BS_PATH is not set!"; exit 1; }

if [[ ! -z "${PSP2BS_CTFW}" ]]; then
    PSP2BS_ARCH="${PSP2BS_ARCH:-amd64}" # compat arch
    [[ "$1" == "--natarch" ]] && { PSP2BS_ARCH="$(uname -m)"; shift; }
    [[ "$#" -gt 0 && "${!#}" == "!" ]] && { PSP2BS_ARCH="$(uname -m)"; set -- "${@:1:$(($#-1))}"; }
    PSP2BS_XFUNC="run_container"
else PSP2BS_XFUNC="exec_env"; fi

source "${PSP2BS_PATH}/bscfg.host.sh"

[[ ${CONTAINER_PERSISTENT} -eq 1 ]] && [[ "${PSP2BS_XFUNC}" == "run_container" ]] && { PSP2BS_XFUNC="exec_container"; }

function bs_log() {
    echo -e "\033[1;33m[BS] $*\033[0m" 1>&2
}

function create_env() { # for cts
    bs_log "Creating container environment file..."
    {
        echo "export VITASDK=${VITASDK_PATH}"
        echo "export MEPSDK=${MEPSDK_PATH}"
        echo "export PSPDEV=${PSPSDK_PATH}"
        echo "export PATH=\$VITASDK/bin:\$MEPSDK/bin:\$PSPDEV/bin:\$PATH"
    } > "${CONTAINER_ENV}"
    [[ $? -ne 0 ]] && { bs_log "Failed to create environment file."; exit 1; }
    bs_log "Environment file created at ${CONTAINER_ENV}"
}

function exec_env() {
    export VITASDK="${VITASDK_PATH}"
    export MEPSDK="${MEPSDK_PATH}"
    export PSPDEV="${PSPSDK_PATH}"
    export PATH="$VITASDK/bin:$MEPSDK/bin:$PSPDEV/bin:$PATH"
    bs_log "run \"$@\""
    bash -c "$@"
    local ret=$?
    bs_log "ret $ret"
    return $ret
}

function install_reqs() {
    [[ -z "${CONTAINER_APT_REQS}" ]] && { bs_log "No required packages specified."; return 0; }
    $PSP2BS_XFUNC "sudo apt update && sudo apt install -y ${CONTAINER_APT_REQS[*]}"
    [[ $? -ne 0 ]] && { bs_log "Failed to install required packages."; return 1; }
    return 0
}

function install_vitasdk() {
    [[ -z "${VITASDK_CDIR}" ]] && { bs_log "VITASDK_CDIR is not set."; return 1; }
    rm -rf "${VITASDK_CDIR}" 2>/dev/null
    mkdir -p "${VITASDK_CDIR}" && $PSP2BS_XFUNC "${VITASDK_INSTALL}"
    [[ $? -ne 0 ]] && { bs_log "Failed to set up VITASDK."; return 1; }
    if [ -n "${VITASDK_POSTINSTALL}" ]; then
        $PSP2BS_XFUNC "${VITASDK_POSTINSTALL}"
        [[ $? -ne 0 ]] && { bs_log "Failed to run VITASDK post-install commands."; return 1; }
    fi
    return 0
}

function install_mepsdk() {
    [[ -z "${MEPSDK_CDIR}" ]] && { bs_log "MEPSDK_CDIR is not set."; return 1; }
    rm -rf "${MEPSDK_CDIR}" 2>/dev/null
    mkdir -p "${MEPSDK_CDIR}" && $PSP2BS_XFUNC "${MEPSDK_INSTALL}"
    [[ $? -ne 0 ]] && { bs_log "Failed to set up MEPSDK."; return 1; }
    if [ -n "${MEPSDK_POSTINSTALL}" ]; then
        $PSP2BS_XFUNC "${MEPSDK_POSTINSTALL}"
        [[ $? -ne 0 ]] && { bs_log "Failed to run MEPSDK post-install commands."; return 1; }
    fi
    return 0
}

function install_pspsdk() {
    [[ -z "${PSPSDK_CDIR}" ]] && { bs_log "PSPSDK_CDIR is not set."; return 1; }
    rm -rf "${PSPSDK_CDIR}" 2>/dev/null
    mkdir -p "${PSPSDK_CDIR}" && $PSP2BS_XFUNC "${PSPSDK_INSTALL}"
    [[ $? -ne 0 ]] && { bs_log "Failed to set up PSPSDK."; return 1; }
    if [ -n "${PSPSDK_POSTINSTALL}" ]; then
        $PSP2BS_XFUNC "${PSPSDK_POSTINSTALL}"
        [[ $? -ne 0 ]] && { bs_log "Failed to run PSPSDK post-install commands."; return 1; }
    fi
    return 0
}

function main_ct() {
    MY_USAGE="bsmgr {create|start|stop|status|delete|install <component>|exec <command>}"
    [[ $# -eq 0 ]] && { bs_log "Usage: $MY_USAGE"; exit 1; }

    CTFW_INITIALIZED=0
    source "${PSP2BS_PATH}/bsctf.${CONTAINER_FW}.sh"
    [[ $CTFW_INITIALIZED -eq 0 ]] && { bs_log "Failed to initialize container framework."; exit 1; }

    status_container
    cstatus=$?
    local ret=2
    case "$1" in
        start|create|build)
            case $cstatus in
                0) bs_log "Container is already running." ; exit 0 ;;
                1) bs_log "Container starting..."; start_container; exit 0 ;;
            esac
            bs_log "Container does not exist. Creating..."
            create_env
            [[ $? -ne 0 ]] && { bs_log "Failed to create the environment file."; exit 1; }
            if [[ ${CONTAINER_PERSISTENT} -eq 1 ]]; then
                create_container
                [[ $? -ne 0 ]] && { bs_log "Failed to create the container."; exit 1; }
                bs_log "Container created and set up successfully."
            else
                build_container
                [[ $? -ne 0 ]] && { bs_log "Failed to build the container image."; exit 1; }
                bs_log "Container image built successfully."
            fi
            ret=0
            ;;
        stop)
            case $cstatus in
                2) bs_log "Container does not exist." ; exit 1 ;;
                1) bs_log "Container is already stopped." ; exit 0 ;;
            esac
            bs_log "Container stopping..."
            stop_container
            ret=$?
            ;;
        status)
            case $cstatus in
                0) bs_log "Container is running." ;;
                1) bs_log "Container is stopped." ;;
                2) bs_log "Container does not exist." ;;
            esac
            ret=$cstatus
            ;;
        delete|remove)
            if [[ ${CONTAINER_PERSISTENT} -eq 1 ]]; then
                case $cstatus in
                    2) bs_log "Container does not exist." ; exit 1 ;;
                    0) bs_log "Container is running. Stopping..." ; stop_container;;
                esac
                remove_container
                ret=$?
                [[ $ret -ne 0 ]] && { bs_log "Failed to remove the container: $ret"; exit 1; }
                bs_log "Container removed successfully."
            else
                remove_image
                [[ $ret -ne 0 ]] && { bs_log "Failed to remove the container image: $ret"; exit 1; }
                bs_log "Container image removed successfully."
            fi
            rm -f "${CONTAINER_ENV}" 2>/dev/null
            [[ $? -ne 0 ]] && { bs_log "Failed to remove the environment file."; exit 1; }
            bs_log "Environment file removed successfully."
            ret=0
            ;;
        install)
            shift
            if [ -z "$1" ]; then
                bs_log "Usage: bsmgr install <reqs|vitasdk|mepsdk|pspsdk|all>"
                exit 1
            fi
            if [[ ${CONTAINER_PERSISTENT} -eq 1 ]]; then
                case $cstatus in
                    2) bs_log "Container does not exist." ; exit 1 ;;
                    1) bs_log "Container is stopped. Starting it..."; start_container ;;
                esac
            fi
            case "$1" in
                reqs|requirements)
                    install_reqs
                    ret=$?
                    ;;
                vitasdk)
                    install_vitasdk
                    ret=$?
                    ;;
                mepsdk)
                    install_mepsdk
                    ret=$?
                    ;;
                pspsdk)
                    install_pspsdk
                    ret=$?
                    ;;
                all)
                    install_reqs
                    [[ $? -ne 0 ]] && { bs_log "Required packages installation failed. Aborting."; exit 1; }
                    install_vitasdk
                    [[ $? -ne 0 ]] && { bs_log "VITASDK installation failed. Aborting."; exit 1; }
                    install_mepsdk
                    [[ $? -ne 0 ]] && { bs_log "MEPSDK installation failed. Aborting."; exit 1; }
                    install_pspsdk
                    [[ $? -ne 0 ]] && { bs_log "PSPSDK installation failed. Aborting."; exit 1; }
                    ret=0
                    ;;
                *)
                    bs_log "Unknown component: $1"
                    bs_log "Available components: reqs, vitasdk, mepsdk, pspsdk, all"
                    exit 1
                    ;;
            esac
            ;;
        exec)
            shift
            if [ -z "$1" ]; then
                bs_log "Usage: $MY_USAGE"
                exit 1
            fi
            if [[ ${CONTAINER_PERSISTENT} -eq 1 ]]; then
                case $cstatus in
                    2) bs_log "ERROR: psp2bs container does not exist!" ; exit 1 ;;
                    1) bs_log "psp2bs container is stopped. Starting it..."; start_container ;;
                esac
                $PSP2BS_XFUNC "$*"
                ret=$?
            else
                case $cstatus in
                    0) bs_log "ERROR: psp2bs container is already running."; exit 1 ;;
                    1) bs_log "ERROR: psp2bs container exists and is stopped, but CONTAINER_PERSISTENT=0." ; exit 1 ;;
                esac
                run_container "$*"
                ret=$?
            fi
            ;;
        enter)
            if [[ ${CONTAINER_PERSISTENT} -eq 1 ]]; then
                case $cstatus in
                    2) bs_log "ERROR: psp2bs container does not exist!" ; exit 1 ;;
                    1) bs_log "psp2bs container is stopped. Starting it..."; start_container ;;
                esac
            fi
            $PSP2BS_XFUNC "bash -i"
            ret=$?
            ;;
        *)
            bs_log "Usage: $MY_USAGE"
            exit 1
            ;;
    esac
    exit $ret
}

function main_dr() {
    MY_USAGE="bsmgr install <component>|exec <command>"
    [[ $# -eq 0 ]] && { bs_log "Usage: $MY_USAGE"; exit 1; }
    local ret=2
    case "$1" in
        install)
            shift
            if [ -z "$1" ]; then
                bs_log "Usage: bsmgr install <reqs|vitasdk|mepsdk|pspsdk|all>"
                exit 1
            fi
            case "$1" in
                reqs|requirements)
                    PSP2BS_CTFW="container" source "${PSP2BS_PATH}/bscfg.host.sh" # load CONTAINER_APT_REQS
                    install_reqs
                    ret=$?
                    ;;
                vitasdk)
                    install_vitasdk
                    ret=$?
                    ;;
                mepsdk)
                    install_mepsdk
                    ret=$?
                    ;;
                pspsdk)
                    install_pspsdk
                    ret=$?
                    ;;
                all)
                    install_reqs
                    [[ $? -ne 0 ]] && { bs_log "Required packages installation failed. Aborting."; exit 1; }
                    install_vitasdk
                    [[ $? -ne 0 ]] && { bs_log "VITASDK installation failed. Aborting."; exit 1; }
                    install_mepsdk
                    [[ $? -ne 0 ]] && { bs_log "MEPSDK installation failed. Aborting."; exit 1; }
                    install_pspsdk
                    [[ $? -ne 0 ]] && { bs_log "PSPSDK installation failed. Aborting."; exit 1; }
                    ret=0
                    ;;
                *)
                    bs_log "Unknown component: $1"
                    bs_log "Available components: reqs, vitasdk, mepsdk, pspsdk, all"
                    exit 1
                    ;;
            esac
            ;;
        exec)
            shift
            if [ -z "$1" ]; then
                bs_log "Usage: $MY_USAGE"
                exit 1
            fi
            $PSP2BS_XFUNC "$*"
            ret=$?
            ;;
        *)
            bs_log "Usage: $MY_USAGE"
            exit 1
            ;;
    esac
    exit $ret
}

if [[ -z "${PSP2BS_CTFW}" ]]; then main_dr "$@"; 
    else main_ct "$@"; fi
bs_log "BUG: Reached end of script unexpectedly, status $?."
exit 1