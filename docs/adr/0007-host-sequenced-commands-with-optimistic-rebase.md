# 0007: Live Sessions use host-sequenced Commands with optimistic rebase

Status: accepted (2026-12-01)

## Context

In a Live Session several people change one Song at once over the Steam relay, where a round trip is often 50–150 ms. Waiting for the Host before showing your own keystroke would feel laggy when typing frets. The alternatives were a CRDT, which merges without a sequencer but would mean redesigning the Song model and Commands around it, and pure host authority with no local apply, which is simple but laggy.

## Decision

The Host is the only sequencer. It validates each Command, stamps it with a sequence number and broadcasts it. The Host applies its own Commands immediately. A Guest applies its own Commands optimistically and keeps them as pending until the Host echoes them back. When a Command from someone else arrives first, the Guest undoes its pending Commands, applies the Host's Command, then re-validates and replays the pending ones. A pending Command that no longer validates, or that the Host rejects, is dropped with a status-line message. Conflicts on a Cell resolve as last-write-wins in the Host's order.

## Consequences

- Validate and apply must be deterministic and identical on every machine, and every Command needs an exact inverse, which undo already requires.
- A Guest can briefly see its own edit replaced by a concurrent one.
- There is no Host migration. If the Host leaves, the session ends and each Guest keeps a local copy.
- A move to CRDTs later would be a rewrite of the session layer, not a tweak.
