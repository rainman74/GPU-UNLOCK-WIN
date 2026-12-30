/* GPL-2.0-only. Pure closed-world selector. This file has no UEFI calls, no
 * console/driver interaction and no write path. */
#include "ga10x-family.h"

static BOOLEAN BoundedText(const CHAR8 *Text, UINTN MaxChars) {
  UINTN i;
  if (!Text) return FALSE;
  for (i = 0; i < MaxChars; i++) {
    if (Text[i] == 0) return i != 0;
  }
  return FALSE;
}

static BOOLEAN IsHexDigit(CHAR8 C) {
  return (C >= '0' && C <= '9') || (C >= 'a' && C <= 'f') ||
         (C >= 'A' && C <= 'F');
}

static BOOLEAN ValidSha256Hex(const CHAR8 *Hex) {
  UINTN i;
  if (!Hex) return FALSE;
  for (i = 0; i < 64U; i++) {
    if (!IsHexDigit(Hex[i])) return FALSE;
  }
  return Hex[64] == 0;
}

static CHAR8 LowerHex(CHAR8 C) {
  return (C >= 'A' && C <= 'F') ? (CHAR8)(C + ('a' - 'A')) : C;
}

static BOOLEAN HexEqual(const CHAR8 *Left, const CHAR8 *Right) {
  UINTN i;
  if (!ValidSha256Hex(Left) || !ValidSha256Hex(Right)) return FALSE;
  for (i = 0; i < 64U; i++) {
    if (LowerHex(Left[i]) != LowerHex(Right[i])) return FALSE;
  }
  return TRUE;
}

static BOOLEAN TextEqual(const CHAR8 *Left, const CHAR8 *Right) {
  UINTN i;
  if (!Left || !Right) return FALSE;
  for (i = 0; i < 4096U; i++) {
    if (Left[i] != Right[i]) return FALSE;
    if (Left[i] == 0) return TRUE;
  }
  return FALSE;
}

static BOOLEAN FlagsValid(UINT8 Value) {
  return Value == 0U || Value == 1U;
}

static BOOLEAN PrintRecordValid(const GU_GA10X_DRIVER_PRINT *Print) {
  if (!Print || !FlagsValid((UINT8)Print->Present)) return FALSE;
  if (!Print->Present) {
    return Print->Version == 0U && Print->ImageSize == 0U && Print->Stop == 0U &&
      Print->TextBytes == 0U && Print->TextSha256Hex == NULL && !Print->CheckStop;
  }
  if (Print->Version == 0U || Print->ImageSize == 0U ||
      !FlagsValid((UINT8)Print->CheckStop)) return FALSE;
  if (Print->TextSha256Hex && !ValidSha256Hex(Print->TextSha256Hex)) return FALSE;
  return TRUE;
}

static BOOLEAN ObservationValid(const GU_GA10X_OBSERVATION *O) {
  const GU_GA10X_DRIVER_PRINT *Prints[6];
  UINTN i;
  if (!O) return FALSE;
  if (!BoundedText(O->BoardProduct, GU_GA10X_MAX_BOARD_PRODUCT) ||
      !BoundedText(O->BiosVersion, GU_GA10X_MAX_BIOS_VERSION) ||
      !ValidSha256Hex(O->PromSha256Hex)) return FALSE;
  if (!O->DisplayPath || O->DisplayPathLength == 0U ||
      O->DisplayPathLength > GU_GA10X_MAX_DISPLAY_PATH_BYTES) return FALSE;
  if (!FlagsValid(O->ConsoleAggregate) || !FlagsValid(O->NoEdidDriver)) return FALSE;
  if (O->ConsoleAggregate && O->NoEdidDriver) return FALSE;
  if (O->NvidiaDisplayChildren == 0U ||
      O->NvidiaDisplayChildren > GU_GA10X_MAX_DISPLAY_CHILDREN) return FALSE;
  if (O->TargetBus == 0U || O->TargetDevice != 0U || O->TargetFunction != 0U) return FALSE;
  Prints[0] = &O->ConsoleText;
  Prints[1] = &O->ConsoleGfx;
  Prints[2] = &O->Combo;
  Prints[3] = &O->Edid;
  Prints[4] = &O->Nvgop;
  Prints[5] = &O->OptionalAmiDevicePathConsumer;
  for (i = 0; i < 6U; i++) {
    if (!PrintRecordValid(Prints[i])) return FALSE;
  }
  return TRUE;
}

static BOOLEAN BindingValid(const GU_GA10X_BINDING *B) {
  if (!B || !B->Name || !B->Policy || !B->Card || !B->Platform) return FALSE;
  if (B->Card->Policy != B->Policy) return FALSE;
  if (!BoundedText(B->Name, 64U) || !BoundedText(B->Card->Name, 64U) ||
      !BoundedText(B->Platform->Name, 64U)) return FALSE;
  if (!BoundedText(B->Platform->BoardProduct, GU_GA10X_MAX_BOARD_PRODUCT) ||
      !BoundedText(B->Platform->BiosVersion, GU_GA10X_MAX_BIOS_VERSION)) return FALSE;
  if (!ValidSha256Hex(B->Card->PromSha256Hex)) return FALSE;
  if (!B->Platform->DisplayPath || B->Platform->DisplayPathLength == 0U ||
      B->Platform->DisplayPathLength > GU_GA10X_MAX_DISPLAY_PATH_BYTES) return FALSE;
  if (!FlagsValid(B->Platform->ConsoleAggregate) ||
      !FlagsValid(B->Platform->NoEdidDriver)) return FALSE;
  if (B->Platform->ConsoleAggregate && B->Platform->NoEdidDriver) return FALSE;
  if (B->Platform->DisplayChildrenMask != 0U) {
    if (B->Platform->NvidiaDisplayChildren != 0U ||
        (B->Platform->DisplayChildrenMask & ~0x1EU) != 0U) return FALSE;
  } else if (B->Platform->NvidiaDisplayChildren == 0U ||
             B->Platform->NvidiaDisplayChildren > GU_GA10X_MAX_DISPLAY_CHILDREN) return FALSE;
  if (B->Platform->TargetBus == 0U || B->Platform->TargetDevice != 0U ||
      B->Platform->TargetFunction != 0U) return FALSE;
  if (!PrintRecordValid(&B->Platform->ConsoleText) ||
      !PrintRecordValid(&B->Platform->ConsoleGfx) ||
      !PrintRecordValid(&B->Platform->Combo) ||
      !PrintRecordValid(&B->Platform->Edid) ||
      !PrintRecordValid(&B->Platform->Nvgop) ||
      !PrintRecordValid(&B->Platform->OptionalAmiDevicePathConsumer)) return FALSE;
  if (B->Tier != GU_GA10X_TIER_DIAGNOSTIC_ONLY) return FALSE;
  return TRUE;
}

static BOOLEAN PrintMatches(const GU_GA10X_DRIVER_PRINT *Expected,
                            const GU_GA10X_DRIVER_PRINT *Observed) {
  if (!Expected || !Observed) return FALSE;
  if ((BOOLEAN)Expected->Present != (BOOLEAN)Observed->Present) return FALSE;
  if (!Expected->Present) return TRUE;
  if (Expected->Version != Observed->Version ||
      Expected->ImageSize != Observed->ImageSize ||
      Expected->TextBytes != Observed->TextBytes ||
      (BOOLEAN)Expected->CheckStop != (BOOLEAN)Observed->CheckStop) return FALSE;
  if (Expected->CheckStop && Expected->Stop != Observed->Stop) return FALSE;
  if (Expected->TextSha256Hex) {
    if (!HexEqual(Expected->TextSha256Hex, Observed->TextSha256Hex)) return FALSE;
  } else if (Observed->TextSha256Hex) {
    return FALSE;
  }
  return TRUE;
}

static BOOLEAN PlatformMatches(const GU_GA10X_PLATFORM *Expected,
                               const GU_GA10X_OBSERVATION *Observed) {
  UINTN i;
  if (!TextEqual(Expected->BoardProduct, Observed->BoardProduct) ||
      !TextEqual(Expected->BiosVersion, Observed->BiosVersion)) return FALSE;
  if (Expected->Bar0Base != Observed->Bar0Base ||
      Expected->Bar0End != Observed->Bar0End ||
      Expected->TargetSegment != Observed->TargetSegment ||
      Expected->TargetBus != Observed->TargetBus ||
      Expected->TargetDevice != Observed->TargetDevice ||
      Expected->TargetFunction != Observed->TargetFunction ||
      Expected->RootPortDevice != Observed->RootPortDevice ||
      Expected->RootPortFunction != Observed->RootPortFunction) return FALSE;
  if (!Expected->DisplayPath || !Observed->DisplayPath ||
      Expected->DisplayPathLength != Observed->DisplayPathLength) return FALSE;
  for (i = 0; i < Expected->DisplayPathLength; i++) {
    if (Expected->DisplayPath[i] != Observed->DisplayPath[i]) return FALSE;
  }
  if (Expected->ConsoleAggregate != Observed->ConsoleAggregate ||
      (Expected->DisplayChildrenMask != 0U
         ? (Expected->DisplayChildrenMask & (1U << Observed->NvidiaDisplayChildren)) == 0U
         : Expected->NvidiaDisplayChildren != Observed->NvidiaDisplayChildren) ||
      Expected->NoEdidDriver != Observed->NoEdidDriver) return FALSE;
  return PrintMatches(&Expected->ConsoleText, &Observed->ConsoleText) &&
         PrintMatches(&Expected->ConsoleGfx, &Observed->ConsoleGfx) &&
         PrintMatches(&Expected->Combo, &Observed->Combo) &&
         PrintMatches(&Expected->Edid, &Observed->Edid) &&
         PrintMatches(&Expected->Nvgop, &Observed->Nvgop) &&
         PrintMatches(&Expected->OptionalAmiDevicePathConsumer,
                      &Observed->OptionalAmiDevicePathConsumer);
}

BOOLEAN GuGa10xBindingMatches(const GU_GA10X_BINDING *Binding,
                              const GU_GA10X_OBSERVATION *Observed) {
  if (!BindingValid(Binding) || !ObservationValid(Observed)) return FALSE;
  if (Observed->GpuFamily != Binding->Policy->GpuFamily ||
      Observed->DeviceId != Binding->Policy->DeviceId ||
      Observed->ChipId != Binding->Policy->ChipId ||
      Observed->MemorySize != Binding->Policy->MemorySize ||
      Observed->ClassRevision != Binding->Policy->ClassRevision) return FALSE;
  if (Observed->CardSubsystem != Binding->Card->CardSubsystem ||
      !HexEqual(Observed->PromSha256Hex, Binding->Card->PromSha256Hex)) return FALSE;
  return PlatformMatches(Binding->Platform, Observed);
}

GU_GA10X_SELECTION GuGa10xFamilySelect(const GU_GA10X_BINDING *Bindings,
                                       UINTN BindingCount,
                                       const GU_GA10X_OBSERVATION *Observed) {
  GU_GA10X_SELECTION Result = { GU_GA10X_SELECT_INVALID, NULL, 0 };
  UINTN i;
  UINTN Matches = 0;
  const GU_GA10X_BINDING *Selected = NULL;
  if (!Bindings || BindingCount == 0U || !ObservationValid(Observed)) return Result;
  for (i = 0; i < BindingCount; i++) {
    if (!BindingValid(&Bindings[i])) return Result;
  }
  for (i = 0; i < BindingCount; i++) {
    if (GuGa10xBindingMatches(&Bindings[i], Observed)) {
      Matches++;
      if (Matches == 1U) Selected = &Bindings[i];
    }
  }
  if (Matches == 0U) {
    Result.Status = GU_GA10X_SELECT_NO_MATCH;
    Result.MatchCount = 0;
    return Result;
  }
  if (Matches > 1U) {
    Result.Status = GU_GA10X_SELECT_AMBIGUOUS;
    Result.Binding = NULL;
    Result.MatchCount = Matches;
    return Result;
  }
  Result.Status = GU_GA10X_SELECT_MATCH;
  Result.Binding = Selected;
  Result.MatchCount = 1;
  return Result;
}
