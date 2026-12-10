# Posit Chronicle

![Version: 0.7.1](https://img.shields.io/badge/Version-0.7.1-informational?style=flat-square) ![AppVersion: 1.10.0](https://img.shields.io/badge/AppVersion-1.10.0-informational?style=flat-square)

#### _Official Helm chart for Posit Chronicle Server_

[Posit Chronicle](https://docs.posit.co/chronicle/) helps data science managers and other stakeholders understand their
organization's use of other Posit products, primarily Posit Connect and
Workbench.

## Chart versioning

Chart versions use [SemVer](https://semver.org/) and follow [Helm's chart
versioning guidance](https://helm.sh/docs/topics/charts/#charts-and-versioning). They describe the chart.

Product versions belong in `appVersion`.

While a chart is below `1.0.0`:

- Minor: breaking changes or changes that require user action
- Patch: product releases, enhancements, bug fixes, and other compatible changes
- Major: not used

After `1.0.0`, standard SemVer applies.

## For production

To ensure a stable production deployment:

* "Pin" the version of the Helm chart that you are using. You can do this using the:
  * `helm dependency` command *and* the associated "Chart.lock" files *or*
  * the `--version` flag.

    ::: {.callout-important}
    This protects you from breaking changes.
    :::

* Before upgrading check for breaking changes using `helm-diff` plugin and `helm diff upgrade`.
* Read [`NEWS.md`](./NEWS.md) for updates on breaking changes and the documentation below on how to use the chart.

## Installing the chart

To install the chart with the release name `my-release` at version 0.7.1:

```{.bash}
helm repo add rstudio https://helm.rstudio.com
helm upgrade --install my-release rstudio/posit-chronicle --version=0.7.1
```

To explore other chart versions, look at:

```{.bash}
helm search repo rstudio/posit-chronicle -l
```

## Usage

On Kubernetes, run Chronicle as a Single Server deployment: one Chronicle server receives the data from every product
and is the only component that writes to storage. This chart deploys that server. Workbench and Connect each include
Chronicle, and in this setup the Chronicle in each product only collects, and sends what it collects to the server.

This keeps storage credentials and the work of aggregating the data out of the product pods, and leaves one writer to
the storage.

### Connecting the products

The [Workbench](https://github.com/rstudio/helm/tree/main/charts/rstudio-workbench#chronicle),
[Connect](https://github.com/rstudio/helm/tree/main/charts/rstudio-connect#chronicle) and
[Package Manager](https://github.com/rstudio/helm/tree/main/charts/rstudio-pm#chronicle) charts send to this server by
default when Chronicle is enabled in the product. They look for it at
`http://posit-chronicle.<namespace>.svc.cluster.local`, so install this chart as a release named `posit-chronicle` in
the same namespace as the products and they need no further setting:

```{.bash}
helm upgrade --install posit-chronicle rstudio/posit-chronicle
```

With any other release name or namespace, give each product chart the address of the server's Service:

```yaml
chronicle:
  remoteServer:
    address: http://<release-name>-posit-chronicle.<namespace>.svc.cluster.local
```

Each product chart can also have the Chronicle in the product store the data itself, with
`chronicle.remoteServer.enabled: false`. This chart is then not needed.

A product that is not installed with its chart is pointed at the server in its `chronicle-local.gcfg`:

```ini
[Server]
Enabled = false
Address = http://<release-name>-posit-chronicle.<namespace>.svc.cluster.local
```

Keep the server on the newest Chronicle release. It accepts data from the older Chronicle versions that the products
include, so the server can be upgraded on its own, ahead of the products.

### Server ID

The server names its partition of the data with an ID, a UUID. The ID must stay the same for the life of the server.
If it changes, data that the server wrote under the previous ID and had not yet compacted, at least the current hour,
never appears in the daily or curated data.

How to keep the ID depends on where the server stores its data.

#### Local storage

Keep `persistence.enabled=true`, which is the default. The server generates an ID on first start and keeps it on the
data volume, at `config.LocalStorage.Path`.

#### S3 storage

Set `serverId`, and turn off the persistent volume, which the server then has no use for:

```yaml
serverId: "<uuid>"

persistence:
  enabled: false

config:
  LocalStorage:
    Enabled: false
  S3Storage:
    Enabled: true
    Bucket: "posit-chronicle"
    Region: "us-east-2"
```

To choose the value:

- For a new server, generate a UUID once, for example with `uuidgen`.
- For a server that has already stored data, use its current ID. Read it from the running pod before you change
  anything:

  ```bash
  kubectl exec <release-name>-posit-chronicle-0 -- cat /opt/chronicle-data/server-id
  ```

The chart keeps the ID in its ConfigMap and mounts it read-only, so the server never generates one.

Never change `serverId` once the server has stored data, and never give the same ID to another Chronicle server that
writes to the same bucket and prefix. For this reason `serverId` cannot be set when `replicas` is greater than 1.

::: {.callout-important}
With `persistence.enabled=false` and no `serverId`, the ID is kept in an `emptyDir`, and the server gets a new ID
each time its pod is recreated.
:::

## HTTPS Configuration

Chronicle can be configured to use HTTPS for secure communication. The
`config.HTTPS` section of the configuration allows you to specify the certificate
and key files to use for HTTPS. Both `config.HTTPS.Certificate` and
`config.HTTPS.Key` are expected to be paths to files accessible by Chronicle.
The `extraSecretMounts` value can be used to mount the certificate and key files
into the Chronicle pod. Here is an example of how to do this, assuming that
the certificate and key files are stored together in a Kubernetes TLS secret:

```yaml
extraSecretMounts:
  - name: chronicle-https
    mountPath: /etc/chronicle/ssl
    secretName: chronicle-https
    items:
      - key: tls.crt
      - key: tls.key
config:
  HTTPS:
    Enabled: true
    Certificate: "/etc/chronicle/ssl/tls.crt"
    Key: "/etc/chronicle/ssl/tls.key"
```

## Storage Configuration

Chronicle can be configured to persist data to local storage, AWS S3, or both.

### Local Storage

The default configuration will save data to a persistent volume, which
is suitable if you'd like to access and analyze the data within your cluster.
The below values show the default configuration for storage:

```yaml
persistence:
  enabled: true
  accessModes:
    - ReadWriteOnce
  size: 10Gi
config:
  LocalStorage:
    Enabled: true
    Path: "/opt/chronicle-data"
```

The `persistence` section configures the persistent volume claim in the
cluster while the `config.LocalStorage` section directly applies to Chronicle's
configuration file. The persistent volume will always mount to the path specified
by `config.LocalStorage.Path` to avoid potential misconfiguration and data loss.

By default, Chronicle requests 10Gi of storage. In most cases, this amount of
storage should be sufficient for thirty days of monitoring data.

::: {.callout-important}
Users are responsible for managing the size of the persistent volume, retention
of stored data, and controlling access to the data from other pods. Consider
utilizing a dynamic volume provisioner to avoid storage-related service
interruptions.
:::

While attaching the volume to Workbench is a valid method of accessing the data,
keep in mind that some data captured by Chronicle may be considered sensitive and
should be handled with care.

#### Alternate Storage Class

Depending on the environment or cloud hosting Chronicle, many CSI drivers may
be available to use as the persistent volume's storage class. While Chronicle
only natively supports local storage or S3, CSI drivers may be used to provide
support for other storage backends such as Azure Blob Storage, Azure Files, Google
Cloud Storage, or other object storage solutions. The storage class for persistent
volumes can be set with the following value:

```yaml
persistence:
  storageClass: "alternate-storage-class"
```

Please report and performance or stability issues with alternate storage configurations
to the [issue tracker](https://github.com/rstudio/helm/issues/new?template=chronicle.md).

### S3 Storage

Chronicle can also be configured to store data in an S3 bucket. This can be
useful for controlling access to data or taking advantage of S3 features
such as lifecycle management.

```yaml
config:
  S3Storage:
    Enabled: true
    Bucket: "posit-chronicle"
    Region: "us-east-2"
```

#### Temporary disk space

With S3 storage, Chronicle downloads the files it is about to merge to `/tmp`, which is the container's ephemeral
storage. The most it needs at once is one day of hourly files for its largest dataset, when it aggregates that day.
This grows with the amount of content and the number of users in the products, how often they are scraped, and how
many product replicas send data.

The chart sets no resource requests or limits. To reserve the space, or to cap it, set `ephemeral-storage` in
`pod.resources`:

```yaml
pod:
  resources:
    requests:
      ephemeral-storage: 1Gi
    limits:
      ephemeral-storage: 1Gi
```

Kubernetes evicts a pod that goes over its limit, so leave room above what the server uses.

#### Using IAM roles for S3 access

If Chronicle is running on EKS, [IAM Roles for Service
Accounts](https://docs.aws.amazon.com/eks/latest/userguide/iam-roles-for-service-accounts.html)
can be utilized to manage the credentials needed to access S3. Once [an IAM role has been
created](https://docs.aws.amazon.com/eks/latest/userguide/create-service-account-iam-policy-and-role.html),
the role can be attached as an annotation on Chronicle's Service Account:

```yaml
serviceAccount:
  create: true
  annotations:
    eks.amazonaws.com/role-arn:  arn:aws:iam::123456789000:role/iam-role-name-here
```

There are alternatives for injecting AWS credentials into a container. As a fallback,
the S3 storage config allows specifying a profile:

```yaml
config:
  S3Storage:
    Enabled: true
    Bucket: "posit-chronicle"
    Profile: "my-aws-account"
    Region: "us-east-2"
```

#### Needed S3 Policy Permissions

The credentials Chronicle uses for S3 storage must have the following permissions enabled:

- `s3:GetObject`
- `s3:ListBucket`
- `s3:PutObject`
- `s3:DeleteObject`
- `s3:AbortMultipartUpload`

## Additional Configuration

Chronicle has additional configuration options not specifically mentioned in this
README. For additional information on administrating or using Posit Chronicle, see
the [Chronicle documentation](https://docs.posit.co/chronicle/).

For details on server configuration options, see the [advanced server configuration
reference page](https://docs.posit.co/chronicle/appendix/library/advanced-server.html).

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| commonAnnotations | object | `{}` | Common annotations to add to all resources |
| commonLabels | object | `{}` | Common labels to add to all resources |
| config.HTTPS.Certificate | string | `""` | Path to a PEM encoded certificate file, required if `HTTPS.Enabled=true` |
| config.HTTPS.Enabled | bool | `false` | If set to true, Chronicle will use HTTPS instead of HTTP |
| config.HTTPS.Key | string | `""` | Path to a PEM encoded private key file corresponding to the specified certificate, required if `HTTPS.Enabled=true` |
| config.LocalStorage.Enabled | bool | `true` | Use `config.LocalStorage.Path` for data storage if true, use in conjunction with `persistence.enabled=true` for persistent data storage |
| config.LocalStorage.Path | string | `"/opt/chronicle-data"` | The path to use for local storage |
| config.Logging.Format | string | `"JSON"` | The log format, can be one of "JSON" or "CONSOLE" |
| config.Logging.Level | string | `"INFO"` | The log level, can be one of "DEBUG", "INFO", "WARN", or "ERROR" |
| config.Logging.Output | string | `"STDOUT"` | Specifies the output for log messages, can be one of "STDOUT", "STDERR", or a file path |
| config.Metrics.Enabled | bool | `false` | Exposes a metrics endpoint for Prometheus if true |
| config.Profiling.Enabled | bool | `false` | Exposes a pprof profiling server if true |
| config.Profiling.Port | int | `3030` | The port to use for the profiling server |
| config.S3Storage.Bucket | string | `""` | The S3 bucket to use for storage, required if `S3Storage.Enabled=true` |
| config.S3Storage.Enabled | bool | `false` | Use S3 for data storage if true |
| config.S3Storage.Endpoint | string | `""` | An optional endpoint URL for an S3-compatible service |
| config.S3Storage.Prefix | string | `""` | An optional prefix path to use when writing to the S3 bucket |
| config.S3Storage.Profile | string | `""` | An IAM Profile to use for accessing the S3 bucket, default is to read from the `AWS_PROFILE` env var |
| config.S3Storage.Region | string | `""` | Region of the S3 bucket, default is to read from the `AWS_REGION` env var |
| extraObjects | list | `[]` | Additional manifests to deploy with the chart with template value rendering |
| extraSecretMounts | list | `[]` | Additional secrets to mount to the Chronicle server pod |
| fullnameOverride | string | `""` | Override for the full name of the release |
| image.pullPolicy | string | `"IfNotPresent"` | The image pull policy |
| image.registry | string | `"ghcr.io"` | The image registry |
| image.repository | string | `"posit-dev/chronicle"` | The image repository |
| image.securityContext | object | `{"allowPrivilegeEscalation":false,"runAsNonRoot":true}` | The container-level security context    ([reference](https://kubernetes.io/docs/reference/generated/kubernetes-api/v1.32/#securitycontext-v1-core)) |
| image.sha | string | `""` | The image digest |
| image.tag | string | `""` | The image tag, defaults to the chart app version |
| nameOverride | string | `""` | Override for the name of the release |
| namespaceOverride | string | `""` | Override for the namespace of the chart deployment |
| persistence.accessModes | list | `["ReadWriteMany"]` | Persistent Volume Access Modes |
| persistence.annotations | object | `{}` | Additional annotations for the PVC |
| persistence.enabled | bool | `true` | Enable persistence using Persistent Volume Claims. The volume holds the data when    `config.LocalStorage.Enabled=true`, and the server ID when `serverId` is empty |
| persistence.finalizers | list | `["kubernetes.io/pvc-protection"]` | Finalizers for the PVC |
| persistence.labels | object | `{}` | Additional labels for the PVC |
| persistence.selectorLabels | object | `{}` | Selector to match an existing Persistent Volume for the data PVC |
| persistence.size | string | `"10Gi"` | Size of the data volume |
| persistence.storageClassName | string | `""` | Persistent Volume Storage Class, defaults to the default Storage Class for the cluster |
| pod.affinity | object | `{}` | A map used verbatim as the pod "affinity" definition |
| pod.annotations | object | `{}` | Additional annotations for pods |
| pod.args | list | `[]` | The arguments to pass to the command, defaults to the image `CMD` values |
| pod.command | list | `[]` | The command to run in the Chronicle server container, defaults to the image `ENTRYPOINT` value |
| pod.env | list | `[]` | Additional environment variables to set on the Chronicle server container |
| pod.labels | object | `{}` | Additional labels for pods |
| pod.nodeSelector | object | `{}` | A map used verbatim as the pod "nodeSelector" definition |
| pod.resources | object | `{}` | Defines resources for the posit-chronicle container |
| pod.securityContext | object | `{"fsGroup":1000,"fsGroupChangePolicy":"OnRootMismatch"}` | The pod-level security context    ([reference](https://kubernetes.io/docs/reference/generated/kubernetes-api/v1.32/#podsecuritycontext-v1-core)) |
| pod.terminationGracePeriodSeconds | int | `30` | The termination grace period seconds allowed for the pod before shutdown |
| pod.tolerations | list | `[]` | An array used verbatim as the pod "tolerations" definition |
| replicas | int | `1` | The number of replica pods to maintain |
| serverId | string | `""` | The server's ID, a UUID that names this server's partition of the data. When set, the chart mounts it    read-only, so the server keeps the same ID without a volume. Leave empty to have the server generate an ID on    first start. Never change it once the server has stored data. See [Server ID](#server-id) |
| service.annotations | object | `{}` | Annotations to add to the service |
| service.labels | object | `{}` | Labels to add to the service |
| service.port | int | `80` | The port to use for the REST API service |
| serviceAccount.annotations | object | `{}` | Annotations to add to the service account |
| serviceAccount.create | bool | `false` | Creates a service account for Posit Chronicle if true |
| serviceAccount.labels | object | `{}` | Labels to add to the service account |
| serviceAccount.name | string | `""` | Override for the service account name, defaults to fullname |

----------------------------------------------
Autogenerated from chart metadata using [helm-docs v1.13.1](https://github.com/norwoodj/helm-docs/releases/v1.13.1)

