---- MODULE NodeLockBroken ----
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

\* Broken variant: an expired lock is taken even while the holder is waiting.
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
        /\ owner' = p
        /\ waiting' = FALSE
        /\ stolen' = (stolen \/ waiting)
        /\ result' = [result EXCEPT ![p] = "held"]
        /\ UNCHANGED expired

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

NoStealWhileWaiting ==
  ~stolen
====
