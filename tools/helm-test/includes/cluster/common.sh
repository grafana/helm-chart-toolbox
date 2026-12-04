#!/usr/bin/env bash

requireCommand() {
  local cmd=$1
  if ! command -v "${cmd}" > /dev/null 2>&1; then
    echo "Required command '${cmd}' is not installed or not in PATH. Please install it and try again." >&2
    exit 1
  fi
}

getClusterName() {
  local testPlan=$1
  testDir=$(dirname "$(readlink -f "${testPlan}")")
  clusterName=$(yq eval '.cluster.name // .name + "-test-cluster"' "${testPlan}")
  appendRandomNumber=$(yq eval '.cluster.appendRandomNumber // false' "${testPlan}")
  if [ "${appendRandomNumber}" = "true" ]; then
    randomNumberFile="${testDir}/.random"
    if [ -f "${randomNumberFile}" ]; then
      randomNumber=$(cat "${randomNumberFile}")
    else
      randomNumber=$(shuf -i 100000-999999 -n 1)
      echo "${randomNumber}" > "${randomNumberFile}"
    fi
    clusterName="${clusterName}-${randomNumber}"
  fi
  echo "${clusterName}"
}

getRandomNumber() {
  local testPlan=$1
  testDir=$(dirname "$(readlink -f "${testPlan}")")
  appendRandomNumber=$(yq eval '.cluster.appendRandomNumber // false' "${testPlan}")
  randomNumber=""
  if [ "${appendRandomNumber}" = "true" ]; then
    randomNumberFile="${testDir}/.random"
    if [ -f "${randomNumberFile}" ]; then
      randomNumber=$(cat "${randomNumberFile}")
    else
      randomNumber=$(shuf -i 100000-999999 -n 1)
      echo "${randomNumber}" > "${randomNumberFile}"
    fi
  fi
  echo "${randomNumber}"
}

redactSecrets() {
  local keys='(password|passwd|pwd|token|secret|api[_-]?key|apikey|access[_-]?key|secret[_-]?key|client[_-]?secret|credential|bearer)'
  sed -E \
    -e "s/(${keys}[\"']?[[:space:]]*[:=][[:space:]]*)([\"'])[^\"']*\3/\1\3[REDACTED]\3/gI" \
    -e "s/(${keys}[\"']?[[:space:]]*[:=][[:space:]]*)[^[:space:],;\"']+/\1[REDACTED]/gI"
}

# loadClusterImage loads a container image from the local Docker daemon into the
# cluster, so a test can use an image that isn't in a registry, such as one that
# was just built. Supported for kind, k3d, and minikube clusters.
loadClusterImage() {
  local testPlan=$1
  local image=$2
  local clusterType clusterName
  clusterType=$(yq eval '.cluster.type // ""' "${testPlan}")
  clusterName=$(getClusterName "${testPlan}")

  case "${clusterType}" in
    kind|k3d|minikube) ;;
    "")
      echo "An image dependency (${image}) requires 'cluster.type' to be set in the test plan." >&2
      exit 1
      ;;
    *)
      echo "Image dependencies are not supported for cluster type '${clusterType}'. Supported types: kind, k3d, minikube." >&2
      exit 1
      ;;
  esac

  requireCommand docker
  if ! docker image inspect "${image}" > /dev/null 2>&1; then
    echo "Image ${image} was not found in the local Docker daemon. Build or pull it first." >&2
    exit 1
  fi

  case "${clusterType}" in
    kind)     requireCommand kind;     kind load docker-image "${image}" --name "${clusterName}" ;;
    k3d)      requireCommand k3d;      k3d image import "${image}" --cluster "${clusterName}" ;;
    minikube) requireCommand minikube; minikube image load "${image}" ;;
  esac
}
