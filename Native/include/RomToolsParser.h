#ifndef ROMTOOLS_PARSER_H
#define ROMTOOLS_PARSER_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define RTP_EXPORT __attribute__((visibility("default")))

typedef struct RTPInspection RTPInspection;

typedef enum {
    RTP_STATUS_OK,
    RTP_STATUS_UNREADABLE,
    RTP_STATUS_UNSUPPORTED,
    RTP_STATUS_OUTPUT_LIMIT,
    RTP_STATUS_FAILED,
} RTPStatus;

// On success the caller owns the inspection and releases it with rtp_release.
RTP_EXPORT RTPStatus rtp_inspect(const char *path, bool metadata, const char *catalogs,
    const char *localeName, RTPInspection **result);

// The returned buffers are valid until rtp_release. Missing data has size zero.
RTP_EXPORT const uint8_t *rtp_metadata_json(const RTPInspection *inspection, size_t *size);
RTP_EXPORT const uint8_t *rtp_icon_png(const RTPInspection *inspection, size_t *size);
RTP_EXPORT void rtp_release(RTPInspection *inspection);

#ifdef __cplusplus
}
#endif

#endif
