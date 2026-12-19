// Copyright 2026 Yvan Janssens
// SPDX-License-Identifier: Apache-2.0
#include "PrintTopicOrder.h"

#include <cassert>
#include <iostream>

using namespace geist_print;

int main() {
  // The TOC omits the nested keyboard mapping and character mapping
  // topics, exactly the class of omission observed in GG24-3442-02.
  const std::vector<std::string> indexed{
    "TITLE", "CONTENTS", "4.3.2", "4.3.2.1", "4.3.3",
    "4.3.3.1", "4.3.3.2", "INDEX"
  };
  const std::vector<std::string> toc{
    "title", "4.3.2", "4.3.3", "INDEX", "TOC-ONLY"
  };
  auto expected = indexed;
  expected.push_back("TOC-ONLY");
  assert(printTopicOrder(indexed, toc) == expected);
  assert(printTopicOrder(indexed, {}) == indexed);
  assert(printTopicOrder({}, {"A", "a", "B"}) ==
      (std::vector<std::string>{"A", "B"}));
  assert(printHeadingLevel(":H3") == 6);
  assert(printHeadingLevel(":h4") == 8);
  assert(printHeadingLevel(":TOC") == 0);
  assert(printHeadingLevel("H2 invalid") == 0);
  std::cout << "Print topic coverage regression tests passed.\n";
}
