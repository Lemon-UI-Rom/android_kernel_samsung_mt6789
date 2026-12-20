#!/bin/bash

# Color Variables
RED="\e[1;31m"
GREEN="\e[1;32m"
RESET="\e[0m"

# Print message function
print_msg() {
    local COLOR=$1
    shift
    echo -e "${COLOR}$*${RESET}"
}

# Print runtime function
print_runtime() {
    # Calculate runtime in seconds
    runtime=$(($3 - $2))
    
    # Convert seconds to HH:MM:SS format
    hours=$((runtime / 3600))
    minutes=$(((runtime % 3600) / 60))
    seconds=$((runtime % 60))
    
    # Display runtime with proper formatting (zero-padded)
    printf "\e[1;32m$1: %02d:%02d:%02d\n" $hours $minutes $seconds
}

config_start_time=$(date +%s)
REPO_ROOT="$(cd "$(dirname "$0")" && pwd)"

# Script header
print_msg "$GREEN" "\n - Build script for Samsung kernel image - "
print_msg "$RED" "       by poqdavid \n"

./clean_build.sh

print_msg "$GREEN" "Modifying configs..."

# Samsung related configs like Kernel Protection
./kernel-5.10/scripts/config --file kernel-5.10/arch/arm64/configs/a15_00_defconfig \
--set-val UH n \
--set-val RKP n \
--set-val KDP n \
--set-val SECURITY_DEFEX n \
--set-val INTEGRITY n \
--set-val FIVE n \
--set-val TRIM_UNUSED_KSYMS n \
--set-val PROCA n \
--set-val PROCA_GKI_10 n \
--set-val PROCA_S_OS n \
--set-val PROCA_CERTIFICATES_XATTR n \
--set-val PROCA_CERT_ENG n \
--set-val PROCA_CERT_USER n \
--set-val GAF_V6 n \
--set-val FIVE n \
--set-val FIVE_CERT_USER n \
--set-val FIVE_DEFAULT_HASH n \
--set-val UH_RKP n \
--set-val UH_LKMAUTH n \
--set-val UH_LKM_BLOCK n \
--set-val RKP_CFP_JOPP n \
--set-val RKP_CFP n \
--set-val KDP_CRED n \
--set-val KDP_NS n \
--set-val KDP_TEST n \
--set-val RKP_CRED n

# Kernel optimizations
./kernel-5.10/scripts/config --file kernel-5.10/arch/arm64/configs/a15_00_defconfig \
--set-val TMPFS_XATTR y \
--set-val IP_NF_TARGET_TTL y \
--set-val TCP_CONG_ADVANCED y \
--set-val TCP_CONG_BBR y \
--set-val NET_SCH_FQ y \
--set-val TCP_CONG_BIC y \
--set-val DEFAULT_BBR y \
--set-str DEFAULT_TCP_CONG "bbr" \

print_msg "$GREEN" "Modified configs ..."

cd kernel-5.10

print_msg "$GREEN" "Setting up KernelSU..."

#print_msg "$GREEN" "Patching up Kernel..."
#patch -p1 -F 3 < ../patches/syscall_hooks.patch
#patch -p1 -F 3 < ../patches/new_hooks.patch
#patch -p1 -F 3 < ../patches/ksu_hooks.patch
#print_msg "$GREEN" "Finished Patching up Kernel..."

print_msg "$GREEN" "Generating configs..."

python3 scripts/gen_build_config.py --kernel-defconfig a15_00_defconfig --kernel-defconfig-overlays entry_level.config -m user -o ../out/target/product/a15/obj/KERNEL_OBJ/build.config

print_msg "$GREEN" "Finished Generating configs..."

config_end_time=$(date +%s)

build_start_time=$(date +%s)

export LTO=thin
export ARCH=arm64
export PLATFORM_VERSION=12
export LLVM=1
export LLVM_IAS=1
export CROSS_COMPILE="aarch64-linux-gnu-"
export CROSS_COMPILE_COMPAT="arm-linux-gnueabi-"
export OUT_DIR="../out/target/product/a15/obj/KERNEL_OBJ"
export DIST_DIR="../out/target/product/a15/obj/KERNEL_OBJ"
export BUILD_CONFIG="../out/target/product/a15/obj/KERNEL_OBJ/build.config"

print_msg "$GREEN" "Building Kernel..."

cd ../kernel
if command -v ccache >/dev/null 2>&1; then
    CCACHE_BIN="$(command -v ccache)"
    export CCACHE_DIR="${CCACHE_DIR:-$HOME/.cache/ccache}"
    export CCACHE_BASEDIR="${CCACHE_BASEDIR:-$REPO_ROOT}"
    export CCACHE_MAXSIZE="${CCACHE_MAXSIZE:-4G}"
    export CCACHE_COMPRESS="${CCACHE_COMPRESS:-1}"
    export CCACHE_COMPRESSLEVEL="${CCACHE_COMPRESSLEVEL:-6}"
    export CCACHE_NOHASHDIR=1
    export CCACHE_COMPILERCHECK="${CCACHE_COMPILERCHECK:-content}"
    export CCACHE_SLOPPINESS="${CCACHE_SLOPPINESS:-pch_defines,time_macros,file_macro,include_file_mtime,include_file_ctime}"
    mkdir -p "$CCACHE_DIR"
    "$CCACHE_BIN" -M "$CCACHE_MAXSIZE" >/dev/null
    "$CCACHE_BIN" -z >/dev/null
    ./build/build.sh "CC=${CCACHE_BIN} clang" "HOSTCC=${CCACHE_BIN} clang"
    build_rc=$?
    "$CCACHE_BIN" -s
else
    ./build/build.sh
    build_rc=$?
fi

build_end_time=$(date +%s)

print_msg "$GREEN" "Finished Building Kernel..."

echo " "

print_runtime "Config runtime" config_start_time config_end_time
print_runtime "Build runtime" build_start_time build_end_time
exit "$build_rc"
