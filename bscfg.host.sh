# expects PSP2BS_PATH to be set

# ----- BS Configuration -----
VITASDK_CDIR="${PSP2BS_PATH}/vitasdk_${PSP2BS_ARCH:-def}" # directory to install VITASDK into
VITASDK_REPO="https://github.com/vitasdk/vdpm" # git repo to clone VITASDK from
VITASDK_PATH="${VITASDK_CDIR}/vitasdk" # actual path for $VITASDK gvar
VITASDK_INSTALL="export USER=\$(id -un) && echo 'Installing @ $VITASDK_CDIR'; cd ${VITASDK_CDIR} && git clone ${VITASDK_REPO} . && ./bootstrap-vitasdk.sh && ./install-all.sh"
VITASDK_POSTINSTALL=""

MEPSDK_CDIR="${PSP2BS_PATH}/mepsdk_${PSP2BS_ARCH:-def}"
MEPSDK_REPO="https://github.com/TeamMolecule/mepsdk"
MEPSDK_PATH="${MEPSDK_CDIR}/mepsdk"
MEPSDK_INSTALL="export USER=\$(id -un) && echo 'Installing @ $MEPSDK_CDIR'; cd ${MEPSDK_CDIR} && git clone ${MEPSDK_REPO} . && cmake ./ && make -j\$(nproc)"
MEPSDK_POSTINSTALL=""

PSPSDK_CDIR="${PSP2BS_PATH}/pspsdk_${PSP2BS_ARCH:-def}"
PSPSDK_REPO="https://github.com/pspdev/psptoolchain-allegrex"
PSPSDK_PATH="${PSPSDK_CDIR}/psptoolchain"
PSPSDK_INSTALL="export USER=\$(id -un) && echo 'Installing @ $PSPSDK_CDIR'; cd ${PSPSDK_CDIR} && git clone ${PSPSDK_REPO} . && ./toolchain.sh"
PSPSDK_POSTINSTALL=""

if [[ -z "${PSP2BS_CTFW}" ]]; then return 0; fi


# ----- Container Configuration -----
CONTAINER_PERSISTENT=0 # main switch between build&run vs create&start/stop/delete modes
CONTAINER_FW="${PSP2BS_CTFW:-docker}"
CONTAINER_OS="debian:stable-slim"
CONTAINER_ARCH="${PSP2BS_ARCH:-amd64}"
CONTAINER_NAME="psp2bs_${CONTAINER_ARCH}"
CONTAINER_USER="u$(id -u)" # user to create if id doesn't exist
CONTAINER_GROUP="g$(id -g)" # group ^
CONTAINER_IDVOLS=(
    "-v /opt/x:/opt/x"
    "-v $HOME/Code:$HOME/Code"
    "-v $PSP2BS_PATH:$PSP2BS_PATH"
)
CONTAINER_HOME="$HOME" # will set CONTAINER_USER's home to this path, doesnt need to be real/accessible
CONTAINER_ENV="${PSP2BS_PATH}/bscfg.cont_${CONTAINER_ARCH}.sh" # if set, path must be accessible from inside container!
CONTAINER_CPUS="6"
CONTAINER_MEM="4G"
CONTAINER_DOCKERFILE="${PSP2BS_PATH}/Dockerfile.${CONTAINER_ARCH}"
CONTAINER_NETWORK="${PSP2BS_NETWORK:-auto}" # auto detect - "host" on docker, "default" on apple container

if [[ -n "${CONTAINER_ENV}" && -f "${CONTAINER_ENV}" ]]; then
    CONTAINER_EXEC_PREFIX="source ${CONTAINER_ENV};"
fi

CONTAINER_APT_REQS=(
    libc6
    libstdc++6
    libc6-dev
    gcc
    g++
    make
    cmake
    binutils
    git
    wget
    unzip
    python3
    python3-pip
    m4
    unzip
    xz-utils
    bzip2
    libssl-dev
    curl
    libarchive-zip-perl
    xxd
    file
    bison
    flex
    texinfo
    gettext
    libgmp3-dev
    libmpfr-dev
    libmpc-dev
    libncurses5-dev
)