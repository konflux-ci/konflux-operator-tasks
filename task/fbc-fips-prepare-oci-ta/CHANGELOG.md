# Changelog

## Unreleased

### Changed

- Set step `computeResources` from analyzer MAX+5% (2026-11-05; short retention): `use-trusted-artifact` 3Gi/50m (no observability → match TA default); `get-unique-related-images` 12Gi+`limits.cpu` → 6Gi/1000m (no `limits.cpu`); `split-into-buckets` 192Mi/350m; `create-buckets-artifact` 64Mi/50m (KONFLUX-14672).

### Fixed

- Bumped the `konflux-test` image to `v1.5.13` using the `latest` digest.
- Bumped the `konflux-test` image to `v1.5.11` using the `latest` digest.
- Bumped the `konflux-test` image to `v1.5.9`.
- Bumped the `konflux-test` image to `v1.5.7`.
- Replace the ad-hoc 4-line minor-version arithmetic with a call to the shared `get_prev_ocp_version()` helper now available in `utils.sh` (`konflux-test:v1.5.0`). The helper correctly handles the v5.0 → v4.22 cross-major boundary.

## 0.2

### Added

- Binaryless, multi-version variant of `fbc-fips-prepare-oci-ta`.
- Reads the **list** of target OCP versions from the `com.redhat.fbc.openshift.version` label and extracts unreleased relatedImages **per version** (dedupe key is `(image, version)`), sharing the fragment render and per-bundle render across all versions.
- Splits images into per-version buckets named `bucket-<version>-<index>.txt`.
- New `BUCKET_IDS` array result replacing `BUCKET_INDICES`, holding one `"<ocp-version>-<bucket-index>"` entry per bucket that received at least one image, so every branch of the check task's matrix has work to do. A bucket ID is also the stem of its bucket file, so no lookup table is needed. `["none-0"]` is emitted as a sentinel when there is nothing to scan, since a matrix over an empty array would skip the check task and leave the pipeline without a `TEST_OUTPUT`.
- `NUM_BUCKETS` now means the maximum number of buckets **per OCP version**. Versions are sized independently, each capped at its own image count.
- `TOTAL_IMAGES` now counts `(image, version)` pairs.
- Image sizes are fetched once for the union of all versions' relatedImages rather than once per `(image, version)` pair.

### Fixed

- Fail with a clear error instead of crashing on a `jq` parse error when `get_ocp_version_from_fbc_fragment` falls back to a plain version string (returned when the `com.redhat.fbc.openshift.version` label is missing) instead of the expected JSON array.
- Break load-balancing ties on bucket image count. Comparing bucket weights alone sent every image to bucket 0 whenever all sizes were equal - which is what happens when no image size can be resolved, leaving one bucket with the entire scan and the rest empty.
- Estimate an image whose size cannot be determined at the median of the known sizes instead of 0, so that an image with no reachable registry or mirror is not treated as weightless by the balancer.
- Normalise the output of `skopeo inspect | jq` before comparing it numerically. A failed inspection left `jq` with empty input, which produced `[: : integer expected` on stderr.

### Note

Designed to work with `fbc-fips-check-matrix-based-oci-ta` 0.2. The per-version split is required because `check-payload` applies a per-OCP-version exception set via `-V=<version>`.

## 0.1

### Added

- Initial version of `fbc-fips-prepare-oci-ta` task
- Extracts unique relatedImages from unreleased FBC operator bundles
- Size-based load balancing across configurable number of buckets
- Parallel image size fetching with mirror support
- Creates OCI artifact with bucket files for matrix expansion
- Error propagation via `test_output.txt` in bucket artifact

### Note

This task is designed to work with `fbc-fips-check-matrix-based-oci-ta` for parallel FIPS checking.
