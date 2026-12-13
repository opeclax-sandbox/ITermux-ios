# Darling Runtime on GitHub Actions

## Purpose

This workflow is a disposable CI smoke test for Darling on a GitHub-hosted Ubuntu 24.04 x86_64 runner. It does not provision a VPS or create a persistent runtime service.

## Run

1. Open **Actions** in the ITermux repository.
2. Select **Darling Runtime Smoke Test**.
3. Choose **Run workflow**.
4. Inspect the job log and download the `darling-runtime-diagnostics` artifact.

The workflow also runs for pull requests that change this workflow or this document.

## Checks performed

- Ubuntu 24.04 and x86_64 host identity.
- Linux kernel version 5.0 or newer.
- `/dev/fuse` availability.
- Downloads the Debian package archive attached to the latest official Darling GitHub release.
- Installs the release packages and runs `darling shell echo ...`.

The Darling project documents Linux 5.0+ and x86_64 as requirements. A successful CI run proves only that the runtime can execute on that ephemeral runner for the duration of the job.

## Important limitations

- GitHub-hosted runners are temporary. The installed runtime and Darling prefix disappear when the job ends.
- This workflow is not an always-on shell host, remote terminal, or deployment target for ITermux users.
- If GitHub's runner does not expose FUSE or another required kernel facility, the smoke test fails with diagnostics. Do not weaken the kernel checks to force a green result.
- The workflow downloads packages from the official `darlinghq/darling` release. It does not copy third-party repackaged binaries into ITermux.
