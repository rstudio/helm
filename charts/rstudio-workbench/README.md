# Posit Workbench

![Version: 0.24.1](https://img.shields.io/badge/Version-0.24.1-informational?style=flat-square) ![AppVersion: 2026.11.1](https://img.shields.io/badge/AppVersion-2026.11.1-informational?style=flat-square)

#### _Official Helm chart for Posit Workbench_

Data Scientists use [Posit Workbench](https://posit.co/products/enterprise/workbench/) to analyze data and create data
products using R and Python.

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

To install the chart with the release name `my-release` at version 0.24.1:

```{.bash}
helm repo add rstudio https://helm.rstudio.com
helm upgrade --install my-release rstudio/rstudio-workbench --version=0.24.1
```

To explore other chart versions, look at:

```{.bash}
helm search repo rstudio/rstudio-workbench -l
```

## Required configuration

To function, this chart requires the following:

* A license file. See the [Licensing](#licensing) section below for more details.
* A Kubernetes [PersistentVolume](https://kubernetes.io/docs/concepts/storage/persistent-volumes/) that contains the
  home directory for users.
  * If `homeStorage.create` is set, it creates a Persistent Volume Claim (PVC) that relies on the default storage class to generate the
    PersistentVolume. Most Kubernetes environments do not have a default storage class that you can use
    with `ReadWriteMany` access mode out-of-the-box. In this case, we recommend that you:
      * Disable `homeStorage.create` and
    create your own `PersistentVolume` and `PersistentVolumeClaim`, then
      * Mount them into the container by specifying
    the `pod.volumes` and `pod.volumeMounts` parameters, or by specifying your `PersistentVolumeClaim`
    using `homeStorage.name` and `homeStorage.mount`.
  * If you cannot use a `PersistentVolume` to properly mount your users' home directories, mount your
    data in the container by using a
    regular [Kubernetes Volume](https://kubernetes.io/docs/concepts/storage/volumes/#nfs), specified in `pod.volumes`
    and `pod.volumeMounts`.
  * If you cannot use a `Volume` to mount the directories, manually mount them during container startup
    with a mechanism similar to what is described below for joining to auth domains.
  * If not using `homeStorage.create`, configure `config.serverDcf.launcher-mounts` to ensure that the correct mounts are used when users create new sessions.
* If using load balancing (by setting `replicas > 1`), you need similar storage defined for `sharedStorage` to
  store shared project configuration. However, you can also configure the product to store its shared data underneath `/home` by
  setting `config.server.rserver\.conf.server-shared-storage-path=/home/some-shared-dir`.
* A method to join the deployed `rstudio-workbench` container to your auth domain. The `posit/workbench` image ships `sssd` for legacy LDAP/Active Directory provisioning; because it must run as root, the bundled daemon starts only when `config.sssd.enabled: true` and `pod.runAsRoot: true`. Modern provisioning (SCIM / native) does not require `sssd`. See [User provisioning](#user-provisioning) for details.
  Provide `sssd` configuration in `config.sssd.conf` like so:

    ```yaml
    config:
      sssd:
        enabled: true
        conf:
          mysssd.conf:
            sssd:
              config_file_version: 2
              services: nss, pam
              domains: rstudio.com
            domain/rstudio.com:
              id_provider: ldap
              auth_provider: ldap
    ```

## Licensing

This chart supports activating the product using a *license file*.

We recommend storing a license file as a `Secret` and setting the `license.file.secret` and `license.file.secretKey` values accordingly.

First, create the secret declaratively with YAML or imperatively using the following command:

```{.bash}
kubectl create secret generic rstudio-workbench-license --from-file=licenses/rstudio-workbench.lic
```

Second, specify the following values:

```yaml
license:
  file:
    secret: rstudio-workbench-license
    secretKey: rstudio-workbench.lic
```

Alternatively, license files can be set during `helm install` with the following argument:

```{.bash}
--set-file license.file.contents=licenses/rstudio-workbench.lic
```

## Database

Workbench requires a PostgreSQL database when running in Kubernetes. You must configure a [valid connection URI and a password](https://docs.posit.co/ide/server-pro/database/configuration.html#postgresql) for the product to function correctly. The `database.conf` values may be defined in either `config.database.conf` or `config.secret.database.conf`. The former permits using a `database.conf` file as an existing Kubernetes `Secret`. The latter will automatically create a Kubernetes `Secret` for `database.conf` based on the defined values. In either method of defining database configuration details in the `values.yaml` file, it is possible to include the database password in the configuration section, however, we recommend only adding the connection URI and putting the database password in a Kubernetes `Secret`, which can be [automatically set as an environment variable](#database-password).

### Database configuration via `config.database.conf`

You can specify your database connection details in `config.database.conf` as follows:

```yaml
config:
  database:
    conf:
      value: |
        provider=postgresql
        connection-uri=postgres://<USERNAME>@<HOST>:<PORT>/<DATABASE>?sslmode=allow
```

or you can use an existing `Secret` that contains the database configuration file:

```yaml
config:
  database:
    conf:
      existingSecret: <name-of-secret-containing-database.conf`>
```

### Database configuration via `config.secret.database.conf`

Add the following to your `values.yaml`, replacing the `connection-uri` with your database details.

```yaml
config:
  secret:
    database.conf:
      provider: "postgresql"
      connection-uri: "postgres://<USERNAME>@<HOST>:<PORT>/<DATABASE>?sslmode=allow"
```
### Database password

First, create a `Secret` declaratively with YAML or imperatively using the following command (replacing with your actual password):

```bash
kubectl create secret generic rstudio-workbench-database --from-literal=password=YOURPASSWORDHERE
```

To avoid storing the password in your shell history, use:
```bash
kubectl create secret generic rstudio-workbench-database --from-file=password=/path/to/password-file
```
the file at `/path/to/password-file` should contain only the password.

Second, specify the following in your `values.yaml`:

```yaml
pod:
  env:
    - name: WORKBENCH_POSTGRES_PASSWORD
      valueFrom:
        secretKeyRef:
          name: rstudio-workbench-database
          key: password
```

Alternatively, database passwords may be set during `helm install` with the following argument:

`--set config.secret.'database\.conf'.password="<YOUR_PASSWORD_HERE>"`

## Upgrade guidance

### 0.20.0

- Chart version 0.20.0 switches default images from `rstudio/` to the `posit/` namespace on Docker Hub (also available at `ghcr.io/posit-dev/`). See the [migration guide](https://docs.posit.co/helm/docs/migrating-to-posit-images.html) for details.
- Image tag format changed from `{tagPrefix}{appVersion}` to `{appVersion}-{os}`. The chart will fail with a clear error if you have `image.tagPrefix` or `session.image.tagPrefix` set.
- Session image tag is now constructed from `session.image.rVersion`, `session.image.pythonVersion`, and `session.image.os` (format: `R{rVersion}-python{pythonVersion}-{os}`).

## Session images

By default, session pods use the `posit/workbench-session` image (also available
at `ghcr.io/posit-dev/workbench-session`) with an init container
(`posit/workbench-session-init`) that delivers Workbench session components at
pod startup.

The session image tag is constructed from three values: `session.image.rVersion`,
`session.image.pythonVersion`, and `session.image.os`. Override
`session.image.tag` to bypass this construction entirely.

### Upgrading from 0.11.x

If you use default values, no action is needed. If you customized session images:

- Replace `session.image.tagPrefix` with `session.image.os`, `session.image.rVersion`, and `session.image.pythonVersion`
- Replace `session.image.repository: rstudio/workbench-session` with `posit/workbench-session`
- If you pinned `session.image.tag` to an old-format string (e.g., `ubuntu2204-r4.5.2_4.4.3-py3.13.9_3.12.11`), verify that tag exists in the `posit/workbench-session` repository or update to the new format

For platform-level upgrade steps, see the [Posit Workbench administrator guide](https://docs.posit.co/ide/server-pro/).

### All-in-one image

To use the `r-session-complete` image (which packages all components into a
single image), disable session components and change the session image:

```yaml
session:
  image:
    repository: "rstudio/r-session-complete"
components:
  enabled: false
```

### Positron

Positron IDE is available by default. The `workbench-session-init` container
delivers a bundled Positron version alongside other session components.

To upgrade Positron independently of a Workbench release, set a version under
`components.positron`:

```yaml
components:
  positron:
    version: "2026.03.0"
```

This attaches a separate init container that delivers the specified Positron
version and its documentation, overriding the bundled version.

Changing `components.positron.version` updates the init container spec on the
Workbench pod and triggers a pod rollout. This is not a zero-downtime,
session-only operation.

## Labels

Some clusters require labels on workloads, for example to track cost or ownership.
Each kind of resource gets its labels from its own value:

| Resource | Labels value |
|---|---|
| Workbench Deployment | `deployment.labels` |
| Workbench server pods | `pod.labels` |
| Session Jobs | `launcher.templateValues.job.labels` |
| Session pods | `launcher.templateValues.pod.labels` |
| Session Services | `launcher.templateValues.service.labels` |

To use the same labels in several places, write them once with a YAML anchor (`&`), then reuse them with an alias (`*`).
For example:

```yaml
deployment:
  labels: &labels
    costcenter: "1234"
    team: data
pod:
  labels: *labels
launcher:
  templateValues:
    job:
      labels: *labels
    pod:
      labels: *labels
    service:
      labels: *labels
```

gives:

```text
Resource                    costcenter   team
--------------------------  ----------   ----
Workbench Deployment        1234         data
Workbench server pods       1234         data
Session Jobs                1234         data
Session pods                1234         data
Session Services            1234         data
```

- Quote every value, for example `costcenter: "1234"`. If a number, `true` or `false`, or a word like `yes` is not quoted, Kubernetes rejects the Deployment with an error like `json: cannot unmarshal number into Go struct field ObjectMeta.metadata.labels of type string`.
- On the command line, use `--set-string` instead of `--set`. In Argo CD, set `forceString: true` on the Helm parameter.
- For an empty value, use `""`, not a key with nothing after it. Depending on the Helm version, an empty key is either removed or rendered as `null`.
- Changing `deployment.labels` does not restart pods. Changing `pod.labels` restarts the server pods.
- Session labels need `launcher.useTemplates: true` (the default). They do not apply to sessions on additional Launcher clusters ([#942](https://github.com/rstudio/helm/issues/942)).

## General principles

- In most places, we opt to pass Helm values directly into ConfigMaps. We automatically translate these into the
  valid `.ini` or `.dcf` file formats required by Workbench.
  - Those configuration files and their mount locations are covered in the [Configuration files](#configuration-files) section below.
- If you need to modify the jobs (sessions) launched by Workbench, use `launcher.templateValues` as described in the [Launcher Templates](#launcher-templates) section below.
- The prestart scripts for Workbench and Posit Job Launcher are highly customized to get the service account information off of the Workbench pod for use in launching jobs.

## Configuration files

These configuration values all take the form of usual Helm values
so you can set the database password with something like:

```{.bash}
... --set config.secret.database\.conf.password=mypassword ...
```

The files are converted into configuration files in the necessary format via go-templating. If you want to "in-line" a config file or mount it verbatim, you can use a pattern like:

```yaml
config:
  server:
    rserver.conf: |
      verbatim-file=format
```

The names of files are dynamically used, so you can add new files as needed. Beware that some files have default values,
so moving them can have adverse effects. Also, if you use a different mounting paradigm, you need to change
the `XDG_CONFIG_DIRS` environment variable.

### How values become `.ini` files

The recommended form depends on the file:

| File | Write it as | Why |
|---|---|---|
| `profiles`, `launcher.*.profiles.conf` | a list | when several sections match a user, their order can decide which one applies |
| `launcher.*.resources.conf` | a list | resource profiles are listed in order, and the first is pre-selected |
| `repos.conf` | a list | the order of the entries is the order of R's repositories |
| Any other `.ini` file (`rserver.conf`, `launcher.conf`, `rsession.conf`, …) | a map | order doesn't matter, so the chart sorts it |
| Files that aren't `.ini` (`r-versions`, `notifications.conf`, `*.json`) | a string | the chart can only render `.ini` from a map or list |

In `config.server`, `config.session` and `config.profiles`, only the order-sensitive files in the first three rows can
be written as a list as a whole; any other file written as a list fails with an error. A string works for any file,
and is used as-is.

**A map** renders sections and options sorted by name:

```yaml
rsession.conf:
  session-timeout-minutes: 60
  session-save-action-default: "no"
```

**A list** of single-key maps renders its entries in the order written; each one renders exactly as it would in a map:

```yaml
profiles:
  - "*":
      session-limit: 2
  - "@analysts":
      session-limit: 5
```

**A string** is used as the whole file, as-is. It's useful for pasting an existing file:

```yaml
profiles: |
  [*]
  session-limit=2

  [@analysts]
  session-limit=5
```

In a map, an entry whose value is a map is a `[section]`; any other value is a `key=value` line. Options within a
section are always sorted.

A list as a value is written according to where it appears:

| Where | List of plain values | List of maps |
|---|---|---|
| Top level of a file | the key is repeated, once per value | the section is repeated, once per map |
| Inside a section | comma-separated: `key=a,b` | not allowed |

For example, a top-level list repeats `www-allow-origin` in `rserver.conf`, which is how Workbench reads options that
take several values, and a list of maps gives `launcher.conf` one `[cluster]` section per cluster:

```yaml
config:
  server:
    rserver.conf:
      www-allow-origin:
        - one.example.com
        - two.example.com
    launcher.conf:
      cluster:
        - name: Kubernetes
          type: Kubernetes
        - name: Local
          type: Local
```

```ini
# rserver.conf
www-allow-origin=one.example.com
www-allow-origin=two.example.com

# launcher.conf
[cluster]
name=Kubernetes
type=Kubernetes

[cluster]
name=Local
type=Local

[server]
...
```

The `Local` cluster here only shows how sections repeat. On Kubernetes we discourage the Local launcher: it runs
sessions inside the Workbench pod, where they compete with Workbench for CPU and memory.

#### Lists replace, maps merge

Helm merges maps key by key, both into the chart's defaults and across several values files
(`-f base.yaml -f prod.yaml`). A list replaces the earlier value as a whole. This matters in two places:

- **Chart defaults.** `config.session.repos.conf` is a list in `values.yaml`, so setting it replaces the default
  instead of adding to it. The chart doesn't fill in what you leave out: it fails if `repos.conf` has no `CRAN`
  entry. The default `cluster` of `config.server.launcher.conf` is a map, so a `cluster` map is merged with it, and
  a list of clusters replaces it. Helm prints `cannot overwrite table with non table` for that list, which is
  harmless.
- **Several values files.** Once a file is a list, a later values file can't change just one section: it has to
  repeat the whole file. Keep each order-sensitive file in one values file, or write it as a map if you rely on
  overriding single sections, as long as the sorted order gives the result you want.

#### Order-sensitive files

The order-sensitive files (`profiles`, `launcher.*.profiles.conf`, `launcher.*.resources.conf` and `repos.conf`) still
accept a map, which renders sorted by name, but the chart prints a warning after install.

- Session Configuration
  - These configuration files are mounted into the server and
    are mounted into the session pods.
  - `repos.conf`, `rsession.conf`, `notifications.conf`, `r-versions`, `rstudio-prefs.json`
  - Located in: <br>`config.session.<< name of file >>` Helm values
  - Rendered as `.ini` files. Write files in other formats, such as `notifications.conf` (DCF),
    `r-versions` (DCF) and `rstudio-prefs.json`, as strings.
  - Mounted at:<br> `/mnt/session-configmap/rstudio/`
- Session Secret Configuration:
  - These configuration files are mounted into the server and session pods.
  - `odbc.ini` and other similar shared secrets.
  - Located in: <br>`config.sessionSecret.<< name of file>>` Helm values
  - Mounted at:<br> `/mnt/session-secret/`
- Secret Configuration:
  - These configuration files are mounted into the server with more restrictive permissions (0600).
  - `database.conf`, `openid-client-secret`, `databricks.conf`
  - Located in: <br>`config.secret.<< name of file >>` Helm values
  - Mounted at:<br> `/mnt/secret-configmap/rstudio/`
- Server Configuration:
  - These configuration files are mounted into the server (.ini file format).
  - `rserver.conf`, `launcher.conf`, `jupyter.conf`, `logging.conf`
  - Located at:<br> `config.server.<< name of file >>` Helm values
  - Mounted at:<br> `/mnt/configmap/rstudio/`
- Server DCF Configuration:
  - These configuration files are mounted into the server (.dcf file format).
  - `launcher-mounts`, `launcher-env`
  - Located at:<br> `config.serverDcf.<< name of file >>` Helm values
  - Included at:<br> `/mnt/configmap/rstudio/`
- Profiles Configuration:
  - These configuration files are mounted into the server (.ini file format).
  - `launcher.kubernetes.profiles.conf`
  - They are located at `config.profiles.<< name of file >>` Helm values
  - Included at:<br> `/mnt/configmap/rstudio/`
  - See the [Profiles](#rstudio-profiles) section below for more information.
- Prestart:
  - This is provided by the Helm chart in a configmap.
  - It is mounted into the pod at `/scripts/`.
  - `prestart-workbench.bash` is used to start workbench.
  - `prestart-launcher.bash` is used to start launcher.
- SSSD Configuration:
  - These configuration files configure the bundled `sssd` daemon (legacy LDAP/AD provisioning), which is started only when `config.sssd.enabled=true`.
  - Located at:<br> `config.sssd.conf.<< name of file >>` Helm values. The deprecated `config.userProvisioning` is still read when `config.sssd.conf` is unset.
  - Mounted onto:<br> `/etc/sssd/conf.d/` with `0600` permissions by default.
- Custom Startup Configuration:
  - `supervisord` service / unit definition `.conf` files.
  - Use the `.ini` file format by default.
  - Mounted at:<br> `/startup/custom`
  - As with all configuration files above, you can override with a verbatim string if desired:
  - Located at:<br> `config.startupCustom.<< name of file >>` Helm values:
    ```yaml
    config:
      startupCustom:
        myfile.conf: |
          file-used-verbatim
    ```
- PAM configuration:
  - `pam` configuration files.
  - Located at:<br> `config.pam.<< name of file >>` Helm values
  - Mounted verbatim as individual files (using `subPath` mounts) at:<br> `/etc/pam.d/<< name of file >>`

#### Python repositories

pip can be configured with `config.session.pip.conf`:

  ```yaml
  config:
    session:
      pip.conf:
        "global":
          index-url: https://packagemanager.posit.co/pypi/latest/simple
          trusted-host: packagemanager.posit.co
  ```

#### R repositories

R package repositories can be configured with `config.session.repos.conf`. Write it as a list to control the order
of the repositories:

```yaml
config:
  session:
    repos.conf:
      - CRAN: https://packagemanager.posit.co/cran/__linux__/noble/latest
      - Internal: https://packages.example.com/internal
```

The default in `values.yaml` is a list with one entry,
`CRAN: https://packagemanager.posit.co/cran/__linux__/noble/latest`. Setting `repos.conf` replaces that default
instead of adding to it, so list every repository you want, including `CRAN`:

- Workbench ignores a `repos.conf` without a `CRAN` entry, so the chart fails if a list or a map has none.
- A map still works, but its entries are sorted by name, and Helm prints `Ignoring non-table value` because the map
  replaces a list default.
- A string is used as the whole file, as-is.
- Set `repos.conf: null` to omit the file.

For more information about configuring CRAN repositories in Workbench, see the [Posit Workbench Administrator Guide's - Package Installation > CRAN repositories](https://docs.posit.co/ide/server-pro/rstudio_pro_sessions/package_installation.html#cran-repositories) section.

#### R versions

Extra R installations can be listed in `r-versions`. Both the Workbench server and the sessions read this file: a
Kubernetes session rescans its own container for R, and finds `r-versions` through `XDG_CONFIG_DIRS`, where only
`/mnt/session-configmap` is mounted. So it goes in `config.session`. It isn't an `.ini` file, so write it as a string:

```yaml
config:
  session:
    r-versions: |
      Path: /opt/R/4.4.1
      Label: Latest

      Path: /opt/R/4.0.2
      Label: Old
```

Every R path listed must exist in both the Workbench image and the session images.

#### Admin notifications

`notifications.conf` is read by sessions, so it stays in `config.session`, but it isn't an `.ini` file. Write it as a
string:

```yaml
config:
  session:
    notifications.conf: |
      StartTime: 2026-06-01 10:30:00 -05:00
      EndTime: 2026-06-05
      Message: Workbench will be down for maintenance on June 5.

      EndTime: 2026-07-05
      Message: Each notification is separated by one blank line.
```

## User provisioning

Provisioning users in Workbench containers is challenging. Session images create users automatically (with
consistent UIDs / GIDs). However, creating users in the Workbench containers is a responsibility that falls to the
administrator.

Posit Workbench's native user provisioning (SCIM / just-in-time) is the recommended approach and does not require SSSD.
`sssd` is the legacy approach: the [latest Workbench container](https://github.com/rstudio/rstudio-docker-products/tree/main/workbench#user-provisioning)
includes `sssd`, but it is started only when `config.sssd.enabled=true` (which requires `pod.runAsRoot: true`; see `config.sssd` above).

The other way that this can be managed is via a lightweight startup service (runs once at startup and then sleeps forever)
or a polling service (checks at regular intervals). Either can be written easily in `bash` or another programming language.

However, it is important to use caution for the following:

- UID / GID consistency:
  - Linux usernames and their matching to UID/GID must be consistent across all nodes and across time.
  - Failing can cause security issues and access by some users to access view they should not be allowed to see.
- Usernames cannot have `@`.
  - The `@` sign (often used in emails with SSO) is a problem for Workbench because some operating systems disallow `@` signs in linux usernames.
- `supervisord` is configured by default to exit if any of its child processes exit.
  - If you use `config.startupCustom` to configure a user management service, be careful that it does not exit unnecessarily.

We do not provide such a service out-of-the box because we intend for Workbench to solve this problem in a
future release. Please contact your account representative if you have feedback or questions about this
workflow.

### PAM

When starting sessions on Workbench, PAM configuration is often very important, even if PAM is not being used as
an authentication mechanism. The Workbench Helm chart allows creating custom PAM files via the `config.pam`
values section.

Each key under `config.pam` becomes a PAM configuration file, and is mounted into `/etc/pam.d/` in the container. For
example:

```yaml
config:
  pam:
    rstudio: |
      # the rstudio PAM config file
      # will be used verbatim
    rstudio-session: |
      # the rstudio-session PAM config file
      # will be used verbatim
```

## RStudio profiles

Profiles are used to define product behavior (in `.ini` file format) based on user and group membership.

Sections define whether a set of configurations is applied to a user's jobs based on the following criteria:

- If section header is `[*]`, it applies to all users.
- If a user's username is `myusername`, the section `[myusername]` applies to them.
- If a user is in the `allusers` group, then the section `[@allusers]` applies to them

The product reads configuration from top to bottom and "last-in-wins" for a given configuration value.

### `/etc/rstudio/profiles`

The `/etc/rstudio/profiles` file enables you to tailor the behavior of sessions on a per-user or per-group basis. See the [Posit Workbench Administrator Guide - User and Group Profiles](https://docs.posit.co/ide/server-pro/rstudio_pro_sessions/user_and_group_profiles.html) page for more information.

On Kubernetes, use this file for options such as `session-limit`, `session-timeout-minutes`, `r-version` and
`session-env`. Set CPU and memory limits in
[`launcher.kubernetes.profiles.conf`](#etcrstudiolauncherkubernetesprofilesconf) instead, so Kubernetes applies them
to the session pod.

In the `values.yaml`, define the content of `/etc/rstudio/profiles` in `config.server.profiles`. When several sections
match a user, their order can decide which one applies, so write it as a list to keep the order you wrote. For
example:

```yaml
config:
  server:
    profiles:
      - "*":
          session-limit: 2
          session-timeout-minutes: 60
      - "@analysts":
          session-limit: 5
      - "12345":
          session-limit: 1
```

Becomes:

_/etc/rstudio/profiles_

```ini
[*]
session-limit=2
session-timeout-minutes=60

[@analysts]
session-limit=5

[12345]
session-limit=1
```

### `/etc/rstudio/launcher.kubernetes.profiles.conf`

The `/etc/rstudio/launcher.kubernetes.profiles.conf` contains the configuration of resource limits by user and group when using the Kubernetes Launcher Plugin. In the `values.yaml`, define the content of `/etc/rstudio/launcher.kubernetes.profiles.conf` in `config.profiles.launcher.kubernetes.profiles.conf`. Like `/etc/rstudio/profiles`, write it as a list so the sections keep their order.

The chart adds to the `[*]` section:

- The session image settings (`default-container-image`, `container-images`, `allow-unknown-images`). Your own values
  for these win.
- When `launcher.useTemplates=false`, the chart's default `job-json-overrides`. The `job-json-overrides` of `[*]` are
  also added in front of the `job-json-overrides` of every other section that has its own.

If your list has a `[*]` entry, these are merged into it; otherwise a `[*]` section is added at the top. Because the
chart reads and changes `[*]`, it may appear only once in a `config.profiles` file.

For example:

```yaml
config:
  profiles:
    launcher.kubernetes.profiles.conf:
      - "*":
          max-cpus: 2
      - "@gpu-users":
          container-images:
            - gpu-image:1
            - gpu-image:2
          max-cpus: 8
```

Becomes:

_/etc/rstudio/launcher.kubernetes.profiles.conf_

```ini
[*]
allow-unknown-images=1
container-images=<session image>
default-container-image=<session image>
max-cpus=2

[@gpu-users]
container-images=gpu-image:1,gpu-image:2
max-cpus=8
```

Only `job-json-overrides` are carried from `[*]` into other sections; other options are not. Workbench itself applies
`[*]` to every user.

## Launcher Templates

If you want to customize the launcher job templates, use the `launcher.templateValues` section of the `values.yaml` file. These values are then used within session templates.

For example, if you want to add a container image registry credentials secret to allow session images to authenticate to a container registry, you can do so with the following:

```yaml
launcher:
  templateValues:
    pod:
      imagePullSecrets:
      - name: private-registry-creds
```

For example, if you want to add a toleration to each session, you can do so with the following:

```yaml
launcher:
  templateValues:
    pod:
      tolerations:
        - key: "posit-sessions"
          operator: "Exists"
          effect: "NoSchedule"
```

## Chronicle

Starting with Workbench 2026.06, Chronicle is built into Workbench and can be enabled by setting the following values.
Note that Workbench will not start if `chronicle-enabled` is set without `metrics-enabled`.

```yaml
config:
  server:
    rserver.conf:
      chronicle-enabled: 1
      metrics-enabled: 1
```

### Sending to a Chronicle server

By default, an enabled Chronicle runs as an agent: it collects Workbench's data and sends it to a separate Chronicle
server, which stores it. Deploy that server with the [posit-chronicle](https://github.com/rstudio/helm/tree/main/charts/posit-chronicle) chart. One server takes the data from every
product, so the product pods need no access to the storage.

Workbench requires `metrics-enabled: 1` to start Chronicle. To include login and session events, enable OpenTelemetry
log export and point it at the agent in the same pod. Log export requires the Monitoring license feature.

::: {.callout-warning}
Without OpenTelemetry log export, Chronicle is not collecting certain data: Workbench's events are missing from what it
stores, and what is not collected is lost. The chart leaves log export off by default, and warns in its install notes
when Chronicle is enabled without it.
:::

```yaml
config:
  server:
    rserver.conf:
      chronicle-enabled: 1
      metrics-enabled: 1
      otel-enabled: 1
      otel-logs-enabled: 1
      otel-logs-endpoint: http://127.0.0.1:5959/v1/logs
```

The chart sends to `http://posit-chronicle.<namespace>.svc.cluster.local`. That is the server's Service when the
`posit-chronicle` chart is installed as a release named `posit-chronicle` in the same namespace as Workbench. For a
server with another name or in another namespace, set its address:

```yaml
chronicle:
  remoteServer:
    address: http://my-release-posit-chronicle.other-namespace.svc.cluster.local
```

This needs Workbench 2026.11 or later.

To have the Chronicle in the Workbench pod store the data itself, set `chronicle.remoteServer.enabled: false`, and
see the next section for where the data goes:

```yaml
chronicle:
  remoteServer:
    enabled: false
```

### Chronicle storage

With `chronicle.remoteServer.enabled: false`, Chronicle writes its data under Workbench's shared-storage path
(`<server-shared-storage-path>/chronicle`, which defaults to `/var/lib/rstudio-server/shared-storage/chronicle`).
To persist that data across pod restarts, back it with a PersistentVolumeClaim using `sharedStorage`, which this
chart mounts at `/var/lib/rstudio-server` by default:

```yaml
sharedStorage:
  create: true

config:
  server:
    rserver.conf:
      chronicle-enabled: 1
      metrics-enabled: 1
```

Without persistent `sharedStorage`, Chronicle's data lives on the pod's ephemeral filesystem and is lost on
restart. To store Chronicle's data at a different location instead, set `chronicle-storage-location`:

```yaml
config:
  server:
    rserver.conf:
      chronicle-storage-location: /path/to/chronicle/data
```

Workbench does not expose an S3 storage option as an `rserver.conf` key; use `chronicle.localConfig` for S3
storage instead, as described in [Chronicle settings not exposed by Workbench](#chronicle-settings-not-exposed-by-workbench).

To also have Chronicle collect user information, the admin-level Workbench API must be enabled by additionally
setting `workbench-api-admin-enabled`:

```yaml
config:
  server:
    rserver.conf:
      chronicle-enabled: 1
      metrics-enabled: 1
      workbench-api-admin-enabled: 1
```

For more information on running Chronicle within Workbench, see the [Workbench Chronicle documentation](https://docs.posit.co/ide/server-pro/admin/auditing_and_monitoring/chronicle.html).

### Chronicle settings not exposed by Workbench

Workbench rewrites Chronicle's configuration file on every start, so it cannot be edited
directly. Use `chronicle.localConfig` for anything Workbench does not expose as an
`rserver.conf` key. Chronicle applies it after the configuration Workbench generated, so any key
set here takes precedence.

Keys are Chronicle's own sections and properties, not `rserver.conf` keys — see the [Chronicle
configuration
reference](https://docs.posit.co/chronicle/appendix/library/advanced-configuration.html).

```yaml
config:
  server:
    rserver.conf:
      chronicle-enabled: 1
      metrics-enabled: 1

chronicle:
  remoteServer:
    enabled: false
  localConfig:
    LocalStorage:
      Enabled: false
    S3Storage:
      Enabled: true
      Bucket: my-chronicle-bucket
      Region: us-east-2
```

Chronicle reads AWS credentials from the environment first, so grant the pod bucket access
however the cluster normally does it.

::: {.callout-warning}
Chronicle refuses to start on a property it does not recognize. Check every property exists in
the Chronicle version bundled with the Workbench you are deploying.
:::

### Deprecated Chronicle Agent

::: {.callout-warning}
**Deprecated**: The sidecar support for Chronicle in this helm chart is deprecated and will be removed in a future release.
Use the `config` options described above to enable Chronicle.
:::

This chart supports use of a sidecar [Chronicle agent](https://docs.posit.co/chronicle/) to report data to a Chronicle server. The agent can be enabled
by setting `chronicleAgent.enabled=true`.

By default, the chart will attempt to lookup an existing Chronicle server deployed in the release namespace. The
searched namespace can be changed setting by `chronicleAgent.serverNamespace`. If a server exists, it will set the
Chronicle agent's server value to the server's service name and will use an agent version to match the server version.
This auto-discovery behavior can be disabled by setting `chronicleAgent.autoDiscovery=false`.

To set the server address and/or version manually, set the following values:
```yaml
chronicleAgent:
  enabled: true
  serverAddress: <server-address>
  image:
    tag: <agent-version>
```

If preferred, the Chronicle agent can be directly defined as a sidecar container using either `initContainers`
(recommended) or `sidecar` values. Below is an example of directly defining the Chronicle agent as a native sidecar
container using `initContainers`:
```yaml
initContainers:
  - name: chronicle-agent
    restartPolicy: Always
    image: ghcr.io/rstudio/chronicle-agent:<agent-version>
    env:
      - name: CHRONICLE_SERVER_ADDRESS
        value: "http://<address>"
```

For more information on Posit Chronicle, see the [Chronicle documentation](https://docs.posit.co/chronicle/).

#### Chronicle Workbench API Key

::: {.callout-warning}
**Deprecated**: The sidecar support for Chronicle in this helm chart is deprecated and will be removed in a future release.
:::

> [!WARNING]
> The Workbench API is currently in preview. See
> [the Workbench documentation](https://docs.posit.co/ide/server-pro/admin/workbench_api/workbench_api.html) for more
> information.

The Chronicle agent can be configured to scrape the Workbench API for additional data. To do this, you must
provide the Chronicle agent with a Workbench API key. This can be done by setting `chronicleAgent.workbenchApiKey`:
```yaml
chronicleAgent:
  enabled: true
  workbenchApiKey:
    valueFrom:
      secretKeyRef:
        name: <secret-name>
        key: <key-name>
```

For additional information on enabling the API and generating API keys, see
[the Workbench documentation](https://docs.posit.co/ide/server-pro/admin/workbench_api/workbench_api.html).

## Using existing secrets

This chart supports referencing existing Kubernetes Secrets for sensitive configuration values.

**Note**: For database configuration, see the [Database](#database) section above for usage of `config.database.conf.existingSecret`.

### Using existing secrets for `launcher.pem` and `secureCookieKey`

Instead of having the chart generate and manage `launcher.pem` and `secureCookieKey`, you can reference existing Kubernetes Secrets:

```yaml
launcherPem:
  existingSecret: my-launcher-pem-secret  # Secret must have key: launcher.pem

secureCookieKey:
  existingSecret: my-cookie-key-secret    # Secret must have key: secure-cookie-key
```

When using `existingSecret`, the chart will **not** template these values into the chart-managed secret, avoiding duplication and ensuring the external secret is the single source of truth.

### Using existing secrets for arbitrary configurations

For other secret configuration files (like `openid-client-secret`), use `config.existingSecrets`:

```yaml
config:
  existingSecrets:
    - name: my-secret-name
      items:
        - key: openid-client-secret
          path: openid-client-secret
```

All files specified in `config.existingSecrets` are mounted to `/mnt/secret-configmap/rstudio/` with `0600` permissions, alongside any files defined in `config.secret`.

**Note**: `config.existingSecrets` and `config.secret` work together - you can use both simultaneously. Use `config.secret` for inline values and `config.existingSecrets` for externally managed secrets.

## Sealed secrets

This chart supports the use of [Sealed Secrets](https://github.com/bitnami-labs/sealed-secrets) to allow for storing secrets in SCM and to ensure secrets are never leaked via Helm. The target cluster must include a `SealedSecret` controller as the controller is responsible for converting a `SealedSecret` to a `Secret`.

To activate the use of `SealedSecret` templates instead of `Secret` templates in the chart, set `sealedSecret.enabled=true` and ensure the following values are all encrypted (the chart does not support mixing encrypted values with unencrypted values):

- `config.secret`
- `config.sessionSecret`
- `config.sssd.conf` (or the deprecated `config.userProvisioning`)
- `launcherPem`
- `secureCookieKey` (or `global.secureCookieKey`)

Use of [Sealed secrets](https://github.com/bitnami-labs/sealed-secrets) disables the chart's auto-generation and reuse capabilities for `launcherPem` and `secureCookieKey`. `launcherPem` is an RSA private key, which can be generated via an RSA tool such as Helm's [`genPrivateKey`](https://helm.sh/docs/chart_template_guide/function_list/#genprivatekey) function. `secureCookieKey` is typically a UUID, which can be generated via a UUID generator such as Helm's [`uuidv4`](https://helm.sh/docs/chart_template_guide/function_list/#uuid-functions) function.

When combining `sealedSecret.enabled=true` with rootless mode (`pod.runAsRoot=false`), you **must** explicitly provide `secureCookieKey` (value or existingSecret, local or global). In rootless mode the launcher reads `/mnt/secret-configmap/rstudio/secure-cookie-key`, so the key cannot be omitted.

## Gateway API

This chart can optionally create Kubernetes [Gateway API](https://gateway-api.sigs.k8s.io/) `HTTPRoute` resources that point at the chart `Service`. This is controlled with `gatewayApi.enabled` and is **independent** of the built-in `Ingress` (`ingress.enabled`); you may enable one, both, or neither.

**Prerequisites:** Install the Gateway API CRDs in your cluster and provision a `Gateway` (and `GatewayClass`) appropriate for your ingress controller. This chart does not create a `Gateway` resource; set `gatewayApi.parentRefs` to attach each `HTTPRoute` to your existing `Gateway`.

**TLS:** Termination is typically configured on the `Gateway` listener or by your controller, not on `HTTPRoute`. This chart does not mirror `ingress.tls` onto Gateway API resources.

**Cross-namespace parents:** If the `Gateway` lives in another namespace, its listeners must allow routes from the release namespace. Set `allowedRoutes.namespaces` on each listener to `from: All` or `from: Selector`. The default is `Same`. You do not need a `ReferenceGrant` for this.

Example:

```yaml
gatewayApi:
  enabled: true
  parentRefs:
    - name: contour
      namespace: projectcontour
      kind: Gateway
      group: gateway.networking.k8s.io
      sectionName: https # the name of your Gateway's HTTPS listener
  hosts:
    - host: workbench.example.com
      paths:
        - path: /
          pathType: Prefix
```

Set `sectionName` to the name of the TLS listener on your `Gateway`. If you omit it, the route attaches to every listener that matches, which can include a plain HTTP listener.

Path entries use the same shape as `ingress.hosts` paths: a string or an object with `path` and optional `pathType` (`Prefix`, `Exact`, or `RegularExpression`). The chart does not accept the Ingress `pathType` `ImplementationSpecific`, because Gateway API has no equivalent. If you copy values from `ingress.hosts`, change that `pathType` to `Prefix` or `Exact`, or the render fails. Each `gatewayApi.hosts` entry becomes one `HTTPRoute`. The backend uses `service.port`, which must be numeric for the Gateway API `backendRef`.

**Examples:** See [Configuring Posit Workbench with Gateway API](https://docs.posit.co/helm/examples/workbench/ingress/gateway-api.html) for example `gatewayApi` values. The kgateway policies that Posit products need are in [Configuring kgateway policies for Posit products](https://docs.posit.co/helm/examples/workbench/ingress/kgateway-policies.html).

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| affinity | object | `{}` | A map used verbatim as the pod's "affinity" definition |
| args | list | the image's built-in arguments | args is the pod container's run arguments. When unset, the container's default arguments are used. |
| chronicle.localConfig | object | `{}` | Overrides for the bundled Chronicle, rendered as a `chronicle-local.gcfg` and applied    after the configuration Workbench generates. Keys are Chronicle's own `.gcfg` sections and    properties    ([reference](https://docs.posit.co/chronicle/appendix/library/advanced-configuration.html)).    Use it for anything Workbench does not expose as an `rserver.conf` key, such as S3 storage. |
| chronicle.remoteServer.address | string | `""` | Address of the Chronicle server. Defaults to `http://posit-chronicle.<namespace>.svc.cluster.local`, the    Service of a `posit-chronicle` release named `posit-chronicle` in this release's namespace |
| chronicle.remoteServer.enabled | bool | `true` | When Chronicle is enabled (`chronicle-enabled` in `rserver.conf`), run it as an agent that sends what it    collects to a separate Chronicle server, deployed with the `posit-chronicle` chart, and stores nothing in    this pod. Set to `false` to have the Chronicle in this pod store the data itself |
| chronicleAgent.agentEnvironment | string | `""` | An environment tag to apply to all metrics reported by this agent    ([reference](https://docs.posit.co/chronicle/appendix/library/advanced-agent.html#environment)) |
| chronicleAgent.autoDiscovery | bool | `true` | If true, the chart will attempt to lookup the Chronicle Server address and version in the cluster |
| chronicleAgent.enabled | DEPRECATED | `false` | Creates a Chronicle agent sidecar container in the pod if true |
| chronicleAgent.env | list | `[]` | Additional environment variables to set on the Chronicle agent container `env` |
| chronicleAgent.image.imagePullPolicy | string | `"IfNotPresent"` | The pull policy for the Chronicle agent image |
| chronicleAgent.image.registry | string | `"ghcr.io"` | The Chronicle agent image registry |
| chronicleAgent.image.repository | string | `"rstudio/chronicle-agent"` | The Chronicle agent image repository |
| chronicleAgent.image.sha | string | `""` | The Chronicle agent image digest |
| chronicleAgent.image.tag | string | `"2026.01.0"` | The Chronicle agent image tag |
| chronicleAgent.resources | object | `{}` | Defines resources for the posit-chronicle-agent container |
| chronicleAgent.securityContext | object | `{"privileged":false,"runAsNonRoot":true}` | The container-level security context for the Chronicle agent container |
| chronicleAgent.serverAddress | string | `""` | Address for the Chronicle server including the protocol (ex. "http://address"), defaults to auto-discovered    Chronicle server in the given namespace or is required if `chronicleAgent.autoDiscovery=false` |
| chronicleAgent.serverNamespace | string | `""` | Namespace to search for the Chronicle server when `chronicleAgent.autoDiscovery=true`, has no effect if    `chronicleAgent.autoDiscovery=false` |
| chronicleAgent.volumeMounts | list | `[]` | Verbatim volumeMounts to attach to the Chronicle agent container |
| chronicleAgent.workbenchApiKey | object | `{"value":"","valueFrom":{}}` | A read-only administrator permissions API key generated for Workbench for the Chronicle agent to use, API keys    can only be created after Workbench has been deployed so this value may need to be filled in later if performing    an initial deployment ([reference](https://docs.posit.co/connect/user/api-keys/#api-keys-creating)) |
| chronicleAgent.workbenchApiKey.value | string | `""` | Workbench API key as a raw string to set as the `CHRONICLE_WORKBENCH_APIKEY` environment variable    (not recommended) |
| chronicleAgent.workbenchApiKey.valueFrom | object | `{}` | Workbench API key as a `valueFrom` reference (ex. a Kubernetes Secret reference) to set as the    `CHRONICLE_WORKBENCH_APIKEY` environment variable (recommended) |
| command | list | `[]` | command is the pod container's run command. When unset, the container's default command (`supervisord`) is used, which supports both root and non-root (`serviceAccountUser`) operation. |
| components | object | `{"enabled":true,"positron":{"image":{"repository":"posit/workbench-positron-init","tag":""},"version":""},"sessionInit":{"image":{"repository":"posit/workbench-session-init","tag":""}}}` | Session component delivery via init containers. When enabled (default), the chart configures rserver.conf so the launcher injects init containers into session pods at startup. Set `enabled: false` and change `session.image.repository` to `rstudio/r-session-complete` to use the classic all-in-one session image instead. |
| components.enabled | bool | `true` | Enable session component delivery via init containers. When false, no init containers are configured and session.image must be a self-contained image like r-session-complete. |
| components.positron.image.repository | string | `"posit/workbench-positron-init"` | The image repository for the Positron init container |
| components.positron.image.tag | string | `""` | A tag override for the Positron init container image. Defaults to the positron version |
| components.positron.version | string | `""` | A Positron version to enable the Positron init container for session pods. When set, configures rserver.conf with the Positron init container settings and attaches a Positron init container to the Workbench server pod. |
| components.sessionInit.image.repository | string | `"posit/workbench-session-init"` | The repository for the session init container image |
| components.sessionInit.image.tag | string | `""` | A tag override for the session init container. Default tag is the chart appVersion (or versionOverride) |
| config.database | object | `{"conf":{"existingSecret":"","value":""}}` | a map of database connection config files. Mounted to `/mnt/secret-configmap/rstudio/database.conf` with 0600 permissions |
| config.database.conf.existingSecret | string | `""` | Secret for database connection config. Will take precedence over `config.database.conf.value`.  Key: 'database.conf' |
| config.database.conf.value | string | `""` | Database connection config. Will only be used if `config.database.conf.existingSecret` is not set. |
| config.defaultMode.jobJsonOverrides | int | 0644 | default mode for jobJsonOverrides config |
| config.defaultMode.pam | int | 0644 | default mode for pam scripts |
| config.defaultMode.prestart | int | 0755 | default mode for prestart config |
| config.defaultMode.secret | int | 0600 | default mode for secrets |
| config.defaultMode.server | int | 0644 | default mode for server config |
| config.defaultMode.session | int | 0644 | default mode for session files |
| config.defaultMode.sessionSecret | int | 0420 | default mode for session secrets |
| config.defaultMode.startup | int | 0755 | default mode for startup config |
| config.defaultMode.userProvisioning | int | 0600 | default mode for userProvisioning config |
| config.existingSecrets | list | `[]` | a list of existing Kubernetes Secrets to project into `/mnt/secret-configmap/rstudio/`. Each item should have `name` (secret name) and `items` (list of keys to mount with their paths). Mounted with 0600 permissions by default. |
| config.pam | object | `{}` | a map of pam config files. Will be mounted into the container directly / per file, in order to avoid overwriting system pam files |
| config.profiles | object | `{}` | a map of server-scoped config files (akin to `config.server`), but with specific behavior that supports profiles. See README for more information. |
| config.secret | string | `nil` | a map of secret, server-scoped config files (database.conf, databricks.conf, openid-client-secret). Mounted to `/mnt/secret-configmap/rstudio/` with 0600 permissions |
| config.server | object | [RStudio Workbench Configuration Reference](https://docs.rstudio.com/ide/server-pro/rstudio_server_configuration/rstudio_server_configuration.html). See defaults with `helm show values` | a map of server config files. Mounted to `/mnt/configmap/rstudio/` |
| config.serverDcf | object | `{"launcher-mounts":[]}` | a map of server-scoped config files (akin to `config.server`), but with .dcf file formatting (i.e. `launcher-mounts`, `launcher-env`, etc.) |
| config.session | object | `{"notifications.conf":{},"repos.conf":[{"CRAN":"https://packagemanager.posit.co/cran/__linux__/noble/latest"}],"rsession.conf":{},"rstudio-prefs.json":"{}\n"}` | a map of session-scoped config files. Mounted to `/mnt/session-configmap/rstudio/` on both server and session, by default. |
| config.sessionSecret | object | `{}` | a map of secret, session-scoped config files (odbc.ini, etc.). Mounted to `/mnt/session-secret/` on both server and session, by default |
| config.sssd | object | `{"conf":{},"enabled":true}` | Bundled SSSD daemon for legacy LDAP/Active Directory user provisioning. On by default; automatically skipped when the pod runs unprivileged (`pod.runAsRoot: false`), since SSSD requires root. Modern provisioning (SCIM / native) does not require SSSD. |
| config.sssd.conf | object | `{}` | a map of sssd config files, mounted to `/etc/sssd/conf.d/` with 0600 permissions. Replaces the deprecated `config.userProvisioning`. |
| config.sssd.enabled | bool | `true` | whether to start the bundled SSSD daemon. Automatically skipped (not an error) when `pod.runAsRoot` is false. Set to `false` to disable entirely. |
| config.startupCustom | object | `{}` | a map of supervisord .conf files to define custom services. Mounted into the container at /startup/custom/ |
| config.startupUserProvisioning | object | `{}` | a map of supervisord .conf files to define user provisioning services. Mounted into the container at /startup/user-provisioning/. The bundled SSSD service is now controlled by `config.sssd.enabled`; use this only for custom provisioning daemons. |
| config.userProvisioning | object | `{}` | DEPRECATED: use `config.sssd.conf` instead. A map of sssd config files, mounted to `/etc/sssd/conf.d/` with 0600 permissions. Only applied when `config.sssd.enabled=true`. |
| dangerRegenerateAutomatedValues | bool | `false` |  |
| deployment.annotations | object | `{}` | Additional annotations to add to the rstudio-workbench deployment |
| deployment.labels | object | `{}` | Additional labels to add to the rstudio-workbench deployment. Quote numbers, for example `costcenter: "1234"` |
| diagnostics | object | `{"directory":"/var/log/rstudio","enabled":false}` | Settings for enabling server diagnostics |
| extraObjects | list | `[]` | Extra objects to deploy (value evaluated as a template) |
| fullnameOverride | string | `""` | the full name of the release (can be overridden) |
| gatewayApi | object | `{"annotations":{},"enabled":false,"hosts":[],"labels":{},"parentRefs":[]}` | Gateway API (HTTPRoute) resources. Independent of `ingress`; both may be enabled if desired. |
| gatewayApi.annotations | object | `{}` | Annotations for all HTTPRoute resources created by this chart |
| gatewayApi.hosts | list | `[]` | Same shape as `ingress.hosts`. Each entry becomes one HTTPRoute; omit or use empty `paths` to skip an entry. Unlike `ingress.hosts`, `pathType` `ImplementationSpecific` is not accepted and fails the render; use `Prefix`, `Exact`, or `RegularExpression`. |
| gatewayApi.labels | object | `{}` | Extra labels for all HTTPRoute resources created by this chart |
| gatewayApi.parentRefs | list | `[]` | parentRefs attach HTTPRoutes to an existing Gateway (or other supported parent). Required when `gatewayApi.enabled` is true. [Gateway API parent reference](https://gateway-api.sigs.k8s.io/reference/spec/#gateway.networking.k8s.io/v1.ParentReference) |
| global.secureCookieKey | object | `{"existingSecret":"","value":""}` | global.secureCookieKey takes precedence over secureCookieKey |
| global.secureCookieKey.existingSecret | string | `""` | Secret containing secureCookieKey. Will take precedence over `global.secureCookieKey.value`. Key: 'secure-cookie-key' |
| global.secureCookieKey.value | string | `""` | Will only be used if `global.secureCookieKey.existingSecret` is not set |
| homeStorage.accessModes | list | `["ReadWriteMany"]` | accessModes defined for the storage PVC (represented as YAML) |
| homeStorage.create | bool | `false` | whether to create the persistentVolumeClaim for homeStorage |
| homeStorage.mount | bool | `false` | Whether the persistentVolumeClaim should be mounted (even if not created) |
| homeStorage.name | string | `""` | The name of the pvc. By default, computes a value from the release name |
| homeStorage.path | string | `"/home"` | the path to mount the homeStorage claim within the pod |
| homeStorage.requests.storage | string | `"10Gi"` | the volume of storage to request for this persistent volume claim |
| homeStorage.selector | object | `{}` | selector for PVC definition |
| homeStorage.storageClassName | bool | `false` | storageClassName - the type of storage to use. Must allow ReadWriteMany |
| homeStorage.subPath | string | `""` | an optional subPath for the volume mount |
| homeStorage.volumeName | string | `""` | the volumeName passed along to the persistentVolumeClaim. Optional |
| image.imagePullPolicy | string | `"IfNotPresent"` | the imagePullPolicy for the main pod image |
| image.imagePullSecrets | list | `[]` | an array of kubernetes secrets for pulling the main pod image from private registries |
| image.os | string | `"ubuntu-24.04"` | The OS version for the image tag (e.g. ubuntu-24.04, ubuntu-22.04). Only used if tag is not defined |
| image.repository | string | `"posit/workbench"` | the repository to use for the main pod image |
| image.tag | string | `""` | Overrides the image tag whose default is the chart appVersion. |
| ingress.annotations | object | `{}` |  |
| ingress.enabled | bool | `false` |  |
| ingress.hosts | string | `nil` |  |
| ingress.ingressClassName | string | `""` | The ingressClassName for the ingress resource. Only used for clusters that support networking.k8s.io/v1 Ingress resources |
| ingress.tls | list | `[]` |  |
| initContainers | bool | `false` | the initContainer spec that will be used verbatim |
| jobJsonOverridesFiles | object | `{}` | jobJsonOverridesFiles is a map of maps. Each item in the map will become a file (named by the key), and the underlying object will be converted to JSON as the file's contents |
| launcher.enabled | bool | `true` | determines whether the launcher should be started in the container |
| launcher.extraTemplates | object | `{}` | extra templates to render in the template directory. |
| launcher.includeDefaultTemplates | bool | `true` | whether to include the default `job.tpl` and `service.tpl` files included with the chart |
| launcher.includeTemplateValues | bool | `true` | whether to include the templateValues rendering process |
| launcher.kubernetesHealthCheck | object | `{"enabled":true,"extraCurlArgs":["-fsSL"]}` | configuration for the "Kubernetes Health Check" that the launcher entrypoint runs at startup |
| launcher.namespace | string | `""` | allow customizing the namespace that sessions are launched into. Note RBAC and some config issues today |
| launcher.templateValues | object | `{"job":{"annotations":{},"labels":{},"ttlSecondsAfterFinished":null},"pod":{"affinity":{},"annotations":{},"command":[],"containerSecurityContext":{},"defaultSecurityContext":{},"env":[],"ephemeralStorage":{"limit":"","request":""},"extraContainers":[],"hostAliases":[],"imagePullPolicy":"","imagePullSecrets":[],"initContainerImagePullPolicy":"","initContainerResources":{},"initContainers":[],"labels":{},"nodeSelector":{},"securityContext":{},"serviceAccountName":"","suppressStdinAnnotation":false,"tolerations":[],"volumeMounts":[],"volumes":[]},"service":{"annotations":{},"labels":{},"type":"ClusterIP"}}` | values that are passed along to the launcher job rendering process as a data object (in JSON). These values are then used within session templates. |
| launcher.templateValues.pod.command | list | `[]` | command for all pods. This is really not something we should expose and will be removed once we have a better option |
| launcher.templateValues.pod.initContainerImagePullPolicy | string | `""` | imagePullPolicy for the init containers the launcher adds to session pods (e.g. session-init, positron-init). Images tagged `:daily` or `:latest` (such as the Positron preview init image) always use `Always`. Leave empty to use the Kubernetes default. |
| launcher.templateValues.pod.initContainerResources | object | `{}` | resources (requests and limits) for the init containers the launcher adds to session pods (e.g. session-init, positron-init). Set this when the namespace enforces a ResourceQuota or admission policy that requires every container to declare requests/limits. Leave empty to set no resources on these init containers. |
| launcher.templateValues.pod.suppressStdinAnnotation | bool | `false` | Set to true to suppress the `stdin` pod annotation on session pods. The annotation mirrors the full stdin payload (session environment variables) into Kubernetes pod metadata, making it visible in kubectl describe, audit logs, and monitoring tools. This can expose sensitive values such as TLS certificates. The annotation is purely informational and safe to disable. |
| launcher.useTemplates | bool | `true` | whether to render and use templates in the job launching process |
| launcherPem | object | `{"existingSecret":"","value":""}` | An inline launcher.pem key. If not provided, one will be auto-generated. See README for more details. |
| launcherPem.existingSecret | string | `""` | Existing secret containing launcherPem contents. Will take precedence over `launcherPem.value`. Key: 'launcher.pem' |
| launcherPem.value | string | `""` | An inline launcher.pem key. If not provided, one will be auto-generated. See README for more details. Will only be used if `launcherPem.existingSecret` is not set. |
| launcherPub | bool | `false` | An inline launcher.pub key to pair with launcher.pem. If `false` (the default), we will try to generate a `launcher.pub` from the provided `launcher.pem` |
| license.file | object | `{"contents":false,"mountPath":"/etc/rstudio-licensing","mountSubPath":false,"secret":false,"secretKey":"license.lic"}` | the file section is used for licensing with a license file |
| license.file.contents | bool | `false` | contents is an in-line license file, generally requiring the use of multi-line yaml notation |
| license.file.mountPath | string | `"/etc/rstudio-licensing"` | mountPath is the place the license file will be mounted into the container |
| license.file.mountSubPath | bool | `false` | It can be preferable _not_ to enable this, because then updates propagate automatically |
| license.file.secret | bool | `false` | secret is an existing secret with a license file in it |
| license.file.secretKey | string | `"license.lic"` | secretKey is the key for the secret to use for the license file |
| license.key | string | `nil` | key is the license to use |
| license.server | bool | `false` | server is the <hostname>:<port> for a license server |
| livenessProbe | object | `{"enabled":false,"failureThreshold":10,"httpGet":{"path":"/health-check","port":8787},"initialDelaySeconds":10,"periodSeconds":5,"timeoutSeconds":2}` | livenessProbe is used to configure the container's livenessProbe |
| loadBalancer.forceEnabled | bool | `false` | whether to force the loadBalancer to be enabled. Otherwise requires replicas > 1. Worth setting if you are HA but may only have one node |
| nameOverride | string | `""` | the name of the chart deployment (can be overridden) |
| nodeSelector | object | `{}` | A map used verbatim as the pod's "nodeSelector" definition |
| pod.annotations | object | `{}` | Additional annotations to add to the rstudio-workbench pods |
| pod.env | list | `[]` | env is an array of maps that is injected as-is into the "env:" component of the pod.container spec |
| pod.hostAliases | list | `[]` | Array of hostnames to supply to the main pod |
| pod.labels | object | `{}` | Additional labels to add to the rstudio-workbench pods |
| pod.lifecycle | object | `{}` | container lifecycle hooks |
| pod.port | int | `8787` | The containerPort used by the main pod container |
| pod.runAsRoot | bool | `true` | Whether the pod's containers run as the root OS user. `true` (default) preserves historical behavior: pod runs as root (`runAsUser: 0`), SSSD starts, secrets mount 0600, PAM sessions on. `false` runs unprivileged: pod sets `runAsNonRoot: true` and `runAsUser`/`fsGroup` to `pod.serviceAccountUserId`, SSSD is skipped, secrets mount 0640, and non-root `rserver.conf`/`launcher.conf` defaults are applied. |
| pod.securityContext | object | `{}` | Values to set the `securityContext` for the service pod |
| pod.serviceAccountUser | string | `"rstudio-server"` | The OS user written to `rserver.conf` as `server-user`. Set to `""` to omit `server-user` from `rserver.conf` entirely. |
| pod.serviceAccountUserId | int | `999` | The UID used as `runAsUser`/`fsGroup` in the pod's securityContext when `pod.runAsRoot` is false. Must match the UID of `pod.serviceAccountUser` baked into the Workbench image. |
| pod.sidecar | list | `[]` | sidecar is an array of containers that will be run alongside the main container |
| pod.terminationGracePeriodSeconds | int | `120` | The termination grace period seconds allowed for the pod before shutdown |
| pod.volumeMounts | list | `[]` | volumeMounts is injected as-is into the "volumeMounts:" component of the pod.container spec |
| pod.volumes | list | `[]` | volumes is injected as-is into the "volumes:" component of the pod.container spec |
| podDisruptionBudget | object | `{}` | Pod disruption budget |
| priorityClassName | string | `""` | The pod's priorityClassName |
| prometheus.enabled | bool | `true` | The parent setting for whether to enable prometheus metrics. Default is to use the built-in product exporter |
| prometheus.legacy | bool | `false` | Whether to enable the legacy prometheusExporter INSTEAD OF the built-in product exporter. If you change this to `true`, please let us know why! Requires prometheusExporter.enabled=true too |
| prometheus.port | int | `8989` | The port that prometheus will listen on. If legacy=true, then this will be hard-coded to 9108 |
| prometheusExporter.enabled | bool | `true` | DEPRECATED. Whether the prometheus exporter sidecar should be enabled. See prometheus.enabled instead. |
| prometheusExporter.image.imagePullPolicy | string | `"IfNotPresent"` |  |
| prometheusExporter.image.repository | string | `"prom/graphite-exporter"` |  |
| prometheusExporter.image.tag | string | `"v0.9.0"` |  |
| prometheusExporter.mappingYaml | string | `nil` | Yaml that defines the graphite exporter mapping. null by default, which uses the embedded / default mapping yaml file |
| prometheusExporter.resources | object | `{}` | resource specification for the prometheus exporter sidecar |
| prometheusExporter.securityContext | object | `{}` | securityContext for the prometheus exporter sidecar |
| rbac.clusterRoleCreate | bool | `false` | Whether to create the ClusterRole that grants access to the Kubernetes nodes API. This is used by the Launcher to get all of the IP addresses associated with the node that is running a particular job. In most cases, this can be disabled as the node's internal address is sufficient to allow proper functionality. |
| rbac.create | bool | `true` | Whether to create rbac. (also depends on launcher.enabled = true) |
| rbac.serviceAccount | object | `{"annotations":{},"create":true,"labels":{},"name":""}` | The serviceAccount to be associated with rbac (also depends on launcher.enabled = true) |
| readinessProbe | object | `{"enabled":true,"failureThreshold":3,"httpGet":{"path":"/health-check","port":8787},"initialDelaySeconds":10,"periodSeconds":3,"successThreshold":1,"timeoutSeconds":1}` | readinessProbe is used to configure the container's readinessProbe |
| replicas | int | `1` | replicas is the number of replica pods to maintain for this service. Use 2 or more to enable HA |
| resources | object | `{"limits":{"cpu":"2000m","enabled":false,"ephemeralStorage":"200Mi","memory":"4Gi"},"requests":{"cpu":"100m","enabled":false,"ephemeralStorage":"100Mi","memory":"2Gi"}}` | resources define requests and limits for the rstudio-server pod |
| revisionHistoryLimit | int | `3` | The revisionHistoryLimit to use for the pod deployment. Do not set to 0 |
| sealedSecret.annotations | object | `{}` | annotations for SealedSecret resources |
| sealedSecret.enabled | bool | `false` | use SealedSecret instead of Secret to deploy secrets |
| secureCookieKey | object | `{"existingSecret":"","value":""}` | global.secureCookieKey takes precedence over secureCookieKey |
| secureCookieKey.existingSecret | string | `""` | Secret containing secureCookieKey. Will take precedence over `secureCookieKey.value`. Key: 'secure-cookie-key' |
| secureCookieKey.value | string | `""` | Will only be used if `secureCookieKey.existingSecret` is not set. |
| securityContext | object | `{}` |  |
| service.annotations | object | `{}` | Annotations for the service, for example to specify [an internal load balancer](https://kubernetes.io/docs/concepts/services-networking/service/#internal-load-balancer) |
| service.clusterIP | string | `""` | The cluster-internal IP to use with `service.type` ClusterIP |
| service.loadBalancerIP | string | `""` | The external IP to use with `service.type` LoadBalancer, when supported by the cloud provider |
| service.nodePort | bool | `false` | The explicit nodePort to use for `service.type` NodePort. If not provided, Kubernetes will choose one automatically |
| service.port | int | `80` | The Service port. This is the port your service will run under. |
| service.targetPort | int | `8787` | The port to forward to on the Workbench pod. Also see pod.port |
| service.type | string | `"ClusterIP"` | The service type, usually ClusterIP (in-cluster only) or LoadBalancer (to expose the service using your cloud provider's load balancer) |
| serviceMonitor.additionalLabels | object | `{}` | additionalLabels normally includes the release name of the Prometheus Operator |
| serviceMonitor.enabled | bool | `false` | Whether to create a ServiceMonitor CRD for use with a Prometheus Operator |
| serviceMonitor.namespace | string | `""` | Namespace to create the ServiceMonitor in (usually the same as the one in which the Prometheus Operator is running). Defaults to the release namespace |
| session.defaultConfigMount | bool | `true` | Whether to automatically mount the config.session configuration into session pods. If launcher.namespace is different from Release Namespace, then the chart will duplicate the session configmap in both namespaces to facilitate this |
| session.defaultHomeMount | bool | `true` | Whether to automatically add the homeStorage PVC to the session (i.e. via the `launcher-mounts` file) |
| session.defaultSecretMountPath | string | `"/mnt/session-secret/"` | The path to mount the sessionSecret (from `config.sessionSecret`) onto the server and session pods |
| session.image.os | string | `"ubuntu-24.04"` | The OS version for the session image tag (e.g. ubuntu-24.04, ubuntu-22.04). Only used if tag is not defined |
| session.image.pythonVersion | string | `"3.14.3"` | The Python version for the session image tag. Only used if tag is not defined |
| session.image.rVersion | string | `"4.5.2"` | The R version for the session image tag. Only used if tag is not defined |
| session.image.repository | string | `"posit/workbench-session"` | The repository to use for the session image |
| session.image.tag | string | `""` | A tag override for the session image. When empty, the chart computes the tag as `R{{ rVersion }}-python{{ pythonVersion }}-{{ os }}` |
| shareProcessNamespace | bool | `false` | whether to provide `shareProcessNamespace` to the pod. |
| sharedStorage.accessModes | list | `["ReadWriteMany"]` | accessModes defined for the storage PVC (represented as YAML) |
| sharedStorage.annotations | object | `{"helm.sh/resource-policy":"keep"}` | Define the annotations for the Persistent Volume Claim resource |
| sharedStorage.create | bool | `false` | whether to create the persistentVolumeClaim for shared storage |
| sharedStorage.mount | bool | `false` | Whether the persistentVolumeClaim should be mounted (even if not created) |
| sharedStorage.name | string | `""` | The name of the pvc. By default, computes a value from the release name |
| sharedStorage.path | string | `"/var/lib/rstudio-server"` | the path to mount the sharedStorage claim within the pod |
| sharedStorage.requests.storage | string | `"10Gi"` | the volume of storage to request for this persistent volume claim |
| sharedStorage.selector | object | `{}` | selector for PVC definition |
| sharedStorage.storageClassName | bool | `false` | storageClassName - the type of storage to use. Must allow ReadWriteMany |
| sharedStorage.subPath | string | `""` | an optional subPath for the volume mount |
| sharedStorage.volumeName | string | `""` | the volumeName passed along to the persistentVolumeClaim. Optional |
| startupProbe | object | `{"enabled":false,"failureThreshold":30,"httpGet":{"path":"/health-check","port":8787},"initialDelaySeconds":10,"periodSeconds":10,"timeoutSeconds":1}` | startupProbe is used to configure the container's startupProbe |
| startupProbe.failureThreshold | int | `30` | failureThreshold * periodSeconds should be strictly > worst case startup time |
| strategy | object | `{"rollingUpdate":{"maxSurge":"100%","maxUnavailable":0},"type":"RollingUpdate"}` | How to handle updates to the service. RollingUpdate (the default) minimizes downtime, but will not work well if your license only allows a single activation. |
| tolerations | list | `[]` | An array used verbatim as the pod's "tolerations" definition |
| topologySpreadConstraints | list | `[]` | An array used verbatim as the pod's "topologySpreadConstraints" definition |
| userCreate | bool | `false` | userCreate determines whether a user should be created at startup (if true) |
| userName | string | `"rstudio"` | userName determines the username of the created user |
| userPassword | object | `{"existingSecret":"","value":"rstudio"}` | userPassword determines the password of the created user |
| userPassword.existingSecret | string | `""` | Existing Secret for userPassword. Will take precedence over `userPassword.value`. Key: 'password' |
| userPassword.value | string | `"rstudio"` | userPassword determines the password of the created user. Will only be used if `userPassword.existingSecret` is not set. |
| userUid | string | `"10000"` | userUid determines the UID of the created user |
| versionOverride | string | `""` | A Workbench version to override the "tag" for the server image and session-init container. Does not affect the session image tag, which is controlled by session.image.rVersion, session.image.pythonVersion, and session.image.os. Necessary until https://github.com/helm/helm/issues/8194 |
| xdgConfigDirs | string | `"/mnt/dynamic:/mnt/session-configmap:/mnt/secret-configmap:/mnt/configmap:/mnt/load-balancer/"` | The XDG config dirs (directories where configuration will be read from). Do not change without good reason. |
| xdgConfigDirsExtra | list | `[]` | A list of additional XDG config dir paths |

----------------------------------------------
Autogenerated from chart metadata using [helm-docs v1.13.1](https://github.com/norwoodj/helm-docs/releases/v1.13.1)

