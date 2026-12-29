/* Fuzzes the lz4 block decoder that dejsonlz4's main() (src/dejsonlz4.c) calls on the payload of a
 * mozLz40 file: LZ4_decompress_safe over a raw lz4 block.
 *
 * The 8-byte magic and 4-byte size header are not part of the decoder's input: main() strips them
 * before the call, and checking them here would make libFuzzer's mutations fail the gate almost
 * every time (the CLI target covers the header). The input is the block itself.
 *
 * Output capacity: LZ4_decompress_safe's contract is a caller-supplied dstCapacity. An lz4 block
 * expands by at most 255x (each extra length byte adds at most 255 output bytes), so size * 255
 * is the largest output any block of this size can produce; it also bounds the allocation by the
 * input length instead of by a declared size. */
#include <stdint.h>
#include <stdlib.h>

#include "../src/lz4.h"

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size)
{
    size_t cap;
    char *out;

    if (size == 0 || size > 65536)
        return -1;
    cap = size * 255;
    out = malloc(cap);
    if (!out)
        return 0;
    LZ4_decompress_safe((const char *)data, out, (int)size, (int)cap);
    free(out);
    return 0;
}
