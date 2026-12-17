/* Clockwise glue for the upstream Berry library (PlatformIO dependency).
 *
 * PlatformIO compiles the upstream library sources from src/, but the two
 * files that normally live in default/ (be_modtab.c and be_port.c) are not
 * part of src/. This file supplies both:
 *   - the native module table matching components/clockwise/berry_conf.h
 *   - minimal port hooks (stdout logging, no host file system access)
 *
 * Scripts are loaded by the firmware from littlefs and passed to Berry as
 * in-memory buffers, so the file API remains stubbed.
 */
#include "berry.h"

#include <stddef.h>
#include <stdio.h>

/* Module table (mirrors default/be_modtab.c for the enabled modules). */
be_extern_native_module(string);
be_extern_native_module(math);
be_extern_native_module(time);
be_extern_native_module(global);
be_extern_native_module(sys);
be_extern_native_module(gc);

BERRY_LOCAL const bntvmodule* const be_module_table[] = {
#if BE_USE_STRING_MODULE
    &be_native_module(string),
#endif
#if BE_USE_MATH_MODULE
    &be_native_module(math),
#endif
#if BE_USE_TIME_MODULE
    &be_native_module(time),
#endif
#if BE_USE_GLOBAL_MODULE
    &be_native_module(global),
#endif
#if BE_USE_SYS_MODULE
    &be_native_module(sys),
#endif
#if BE_USE_GC_MODULE
    &be_native_module(gc),
#endif
    NULL /* do not remove */
};

/* Port hooks (mirrors default/be_port.c, with file system stubbed). */
BERRY_API void be_writebuffer(const char *buffer, size_t length)
{
    fwrite(buffer, 1, length, stdout);
}

BERRY_API char *be_readstring(char *buffer, size_t size)
{
    (void)buffer;
    (void)size;
    return NULL;
}

void *be_fopen(const char *filename, const char *modes)
{
    (void)filename;
    (void)modes;
    return NULL;
}

int be_fclose(void *hfile)
{
    (void)hfile;
    return 0;
}

size_t be_fwrite(void *hfile, const void *buffer, size_t length)
{
    (void)hfile;
    (void)buffer;
    (void)length;
    return 0;
}

size_t be_fread(void *hfile, void *buffer, size_t length)
{
    (void)hfile;
    (void)buffer;
    (void)length;
    return 0;
}

char *be_fgets(void *hfile, void *buffer, int size)
{
    (void)hfile;
    (void)buffer;
    (void)size;
    return NULL;
}

int be_fseek(void *hfile, long offset)
{
    (void)hfile;
    (void)offset;
    return 0;
}

long int be_ftell(void *hfile)
{
    (void)hfile;
    return 0;
}

long int be_fflush(void *hfile)
{
    (void)hfile;
    return 0;
}

size_t be_fsize(void *hfile)
{
    (void)hfile;
    return 0;
}
