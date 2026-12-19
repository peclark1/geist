// Copyright 2026 Yvan Janssens
// SPDX-License-Identifier: Apache-2.0
#include "PrintPagination.h"

#include <cassert>
#include <cmath>
#include <iostream>

using namespace geist_print;

int main() {
  // Landscape printable height 480; a figure starts after the text and
  // crosses the old hard page break. It must move to the next page.
  auto spans = mergeSpans({{330, 680}, {350, 630}});
  assert(spans.size() == 1);
  auto page = chooseSlice(0, 800, 1, 480, 480, spans);
  assert(page.end == 330 && page.scale == 1);
  page = chooseSlice(page.end, 800, 1, 480, 800, spans);
  assert(page.end == 800 && page.scale == 1);

  // A preferred line break inside a figure is unsafe even when the figure
  // fits before the normal page limit.
  page = chooseSlice(0, 800, 1, 480, 400, {{300, 450}});
  assert(page.end == 450 && page.scale == 1);

  // Ordinary text figures are atomic when they fit at the width scale,
  // but an oversized text figure must not be shrunk to a single page.
  assert(protectFigure(480, 480, true));
  assert(!protectFigure(481, 480, true));
  assert(protectFigure(800, 480, false));

  // Tall figure: a page starting at (or shortly before) its top scales
  // down just enough to fit it with its caption.
  page = chooseSlice(0, 900, 1, 480, 480, {{32, 800}});
  assert(page.end == 800 && std::abs(page.scale - 0.6) < 1e-9);
  page = chooseSlice(page.end, 900, 1, 480, 900, {{32, 800}});
  assert(page.end == 900 && page.scale == 1);

  // A normal text page uses the pre-existing preferred break unchanged.
  page = chooseSlice(0, 900, 1, 480, 432, {});
  assert(page.end == 432 && page.scale == 1);
  // A figure exactly on a page boundary needs no adjustment.
  page = chooseSlice(0, 900, 1, 480, 480, {{480, 800}});
  assert(page.end == 480 && page.scale == 1);
  // Existing width scaling is preserved unless height requires more.
  page = chooseSlice(0, 1500, 0.5, 480, 960, {{0, 1200}});
  assert(page.end == 1200 && std::abs(page.scale - 0.4) < 1e-9);
  std::cout << "Print pagination regression tests passed.\n";
}
