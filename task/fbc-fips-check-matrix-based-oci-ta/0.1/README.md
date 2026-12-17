# fbc-fips-check-matrix-based-oci-ta task

This is the matrix version of `fbc-fips-check-oci-ta`. Both tasks have the same FIPS compliance checking functionality, but this version supports parallel processing via Tekton matrix expansion.

## Why use the matrix version?

The standalone `fbc-fips-check-oci-ta` processes all images sequentially in a single task, which can be slow for FBC fragments with many related images. The matrix version addresses this by:

- **Faster execution**: Distributes images across multiple parallel tasks, significantly reducing total processing time
- **Better scalability**: Handles large FBC fragments with dozens or hundreds of related images more efficiently
- **Load balancing**: Uses size-based distribution to ensure balanced workloads across parallel tasks
- **Resource efficiency**: Each parallel task uses fewer resources, avoiding memory pressure from processing all images in one task

**Choose the right task:**
- `fbc-fips-check-oci-ta` - Standalone mode, single task, simpler setup, suitable for small FBC fragments
- `fbc-fips-check-matrix-based-oci-ta` - Matrix mode, parallel processing, recommended for large FBC fragments with many related images

This task is designed to work with `fbc-fips-prepare-oci-ta` using matrix expansion on the `BUCKET_INDEX` parameter.
The prepare task extracts relatedImages from unreleased operator bundles, deduplicates them, and distributes them across buckets for parallel processing.

### Per-version buckets

Each work item is `"<ocp-version>-<bucket-index>"` (e.g. `"4.18-0"`) and is also the stem of its bucket file. The branch reads `bucket-<id>.txt` and writes that version into `target_ocp_version.txt`, so `fips-operator-check-step-action` scans with the right `-V` — `check-payload` applies a different exception set per OCP version.

This matters for binaryless FBC fragments, which declare a list of target OCP versions via the `dev.konflux-ci.fbc.openshift.versions` label and therefore produce buckets for several versions in one run. A base-image fragment declares no label and yields a single version, which is the same mechanism with one version in the list.

A bare index (`"0"`, `"1"`, ...) is also accepted. An older `fbc-fips-prepare-oci-ta` emits those along with one shared `target_ocp_version.txt` for all buckets, so pinned pipelines keep working while both task references are bumped.

## Usage

This task requires pairing with `fbc-fips-prepare-oci-ta`:

1. **fbc-fips-prepare-oci-ta**: Extracts unique related images from FBC fragment and creates bucket artifacts
2. **fbc-fips-check-matrix-based-oci-ta**: Processes one bucket of images (run with matrix expansion)

Example pipeline snippet:
```yaml
- name: fbc-fips-prepare
  taskRef:
    name: fbc-fips-prepare-oci-ta
  params:
    - name: NUM_BUCKETS
      value: "3"
    # ... other params

- name: fbc-fips-check
  taskRef:
    name: fbc-fips-check-matrix-based-oci-ta
  matrix:
    params:
      - name: BUCKET_INDEX
        value: $(tasks.fbc-fips-prepare.results.BUCKET_INDICES[*])
  params:
    - name: BUCKETS_ARTIFACT
      value: $(tasks.fbc-fips-prepare.results.BUCKETS_ARTIFACT)
```

## Parameters
|name|description|default value|required|
|---|---|---|---|
|BUCKETS_ARTIFACT|OCI reference to buckets artifact from fbc-fips-prepare-oci-ta||true|
|BUCKET_INDEX|The work item to process, as emitted in fbc-fips-prepare-oci-ta's BUCKET_INDICES result: "\<ocp-version\>-\<bucket-index\>", e.g. "4.18-0". Also the stem of the bucket file to read. "none-0" is the sentinel used when there is nothing to scan. A bare index is accepted for compatibility with an older prepare task.||true|
|MAX_PARALLEL|Maximum number of images to process in parallel within this bucket|2|false|

## Results
|name|description|
|---|---|
|IMAGES_PROCESSED|Images processed in the task|
|TEST_OUTPUT|Tekton task test output|

## Additional info
### Parallel Processing
The MAX_PARALLEL parameter controls how many related images are scanned concurrently within each bucket.
The default value is "2", which is lower than the standalone task since multiple buckets run in parallel.

### Error Propagation
If the prepare task encounters an error (e.g., cannot render FBC fragment), the error is propagated through the bucket artifact and reported in the TEST_OUTPUT result of this task.

The prepare task always emits at least one bucket — the `none-0` sentinel when there is nothing to scan — so a reporting worker runs even on the empty and error paths. A matrix over an empty array would skip this task entirely and leave the pipeline without a TEST_OUTPUT.

Every exit from this task writes a TEST_OUTPUT: the step action's result on a normal scan, the prepare task's result when propagating an error, `SKIPPED` for a bucket with no images, and `ERROR` when the named bucket file is missing from the artifact.
