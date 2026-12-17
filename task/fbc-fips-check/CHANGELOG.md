# Changelog

## Unreleased

### Added

- Added `push-fips-report` step to attach `fips-report.json` as an OCI referrer to the FBC fragment image after the FIPS scan completes (CLOUDDST-33284).
- Added `bundle_image_map.json` mapping each unreleased bundle name to its related image pullspecs, enabling bundle-scoped FIPS report output (CLOUDDST-33370).

### Fixed

- Set a 4 GiB Go memory target in `get-unique-related-images` to reduce memory pressure when OPM renders large catalogs such as OCP 4.16.
- Bumped the `konflux-test` image to `v1.5.14` using the `latest` digest.
- Updated the `fips-operator-check-step-action` revision to `c42cbaa` (`origin/main`).
- Bumped the `konflux-test` image to `v1.5.13` using the `latest` digest.
- Updated the `fips-operator-check-step-action` revision to `f2ef54f` (`origin/main`).
- Bumped the `konflux-test` image to `v1.5.11` using the `latest` digest.
- Updated the `fips-operator-check-step-action` revision to `1bbd699` (`origin/main`).
- Bumped the `konflux-test` image to `v1.5.9`.
- Updated the `fips-operator-check-step-action` revision parameter to use `check-payload` release `0.4.1`.
- Bumped the `konflux-test` image to `v1.5.7`.
- Updated the `fips-operator-check-step-action` revision parameter to `006b00e`.
- Updated the `fips-operator-check-step-action` revision parameter to use `check-payload` release `0.3.17`.
- Updated the `fips-operator-check-step-action` revision parameter to use `check-payload` release `0.3.15`.
- Replace the ad-hoc 4-line minor-version arithmetic with a call to the shared `get_prev_ocp_version()` helper now available in `utils.sh` (`konflux-test:v1.5.0`). The helper correctly handles the v5.0 → v4.22 cross-major boundary.
- Updated the `fips-operator-check-step-action` revision parameter to use `check-payload` release `0.3.14`.

## 0.1

### Added

- Initial version of `fbc-fips-check` task
- FBC fragment FIPS checking with `check-payload` for unreleased operator bundles
- Legacy bundle exemption for qualifying Red Hat subscriptions when the bundle predates the FIPS requirement date (January 31, 2025), unless the bundle explicitly claims FIPS compliance
- Parameters include `MAX_PARALLEL` and `image-mirror-set-path` for mirror resolution

### Note

Workspace-source variant; the Trusted Artifacts equivalent is `fbc-fips-check-oci-ta`.
