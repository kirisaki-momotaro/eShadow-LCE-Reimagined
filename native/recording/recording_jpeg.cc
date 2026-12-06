#include <cstring>

#define STB_IMAGE_WRITE_IMPLEMENTATION
#define STBI_WRITE_NO_STDIO
#define STB_IMAGE_WRITE_STATIC
#include "stb_image_write.h"

// stb_image_write 1.16, upstream commit f0569113c93ad095470c54bf34a17b36646bbbb5.
// Build the same offline encoder into Linux and Windows bundles.
struct Output {
  unsigned char* bytes;
  int capacity;
  int used;
};

static void append(void* context, void* data, int length) {
  auto* out = static_cast<Output*>(context);
  if (out->used < 0 || length > out->capacity - out->used) {
    out->used = -1;
    return;
  }
  std::memcpy(out->bytes + out->used, data, length);
  out->used += length;
}

#if defined(_WIN32)
#define EXPORT __declspec(dllexport)
#else
#define EXPORT __attribute__((visibility("default")))
#endif

extern "C" EXPORT int eshadow_jpeg(const unsigned char* rgba, int width, int height,
                                    unsigned char* jpeg, int capacity) {
  Output out{jpeg, capacity, 0};
  if (!stbi_write_jpg_to_func(append, &out, width, height, 4, rgba, 85)) return -1;
  return out.used;
}
