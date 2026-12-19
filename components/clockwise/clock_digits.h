#pragma once

// Shared clock-digit styles behind `cw_digits()`.
//
// This header is included by both the ESP32 firmware (script_clockface.cpp)
// and the browser WebAssembly host (tools/berry_wasm/host.c), so the glyph
// tables and drawing geometry stay identical across platforms.  The host
// preview mock in tools/preview_berry.py mirrors the same styles in Berry.

#include <stddef.h>
#include <stdint.h>
#include <string.h>

typedef void (*ClockDigitFillFn)(void *ctx, int x, int y, int w, int h, uint16_t color);

struct ClockDigitStyle {
  const uint8_t *glyphs;     // 10 * rows bytes, bit (cols - 1 - col) = lit
  const uint8_t *seg_rects;  // 7 * 4 bytes: [x, y, w, h] per segment
  const uint8_t *seg_masks;  // 10 seven-segment masks
  uint8_t rows;
  uint8_t cols;
  uint8_t cell_pitch_x;  // bitmap column advance
  uint8_t cell_pitch_y;  // bitmap row advance
  uint8_t dot_w;         // lit-cell size
  uint8_t dot_h;
  uint8_t shear_rows;    // rows below this index shift right 1px (italic)
  uint8_t pitch;         // digit advance
};

// Bold 5x7 arcade digits.
static const uint8_t kClockArcadeDigits[10][7] = {
    {31, 27, 27, 27, 27, 27, 31},  // 0
    {6, 14, 6, 6, 6, 6, 15},       // 1
    {31, 3, 3, 31, 24, 24, 31},    // 2
    {31, 3, 3, 31, 3, 3, 31},      // 3
    {27, 27, 27, 31, 3, 3, 3},     // 4
    {31, 24, 24, 31, 3, 3, 31},    // 5
    {31, 24, 24, 31, 27, 27, 31},  // 6
    {31, 3, 3, 6, 6, 12, 12},      // 7
    {31, 27, 27, 31, 27, 27, 31},  // 8
    {31, 27, 27, 31, 3, 3, 31}     // 9
};

// Bold 6x8 block digits (upright and italic HUD).
static const uint8_t kClockBlockDigits[10][8] = {
    {30, 51, 51, 51, 51, 51, 51, 30},  // 0
    {12, 28, 12, 12, 12, 12, 12, 30},  // 1
    {30, 51, 3, 6, 12, 24, 48, 63},    // 2
    {30, 51, 3, 14, 3, 3, 51, 30},     // 3
    {6, 14, 30, 54, 63, 6, 6, 6},      // 4
    {63, 48, 48, 62, 3, 3, 51, 30},    // 5
    {30, 51, 48, 62, 51, 51, 51, 30},  // 6
    {63, 3, 6, 6, 12, 12, 12, 12},     // 7
    {30, 51, 51, 30, 51, 51, 51, 30},  // 8
    {30, 51, 51, 51, 31, 3, 51, 30}    // 9
};

// Tiny 3x5 arcade digits.
static const uint8_t kClockTinyDigits[10][5] = {
    {7, 5, 5, 5, 7},  // 0
    {2, 6, 2, 2, 7},  // 1
    {7, 1, 7, 4, 7},  // 2
    {7, 1, 7, 1, 7},  // 3
    {5, 5, 7, 1, 1},  // 4
    {7, 4, 7, 1, 7},  // 5
    {7, 4, 7, 5, 7},  // 6
    {7, 1, 1, 1, 1},  // 7
    {7, 5, 7, 5, 7},  // 8
    {7, 5, 7, 1, 7}   // 9
};

// Seven-segment masks: bit s lights segment rect s.
static const uint8_t kClockSegMasks[10] = {63, 6, 91, 79, 102, 109, 125, 7, 127, 111};

// Compact 5x7 seven-segment geometry.
static const uint8_t kClockSegRects[7][4] = {
    {1, 0, 3, 1}, {4, 1, 1, 2}, {4, 4, 1, 2}, {1, 6, 3, 1},
    {0, 4, 1, 2}, {0, 1, 1, 2}, {1, 3, 3, 1}
};

// Larger 6x9 seven-segment geometry (racing HUD).
static const uint8_t kClockSegLargeRects[7][4] = {
    {1, 0, 4, 1}, {5, 1, 1, 3}, {5, 5, 1, 3}, {1, 8, 4, 1},
    {0, 5, 1, 3}, {0, 1, 1, 3}, {1, 4, 4, 1}
};

// Fields: glyphs, seg_rects, seg_masks, rows, cols, pitch_x, pitch_y,
//         dot_w, dot_h, shear_rows, pitch.
static const struct ClockDigitStyle kClockStyleArcade = {
    &kClockArcadeDigits[0][0], 0, 0, 7, 5, 1, 1, 1, 1, 0, 6};
static const struct ClockDigitStyle kClockStyleArcade2 = {
    &kClockArcadeDigits[0][0], 0, 0, 7, 5, 2, 2, 2, 2, 0, 12};
static const struct ClockDigitStyle kClockStyleBlock = {
    &kClockBlockDigits[0][0], 0, 0, 8, 6, 1, 1, 1, 1, 0, 7};
static const struct ClockDigitStyle kClockStyleHud = {
    &kClockBlockDigits[0][0], 0, 0, 8, 6, 1, 1, 1, 1, 3, 7};
static const struct ClockDigitStyle kClockStyleSeg = {
    0, &kClockSegRects[0][0], kClockSegMasks, 0, 0, 0, 0, 0, 0, 0, 6};
static const struct ClockDigitStyle kClockStyleSegLarge = {
    0, &kClockSegLargeRects[0][0], kClockSegMasks, 0, 0, 0, 0, 0, 0, 0, 7};
static const struct ClockDigitStyle kClockStyleTiny = {
    &kClockTinyDigits[0][0], 0, 0, 5, 3, 1, 1, 1, 1, 0, 4};
static const struct ClockDigitStyle kClockStyleTiny2 = {
    &kClockTinyDigits[0][0], 0, 0, 5, 3, 2, 2, 2, 2, 0, 8};
static const struct ClockDigitStyle kClockStyleTinyWide = {
    &kClockTinyDigits[0][0], 0, 0, 5, 3, 2, 1, 2, 1, 0, 7};
static const struct ClockDigitStyle kClockStyleLed = {
    &kClockTinyDigits[0][0], 0, 0, 5, 3, 3, 3, 2, 2, 0, 12};

static const struct ClockDigitStyle *clock_digit_style(const char *name) {
  if (!name)
    return 0;
  if (!strcmp(name, "arcade"))
    return &kClockStyleArcade;
  if (!strcmp(name, "arcade2"))
    return &kClockStyleArcade2;
  if (!strcmp(name, "block"))
    return &kClockStyleBlock;
  if (!strcmp(name, "hud"))
    return &kClockStyleHud;
  if (!strcmp(name, "seg"))
    return &kClockStyleSeg;
  if (!strcmp(name, "seg_large"))
    return &kClockStyleSegLarge;
  if (!strcmp(name, "tiny"))
    return &kClockStyleTiny;
  if (!strcmp(name, "tiny2"))
    return &kClockStyleTiny2;
  if (!strcmp(name, "tiny_wide"))
    return &kClockStyleTinyWide;
  if (!strcmp(name, "led"))
    return &kClockStyleLed;
  return 0;
}

static void clock_digit_draw_bitmap(const struct ClockDigitStyle *st, int x, int y, int d,
                                    uint16_t color, ClockDigitFillFn fill, void *ctx) {
  const uint8_t *rows = st->glyphs + (size_t) d * st->rows;
  int contiguous = st->dot_w == st->cell_pitch_x;
  for (int r = 0; r < st->rows; r++) {
    int bits = rows[r];
    int shift = r < st->shear_rows ? 1 : 0;
    int row_x = x + shift;
    int row_y = y + r * st->cell_pitch_y;
    if (contiguous) {
      // Merge horizontal runs, matching the original per-script render loops.
      int col = 0;
      while (col < st->cols) {
        if ((bits >> (st->cols - 1 - col)) & 1) {
          int start = col;
          while (col < st->cols && ((bits >> (st->cols - 1 - col)) & 1))
            col++;
          fill(ctx, row_x + start * st->cell_pitch_x, row_y, (col - start) * st->cell_pitch_x,
               st->dot_h, color);
        } else {
          col++;
        }
      }
    } else {
      for (int col = 0; col < st->cols; col++) {
        if ((bits >> (st->cols - 1 - col)) & 1)
          fill(ctx, row_x + col * st->cell_pitch_x, row_y, st->dot_w, st->dot_h, color);
      }
    }
  }
}

static void clock_digit_draw_seg(const struct ClockDigitStyle *st, int x, int y, int d,
                                 uint16_t color, int has_alt, uint16_t alt,
                                 ClockDigitFillFn fill, void *ctx) {
  uint8_t mask = st->seg_masks[d];
  for (int s = 0; s < 7; s++) {
    int lit = (mask >> s) & 1;
    if (!lit && !has_alt)
      continue;
    const uint8_t *rect = st->seg_rects + s * 4;
    fill(ctx, x + rect[0], y + rect[1], rect[2], rect[3], lit ? color : alt);
  }
}

// Draw `count` decimal digits of `value` (zero-padded, modulo 10^count) using
// `style`.  Returns 0 for an unknown style, 1 otherwise.
static int clock_digits_draw(const char *style, int x, int y, int value, int count,
                             uint16_t color, int has_alt, uint16_t alt,
                             ClockDigitFillFn fill, void *ctx) {
  const struct ClockDigitStyle *st = clock_digit_style(style);
  if (!st)
    return 0;
  if (count < 1)
    return 1;
  if (count > 9)
    count = 9;
  int limit = 1;
  for (int i = 0; i < count; i++)
    limit *= 10;
  int v = value % limit;
  if (v < 0)
    v = 0;
  int div = limit / 10;
  for (int i = 0; i < count; i++) {
    int d = (v / div) % 10;
    int dx = x + i * st->pitch;
    if (st->seg_masks) {
      clock_digit_draw_seg(st, dx, y, d, color, has_alt, alt, fill, ctx);
    } else {
      if (has_alt)
        clock_digit_draw_bitmap(st, dx + 1, y + 1, d, alt, fill, ctx);
      clock_digit_draw_bitmap(st, dx, y, d, color, fill, ctx);
    }
    div /= 10;
  }
  return 1;
}
