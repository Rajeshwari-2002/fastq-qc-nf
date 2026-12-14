#!/usr/bin/env bash
# Installs everything needed to run fastq-qc-nf, without sudo, into ~/.local/bin by default.
#
#   ./install.sh                   Nextflow only
#   ./install.sh --with-seqkit     + seqkit (only needed when NOT using docker/conda/singularity)
#   ./install.sh --with-nf-test    + nf-test (for running the unit tests)
#   ./install.sh --run-test        run the bundled test dataset when finished
#
# Environment overrides: INSTALL_DIR, NXF_VERSION, NFTEST_VERSION, SEQKIT_VERSION
set -euo pipefail

NXF_VERSION="${NXF_VERSION:-25.04.6}"
NFTEST_VERSION="${NFTEST_VERSION:-0.9.2}"
SEQKIT_VERSION="${SEQKIT_VERSION:-2.8.2}"
INSTALL_DIR="${INSTALL_DIR:-$HOME/.local/bin}"
ROOT="$(cd "$(dirname "$0")" && pwd)"
WITH_NFTEST=0; WITH_SEQKIT=0; RUN_TEST=0

log()  { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33mWARN:\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31mERROR:\033[0m %s\n' "$*" >&2; exit 1; }

for arg in "$@"; do
    case "$arg" in
        --with-nf-test) WITH_NFTEST=1 ;;
        --with-seqkit)  WITH_SEQKIT=1 ;;
        --run-test)     RUN_TEST=1 ;;
        -h|--help)      sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) die "Unknown option: $arg (try --help)" ;;
    esac
done

command -v curl >/dev/null || die "curl is required (apt install curl / brew install curl)"
command -v tar  >/dev/null || die "tar is required"

# ---- Java (Nextflow needs 17 or newer) ----
if ! command -v java >/dev/null; then
    die "Java not found. Install Java 17+ first, e.g.:
    Ubuntu/Debian : sudo apt install openjdk-17-jre-headless
    macOS (brew)  : brew install openjdk@17
    Any system    : curl -s https://get.sdkman.io | bash && sdk install java 17.0.10-tem
    Windows       : use WSL2 (Ubuntu) and follow the Ubuntu line"
fi
java_ver="$(java -version 2>&1 | awk -F'"' '/version/ {print $2; exit}')"
java_major="${java_ver%%.*}"
[ "$java_major" = "1" ] && java_major="$(echo "$java_ver" | cut -d. -f2)"
[ "$java_major" -ge 17 ] 2>/dev/null || die "Java $java_ver found, but 17+ is required"
log "Java $java_ver OK"

mkdir -p "$INSTALL_DIR"
export PATH="$INSTALL_DIR:$PATH"

# ---- Nextflow ----
if command -v nextflow >/dev/null; then
    log "Nextflow already installed: $(command -v nextflow)"
else
    log "Installing Nextflow $NXF_VERSION into $INSTALL_DIR"
    tmp="$(mktemp)"
    url="https://github.com/nextflow-io/nextflow/releases/download/v${NXF_VERSION}/nextflow-${NXF_VERSION}-dist"
    if ! curl -fsSL -o "$tmp" "$url"; then
        warn "GitHub download failed, trying get.nextflow.io"
        ( cd "$(dirname "$tmp")" && NXF_VER="$NXF_VERSION" bash -c 'curl -fsSL https://get.nextflow.io | bash' ) \
            || die "Could not download Nextflow. Check your internet/proxy settings."
        mv "$(dirname "$tmp")/nextflow" "$tmp"
    fi
    chmod +x "$tmp" && mv "$tmp" "$INSTALL_DIR/nextflow"
fi
nextflow -version 2>/dev/null | grep -E "version" || die "Nextflow installed but failed to run"

# ---- seqkit (only for runs without containers/conda) ----
if [ "$WITH_SEQKIT" = 1 ]; then
    if command -v seqkit >/dev/null; then
        log "seqkit already installed: $(command -v seqkit)"
    else
        os="$(uname -s | tr '[:upper:]' '[:lower:]')"
        case "$(uname -m)" in
            x86_64|amd64)  arch=amd64 ;;
            aarch64|arm64) arch=arm64 ;;
            *) die "Unsupported CPU architecture: $(uname -m)" ;;
        esac
        log "Installing seqkit $SEQKIT_VERSION ($os/$arch)"
        curl -fsSL "https://github.com/shenwei356/seqkit/releases/download/v${SEQKIT_VERSION}/seqkit_${os}_${arch}.tar.gz" \
            | tar xz -C "$INSTALL_DIR" seqkit
    fi
    command -v python3 >/dev/null || warn "python3 not found: needed for the HTML report when not using containers"
fi

# ---- nf-test ----
if [ "$WITH_NFTEST" = 1 ]; then
    if command -v nf-test >/dev/null; then
        log "nf-test already installed: $(command -v nf-test)"
    else
        log "Installing nf-test $NFTEST_VERSION"
        curl -fsSL "https://github.com/askimed/nf-test/releases/download/v${NFTEST_VERSION}/nf-test-${NFTEST_VERSION}.tar.gz" \
            | tar xz -C "$INSTALL_DIR" nf-test nf-test.jar
        chmod +x "$INSTALL_DIR/nf-test"
    fi
fi

# ---- Report what is available ----
if command -v docker >/dev/null && docker info >/dev/null 2>&1; then
    log "Docker is running: use  -profile docker"; have_docker=1
else
    have_docker=0
    warn "Docker not available. Use -profile conda, -profile singularity, or install seqkit with --with-seqkit"
fi

log "Make sure $INSTALL_DIR is on your PATH. Add this to ~/.bashrc or ~/.zshrc if needed:"
echo "    export PATH=\"$INSTALL_DIR:\$PATH\""

# ---- Optional smoke test ----
if [ "$RUN_TEST" = 1 ]; then
    if [ "$have_docker" = 1 ]; then profile="test,docker"
    elif command -v seqkit >/dev/null && command -v python3 >/dev/null; then profile="test"
    else die "No docker and no seqkit+python3: cannot run the test. Re-run with --with-seqkit"; fi
    log "Running test dataset (-profile $profile)"
    ( cd "$ROOT" && nextflow run . -profile "$profile" )
    log "Success! See $ROOT/results_test/summary.tsv and qc_report.html"
fi
log "Install complete."
