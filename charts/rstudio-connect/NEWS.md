# Changelog

## 0.22.2

- Bump Connect version to 2026.12.0

## 0.22.1

- Add optional Gateway API support: the chart creates `HTTPRoute` resources from the `gatewayApi` values. It is off by default and independent of `ingress`.
- Fail the render if `gatewayApi.enabled` is true, `gatewayApi.hosts` is set, and `gatewayApi.parentRefs` is empty.
- Add Gateway API example values for each product, and kgateway policies for Posit products, under `examples/<product>/ingress/`.
- Update the `rstudio-library` dependency from 0.1.36 to 0.1.40.
- Library 0.1.39 changed how `rstudio-library.config.ini` renders a list inside a section. It now renders `key=a,b` instead of the Go syntax `key=[a b]`. If you set a list under `chronicle.localConfig`, the `chronicle-local.gcfg` file changes, the `checksum/config` annotation changes, and the pods restart on upgrade. The new output is the valid ini form.

## 0.22.0

- BREAKING: when Chronicle is enabled (`config.Chronicle.Enabled`), the chart now runs an agent that sends to a separate Chronicle server by default, instead of storing data in the Connect pod. Set `chronicle.remoteServer.enabled: false` to keep storing it in the pod instead. See the [posit-chronicle chart README](https://github.com/rstudio/helm/tree/main/charts/posit-chronicle#connecting-the-products) for how to deploy the server and point Connect at it. Sending to a server needs Connect 2026.11 or later, and a pod running as root, which is the default. The chart also sets `Chronicle.LocalStorageEnabled` when no storage backend is configured, since Connect won't start without one.
- The install notes warn that Chronicle is not collecting certain data when Chronicle is enabled and `config.OpenTelemetry.Enabled` is not. They also say where Chronicle's data is stored.

## 0.21.7

- Add `deployment.labels` to add labels to the Connect Deployment. The default is empty, so rendered output does not change.
  Changing it does not restart pods. See the new Labels section in the README for labelling pods and launched jobs.

## 0.21.6

- Bump Connect version to 2026.11.1

## 0.21.5

- Bump Connect version to 2026.11.0

## 0.21.4

- Bump Connect version to 2026.10.0
- Bump the default Connect Python version from 3.14.7 to 3.14.8

## 0.21.3

- The default `config` uses `packagemanager.posit.co` and Ubuntu 24.04 (`noble`) binaries for R packages.
- The default `config` sets `PythonPackageRepository "PyPI"` to the public Posit Package Manager PyPI mirror. This setting requires Connect 2026.05.0 or later.

## 0.21.2

- Bump Connect version to 2026.09.0

## 0.21.1

- Bump Connect version to 2026.08.1

## 0.21.0

- New `chronicle.localConfig` value for overriding the configuration of the Chronicle bundled with Connect, covering settings `config.Chronicle` does not expose.

## 0.20.13

- Bump Connect version to 2026.08.0

## 0.20.12

- `sharedStorage.subPath` now applies to content pods run by the direct
  Kubernetes runner (`backends.kubernetes.enabled`), so content stored under a
  subdirectory of a shared PersistentVolumeClaim is found correctly. The chart
  maps it to `Kubernetes.DataDirPVCSubPath`. Requires Connect 2026.08.0 or later.

## 0.20.11

- Bump Connect version to 2026.07.0

## 0.20.10

- **DEPRECATED**: The `chronicleAgent` configuration is deprecated and will be removed in a future release.

## 0.20.9

- Bump Connect version to 2026.06.1

## 0.20.8

- Bump Connect version to 2026.06.0
- Update the default Python `Executable` path to `/opt/python/3.14.6/bin/python` to
  match the interpreter shipped in the 2026.06.0 image

## 0.20.7

- The init container's `rsc-volume` now mounts at `/opt/rstudio-connect-runtime`
  (previously `/opt/rstudio-connect`), and the chart sets
  `Kubernetes.ConnectRuntimeDir` to match so Connect finds the runtime there.

## 0.20.6

- Clarify `nameservice.apiKey` documentation to use a Connect service token with the
  `nameservice:read` scope.

## 0.20.5

- Remove the `os` field from `backends.kubernetes.defaultInitContainer` and
  `launcher.defaultInitContainer`. The `connect-content-init` image copies an
  architecture-specific binary and is not OS-specific; the tag is now the chart
  `appVersion` (e.g. `2026.05.1`) rather than `2026.05.1-ubuntu-24.04`. Any
  `os:` values in your `values.yaml` can be removed.

## 0.20.4

- Bump Connect version to 2026.05.1

## 0.20.3

- Add `get` on `pods/attach` and `pods/exec` to the direct Kubernetes runner Role in `templates/rbac.yaml` to support attach/exec authorization checks used by Kubernetes clients to support websocket connection upgrades.

## 0.20.2

- Bump Connect version to 2026.05.0

## 0.20.1

- BREAKING: `backends.kubernetes.enabled` now defaults to `true` and `launcher.enabled` now defaults to `false`.
    - New installations use the new implementation for Off-Host Execution by default.
    - For existing installations, see the [upgrade guide](https://docs.posit.co/helm/examples/connect/upgrade-launcher-to-kubernetes/launcher-to-kubernetes.html) for details on transitioning to the new implementation.
    - To continue using the Launcher implementation, set `launcher.enabled: true` and `backends.kubernetes.enabled: false` in your values.yaml.
    - **IMPORTANT** When `backends.kubernetes.enabled=true`, service accounts used for content execution require the `connect.posit.co/service-account` label.

## 0.20.0

- **BREAKING**: Default images now pull from the `posit/` namespace on Docker Hub
  - `image.repository` changed from `ghcr.io/rstudio/rstudio-connect` to `posit/connect`
  - `launcher.defaultInitContainer.repository` changed to `posit/connect-content-init`
  - `backends.kubernetes.defaultInitContainer.repository` changed to `posit/connect-content-init`
  - Default content images updated to `posit/connect-content`
  - Image tag format changed from `{tagPrefix}{appVersion}` to `{appVersion}-{os}`
  - `image.tagPrefix` replaced by `image.os`; same for `launcher.defaultInitContainer` and `backends.kubernetes.defaultInitContainer`
  - Update chart metadata links and branding.
- **BREAKING**: Remove `launcher.customRuntimeYaml`, `launcher.additionalRuntimeImages`, and bundled `default-runtime.yaml` / `default-runtime-pro.yaml`. Use `executionEnvironments` instead.
- Default Python executable updated to 3.14.4

## 0.9.5

- Bump Connect version to 2026.04.1

## 0.9.4

- Add `revisionHistoryLimit` value (default `3`) for the Connect deployment, exposing a knob to tune retained ReplicaSets and prevent old pods from accumulating across rolling updates.

## 0.9.3

- Bump Connect version to 2026.04.0

## 0.9.2

- Add `events: list` permission to the direct Kubernetes runner Role. Connect 2026.04.0 lists events in the target namespace when a content pod fails to start and the failure reason cannot be determined from pod conditions.

## 0.9.1

- Remove the default values for `launcher.customRuntimeYaml`. This configuration has been replaced by the `executionEnvironments` configuration which provides a mechanism for [managing execution environments declaratively](https://docs.posit.co/connect/admin/appendix/off-host/execution-environments/#declarative-management) and is better suited for IaC.

## 0.9.0

- Add support for an alternative Kubernetes backend via `backends.kubernetes.enabled`, which replaces the Launcher's template system with standard Kubernetes Job and Service manifests configured through `defaultResourceJobBase` and `defaultResourceServiceBase`. This backend will be available starting with Connect 2026.04.0.
- Add mutual-exclusion validation: `launcher.enabled` and `backends.kubernetes.enabled` cannot both be true.
- Add dedicated RBAC for the direct Kubernetes runner with least-privilege permissions, including automatic ClusterRole creation for NodePort service types.
- Add upgrade guide and examples in `examples/connect/upgrade-launcher-to-kubernetes/`.

## 0.8.38

- Bump Connect version to 2026.03.1

## 0.8.37

- Fix OTel collector advertise host in OHE mode: inject `status.podIP` via Downward API as `CONNECT_OPENTELEMETRY_COLLECTORADVERTISEHOST` when `config.OpenTelemetry.Enabled` is `true`, replacing the Service DNS default that caused content job pods to time out on the unexposed ephemeral collector port

## 0.8.36

- Remove deprecated default value `Metrics.Enabled = true`
- Remove legacy Graphite exporter sidecar (`prometheus.legacy`, `prometheusExporter.*`, and `configmap-graphite-exporter.yaml`). The built-in Prometheus `/metrics` endpoint is now the only supported metrics path. Use OpenTelemetry for richer instrumentation.

## 0.8.35

- Add `executionEnvironments` value for [declarative management of execution environments](https://docs.posit.co/connect/admin/appendix/off-host/execution-environments/#declarative-management). Unlike `launcher.customRuntimeYaml`, changes take effect on every `helm upgrade` without requiring a pod restart or database reset. Requires Connect version 2026.03.0 or later.

## 0.8.34

- Bump Connect version to 2026.03.0
- Default `OpenTelemetry.CollectorAdvertiseHost` to the Connect service's cluster-internal DNS name when `config.OpenTelemetry.Enabled` is `true`

## 0.8.33

- Fix indentation for `chronicleAgent` environment variables in deployment template

## 0.8.32

- Fix IPv6 address handling in `prestart.bash` to properly bracket IPv6 `KUBERNETES_SERVICE_HOST` addresses

## 0.8.31

- Add `deployment.annotations` to support user-defined annotations on the Deployment resource

## 0.8.30

- Fix connect-version-check in CI

## 0.8.29

- Re-enable TensorFlow serving and remove executable path from Connect configuration

## 0.8.28

- Disable TensorFlow serving by default in Connect configuration

## 0.8.27

- Bump Connect version to 2026.02.0

## 0.8.26

- Fix bug in chart where sharedStorage.subPath did not propagate to launcher-managed job volumeMounts.

## 0.8.25

- Fix regression introduced in 0.8.24 where `supplementalGroups` was serialized as a string instead of an int64 array in job.tpl. This only affects users with runAs users that have supplementary groups configured.

## 0.8.24

- Fix bug in chart where launcher.templateValues.pod.securityContext did not respect configuration and complex mappings lead to launcher errors.

## 0.8.23

- Bump Connect version to 2026.01.1

## 0.8.22

- Update chart icon to Posit icon

## 0.8.21

- Bump Connect version to 2026.01.0

## 0.8.20

- Bump Chronicle Agent version to 2026.01.0

## 0.8.19

- Add release notes for 0.8.18

## 0.8.18

- Add nameservice configuration for current user execution. Requires Connect version 2026.01.0 or later. See the `nameservice.*` values in the README and values.yaml for details.

## 0.8.17

- Bump Connect version to 2025.12.1

## 0.8.16

- Bump Connect version to 2025.12.0

## 0.8.15

- Bump Connect version to 2025.11.0

## 0.8.14

- Use individual `R`, `python`, `scripts`, `ext` subPath mounts when mounting the `rsc-volume` EmptyDir
  to the content runtime container after the init-container copy. This avoids masking all of `/opt/rstudio-connect`.

## 0.8.13

- Bump Connect version to 2025.10.0

## 0.8.12

- Bump `rstudio-library` chart version

## 0.8.11

- Bump Connect version to 2025.09.1

## 0.8.10

- Skip `rstudio-library` template call when `chronicleAgent.autoDiscovery=false`. Require `chronicleAgent.serverAddress`
  to be set instead.

## 0.8.9

- Bump Connect version to 2025.09.0

## 0.8.8

- Update Python executable versions to `3.12.11` and `3.11.13`

## 0.8.7

- Bump Chronicle Agent to version 2025.08.0

## 0.8.6

- Add options to specify resources for the Chronicle Agent container.

## 0.8.5

- Bump Connect version to 2025.07.0

## 0.8.4

- Switch to a hardcoded default for `chronicleAgent.image.tag` to be regularly updated for new releases.
- Move user provided init containers ahead of the Chronicle Agent init container in priority.

## 0.8.3

- Bump Connect version to 2025.06.0

## 0.8.2

- Add recommended labels to all PVCs created by the chart.

## 0.8.1

- Fix bug where the chart did not respect the `config.Launcher.KubernetesScratchPath` configuration.

## 0.8.0

- BREAKING: Connect now runs in [Off-Host Execution (OHE) mode](https://docs.posit.co/connect/admin/getting-started/off-host-install/) by default.
  - `launcher.enabled` now defaults to `true` instead of `false`
  - `securityContext` now defaults to `{}` instead of `securityContext.privileged: true`
  - If you would like to run Connect not in OHE mode using the previous defaults then set the following in your values.yaml. `launcher.enabled: false` and `securityContext.privileged: true`.

## 0.7.28

- The `prestart.bash` no longer uses the service account certificate bundle to
  configure the system.

## 0.7.27

- Bump Connect version to 2025.05.0

## 0.7.26

- Bump `rstudio-library` chart version to `0.1.34`.
- Adds a shortcut resource deployment for Chronicle Agent via `chronicleAgent.enabled`. The value is disabled by default
  and does not affect existing deployments that use `sidecar` or `initContainer` to deploy the Chronicle Agent.

## 0.7.25

- Bump Connect version to 2025.04.0

## 0.7.24

- Bump Connect version to 2025.03.0

## 0.7.23

- Bump Chronicle Agent to version 2025.03.0

## 0.7.22

- Bump Connect version to 2025.02.0

## 0.7.21

- Bump Connect version to 2025.01.0

## 0.7.20

- `prestart.bash` startup scripts now support RHEL

## 0.7.19

- Allow overriding the default content Job resource requests/limits settings via the values file
  using the `launcher.templateValues.pod.resources` key. Note that these settings are applied
  globally for _all_ jobs including environment restores, document renders, and interactive
  applications.

## 0.7.18

- Bumps Connect version to 2024.12.0

## 0.7.17

- Bump Chronicle Agent to version 2024.11.0

## 0.7.16

- Change location of helm unittests to `ci/rstudio-connect/tests` so changes to unittest files do not require a chart version bump

## 0.7.15

- Bump Connect version to 2024.11.0

## 0.7.14

- Pin the rstudio-library version dependency so we can update the library chart without breaking all the charts that depend on it.

## 0.7.13

- Add initial set of helm unit tests.

## 0.7.12

- Fix a bug where `rbac.serviceAccount.name` was not applied when the job launcher is enabled.

## 0.7.11

- Move the values files for linting and installation testing outside the chart directory so that we can iterate on them without releasing a new version of the chart

## 0.7.10

- Bump version of launcher templates `job.tpl` and `service.tpl`
  - `enableServiceLinks` now defaults to `false` for sessions (instead of not being set).
    To enable them for sessions, set `launcher.templateValues.enableServiceLinks: true`.
  - Also see related discussion [on the Kubernetes project](https://github.com/kubernetes/kubernetes/issues/121787)
- Removed a protection against `.resources.enabled = false` which was a [bad attempt at backwards compatibility two
  years ago](https://github.com/rstudio/helm/pull/224) (v0.2.34)

## 0.7.9

- Bump Connect version to 2024.09.0

## 0.7.8

- Bump Chronicle Agent to version 2024.09.0

## 0.7.7

- Add helm values for `pod.hostAliases` and `launcher.templateValues.pod.hostAliases`
- Add helm values for `launcher.defaultInitContainer.resources`

## 0.7.6

- Bump Connect version to 2024.08.0

## 0.7.4

- BREAKING: local execution only
  - Default installed Quarto version upgraded to 1.4.557

## 0.7.3

- Bump Connect version to 2024.06.0

## 0.7.2

- Bump Connect version to 2024.05.0
- BREAKING: local execution only
  - Default installed R versions upgraded to 4.4.0 and 4.3.3.
  - Default installed Python versions upgraded to 3.12.1 and 3.11.7.
- Enable TensorFlow by default in `values.yaml` when running in local or
  off-host execution mode.

## 0.7.1

- Add documentation about PostgreSQL database configuration and mounting passwords from secrets as env variables

## 0.7.0

- BREAKING: the prometheus endpoint has changed from port `9108` to `3232` by default
  - We are now using an internal prometheus endpoint with all new metrics
  - As a result, the `graphiteExporter` sidecar has been removed
  - Some metrics from the `graphiteExporter` will no longer be present
  - The parent / main "off-switch" for prometheus is at `prometheus.enabled`
  - To revert to the old exporter, set `prometheus.legacy=true` (and please reach out to let us know why!)

## 0.6.7

- Documentation site updates

## 0.6.6

- Bump Connect version to 2024.04.1

## 0.6.5

- Bump Connect version to 2024.04.0

## 0.6.4

- Update the default content images in `default-runtime.yaml` and `default-runtime-pro.yaml` to include newer R, Python and Quarto versions.
- Enable Python and Quarto by default in `values.yaml` when running in local or off-host execution mode.

## 0.6.3

- Bump Chronicle Agent to version 2024.03.0

## 0.6.2

- Bump Connect version to 2024.03.0

## 0.6.1

- Updates to support standalone documentation site

## 0.6.0

- BREAKING: The generated service will now have type `ClusterIP` set by default.
- Add support for setting the `loadBalancerIP` or `clusterIP`.
- Ignore `nodePort` settings when the service is not a `NodePort`.
- Improve the documentation for some service-related settings.

## 0.5.14

- Bump Connect version to 2024.02.0

## 0.5.13

- Add option to set `pod.terminationGracePeriodSeconds`

## 0.5.12

- Bump Connect version to 2024.01.0

## 0.5.11

- Bump Connect version to 2023.12.0

## 0.5.10

- Add licensing section to the README to provide guidance on using a license file, license key or license server.

## 0.5.9

- Bump Connect version to 2023.10.0

## 0.5.8

- Bump rstudio-library to `0.1.27`
  - Fix an issue with `mountPath` and `subPath` when `license.file.mountSubPath` is `true`

## 0.5.7

- Add support for setting `tolerations` for Connect

## 0.5.6

- Bump Connect version to 2023.09.0

## 0.5.5

- Add support for `sharedStorage.subPath`

## 0.5.4

- Bump Connect version to 2023.07.0

## 0.5.3

- Added ability to assign labels in service accounts.

## 0.5.2

- Add support for `pod.command` and `pod.env` for Connect off-host execution sessions
  - `pod.command` is a hack for now... it will be removed eventually

## 0.5.1

- Bump Connect version to 2023.06.0

## 0.5.0

- BREAKING: Change default OS / OS prefix to `ubuntu2204-`.
  [Bionic support is EOL as of 2023-04-30](https://posit.co/about/platform-support/)
  This change also impacts the default set of content execution images. Changing
  the execution environment OS will cause a rebuild for all currently deployed content.
  - If you want to revert this change, set `image.tagPrefix=bionic-` (server),
    `launcher.defaultInitContainer.tagPrefix=bionic-` (content-init),
    and modify the set of content images defined by `launcher.customRuntimeYaml`
    to use `bionic` instead of `ubuntu2204`
  - BREAKING: Off-Host Execution Beta users who are currently evaluating this feature set can use the
    example values defined in <https://github.com/rstudio/helm/tree/main/examples/connect/beta-migration>
    to assit with the content migration from `bionic` to `jammy`
- Trim the default set of content execution images to the 4 latest releases of Python/R.
  - A Quarto installation has been added to all content-base images.
- Allow launcher to configure the Kubernetes API URL and the Service Account token
  from inside the pod instead of specifying on prestart via environment variables.
- Update documentation and README for a bit more clarity.
- Add `podDisruptionBudget` values
- Add `topologySpreadConstraints` values

## 0.4.2

- Add a `metrics` port to the `service`, which ensures that the `ServiceMonitor` actually works

## 0.4.1

- Fix issue in templates that prevented numeric service accounts from being used.

## 0.4.0

- BREAKING: change `pod.nodeSelector` to `nodeSelector` for consistency with other charts
  and the community. In order to highlight the change, we error if `pod.nodeSelector` is anything other than empty.
- BREAKING: turn `pod.serviceAccountName` WARNING into an error as well.
- Add provisional support for `launcher.templateValues.pod.env`, `launcher.templateValues.pod.nodeSelector`, and
  `launcher.templateValues.pod.priorityClassName`
- NOTE: we are making these values induce failure so that CI systems and other deployments
  are explicit about the unused values. Please share feedback if this creates problems
  in your environment.

## 0.3.19

- Update documentation to remove "beta" label and explain production recommendations

## 0.3.18

- Bump Connect version to 2023.03.0

## 0.3.17

- Bump Connect version to 2023.01.1

## 0.3.16

- Bump rstudio-library to `0.1.24`
  - Update RBAC definition to support listing of service accounts

## 0.3.15

- Bump Connect Launcher templates to `2.3.0-v1`
  - added `app.kubernetes.io/managed-by: "launcher"` in both `job.tpl` and `service.tpl`
  - resource requests and limits calculations in `job.tpl`
  - sets `serviceAccountName` in `job.tpl` for content jobs
  - `launcher.templateValues.pod.serviceAccountName` to set the default service account for content pods

## 0.3.14

- Bump Connect version to 2023.01.0

## 0.3.13

- add `launcher.defaultInitContainer.securityContext` to configure the `securityContext` on the default `initContainer`
  ([##319](https://github.com/rstudio/helm/issues/319))
- add `serviceMonitor` section for defining a ServiceMonitor object [(##126)[https://github.com/rstudio/helm/issues/126]]
- improve consistency in the `prometheusExporter` configuration section (as compared to the `rstudio-workbench` chart)

## 0.3.12

- Bump Connect version to 2022.12.0

## 0.3.11

- Add `sharedStorage.volumeName` for PVCs that reference a PV
- Add `sharedStorage.selector` as well

## 0.3.10

- Deprecate `pod.serviceAccountName` in favor of `rbac.serviceAccount.name` ([##267](https://github.com/rstudio/helm/issues/267))
- Allow un-setting `rbac.serviceAccount.name` ([##294](https://github.com/rstudio/helm/pull/294))

## 0.3.9

- Fix a typo in `launcher.defaultInitContainer.imagePullPolicy` ([##289](https://github.com/rstudio/helm/pull/289))

## 0.3.8

- Add updated templates for `launcher.templateValues` and session container customization
  - Add customization of `securityContext` and `containerSecurityContext` ([##293](https://github.com/rstudio/helm/issues/293))
  - Fix typo in `serviceAccountName` implementation ([##251](https://github.com/rstudio/helm/issues/251))
  - Add `affinity` and `tolerations` ([##271](https://github.com/rstudio/helm/issues/271) and [##283](https://github.com/rstudio/helm/issues/283))
- Add an `image.tagPrefix` value to make customizing the operating system easier
- Add a `launcher.defaultInitContainer.tagPrefix` value to make customizing the operating system easier

## 0.3.7

- Bump Connect version to 2022.11.0

## 0.3.6

- Bump Connect version to 2022.10.0

## 0.3.5

- Fix appVersion to target `bionic-2022.09.0`, to reflect new image naming conventions that include the operating system.

## 0.3.4

- Bump Connect version to 2022.09.0

## 0.3.3

- Add a check to provide faster feedback if `launcher.enabed=true` without setting up shared storage

## 0.3.2

- Bump Connect version to 2022.08.1

## 0.3.1

- Bump Connect version to 2022.08.0

## 0.3.0

- BETA BREAKING: We moved `launcher.contentInitContainer` customizations to `launcher.defaultInitContainer`
  - This should only affect if you are using `launcher.enabled=true`, which is still in Beta
  - Values are treated the same, so a simple modification to the key should resolve any issues
- RStudio Connect with off-host execution is now in Public Beta
- Add support for the `launcher.useTemplates` value
  - This enables greater customization of session creation as well as better labels and annotations out of the box
  - To make use of the default session templates, configure values in `launcher.sessionTemplate`
- Enable logging using RStudio Connect's new logging configuration (effective with version 2022.07)
- Add a toggle for `launcher.defaultInitContainer.enabled` to turn off the default init container
  - When using the launcher, it is important that sessions have the RStudio Connect "session runtime" available
  - By default, we make these available through an init container, but they can also be provided other ways
  - By disabling this setting, you are opting into managing this runtime requirement yourself
- Add values for `pod.port` and `service.targetPort`
- Allow `launcher.additionalRuntimeImages` and `launcher.customRuntimeYaml="pro"` ([##238](https://github.com/rstudio/helm/issues/238), [##92](https://github.com/rstudio/helm/issues/92))

## 0.2.38

- Bump rstudio-library chart version
- Relax RBAC for `pod/logs` to remove write-related privileges

## 0.2.37

- Bump Connect version to 2022.06.2

## 0.2.36

- Bump Connect version to 2022.06.0

## 0.2.35

- Add the ability to set annotations to the Persistent Volume Claim.

## 0.2.34

- Make `resources` configuration backwards compatible with the previous `enabled`
  flag ([##218](https://github.com/rstudio/helm/issues/218))

## 0.2.33

- Add `sharedStorage.mountContent` value configuration option. When this setting
  is enabled, the chart will configure Connect's `Launcher.DataDirPVCName` to use
  the PVC defined by `sharedStorage.name`. If this setting is used, then
  `config.Launcher.DataDir` must not be set.

## 0.2.32

- Update `rstudio-library` chart version. Add support for lists in INI file sections.

## 0.2.31

- Bump Connect version to 2022.05.0

## 0.2.30

- Simplify `resources` configuration and allow `resources` configuration on the
  sidecar container
  - Worth noting that _if baseline `enabled`_, defaults have changed to not
    specify resources. Prototype recommendations remain in the chart values as
    a comment

## 0.2.29

- Add `pod.securityContext` value configuration option

## 0.2.28

- Bump Connect version to 2022.04.2

## 0.2.27

- Bump Connect version to 2022.04.1

## 0.2.26

- Fix ingress definition issues with older Kubernetes clusters ([##139](https://github.com/rstudio/helm/issues/139))

## 0.2.25

- Bump Connect version to 2022.03.2

## 0.2.24

- Bump Connect version to 2022.03.1

## 0.2.23

- Bump Connect version to 2022.02.3

## 0.2.22

- Bump Connect version to 2022.02.2

## 0.2.21

- Bump Connect version to 2022.02.0

## 0.2.20

- Add `pod.affinity` value to define affinity for the pod

## 0.2.19

- Update `rstudio-library` chart version. This adds support for `extraObjects`
- Add `extraObjects` value. This allows deploying additional resources (with templating) straight from the values file!

## 0.2.18

- Bump Connect version to 2021.12.1

## 0.2.17

- Make `startupProbe`, `readinessProbe` and `livenessProbe` more configurable ([##97](https://github.com/rstudio/helm/issues/97))
  - They still use the `enabled` key to turn on or off
  - We then remove this key with `omit`, and pass the values verbatim to the template (as YAML)

## 0.2.16

- Update `rstudio-library` chart version. This adds a helper for rendering `Ingress` resources
- Create `k8s.networking.io/v1` `Ingress` resource when `ingress.enabled: true` and Kubernetes version is >=1.19 ([##117](https://github.com/rstudio/helm/issues/117))

## 0.2.15

- Bump Connect version to 2021.12.0

## 0.2.14

- Bump library-chart version

## 0.2.13

- Add configuration values for `pod.haste` to set (or unset) the `RSTUDIO_CONNECT_HASTE` variable
- Add a `pod.labels` values option ([##101](https://github.com/rstudio/helm/issues/101))

## 0.2.12

- Bump Connect version to 2021.11.1

## 0.2.11

- move "privileged: true" into `values.yaml`, because it is no longer necessary
  for rstudio-connect server or sessions when launcher is enabled.
  - To disable when using the launcher, set `securityContext: null`
  - NOTE: `securityContext: {}` will not remove the default, because helm values merge objects by default
- location for RStudio Connect's KubernetesProfilesConfig file has changed from
  `/etc/rstudio/launcher.kubernetes.profiles.conf` to
  `/etc/rstudio-connect/launcher/launcher.kubernetes.profiles.conf` so as to not
  conflict with RStudio Workbench

## 0.2.10

- Update default RStudio Connect version to 2021.11.0

## 0.2.9

- Add `imagePullSecrets` value option ([##57](https://github.com/rstudio/helm/issues/57))

## 0.2.8

- Bump `rstudio-library` chart version

## 0.2.7

- Update default RStudio Connect version to 2021.10.0

## 0.2.6

- Update `rstudio-library` chart version

## 0.2.5

- Update default RStudio Connect version to 2021.09.0

## 0.2.4

- Enabled Python support in Connect by default when `launcher.enabled=true`
- Any values defined in the `config` section now take precendence over
  those that are set by the Helm chart's logic.

## 0.2.3

- Update default RStudio Connect version to 2021.08.2

## 0.2.2

- Added a new parameter `rbac.clusterRoleCreate` to `values.yaml` to allow for disabling the creation of the
  `ClusterRole` that allows for access to the nodes API. This API is used to ensure that all of the IP addresses
  for nodes are available when reporting the addresses of the node that is running a particular job so that
  clients can connect to it. This is generally not a needed permission for the Launcher as the internal IP is
  usually sufficient, so it is disabled by default.

## 0.2.1

- Update docs

## 0.2.0

- BREAKING: Licensing configuration now uses a `license` section. For example,
  `license: my-key` should be changed to
  ```yaml
  license:
    key: my-key
  ```
- Added support for floating licenses and license files.
- Default RStudio Connect version is now 1.9.0.1
- Add a `prestart.bash` script for use when `launcher.enabled=true`
  - when `launcher.enabled=true`, the chart changes `command` and `args` dynamically to use this script
  - if you set `command` and `args` yourself, we will use your settings instead. Be sure:
    - that `/scripts/prestart.bash` is executed (for Kubernetes setup)
    - that `/usr/local/bin/startup.sh` is executed (for licensing)
- Add RBAC via the `rstudio-library` chart
- Add `runtime.yaml` configuration (for runtime containers)
- Change default configuration when launcher is enabled
- Add the ability to more easily customize `launcher.kubernetes.profiles.conf`
  - Set up the profiles defaults to include the init container
- Allow more easily mounting a named PVC that was not created by the chart
- Make the "target" launcher namespace configurable
- Add a default value for `service.port: 80`

## 0.1.2

- Add ingress as an option
- Add annotations to deployment so that the pods roll when config changes

## 0.1.1

- Update to 1.8.6.2
- Update docs

## 0.1.0

- Change naming convention
  - This fixes issues with namespacing
  - However, it will damage backwards compatibility, particularly for PVCs if using `sharedStorage.create = true`
  - If you need to migrate data, set `replicas: 0`, upgrade, and then copy the data to the new PVC
  - Alternatively, you can set `fullnameOverride: "previous-release-name"` to force backwards compatibility
    - Finally, deployment selectors have changed, so you will need to delete the current deployment manually, then put back with `helm upgrade --install`
  - Use `helm diff upgrade` to ensure things are working as you expect before upgrading

## 0.0.3

- Add HA, Postgres, PVC, monitoring

## 0.0.2

- Minimally viable
