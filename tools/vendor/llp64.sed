# Give PARI's integer constants the width of its `long` on Windows x64, where
# parigen.h makes that `long long`: 1L -> 1LL, 1UL -> 1ULL. Elsewhere both
# spellings are 64 bits wide, so one tree serves every platform. Upstream does
# this in config/convertllp64 when it configures for Windows; these are its
# rules, with the character before the constant widened to anything that cannot
# be part of a name or a number. Its rules for printf formats are not needed:
# no C library printf function formats a PARI long here
# (tools/patches/0002-bounded-formatting.patch).
s/\([^A-Za-z0-9_.]\)\([0-9][0-9]*\)[lL]\([^A-Za-z0-9_"]\)/\1\2LL\3/g
s/\([^A-Za-z0-9_.]\)\([0-9][0-9]*\)[lL]\([^A-Za-z0-9_"]\)/\1\2LL\3/g
s/\([^A-Za-z0-9_.]\)\([0-9][0-9]*\)[uU][lL]\([^A-Za-z0-9_"]\)/\1\2ULL\3/g
s/\([^A-Za-z0-9_.]\)\([0-9][0-9]*\)[uU][lL]\([^A-Za-z0-9_"]\)/\1\2ULL\3/g
s/\([^A-Za-z0-9_.]\)\([0-9][0-9]*\)[uU][lL]$/\1\2ULL/
s/\([^A-Za-z0-9_.]\)\([0-9][0-9]*\)[lL]$/\1\2LL/
s/\(0[xX][0-9a-fA-F][0-9a-fA-F]*\)[uU][lL]\([^A-Za-z0-9_]\)/\1ULL\2/g
s/\(0[xX][0-9a-fA-F][0-9a-fA-F]*\)[uU][lL]$/\1ULL/
s/\(0[xX][0-9a-fA-F][0-9a-fA-F]*\)[lL]\([^A-Za-z0-9_]\)/\1LL\2/g
s/\(0[xX][0-9a-fA-F][0-9a-fA-F]*\)[lL]$/\1LL/
