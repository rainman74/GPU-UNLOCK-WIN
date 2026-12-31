# nvdriver as a reference for SM Speed-Select

**Status:** reference review only. No code, build, runtime or write-admission
change. This note is not part of tag `v0.4.2`.

## Snapshot

- Reviewed local state: `main` at `2fdc52a` (`v0.4.2`).
- Upstream: [nvdriver](https://github.com/nvdriver/nvdriver) at commit
  [`633b485bbecc0018c36f6c94986dc1a5f50c4099`](https://github.com/nvdriver/nvdriver/tree/633b485bbecc0018c36f6c94986dc1a5f50c4099)
  (master snapshot, 2026-12-31).
- Upstream license: [MITNC-1.1](https://github.com/nvdriver/nvdriver/blob/633b485bbecc0018c36f6c94986dc1a5f50c4099/LICENSE),
  source-available and not OSI open source.

## Scope and boundary

This review checks whether the Linux `nvdriver` work adds facts that are useful
for our UEFI SM Speed-Select path. It does not use the driver, does not run
hardware experiments, and does not propose a dependency or a code import.
The upstream implementation is read only as a technical reference.

The upstream code and documentation are under MITNC-1.1. We copy no code or
substantial prose from it. Register locations, target values and behavior are
restated as facts with links to the pinned upstream revision. Any later direct
code reuse would need a separate license review because this repository is
GPL-2.0-only.

## Relevant upstream evidence

- [Multi-generation probe and unlock implementation](https://github.com/nvdriver/nvdriver/blob/633b485bbecc0018c36f6c94986dc1a5f50c4099/src/nvidia/src/gpu/ada_tensor_unlock.rs)
  covers Turing, Ampere and Ada.
- [Module parameters](https://github.com/nvdriver/nvdriver/blob/633b485bbecc0018c36f6c94986dc1a5f50c4099/docs/MODULE_PARAMETERS.md)
  expose the opt-in `unlock_ada_tensor` / `unlock_tensor_fp32_acc` switch.
- [Turing study](https://github.com/nvdriver/nvdriver/blob/633b485bbecc0018c36f6c94986dc1a5f50c4099/docs/TURING_FP16_UNLOCK_STUDY.md)
  distinguishes a direct BAR0 write while PLM permits it from the signed
  pre-driver route required on protected cards.
- [Change history for the multi-generation work](https://github.com/nvdriver/nvdriver/pull/200).

## Comparison

| Topic | nvdriver | Our current GA10x path | Assessment |
|---|---|---|---|
| Ampere selector layout | Ampere and Ada use `FEAT_OVR` at `0x823804`, `SS0=0x82381c`, `SS1=0x823820`. | The tracked constants are the same: [gfw_eval.h](../../internal-boot/unlock/vendor/gfw_eval.h#L23-L25). | Independent corroboration; already covered. |
| Target values | `SS0=0x88888888`, `SS1=0x8`, followed by readback. | The selector phase checks the same targets in [port.c](../../internal-boot/unlock/port.c#L35-L43). | Already covered. |
| PLM gate | Direct BAR0 writes require the level-0 write bit in `FEAT_OVR_PLM`; otherwise it returns locked with zero writes. | Our cold path expects the stock locked PLM value `0xffffff8f` and reaches the transaction through the existing pre-boot firmware flow, not a host PLM bypass. See [app.c](../../internal-boot/unlock/app.c#L296-L327). | Different mechanisms; no change indicated. |
| Already-unlocked input | Recognizes full-rate selectors and returns without writing, even if PLM was later locked. | Our cold gate rejects `SS0=0x88888888` before effects, and the immutable entry latch never re-learns selectors. See [full-release.c](../../internal-boot/boot/full-release.c#L157), [test_cold_precheck.c](../../internal-boot/boot/test_cold_precheck.c#L123) and [test_entry_latched.c](../../internal-boot/unlock/tests/test_entry_latched.c#L68-L96). | Deliberate difference. Our refuse-on-already-unlocked behavior must stay. |
| Full-rate readout | Also reads `0x823818`; the low `0x07ffffff` mask represents the nine 3-bit speed fields, with `0` meaning effective full rate. | I found no direct use of `0x823818` in the current tracked write path. | Possible read-only diagnostic enhancement; not needed for v0.4.2. |
| Timing/context | Linux kernel GSP bring-up; protected cards need a separate pre-boot step. | UEFI runs before Windows and before the Windows GPU driver. | Confirms the layer choice; no code transfer. |
| Architecture reach | Turing, Ampere and Ada. | Current family write path is GA10x. | Turing/Ada layouts are future reference only. |
| Family selector / write admission | The driver has a GPU support matrix, but no equivalent of our fixed card/platform/binding evidence. | Family selector integration remains separate and was deliberately deferred. | No help for write admission. |
| Failure handling | Readback mismatch is treated as a failed/locked write. | Phase-gated writes and readback checks already reject mismatches. | Already covered. |

## Findings

1. **Useful corroboration, not a missing mechanism.** The Ampere/Ada register
   locations and full-rate values match our path. No SS0/SS1 correction is
   needed.
2. **The already-unlocked policy is intentionally opposite.** nvdriver preserves
   a pre-boot unlock because it must not undo an earlier tool's work. Our UEFI
   app requires a documented cold entry and refuses already-unlocked input. That
   is appropriate for our write gate and has explicit tests.
3. **One optional cross-check:** `FEAT_READOUT_1` at `0x823818` could be
   evaluated as an independent post-write/full-rate diagnostic. This is a
   possible separate task with new tests; it must not be folded into the
   existing write gate without review.
4. **No selector for Turing/Ada should be copied now.** Their layouts belong to
   a future scope decision. The current release remains GA10x-focused.
5. **No family-write expansion follows from this.** The driver does not supply
   our card, PROM, memory, display, topology or platform binding evidence.

## Decision

No functional change. Keep this note as a reference for a possible future
readout check or a broader architecture scope. The target `v0.4.2` remains at
its existing commit; this research note is documentation only.
