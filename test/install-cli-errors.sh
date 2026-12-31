#!/bin/bash
# Run offline from the repository root with bash test/install-cli-errors.sh.
set -eu
script=$PWD/src/scripts/install-cli.sh
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/bin"
cd "$work"

# Isolate the installer from host tools and simulate a root runner.
for cmd in id uname getconf curl unzip installer rm; do
    cat > "bin/$cmd" <<'STUB'
#!/bin/bash
case ${0##*/} in
    id) echo 0 ;;
    uname) echo x86_64 ;;
    getconf) echo 64 ;;
    curl) exit "${download_status:-0}" ;;
    unzip|installer) exit 42 ;;
    rm) echo "unexpected cleanup"; exit 1 ;;
esac
STUB
    chmod +x "bin/$cmd"
done

check_failure() {
    local os=$1 expected=$2 status=0
    download_status="${download_status:-0}" PATH="$work/bin" PARAM_PATH=/unused PARAM_CLI_VERSION=2.7.1 \
        /bin/bash -eo pipefail -c 'OSTYPE=$1; source "$2"' bash "$os" "$script" >output 2>&1 || status=$?
    if [ "$status" -ne "$expected" ] || grep -Eq 'successfully installed|unexpected cleanup' output; then
        cat output
        echo "Expected exit $expected on $os, got $status" >&2
        exit 1
    fi
}

check_failure linux-gnu 42
check_failure darwin 42
download_status=22 check_failure linux-gnu 22
rm bin/unzip
check_failure linux-gnu 127
