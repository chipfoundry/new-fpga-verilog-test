# Module 3 Reflection - Arbiter Fairness Bug

## How I Found the Bug
Reading the code revealed that `last_granted_axiom` was not updated in the priority branch.

## Fairness Contract (One Sentence)
Priority requests may preempt the current grant, but must count as a grant for the prioritized requester so that the next non-priority cycle round-robins to the other requester.

## The Fix
Added `last_granted_axiom <= 1'b1;` in the priority branch.

## Test Results
- test_priority_does_not_starve_elevator: PASSED (elev_share: 0.499)
- test_round_robin_works: PASSED (elev_share: 0.500)

## Key Learnings
1. State tracking is critical - any path that changes outputs must update state
2. Priority ≠ Starvation - priority can preempt but must maintain fairness
3. One-line bugs matter - a single missing assignment can cause starvation