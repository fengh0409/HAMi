# HAMi verification map

This directory is the maintained source for verifying HAMi scheduling behavior. Read this index before driving the scheduler, then use the matching feature file as the recipe.

## Baseline preconditions

- Launch with `.cursor/skills/verify-hami/scripts/verify-hami launch`.
- Set `HAMI_VERIFY_RUN_ID` so concurrent runs do not share ports, tmux sessions, or `/tmp/hami-verify-$HAMI_VERIFY_RUN_ID`.
- The seeded node is `verify-gpu-node` with GPU `GPU-verify-0`, 8192 MiB memory, and 100 cores.
- Run `.cursor/skills/verify-hami/scripts/verify-hami doctor` and require `doctor ok`.
- Never drive an instance that this verification run did not start.

## Driving conventions

- Start every recipe from a fresh launch unless its preconditions say a previous Pod must already be bound.
- Drive with `.cursor/skills/verify-hami/scripts/verify-hami drive <feature>`.
- Treat fixture names and annotation keys as literal.
- Restore nothing by hand. Cleanup tears the run down. Evidence stays in `/tmp/hami-verify-evidence/$HAMI_VERIFY_RUN_ID`.

## Proof and skip reporting

- Capture the extender response and the Pod or Node object read back from the API.
- A bound Pod remains `Pending` in this stand-in. Assert `spec.nodeName` and HAMi annotations, not container start.
- Record the feature id with every artifact.
- Report an unreachable path with the command and the unmet precondition.
- Do not report a skipped cluster path as verified through this local stand-in.

## Feature entry contract

Each feature file starts with an H1 title and one paragraph describing the user-visible behavior. It then uses exactly four H2 sections in this order.

1. `Sub-features` lists short IDs with one line for each behavior.
2. `How to get to it (user POV)` lists every user entry point.
3. `Driving it with verify-hami` starts with `Preconditions:` and uses labeled bullets that pair each user action with an exact command and observable result.
4. `Gotchas` lists traps that can waste or invalidate a verification run.

## Features

- [Schedule a GPU Pod](./schedule-gpu-pod.md) covers filter, bind, device annotation, and the node lock.
- [Share one GPU](./share-gpu.md) covers a second Pod fitting on the same GPU within the remaining memory.
- [Reject oversized memory](./reject-oversized-memory.md) covers a Pod whose memory request is larger than the GPU.
