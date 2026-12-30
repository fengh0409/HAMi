---
name: verify-hami
description: Drive HAMi's scheduler the way kube-scheduler does, against a disposable local API server, and prove GPU pod filter, bind, sharing, and rejection. Use when a change touches scheduling, device allocation, or node locks and the proof must be a live scheduler response plus the stored Pod and Node objects.
---

# Verify HAMi

HAMi's user-facing surface is a Kubernetes Pod that asks for `nvidia.com/gpu`. kube-scheduler calls the HAMi extender at `/filter` and `/bind`. This skill starts a disposable API server and a real `bin/scheduler`, seeds one fake GPU node, and drives those extender endpoints. It does not start kubelet, the NVIDIA device plugin, or HAMi-core, so a bound Pod stays `Pending`. That is expected.

The helper is `.cursor/skills/verify-hami/scripts/verify-hami`. Run it from the repository root. Give each run its own id:

```bash
export HAMI_VERIFY_RUN_ID="proof1"
.cursor/skills/verify-hami/scripts/verify-hami launch
```

Two runs can proceed together only when `HAMI_VERIFY_RUN_ID`, `HAMI_VERIFY_HTTP_PORT`, `HAMI_VERIFY_EXTENDER_PORT`, and `HAMI_VERIFY_METRICS_PORT` all differ. Do not point this skill at a shared cluster. A second driver on one API server will steal node locks and rewrite Pod annotations.

## Launch

`launch` builds `bin/scheduler` with `go build -o bin/scheduler ./cmd/scheduler` when that binary is missing. Do not use `make build` on macOS: `vGPUmonitor` fails to link there, and the scheduler binary is the process this skill drives.

It then:

1. Installs `setup-envtest` if needed and starts `scripts/apiserver` with `KUBEBUILDER_ASSETS` set to the envtest binaries for Kubernetes 1.37.0.
2. Writes `$RUN_DIR/kubeconfig`.
3. Creates Node `verify-gpu-node` with annotation `hami.io/node-nvidia-register` for one GPU `GPU-verify-0` of 8192 MiB and 100 cores, and sets `status.allocatable.nvidia.com/gpu=10`.
4. Starts `bin/scheduler` with `--device-config-file=.cursor/skills/verify-hami/fixtures/device-config.yaml`, `--device-plugin-namespace=hami-system`, and `--device-plugin-service-account=hami-device-plugin`. Both device-plugin flags are required or the scheduler exits.
5. Waits until `GET /healthz` on `127.0.0.1:18080` succeeds and the scheduler log contains `Node device added` for `verify-gpu-node`.

Ready means the node is registered, not merely that the HTTP port answers. Processes run in tmux sessions `hami-verify-apiserver-$HAMI_VERIFY_RUN_ID` and `hami-verify-scheduler-$HAMI_VERIFY_RUN_ID`. State lives in `/tmp/hami-verify-$HAMI_VERIFY_RUN_ID`.

Teardown is `cleanup`, below.

On a real cluster the equivalent launch is a HAMi Helm install plus a node whose device plugin has published `hami.io/node-nvidia-register`. This skill does not perform that install.

## Doctor

```bash
.cursor/skills/verify-hami/scripts/verify-hami doctor
```

Doctor is read-only. It requires this run's kubeconfig, a successful API `/healthz`, scheduler `/healthz` on the run's HTTP port, both tmux sessions, Node `verify-gpu-node` with `nvidia.com/gpu=10`, and a scheduler log line `Node device added`. If any check fails, relaunch. Do not drive a leftover process from another run.

## Drive

Read `features/README.md`, then the feature file. The harness commands are:

```bash
.cursor/skills/verify-hami/scripts/verify-hami drive schedule-gpu-pod
.cursor/skills/verify-hami/scripts/verify-hami drive share-gpu
.cursor/skills/verify-hami/scripts/verify-hami drive reject-oversized-memory
```

`drive` creates the Pod from `fixtures/`, POSTs the live Pod to `http://127.0.0.1:19444/filter` with `NodeNames: ["verify-gpu-node"]`, then POSTs `/bind` with the Pod name, namespace, UID, and node. Those are the production extender routes. Do not treat a unit test or a hand-edited annotation as proof.

A real cluster proof is `kubectl apply` of `examples/nvidia/default_use.yaml` after HAMi is installed, then `kubectl get pod` showing `spec.nodeName` and `hami.io/vgpu-devices-allocated`. That path is not what this local stand-in executes.

## Evidence

Evidence goes to `/tmp/hami-verify-evidence/$HAMI_VERIFY_RUN_ID/<feature>/`. Keep the filter JSON, bind JSON, and the Pod or Node object read back from the API. Proof standards:

- Exercise `/filter` and `/bind` on a Pod that exists in the API server.
- Capture the extender response and the stored `spec.nodeName`, `hami.io/vgpu-devices-allocated`, `hami.io/bind-phase`, and `hami.io/mutex.lock`.
- A successful bind leaves the Pod `Pending` here, because no kubelet runs. `Pending` after `spec.nodeName` is set is not a failure of scheduling.
- The local node is a stand-in for a device-plugin registration. It does not prove container device injection.
- After a bind, the stand-in still holds `hami.io/mutex.lock` because no device plugin runs Allocate. `drive share-gpu` removes that annotation before the second bind, which is the release the device plugin would perform.

## Cleanup

```bash
.cursor/skills/verify-hami/scripts/verify-hami cleanup
```

Cleanup kills only the two tmux sessions named for this `HAMI_VERIFY_RUN_ID`. It does not kill processes by name. It leaves `/tmp/hami-verify-evidence/$HAMI_VERIFY_RUN_ID` in place. Confirm those files still exist after cleanup.

## Helpers

`scripts/verify-hami` is the only driver. `scripts/apiserver` is the API-server helper `launch` builds. Invoke the driver; do not start `bin/scheduler` by hand unless doctor says the run is already healthy.

## Stand-in gaps

This local run does not execute kube-scheduler, kubelet, the device plugin, webhook mutation, or HAMi-core. Those remain unverified until a run on a cluster with HAMi installed covers them.
