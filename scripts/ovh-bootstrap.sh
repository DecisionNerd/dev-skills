#!/usr/bin/env bash
# Bootstrap an Ubuntu login account on an OVH server. Run: bash scripts/ovh-bootstrap.sh
# Uses sudo for apt and Tailscale; user tools/skills live in the invoking home.
# Upstream installers, npm packages and skill repositories float to current versions.
# Re-running can update tools and replace installed skill copies. Review before use.
set -Eeuo pipefail
if [[ $EUID -eq 0 ]]; then echo "Run as the intended login user, not root." >&2; exit 1; fi
[[ -r /etc/os-release ]] || { echo "Missing /etc/os-release" >&2; exit 1; }
. /etc/os-release
[[ ${ID:-} == ubuntu ]] || { echo "This script supports Ubuntu only." >&2; exit 1; }
case "$(uname -m)" in
x86_64) arch=x64 ;;
aarch64|arm64) arch=arm64 ;;
*) echo "Unsupported architecture: $(uname -m)" >&2; exit 1 ;;
esac
echo "Host: $(hostname); Ubuntu ${VERSION_ID:-unknown}; running kernel: $(uname -r)"
echo "Installed kernel images:"
dpkg-query -W -f='${Package} ${Version} ${Status}\n' 'linux-image-*' 2>/dev/null | grep 'install ok installed' || true
if [[ -e /var/run/reboot-required ]]; then echo "Ubuntu reports a reboot is required."; fi
echo "No full system upgrade or reboot is performed."
sudo -v
sudo apt-get update
sudo apt-get install -y ca-certificates curl git xz-utils gh
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
if ! command -v tailscale >/dev/null 2>&1; then
curl -fsSL --retry 3 https://tailscale.com/install.sh -o "$tmp/tailscale.sh"
sh "$tmp/tailscale.sh"
else
echo "Tailscale already installed; leaving its package and login state alone."
fi
# Install the latest Node 24.x release from nodejs.org in an isolated user directory.
base="$HOME/.local/share/ovh-bootstrap/node"
prefix="$HOME/.local/share/ovh-bootstrap/npm"
mkdir -p "$base/versions" "$prefix" "$HOME/.config/ovh-bootstrap"
node_url=https://nodejs.org/dist/latest-v24.x
curl -fsSL --retry 3 "$node_url/SHASUMS256.txt" -o "$tmp/SHASUMS256.txt"
file=$(awk -v a="$arch" '$2 ~ "^node-v24\\.[0-9]+\\.[0-9]+-linux-" a "\\.tar\\.xz$" {print $2; exit}' "$tmp/SHASUMS256.txt")
[[ -n $file ]] || { echo "No Node 24 archive found for $arch" >&2; exit 1; }
curl -fsSL --retry 3 "$node_url/$file" -o "$tmp/$file"
grep -F "  $file" "$tmp/SHASUMS256.txt" > "$tmp/node.check"
(cd "$tmp" && sha256sum -c node.check)
dir=${file%.tar.xz}
if [[ ! -d "$base/versions/$dir" ]]; then
tar -xJf "$tmp/$file" -C "$tmp"
mv "$tmp/$dir" "$base/versions/$dir"
fi
[[ -x "$base/versions/$dir/bin/node" ]] || { echo "Incomplete Node installation" >&2; exit 1; }
if [[ -e "$base/current" && ! -L "$base/current" ]]; then echo "Refusing to replace $base/current" >&2; exit 1; fi
ln -sfn "$base/versions/$dir" "$base/current"
envfile="$HOME/.config/ovh-bootstrap/env"
printf '%s\n' 'export PATH="$HOME/.local/share/ovh-bootstrap/npm/bin:$HOME/.local/share/ovh-bootstrap/docslime/bin:$HOME/.local/share/ovh-bootstrap/node/current/bin:$HOME/.local/bin:$PATH"' > "$envfile"
. "$envfile"
for rc in "$HOME/.profile" "$HOME/.bashrc"; do
touch "$rc"
if ! grep -Fq '# ovh-bootstrap path' "$rc"; then
printf '\n%s\n%s\n' '# ovh-bootstrap path' '[ -r "$HOME/.config/ovh-bootstrap/env" ] && . "$HOME/.config/ovh-bootstrap/env"' >> "$rc"
fi
done
# Official native installers; these may update existing per-user installations.
curl -fsSL --retry 3 https://t3.codes/install.sh -o "$tmp/t3-install.sh"
sh "$tmp/t3-install.sh"
curl -fsSL --retry 3 https://claude.ai/install.sh -o "$tmp/claude-install.sh"
bash "$tmp/claude-install.sh"
# DocSlime binary, isolated from any existing Cargo installation.
curl -fsSL --retry 3 https://github.com/DecisionNerd/DocSlime/releases/latest/download/docslime-installer.sh -o "$tmp/docslime-install.sh"
CARGO_HOME="$HOME/.local/share/ovh-bootstrap/docslime" sh "$tmp/docslime-install.sh"
# npm packages are isolated from the system Node/npm installation.
npm install -g --prefix "$prefix" @openai/codex @opencode/cli skills
# Install all skills from the three named repositories for these three agents.
for repo in DecisionNerd/dev-skills DecisionNerd/RedTeam DecisionNerd/DocSlime; do
skills add "$repo" --global --skill '*' --agent claude-code codex opencode --yes
done
for cmd in gh node npm npx tailscale t3 claude codex opencode skills docslime; do
command -v "$cmd" >/dev/null || { echo "Missing command: $cmd" >&2; exit 1; }
done
echo "Node: $(node --version); npm: $(npm --version)"
echo "Tools installed for $USER. Open a new login shell or run: . $envfile"
echo "On a new node, enroll Tailscale separately with sudo tailscale up."
echo "Authenticate GitHub CLI, Claude, Codex and OpenCode separately; no credentials are stored by this script."
echo "T3 is installed but not started or exposed. Configure it separately."
echo "Review installed kernel images and reboot requirements before scheduling maintenance."
