#include <err.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>

enum { DIM = 768, HEADS = 12, HEAD = DIM / HEADS, LAYERS = 12, FF = 3072,
       VOCAB = 21128, CODEPOINTS = 0x30000, CONTEXT = 60, POSITIONS = 128 };

typedef struct {
  float norm1[DIM], norm1_b[DIM], qkv[3 * DIM * DIM], qkv_b[3 * DIM], out[DIM * DIM], out_b[DIM];
  float norm2[DIM], norm2_b[DIM], up[FF * DIM], up_b[FF], down[DIM * FF], down_b[DIM];
} Layer;

typedef struct {
  int bos, unk, token[CODEPOINTS];  // Zero means the character has no token.
  float embed[VOCAB * DIM], position[1024 * DIM], norm[DIM], norm_b[DIM];
  Layer layers[LAYERS];
} Model;

static uint32_t decode(const char **s, const char *end) {
  uint8_t c = *(*s)++;
  int extra = c >= 0xF0 ? 3 : c >= 0xE0 ? 2 : c >= 0xC0 ? 1 : 0;
  uint32_t code = extra ? c & (0x3F >> extra) : c;
  while (extra-- && *s < end) code = code << 6 | (*(*s)++ & 0x3F);
  return code;
}

#ifdef PREPARE_MODEL
typedef struct { const uint8_t *p, *end; } Reader;

static const void *read_bytes(Reader *r, size_t size) {
  if (size > (size_t)(r->end - r->p)) errx(1, "Truncated GGUF");
  const void *start = r->p;
  r->p += size;
  return start;
}

static uint64_t take(Reader *r, int size) {
  uint64_t v = 0;
  memcpy(&v, read_bytes(r, size), size);
  return v;
}

static const char *take_string(Reader *r, uint64_t *length) {
  *length = take(r, 8);
  return read_bytes(r, *length);
}

static void skip_value(Reader *r, uint32_t type) {
  static const int size[] = {1, 1, 2, 2, 4, 4, 4, 1, 0, 0, 8, 8, 8};
  if (type == 8) {
    read_bytes(r, take(r, 8));
  } else if (type == 9) {
    uint32_t element = take(r, 4);
    for (uint64_t n = take(r, 8); n--; ) skip_value(r, element);
  } else if (type < sizeof size / sizeof *size) {
    read_bytes(r, size[type]);
  } else errx(1, "Unsupported GGUF metadata type");
}

static float *slot(Model *m, const char *key, size_t size) {
#define TENSOR(name, field) if (!strcmp(key, name)) return sizeof(field) / sizeof(float) == size ? field : NULL
  TENSOR("token_embd.weight", m->embed);
  TENSOR("position_embd.weight", m->position);
  TENSOR("output_norm.weight", m->norm);
  TENSOR("output_norm.bias", m->norm_b);
  int layer, used = 0;
  if (sscanf(key, "blk.%d.%n", &layer, &used) != 1 || !used || layer < 0 || layer >= LAYERS) return NULL;
  Layer *l = &m->layers[layer];
  key += used;
  TENSOR("attn_norm.weight", l->norm1);
  TENSOR("attn_norm.bias", l->norm1_b);
  TENSOR("attn_qkv.weight", l->qkv);
  TENSOR("attn_qkv.bias", l->qkv_b);
  TENSOR("attn_output.weight", l->out);
  TENSOR("attn_output.bias", l->out_b);
  TENSOR("ffn_norm.weight", l->norm2);
  TENSOR("ffn_norm.bias", l->norm2_b);
  TENSOR("ffn_up.weight", l->up);
  TENSOR("ffn_up.bias", l->up_b);
  TENSOR("ffn_down.weight", l->down);
  TENSOR("ffn_down.bias", l->down_b);
#undef TENSOR
  return NULL;
}

int main(void) {
  struct stat st;
  int fd = open("gpt2.gguf", O_RDONLY);
  if (fd < 0 || fstat(fd, &st)) return 1;
  const uint8_t *file = mmap(NULL, st.st_size, PROT_READ, MAP_PRIVATE, fd, 0);
  if (file == MAP_FAILED) return 1;
  Reader r = {file, file + st.st_size};
  if (take(&r, 4) != 0x46554747 || take(&r, 4) != 3) return 1;
  enum { TENSORS = 4 + 12 * LAYERS };
  uint64_t tensors = take(&r, 8);
  Model *m = calloc(1, sizeof *m);
  if (!m) return 1;
  m->unk = m->bos = -1;
  uint64_t fields = take(&r, 8), n;
  while (fields--) {
    const char *key = take_string(&r, &n);
    uint32_t type = take(&r, 4);
    if (n == 21 && !memcmp(key, "tokenizer.ggml.tokens", 21)) {
      if (type != 9 || take(&r, 4) != 8 || take(&r, 8) != VOCAB) return 1;
      for (int i = 0; i < VOCAB; i++) {
        const char *s = take_string(&r, &n), *end = s + n;
        if (n == 5 && !memcmp(s, "[UNK]", 5)) m->unk = i;
        if (n == 5 && !memcmp(s, "[CLS]", 5)) m->bos = i;
        if (!n) continue;
        uint32_t code = decode(&s, end);
        if (s == end && code < CODEPOINTS) m->token[code] = i;
      }
    } else if (n == 25 && !memcmp(key, "gpt2.attention.head_count", 25)) {
      if (type != 4 || take(&r, 4) != HEADS) return 1;
    } else skip_value(&r, type);
  }
  if (m->unk < 0 || m->bos < 0) return 1;
  struct Weight { float *to; size_t offset, size; uint32_t type; } weights[TENSORS];
  int found = 0;
  while (tensors--) {
    const char *name = take_string(&r, &n);
    char key[64];
    if (n >= sizeof key) return 1;
    snprintf(key, sizeof key, "%.*s", (int)n, name);
    uint32_t dims = take(&r, 4);
    if (dims != 1 && dims != 2) return 1;
    size_t size = take(&r, 8);
    if (dims == 2) size *= take(&r, 8);
    uint32_t type = take(&r, 4);
    size_t offset = take(&r, 8);
    // Nova also ships segmentation and entity heads. Only the language model scores candidates.
    if (!strncmp(key, "seg.", 4) || !strncmp(key, "ent.", 4)) continue;
    float *to = slot(m, key, size);
    if (!to || found == TENSORS) return 1;
    for (int j = 0; j < found; j++) if (weights[j].to == to) return 1;
    weights[found++] = (struct Weight){to, offset, size, type};
  }
  if (found != TENSORS) return 1;
  // GGUF v3 aligns the tensor data to 32 bytes by default.
  read_bytes(&r, (32 - (r.p - file) % 32) % 32);
  for (int i = 0; i < TENSORS; i++) {
    size_t size = weights[i].size, offset = weights[i].offset;
    int type = weights[i].type;
    if (type != 0 && type != 8) return 1;
    size_t bytes = type == 0 ? size * 4 : size / 32 * 34;
    Reader data = r;
    read_bytes(&data, offset);
    const uint8_t *p = read_bytes(&data, bytes);
    float *w = weights[i].to;
    if (type == 0) memcpy(w, p, bytes);
    else for (size_t j = 0; j < size; j += 32, p += 34) {
      __fp16 scale;
      memcpy(&scale, p, sizeof scale);
      for (int k = 0; k < 32; k++) w[j + k] = scale * (int8_t)p[2 + k];
    }
  }
  return fwrite(m, sizeof *m, 1, stdout) != 1 || fclose(stdout);
}
#else

#define ACCELERATE_NEW_LAPACK
#include <Accelerate/Accelerate.h>
#include <math.h>

// The Lua 5.4 API, exported by the librime-lua plugin that loads this module.
typedef struct lua_State lua_State;
extern const char *luaL_checklstring(lua_State *, int, size_t *);
extern void luaL_checktype(lua_State *, int, int);
extern unsigned long long lua_rawlen(lua_State *, int);
extern int lua_rawgeti(lua_State *, int, long long);
extern void lua_rawset(lua_State *, int);
extern void lua_settop(lua_State *, int);
extern void lua_createtable(lua_State *, int, int);
extern void lua_pushnumber(lua_State *, double);
extern void lua_pushcclosure(lua_State *, int (*)(lua_State *), int);

static const Model *model;
static int cached[CONTEXT + 1], count;

static void normalize(const float *x, const float *w, const float *b, float *y, int rows) {
  for (int t = 0; t < rows; t++, x += DIM, y += DIM) {
    float mean, square;
    vDSP_meanv(x, 1, &mean, DIM);
    float minus = -mean;
    vDSP_vsadd(x, 1, &minus, y, 1, DIM);
    vDSP_measqv(y, 1, &square, DIM);
    float scale = 1 / sqrtf(square + 1e-5f);
    vDSP_vsmul(y, 1, &scale, y, 1, DIM);
    vDSP_vma(y, 1, w, 1, b, 1, y, 1, DIM);
  }
}

// For a few rows, packing the weights for a matrix product costs more than the product.
static void multiply(const float *x, int in, const float *w, float *y, int out, int rows) {
  if (rows <= 4) {
    for (int t = 0; t < rows; t++)
      cblas_sgemv(CblasRowMajor, CblasNoTrans, out, in, 1, w, in, x + t * in, 1, 0, y + t * out, 1);
  } else {
    cblas_sgemm(CblasRowMajor, CblasNoTrans, CblasTrans, rows, out, in, 1, x, in, w, in, 0, y, out);
  }
}

static void linear(const float *x, int in, const float *w, const float *b, float *y, int out, int rows) {
  multiply(x, in, w, y, out, rows);
  for (int t = 0; t < rows; t++) vDSP_vadd(y + t * out, 1, b, 1, y + t * out, 1, out);
}

static float exp_sum(float *row, float *exp, int length) {
  float top, sum;
  vDSP_maxv(row, 1, &top, length);
  top = -top;
  vDSP_vsadd(row, 1, &top, row, 1, length);
  vvexpf(exp, row, &length);
  vDSP_sve(exp, 1, &sum, length);
  return sum;
}

// Group -1 is the shared prefix. Each completion sees only that prefix and its own past.
static float *forward(const int *tokens, const int *positions, const int *group, int rows) {
  static float h[POSITIONS * DIM], a[POSITIONS * DIM], qkv[POSITIONS * 3 * DIM];
  static float kv[LAYERS][POSITIONS * 2 * DIM], s[POSITIONS * POSITIONS];
  static float f[POSITIONS * FF], g[POSITIONS * FF];
  int length = count + rows;
  for (int t = 0; t < rows; t++)
    vDSP_vadd(model->embed + tokens[t] * DIM, 1, model->position + positions[t] * DIM, 1, h + t * DIM, 1, DIM);
  for (int l = 0; l < LAYERS; l++) {
    const Layer *L = &model->layers[l];
    normalize(h, L->norm1, L->norm1_b, a, rows);
    linear(a, DIM, L->qkv, L->qkv_b, qkv, 3 * DIM, rows);
    for (int t = 0; t < rows; t++)
      memcpy(kv[l] + (count + t) * 2 * DIM, qkv + t * 3 * DIM + DIM, 2 * DIM * sizeof(float));
    for (int i = 0; i < DIM; i += HEAD) {
      cblas_sgemm(CblasRowMajor, CblasNoTrans, CblasTrans, rows, length, HEAD,
                  0.125f, qkv + i, 3 * DIM, kv[l] + i, 2 * DIM, 0, s, length);
      for (int t = 0; t < rows; t++) {
        float *row = s + t * length;
        for (int u = 0; u < rows; u++)
          if (u > t || (group[u] >= 0 && group[u] != group[t])) row[count + u] = -1e9f;
        float sum = exp_sum(row, row, length);
        vDSP_vsdiv(row, 1, &sum, row, 1, length);
      }
      cblas_sgemm(CblasRowMajor, CblasNoTrans, CblasNoTrans, rows, HEAD, length,
                  1, s, length, kv[l] + DIM + i, 2 * DIM, 0, a + i, DIM);
    }
    linear(a, DIM, L->out, L->out_b, qkv, DIM, rows);
    vDSP_vadd(h, 1, qkv, 1, h, 1, rows * DIM);
    normalize(h, L->norm2, L->norm2_b, a, rows);
    linear(a, DIM, L->up, L->up_b, f, FF, rows);
    // GELU, tanh form.
    int size = rows * FF;
    for (int i = 0; i < size; i++) g[i] = 0.79788456f * f[i] * (1 + 0.044715f * f[i] * f[i]);
    vvtanhf(g, g, &size);
    for (int i = 0; i < size; i++) f[i] *= 0.5f * (1 + g[i]);
    linear(f, FF, L->down, L->down_b, a, DIM, rows);
    vDSP_vadd(h, 1, a, 1, h, 1, rows * DIM);
  }
  normalize(h, model->norm, model->norm_b, h, rows);
  return h;
}

static void log_softmax(const float *h, float *y, int rows) {
  multiply(h, DIM, model->embed, y, VOCAB, rows);
  static float e[VOCAB];
  for (int t = 0; t < rows; t++, y += VOCAB) {
    float scale = -logf(exp_sum(y, e, VOCAB));
    vDSP_vsadd(y, 1, &scale, y, 1, VOCAB);
  }
}

static int encode(const char *s, size_t length, int *tokens, int limit) {
  const char *end = s + length;
  int n = 0;
  while (s < end) {
    uint32_t code = decode(&s, end);
    if (code == ' ') continue;
    if (code >= 'A' && code <= 'Z') code += 32;
    int token = code < CODEPOINTS ? model->token[code] : 0;
    if (n == limit) {
      n--;
      memmove(tokens, tokens + 1, n * sizeof *tokens);
    }
    tokens[n++] = token ? token : model->unk;
  }
  return n;
}

static int score(lua_State *L) {
  size_t length;
  const char *context = luaL_checklstring(L, 1, &length);
  luaL_checktype(L, 2, 5);
  int candidates = (int)lua_rawlen(L, 2);
  int batch[POSITIONS] = {model->bos}, positions[POSITIONS], group[POSITIONS], target[POSITIONS];
  int prefix = 1 + encode(context, length, batch + 1, CONTEXT), common = 0;
  // Shortening the prefix invalidates the cached next-character scores. Recompute its last row.
  while (common < count && common < prefix && cached[common] == batch[common]) common++;
  if (common == prefix && count > prefix) common--;
  count = common;
  for (int t = count; t < prefix; t++) { positions[t] = t; group[t] = -1; }

  int first[POSITIONS], rows = prefix;
  if (candidates > POSITIONS) candidates = POSITIONS;
  for (int c = 0; c < candidates; c++) {
    int tokens[32];
    lua_rawgeti(L, 2, c + 1);
    const char *text = luaL_checklstring(L, -1, &length);
    int n = encode(text, length, tokens, 32), known = n > 0 && rows + n - 1 <= POSITIONS;
    for (int i = 0; i < n; i++) known &= tokens[i] != model->unk;
    lua_settop(L, -2);
    first[c] = known ? tokens[0] : -1;
    for (int i = 0; known && i < n - 1; i++, rows++) {
      batch[rows] = tokens[i];
      positions[rows] = prefix + i;
      group[rows] = c;
      target[rows] = tokens[i + 1];
    }
  }

  // Row zero predicts the first character of every candidate and survives the next keystroke.
  static float y[POSITIONS * VOCAB];
  if (rows > count) {
    const float *h = forward(batch + count, positions + count, group + count, rows - count);
    int from = prefix > count ? prefix - 1 : prefix;
    log_softmax(h + (from - count) * DIM, y + (from - prefix + 1) * VOCAB, rows - from);
    memcpy(cached, batch, prefix * sizeof *batch);
    count = prefix;
  }
  double total[POSITIONS];
  for (int c = 0; c < candidates; c++) total[c] = first[c] < 0 ? -INFINITY : y[first[c]];
  for (int t = prefix; t < rows; t++) total[group[t]] += y[(t - prefix + 1) * VOCAB + target[t]];
  lua_createtable(L, 0, candidates);
  for (int c = 0; c < candidates; c++) {
    lua_rawgeti(L, 2, c + 1);
    lua_pushnumber(L, total[c]);
    lua_rawset(L, -3);
  }
  return 1;
}

__attribute__((visibility("default"))) int open_context_lm(lua_State *L) {
  if (!model) {
    int fd = open(luaL_checklstring(L, 1, NULL), O_RDONLY);
    if (fd < 0) return 0;
    struct stat st;
    void *p = MAP_FAILED;
    if (!fstat(fd, &st) && st.st_size == sizeof(Model))
      p = mmap(NULL, sizeof(Model), PROT_READ, MAP_PRIVATE, fd, 0);
    close(fd);
    if (p == MAP_FAILED) return 0;
    // Request read-ahead before the first context-dependent keystroke.
    madvise(p, sizeof(Model), MADV_WILLNEED);
    model = p;
  }
  lua_pushcclosure(L, score, 0);
  return 1;
}
#endif
