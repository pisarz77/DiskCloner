#!/usr/bin/env bash
# Install the newest stable release of a scanner that is at least 7 days old (7-day cooldown for vendor
# releases: Trivy 0.69.4 was malicious, CVE-2026-33634). Not a pin: every run picks the version again.
# Usage: install-scanner.sh gitleaks|trivy DEST_DIR   (needs gh with GH_TOKEN, jq, linux x64)
set -euo pipefail
tool=$1 dest=$2
case $tool in
  gitleaks) repo=gitleaks/gitleaks;   asset='gitleaks_*_linux_x64.tar.gz' ;;
  trivy)    repo=aquasecurity/trivy;  asset='trivy_*_Linux-64bit.tar.gz' ;;
  *) echo "unknown tool: $tool" >&2; exit 2 ;;
esac
tag=$(gh api "repos/$repo/releases?per_page=30" | jq -r '
  [.[] | select((.draft or .prerelease) | not)
       | select((.published_at | fromdateiso8601) < (now - 7 * 86400))
       # an asset replaced later is not covered by the release date
       | select(all(.assets[]; (.updated_at | fromdateiso8601) < (now - 7 * 86400)))]
  | max_by(.tag_name | ltrimstr("v") | split(".") | map(tonumber)) | .tag_name')
[[ $tag == v* ]] || { echo "no $tool release older than 7 days" >&2; exit 1; }
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
gh release download "$tag" -R "$repo" -D "$work" -p "$asset" -p '*_checksums.txt'
(cd "$work" && sha256sum --check --ignore-missing --strict ./*_checksums.txt)
mkdir -p "$dest"
tar -xzf "$work"/*.tar.gz -C "$dest" "$tool"
echo "$tool $tag"
