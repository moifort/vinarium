#!/usr/bin/env bash
# Fast CI build cache backed by a private GCS bucket (multi-threaded zstd + curl).
# Uses an OAuth2 access token minted by google-github-actions/auth (`token_format: access_token`),
# so it works on both macOS and Linux runners with zero gcloud CLI installation.
#
# Degrades gracefully: any miss, missing token (fork PR), or storage error returns
# non-zero on restore (letting the workflow fall back cleanly) and never fails on save.
#
# Usage:
#   GCS_ACCESS_TOKEN=... scripts/ci-cache.sh restore <bucket> <exact-key> <prefix> <dest-dir>
#   GCS_ACCESS_TOKEN=... scripts/ci-cache.sh save    <bucket> <key> <src-dir> [max-mb] [tar-args...]
set -euo pipefail

cmd="${1:?missing command (restore|save)}"
bucket="${2:?missing bucket}"
key="${3:?missing key}"
shift 3

urlencode() {
  jq -rn --arg v "$1" '$v | @uri'
}

if command -v zstd >/dev/null 2>&1; then
  EXT="tar.zst"
  COMPRESS=(zstd -T0 -3 -q)
  DECOMPRESS=(zstd -d -T0 -q)
else
  EXT="tar.gz"
  COMPRESS=(gzip -1)
  DECOMPRESS=(gzip -d)
fi

API="https://storage.googleapis.com/storage/v1/b/${bucket}/o"
UPLOAD_API="https://storage.googleapis.com/upload/storage/v1/b/${bucket}/o"

case "$cmd" in
  restore)
    prefix="${1:-}"
    dest="${2:?missing dest-dir}"
    if [ -z "${GCS_ACCESS_TOKEN:-}" ]; then
      echo "ci-cache: no GCS_ACCESS_TOKEN, skipping GCS restore for $key" >&2
      exit 1
    fi

    exact_name="${key}.${EXT}"
    target_name=""
    hit=""

    if curl -fsS -o /dev/null \
      -H "Authorization: Bearer ${GCS_ACCESS_TOKEN}" \
      "${API}/$(urlencode "$exact_name")?fields=name" 2>/dev/null; then
      target_name="$exact_name"
      hit="exact"
    elif [ -n "$prefix" ]; then
      target_name=$(curl -fsS \
        -H "Authorization: Bearer ${GCS_ACCESS_TOKEN}" \
        "${API}?prefix=$(urlencode "$prefix")&fields=items(name,updated)" 2>/dev/null \
        | jq -r --arg ext ".${EXT}" '
            (.items // [])
            | map(select(.name | endswith($ext)))
            | sort_by(.updated)
            | last
            | .name // empty
          ' || true)
      [ -n "$target_name" ] && hit="prefix"
    fi

    if [ -z "$target_name" ]; then
      echo "ci-cache: miss for $key (prefix: ${prefix:-none})" >&2
      exit 1
    fi

    mkdir -p "$dest"
    start=$SECONDS
    if curl -fsS --retry 2 --retry-delay 2 \
      -H "Authorization: Bearer ${GCS_ACCESS_TOKEN}" \
      "${API}/$(urlencode "$target_name")?alt=media" \
      | "${DECOMPRESS[@]}" \
      | tar -xf - -C "$dest"; then
      matched="${target_name%."${EXT}"}"
      echo "ci-cache: restored ($hit) $matched in $((SECONDS - start))s" >&2
      if [ -n "${GITHUB_OUTPUT:-}" ]; then
        echo "hit=$hit" >> "$GITHUB_OUTPUT"
        echo "matched=$matched" >> "$GITHUB_OUTPUT"
      fi
      exit 0
    else
      echo "ci-cache: restore failed for $target_name, cleaning $dest" >&2
      rm -rf "$dest"
      exit 1
    fi
    ;;

  save)
    src="${1:?missing src-dir}"
    max_mb="${2:-0}"
    shift 2 || shift 1
    if [ -z "${GCS_ACCESS_TOKEN:-}" ]; then
      echo "ci-cache: no GCS_ACCESS_TOKEN, skipping GCS save for $key" >&2
      exit 0
    fi
    if [ ! -d "$src" ]; then
      echo "ci-cache: source directory $src does not exist, skipping save" >&2
      exit 0
    fi

    tmp="${RUNNER_TEMP:-/tmp}/ci-cache-$$.${EXT}"
    trap 'rm -f "$tmp"' EXIT
    start=$SECONDS
    if ! tar -cf - "$@" -C "$src" . | "${COMPRESS[@]}" > "$tmp"; then
      echo "::notice::ci-cache: archive failed for $key (continuing)" >&2
      exit 0
    fi

    size_bytes=$(wc -c < "$tmp" | tr -d ' ')
    size_mb=$((size_bytes / 1024 / 1024))
    if [ "$max_mb" -gt 0 ] && [ "$size_mb" -gt "$max_mb" ]; then
      echo "::notice::ci-cache: $key is ${size_mb} MB (cap ${max_mb} MB), skipping save" >&2
      exit 0
    fi

    obj_name="${key}.${EXT}"
    if curl -fsS --retry 2 --retry-delay 2 -X POST \
      -H "Authorization: Bearer ${GCS_ACCESS_TOKEN}" \
      -H "Content-Type: application/octet-stream" \
      -T "$tmp" \
      "${UPLOAD_API}?uploadType=media&name=$(urlencode "$obj_name")" \
      -o /dev/null; then
      echo "ci-cache: saved $key (${size_mb} MB) in $((SECONDS - start))s" >&2
    else
      echo "::notice::ci-cache: could not upload $key to gs://${bucket} (continuing)" >&2
    fi
    ;;

  *)
    echo "Unknown command: $cmd" >&2
    exit 2
    ;;
esac
