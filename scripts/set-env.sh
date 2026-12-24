#!/usr/bin/env bash
# ==============================================================================
# set-env.sh — Sync replaceable values from .env into non-interpolated YAML files
#
# Why this script exists:
#   Docker Compose reads .env automatically for Compose files, but Traefik static
#   configs (traefik.yml), File Provider rules (dynamic*.yml), and Authelia configs
#   do NOT expand $VAR placeholders on their own.
#   Edit ONLY your .env file, then run this script from any chapter folder:
#     ../../scripts/set-env.sh
#   (Or run ./scripts/set-env.sh from the repo root to update every chapter with .env.)
# ==============================================================================
set -euo pipefail

# Read a KEY=VALUE line literally from .env (preserves '$' inside Argon2/bcrypt hashes)
read_env_var() {
  local env_file="$1"
  local key="$2"
  local val=""
  if [[ -f "$env_file" ]]; then
    val="$(awk -v k="$key" '
      BEGIN { sq = sprintf("%c", 39) }
      /^[[:space:]]*#/ || /^[[:space:]]*$/ { next }
      {
        sub(/^[[:space:]]*export[[:space:]]+/, "")
        idx = index($0, "=")
        if (idx > 0) {
          lhs = substr($0, 1, idx - 1)
          gsub(/^[[:space:]]+|[[:space:]]+$/, "", lhs)
          if (lhs == k) {
            rhs = substr($0, idx + 1)
            sub(/\r$/, "", rhs)
            # Strip matching surrounding single or double quotes if present
            if ((substr(rhs, 1, 1) == "\"" && substr(rhs, length(rhs), 1) == "\"") ||
                (substr(rhs, 1, 1) == sq && substr(rhs, length(rhs), 1) == sq)) {
              rhs = substr(rhs, 2, length(rhs) - 2)
            }
            found = rhs
          }
        }
      }
      END { printf "%s", found }
    ' "$env_file")"
  fi
  printf '%s' "$val"
}

# Portable in-place awk rewrite helper (works identically on Linux and macOS)
rewrite_with_awk() {
  local file="$1"
  local awk_prog="$2"
  shift 2
  local tmp
  tmp="$(mktemp)"
  awk "$@" "$awk_prog" "$file" > "$tmp"
  mv "$tmp" "$file"
}

apply_chapter_env() {
  local dir="$1"
  local env_file="$dir/.env"
  if [[ ! -f "$env_file" ]]; then
    return 0
  fi

  local acme_email my_domain ext_url crowdsec_key authelia_email authelia_hash
  acme_email="$(read_env_var "$env_file" "ACME_EMAIL")"
  my_domain="$(read_env_var "$env_file" "MY_DOMAIN")"
  ext_url="$(read_env_var "$env_file" "EXTERNAL_BACKEND_URL")"
  crowdsec_key="$(read_env_var "$env_file" "CROWDSEC_LAPI_KEY")"
  authelia_email="$(read_env_var "$env_file" "AUTHELIA_USER_EMAIL")"
  authelia_hash="$(read_env_var "$env_file" "AUTHELIA_PASSWORD_HASH")"

  # Action 1: Update `email:` inside traefik.yml / traefik-debug.yml / traefik-production-template.yml from ACME_EMAIL
  if [[ -n "$acme_email" ]]; then
    for tf in traefik.yml traefik-debug.yml traefik-production-template.yml; do
      if [[ -f "$dir/$tf" ]] && grep -qE '^[[:space:]]*email:' "$dir/$tf"; then
        rewrite_with_awk "$dir/$tf" '
          /^[[:space:]]*email:[[:space:]]*/ {
            match($0, /^[[:space:]]*email:[[:space:]]*/)
            print substr($0, 1, RLENGTH) new_email
            next
          }
          { print }
        ' -v new_email="$acme_email"
        echo "  [Updated ACME email] $tf -> $acme_email"
        if [[ "$acme_email" == "your-email@example.com" || "$acme_email" == *"@example.com" ]]; then
          echo "  [WARN] ACME_EMAIL in $dir/.env is still '$acme_email' (Let'\''s Encrypt rejects @example.com!)"
        fi
      fi
    done
  fi

  # Action 2: Update Host(`sub.<domain>`) & CORS origins in dynamic File Provider YAMLs from MY_DOMAIN
  if [[ -n "$my_domain" ]]; then
    for df in "$dir"/dynamic*.yml "$dir"/dynamic_conf/*.yml; do
      [[ -f "$df" ]] || continue
      if grep -qE 'Host\(`[a-zA-Z0-9_-]+\.[^`]+`\)|https://app\.[^"]+' "$df"; then
        rewrite_with_awk "$df" '
          {
            line = $0
            out = ""
            while (match(line, /Host\(`[a-zA-Z0-9_-]+\.[^`]+`\)/)) {
              prefix = substr(line, 1, RSTART - 1)
              token = substr(line, RSTART, RLENGTH)
              line = substr(line, RSTART + RLENGTH)
              sub(/^Host\(`/, "", token)
              sub(/`\)$/, "", token)
              dot = index(token, ".")
              subhost = substr(token, 1, dot - 1)
              out = out prefix "Host(`" subhost "." dom "`)"
            }
            line = out line
            if (match(line, /https:\/\/app\.[^"]+/)) {
              prefix = substr(line, 1, RSTART - 1)
              suffix = substr(line, RSTART + RLENGTH)
              line = prefix "https://app." dom suffix
            }
            print line
          }
        ' -v dom="$my_domain"
        echo "  [Updated MY_DOMAIN] $(basename "$df") -> *.$my_domain"
      fi
    done
  fi

  # Action 3: Update LAN backend URL in dynamic_conf/my-external-app.yml (Chapter 03) from EXTERNAL_BACKEND_URL
  if [[ -n "$ext_url" && -f "$dir/dynamic_conf/my-external-app.yml" ]]; then
    rewrite_with_awk "$dir/dynamic_conf/my-external-app.yml" '
      /^[[:space:]]*-[[:space:]]*url:[[:space:]]*/ {
        match($0, /^[[:space:]]*-[[:space:]]*url:[[:space:]]*/)
        print substr($0, 1, RLENGTH) "\"" new_url "\""
        next
      }
      { print }
    ' -v new_url="$ext_url"
    echo "  [Updated EXTERNAL_BACKEND_URL] dynamic_conf/my-external-app.yml -> $ext_url"
  fi

  # Action 4: Update Authelia domain, URLs, random secrets, user email & Argon2 hash (Chapter 14) from .env
  if [[ -f "$dir/authelia-configuration.yml" ]]; then
    local jwt_rand sess_rand enc_rand
    jwt_rand="$(openssl rand -hex 24 2>/dev/null || printf 'dev_jwt_secret_%s_change_in_prod_32chars' "$(date +%s)")"
    sess_rand="$(openssl rand -hex 24 2>/dev/null || printf 'dev_sess_secret_%s_change_in_prod_32ch' "$(date +%s)")"
    enc_rand="$(openssl rand -hex 24 2>/dev/null || printf 'dev_enc_key_%s_change_in_prod_32chars!' "$(date +%s)")"
    rewrite_with_awk "$dir/authelia-configuration.yml" '
      BEGIN { sq = sprintf("%c", 39) }
      {
        line = $0
        if (dom != "") {
          if (line ~ /domain:[[:space:]]*"whoami\./) { sub(/"whoami\.[^"]+"/, "\"whoami." dom "\"", line) }
          else if (line ~ ("^[[:space:]]*-[[:space:]]*domain:[[:space:]]*" sq)) { sub(sq "[^" sq "]+" sq, sq dom sq, line) }
          if (line ~ /authelia_url:/) { sub("https://auth\\.[^" sq "]+", "https://auth." dom, line) }
          if (line ~ /default_redirection_url:/) { sub("https://whoami\\.[^" sq "]+", "https://whoami." dom, line) }
        }
        if (line ~ ("jwt_secret:[[:space:]]*" sq "replace_with_")) { sub(sq "replace_with_[^" sq "]+" sq, sq jwt_val sq, line) }
        if (line ~ ("secret:[[:space:]]*" sq "replace_with_")) { sub(sq "replace_with_[^" sq "]+" sq, sq sess_val sq, line) }
        if (line ~ ("encryption_key:[[:space:]]*" sq "replace_with_")) { sub(sq "replace_with_[^" sq "]+" sq, sq enc_val sq, line) }
        print line
      }
    ' -v dom="${my_domain:-}" -v jwt_val="$jwt_rand" -v sess_val="$sess_rand" -v enc_val="$enc_rand"
    echo "  [Updated Authelia config] authelia-configuration.yml (domain + secrets)"
  fi

  if [[ -f "$dir/users_database.yml" ]]; then
    rewrite_with_awk "$dir/users_database.yml" '
      {
        line = $0
        if (uemail != "" && line ~ /^[[:space:]]*email:[[:space:]]*/) {
          match(line, /^[[:space:]]*email:[[:space:]]*/)
          line = substr(line, 1, RLENGTH) uemail
        }
        if (uhash != "" && line ~ /^[[:space:]]*password:[[:space:]]*/) {
          match(line, /^[[:space:]]*password:[[:space:]]*/)
          line = substr(line, 1, RLENGTH) "\"" uhash "\""
        }
        print line
      }
    ' -v uemail="${authelia_email:-}" -v uhash="${authelia_hash:-}"
    echo "  [Updated Authelia users] users_database.yml"
  fi

  # Action 5: Update CrowdSec LAPI bouncer key in dynamic-crowdsec.yml (Chapter 16) from CROWDSEC_LAPI_KEY
  if [[ -n "$crowdsec_key" && -f "$dir/dynamic-crowdsec.yml" ]]; then
    rewrite_with_awk "$dir/dynamic-crowdsec.yml" '
      /^[[:space:]]*crowdsecLapiKey:[[:space:]]*/ {
        match($0, /^[[:space:]]*crowdsecLapiKey:[[:space:]]*/)
        print substr($0, 1, RLENGTH) "\"" ckey "\""
        next
      }
      { print }
    ' -v ckey="$crowdsec_key"
    echo "  [Updated CrowdSec key] dynamic-crowdsec.yml"
  fi
}

TARGET_DIR="$(pwd)"
if [[ -d "$TARGET_DIR/chapters" && ! -f "$TARGET_DIR/.env" ]]; then
  echo "Applying .env settings across all prepared chapters..."
  for ch_dir in "$TARGET_DIR"/chapters/*/; do
    if [[ -f "$ch_dir/.env" ]]; then
      echo "-> $(basename "$ch_dir")"
      apply_chapter_env "${ch_dir%/}"
    fi
  done
else
  if [[ ! -f "$TARGET_DIR/.env" ]]; then
    if [[ -f "$TARGET_DIR/.env.example" ]]; then
      cp -a "$TARGET_DIR/.env.example" "$TARGET_DIR/.env"
      echo "Created .env from .env.example in $TARGET_DIR"
    else
      echo "ERROR: No .env or .env.example found in $TARGET_DIR." >&2
      exit 1
    fi
  fi
  echo "Applying .env settings in $(basename "$TARGET_DIR")..."
  apply_chapter_env "$TARGET_DIR"
fi

echo "Done! Your YAML configs are now synced with .env."
