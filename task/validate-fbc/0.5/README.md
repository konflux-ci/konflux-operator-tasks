# validate-fbc task

Validates a file-based catalog (FBC) fragment with operator-foundry. OpenShift versions come from the fragment label dev.konflux-ci.fbc.openshift.versions, or from com.redhat.fbc.openshift.version when that is the label on the image. A fragment with neither label uses the parent image tag. opm comes from the task image. The parent-image allowlist is skipped only when the versions came from a label and every version is 4.15 or newer.

## Parameters
|name|description|default value|required|
|---|---|---|---|
|IMAGE_URL|Fully qualified image name of the FBC fragment.||true|
|IMAGE_DIGEST|Image digest of the FBC fragment.||true|

## Results
|name|description|
|---|---|
|TEST_OUTPUT|Tekton task test output.|

## Additional info
