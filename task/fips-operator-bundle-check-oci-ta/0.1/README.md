# fips-operator-bundle-check-oci-ta task

The fips-operator-bundle-check task uses the check-payload tool to verify if an operator bundle image is FIPS compliant. It only scans operator bundle images which either claim to be FIPS compliant by setting the `features.operators.openshift.io/fips-compliant` label to `"true"` on the bundle image or require one of `OpenShift Kubernetes Engine, OpenShift Platform Plus or OpenShift Container Platform` subscriptions to run the operator on an Openshift cluster. This task extracts relatedImages from the operator bundle image and scans them. Hence, it is necessary for relatedImages pullspecs to be pullable at build time. In order to resolve them, this task expects a `imageDigestMirrorSet` file located at `.tekton/images-mirror-set.yaml` of your operator bundle git repo. It should map unreleased `registry.redhat.io` pullspecs of relatedImages to their valid `quay.io` pullspecs.

## Parameters
|name|description|default value|required|
|---|---|---|---|
|MAX_PARALLEL|Maximum number of images to process in parallel|8|false|
|SOURCE_ARTIFACT|The Trusted Artifact URI pointing to the artifact with the application source code.||true|
|image-digest|Image digest to scan.||true|
|image-url|Image URL.||true|

## Results
|name|description|
|---|---|
|IMAGES_PROCESSED|Images processed in the task.|
|TEST_OUTPUT|Tekton task test output.|


## Outputs

`/tekton/home/fips-report.json` — A structured FIPS scan report written at the end of the scan. Contains a UTC timestamp, summary counters, and a per-image array with the result and findings for each scanned image. See the [fips-operator-check-step-action README](../../../stepactions/fips-operator-check-step-action/0.1/README.md) for the full JSON schema. The report is also attached to the operator bundle image as an OCI referrer.

## Additional info
### Parallel Processing
The MAX_PARALLEL parameter controls how many related images are scanned concurrently. The default value is "8", but this can be adjusted based on your resource availability and performance requirements. Increasing this value can speed up the scan for bundles with many related images, but may require more memory and CPU resources.
