// Copyright 2026 Yvan Janssens
// SPDX-License-Identifier: Apache-2.0
#pragma once

#include <string>
#include <unordered_set>
#include <vector>

namespace geist_print {

// BookManager topic IDs are ASCII and case-insensitive.
inline std::string topicKey(std::string id) {
  for (char &c : id)
    if (c >= 'A' && c <= 'Z') c = static_cast<char>(c - 'A' + 'a');
  return id;
}

// The published TOC may deliberately omit deep headings. The full topic
// catalog is in source-record order, so use that as the body order, adding
// any TOC-only entries at the end rather than losing an existing entry.
inline std::vector<std::string> printTopicOrder(
    const std::vector<std::string> &indexed,
    const std::vector<std::string> &toc) {
  std::vector<std::string> ordered;
  std::unordered_set<std::string> seen;
  const auto append = [&](const auto &ids) {
    for (const auto &id : ids)
      if (seen.insert(topicKey(id)).second) ordered.push_back(id);
  };
  append(indexed);
  append(toc);
  return ordered;
}

// Match libgeist's fallback TOC convention: heading depth is represented
// in steps of two. Unclassified front matter remains at level zero.
inline unsigned printHeadingLevel(const std::string &heading) {
  std::size_t i = 0;
  if (!heading.empty() && heading[0] == ':') ++i;
  if (i >= heading.size() || (heading[i] != 'H' && heading[i] != 'h')) return 0;
  ++i;
  unsigned depth = 0;
  for (; i < heading.size(); ++i) {
    if (heading[i] < '0' || heading[i] > '9') return 0;
    depth = depth * 10 + static_cast<unsigned>(heading[i] - '0');
    if (depth > 99) return 0;
  }
  return depth * 2;
}

} // namespace geist_print
