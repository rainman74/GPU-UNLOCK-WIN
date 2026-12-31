/* GPL-2.0-only. Explicit reviewed bindings between shared GPU policies and
 * platform/card records.
 * This is a diagnostic table only; no row grants write authority. */
#include "ga10x-family-table.h"

const GU_GA10X_BINDING GuGa10xBindings[] = {
  { "b760m-3080lhr", &GuGa10xPolicyGa102Rtx3080Lhr, &GuGa10xCardB760M3080Lhr,
    &GuGa10xPlatformB760MH78G, GU_GA10X_TIER_DIAGNOSTIC_ONLY },
  { "z590-ud-ac-3080lhr", &GuGa10xPolicyGa102Rtx3080Lhr, &GuGa10xCardZ5903080Lhr,
    &GuGa10xPlatformZ590F11B, GU_GA10X_TIER_DIAGNOSTIC_ONLY },
  { "b660m-3070ti", &GuGa10xPolicyGa104Rtx3070Ti, &GuGa10xCardB660M3070Ti,
    &GuGa10xPlatformB660M4003, GU_GA10X_TIER_DIAGNOSTIC_ONLY },
  { "b660m-3090ti", &GuGa10xPolicyGa102Rtx3090Ti, &GuGa10xCardB660M3090Ti,
    &GuGa10xPlatformB660M4003, GU_GA10X_TIER_DIAGNOSTIC_ONLY },
  { "b660plus-3060", &GuGa10xPolicyGa104Rtx3060, &GuGa10xCardB660Plus3060,
    &GuGa10xPlatformB660Plus3010, GU_GA10X_TIER_DIAGNOSTIC_ONLY },
  { "h610m-3060", &GuGa10xPolicyGa106Rtx3060, &GuGa10xCardH610M3060,
    &GuGa10xPlatformH610MFC, GU_GA10X_TIER_DIAGNOSTIC_ONLY },
  { "b650m-3090fe", &GuGa10xPolicyGa102Rtx3090Fe, &GuGa10xCardB650M3090Fe,
    &GuGa10xPlatformB650M3057, GU_GA10X_TIER_DIAGNOSTIC_ONLY },
  { "x870-3090ti", &GuGa10xPolicyGa102Rtx3090Ti, &GuGa10xCardX8703090Ti,
    &GuGa10xPlatformX870F13D, GU_GA10X_TIER_DIAGNOSTIC_ONLY }
};

const UINTN GuGa10xBindingCount =
  sizeof(GuGa10xBindings) / sizeof(GuGa10xBindings[0]);
