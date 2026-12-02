#pragma once

#include <string>
#include <string_view>
#include <vector>

namespace ytnext {

enum class FilterDecision {
    show,
    allowlistedChannel,
    blockedChannel,
    outsideAllowlist,
    blockedTitle,
    blockedKeyword,
};

struct LocalContentRules {
    bool allowlistOnly = false;
    std::vector<std::string> allowedChannels;
    std::vector<std::string> blockedChannels;
    std::vector<std::string> blockedTitles;
    std::vector<std::string> keywords;

    // The caller supplies normalized titles, keywords and handles. Channel IDs are case-sensitive.
    FilterDecision evaluate(std::string_view channel, std::string_view title) const {
        if (!channel.empty() && contains(blockedChannels, channel)) {
            return FilterDecision::blockedChannel;
        }
        if (!channel.empty() && contains(allowedChannels, channel)) {
            return FilterDecision::allowlistedChannel;
        }
        if (allowlistOnly) {
            return FilterDecision::outsideAllowlist;
        }
        if (!title.empty() && contains(blockedTitles, title)) {
            return FilterDecision::blockedTitle;
        }
        for (const std::string &keyword : keywords) {
            if (!keyword.empty() && title.find(keyword) != std::string_view::npos) {
                return FilterDecision::blockedKeyword;
            }
        }
        return FilterDecision::show;
    }

private:
    static bool contains(const std::vector<std::string> &values, std::string_view candidate) {
        for (const auto &value : values) {
            if (std::string_view(value) == candidate) return true;
        }
        return false;
    }
};

} // namespace ytnext
