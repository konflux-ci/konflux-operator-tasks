# Changelog

## Unreleased

### Added

- Support for binaryless FBC fragments, which declare a **list** of target OCP versions via the `dev.konflux-ci.fbc.openshift.versions` label. The mode is selected from the fragment itself, so no parameter changes and no new task version are required:
  - **binaryless** — the label is present. Unreleased relatedImages are extracted **per version** (dedupe key is `(image, version)`) against that version's `redhat-operator-index` tag, sharing the fragment render and per-bundle render across all versions. Only permitted for OCP versions >= v4.15.
  - **base-image** — the label is absent and a single target OCP version is derived from the fragment's base image, resolving its index through `get_target_fbc_catalog_image` as before. This is one iteration of the same per-version loop.

  The per-version split is required because `check-payload` applies a per-OCP-version exception set via `-V=<version>`.

### Changed

- `BUCKET_INDICES` entries are now `"<ocp-version>-<bucket-index>"` (e.g. `"4.18-0"`) rather than a bare index, and name the stem of their bucket file. Only buckets that received at least one image are listed, so every branch of the check task's matrix has work to do. `["none-0"]` is emitted as a sentinel when there is nothing to scan, since a matrix over an empty array would skip the check task and leave the pipeline without a `TEST_OUTPUT`. The result name, type, and its role as an opaque matrix value are unchanged — `fbc-fips-check-matrix-based-oci-ta` consumes each entry as a bucket-file stem.
- `NUM_BUCKETS` now means the maximum number of buckets **per OCP version**. Versions are sized independently, each capped at their own image count. For a base-image fragment (one version) this is the previous behaviour.
- `TOTAL_IMAGES` now counts `(image, version)` pairs. For a base-image fragment this equals the previous count of unique images.
- In base-image mode the task still ships a shared `target_ocp_version.txt` in the buckets artifact. The check task derives its version from the bucket ID, but keeping the file lets an older `fbc-fips-check-matrix-based-oci-ta` run against this task while MintMaker bumps the two refs independently.
- Image sizes are fetched once for the union of all versions' relatedImages rather than once per `(image, version)` pair.
- Set step `computeResources` from analyzer MAX+5% (2026-11-05; short retention): `use-trusted-artifact` 3Gi/50m (no observability → match TA default); `get-unique-related-images` 12Gi+`limits.cpu` → 6Gi/1000m (no `limits.cpu`); `split-into-buckets` 192Mi/350m; `create-buckets-artifact` 64Mi/50m (KONFLUX-14672).

### Fixed

- Continue to the next arch instead of exiting the whole step when a fragment arch has no unreleased bundles. A multi-arch fragment previously stopped after the first such arch and silently skipped the rest.
- Break load-balancing ties on bucket image count. Comparing bucket weights alone sent every image to bucket 0 whenever all sizes were equal - which is what happens when no image size can be resolved, leaving one bucket with the entire scan and the rest empty.
- Estimate an image whose size cannot be determined at the median of the known sizes instead of 0, so that an image with no reachable registry or mirror is not treated as weightless by the balancer.
- Normalise the output of `skopeo inspect | jq` before comparing it numerically. A failed inspection left `jq` with empty input, which produced `[: : integer expected` on stderr.

- Bumped the `konflux-test` image to `v1.5.13` using the `latest` digest.
- Bumped the `konflux-test` image to `v1.5.11` using the `latest` digest.
- Bumped the `konflux-test` image to `v1.5.9`.
- Bumped the `konflux-test` image to `v1.5.7`.
- Replace the ad-hoc 4-line minor-version arithmetic with a call to the shared `get_prev_ocp_version()` helper now available in `utils.sh` (`konflux-test:v1.5.0`). The helper correctly handles the v5.0 → v4.22 cross-major boundary.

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
