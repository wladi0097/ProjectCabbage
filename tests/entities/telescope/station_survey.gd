extends Survey
## A Survey with the HEAD OFFICE's per-holding answers stubbed (the countersignature wait, the sign-off
## ladder, the directive queue), so the UNIVERSE board, the slip and the input can be checked against
## them on their own. The station's own rules are tested in survey_test.

## Seconds left awaiting countersignature, and sign-offs needed, by cluster index.
var wait := {}
var need := {}
## The clusters queued, in order; a non-empty `refuse` refuses every directive with that reason.
var queued: Array[int] = []
var refuse := ""


func countersign_left(i: int) -> float:
	return wait.get(i, 0.0)


func signoffs_needed(i: int) -> int:
	return need.get(i, 0)


func queue_directive(i: int) -> bool:
	refused = refuse
	if refuse != "":
		return false
	queued.append(i)
	return true


func unqueue(i: int) -> void:
	queued.erase(i)
