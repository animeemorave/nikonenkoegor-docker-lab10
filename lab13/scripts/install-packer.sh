#!/usr/bin/env bash
set -euo pipefail

command -v go >/dev/null 2>&1 || {
    printf 'Сначала установи Go: brew install go\n' >&2
    exit 1
}

project_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tools_dir="$project_dir/.build/bin"
export GOPATH="$project_dir/.build/go"
export GOCACHE="$project_dir/.build/go-cache"
export GOTOOLCHAIN=local
export PACKER_PLUGIN_PATH="$project_dir/.build/plugins"
mkdir -p "$tools_dir" "$project_dir/.build/src" "$PACKER_PLUGIN_PATH"

build_tool() {
    local tool_name="$1"
    local tool_version="$2"
    local tool_src="$project_dir/.build/src/$tool_name"
    if [ -x "$tools_dir/$tool_name" ]; then
        return
    fi
    if [ ! -d "$tool_src/.git" ]; then
        git -c advice.detachedHead=false clone --depth 1 --branch "$tool_version" \
            "https://github.com/hashicorp/$tool_name.git" "$tool_src"
    fi
    test "$(git -C "$tool_src" describe --tags --exact-match HEAD)" = "$tool_version"
    printf 'Сборка %s %s\n' "$tool_name" "$tool_version"
    (cd "$tool_src" && go build -p 2 -trimpath -o "$tools_dir/$tool_name" .)
}

build_tool packer v1.16.3
build_tool packer-plugin-qemu v1.1.8
build_tool packer-plugin-ansible v1.1.6

"$tools_dir/packer" plugins install --path "$tools_dir/packer-plugin-qemu" github.com/hashicorp/qemu
"$tools_dir/packer" plugins install --path "$tools_dir/packer-plugin-ansible" github.com/hashicorp/ansible
"$tools_dir/packer" version
