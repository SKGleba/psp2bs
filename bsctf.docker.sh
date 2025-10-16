# Docker management functions
CONTAINER_RUNNER="${CONTAINER_FW}"

if [[ "${CONTAINER_NETWORK}" == "auto" ]]; then
    if [[ "${CONTAINER_FW}" == "docker" ]]; then CONTAINER_NETWORK="host"
    else CONTAINER_NETWORK="default"; fi
fi

function exec_container() {
    bs_log "exec \"$@\""
    ${CONTAINER_RUNNER} exec -it \
        -u $(id -u):$(id -g) \
        -w "$(pwd)" \
        ${CONTAINER_NAME} bash -c "${CONTAINER_EXEC_PREFIX} $@"
    local ret=$?
    bs_log "ret $ret"
    return $ret
}

function run_container() {
    bs_log "run \"$@\""
    ${CONTAINER_RUNNER} run --rm \
        --interactive \
        --user $(id -u):$(id -g) \
        --workdir "$(pwd)" \
        --name ${CONTAINER_NAME} \
        --cpus ${CONTAINER_CPUS} \
        --memory ${CONTAINER_MEM} \
        --platform linux/${CONTAINER_ARCH} \
        --network ${CONTAINER_NETWORK} \
        ${CONTAINER_IDVOLS[@]} \
        ${CONTAINER_NAME}:latest bash -c "${CONTAINER_EXEC_PREFIX} $@"
    local ret=$?
    bs_log "ret $ret"
    return $ret
}

function build_container() {
    bs_log "Creating the Dockerfile..."
    echo "FROM --platform=linux/${CONTAINER_ARCH} ${CONTAINER_OS}" > ${CONTAINER_DOCKERFILE}
    echo "RUN apt-get update && apt-get install -y sudo" >> ${CONTAINER_DOCKERFILE}
    echo "RUN groupadd -g $(id -g) ${CONTAINER_GROUP} 2>/dev/null && echo 'Created group ${CONTAINER_GROUP} with GID $(id -g)' || true" >> ${CONTAINER_DOCKERFILE}
    echo "RUN useradd -m -u $(id -u) -s /bin/bash -g $(id -g) ${CONTAINER_USER} 2>/dev/null && echo '${CONTAINER_USER} ALL=(ALL) NOPASSWD:ALL' >> /etc/sudoers && echo 'Created user ${CONTAINER_USER} with UID:GID $(id -u):$(id -g)'" >> ${CONTAINER_DOCKERFILE}
    echo "RUN getent passwd $(id -u) | cut -d: -f1 | xargs -I {} usermod -d ${CONTAINER_HOME} {}" >> ${CONTAINER_DOCKERFILE}
    for pkg in "${CONTAINER_APT_REQS[@]}"; do
        echo "RUN apt-get install -y ${pkg}" >> ${CONTAINER_DOCKERFILE}
    done
    bs_log "Dockerfile created at ${CONTAINER_DOCKERFILE}"
    bs_log "Building the container image..."
    if [[ "${CONTAINER_FW}" == "docker" ]]; then
        ${CONTAINER_RUNNER} build --platform linux/${CONTAINER_ARCH} --network ${CONTAINER_NETWORK} -t ${CONTAINER_NAME} -f ${CONTAINER_DOCKERFILE} ${PSP2BS_PATH};
    else ${CONTAINER_RUNNER} build --arch ${CONTAINER_ARCH} --network ${CONTAINER_NETWORK} -t ${CONTAINER_NAME} -f ${CONTAINER_DOCKERFILE} ${PSP2BS_PATH}; fi
    [[ $? -ne 0 ]] && { bs_log "Failed to build the container image."; exit 1; }
    bs_log "Container image built successfully."
    return 0
}

function create_container() {
    bs_log "Creating and setting up the container..."
    local pullcmd="pull"
    [[ "${CONTAINER_FW}" == "container" ]] && pullcmd="image pull"
    ${CONTAINER_RUNNER} ${pullcmd} --platform linux/${CONTAINER_ARCH} ${CONTAINER_OS}
    [[ $? -ne 0 ]] && { bs_log "Failed to pull the base image."; exit 1; }
    ${CONTAINER_RUNNER} run -dit \
        --name ${CONTAINER_NAME} \
        --cpus ${CONTAINER_CPUS} \
        --memory ${CONTAINER_MEM} \
        --platform linux/${CONTAINER_ARCH} \
        ${CONTAINER_IDVOLS[@]} \
        ${CONTAINER_OS} sleep infinity
        [[ $? -ne 0 ]] && { bs_log "Failed to create the container."; exit 1; }

    ${CONTAINER_RUNNER} exec -it ${CONTAINER_NAME} bash -c "
        apt-get update && apt-get install -y sudo;
        groupadd -g $(id -g) ${CONTAINER_GROUP} 2>/dev/null && echo 'Created group ${CONTAINER_GROUP} with GID $(id -g)';
        useradd -m -u $(id -u) -s /bin/bash -g $(id -g) ${CONTAINER_USER} 2>/dev/null && echo '${CONTAINER_USER} ALL=(ALL) NOPASSWD:ALL' >> /etc/sudoers && echo 'Created user ${CONTAINER_USER} with UID:GID $(id -u):$(id -g)';
        getent passwd $(id -u) | cut -d: -f1 | xargs -I {} usermod -d ${CONTAINER_HOME} {};
        "
    [[ $? -ne 0 ]] && { bs_log "Failed to setup the container."; exit 1; }

    bs_log "Installing required packages..."
    exec_container "sudo apt-get install -y ${CONTAINER_APT_REQS[*]}"
    [[ $? -ne 0 ]] && { bs_log "Failed to install required packages."; exit 1; }
    return 0
}

function start_container() {
    ${CONTAINER_RUNNER} start ${CONTAINER_NAME}
    [[ $? -ne 0 ]] && { bs_log "Failed to start the container."; exit 1; }
    return 0
}

function stop_container() {
    ${CONTAINER_RUNNER} stop ${CONTAINER_NAME}
    [[ $? -ne 0 ]] && { bs_log "Failed to stop the container."; exit 1; }
    return 0
}

function status_container() {
    if [[ "${CONTAINER_FW}" == "container" ]]; then
        if [ "$(${CONTAINER_RUNNER} ls -q | grep "^${CONTAINER_NAME}$")" != "" ]; then
            return 0
        elif [ "$(${CONTAINER_RUNNER} ls -qa | grep "^${CONTAINER_NAME}$")" != "" ]; then
            return 1
        else 
            return 2
        fi
    elif [[ "${CONTAINER_FW}" == "docker" ]]; then
        if [ "$(${CONTAINER_RUNNER} ps -q -f name=${CONTAINER_NAME})" ]; then
            return 0
        elif [ "$(${CONTAINER_RUNNER} ps -aq -f status=exited -f name=${CONTAINER_NAME})" ]; then
            return 1
        else
            return 2
        fi
    fi
    bs_log "ERROR: Container runtime ${CONTAINER_FW} not supported for status check." 1>&2
    return 2
}

function remove_container() {
    bs_log "Removing the container..."
    ${CONTAINER_RUNNER} rm -f ${CONTAINER_NAME}
    [[ $? -ne 0 ]] && { bs_log "Failed to remove the container."; exit 1; }
    return 0
}

function remove_image() {
    bs_log "Removing the container image..."
    ${CONTAINER_RUNNER} image rm ${CONTAINER_NAME}:latest
    [[ $? -ne 0 ]] && { bs_log "Failed to remove the container image."; exit 1; }
    return 0
}

CTFW_INITIALIZED=1