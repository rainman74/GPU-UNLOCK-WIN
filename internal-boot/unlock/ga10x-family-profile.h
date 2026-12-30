/* GPL-2.0-only. Helpers for translating existing fixed-profile macros into
 * read-only GA10x platform descriptor initializers. Include after
 * machine-profile.h so the concrete firmware values are available. */
#pragma once

#define GU_GA10X_PRINT(v, s, stop, check) \
  { .Present = TRUE, .Version = (UINT32)(v), .ImageSize = (UINT32)(s), \
    .Stop = (UINT32)(stop), .TextBytes = 0U, .TextSha256Hex = NULL, \
    .CheckStop = (BOOLEAN)(check) }
#define GU_GA10X_PRINT_HASH(v, s, stop, bytes, hash, check) \
  { .Present = TRUE, .Version = (UINT32)(v), .ImageSize = (UINT32)(s), \
    .Stop = (UINT32)(stop), .TextBytes = (UINT32)(bytes), \
    .TextSha256Hex = (hash), .CheckStop = (BOOLEAN)(check) }
#define GU_GA10X_PRINT_ABSENT \
  { .Present = FALSE, .Version = 0U, .ImageSize = 0U, .Stop = 0U, \
    .TextBytes = 0U, .TextSha256Hex = NULL, .CheckStop = FALSE }

#if defined(GU_COMBO_SIZE)
#define GU_GA10X_PRINT_COMBO GU_GA10X_PRINT(GU_COMBO_VERSION, GU_COMBO_SIZE, GU_COMBO_STOP, TRUE)
#else
#define GU_GA10X_PRINT_COMBO GU_GA10X_PRINT_ABSENT
#endif

#if defined(GU_NO_EDID_DRIVER) && GU_NO_EDID_DRIVER
#define GU_GA10X_PRINT_EDID GU_GA10X_PRINT_ABSENT
#else
#define GU_GA10X_PRINT_EDID GU_GA10X_PRINT_HASH(1U, GU_EDID_IMAGE_SIZE, GU_EDID_STOP, \
  GU_EDID_TEXT_BYTES, GU_EDID_TEXT_SHA256, TRUE)
#endif
#define GU_GA10X_PRINT_NVGOP GU_GA10X_PRINT_HASH(GU_NVGOP_VERSION, GU_NVGOP_IMAGE_SIZE, \
  GU_NVGOP_STOP, GU_NVGOP_TEXT_BYTES, GU_NVGOP_TEXT_SHA256, TRUE)

#if defined(GU_CONSOLE_CHILD_COUNT)
#define GU_GA10X_OBSERVED_CHILDREN GU_CONSOLE_CHILD_COUNT
#elif defined(GU_PROFILE_B650M_3090FE)
#define GU_GA10X_OBSERVED_CHILDREN 3U
#elif defined(GU_PROFILE_Z590_UD_AC_3080LHR)
#define GU_GA10X_OBSERVED_CHILDREN 2U
#elif defined(GU_PROFILE_H610M_3060)
#define GU_GA10X_OBSERVED_CHILDREN 2U
#else
#define GU_GA10X_OBSERVED_CHILDREN 1U
#endif
