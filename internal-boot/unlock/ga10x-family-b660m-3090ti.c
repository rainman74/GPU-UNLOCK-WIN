/* GPL-2.0-only. Diagnostic card record translated from the existing ASUS
 * B660M-E D4 / RTX 3090 Ti fixed profile. It deliberately shares the B660M
 * platform record with the GA104 3070 Ti binding. The table is not
 * write-enabled. */
#include "machine-profile.h"
#include "ga10x-family-table.h"

_Static_assert(GU_GPU_FAMILY == GU_GA10X_POLICY_GA102_3090TI_FAMILY,
               "B660M 3090 Ti GPU family differs from the shared GA102 policy");
_Static_assert(GU_BOARD_ID == GU_GA10X_POLICY_GA102_3090TI_DEVICE &&
               GU_CHIP_ID == GU_GA10X_POLICY_GA102_3090TI_CHIP &&
               GU_DEVICE_MEMORY_SIZE == GU_GA10X_POLICY_GA102_3090TI_MEMORY,
               "B660M 3090 Ti GPU identity differs from the shared GA102 policy");

const GU_GA10X_CARD GuGa10xCardB660M3090Ti = {
  "b660m-3090ti",
  GU_BOARD_SUBSYSTEM,
  GU_PROM_SHA256,
  &GuGa10xPolicyGa102Rtx3090Ti
};
