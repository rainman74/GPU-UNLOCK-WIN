/* GPL-2.0-only. Diagnostic platform/card records translated from the existing
 * ASUS B660M-E D4 / RTX 3070 Ti fixed profile. The table is not write-enabled. */
#include "machine-profile.h"
#include "ga10x-family-profile.h"
#include "ga10x-family-table.h"

_Static_assert(GU_GPU_FAMILY == GU_GA10X_POLICY_GA104_3070TI_FAMILY,
               "B660M GPU family differs from the shared GA104 policy");
_Static_assert(GU_BOARD_ID == GU_GA10X_POLICY_GA104_3070TI_DEVICE &&
               GU_CHIP_ID == GU_GA10X_POLICY_GA104_3070TI_CHIP &&
               GU_DEVICE_MEMORY_SIZE == GU_GA10X_POLICY_GA104_3070TI_MEMORY,
               "B660M GPU identity differs from the shared GA104 policy");

static const UINT8 GuGa10xDisplayPathB660M[] = { GU_RTX_PATH_BYTES };

const GU_GA10X_CARD GuGa10xCardB660M3070Ti = {
  "b660m-3070ti",
  GU_BOARD_SUBSYSTEM,
  GU_PROM_SHA256,
  &GuGa10xPolicyGa104Rtx3070Ti
};

const GU_GA10X_PLATFORM GuGa10xPlatformB660M4003 = {
  "asus-tuf-b660m-e-d4-4003",
  "TUF GAMING B660M-E D4",
  "4003",
  GU_BAR0_BASE,
  GU_BAR0_END,
  GU_TARGET_SEGMENT,
  GU_TARGET_BUS,
  0U,
  0U,
  GU_ROOT_PORT_DEVICE,
  GU_ROOT_PORT_FUNCTION,
  GuGa10xDisplayPathB660M,
  sizeof(GuGa10xDisplayPathB660M),
  GU_CONSOLE_AGGREGATE,
  GU_GA10X_OBSERVED_CHILDREN,
  GU_NO_EDID_DRIVER,
  GU_GA10X_PRINT(GU_CONSOLE_TEXT_VERSION, GU_CONSOLE_TEXT_SIZE,
                 GU_CONSOLE_TEXT_STOP, GU_TOPO_B760M ? FALSE : TRUE),
  GU_GA10X_PRINT(GU_CONSOLE_GFX_VERSION, GU_CONSOLE_GFX_SIZE,
                 GU_CONSOLE_GFX_STOP, TRUE),
  GU_GA10X_PRINT_COMBO,
  GU_GA10X_PRINT_EDID,
  GU_GA10X_PRINT_NVGOP,
  GU_GA10X_PRINT_ABSENT,
  0U
};
