/* Opening for the run: pins, targets and the contention test. Only the run uses it. It can
   ask for DELETE access but deletes nothing: the disposition is FILE_OPEN, which never
   creates, and no option closes the file into deletion. */
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <winternl.h>
#include <stdint.h>

#ifndef FILE_OPEN_NO_RECALL
#define FILE_OPEN_NO_RECALL 0x00400000
#endif

enum { PIN = 0, TARGET_FILE = 1, TARGET_DIR = 2, TEST_FILE = 3 };

/* Like ez_open_at: one component of `parent`, a link as itself, a handle or a negated
   Win32 error. Windows refuses FILE_DIRECTORY_FILE together with FILE_OPEN_NO_RECALL, so
   the caller checks on the handle that a directory is one. */
int64_t ez_hold_at(int64_t parent, const uint16_t *name, uint64_t units, int32_t how)
{
    UNICODE_STRING text;
    OBJECT_ATTRIBUTES at;
    IO_STATUS_BLOCK io;
    HANDLE opened = NULL;
    NTSTATUS status;
    uint64_t i;
    ULONG share = 0;
    ACCESS_MASK access = FILE_READ_ATTRIBUTES | SYNCHRONIZE;
    ULONG options = FILE_OPEN_REPARSE_POINT | FILE_OPEN_NO_RECALL | FILE_SYNCHRONOUS_IO_NONALERT;

    if (parent == 0 || parent == -1 || units == 0 || units > 255)
        return -(int64_t)ERROR_INVALID_NAME;
    for (i = 0; i < units; i++)
        if (name[i] == L'\\' || name[i] == 0)
            return -(int64_t)ERROR_INVALID_NAME;

    switch (how) {
    case PIN:
        access |= FILE_LIST_DIRECTORY;
        share = FILE_SHARE_READ | FILE_SHARE_WRITE;
        break;
    case TARGET_FILE:
        access |= DELETE;
        options |= FILE_NON_DIRECTORY_FILE;
        break;
    case TARGET_DIR:
        access |= DELETE | FILE_LIST_DIRECTORY;
        break;
    case TEST_FILE:
        /* A running program or loaded DLL has no open handle, but refuses writing. */
        access |= DELETE | FILE_WRITE_DATA;
        options |= FILE_NON_DIRECTORY_FILE;
        break;
    default:
        return -(int64_t)ERROR_INVALID_PARAMETER;
    }

    text.Buffer = (PWSTR)name;
    text.Length = text.MaximumLength = (USHORT)(units * 2);
    InitializeObjectAttributes(&at, &text, 0, (HANDLE)(intptr_t)parent, NULL);
    status = NtCreateFile(&opened, access, &at, &io, NULL, 0, share, FILE_OPEN, options, NULL, 0);
    if (status < 0)
        return -(int64_t)RtlNtStatusToDosError(status);
    return (int64_t)(intptr_t)opened;
}
