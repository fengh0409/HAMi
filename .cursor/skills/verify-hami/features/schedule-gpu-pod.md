# Schedule a GPU Pod

A user submits a Pod that requests one NVIDIA GPU with 3000 MiB memory and 30 cores. HAMi chooses `verify-gpu-node`, records the device allocation on the Pod, binds the Pod to that node, and holds `hami.io/mutex.lock` for the Pod.

## Sub-features

- `schedule-filter` returns `verify-gpu-node` and writes `hami.io/vgpu-devices-allocated`.
- `schedule-bind` sets `spec.nodeName` to `verify-gpu-node` and `hami.io/bind-phase` to `allocating`.
- `schedule-lock` writes `hami.io/mutex.lock` ending in `,default,gpu-pod`.

## How to get to it (user POV)

- On a cluster with HAMi installed, apply `examples/nvidia/default_use.yaml` and read the Pod.
- In this stand-in, create the same Pod shape from `fixtures/gpu-pod.yaml` and let the driver call `/filter` and `/bind`.

## Driving it with verify-hami

Preconditions:

- `verify-hami doctor` prints `doctor ok`.
- No Pod named `gpu-pod` exists.

- **Create the Pod.** Apply the fixture. Run `.cursor/skills/verify-hami/scripts/verify-hami drive schedule-gpu-pod`. The command prints `schedule-gpu-pod passed`.
- **Filter.** The saved `filter.json` lists `verify-gpu-node` in `NodeNames` and has an empty `Error`.
- **Bind.** The saved `bind.json` has `"Error":""`.
- **Confirm stored state.** `pod.json` has `spec.nodeName` `verify-gpu-node`, annotation `hami.io/vgpu-node` `verify-gpu-node`, `hami.io/vgpu-devices-allocated` containing `GPU-verify-0,NVIDIA,3000,30`, and `hami.io/bind-phase` `allocating`.
- **Confirm the lock.** `node.json` annotation `hami.io/mutex.lock` ends with `,default,gpu-pod`.
- **Proof.** Keep `/tmp/hami-verify-evidence/$HAMI_VERIFY_RUN_ID/schedule-gpu-pod/`.

## Gotchas

- The Pod stays `Pending` after bind because this stand-in has no kubelet. That is not a scheduling failure.
- `/filter` and `/bind` refuse a Pod body whose UID does not match the live Pod. Drive the Pod that `kubectl get` returns.
- The scheduler registers nodes on a ticker. Launch already waits for `Node device added`; do not filter before doctor passes.
- `make build` is the wrong build on macOS. Use the `go build` command in the skill.
