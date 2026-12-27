# OVH Ubuntu bootstrap

`ovh-bootstrap.sh` prepares the current login account on an Ubuntu x86_64 or
aarch64 host. Run it as the intended non-root user with sudo access and network
access to Ubuntu, Node.js, GitHub, npm, Tailscale and the vendor sites.

From a checkout of this repository on the host:

```sh
bash scripts/ovh-bootstrap.sh
. "$HOME/.config/ovh-bootstrap/env"
```

Review the script and its upstream installers before running. Test it on a
disposable VM first; syntax has been checked, but a full install has not been
tested. The script stops on errors; resolve the error and rerun it.

## What it changes

- Installs GitHub CLI (`gh`) from configured Ubuntu apt repositories.
  Package availability and version depend on the host's repositories (e.g. Universe).
  Authenticate separately with `gh auth login` if needed.
- Uses sudo for apt prerequisites and the official Tailscale installer.
  Existing Tailscale is left alone. Enrollment is separate: `sudo tailscale up`.
- Installs Node 24.x in `~/.local/share/ovh-bootstrap/node` after checking its
  archive against the Node.js SHA256 list. npm tools use an isolated prefix.
- Runs the official T3 Code, Claude Code and DocSlime installers; installs
  Codex, OpenCode and the skills CLI from npm.
- Installs all skills from DecisionNerd/dev-skills, DecisionNerd/RedTeam and
  DecisionNerd/DocSlime globally for Claude Code, Codex and OpenCode.
- Adds a source line to `~/.profile` and `~/.bashrc` for the bootstrap PATH.
  Open a new login shell or source the env file shown above.

Versions and skill repositories float to their current releases. Re-running may
update tools and replace installed skill copies; review local customizations
first. Native installers may also modify their own per-user files or shell setup.
Credentials are not included: sign in to the tools separately.

## Kernel and maintenance

The script reports the running kernel, installed kernel images and the Ubuntu
reboot-required marker. It does not perform a full system upgrade or reboot.
Check older hosts separately and plan any kernel update and reboot
in a maintenance window. Older OS, glibc or kernel versions may not support the
current upstream binaries; a successful syntax check does not establish that.
