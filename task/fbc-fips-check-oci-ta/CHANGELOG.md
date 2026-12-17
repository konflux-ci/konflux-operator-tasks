# Changelog

## Unreleased

### Added

- Added `push-fips-report` step to attach `fips-report.json` as an OCI referrer to the FBC fragment image after the FIPS scan completes (CLOUDDST-33284).
- Added `bundle_image_map.json` mapping each unreleased bundle name to its related image pullspecs, enabling bundle-scoped FIPS report output (CLOUDDST-33370).

### Changed

- Set `use-trusted-artifact` step `computeResources` to 3Gi memory (req=lim) and 50m CPU request (no `limits.cpu`), from the TA generator default (KONFLUX-14671).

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
- Replace the ad-hoc 4-line minor-version arithmetic with a call to the shared `get_prev_ocp_version()` helper now available in `utils.sh` (`konflux-test:v1.5.0`). The helper correctly handles the v5.0 → v4.22 cross-major boundary.
- Updated the `fips-operator-check-step-action` revision parameter to use `check-payload` release `0.3.14`.
- Updated the `fips-operator-check-step-action` revision parameter to use `check-payload` release `0.3.15`.
- Updated the `fips-operator-check-step-action` revision parameter to use `check-payload` release `0.3.17`.

## 0.1

### Added

- Initial version of `fbc-fips-check-oci-ta` task
- Trusted Artifacts (`SOURCE_ARTIFACT`) variant of FBC fragment FIPS checking with `check-payload`
- Scans relatedImages from unreleased operator bundles in an FBC fragment image
- Parameters include `MAX_PARALLEL` and `image-mirror-set-path` for mirror resolution

### Note

This is the Trusted Artifacts variant of `fbc-fips-check` (`fbc-fips-check` uses a workspace source instead of `SOURCE_ARTIFACT`).
