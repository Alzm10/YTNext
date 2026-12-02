#include "../Tweak/Product/LocalContentRules.hpp"
#include <cassert>
#include <cstdio>

int main() {
    using ytnext::FilterDecision;
    ytnext::LocalContentRules rules;
    rules.allowedChannels = {"OwnedA"};
    rules.blockedChannels = {"BlockedA", "Both"};
    rules.blockedTitles = {"entire title"};
    rules.keywords = {"word", "café", ""};

    assert(rules.evaluate("Other", "regular video") == FilterDecision::show);
    assert(rules.evaluate("BlockedA", "regular video") == FilterDecision::blockedChannel);
    assert(rules.evaluate("blockeda", "regular video") == FilterDecision::show);
    assert(rules.evaluate("OwnedA", "contains word") == FilterDecision::allowlistedChannel);
    assert(rules.evaluate("Other", "entire title") == FilterDecision::blockedTitle);
    assert(rules.evaluate("Other", "the entire title") == FilterDecision::show);
    assert(rules.evaluate("Other", "this word appears") == FilterDecision::blockedKeyword);
    assert(rules.evaluate("", "a café title") == FilterDecision::blockedKeyword);
    assert(rules.evaluate("", "") == FilterDecision::show);

    rules.allowlistOnly = true;
    rules.allowedChannels.push_back("Both");
    assert(rules.evaluate("Both", "regular video") == FilterDecision::blockedChannel);
    assert(rules.evaluate("OwnedA", "entire title") == FilterDecision::allowlistedChannel);
    assert(rules.evaluate("Other", "") == FilterDecision::outsideAllowlist);
    assert(rules.evaluate("", "") == FilterDecision::outsideAllowlist);

    std::puts("Local content rule fixtures passed");
}
