# Share one GPU

Two Pods can share `GPU-verify-0` when each asks for 3000 MiB and the GPU has 8192 MiB. The second Pod is scheduled onto the same node and records the same GPU UUID.

## Sub-features

- `share-first` binds `gpu-pod` first.
- `share-second` filters and binds `gpu-pod-share` onto `verify-gpu-node`.
- `share-device` records `GPU-verify-0` on the second Pod.

## How to get to it (user POV)

- On a cluster with HAMi installed, apply `examples/nvidia/use_sharing_card.yaml` and read both Pods.
- In this stand-in, bind `gpu-pod`, then create `gpu-pod-share` with the same 3000 MiB request.

## Driving it with verify-hami

Preconditions:

- `verify-hami doctor` prints `doctor ok`.
- A fresh launch, so neither Pod exists.

- **Bind the first Pod and schedule the second.** Run `.cursor/skills/verify-hami/scripts/verify-hami drive share-gpu`. The command prints `share-gpu passed`.
- **Filter.** `filter.json` lists `verify-gpu-node`.
- **Bind.** `bind.json` has `"Error":""`.
- **Confirm stored state.** `pod.json` for `gpu-pod-share` has `spec.nodeName` `verify-gpu-node` and `hami.io/vgpu-devices-allocated` containing `GPU-verify-0,NVIDIA,3000,30`.
- **Proof.** Keep `/tmp/hami-verify-evidence/$HAMI_VERIFY_RUN_ID/share-gpu/`.

## Gotchas

- The first Pod must be bound before the second filter, or the sharing check is not exercising a live allocation.
- 3000 + 3000 fits in 8192. A second request above the remainder is a different feature, `reject-oversized-memory`.
- Bind holds `hami.io/mutex.lock` until the device plugin finishes Allocate. This stand-in has no device plugin, so `drive share-gpu` removes that annotation after the first bind. Do not remove the lock by hand on a real cluster.
