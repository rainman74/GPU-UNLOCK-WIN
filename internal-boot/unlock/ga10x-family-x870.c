/* GPL-2.0-only. Diagnostic platform/card records translated from the existing
 * Gigabyte X870 AORUS ELITE WIFI7 / ASUS RTX 3090 Ti fixed profile. The table
 * is not write-enabled. */
#include "machine-profile.h"
#include "ga10x-family-profile.h"
#include "ga10x-family-table.h"

_Static_assert(GU_GPU_FAMILY == GU_GA10X_POLICY_GA102_3090TI_FAMILY,
               "X870 GPU family differs from the shared GA102 policy");
_Static_assert(GU_BOARD_ID == GU_GA10X_POLICY_GA102_3090TI_DEVICE &&
               GU_CHIP_ID == GU_GA10X_POLICY_GA102_3090TI_CHIP &&
               GU_DEVICE_MEMORY_SIZE == GU_GA10X_POLICY_GA102_3090TI_MEMORY,
               "X870 GPU identity differs from the shared GA102 policy");

static const UINT8 GuGa10xDisplayPathX870[] = { GU_RTX_PATH_BYTES };

const GU_GA10X_CARD GuGa10xCardX8703090Ti = {
  "x870-3090ti",
  GU_BOARD_SUBSYSTEM,
  GU_PROM_SHA256,
  &GuGa10xPolicyGa102Rtx3090Ti
};

const GU_GA10X_PLATFORM GuGa10xPlatformX870F13D = {
  "gigabyte-x870-aorus-elite-wifi7-f13d",
  "X870 AORUS ELITE WIFI7",
  "F13d",
  GU_BAR0_BASE,
  GU_BAR0_END,
  GU_TARGET_SEGMENT,
  GU_TARGET_BUS,
  0U,
  0U,
  GU_ROOT_PORT_DEVICE,
  GU_ROOT_PORT_FUNCTION,
  GuGa10xDisplayPathX870,
  sizeof(GuGa10xDisplayPathX870),
  GU_CONSOLE_AGGREGATE,
  0U,
  GU_NO_EDID_DRIVER,
  GU_GA10X_PRINT(GU_CONSOLE_TEXT_VERSION, GU_CONSOLE_TEXT_SIZE,
                 GU_CONSOLE_TEXT_STOP, GU_TOPO_B760M ? FALSE : TRUE),
  GU_GA10X_PRINT(GU_CONSOLE_GFX_VERSION, GU_CONSOLE_GFX_SIZE,
                 GU_CONSOLE_GFX_STOP, TRUE),
  GU_GA10X_PRINT_COMBO,
  GU_GA10X_PRINT_EDID,
  GU_GA10X_PRINT_NVGOP,
  GU_GA10X_PRINT_ABSENT,
  0x1EU
};
