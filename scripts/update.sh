#!/usr/bin/env bash
set -euo pipefail

REPO="qltysh/qlty"

usage() {
  cat <<'EOF'
Usage: update.sh [OPTIONS] [VERSION]

Update sources.json with the latest (or specified) qlty-cli release from GitHub.

Arguments:
  VERSION     Optional release version (e.g. 0.680.0 or v0.680.0).
              Defaults to the latest GitHub release.

Options:
  --force     Rewrite sources.json even if the version is already current
  -h, --help  Show this help message and exit

Environment:
  GITHUB_TOKEN  Optional GitHub token for authenticated API requests
EOF
}

FORCE=false
TARGET_VERSION=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --force)
      FORCE=true
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    -*)
      echo "Error: Unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
    *)
      if [[ -n "$TARGET_VERSION" ]]; then
        echo "Error: Unexpected extra argument: $1" >&2
        usage >&2
        exit 1
      fi
      TARGET_VERSION="$1"
      shift
      ;;
  esac
done

# Locate flake root
if [[ -f "${PWD}/flake.nix" ]]; then
  FLAKE_ROOT="${PWD}"
elif [[ -f "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/flake.nix" ]]; then
  FLAKE_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
else
  echo "Error: Could not locate flake.nix. Please run from the flake root directory." >&2
  exit 1
fi

SOURCES_FILE="${FLAKE_ROOT}/sources.json"

curl_args=(-fsSL)
if [[ -n "${GITHUB_TOKEN:-}" ]]; then
  curl_args+=(-H "Authorization: Bearer ${GITHUB_TOKEN}")
fi

if [[ -z "$TARGET_VERSION" ]]; then
  echo "Fetching latest release from github.com/${REPO}..."
  tag_name="$(curl "${curl_args[@]}" "https://api.github.com/repos/${REPO}/releases/latest" | jq -r '.tag_name')"
  if [[ -z "$tag_name" || "$tag_name" == "null" ]]; then
    echo "Error: Failed to determine latest release tag_name." >&2
    exit 1
  fi
else
  if [[ "$TARGET_VERSION" == v* ]]; then
    tag_name="$TARGET_VERSION"
  else
    tag_name="v${TARGET_VERSION}"
  fi
fi

version="${tag_name#v}"

if [[ "$FORCE" == "false" && -f "$SOURCES_FILE" ]]; then
  current_version="$(jq -r '.version // empty' "$SOURCES_FILE" 2>/dev/null || true)"
  if [[ "$current_version" == "$version" ]]; then
    echo "Already at version ${version}. Use --force to rewrite sources.json."
    exit 0
  fi
fi

echo "Updating qlty to version ${version} (${tag_name})..."

declare -A PLATFORM_ASSETS=(
  ["x86_64-linux"]="qlty-x86_64-unknown-linux-musl.tar.xz"
  ["aarch64-linux"]="qlty-aarch64-unknown-linux-musl.tar.xz"
  ["x86_64-darwin"]="qlty-x86_64-apple-darwin.tar.xz"
  ["aarch64-darwin"]="qlty-aarch64-apple-darwin.tar.xz"
)

platforms_json="{}"

for system in x86_64-linux aarch64-linux x86_64-darwin aarch64-darwin; do
  asset="${PLATFORM_ASSETS[$system]}"
  url="https://github.com/${REPO}/releases/download/${tag_name}/${asset}"
  sha_url="${url}.sha256"

  echo "  [${system}] Fetching ${asset}.sha256..."
  sha_content="$(curl "${curl_args[@]}" "$sha_url")"
  hex_hash="$(printf '%s\n' "$sha_content" | awk '{print $1; exit}')"

  if [[ ! "$hex_hash" =~ ^[0-9a-fA-F]{64}$ ]]; then
    echo "Error: Invalid sha256 hash '${hex_hash}' from ${sha_url}" >&2
    exit 1
  fi

  sri_hash="$(nix hash convert --hash-algo sha256 --to sri "$hex_hash")"
  echo "  [${system}] ${sri_hash}"

  platforms_json="$(jq -n \
    --argjson obj "$platforms_json" \
    --arg sys "$system" \
    --arg url "$url" \
    --arg hash "$sri_hash" \
    '$obj + { ($sys): { url: $url, hash: $hash } }')"
done

tmp_file="$(mktemp "${FLAKE_ROOT}/sources.json.XXXXXX")"
trap 'rm -f "$tmp_file"' EXIT

jq -n \
  --arg version "$version" \
  --argjson platforms "$platforms_json" \
  '{ version: $version, platforms: $platforms }' > "$tmp_file"

mv "$tmp_file" "$SOURCES_FILE"
trap - EXIT

echo "Successfully updated ${SOURCES_FILE} to version ${version}."
