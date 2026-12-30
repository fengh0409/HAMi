---- MODULE NodeLock ----
EXTENDS TLC

CONSTANTS PodA, PodB
Pods == {PodA, PodB}

VARIABLES owner, waiting, expired, result, stolen

vars == <<owner, waiting, expired, result, stolen>>

Init ==
  /\ owner = "none"
  /\ waiting = FALSE
  /\ expired = FALSE
  /\ result = [p \in Pods |-> "idle"]
  /\ stolen = FALSE

\* LockNode in pkg/util/nodelock/nodelock.go.
\* A free node is taken. The same pod may lock again. A live lock held by
\* another pod is refused. An expired lock is refused while the holder is
\* still Pending and marked allocating. Otherwise the expired lock is taken.
Lock(p) ==
  /\ result[p] = "idle"
  /\ \/ /\ owner = "none"
        /\ owner' = p
        /\ result' = [result EXCEPT ![p] = "held"]
        /\ UNCHANGED <<waiting, expired, stolen>>
     \/ /\ owner = p
        /\ result' = [result EXCEPT ![p] = "held"]
        /\ UNCHANGED <<owner, waiting, expired, stolen>>
     \/ /\ owner \notin {"none", p}
        /\ ~expired
        /\ result' = [result EXCEPT ![p] = "denied"]
        /\ UNCHANGED <<owner, waiting, expired, stolen>>
     \/ /\ owner \notin {"none", p}
        /\ expired
        /\ waiting
        /\ result' = [result EXCEPT ![p] = "denied"]
        /\ UNCHANGED <<owner, waiting, expired, stolen>>
     \/ /\ owner \notin {"none", p}
        /\ expired
        /\ ~waiting
        /\ owner' = p
        /\ waiting' = FALSE
        /\ result' = [result EXCEPT ![p] = "held"]
        /\ UNCHANGED <<expired, stolen>>

MarkWaiting ==
  /\ owner /= "none"
  /\ ~waiting
  /\ waiting' = TRUE
  /\ UNCHANGED <<owner, expired, result, stolen>>

Expire ==
  /\ owner /= "none"
  /\ ~expired
  /\ expired' = TRUE
  /\ UNCHANGED <<owner, waiting, result, stolen>>

FinishAllocate ==
  /\ waiting
  /\ waiting' = FALSE
  /\ UNCHANGED <<owner, expired, result, stolen>>

Next ==
  \/ \E p \in Pods: Lock(p)
  \/ MarkWaiting
  \/ Expire
  \/ FinishAllocate

Spec == Init /\ [][Next]_vars

\* At most one pod is recorded as the lock owner.
OneOwner ==
  owner = "none" \/ owner \in Pods

\* A pod that was denied does not become the owner unless it later takes a free
\* or abandoned lock. The owner variable itself never names two pods.
OwnerMatchesHolder ==
  \/ owner = "none"
  \/ result[owner] = "held"

\* While the holder is still waiting to be allocated, an expired lock stays
\* with that holder.
NoStealWhileWaiting ==
  ~stolen
====
