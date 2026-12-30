---
name: formal-verify-nodelock
description: Check HAMi's node lock so two pods cannot hold one node, and an expired lock is not stolen while its holder is still waiting for Allocate. Use when a change touches pkg/util/nodelock, Bind lock acquisition, or device-plugin lock release.
---

# Formal verification of the HAMi node lock

Property: while one Pod holds `hami.io/mutex.lock` on a node, another Pod's `LockNode` fails with contention. If that lock has expired but the holder is still `Pending` with `hami.io/bind-phase=allocating`, another Pod still cannot take it.

Harm: two Pods allocating on the same node can be handed each other's devices. Issue #3096 is the expired-lock case: the kubelet gives the device plugin no Pod identity, so the plugin reads this lock to learn which Pod it is serving.

## Coverage

- `pkg/util/nodelock/nodelock.go`: `LockNode`, `podAwaitingAllocation`, `setNodeLockLocked`
- Callers that take the lock during Bind: `pkg/scheduler/scheduler.go` `acquireNodeLocks`
- Release after Allocate: `pkg/device-plugin/nvidiadevice/nvinternal/plugin/util.go`

Sync commit: `f78dbb928b71ac990c56bdf9faf38e79ee3430b7`

If any covered file changed after that commit, rerun the check. Move the sync commit forward only after confirming that the TLA+ model and the Go checker still describe the code at the new commit.

## Tool

TLA+ with TLC 2.19, from `tla2tools.jar` v1.7.4. The question is whether lock steps can happen in a bad order, so a model checker is the fit. The Go checker then calls the real `nodelock.LockNode` against a fake clientset, because TLC checks the model, not the Go source.

Bounds: two Pods, one node, one lock. The model does not cover multi-node locking, annotation parse failures, or kube-apiserver conflicts. A pass covers those bounds only.

## Run

From the repository root:

```bash
.cursor/skills/formal-verify-nodelock/scripts/check.sh
```

The script downloads the pinned jar into `/tmp/hami-formal-nodelock` if needed, checks `spec/NodeLock.tla`, confirms `spec/NodeLockBroken.tla` violates `NoStealWhileWaiting`, and runs `checker`.

Success prints `formal nodelock check passed`.

Read every TLC result with the pstack `/statechart` skill. When the check passes, `/statechart` draws how the lock moves. When an invariant fails, `/statechart` shows the shortest path in plain words. Do not copy `/statechart` commands into this skill; they change between releases.

## Reading a failure

A real bug is a `LockNode` result that disagrees with the property: the challenger succeeds, or the annotation owner changes, while the holder is still waiting. A modeling error is a TLC counterexample whose steps do not match `LockNode` in `nodelock.go`. Fix the model only when the code and the model disagree about a step the code actually takes. Do not weaken `NoStealWhileWaiting` to make a failing run pass.

The broken model is supposed to fail. If `NodeLockBroken` starts passing, the check is no longer able to fail and must be repaired.

## Updating

When `LockNode` changes on purpose, update `spec/NodeLock.tla` so each action is still one step in the code, rerun `check.sh`, and only then record the new sync commit.
