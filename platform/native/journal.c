/* The folder of ezcleaner and its two files, each opened or created inside a directory that is held open.
   The names are fixed here, so this can make nothing else. A relative open never follows a
   link: when the held directory itself was turned into one, Windows refuses. */
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <winternl.h>
#include <stdint.h>

/* `what` 1: `ezcleaner` in `parent`, for listing, so that it cannot move while it is held.
   0 and 2: `journal` and `settings` in `parent`, for reading and writing, shared with nobody.
   `how` is FILE_OPEN, FILE_CREATE or FILE_OPEN_IF, never one that empties a file.
   Returns a handle, or a negated Win32 error. A link is opened as itself. */
int64_t ez_journal_at(int64_t parent, int32_t what, int32_t how)
{
    UNICODE_STRING text;
    OBJECT_ATTRIBUTES at;
    IO_STATUS_BLOCK io;
    HANDLE opened = NULL;
    NTSTATUS status;
    ACCESS_MASK access = GENERIC_READ | GENERIC_WRITE | SYNCHRONIZE;
    ULONG share = 0;
    ULONG options = FILE_OPEN_REPARSE_POINT | FILE_SYNCHRONOUS_IO_NONALERT;

    if (parent == 0 || parent == -1 || what < 0 || what > 2 || how < FILE_OPEN || how > FILE_OPEN_IF)
        return -(int64_t)ERROR_INVALID_HANDLE;
    if (what == 1) {
        access = FILE_LIST_DIRECTORY | FILE_READ_ATTRIBUTES | SYNCHRONIZE;
        share = FILE_SHARE_READ | FILE_SHARE_WRITE;
        options |= FILE_DIRECTORY_FILE;
    } else {
        options |= FILE_NON_DIRECTORY_FILE | FILE_OPEN_NO_RECALL;
    }
    RtlInitUnicodeString(&text, what == 1 ? L"ezcleaner" : what == 2 ? L"settings" : L"journal");
    InitializeObjectAttributes(&at, &text, OBJ_CASE_INSENSITIVE, (HANDLE)(intptr_t)parent, NULL);
    status = NtCreateFile(&opened, access, &at, &io, NULL, FILE_ATTRIBUTE_NORMAL, share, (ULONG)how,
        options, NULL, 0);
    if (status < 0)
        return -(int64_t)RtlNtStatusToDosError(status);
    return (int64_t)(intptr_t)opened;
}
