#pragma once
#include "CWDateTime.h"
class IClockface {
 public:
  virtual ~IClockface() = default;
   virtual void setup(CWDateTime* dateTime) = 0;
   virtual void update() = 0;
   // Reseed hook for double-buffered targets: repaint static background
   // into the back buffer before update() draws deltas. Default no-op so
   // full-redraw faces and single-buffer firmware are unaffected.
   virtual void beginFrame() {}
   virtual bool needsDoubleBuffer() const { return false; }
};
