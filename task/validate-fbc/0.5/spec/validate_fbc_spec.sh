#!/bin/env bash

set -o errexit
set -o pipefail
set -o nounset

eval "$(shellspec - -c) exit 1"

task_path=validate-fbc.yaml
if [[ -f "../${task_path}" ]]; then
    task_path="../${task_path}"
fi

cleanup=()
trap 'rm -rf "${cleanup[@]}"' EXIT

results_dir=$(mktemp -d) && cleanup+=("${results_dir}")
output_dir=$(mktemp -d) && cleanup+=("${output_dir}")
fake_bin=$(mktemp -d) && cleanup+=("${fake_bin}")

cat > "${fake_bin}/operator-foundry" << 'EOF'
#!/bin/bash
set -euo pipefail
if [[ "${1:-} ${2:-}" == "fbc validate" ]]; then
  if [[ -n "${MOCK_FBC_FLAGS_FILE:-}" ]]; then
    printf '%s\n' "$@" > "${MOCK_FBC_FLAGS_FILE}"
  fi
  shift 2
  image_url=""
  image_digest=""
  fbc_output_dir=""
  result_file=""
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --image-url)
        image_url="${2:-}"
        shift
        shift || true
        ;;
      --image-digest)
        image_digest="${2:-}"
        shift
        shift || true
        ;;
      --output-dir)
        fbc_output_dir="${2:-}"
        shift
        shift || true
        ;;
      --result-file)
        result_file="${2:-}"
        shift
        shift || true
        ;;
      *)
        echo "unexpected fbc validate flag: ${1:-}" >&2
        exit 99
        ;;
    esac
  done
  if [[ -n "${MOCK_FBC_PARSED_FILE:-}" ]]; then
    printf '%s\n' \
      "image-url=${image_url}" \
      "image-digest=${image_digest}" \
      "output-dir=${fbc_output_dir}" \
      "result-file=${result_file}" > "${MOCK_FBC_PARSED_FILE}"
  fi
  if [[ -n "${result_file}" ]]; then
    if [[ "${MOCK_VALIDATE_WRITES_EMPTY:-}" == "1" ]]; then
      : > "${result_file}"
    elif [[ "${MOCK_VALIDATE_WRITES_RESULT:-}" == "1" && -n "${MOCK_VALIDATE_RESULT:-}" ]]; then
      printf '%s' "${MOCK_VALIDATE_RESULT}" > "${result_file}"
    fi
  fi
  exit "${MOCK_VALIDATE_EXIT}"
fi
if [[ "${1:-}" == "make-result-json" ]]; then
  if [[ -n "${MOCK_MAKE_RESULT_FLAGS_FILE:-}" ]]; then
    printf '%s\n' "$@" > "${MOCK_MAKE_RESULT_FLAGS_FILE}"
  fi
  shift
  result="SUCCESS"
  successes=0
  failures=0
  note=""
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --result)
        result="${2:-}"
        shift
        shift || true
        ;;
      --successes)
        successes="${2:-}"
        shift
        shift || true
        ;;
      --failures)
        failures="${2:-}"
        shift
        shift || true
        ;;
      --note)
        note="${2:-}"
        shift
        shift || true
        ;;
      *)
        echo "unexpected make-result-json flag: ${1:-}" >&2
        exit 99
        ;;
    esac
  done
  if [[ -n "${MOCK_MAKE_RESULT_FAIL_ON:-}" && "${MOCK_MAKE_RESULT_FAIL_ON}" == "${result}" ]]; then
    count=0
    if [[ -n "${MOCK_MAKE_RESULT_FAIL_COUNT_FILE:-}" && -f "${MOCK_MAKE_RESULT_FAIL_COUNT_FILE}" ]]; then
      count="$(cat "${MOCK_MAKE_RESULT_FAIL_COUNT_FILE}")"
    fi
    count=$((count + 1))
    if [[ -n "${MOCK_MAKE_RESULT_FAIL_COUNT_FILE:-}" ]]; then
      echo "${count}" > "${MOCK_MAKE_RESULT_FAIL_COUNT_FILE}"
    fi
    max="${MOCK_MAKE_RESULT_FAIL_MAX:-}"
    if [[ -z "${max}" || "${count}" -le "${max}" ]]; then
      echo "make-result-json mocked failure for ${result}" >&2
      exit 1
    fi
  fi
  jq -n -c \
    --arg result "${result}" \
    --argjson successes "${successes}" \
    --argjson failures "${failures}" \
    --arg note "${note}" \
    '{result:$result,successes:$successes,failures:$failures,note:$note}'
  exit 0
fi
echo "unexpected operator-foundry command: ${1:-} ${2:-}" >&2
exit 99
EOF
chmod +x "${fake_bin}/operator-foundry"

cat > "${fake_bin}/mkdir" << 'EOF'
#!/bin/bash
if [[ "${MOCK_MKDIR_FAIL:-}" == "1" ]]; then
  echo "mkdir mocked failure" >&2
  exit 1
fi
exec /usr/bin/mkdir "$@"
EOF
chmod +x "${fake_bin}/mkdir"

export PATH="${fake_bin}:${PATH}"

extract_script() {
  local script
  script="$(mktemp --tmpdir script_XXXXXXXXXX.sh)"
  yq -r '.spec.steps[] | select(.name == "validate-fbc") | .script' "${task_path}" > "${script}"
  sed -i "s|\$(results.TEST_OUTPUT.path)|${results_dir}/TEST_OUTPUT|g" "${script}"
  sed -i "s|/shared/output|${output_dir}|g" "${script}"
  chmod +x "${script}"
  echo "${script}"
}

validate_script="$(extract_script)"
cleanup+=("${validate_script}")

setup_test() {
  rm -f "${results_dir}/TEST_OUTPUT" "${results_dir}/fbc-flags" "${results_dir}/fbc-parsed" "${results_dir}/make-result-flags" "${results_dir}/make-result-fail-count"
  export IMAGE_URL="quay.io/example/fbc"
  export IMAGE_DIGEST="sha256:abc"
  export MOCK_VALIDATE_EXIT=0
  export MOCK_VALIDATE_RESULT=""
  export MOCK_VALIDATE_WRITES_RESULT=0
  export MOCK_VALIDATE_WRITES_EMPTY=0
  export MOCK_MKDIR_FAIL=0
  export MOCK_MAKE_RESULT_FAIL_ON=""
  export MOCK_MAKE_RESULT_FAIL_MAX=""
  export MOCK_MAKE_RESULT_FAIL_COUNT_FILE="${results_dir}/make-result-fail-count"
  export MOCK_FBC_FLAGS_FILE="${results_dir}/fbc-flags"
  export MOCK_FBC_PARSED_FILE="${results_dir}/fbc-parsed"
  export MOCK_MAKE_RESULT_FLAGS_FILE="${results_dir}/make-result-flags"
}

Describe "validate-fbc 0.5"
  BeforeEach setup_test

  It "calls operator-foundry fbc validate with the fragment image"
    When call yq -r '.spec.steps[] | select(.name == "validate-fbc") | .script' "${task_path}"
    The output should include "operator-foundry fbc validate"
    The output should include '--image-url "${IMAGE_URL}"'
    The output should include '--image-digest "${IMAGE_DIGEST}"'
    The status should be success
  End

  It "writes SUCCESS when validate exits 0 without a result file"
    When call "${validate_script}"
    The contents of file "${results_dir}/TEST_OUTPUT" should include '"result":"SUCCESS"'
    The contents of file "${results_dir}/TEST_OUTPUT" should include '"successes":1'
    The contents of file "${results_dir}/TEST_OUTPUT" should include 'Task validate-fbc completed.'
    The line 1 of contents of file "${results_dir}/fbc-flags" should equal "fbc"
    The line 2 of contents of file "${results_dir}/fbc-flags" should equal "validate"
    The line 3 of contents of file "${results_dir}/fbc-flags" should equal "--image-url"
    The line 4 of contents of file "${results_dir}/fbc-flags" should equal "quay.io/example/fbc"
    The line 5 of contents of file "${results_dir}/fbc-flags" should equal "--image-digest"
    The line 6 of contents of file "${results_dir}/fbc-flags" should equal "sha256:abc"
    The line 7 of contents of file "${results_dir}/fbc-flags" should equal "--output-dir"
    The line 8 of contents of file "${results_dir}/fbc-flags" should equal "${output_dir}"
    The line 9 of contents of file "${results_dir}/fbc-flags" should equal "--result-file"
    The line 10 of contents of file "${results_dir}/fbc-flags" should equal "${results_dir}/TEST_OUTPUT"
    The line 1 of contents of file "${results_dir}/fbc-parsed" should equal "image-url=quay.io/example/fbc"
    The line 2 of contents of file "${results_dir}/fbc-parsed" should equal "image-digest=sha256:abc"
    The line 3 of contents of file "${results_dir}/fbc-parsed" should equal "output-dir=${output_dir}"
    The line 4 of contents of file "${results_dir}/fbc-parsed" should equal "result-file=${results_dir}/TEST_OUTPUT"
    The line 1 of contents of file "${results_dir}/make-result-flags" should equal "make-result-json"
    The line 2 of contents of file "${results_dir}/make-result-flags" should equal "--result"
    The line 3 of contents of file "${results_dir}/make-result-flags" should equal "SUCCESS"
    The line 4 of contents of file "${results_dir}/make-result-flags" should equal "--successes"
    The line 5 of contents of file "${results_dir}/make-result-flags" should equal "1"
    The line 6 of contents of file "${results_dir}/make-result-flags" should equal "--note"
    The line 7 of contents of file "${results_dir}/make-result-flags" should equal "Task validate-fbc completed."
    The status should be success
  End

  It "records empty IMAGE_URL and IMAGE_DIGEST as their own tokens"
    export IMAGE_URL=""
    export IMAGE_DIGEST=""
    When call "${validate_script}"
    The line 3 of contents of file "${results_dir}/fbc-flags" should equal "--image-url"
    The line 4 of contents of file "${results_dir}/fbc-flags" should equal ""
    The line 5 of contents of file "${results_dir}/fbc-flags" should equal "--image-digest"
    The line 6 of contents of file "${results_dir}/fbc-flags" should equal ""
    The contents of file "${results_dir}/TEST_OUTPUT" should include '"result":"SUCCESS"'
    The status should be success
  End

  It "writes SUCCESS when validate exits 0 with an empty result file"
    export MOCK_VALIDATE_WRITES_EMPTY=1
    When call "${validate_script}"
    The contents of file "${results_dir}/TEST_OUTPUT" should include '"result":"SUCCESS"'
    The contents of file "${results_dir}/TEST_OUTPUT" should include '"successes":1'
    The contents of file "${results_dir}/TEST_OUTPUT" should include 'Task validate-fbc completed.'
    The status should be success
  End

  It "writes ERROR when make-result-json fails on the success fallback"
    export MOCK_MAKE_RESULT_FAIL_ON=SUCCESS
    When call "${validate_script}"
    The contents of file "${results_dir}/TEST_OUTPUT" should include '"result":"ERROR"'
    The contents of file "${results_dir}/TEST_OUTPUT" should include '"failures":1'
    The stderr should include "make-result-json mocked failure for SUCCESS"
    The stderr should include "Step validate-fbc failed unexpectedly"
    The status should be failure
  End

  It "writes trap ERROR when validate and error-path make-result-json both fail"
    export MOCK_VALIDATE_EXIT=1
    export MOCK_MAKE_RESULT_FAIL_ON=ERROR
    export MOCK_MAKE_RESULT_FAIL_MAX=1
    When call "${validate_script}"
    The contents of file "${results_dir}/TEST_OUTPUT" should include '"result":"ERROR"'
    The contents of file "${results_dir}/TEST_OUTPUT" should include '"failures":1'
    The contents of file "${results_dir}/TEST_OUTPUT" should include "Unexpected error"
    The contents of file "${results_dir}/TEST_OUTPUT" should not include "For details, check the task log."
    The stderr should include "make-result-json mocked failure for ERROR"
    The stderr should include "Step validate-fbc failed unexpectedly"
    The status should be failure
  End

  It "keeps the result file written by fbc validate"
    export MOCK_VALIDATE_WRITES_RESULT=1
    export MOCK_VALIDATE_RESULT='{"result":"FROMCLI"}'
    When call "${validate_script}"
    The contents of file "${results_dir}/TEST_OUTPUT" should include '"result":"FROMCLI"'
    The status should be success
  End

  It "overwrites a CLI result file when validate exits non-zero"
    export MOCK_VALIDATE_EXIT=1
    export MOCK_VALIDATE_WRITES_RESULT=1
    export MOCK_VALIDATE_RESULT='{"result":"FROMCLI"}'
    When call "${validate_script}"
    The contents of file "${results_dir}/TEST_OUTPUT" should include '"result":"ERROR"'
    The contents of file "${results_dir}/TEST_OUTPUT" should include '"failures":1'
    The contents of file "${results_dir}/TEST_OUTPUT" should include 'Task validate-fbc failed. For details, check the task log.'
    The contents of file "${results_dir}/TEST_OUTPUT" should not include '"result":"FROMCLI"'
    The status should be success
  End

  It "emits valid JSON when make-result-json note contains quotes"
    When call operator-foundry make-result-json --result ERROR --failures 1 --note 'failed: "oops"'
    The output should include '"result":"ERROR"'
    The output should include '"failures":1'
    The output should include 'failed: \"oops\"'
    The status should be success
  End

  It "writes ERROR and exits 0 when validate fails"
    export MOCK_VALIDATE_EXIT=1
    When call "${validate_script}"
    The contents of file "${results_dir}/TEST_OUTPUT" should include '"result":"ERROR"'
    The contents of file "${results_dir}/TEST_OUTPUT" should include '"failures":1'
    The contents of file "${results_dir}/TEST_OUTPUT" should include 'Task validate-fbc failed. For details, check the task log.'
    The line 1 of contents of file "${results_dir}/make-result-flags" should equal "make-result-json"
    The line 2 of contents of file "${results_dir}/make-result-flags" should equal "--result"
    The line 3 of contents of file "${results_dir}/make-result-flags" should equal "ERROR"
    The line 4 of contents of file "${results_dir}/make-result-flags" should equal "--failures"
    The line 5 of contents of file "${results_dir}/make-result-flags" should equal "1"
    The line 6 of contents of file "${results_dir}/make-result-flags" should equal "--note"
    The line 7 of contents of file "${results_dir}/make-result-flags" should equal "Task validate-fbc failed. For details, check the task log."
    The status should be success
  End

  It "rejects an unexpected fbc validate flag"
    When call operator-foundry fbc validate --bogus value
    The stderr should include "unexpected fbc validate flag: --bogus"
    The status should equal 99
  End

  It "rejects an unexpected make-result-json flag"
    When call operator-foundry make-result-json --result ERROR --unknown x
    The stderr should include "unexpected make-result-json flag: --unknown"
    The status should equal 99
  End

  It "writes ERROR and exits non-zero when mkdir fails before validate"
    export MOCK_MKDIR_FAIL=1
    When call "${validate_script}"
    The contents of file "${results_dir}/TEST_OUTPUT" should include '"result":"ERROR"'
    The contents of file "${results_dir}/TEST_OUTPUT" should include '"failures":1'
    The stderr should include "Step validate-fbc failed unexpectedly"
    The status should be failure
  End
End
