/* GPL-2.0-only. Diagnostic platform/card records translated from the original
 * ASUS TUF B650M-PLUS WIFI / RTX 3090 FE fixed profile. The table is not
 * write-enabled. */
#include "machine-profile.h"
#include "ga10x-family-profile.h"
#include "ga10x-family-table.h"

_Static_assert(GU_GPU_FAMILY == GU_GA10X_POLICY_GA102_3090FE_FAMILY,
               "B650M GPU family differs from the shared GA102 policy");
_Static_assert(GU_BOARD_ID == GU_GA10X_POLICY_GA102_3090FE_DEVICE &&
               GU_CHIP_ID == GU_GA10X_POLICY_GA102_3090FE_CHIP &&
               GU_DEVICE_MEMORY_SIZE == GU_GA10X_POLICY_GA102_3090FE_MEMORY,
               "B650M GPU identity differs from the shared GA102 policy");

static const UINT8 GuGa10xDisplayPathB650M[] = { GU_RTX_PATH_BYTES };

const GU_GA10X_CARD GuGa10xCardB650M3090Fe = {
  "b650m-3090fe",
  GU_BOARD_SUBSYSTEM,
  GU_PROM_SHA256,
  &GuGa10xPolicyGa102Rtx3090Fe
};

const GU_GA10X_PLATFORM GuGa10xPlatformB650M3057 = {
  "asus-tuf-b650m-plus-wifi-3057",
  "TUF GAMING B650M-PLUS WIFI",
  "3057",
  GU_BAR0_BASE,
  GU_BAR0_END,
  GU_TARGET_SEGMENT,
  GU_TARGET_BUS,
  0U,
  0U,
  GU_ROOT_PORT_DEVICE,
  GU_ROOT_PORT_FUNCTION,
  GuGa10xDisplayPathB650M,
  sizeof(GuGa10xDisplayPathB650M),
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
