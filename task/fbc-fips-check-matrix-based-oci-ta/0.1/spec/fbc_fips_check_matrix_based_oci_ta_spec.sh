#!/bin/env bash

set -o errexit
set -o pipefail
set -o nounset

eval "$(shellspec - -c) exit 1"

task_path=fbc-fips-check-matrix-based-oci-ta.yaml
if [[ -f "../${task_path}" ]]; then
    task_path="../${task_path}"
fi

cleanup=()
trap 'rm -rf "${cleanup[@]}"' EXIT

tekton_home=$(mktemp -d) && cleanup+=("${tekton_home}")
results_dir=$(mktemp -d) && cleanup+=("${results_dir}")

fake_bin=$(mktemp -d) && cleanup+=("${fake_bin}")
export PATH="${fake_bin}:${PATH}"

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

extract_script() {
  local step_name="$1"
  local script
  script="$(mktemp --tmpdir script_XXXXXXXXXX.sh)"
  yq -r ".spec.steps[] | select(.name == \"${step_name}\").script" "${task_path}" > "${script}"

  sed -i "s|/tekton/home/|${tekton_home}/|g" "${script}"
  sed -i 's|$(results.TEST_OUTPUT.path)|'"${results_dir}"'/TEST_OUTPUT|g' "${script}"
  sed -i 's|$(results.IMAGES_PROCESSED.path)|'"${results_dir}"'/IMAGES_PROCESSED|g' "${script}"

  chmod +x "${script}"
  echo "${script}"
}

push_report_script="$(extract_script push-partial-fips-report)"
cleanup+=("${push_report_script}")

output_results_script="$(extract_script output-results)"
cleanup+=("${output_results_script}")

setup_push_test() {
  rm -f "${tekton_home}/fips-report.json" "${tekton_home}/auth.json"
  export MOCK_SELECT_OCI_AUTH_FAIL=false
  export MOCK_ORAS_FAIL=false
  export HOME="${tekton_home}"
}

Describe "step push-partial-fips-report"
  export IMAGE_URL=registry.io/test-operator/fbc-fragment:tag
  export IMAGE_DIGEST=sha256:abc123
  export BUCKET_INDEX=0

  BeforeEach setup_push_test

  It "skips when IMAGE_URL is empty"
    export IMAGE_URL=""
    When call "${push_report_script}"
    The output should include "No image-url or image-digest provided"
    The status should be success
  End

  It "skips when IMAGE_DIGEST is empty"
    export IMAGE_DIGEST=""
    When call "${push_report_script}"
    The output should include "No image-url or image-digest provided"
    The status should be success
  End

  It "skips when no FIPS report exists (empty bucket)"
    When call "${push_report_script}"
    The output should include "No FIPS report for bucket 0"
    The output should include "Skipping"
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
    The output should include "scan result is unaffected"
    The status should be success
  End

  It "attaches FIPS report successfully and reports bucket index"
    echo '{}' > "${tekton_home}/fips-report.json"
    When call "${push_report_script}"
    The output should include "Attaching per-bucket FIPS report (bucket 0)"
    The output should include "successfully attached"
    The status should be success
  End

  It "includes image reference in attach output"
    echo '{}' > "${tekton_home}/fips-report.json"
    When call "${push_report_script}"
    The output should include "registry.io/test-operator/fbc-fragment:tag@sha256:abc123"
    The status should be success
  End
End

setup_output_test() {
  rm -f "${tekton_home}/test_output.txt" "${tekton_home}/images_processed.txt"
  rm -f "${results_dir}/TEST_OUTPUT" "${results_dir}/IMAGES_PROCESSED"
}

Describe "step output-results"
  export BUCKET_INDEX=0

  BeforeEach setup_output_test

  It "propagates FAILURE from prepare task test_output.txt and writes result file"
    echo '{"result":"FAILURE","note":"prepare step failed"}' > "${tekton_home}/test_output.txt"
    export STEP_ACTION_OUTPUT='{"result":"SUCCESS"}'
    When call "${output_results_script}"
    The output should include "Propagating FAILURE"
    The file "${results_dir}/TEST_OUTPUT" should be exist
    The status should be success
  End

  It "FAILURE result file from prepare task contains correct result field"
    echo '{"result":"FAILURE","note":"prepare step failed"}' > "${tekton_home}/test_output.txt"
    export STEP_ACTION_OUTPUT='{"result":"SUCCESS"}'
    "${output_results_script}" > /dev/null 2>&1
    When run jq -r '.result' "${results_dir}/TEST_OUTPUT"
    The output should equal "FAILURE"
    The status should be success
  End

  It "propagates ERROR from prepare task test_output.txt"
    echo '{"result":"ERROR","note":"prepare step errored"}' > "${tekton_home}/test_output.txt"
    export STEP_ACTION_OUTPUT='{"result":"SUCCESS"}'
    When call "${output_results_script}"
    The output should include "Propagating ERROR"
    The status should be success
  End

  It "does not propagate SUCCESS from test_output.txt (uses step action output instead)"
    echo '{"result":"SUCCESS"}' > "${tekton_home}/test_output.txt"
    export STEP_ACTION_OUTPUT='{"result":"FAILURE","note":"fips check failed"}'
    "${output_results_script}" > /dev/null 2>&1
    When run jq -r '.result' "${results_dir}/TEST_OUTPUT"
    The output should equal "FAILURE"
    The status should be success
  End

  It "writes step action output to TEST_OUTPUT result when valid"
    export STEP_ACTION_OUTPUT='{"result":"SUCCESS","note":"all images passed"}'
    When call "${output_results_script}"
    The output should include "SUCCESS"
    The file "${results_dir}/TEST_OUTPUT" should be exist
    The status should be success
  End

  It "skips writing TEST_OUTPUT when STEP_ACTION_OUTPUT is empty (no images in bucket)"
    export STEP_ACTION_OUTPUT=""
    When call "${output_results_script}"
    The output should include "No images to check"
    The file "${results_dir}/TEST_OUTPUT" should not be exist
    The status should be success
  End

  It "skips writing TEST_OUTPUT when STEP_ACTION_OUTPUT is an unresolved Tekton substitution"
    export STEP_ACTION_OUTPUT='$(steps.fips-operator-check-step-action.results.TEST_OUTPUT)'
    When call "${output_results_script}"
    The output should include "No images to check"
    The file "${results_dir}/TEST_OUTPUT" should not be exist
    The status should be success
  End

  It "copies IMAGES_PROCESSED result when images_processed.txt exists"
    echo '{"image":{"pullspec":"registry.io/fbc:tag","digests":["sha256:abc"]}}' \
      > "${tekton_home}/images_processed.txt"
    export STEP_ACTION_OUTPUT='{"result":"SUCCESS"}'
    "${output_results_script}" > /dev/null 2>&1
    When run cat "${results_dir}/IMAGES_PROCESSED"
    The output should include "pullspec"
    The status should be success
  End
End
