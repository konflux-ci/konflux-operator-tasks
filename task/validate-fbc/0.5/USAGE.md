# validate-fbc task

## Version selection

The task passes `IMAGE_URL` and `IMAGE_DIGEST` to `operator-foundry fbc validate`. That command inspects the fragment image.

1. If `dev.konflux-ci.fbc.openshift.versions` is set, that JSON array is the OpenShift version list. Example: `["v4.18","v4.19","v4.20"]`.
2. If that label is absent and `com.redhat.fbc.openshift.version` is set, that JSON array is the version list.
3. If neither label is set, the version is the tag of the parent image, for example `v4.18` from `ose-operator-registry:v4.18`.

An invalid label is an error. The command does not fall through to the other label or to the parent tag.

## Parent image

When the versions came from a label and every version is 4.15 or newer, the parent repository is not checked against the operator-registry allowlist.

When there is no version label, or when any listed version is older than 4.15, the parent repository must be one of:

- `registry.redhat.io/openshift4/ose-operator-registry`
- `registry.redhat.io/openshift4/ose-operator-registry-rhel9`
- `registry.redhat.io/openshift5/ose-operator-registry`
- `registry.redhat.io/openshift5/ose-operator-registry-rhel9`
- `brew.registry.redhat.io/rh-osbs/openshift-ose-operator-registry-rhel9`

## Result

The step writes `TEST_OUTPUT`. A successful command that does not write the file itself is reported as `SUCCESS`. A failed command is reported as `ERROR`, and the step exits 0 so Tekton keeps the result.
