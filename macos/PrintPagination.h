// Copyright 2026 Yvan Janssens
// SPDX-License-Identifier: Apache-2.0
#pragma once

#include <algorithm>
#include <vector>

namespace geist_print {

struct ProtectedSpan { double top, bottom; };
struct PageSlice { double end, scale; };

// A text figure that exceeds one printable page must retain its readable
// scale. Graphical figures continue to use the existing atomic-fit policy.
inline bool protectFigure(double height, double available, bool textFigure) {
  return !textFigure || height <= available;
}

// Work with sorted, nonoverlapping intervals so a break never lands inside
// a second image when moved to the edge of the first.
inline std::vector<ProtectedSpan> mergeSpans(std::vector<ProtectedSpan> spans) {
  std::sort(spans.begin(), spans.end(), [](const auto &a, const auto &b) {
    return a.top < b.top;
  });
  std::vector<ProtectedSpan> result;
  for (const auto &span : spans) {
    if (span.bottom <= span.top) continue;
    if (!result.empty() && span.top <= result.back().bottom)
      result.back().bottom = std::max(result.back().bottom, span.bottom);
    else
      result.push_back(span);
  }
  return result;
}

// Coordinates are top-down in the captured PDF. The caller has already
// selected a preferred text/block break at or before the normal page limit.
// A figure is atomic: move it to the next page if there is meaningful room
// before it, otherwise fit the entire region on the current page. Only that
// page is scaled, never the surrounding topic.
inline PageSlice chooseSlice(double start, double height, double normalScale,
    double printableHeight, double preferred, const std::vector<ProtectedSpan> &spans) {
  const double available = printableHeight / normalScale;
  const double limit = std::min(start + available, height);
  double end = std::clamp(preferred, start, limit);
  if (end <= start) end = limit;
  for (const auto &span : spans) {
    if (span.top >= limit) break;
    if (span.bottom <= start) continue;
    if (span.top < limit && limit < span.bottom) {
      // Avoid creating a tiny (often whitespace-only) page just before
      // a figure. Include that short prefix when fitting a tall figure.
      if (span.top - start > std::min(48.0, available * 0.1))
        end = span.top;
      else
        end = std::min(span.bottom, height);
      break;
    }
    if (span.top < end && end < span.bottom)
      end = std::min(span.bottom, height);
  }
  return {end, std::min(normalScale, printableHeight / (end - start))};
}

} // namespace geist_print
