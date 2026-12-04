#!/usr/bin/env bash
#######################################################################
# Nuno A. Fonseca (nuno dot fonseca at gmail dot com)
#
# This is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
#
# This is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
# 
# You should have received a copy of the GNU General Public License
# along with this file.  If not, see <http://www.gnu.org/licenses/>.
########################################################################

set -e -o pipefail

## default installation folder
INSTALL_DIR=/opt/

###########################################

ALL_TOOLS="taxonkit blast metabinkit R_packages taxonomy_db"

SYSTEM_DEPS="R bash tar"

blast_VERSION=${blast_VERSION:-2.17.0}
blast_URL=https://ftp.ncbi.nlm.nih.gov/blast/executables/blast+/${blast_VERSION}/ncbi-blast-${blast_VERSION}+-x64-linux.tar.gz

TAXONKIT_VERSION=${TAXONKIT_VERSION:-0.20.0}
TAXONKIT_URL=https://github.com/shenwei356/taxonkit/releases/download/v${TAXONKIT_VERSION}/taxonkit_linux_amd64.tar.gz

TAXONOMY_DB_URL=https://ftp.ncbi.nlm.nih.gov/pub/taxonomy/taxdump.tar.gz
BLAST_TAXDB_URL=https://ftp.ncbi.nlm.nih.gov/blast/db/taxdb.tar.gz

###########################################
#
function pinfo {
    echo "[INFO] $*"
}

function download_file {
    local url=$1
    local dest=$2
    if command -v curl > /dev/null 2>&1; then
        curl -fSL --retry 3 -o "$dest" "$url"
    elif command -v wget > /dev/null 2>&1; then
        wget -c "$url" -O "$dest"
    else
        pinfo "ERROR: neither curl nor wget found!"
        exit 1
    fi
}

###########################################
# 

function check_system_deps {
    local bin
    local PATH2BIN
    pinfo "Checking dependencies..."
    local MISSING=0
    for bin in $SYSTEM_DEPS; do
        if ! PATH2BIN=$(command -v "$bin" 2> /dev/null); then
            pinfo " $bin not found!"
            MISSING=1
        else
            pinfo " $bin found: $PATH2BIN"
        fi
    done
    if command -v curl > /dev/null 2>&1; then
        pinfo " curl found: $(command -v curl)"
    elif command -v wget > /dev/null 2>&1; then
        pinfo " wget found: $(command -v wget)"
    else
        pinfo " curl/wget not found!"
        MISSING=1
    fi
    pinfo "Checking dependencies...done."
    if [ "$MISSING" -eq 1 ]; then
        pinfo "ERROR: Unable to proceed"
        exit 1
    fi
}

###########################################

function install_taxonkit {
    pinfo "Installing taxonkit ${TAXONKIT_VERSION}..."
    pushd "$TMP_DIR" > /dev/null
    rm -f taxonkit.tar.gz taxonkit
    download_file "$TAXONKIT_URL" taxonkit.tar.gz
    tar xzvf taxonkit.tar.gz
    mkdir -p "$INSTALL_DIR/bin"
    chmod +x taxonkit
    mv taxonkit "$INSTALL_DIR/bin/"
    rm -f taxonkit.tar.gz
    popd > /dev/null
    pinfo "Installing taxonkit...done."
}

function install_taxonomy_db {
    pinfo "Installing taxonomy database..."
    pushd "$TMP_DIR" > /dev/null
    rm -f taxdump.tar.gz
    download_file "$TAXONOMY_DB_URL" taxdump.tar.gz
    mkdir -p "$INSTALL_DIR/db"
    tar xzvf taxdump.tar.gz -C "$INSTALL_DIR/db"
    echo "Downloaded $(date)" > "$INSTALL_DIR/db/taxonomy.info"
    rm -f taxdump.tar.gz
    popd > /dev/null
    pinfo "Installing taxonomy database...done."
}

function install_blast {
    pinfo "Installing blast ${blast_VERSION} to $BLAST_IDIR..."
    pushd "$TMP_DIR" > /dev/null
    rm -f blast.tar.gz
    mkdir -p "$BLAST_IDIR/bin" "$BLAST_IDIR/db"
    download_file "$blast_URL" blast.tar.gz
    tar zxvpf blast.tar.gz
    rm -f blast.tar.gz
    cp "ncbi-blast-${blast_VERSION}+/bin/"* "$BLAST_IDIR/bin/"
    ## taxonomy
    rm -f taxdb.tar.gz
    download_file "$BLAST_TAXDB_URL" taxdb.tar.gz
    tar xzvf taxdb.tar.gz -C "$BLAST_IDIR/db"
    rm -f taxdb.tar.gz
    popd > /dev/null
    pinfo "Installing blast...done."
}


function install_R_packages {
    pinfo "Installing R packages to $INSTALL_DIR/Rlibs ..."
    mkdir -p "$INSTALL_DIR/Rlibs"
    R_LIBS_USER="$INSTALL_DIR/Rlibs" R --vanilla <<'EOF'
repo <- "https://cloud.r-project.org"

########################
# Check if version is ok
version <- getRversion()
message("R version: ", version)
if (version < "3.6.0") {
  cat("ERROR: R version should be 3.6.0 or above\n")
  q(status = 1)
}

########################
# Where to install the packages
lib_dir <- Sys.getenv("R_LIBS_USER")
if (!nzchar(lib_dir) || !dir.exists(lib_dir)) {
  cat("ERROR: R_LIBS_USER directory does not exist: ", lib_dir, "\n")
  q(status = 1)
}

message("Using library: ", lib_dir)
message("_____________________________________________________")

packages2install <- c("data.table", "optparse", "stringr")
missing_pkgs <- packages2install[!vapply(
  packages2install,
  function(p) requireNamespace(p, lib.loc = lib_dir, quietly = TRUE),
  logical(1)
)]

if (length(missing_pkgs) > 0) {
  message("Installing CRAN packages: ", paste(missing_pkgs, collapse = ", "))
  install.packages(missing_pkgs, lib = lib_dir, repos = repo)
} else {
  message("All required R packages are already installed in ", lib_dir)
}

still_missing <- packages2install[!vapply(
  packages2install,
  function(p) requireNamespace(p, lib.loc = lib_dir, quietly = TRUE),
  logical(1)
)]

if (length(still_missing) > 0) {
  cat("ERROR: Failed to install R packages: ", paste(still_missing, collapse = ", "), "\n")
  q(status = 1)
}
EOF

    pinfo "Installing R packages to $INSTALL_DIR/Rlibs ...done."
}


function create_metabinkit_env {
    pinfo "Creating $INSTALL_DIR/metabinkit_env.sh..."
    cat <<EOF > "$INSTALL_DIR/metabinkit_env.sh"
export PATH="$BLAST_IDIR/bin:\$PATH"
export PATH="$INSTALL_DIR/python/bin:$INSTALL_DIR/bin:$INSTALL_DIR/exe:\$PATH"
export LD_LIBRARY_PATH="$INSTALL_DIR/lib\${LD_LIBRARY_PATH:+:\$LD_LIBRARY_PATH}"
export R_LIBS_USER="$INSTALL_DIR/Rlibs\${R_LIBS_USER:+:\$R_LIBS_USER}"
export BLASTDB="$BLAST_IDIR/db"
EOF

    cat <<EOF
You may want to consider adding the following line to your .bash_profile file.

source "$INSTALL_DIR/metabinkit_env.sh"

EOF
    pinfo "Creating $INSTALL_DIR/metabinkit_env.sh...done."
}

function install_metabinkit {
    pinfo "Installing metabinkit..."
    cp -pR R exe "$INSTALL_DIR/"
    create_metabinkit_env
    pinfo "Installing metabinkit...done."
}

function usage {
    echo "Usage: install.sh [-i toplevel_folder_to_install_mbk -x soft_name -C -T -h -H]
Options:
  -i dir  - target installation directory (default: /opt/)
  -x name - install only one component ($ALL_TOOLS)
  -C      - Conda installation mode (skip taxonkit, R_packages, blast)
  -T      - skip installation of taxonkit
  -h      - print this help information"
}

## by default install all software
MODE=all
DEBUG=0
SKIP_taxonkit=0
SKIP_R_packages=0
SKIP_blast=0
SKIP_taxonomy_db=0
CONDA_INSTALL=0

while getopts "i:x:CThH" Option
do
    case $Option in
        i ) INSTALL_DIR=$OPTARG;;
        x ) MODE=$OPTARG;;
        T ) SKIP_taxonkit=1;;
        C ) CONDA_INSTALL=1;;
        h ) usage; exit 0;;
        H ) usage; exit 0;;
        * ) usage; exit 1;;
    esac
done

check_system_deps

if [ ! -e "$INSTALL_DIR" ]; then
    echo "Creating $INSTALL_DIR..."
    mkdir -p "$INSTALL_DIR"
    echo "Creating $INSTALL_DIR...done."
fi

if [ "x$(uname)" == "xLinux" ]; then
    ## readlink -f does not work in older macOS
    INSTALL_DIR=$(readlink -f "$INSTALL_DIR")
fi

TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT

BLAST_IDIR=$INSTALL_DIR

if [ "$CONDA_INSTALL-" == "1-" ]; then
    SKIP_taxonkit=1
    SKIP_R_packages=1
    SKIP_blast=1
fi

if [ "$MODE-" == "all-" ]; then
    for t in $ALL_TOOLS; do
        varn="SKIP_$t"
        case ${!varn} in
            1 ) echo "skipping installation of $t";;
            * ) "install_$t";;
        esac
    done
else
    VALID_MODE=0
    for t in $ALL_TOOLS; do
        if [ "$MODE" == "$t" ]; then
            VALID_MODE=1
            break
        fi
    done
    if [ "$VALID_MODE" -eq 0 ]; then
        echo "ERROR: unknown component '$MODE'. Expected one of: $ALL_TOOLS" >&2
        usage
        exit 1
    fi
    "install_$MODE"
fi

echo "---------------------------------------------------"
echo "metabinkit and dependencies installed on $INSTALL_DIR"
echo "All done."
exit 0
