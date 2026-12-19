/*
 Copyright (c) 2026 Bruce A Henderson
 All rights reserved.

 Redistribution and use in source and binary forms, with or without
 modification, are permitted provided that the following conditions are met:
     * Redistributions of source code must retain the above copyright
       notice, this list of conditions and the following disclaimer.
     * Redistributions in binary form must reproduce the above copyright
       notice, this list of conditions and the following disclaimer in the
       documentation and/or other materials provided with the distribution.
     * Neither the name of the copyright holder nor the
       names of its contributors may be used to endorse or promote products
       derived from this software without specific prior written permission.

 THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDER ``AS IS'' AND ANY
 EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
 WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
 DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER BE LIABLE FOR ANY
 DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
 (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
 LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND
 ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
 (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
 SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
*/

#include "dtl.hpp"
extern "C" {
#include "brl.mod/blitz.mod/blitz.h"
}

// DTL copies its input, LCS and edit sequences. Use integer tokens so repeated
// and very long lines do not get copied with every operation.
#include <unordered_map>
using Tokens = std::vector<int>;
using Dictionary = std::unordered_map<std::u16string, int>;

static Tokens tokenize(BBArray *lines, Dictionary &ids) {
	const int n = lines->dims ? lines->scales[0] : 0;
	auto strings = static_cast<BBString **>(BBARRAYDATA(lines, 1));
	Tokens tokens;
	tokens.reserve(n);
	for (int i = 0; i < n; ++i) {
		BBString *s = strings[i];
		std::u16string key(s->buf, s->buf + s->length);
		auto entry = ids.emplace(std::move(key), static_cast<int>(ids.size()));
		tokens.push_back(entry.first->second);
	}
	return tokens;
}

extern "C" BBArray *bmx_text_diff_lines(BBArray *before, BBArray *after) {
	Dictionary ids;
	auto a = tokenize(before, ids);
	auto b = tokenize(after, ids);
	dtl::Diff<int, Tokens> diff(a, b);
	diff.compose();
	const auto edits = diff.getSes().getSequence();
	BBArray *result = bbArrayNew1D("i", edits.size());
	auto data = static_cast<int *>(BBARRAYDATA(result, 1));
	for (size_t i = 0; i < edits.size(); ++i) data[i] = edits[i].second.type;
	return result;
}
