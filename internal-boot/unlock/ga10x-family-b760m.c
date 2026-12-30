/* GPL-2.0-only. Diagnostic platform/card records translated from the existing
 * Maxsun B760M fixed profile. The table is not write-enabled. */
#include "machine-profile.h"
#include "ga10x-family-profile.h"
#include "ga10x-family-table.h"

_Static_assert(GU_GPU_FAMILY == GU_GA10X_POLICY_GA102_3080LHR_FAMILY,
               "B760M GPU family differs from the shared GA102 policy");
_Static_assert(GU_BOARD_ID == GU_GA10X_POLICY_GA102_3080LHR_DEVICE &&
               GU_CHIP_ID == GU_GA10X_POLICY_GA102_3080LHR_CHIP &&
               GU_DEVICE_MEMORY_SIZE == GU_GA10X_POLICY_GA102_3080LHR_MEMORY,
               "B760M GPU identity differs from the shared GA102 policy");

static const UINT8 GuGa10xDisplayPathB760M[] = { GU_RTX_PATH_BYTES };

const GU_GA10X_CARD GuGa10xCardB760M3080Lhr = {
  "b760m-3080lhr",
  GU_BOARD_SUBSYSTEM,
  GU_PROM_SHA256,
  &GuGa10xPolicyGa102Rtx3080Lhr
};

const GU_GA10X_PLATFORM GuGa10xPlatformB760MH78G = {
  "maxsun-b760m-h78g",
  "MS-Terminator B760M D4",
  "H7.8G",
  GU_BAR0_BASE,
  GU_BAR0_END,
  GU_TARGET_SEGMENT,
  GU_TARGET_BUS,
  0U,
  0U,
  GU_ROOT_PORT_DEVICE,
  GU_ROOT_PORT_FUNCTION,
  GuGa10xDisplayPathB760M,
  sizeof(GuGa10xDisplayPathB760M),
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
  { TRUE, 0x1bU, 0x3d200U, 0U, 0U, NULL, FALSE },
  0U
};
