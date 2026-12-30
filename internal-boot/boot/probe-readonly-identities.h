/* GPL-2.0-only. Central desktop RTX 30 capture allowlist for the generic probe.
 *
 * These identities permit the bounded PCI-config/BAR/PROM/driver-image reads in
 * probe.c only. They are not write admission, machine profiles, subsystem pins
 * or local-profile support. Mobile and engineering-sample IDs are not listed.
 *
 * Grouped by device family:
 *   GA102: 2203, 2204, 2205, 2206, 2207, 2208, 220a
 *   GA103: 2414
 *   GA104: 2482, 2484, 2486, 2487, 2488, 2489, 248c, 248d, 248e, 24c7, 24c8, 24c9
 *   GA106: 2501, 2503, 2504, 2507, 2508, 2509, 2544
 *   GA107: 2582, 2583, 2584
 *
 * Usage: X(id) must expand to part of a boolean OR expression, for example:
 *   BOOLEAN allow = FALSE LIST(MATCH);
 */
#pragma once

#define GU_GA10X_DESKTOP_READONLY_IDS(X) \
  X(0x220310deU) X(0x220410deU) X(0x220510deU) X(0x220610deU) \
  X(0x220710deU) X(0x220810deU) X(0x220a10deU) \
  X(0x241410deU) \
  X(0x248210deU) X(0x248410deU) X(0x248610deU) X(0x248710deU) \
  X(0x248810deU) X(0x248910deU) X(0x248c10deU) X(0x248d10deU) \
  X(0x248e10deU) X(0x24c710deU) X(0x24c810deU) X(0x24c910deU) \
  X(0x250110deU) X(0x250310deU) X(0x250410deU) X(0x250710deU) \
  X(0x250810deU) X(0x250910deU) X(0x254410deU) \
  X(0x258210deU) X(0x258310deU) X(0x258410deU)

/* The RTX 3080 10 GB LHR identity remains available only to an exact-pinned
 * capture with an explicit bus and compile-time subsystem pin. */
#define GU_GA10X_DESKTOP_PINNED_ONLY_IDS(X) \
  X(0x221610deU)
