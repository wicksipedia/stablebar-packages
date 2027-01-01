#!/bin/zsh
set -o pipefail
umask 077

avatar() {
  local files=("$HOME"/Library/Caches/com.openai.sky.app/DotAvatars/*.json(N.om[1]))
  (( ${#files} )) || return 1
  local source=$files[1] cache="$HOME/Library/Caches/StableBar/chatgpt-dot"
  local modified tmp
  modified=$(stat -f %m "$source") || return 1
  local image="$cache/${source:t:r}-$modified.png"

  if [[ ! -s $image ]]; then
    mkdir -p "$cache" || return 1
    tmp=$(mktemp "$cache/avatar.XXXXXXXX") || return 1
    {
      plutil -extract data raw -o - "$source" | base64 -D > "$tmp" || return 1
      [[ -s $tmp ]] && sips -g format "$tmp" | grep -q 'format: png' || return 1
      mv "$tmp" "$image" || return 1
    } always {
      [[ ! -f $tmp ]] || rm -f "$tmp"
    }
  fi
  plutil -insert fields.avatar -string "$image" -o - - <<< '{"text":"ChatGPT Dot","fields":{}}'
}

avatar 2>/dev/null || print -r -- '{"text":"ChatGPT Dot","fields":{"fallback":"bubble.fill"}}'
