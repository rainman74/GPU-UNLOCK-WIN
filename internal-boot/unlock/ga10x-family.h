/* GPL-2.0-only. Closed-world GA10x family policy records and selector.
 *
 * This module is intentionally read-only. It does not call UEFI, prepare a
 * console, claim a GPU, release a driver or authorize a write. A successful
 * selection identifies one reviewed binding; write integration is outside this
 * module and must perform its own evidence checks.
 */
#pragma once
#include <Uefi.h>

#define GU_GA10X_GPU_FAMILY_GA102 102U
#define GU_GA10X_GPU_FAMILY_GA103 103U
#define GU_GA10X_GPU_FAMILY_GA104 104U
#define GU_GA10X_GPU_FAMILY_GA106 106U
#define GU_GA10X_GPU_FAMILY_GA107 107U
#define GU_GA10X_MAX_DISPLAY_PATH_BYTES 120U
#define GU_GA10X_MAX_DISPLAY_CHILDREN 4U
#define GU_GA10X_MAX_BOARD_PRODUCT 64U
#define GU_GA10X_MAX_BIOS_VERSION 32U

/* Shared GPU-policy constants. The existing machine profiles are checked
 * against these values at compile time in the table data units. */
#define GU_GA10X_POLICY_GA102_3080LHR_FAMILY GU_GA10X_GPU_FAMILY_GA102
#define GU_GA10X_POLICY_GA102_3080LHR_DEVICE 0x221610deU
#define GU_GA10X_POLICY_GA102_3080LHR_CHIP 0xb72000a1U
#define GU_GA10X_POLICY_GA102_3080LHR_MEMORY 0x2800U
#define GU_GA10X_POLICY_GA102_3080_FAMILY GU_GA10X_GPU_FAMILY_GA102
#define GU_GA10X_POLICY_GA102_3080_DEVICE 0x220610deU
#define GU_GA10X_POLICY_GA102_3080_CHIP 0xb72000a1U
#define GU_GA10X_POLICY_GA102_3080_MEMORY 0x2800U
#define GU_GA10X_POLICY_GA102_3090FE_FAMILY GU_GA10X_GPU_FAMILY_GA102
#define GU_GA10X_POLICY_GA102_3090FE_DEVICE 0x220410deU
#define GU_GA10X_POLICY_GA102_3090FE_CHIP 0xb72000a1U
#define GU_GA10X_POLICY_GA102_3090FE_MEMORY 0x6000U
#define GU_GA10X_POLICY_GA102_3090TI_FAMILY GU_GA10X_GPU_FAMILY_GA102
#define GU_GA10X_POLICY_GA102_3090TI_DEVICE 0x220310deU
#define GU_GA10X_POLICY_GA102_3090TI_CHIP 0xb72000a1U
#define GU_GA10X_POLICY_GA102_3090TI_MEMORY 0x5ff4U
#define GU_GA10X_POLICY_GA104_3070TI_FAMILY GU_GA10X_GPU_FAMILY_GA104
#define GU_GA10X_POLICY_GA104_3070TI_DEVICE 0x248210deU
#define GU_GA10X_POLICY_GA104_3070TI_CHIP 0xb74000a1U
#define GU_GA10X_POLICY_GA104_3070TI_MEMORY 0x2000U
#define GU_GA10X_POLICY_GA104_3060_FAMILY GU_GA10X_GPU_FAMILY_GA104
#define GU_GA10X_POLICY_GA104_3060_DEVICE 0x248710deU
#define GU_GA10X_POLICY_GA104_3060_CHIP 0xb74000a1U
#define GU_GA10X_POLICY_GA104_3060_MEMORY 0x3000U
#define GU_GA10X_POLICY_GA106_3060_FAMILY GU_GA10X_GPU_FAMILY_GA106
#define GU_GA10X_POLICY_GA106_3060_DEVICE 0x250410deU
#define GU_GA10X_POLICY_GA106_3060_CHIP 0xb76000a1U
#define GU_GA10X_POLICY_GA106_3060_MEMORY 0x3000U
#define GU_GA10X_POLICY_GA103_3060TI_FAMILY GU_GA10X_GPU_FAMILY_GA103
#define GU_GA10X_POLICY_GA103_3060TI_DEVICE 0x241410deU
#define GU_GA10X_POLICY_GA103_3060TI_CHIP 0xb73000a1U
#define GU_GA10X_POLICY_GA103_3060TI_MEMORY 0x2000U
#define GU_GA10X_POLICY_GA106_3050_FAMILY GU_GA10X_GPU_FAMILY_GA106
#define GU_GA10X_POLICY_GA106_3050_DEVICE 0x250710deU
#define GU_GA10X_POLICY_GA106_3050_CHIP 0xb76000a1U
#define GU_GA10X_POLICY_GA106_3050_MEMORY 0x2000U
#define GU_GA10X_POLICY_GA106_3050_OEM_FAMILY GU_GA10X_GPU_FAMILY_GA106
#define GU_GA10X_POLICY_GA106_3050_OEM_DEVICE 0x250810deU
#define GU_GA10X_POLICY_GA106_3050_OEM_CHIP 0xb76000a1U
#define GU_GA10X_POLICY_GA106_3050_OEM_MEMORY 0x2000U
#define GU_GA10X_POLICY_GA107_3050_8GB_FAMILY GU_GA10X_GPU_FAMILY_GA107
#define GU_GA10X_POLICY_GA107_3050_8GB_DEVICE 0x258210deU
#define GU_GA10X_POLICY_GA107_3050_8GB_CHIP 0xb77000a1U
#define GU_GA10X_POLICY_GA107_3050_8GB_MEMORY 0x2000U
#define GU_GA10X_POLICY_GA107_3050_6GB_FAMILY GU_GA10X_GPU_FAMILY_GA107
#define GU_GA10X_POLICY_GA107_3050_6GB_DEVICE 0x258410deU
#define GU_GA10X_POLICY_GA107_3050_6GB_CHIP 0xb77000a1U
#define GU_GA10X_POLICY_GA107_3050_6GB_MEMORY 0x1800U
#define GU_GA10X_POLICY_CLASS_REVISION 0x030000a1U

typedef enum {
  GU_GA10X_SELECT_NO_MATCH = 0,
  GU_GA10X_SELECT_MATCH = 1,
  GU_GA10X_SELECT_AMBIGUOUS = 2,
  GU_GA10X_SELECT_INVALID = 3
} GU_GA10X_SELECT_STATUS;

/* Only a diagnostic tier exists in this spike. No write-eligible family tier
 * may be inferred from a successful match. */
typedef enum {
  GU_GA10X_TIER_DIAGNOSTIC_ONLY = 0
} GU_GA10X_TIER;

typedef struct {
  const CHAR8 *Name;
  UINT32 GpuFamily;
  UINT32 DeviceId;
  UINT32 ChipId;
  UINT32 MemorySize;
  UINT32 ClassRevision;
} GU_GA10X_GPU_POLICY;

typedef struct {
  const CHAR8 *Name;
  UINT32 CardSubsystem;
  const CHAR8 *PromSha256Hex;
  const GU_GA10X_GPU_POLICY *Policy;
} GU_GA10X_CARD;

typedef struct {
  BOOLEAN Present;
  UINT32 Version;
  UINT32 ImageSize;
  UINT32 Stop;
  UINT32 TextBytes;
  const CHAR8 *TextSha256Hex;
  BOOLEAN CheckStop;
} GU_GA10X_DRIVER_PRINT;

typedef struct {
  const CHAR8 *Name;
  const CHAR8 *BoardProduct;
  const CHAR8 *BiosVersion;
  UINT64 Bar0Base;
  UINT64 Bar0End;
  UINT8 TargetSegment;
  UINT8 TargetBus;
  UINT8 TargetDevice;
  UINT8 TargetFunction;
  UINT8 RootPortDevice;
  UINT8 RootPortFunction;
  const UINT8 *DisplayPath;
  UINTN DisplayPathLength;
  UINT8 ConsoleAggregate;
  UINT8 NvidiaDisplayChildren;
  UINT8 NoEdidDriver;
  GU_GA10X_DRIVER_PRINT ConsoleText;
  GU_GA10X_DRIVER_PRINT ConsoleGfx;
  GU_GA10X_DRIVER_PRINT Combo;
  GU_GA10X_DRIVER_PRINT Edid;
  GU_GA10X_DRIVER_PRINT Nvgop;
  GU_GA10X_DRIVER_PRINT OptionalAmiDevicePathConsumer;
  /* When nonzero, bit N permits N display children and NvidiaDisplayChildren
   * must be zero. X870 uses the profile's explicit 1..4 non-aggregate range. */
  UINT8 DisplayChildrenMask;
} GU_GA10X_PLATFORM;

typedef struct {
  const CHAR8 *Name;
  const GU_GA10X_GPU_POLICY *Policy;
  const GU_GA10X_CARD *Card;
  const GU_GA10X_PLATFORM *Platform;
  GU_GA10X_TIER Tier;
} GU_GA10X_BINDING;

typedef struct {
  UINT32 GpuFamily;
  UINT32 DeviceId;
  UINT32 ChipId;
  UINT32 MemorySize;
  UINT32 ClassRevision;
  UINT32 CardSubsystem;
  const CHAR8 *PromSha256Hex;
  const CHAR8 *BoardProduct;
  const CHAR8 *BiosVersion;
  UINT64 Bar0Base;
  UINT64 Bar0End;
  UINT8 TargetSegment;
  UINT8 TargetBus;
  UINT8 TargetDevice;
  UINT8 TargetFunction;
  UINT8 RootPortDevice;
  UINT8 RootPortFunction;
  const UINT8 *DisplayPath;
  UINTN DisplayPathLength;
  UINT8 ConsoleAggregate;
  UINT8 NvidiaDisplayChildren;
  UINT8 NoEdidDriver;
  GU_GA10X_DRIVER_PRINT ConsoleText;
  GU_GA10X_DRIVER_PRINT ConsoleGfx;
  GU_GA10X_DRIVER_PRINT Combo;
  GU_GA10X_DRIVER_PRINT Edid;
  GU_GA10X_DRIVER_PRINT Nvgop;
  GU_GA10X_DRIVER_PRINT OptionalAmiDevicePathConsumer;
} GU_GA10X_OBSERVATION;

typedef struct {
  GU_GA10X_SELECT_STATUS Status;
  const GU_GA10X_BINDING *Binding;
  UINTN MatchCount;
} GU_GA10X_SELECTION;

/* Revalidates one already-selected row against a fresh observation. */
BOOLEAN GuGa10xBindingMatches(const GU_GA10X_BINDING *Binding,
                              const GU_GA10X_OBSERVATION *Observed);

/* Selects exactly one matching binding. No match, duplicate matches, malformed
 * observations and malformed tables never return a binding. */
GU_GA10X_SELECTION GuGa10xFamilySelect(const GU_GA10X_BINDING *Bindings,
                                       UINTN BindingCount,
                                       const GU_GA10X_OBSERVATION *Observed);

/* Read-only policy catalog lookup by PCI device ID. A policy is not a complete
 * binding and never grants write eligibility without card/platform evidence. */
const GU_GA10X_GPU_POLICY *GuGa10xGpuPolicyForDevice(UINT32 DeviceId);
