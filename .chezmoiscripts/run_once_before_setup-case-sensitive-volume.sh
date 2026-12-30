#!/bin/zsh
set -euo pipefail

source "$CHEZMOI_SOURCE_DIR/.chezmoiscripts/.lib/step.zsh"

volume=$HOME/Code
field() { diskutil info -plist "$1" | plutil -extract "$2" raw -o - -; }

if [[ -d $volume && $(stat -f %d "$volume") != $(stat -f %d "$HOME") ]]; then
  uuid=$(field "$volume" VolumeUUID)
  grep -q "^UUID=${uuid}[[:space:]]*${volume}[[:space:]]*apfs[[:space:]]*rw" /etc/fstab ||
    fail "$volume is mounted, but /etc/fstab does not mount that volume there, so it would be missing after a restart"
  exit 0
fi
! grep -q "^[^#]*[[:space:]]${volume}[[:space:]]" /etc/fstab 2>/dev/null ||
  fail "/etc/fstab lists $volume, but it is not mounted; mount it or remove the line"
! diskutil info Code >/dev/null 2>&1 || fail "A volume named Code exists, but it is not mounted at $volume"
mkdir -p "$volume"
[[ -z $(ls -A "$volume") ]] || fail "$volume must be empty before a volume is mounted over it"

container=$(field "$(stat -f %Sd "$HOME")" APFSContainerReference)
sudo diskutil apfs addVolume "$container" "Case-sensitive APFS" Code -mountpoint "$volume"
# diskutil creates the volume root as root:wheel.
sudo chown "$UID:$GID" "$volume"
uuid=$(field "$volume" VolumeUUID)
# The leading newline ends a last line that lacks one.
print -r -- $'\n'"UUID=$uuid $volume apfs rw 0 2" | sudo tee -a /etc/fstab >/dev/null
