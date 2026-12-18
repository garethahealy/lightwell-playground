#!/usr/bin/env bash
# Vendor a skill tree into this repo. Run from the repository root.
set -euo pipefail
shopt -s nullglob dotglob

usage() {
  cat >&2 <<'EOF'
usage: vendor-skills.sh gh --repo URL --ref REF --src PATH --dest DIR --peer-manifest PATH
       vendor-skills.sh rh --repo URL --ref REF --src PATH --dest DIR --manifest PATH --fetch-script PATH
EOF
  exit 2
}

require_args() {
  local missing=()
  local name value
  for name in "$@"; do
    value="${!name}"
    if [[ -z "${value}" ]]; then
      missing+=("${name}")
    fi
  done
  if [[ ${#missing[@]} -gt 0 ]]; then
    echo "missing ${missing[*]}" >&2
    exit 2
  fi
}

parse_args() {
  REPO=""
  REF=""
  SRC=""
  DEST=""
  PEER_MANIFEST=""
  MANIFEST=""
  FETCH_SCRIPT=""
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --repo | --ref | --src | --dest | --peer-manifest | --manifest | --fetch-script)
        if [[ $# -lt 2 ]]; then
          echo "missing value for $1" >&2
          exit 2
        fi
        case "$1" in
          --repo) REPO="$2" ;;
          --ref) REF="$2" ;;
          --src) SRC="$2" ;;
          --dest) DEST="$2" ;;
          --peer-manifest) PEER_MANIFEST="$2" ;;
          --manifest) MANIFEST="$2" ;;
          --fetch-script) FETCH_SCRIPT="$2" ;;
        esac
        shift 2
        ;;
      *)
        echo "unknown argument: $1" >&2
        usage
        ;;
    esac
  done
}

clone_repo() {
  git clone --depth 1 --branch "$2" "$1" "$3"
}

require_dir() {
  if [[ ! -d "$1" ]]; then
    echo "clone missing $1" >&2
    exit 1
  fi
}

require_file() {
  if [[ ! -f "$1" ]]; then
    echo "clone missing $1" >&2
    exit 1
  fi
}

reject_listed() {
  local label="$1" src="$2" keep_file="$3" owner="$4" path name
  for path in "${src}"/*; do
    [[ -e "${path}" ]] || continue
    name="$(basename "${path}")"
    if grep -Fxq -- "${name}" "${keep_file}"; then
      echo "${label}: ${DEST}/${name} is owned by ${owner}" >&2
      exit 1
    fi
  done
}

reject_existing() {
  local label="$1" src="$2" path name
  for path in "${src}"/*; do
    [[ -e "${path}" ]] || continue
    name="$(basename "${path}")"
    if [[ -e "${DEST}/${name}" ]]; then
      echo "${label}: ${DEST}/${name} already exists" >&2
      exit 1
    fi
  done
}

remove_recorded() {
  local manifest="$1" name
  [[ -f "${manifest}" ]] || return 0
  while IFS= read -r name || [[ -n "${name}" ]]; do
    [[ -z "${name}" ]] && continue
    rm -rf "${DEST:?}/${name}"
  done < "${manifest}"
}

remove_except() {
  local keep_file="$1" path name
  for path in "${DEST:?}"/*; do
    [[ -e "${path}" ]] || continue
    name="$(basename "${path}")"
    if grep -Fxq -- "${name}" "${keep_file}"; then
      continue
    fi
    rm -rf "${path}"
  done
}

copy_skill_tree() {
  local src="$1" path found=0
  for path in "${src}"/*; do
    [[ -e "${path}" ]] || continue
    found=1
    break
  done
  if [[ "${found}" -eq 0 ]]; then
    echo "clone has no skills in ${src}" >&2
    exit 1
  fi
  mkdir -p "${DEST:?}"
  cp -a "${src}/." "${DEST}/"
}

write_manifest() {
  local src="$1" manifest="$2" tmp="$3" path name
  : > "${tmp}"
  for path in "${src}"/*; do
    [[ -e "${path}" ]] || continue
    name="$(basename "${path}")"
    printf '%s\n' "${name}" >> "${tmp}"
  done
  sort "${tmp}" > "${manifest}"
}

announce_install() {
  echo "Installed skills from ${REPO}@${REF} into ${DEST}"
}

prepare_src() {
  local workdir="$1"
  clone_repo "${REPO}" "${REF}" "${workdir}/repo"
  SRC_DIR="${workdir}/repo/${SRC}"
  require_dir "${SRC_DIR}"
  mkdir -p "${DEST}"
}

vendor_gh() {
  local workdir="$1"
  shift
  parse_args "$@"
  require_args REPO REF SRC DEST PEER_MANIFEST
  prepare_src "${workdir}"

  local keep="${workdir}/keep"
  if [[ -f "${PEER_MANIFEST}" ]]; then
    cat "${PEER_MANIFEST}" > "${keep}"
  else
    : > "${keep}"
  fi
  printf '%s\n' ".rh-skills-manifest" >> "${keep}"

  reject_listed gh-skills "${SRC_DIR}" "${keep}" rh-skills
  remove_except "${keep}"
  copy_skill_tree "${SRC_DIR}"
  announce_install
}

vendor_rh() {
  local workdir="$1"
  shift
  parse_args "$@"
  require_args REPO REF SRC DEST MANIFEST FETCH_SCRIPT
  prepare_src "${workdir}"

  local fetch_src="${workdir}/repo/${FETCH_SCRIPT}"
  require_file "${fetch_src}"
  remove_recorded "${MANIFEST}"
  reject_existing rh-skills "${SRC_DIR}"
  copy_skill_tree "${SRC_DIR}"
  write_manifest "${SRC_DIR}" "${MANIFEST}" "${workdir}/names"
  mkdir -p "$(dirname "${FETCH_SCRIPT}")"
  cp -a "${fetch_src}" "${FETCH_SCRIPT}"
  announce_install
}

main() {
  local cmd="${1:-}"
  if [[ $# -gt 0 ]]; then
    shift
  fi
  # Global so the EXIT trap can still see it after main returns.
  workdir="$(mktemp -d)"
  trap 'rm -rf "${workdir}"' EXIT
  case "${cmd}" in
    gh) vendor_gh "${workdir}" "$@" ;;
    rh) vendor_rh "${workdir}" "$@" ;;
    *) usage ;;
  esac
}

main "$@"
