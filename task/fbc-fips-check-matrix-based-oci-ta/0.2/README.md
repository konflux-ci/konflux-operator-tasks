# fbc-fips-check-matrix-based-oci-ta task (0.2, binaryless multi-version)

This is the matrix version of `fbc-fips-check-oci-ta` 0.2 (binaryless). Both tasks have the same
FIPS compliance checking functionality, but this version supports parallel processing via Tekton
matrix expansion over `fbc-fips-prepare-oci-ta` 0.2's `BUCKET_IDS` result.

## Why per-(version, bucket) work buckets?

Binaryless FBC fragments target a **list** of OCP versions (read from the
`com.redhat.fbc.openshift.version` label by `fbc-fips-prepare-oci-ta` 0.2). A FIPS scan is
version-dependent: `check-payload` applies a per-OCP-version exception list via `-V=<version>`, so
the same image digest can pass under one version and fail under another. The scan unit is
therefore `(image, version)`, never deduplicated across versions.

This task processes exactly one bucket per invocation, identified by its version and index. The
prepare task emits the list of buckets and the pipeline fans out over it:

- **Faster execution**: scanning fans out horizontally across many pods instead of looping inside one
- **Correct per-version scanning**: each branch scans its images with that version's own `-V`
- **Load balancing**: within a version, images are distributed across that version's buckets by size
- **Resource efficiency**: each parallel task uses fewer resources than scanning everything in one pod

**Choose the right task:**
- `fbc-fips-check-oci-ta` 0.2 - Standalone mode, single task, in-pod loop over every targeted
  version
- `fbc-fips-check-matrix-based-oci-ta` 0.2 - Matrix mode, parallel processing, recommended for large
  binaryless fragments with many related images and/or many targeted versions

This task is designed to work with `fbc-fips-prepare-oci-ta` 0.2 using matrix expansion on the
`BUCKET_ID` parameter.
The prepare task reads the fragment's target OCP versions, extracts unreleased relatedImages per
version, deduplicates them within each version, and distributes them across per-version buckets for
parallel processing.

## Usage

This task requires pairing with `fbc-fips-prepare-oci-ta` 0.2:

1. **fbc-fips-prepare-oci-ta**: Extracts unique related images per OCP version, creates bucket
   artifacts, and emits one `BUCKET_IDS` entry per bucket that holds work
2. **fbc-fips-check-matrix-based-oci-ta**: Processes one bucket (run with matrix expansion)

Example pipeline snippet:
```yaml
- name: fbc-fips-prepare
  taskRef:
    name: fbc-fips-prepare-oci-ta   # 0.2
  params:
    - name: NUM_BUCKETS
      value: "2"
    # ... other params

- name: fbc-fips-check
  taskRef:
    name: fbc-fips-check-matrix-based-oci-ta   # 0.2
  matrix:
    params:
      - name: BUCKET_ID
        value: $(tasks.fbc-fips-prepare.results.BUCKET_IDS[*])
  params:
    - name: BUCKETS_ARTIFACT
      value: $(tasks.fbc-fips-prepare.results.BUCKETS_ARTIFACT)
```

## Parameters
|name|description|default value|required|
|---|---|---|---|
|BUCKETS_ARTIFACT|OCI reference to buckets artifact from fbc-fips-prepare-oci-ta||true|
|BUCKET_ID|The work item to process, `"<ocp-version>-<bucket-index>"` (e.g. `"4.18-0"`). Also the stem of the bucket file to read. `"none-0"` is the sentinel bucket used when there is nothing to scan or an error needs reporting||true|
|MAX_PARALLEL|Maximum number of images to process in parallel within this bucket|2|false|

## Results
|name|description|
|---|---|
|IMAGES_PROCESSED|Images processed in the task|
|TEST_OUTPUT|Tekton task test output|

## Additional info

### Bucket selection and OCP version
A bucket ID names both the OCP version and the bucket index, and is also the stem of its bucket file, so
this task reads `bucket-${BUCKET_ID}.txt` directly with no lookup. The version is recovered as everything
before the last dash — unambiguous because `utils.sh` validates an OCP version as `4.x`/`5.x`, which
never contains a dash.

Unlike the 0.1 matrix family, `fbc-fips-prepare-oci-ta` 0.2 does not ship a shared
`target_ocp_version.txt` (since a single check-payload `-V` no longer applies to every branch).
Instead, this task's `prepare-bucket-images` step writes `target_ocp_version.txt` itself from the
the bucket ID's version, so `fips-operator-check-step-action` scans with the correct `-V`.

### Parallel Processing
The MAX_PARALLEL parameter controls how many related images are scanned concurrently within each
bucket. The default value is "2", which is lower than the standalone task since many buckets run in
parallel.

### Error Propagation
If the prepare task encounters an error (e.g. cannot render FBC fragment, or no valid OCP version
found on the label), the error is propagated through the bucket artifact's `test_output.txt` and
reported in the TEST_OUTPUT result of the single sentinel check branch (`BUCKET_ID=none-0`).

### Fan-out size
The prepare task builds `BUCKET_IDS` from the buckets that actually received images, so the number of
branches matches the real work: a fragment whose versions resolve 9, 7, 2 and 1 images with
`NUM_BUCKETS=4` produces 11 branches, none of them idle.

`BUCKET_IDS` grows with the branch count, and all of a task's results share a 4 KB termination message,
so the practical ceiling is a few hundred buckets — above Tekton's default
`default-max-matrix-combinations-count` of 256, but worth knowing if that cap is ever raised.
