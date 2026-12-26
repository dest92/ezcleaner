/* The one C file: opening a name inside an open directory, which Blood cannot express.
   It can only look: the disposition is FILE_OPEN, which never creates, and the access
   is reading attributes, plus listing for a directory that is to be read. */
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <winternl.h>
#include <stdint.h>

#ifndef FILE_OPEN_NO_RECALL
#define FILE_OPEN_NO_RECALL 0x00400000
#endif

/* Anything else opens a file or a directory, for its attributes only. */
enum { FOLDER = 0, PLAIN_FILE = 1 };

/* Returns a handle, or a negated Win32 error code. `name` is exactly one component, so
   no link can be followed on the way to it, and FILE_OPEN_REPARSE_POINT opens a link
   itself rather than its target. */
int64_t ez_open_at(int64_t parent, const uint16_t *name, uint64_t units, int32_t what)
{
    UNICODE_STRING text;
    OBJECT_ATTRIBUTES at;
    IO_STATUS_BLOCK io;
    HANDLE opened = NULL;
    NTSTATUS status;
    uint64_t i;
    ACCESS_MASK access = FILE_READ_ATTRIBUTES | SYNCHRONIZE;
    ULONG options = FILE_OPEN_REPARSE_POINT | FILE_OPEN_NO_RECALL | FILE_SYNCHRONOUS_IO_NONALERT;

    if (parent == 0 || parent == -1 || units == 0 || units > 255)
        return -(int64_t)ERROR_INVALID_NAME;
    for (i = 0; i < units; i++)
        if (name[i] == L'\\' || name[i] == 0)
            return -(int64_t)ERROR_INVALID_NAME;

    text.Buffer = (PWSTR)name;
    text.Length = text.MaximumLength = (USHORT)(units * 2);
    InitializeObjectAttributes(&at, &text, 0, (HANDLE)(intptr_t)parent, NULL);
    if (what == PLAIN_FILE)
        options |= FILE_NON_DIRECTORY_FILE;
    else if (what == FOLDER)
        access |= FILE_LIST_DIRECTORY;
    status = NtCreateFile(&opened, access, &at, &io, NULL, 0,
        FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, FILE_OPEN, options, NULL, 0);
    if (status < 0)
        return -(int64_t)RtlNtStatusToDosError(status);
    return (int64_t)(intptr_t)opened;
}
