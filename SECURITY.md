# Security

**Report a vulnerability privately**, not in a public issue: open the repository's **Security** tab
and choose *Report a vulnerability*. Say what an attacker could do, how to reproduce it, and your
Nakaniwa version (Settings › *System*, or Windows' *Installed apps*). You get an answer as soon as the
maintainer can; this is a hobby project, without a guaranteed delay.

Only the [latest release](https://github.com/petishorus/nakaniwa/releases/latest) gets fixes.

**What Nakaniwa does not protect against, by design** ([docs/VISION.md §5](docs/VISION.md#5-what-nakaniwa-is-not)):

- a WSL instance is not a sandbox: programs in Nakaniwa can read and change your Windows files with
  your rights;
- the Linux user has `sudo` without a password;
- a rice can carry a script (`apply.sh`): read it before you install a rice from someone you do
  not know.
