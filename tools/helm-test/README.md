# Helm Test

## Running the test

Each test follows these steps:

1. Create the cluster
2. Deploy dependencies
3. Deploy Helm chart
4. Run tests
5. Delete the cluster (only if the `DELETE_CLUSTER` environment variable is set to `true`)

To run the test, simply run the following command:

```bash
helm-test
```

The test is re-entrant, so you can run it multiple times and completed steps will be skipped. This is useful for
debugging or iterating on your test without having to recreate the cluster or redeploy dependencies.

You can also run each step individually by using the following commands:

```bash
create-cluster
deploy-dependencies
deploy-subject
run-tests
delete-cluster
```

### Using it from GitHub Actions

```yaml
steps:
  - name: Run Helm test
    uses: grafana/helm-chart-toolbox/tools/helm-test@main
    with:
      test-directory: path/to/test-plan
      delete-cluster: "true"
```

Ensure the test plan is available in the workflow workspace and that the required tools and cloud credentials are configured before running the action.

| Input | Default |
|---|---|
| `test-directory` | `.` |
| `create-cluster` | `true` |
| `delete-cluster` | `false` |

## Test Plans

The `test-plan.yaml` file defines the test plan for the Helm chart. It includes the following sections:

| Field          | Description                                                    | Required | Default |
|----------------|----------------------------------------------------------------|----------|---------|
| `name`         | The name of the test plan.                                     | Yes      |         |
| `subject`      | The Helm chart to be tested.                                   | Yes      |         |
| `cluster`      | The Kubernetes cluster to be created and used for testing.     | Yes      |         |
| `deployFlux`   | Whether FluxCD should be deployed to the cluster.               | No       | `true`  |
| `dependencies` | The dependencies to be deployed before testing the Helm chart. | No       | `[]`    |
| `tests`        | The tests to be run after the Helm chart has been deployed.    | No       | `[]`    |

### Subjects

| Field                 | Description                                              | Required | Default                   |
|-----------------------|----------------------------------------------------------|----------|---------------------------|
| `subject.releaseName` | The name of the Helm release to be created.              | No       | The name of the test plan |
| `subject.path`        | The path to the Helm chart directory or TGZ bundle.      | Yes      |                           |
| `subject.values`      | The values to be used for the Helm chart as inline YAML. | No       | `{}`                      |
| `subject.valuesFile`  | The path to a values file to be used for the Helm chart. | No       |                           |
| `subject.namespace`   | The namespace in which the Helm chart will be deployed.  | No       | `default`                 |

#### Post Install

Sometimes, you want to deploy additional resources after the Helm chart has been installed. For example, you may want to
instantiate a new custom resources that was defined by the Helm chart. You can do this by defining a `postInstall`
section in the `subject`.

| Field                       | Description                                                      | Required | Default |
|-----------------------------|------------------------------------------------------------------|----------|---------|
| `subject.postInstall.files` | A list of files to be applied after the Helm chart is installed. | No       | []      |

### Cluster

This section defines the Kubernetes cluster to be created and used for testing. It includes the following fields:

| Field          | Description                                                                        | Required | Default                        |
|----------------|------------------------------------------------------------------------------------|----------|--------------------------------|
| `cluster.type` | The type of Kubernetes cluster to be created. Supported types: `kind`, `k3d`, `minikube`. | Yes      |                                |
| `cluster.name` | The name of the new Kubernetes cluster.                                            | No       | `<test plan name>-test-cluster |

#### Kind

| Field                | Description                                                | Required | Default |
|----------------------|------------------------------------------------------------|----------|---------|
| `cluster.config`     | The Kind cluster configuration to be used, as inline YAML. | No       | `{}`    |
| `cluster.configFile` | The path to a Kind cluster configuration to be used.       | No       |         |

#### K3d

[k3d](https://k3d.io) runs k3s (a lightweight, certified Kubernetes distribution) inside Docker.

| Field                | Description                                               | Required | Default |
|----------------------|-----------------------------------------------------------|----------|---------|
| `cluster.config`     | The k3d cluster configuration to be used, as inline YAML. | No       | `{}`    |
| `cluster.configFile` | The path to a k3d cluster configuration to be used.       | No       |         |

#### Minikube

| Field            | Description                                                        | Required | Default |
|------------------|--------------------------------------------------------------------|----------|---------|
| `cluster.driver` | The driver to use for Minikube (e.g. `virtualbox`, `qemu`, `docker`) | No       |         |
| `cluster.args`   | Additional arguments to pass to `minikube start`                   | No       | `[]`    |

Note that only one Minikube cluster can be created at a time.

### Dependencies

This section defines the dependencies to be deployed before testing the Helm chart. Its used for deploying backing
services, or other Helm charts that the chart under test depends on. It is an array of objects, each with the following
fields:

FluxCD is deployed to the cluster by default, because this helps managing deploying the dependencies and tests in
parallel. Presets and `helm-test`-style test packages (`query-test`, `kubernetes-objects-test`, `metrics-snapshot`,
`remotecfg-components-test`) rely on FluxCD and will fail if it isn't deployed. If your test plan only uses
dependencies that don't require FluxCD (e.g. `file`, `directory`, `manifest`, or `url` entries), you can set the
top-level `deployFlux: false` to skip installing it.

| Field        | Description                                                                                          | Required | Default |
|--------------|------------------------------------------------------------------------------------------------------|----------|---------|
| `preset`     | A dependency preset to use. Supported presets: `grafana`, `prometheus`, `loki`, `tempo`, `pyroscope` | No       |         |
| `overrides`  | When using a preset, apply this YAML as an override to the preset values.                            | No       | `{}`    |
| `directory`  | The path to directory of Kubernetes manifest files to be applied.                                    | No       |         |
| `file`       | The path to a Kubernetes manifest file to be applied.                                                | No       |         |
| `manifest`   | A Kubernetes manifest file to be applied as inline YAML.                                             | No       |         |
| `url`        | The URL to a manifest file that will be fetched and applied.                                         | No       |         |
| `image`      | A container image reference to load from the local Docker daemon into the cluster, for images that aren't in a registry. Requires `cluster.type` of `kind`, `k3d`, or `minikube`. | No |  |
| `configmap`  | A `ConfigMap` to create from inline content and/or files. See below.                                | No       |         |
| `sleep`      | Number of seconds to wait before deploying this dependency (or use alone for a gap between entries). | No       | `0`     |
| `sleepAfter` | Number of seconds to wait after deploying this dependency.                                           | No       | `0`     |

#### `configmap`

Creates a Kubernetes `ConfigMap` from inline content and/or the contents of files. The namespace is created if it does
not already exist.

| Field             | Description                                                                                         | Required | Default   |
|-------------------|-----------------------------------------------------------------------------------------------------|----------|-----------|
| `name`            | The name of the `ConfigMap` to create.                                                              | Yes      |           |
| `namespace`       | The namespace in which to create the `ConfigMap`. Defaults to the dependency's `namespace`, then `default`. | No | `default` |
| `content`         | A map of keys to literal string values.                                                             | No       | `{}`      |
| `contentFromFile` | A map of keys to file paths (relative to the test plan) whose contents are stored under each key.   | No       | `{}`      |

```yaml
dependencies:
  - configmap:
      name: my-configmap
      namespace: default
      content:
        my-key: my-value
  - configmap:
      name: my-other-configmap
      contentFromFile:
        settings.yaml: path/to/settings.yaml
```

#### `image`

Loads an image from the local Docker daemon into the cluster, using `kind load docker-image`, `k3d image import`, or
`minikube image load`. Use it for images that were just built locally and aren't in a registry. The image must already
exist locally, and `cluster.type` must be `kind`, `k3d`, or `minikube`. Remote clusters (EKS, GKE, AKS, OpenShift) are
not supported; push the image to a registry instead.

```yaml
dependencies:
  - image: my-image:my-tag
```

### Tests

This section defines the tests to be run after the Helm chart has been deployed. It is an array of objects, each with
the following fields:

| Field      | Description                                                                                                                                              | Required | Default |
|------------|----------------------------------------------------------------------------------------------------------------------------------------------------------|----------|---------|
| `type`     | The type of test to be run. Supported types: `query-test`, `kubernetes-objects-test`, `metrics-snapshot`, `remotecfg-components-test`.                                                | Yes      |         |
| `values`   | The values to be used for the test as inline YAML.                                                                                                        | No       | `{}`    |
| `args`     | Additional arguments passed to `helm test`, for example `["--timeout", "10m"]`.                                                                          | No       | `[]`    |
