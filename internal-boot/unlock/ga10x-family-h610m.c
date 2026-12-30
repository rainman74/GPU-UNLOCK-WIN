/* GPL-2.0-only. Diagnostic platform/card records translated from the existing
 * Gigabyte H610M H / RTX 3060 12GB GA106 fixed profile. The table is not
 * write-enabled. */
#include "machine-profile.h"
#include "ga10x-family-profile.h"
#include "ga10x-family-table.h"

_Static_assert(GU_GPU_FAMILY == GU_GA10X_POLICY_GA106_3060_FAMILY,
               "H610M GPU family differs from the shared GA106 policy");
_Static_assert(GU_BOARD_ID == GU_GA10X_POLICY_GA106_3060_DEVICE &&
               GU_CHIP_ID == GU_GA10X_POLICY_GA106_3060_CHIP &&
               GU_DEVICE_MEMORY_SIZE == GU_GA10X_POLICY_GA106_3060_MEMORY,
               "H610M GPU identity differs from the shared GA106 policy");

static const UINT8 GuGa10xDisplayPathH610M[] = { GU_RTX_PATH_BYTES };

const GU_GA10X_CARD GuGa10xCardH610M3060 = {
  "h610m-3060",
  GU_BOARD_SUBSYSTEM,
  GU_PROM_SHA256,
  &GuGa10xPolicyGa106Rtx3060
};

const GU_GA10X_PLATFORM GuGa10xPlatformH610MFC = {
  "gigabyte-h610m-h-fc",
  "H610M H",
  "FC",
  GU_BAR0_BASE,
  GU_BAR0_END,
  GU_TARGET_SEGMENT,
  GU_TARGET_BUS,
  0U,
  0U,
  GU_ROOT_PORT_DEVICE,
  GU_ROOT_PORT_FUNCTION,
  GuGa10xDisplayPathH610M,
  sizeof(GuGa10xDisplayPathH610M),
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
