# Reject oversized memory

A Pod that asks for 9000 MiB of GPU memory cannot fit on `GPU-verify-0`, which has 8192 MiB. Filter must not return `verify-gpu-node` as a fit.

## Sub-features

- `reject-filter` omits `verify-gpu-node` from `NodeNames`.
- `reject-reason` returns a failed-node entry or a non-empty `Error`.

## How to get to it (user POV)

- On a cluster, submit a Pod whose `nvidia.com/gpumem` exceeds every GPU's memory and observe that it stays unscheduled.
- In this stand-in, create `fixtures/gpu-pod-too-big.yaml` and call `/filter`.

## Driving it with verify-hami

Preconditions:

- `verify-hami doctor` prints `doctor ok`.
- No Pod named `gpu-pod-too-big` exists.

- **Create and filter.** Run `.cursor/skills/verify-hami/scripts/verify-hami drive reject-oversized-memory`. The command prints `reject-oversized-memory passed`.
- **Filter result.** `filter.json` does not list `verify-gpu-node` in `NodeNames`, and it has either `FailedNodes` or a non-empty `Error`.
- **Confirm the Pod.** `pod.json` has no `spec.nodeName`.
- **Proof.** Keep `/tmp/hami-verify-evidence/$HAMI_VERIFY_RUN_ID/reject-oversized-memory/`.

## Gotchas

- Do not bind after a failed filter. Bind is only for a node the filter returned.
- `defaultMemory: 0` in the fixture config means an omitted `nvidia.com/gpumem` is not this case. The oversized request must be explicit.
- A missing node registration also fails filter. Doctor must pass first, or the failure is not about memory.
