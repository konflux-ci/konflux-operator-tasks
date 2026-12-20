#!/bin/env bash

set -o errexit
set -o pipefail
set -o nounset

eval "$(shellspec - -c) exit 1"

task_path=fbc-fips-check.yaml
if [[ -f "../${task_path}" ]]; then
    task_path="../${task_path}"
fi

cleanup=()
trap 'rm -rf "${cleanup[@]}"' EXIT

tekton_home=$(mktemp -d) && cleanup+=("${tekton_home}")
results_dir=$(mktemp -d) && cleanup+=("${results_dir}")
workspace_dir=$(mktemp -d) && cleanup+=("${workspace_dir}")

export FBC_TEST_BUNDLE_JSON="${tekton_home}/bundle_mock.json"

mock_utils=$(mktemp --tmpdir mock_utils_XXXXXXXXXX.sh) && cleanup+=("${mock_utils}")
cat > "${mock_utils}" << 'MOCK_UTILS_EOF'
get_image_manifests() { echo '{"amd64": "sha256:abc123"}'; }
get_ocp_version_from_fbc_fragment() { echo "v4.16"; }
get_target_fbc_catalog_image() { echo "registry.redhat.io/redhat/redhat-operator-index:v4.16"; }
get_image_registry_and_repository() { echo "registry.redhat.io/redhat/redhat-operator-index"; }
render_opm() {
    local tmpfile; tmpfile=$(mktemp)
    echo '{"name":"test-operator","schema":"olm.package"}' > "$tmpfile"
    echo "$tmpfile"
}
extract_unique_package_names_from_catalog() { echo "test-operator"; }
get_unreleased_bundle() { echo "registry.redhat.io/test-operator/bundle:v1.0.0"; }
extract_related_images_from_bundle() { echo "registry.redhat.io/test-operator/operand:v1.0.0"; }
make_result_json() { echo '{"result":"test"}'; }
process_image_digest_mirror_set() { echo '{}'; }
MOCK_UTILS_EOF

fake_bin=$(mktemp -d) && cleanup+=("${fake_bin}")
cat > "${fake_bin}/opm" << 'OPM_MOCK'
#!/bin/bash
cat "${FBC_TEST_BUNDLE_JSON}"
OPM_MOCK
chmod +x "${fake_bin}/opm"
export PATH="${fake_bin}:${PATH}"

extract_script() {
  local step_name="$1"
  local mock="${2:-${mock_utils}}"
  local script
  script="$(mktemp --tmpdir script_XXXXXXXXXX.sh)"
  yq -r ".spec.steps[] | select(.name == \"${step_name}\").script" "${task_path}" > "${script}"

  sed -i "s|\. /utils\.sh|source ${mock}|g" "${script}"
  sed -i 's|$(results.TEST_OUTPUT.path)|'"${results_dir}"'/TEST_OUTPUT|g' "${script}"
  sed -i 's|$(context.task.name)|fbc-fips-check|g' "${script}"
  sed -i "s|/tekton/home/|${tekton_home}/|g" "${script}"

  chmod +x "${script}"
  echo "${script}"
}

fips_check_script="$(extract_script get-unique-related-images)"
cleanup+=("${fips_check_script}")

mock_utils_multiarch=$(mktemp --tmpdir mock_utils_multiarch_XXXXXXXXXX.sh) && cleanup+=("${mock_utils_multiarch}")
cat > "${mock_utils_multiarch}" << MOCK_UTILS_EOF
# shellcheck source=/dev/null
source "${mock_utils}"
get_image_manifests() { echo '{"amd64": "sha256:abc123", "arm64": "sha256:def456"}'; }
MOCK_UTILS_EOF

fips_check_script_multiarch="$(extract_script get-unique-related-images "${mock_utils_multiarch}")"
cleanup+=("${fips_check_script_multiarch}")

bundle_json_a=$(mktemp --tmpdir bundle_a_XXXXXXXXXX.json) && cleanup+=("${bundle_json_a}")
bundle_json_b=$(mktemp --tmpdir bundle_b_XXXXXXXXXX.json) && cleanup+=("${bundle_json_b}")
jq -n \
  --arg sub '["OpenShift Kubernetes Engine"]' \
  --arg name 'bundle-a.v1.0.0' \
  --arg date '2025-06-15T00:00:00Z' \
  '{schema: "olm.bundle", name: $name, properties: [{type: "olm.csv.metadata", value: {annotations: {"operators.openshift.io/valid-subscription": $sub, "createdAt": $date}}}]}' \
  > "${bundle_json_a}"
jq -n \
  --arg sub '["OpenShift Kubernetes Engine"]' \
  --arg name 'bundle-b.v2.0.0' \
  --arg date '2025-06-15T00:00:00Z' \
  '{schema: "olm.bundle", name: $name, properties: [{type: "olm.csv.metadata", value: {annotations: {"operators.openshift.io/valid-subscription": $sub, "createdAt": $date}}}]}' \
  > "${bundle_json_b}"

mock_utils_multibundle=$(mktemp --tmpdir mock_utils_multibundle_XXXXXXXXXX.sh) && cleanup+=("${mock_utils_multibundle}")
cat > "${mock_utils_multibundle}" << MOCK_UTILS_EOF
# shellcheck source=/dev/null
source "${mock_utils}"
get_unreleased_bundle() {
  printf 'registry.redhat.io/test-operator-a/bundle:v1.0.0\nregistry.redhat.io/test-operator-b/bundle:v2.0.0\n'
}
opm() {
  case "\$2" in
    "registry.redhat.io/test-operator-a/bundle:v1.0.0") cat "${bundle_json_a}" ;;
    "registry.redhat.io/test-operator-b/bundle:v2.0.0") cat "${bundle_json_b}" ;;
  esac
}
extract_related_images_from_bundle() {
  case "\$1" in
    "registry.redhat.io/test-operator-a/bundle:v1.0.0") echo "registry.redhat.io/test/image-a:v1" ;;
    "registry.redhat.io/test-operator-b/bundle:v2.0.0") echo "registry.redhat.io/test/image-b:v2" ;;
  esac
}
MOCK_UTILS_EOF

fips_check_script_multibundle="$(extract_script get-unique-related-images "${mock_utils_multibundle}")"
cleanup+=("${fips_check_script_multibundle}")

push_report_script="$(extract_script push-fips-report)"
cleanup+=("${push_report_script}")

cat > "${fake_bin}/select-oci-auth" << 'EOF'
#!/bin/bash
if [ "${MOCK_SELECT_OCI_AUTH_FAIL:-}" = "true" ]; then
  exit 1
fi
exit 0
EOF
chmod +x "${fake_bin}/select-oci-auth"

cat > "${fake_bin}/retry" << 'EOF'
#!/bin/bash
"$@"
EOF
chmod +x "${fake_bin}/retry"

cat > "${fake_bin}/oras" << 'EOF'
#!/bin/bash
if [ "${MOCK_ORAS_FAIL:-}" = "true" ]; then
  exit 1
fi
exit 0
EOF
chmod +x "${fake_bin}/oras"

setup_push_test() {
  rm -f "${tekton_home}/fips-report.json" "${tekton_home}/auth.json"
  export MOCK_SELECT_OCI_AUTH_FAIL=false
  export MOCK_ORAS_FAIL=false
}

Describe "step push-fips-report"
  export IMAGE_URL=registry.io/test-operator/fbc-fragment:tag
  export IMAGE_DIGEST=sha256:abc123
  export HOME="${tekton_home}"

  BeforeEach setup_push_test

  It "skips when no FIPS report exists"
    When call "${push_report_script}"
    The output should include "No FIPS report found, task was skipped."
    The status should be success
  End

  It "skips with warning when registry credentials cannot be obtained"
    echo '{}' > "${tekton_home}/fips-report.json"
    export MOCK_SELECT_OCI_AUTH_FAIL=true
    When call "${push_report_script}"
    The output should include "Warning: Failed to obtain registry credentials"
    The output should include "Skipping FIPS report upload"
    The status should be success
  End

  It "skips with warning when oras attach fails"
    echo '{}' > "${tekton_home}/fips-report.json"
    export MOCK_ORAS_FAIL=true
    When call "${push_report_script}"
    The output should include "Warning: Failed to attach FIPS report"
    The output should include "The scan result is unaffected"
    The status should be success
  End

  It "attaches FIPS report successfully"
    echo '{}' > "${tekton_home}/fips-report.json"
    When call "${push_report_script}"
    The output should include "Attaching FIPS report to registry.io/test-operator/fbc-fragment:tag@sha256:abc123"
    The output should include "FIPS report successfully attached"
    The status should be success
  End
End

# Build a minimal OPM bundle JSON fixture for testing FIPS exemption logic.
# The subscription value is a JSON-encoded array string (double-encoded in output)
# matching the real annotation format that the task's jq queries expect.
write_bundle_json() {
    local subscription="$1"
    local fips_compliant="${2:-}"
    local created_at="${3:-}"
    local bundle_name="${4:-test-operator.v1.0.0}"

    local args=(jq -n --arg sub "${subscription}" --arg name "${bundle_name}")
    local template='{schema: "olm.bundle", name: $name, properties: [{type: "olm.csv.metadata", value: {annotations: {"operators.openshift.io/valid-subscription": $sub'

    if [ -n "${fips_compliant}" ]; then
        args+=(--arg fips "${fips_compliant}")
        template+=', "features.operators.openshift.io/fips-compliant": $fips'
    fi
    if [ -n "${created_at}" ]; then
        args+=(--arg date "${created_at}")
        template+=', "createdAt": $date'
    fi

    template+='}}}]}'
    "${args[@]}" "${template}" > "${FBC_TEST_BUNDLE_JSON}"
}

setup_test() {
    rm -f "${tekton_home}"/*.txt "${tekton_home}/bundle_image_map.json" "${results_dir}"/*
}

Describe "step get-unique-related-images"
    catalog_render_memory_target() {
        yq -r '.spec.steps[] | select(.name == "get-unique-related-images") | .env[] | select(.name == "GOMEMLIMIT") | .value' "${task_path}"
    }

    It "sets a 4 GiB Go memory target for catalog rendering"
        When call catalog_render_memory_target
        The output should equal "4GiB"
        The status should be success
    End
End

Describe "FIPS exemption logic for FBC bundles"
    export IMAGE_URL=registry.io/test-operator/fbc-fragment:tag
    export IMAGE_DIGEST=sha256:abc123
    export SOURCE_CODE_DIR="${workspace_dir}"
    export IMAGE_MIRROR_SET_PATH=".tekton/images-mirror-set.yaml"

    BeforeEach setup_test

    It "exempts legacy bundle with qualifying subscription from FIPS check"
        write_bundle_json '["OpenShift Kubernetes Engine"]' '' '2024-06-15T00:00:00Z'
        When call "${fips_check_script}"
        The output should include "exempt from FIPS check"
        The output should include "Skipping FIPS static check"
        The output should include "No related images found"
        The status should be success
    End

    It "scans post-cutoff bundle with qualifying subscription"
        write_bundle_json '["OpenShift Kubernetes Engine"]' '' '2025-06-15T00:00:00Z'
        When call "${fips_check_script}"
        The output should include "Bundle created on or after FIPS requirement date"
        The output should include "Running the FIPS static check"
        The output should include "Unique related images"
        The status should be success
    End

    It "scans legacy bundle that explicitly claims FIPS compliance"
        write_bundle_json '["OpenShift Kubernetes Engine"]' 'true' '2024-06-15T00:00:00Z'
        When call "${fips_check_script}"
        The output should include "Legacy bundle claims fips-compliant=true"
        The output should include "Running FIPS static check to verify compliance"
        The output should include "Unique related images"
        The status should be success
    End

    It "skips bundles without qualifying Red Hat subscriptions"
        write_bundle_json '["Red Hat Developer Subscription"]' '' '2025-06-15T00:00:00Z'
        When call "${fips_check_script}"
        The output should include "not present in operators.openshift.io/valid-subscription"
        The output should include "Skipping the FIPS static check"
        The output should include "No related images found"
        The status should be success
    End
End

Describe "bundle image map generation"
    export IMAGE_URL=registry.io/test-operator/fbc-fragment:tag
    export IMAGE_DIGEST=sha256:abc123
    export SOURCE_CODE_DIR="${workspace_dir}"
    export IMAGE_MIRROR_SET_PATH=".tekton/images-mirror-set.yaml"

    BeforeEach setup_test

    It "writes bundle_image_map.json with bundle name as key and related images as value"
        write_bundle_json '["OpenShift Kubernetes Engine"]' '' '2025-06-15T00:00:00Z'
        When call "${fips_check_script}"
        The output should include "Bundle name: test-operator.v1.0.0"
        The output should include "Bundle image map written to"
        The file "${tekton_home}/bundle_image_map.json" should be exist
        The status should be success
    End

    It "bundle_image_map.json contains the related image under the bundle key"
        write_bundle_json '["OpenShift Kubernetes Engine"]' '' '2025-06-15T00:00:00Z'
        "${fips_check_script}" > /dev/null 2>&1
        When run jq -r '."test-operator.v1.0.0"[0]' "${tekton_home}/bundle_image_map.json"
        The output should equal "registry.redhat.io/test-operator/operand:v1.0.0"
        The status should be success
    End
End

Describe "bundle image map deduplication for multi-arch FBC"
    export IMAGE_URL=registry.io/test-operator/fbc-fragment:tag
    export IMAGE_DIGEST=sha256:abc123
    export SOURCE_CODE_DIR="${workspace_dir}"
    export IMAGE_MIRROR_SET_PATH=".tekton/images-mirror-set.yaml"

    BeforeEach setup_test

    It "does not duplicate images in bundle_image_map when FBC fragment has multiple architectures"
        write_bundle_json '["OpenShift Kubernetes Engine"]' '' '2025-06-15T00:00:00Z'
        When call "${fips_check_script_multiarch}"
        The output should include "Bundle name: test-operator.v1.0.0"
        The output should include "Bundle image map written to"
        The file "${tekton_home}/bundle_image_map.json" should be exist
        The output should include "Unique related images: registry.redhat.io/test-operator/operand:v1.0.0"
        The status should be success
    End

    It "records exactly one image per bundle in bundle_image_map.json (no arch duplicates)"
        write_bundle_json '["OpenShift Kubernetes Engine"]' '' '2025-06-15T00:00:00Z'
        "${fips_check_script_multiarch}" > /dev/null 2>&1
        When run jq -r '."test-operator.v1.0.0" | length' "${tekton_home}/bundle_image_map.json"
        The output should equal "1"
        The status should be success
    End
End

Describe "bundle image map for multiple unreleased bundles"
    export IMAGE_URL=registry.io/test-operator/fbc-fragment:tag
    export IMAGE_DIGEST=sha256:abc123
    export SOURCE_CODE_DIR="${workspace_dir}"
    export IMAGE_MIRROR_SET_PATH=".tekton/images-mirror-set.yaml"

    BeforeEach setup_test

    It "writes one entry per bundle when multiple bundles are unreleased"
        When call "${fips_check_script_multibundle}"
        The output should include "Bundle name: bundle-a.v1.0.0"
        The output should include "Bundle name: bundle-b.v2.0.0"
        The output should include "Bundle image map written to"
        The file "${tekton_home}/bundle_image_map.json" should be exist
        The status should be success
    End

    It "bundle_image_map.json has an entry for each bundle"
        "${fips_check_script_multibundle}" > /dev/null 2>&1
        When run jq -r 'keys | length' "${tekton_home}/bundle_image_map.json"
        The output should equal "2"
        The status should be success
    End

    It "each bundle entry contains only its own related image"
        "${fips_check_script_multibundle}" > /dev/null 2>&1
        When run jq -r '."bundle-a.v1.0.0"[0]' "${tekton_home}/bundle_image_map.json"
        The output should equal "registry.redhat.io/test/image-a:v1"
        The status should be success
    End
End

